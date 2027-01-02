#!/usr/bin/env bash
# Trusted benchmark measurement.
#
# This script must be invoked from a checkout of the default branch
# (TRUSTED_DIR), against a separate checkout of the pull request
# head (PR_DIR). It measures the PR code but never receives secrets
# or a writable GITHUB_TOKEN: the calling job declares only
# `contents: read` and checks out with persist-credentials: false.
# Running it from the PR checkout instead would execute whatever
# .github/scripts/run-benchmark.sh the PR author committed, so the
# caller must check out the default branch explicitly and run the
# script from that checkout.
#
# The script never runs PR-side helper actions or scripts either:
# fixtures are downloaded here, and percentile plots are rendered
# with the trusted checkout's Benchmarks/plot-benchmarks.py. The PR
# code that still runs is the benchmark itself (swift package
# benchmark baseline update), which is the point of the job; it runs
# without secrets or credentials.
#
# Inputs (environment):
#   TARGET                FormaDecoderBenchmark | FormaEncoderBenchmark
#   SLUG                  Short name, e.g. decode
#   HEADING               Heading written to $GITHUB_STEP_SUMMARY
#   PR_DIR                Checkout of the PR head (default: .)
#   TRUSTED_DIR           Checkout of the default branch (default: $PR_DIR)
#   OUTPUT_DIR            Directory for result artifacts (required)
#   MAIN_BASELINE_OPTIONAL  Skip the main baseline if the target does
#                           not exist on main yet (default: false)
#   SKIP_MAIN_BASELINE      Skip the main baseline entirely
#                           (default: false)
#   GITHUB_REPOSITORY / GITHUB_SERVER_URL   Base repository, for the
#                           main-baseline fetch.
#
# Outputs in OUTPUT_DIR:
#   benchmark-compare-<SLUG>.md   Comparison report (also step summary)
#   benchmark-check-<SLUG>.md     Regression check, if a main baseline
#                                 was measured (also step summary)
#   plots-table.md                One-column markdown table of plots.
#                                 Image references use bare file names;
#                                 the publish job rewrites them to the
#                                 downloaded artifact paths.
#   attach.txt                    Bare SVG file names, one per line.
#   plots/                        The SVG files.
set -euo pipefail

: "${TARGET:?TARGET is required}"
: "${SLUG:?SLUG is required}"
: "${HEADING:?HEADING is required}"
: "${OUTPUT_DIR:?OUTPUT_DIR is required}"

case "$TARGET" in
  FormaDecoderBenchmark|FormaEncoderBenchmark) ;;
  *)
    echo "::error::Unsupported benchmark target: $TARGET" >&2
    exit 2
    ;;
esac
if ! [[ "$SLUG" =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]]; then
  echo "::error::Invalid slug: $SLUG" >&2
  exit 2
fi

PR_DIR="${PR_DIR:-.}"
TRUSTED_DIR="${TRUSTED_DIR:-$PR_DIR}"
MAIN_BASELINE_OPTIONAL="${MAIN_BASELINE_OPTIONAL:-false}"
SKIP_MAIN_BASELINE="${SKIP_MAIN_BASELINE:-false}"
: "${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is required}"
: "${GITHUB_SERVER_URL:?GITHUB_SERVER_URL is required}"

BENCHMARKS_DIR="$PR_DIR/Benchmarks"
COMPARE_FILE="$OUTPUT_DIR/benchmark-compare-$SLUG.md"
CHECK_FILE="$OUTPUT_DIR/benchmark-check-$SLUG.md"
TABLE_FILE="$OUTPUT_DIR/plots-table.md"
ATTACH_FILE="$OUTPUT_DIR/attach.txt"
DATA_DIR="${RUNNER_TEMP:-$OUTPUT_DIR}/benchmark-percentiles-$SLUG"
PLOTS_DIR="$OUTPUT_DIR/plots"
mkdir -p "$DATA_DIR" "$PLOTS_DIR"

