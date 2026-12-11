#!/usr/bin/env bash
set -euo pipefail

: "${MESSAGE:?message is required}"
: "${REPOSITORY:?repository context is required}"
: "${PR_NUMBER:?pull request number is required}"

# Build the marker embedded as an HTML comment. It is invisible in rendered
# Markdown but lets later runs find the comment this action posted.
marker="<!-- actions-comment-pull-request"
if [[ -n "${COMMENT_KEY:-}" ]]; then
  marker+=":${COMMENT_KEY}"
fi
marker+=" -->"

body="${MESSAGE}"$'\n\n'"${marker}"

# Escape the marker for use inside a jq string literal.
jq_marker="${marker//\\/\\\\}"
jq_marker="${jq_marker//\"/\\\"}"

# Walk the comment pages and stop at the first comment whose body contains the
# marker. Each page yields "<item count><TAB><first matched id>".
existing_id=""
page=1
per_page=100
while :; do
  page_info="$(
    gh api "repos/${REPOSITORY}/issues/${PR_NUMBER}/comments?per_page=${per_page}&page=${page}" \
      --jq "[length, (first(.[] | select(.body | contains(\"${jq_marker}\")) | .id) // \"\")] | @tsv"
  )"
  IFS=$'\t' read -r page_count page_id <<< "${page_info}"

  if [[ -n "${page_id}" ]]; then
    existing_id="${page_id}"
    break
  fi
  # A short page means this was the last one.
  if (( page_count < per_page )); then
    break
  fi
  page=$((page + 1))
done

if [[ -n "${existing_id}" ]]; then
  # No gh subcommand can delete a specific comment, so use the REST API.
  gh api \
    --method DELETE \
    "repos/${REPOSITORY}/issues/comments/${existing_id}"
fi

# Build --attach arguments from the newline-separated attach input.
attach_args=()
while IFS= read -r path; do
  path="${path%$'\r'}"
  [[ -z "${path}" ]] && continue
  attach_args+=(--attach "${path}")
done <<< "${ATTACH:-}"

# Create a new comment.
gh pr comment "${PR_NUMBER}" \
  --repo "${REPOSITORY}" \
  --body "${body}" \
  ${attach_args[@]+"${attach_args[@]}"}