# Fixtures: the openapi spec both benchmark targets read from
# Benchmarks/FormaDecoderBenchmark/Fixtures/. Downloaded here rather
# than by a PR-side action.
(
  mkdir -p "$PR_DIR/tmp"
  cd "$PR_DIR/tmp"
  curl --fail --silent --show-error -L \
    "https://developer.apple.com/sample-code/app-store-connect/app-store-connect-openapi-specification.zip" \
    -o app-store-connect-openapi-specification.zip
  unzip -o app-store-connect-openapi-specification.zip >/dev/null
  mv *.json openapi.oas.json
  cd ..
  rm -rf Benchmarks/FormaDecoderBenchmark/Fixtures/openapi.oas.json
  cp tmp/openapi.oas.json Benchmarks/FormaDecoderBenchmark/Fixtures/openapi.oas.json
)

# PR baseline, measured on the PR head checkout.
swift package --package-path "$BENCHMARKS_DIR" \
  --allow-writing-to-directory "$BENCHMARKS_DIR/.benchmarkBaselines/" \
  benchmark baseline update pull_request --target "$TARGET" --no-progress --quiet

# Main baseline, measured on the base repository's main branch. The
# fetch and checkout operate on the PR checkout's git repository, so
# the trusted checkout is never switched away from the default branch.
has_main_baseline=false
if [ "$SKIP_MAIN_BASELINE" = "true" ]; then
  echo "Main baseline measurement is skipped (skip_main_baseline=true)."
else
  git -C "$PR_DIR" remote get-url upstream >/dev/null 2>&1 \
    || git -C "$PR_DIR" remote add upstream "${GITHUB_SERVER_URL}/${GITHUB_REPOSITORY}.git"
  git -C "$PR_DIR" fetch --no-tags upstream main
  git -C "$PR_DIR" checkout FETCH_HEAD

  if [ "$MAIN_BASELINE_OPTIONAL" = "true" ] && [ ! -d "$BENCHMARKS_DIR/$TARGET" ]; then
    echo "$TARGET does not exist on main yet; skipping."
  else
    swift package --package-path "$BENCHMARKS_DIR" \
      --allow-writing-to-directory "$BENCHMARKS_DIR/.benchmarkBaselines/" \
      benchmark baseline update main --target "$TARGET" --no-progress --quiet
    has_main_baseline=true
  fi
fi

# Back on the PR head for the comparison.
if [ "$has_main_baseline" = "true" ]; then
  git -C "$PR_DIR" checkout -
fi

if [ "$SKIP_MAIN_BASELINE" = "true" ]; then
  echo "Main baseline measurement is skipped for now; results show the PR baseline only." > "$COMPARE_FILE"
elif [ "$has_main_baseline" != "true" ]; then
  echo "No $TARGET baseline on main yet; it will be compared after this PR is merged." > "$COMPARE_FILE"
else
  swift package --package-path "$BENCHMARKS_DIR" benchmark baseline compare main pull_request \
    --format markdown \
    --no-progress \
    --quiet > "$COMPARE_FILE"
fi

if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  {
    echo "## $HEADING"
    cat "$COMPARE_FILE"
  } >> "$GITHUB_STEP_SUMMARY"
fi

if [ "$has_main_baseline" = "true" ]; then
  set +e
  swift package --package-path "$BENCHMARKS_DIR" benchmark baseline check main pull_request \
    --format markdown > "$CHECK_FILE"
  set -e
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    cat "$CHECK_FILE" >> "$GITHUB_STEP_SUMMARY"
  fi
fi

baselines=(pull_request)
if [ "$has_main_baseline" = "true" ]; then
  baselines=(main pull_request)
fi

swift package --package-path "$BENCHMARKS_DIR" \
  --allow-writing-to-directory "$DATA_DIR" \
  benchmark baseline read \
  "${baselines[@]}" \
  --target "$TARGET" \
  --format histogramPercentiles \
  --path "$DATA_DIR" \
  --quiet

# Plots are rendered with the trusted checkout's script; the data
# above is exported measurement data, not code.
files="$(python3 "$TRUSTED_DIR/Benchmarks/plot-benchmarks.py" "$DATA_DIR" "$PLOTS_DIR")"

table=""
: > "$ATTACH_FILE"
while IFS= read -r path; do
  [ -n "$path" ] || continue
  name="${path##*/}"
  printf '%s\n' "$name" >> "$ATTACH_FILE"
  table+="| $name |"$'\n'
  table+="| --- |"$'\n'
  table+="| ![]($name) |"$'\n\n'
done <<< "$files"

printf '%s' "$table" > "$TABLE_FILE"
