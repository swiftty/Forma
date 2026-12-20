#!/usr/bin/env python3
"""Render SVG percentile plots from swift-benchmark exports.

Usage:
    1. Capture the baselines (runs the benchmarks and stores the results under
       Benchmarks/.benchmarkBaselines; run each on the matching checkout):
       swift package --package-path Benchmarks \
           --allow-writing-to-directory Benchmarks/.benchmarkBaselines/ \
           benchmark baseline update pull_request --target FormaEncoderBenchmark \
           --no-progress --quiet
       swift package --package-path Benchmarks \
           --allow-writing-to-directory Benchmarks/.benchmarkBaselines/ \
           benchmark baseline update main --target FormaEncoderBenchmark \
           --no-progress --quiet
    2. Export the percentiles from the stored baselines:
       swift package --package-path Benchmarks benchmark baseline read \
           main pull_request --format histogramPercentiles --path <data-dir>
    3. Render:
       python3 Benchmarks/plot-benchmarks.py <data-dir> Benchmarks/Plots

The script pairs Forma, Foundation and Serialization results that exercise the
same data (e.g. "Forma intDictionary" with "Foundation intDictionary" and
"Serialization intDictionary") and draws them in the same panel. When several
baselines are exported, the pull_request lines are solid and the main lines
dashed. Each panel carries its own p50 summary.
Output per section: decode.svg / encode.svg for the wall clock metric plus
decode-<metric>.svg / encode-<metric>.svg for the other metrics.
"""

import math
import os
import re
import sys

FORMA_COLOR = "#2563eb"
FOUNDATION_COLOR = "#ea580c"
SERIALIZATION_COLOR = "#16a34a"
FASTER_COLOR = "#059669"
SLOWER_COLOR = "#dc2626"

TEXT = "#111827"
MUTED = "#6b7280"
GRID = "#e5e7eb"
AXIS = "#9ca3af"
PANEL_BG = "#ffffff"
PAGE_BG = "#ffffff"

FONT = (
    "-apple-system, BlinkMacSystemFont, 'Segoe UI', Helvetica, Arial, sans-serif"
)

IMPL_PREFIXES = {
    "FormaDecoderBenchmark": [
        ("Forma", "Forma_"),
        ("Foundation", "Foundation_"),
        ("Serialization", "Serialization_"),
    ],
    "FormaEncoderBenchmark": [
        ("Forma", "FormaEncoder_"),
        ("Foundation", "Foundation_"),
        ("Serialization", "Serialization_"),
    ],
}

IMPL_COLORS = {
    "Forma": FORMA_COLOR,
    "Foundation": FOUNDATION_COLOR,
    "Serialization": SERIALIZATION_COLOR,
}

# Left-to-right legend order. Panels draw the implementations in reverse so
# Forma stays on top.
IMPL_ORDER = ["Forma", "Foundation", "Serialization"]

SECTION_TITLES = {
    "FormaDecoderBenchmark": "Decode performance",
    "FormaEncoderBenchmark": "Encode performance",
}

# Metrics exported from the baseline, in output order. The names must match
# the metric identifiers embedded in the export file names.
METRICS = ["wallClock", "cpuTotal", "mallocCountTotal", "throughput"]

METRIC_NAMES = {
    "wallClock": "Time (wall clock)",
    "cpuTotal": "Time (total CPU)",
    "mallocCountTotal": "Malloc (total)",
    "throughput": "Throughput",
}

# Throughput is a rate, so a higher value is better; all other metrics are
# durations or counts where a lower value is better.
BIGGER_IS_BETTER = {"throughput"}

# Keep decode.svg / encode.svg as the wall clock output and suffix the rest.
METRIC_FILE_SUFFIX = {
    "wallClock": "-wallClock",
    "cpuTotal": "-cpuTotal",
    "mallocCountTotal": "-mallocCountTotal",
    "throughput": "-throughput",
}

# Baselines exported together are drawn in the same panel. The pull_request
# baseline is the code under test and is drawn first (solid line); main is the
# reference and is drawn dashed.
BASELINE_ORDER = ["pull_request", "main"]


def baseline_rank(name):
    if name in BASELINE_ORDER:
        return (BASELINE_ORDER.index(name), name)
    return (len(BASELINE_ORDER), name)


def line_dash(baseline):
    if baseline == "pull_request":
        return None
    if baseline == "main":
        return "5 3"
    return "2 3"


def esc(text):
    return (
        text.replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
        .replace('"', "&quot;")
    )


def fmt_value(value):
    if value >= 1000:
        return f"{value:,.0f}"
    if value >= 100:
        return f"{value:.0f}"
    if value >= 10:
        return f"{value:.0f}"
    if value >= 1:
        return f"{value:.1f}".rstrip("0").rstrip(".")
    return f"{value:.3g}"


def fmt_ratio(ratio):
    if ratio >= 10:
        return f"{ratio:.0f}x"
    return f"{ratio:.2f}".rstrip("0").rstrip(".") + "x"


def display_name(key):
    return key.replace("_", " ")


def parse_export(path):
    match = re.match(
        r"(?P<base>.+?)\.(?P<target>[^.]+)\.(?P<bench>[^.]+)"
        r"\.(?P<metric>[^.]+)\.histogram\.percentiles\.tsv$",
        os.path.basename(path),
    )
    if not match:
        return None
    metric = match.group("metric")
    if metric not in METRICS:
        return None
    target = match.group("target")
    if target not in IMPL_PREFIXES:
        return None
    bench = match.group("bench")
    for impl, prefix in IMPL_PREFIXES[target]:
        if bench.startswith(prefix):
            key = bench[len(prefix) :]
            break
    else:
        return None

    with open(path, encoding="utf-8") as handle:
        lines = handle.read().splitlines()
    # Header: "Percentile<TAB><metric description> (<unit>) *"; some metrics
    # (e.g. Malloc (total)) have no unit at all.
    header = lines[0].split("\t", 1)[-1]
    rest = header.replace(METRIC_NAMES[metric], "", 1)
    unit_matches = re.findall(r"\(([^()]*)\)", rest)
    unit = unit_matches[-1] if unit_matches else ""
    values = {}
    for line in lines[1:]:
        if not line.strip():
            continue
        percentile, value = line.split("\t")
        values[int(percentile)] = float(value)
    return target, key, impl, match.group("base"), metric, unit, values


def load(data_dir):
    groups = {}
    for name in sorted(os.listdir(data_dir)):
        if not name.endswith(".histogram.percentiles.tsv"):
            continue
        parsed = parse_export(os.path.join(data_dir, name))
        if parsed is None:
            continue
        target, key, impl, baseline, metric, unit, values = parsed
        entry = groups.setdefault((target, key), {"metrics": {}})
        metric_entry = entry["metrics"].setdefault(
            metric, {"unit": unit, "baselines": {}}
        )
        metric_entry["baselines"].setdefault(baseline, {})[impl] = values
    return groups


def nice_step(span, target=5):
    raw = span / target
    magnitude = 10 ** math.floor(math.log10(raw))
    for multiple in (1, 2, 2.5, 5, 10):
        if raw <= multiple * magnitude:
            return multiple * magnitude
    return 10 * magnitude


def linear_ticks(lo, hi):
    span = hi - lo
    step = nice_step(span, 5)
    start = math.ceil(lo / step) * step
    ticks = []
    value = start
    while value <= hi + step * 1e-9:
        ticks.append(value)
        value += step
    return ticks


def log_ticks(lo, hi):
    ticks = []
    decade = 10 ** math.floor(math.log10(lo))
    while decade <= hi * 1.0000001:
        for multiple in (1, 2, 5):
            value = multiple * decade
            if lo * 0.999 <= value <= hi * 1.001:
                ticks.append(value)
        decade *= 10
    return ticks


def render_panel(x, y, width, height, title, metric_name, unit, bigger_is_better, series):
    """series: list of (label, baseline, color, values dict percentile -> value)."""
    left, right, bottom = 66, 18, 40

    # One p50 speedup per baseline and reference implementation, e.g.
    # "Forma 3.4x vs Foundation (pull_request) - 2.1x vs Serialization".
    pairs = {}
    for label, baseline, _, values in series:
        pairs.setdefault(baseline, {})[label] = values
    summary_lines = []
    for baseline in sorted(pairs, key=baseline_rank):
        impls = pairs[baseline]
        forma = impls.get("Forma")
        if not forma or not forma.get(50):
            continue
        baseline_label = (
            f'<tspan fill="{MUTED}"> ({esc(baseline)})</tspan>'
            if len(pairs) > 1
            else ""
        )
        spans = []
        for reference in IMPL_ORDER[1:]:
            reference_values = impls.get(reference)
            if not reference_values or not reference_values.get(50):
                continue
            if bigger_is_better:
                ratio = forma[50] / reference_values[50]
            else:
                ratio = reference_values[50] / forma[50]
            color = FASTER_COLOR if ratio >= 1 else SLOWER_COLOR
            spans.append(
                f'<tspan font-weight="600" fill="{color}">{fmt_ratio(ratio)}</tspan>'
                + f'<tspan fill="{MUTED}"> vs {esc(reference)}</tspan>'
            )
        if spans:
            summary_lines.append(" · ".join(spans) + baseline_label)

    # Each summary line needs its own row above the plot.
    top = 62 + max(0, len(summary_lines) - 1) * 13
    plot_w = width - left - right
    plot_h = height - top - bottom

    all_values = [v for _, _, _, values in series for v in values.values()]
    lo_value = min(all_values)
    hi_value = max(all_values)

    use_log = hi_value / max(lo_value, 1e-9) > 10 and lo_value > 0
    if use_log:
        lo = 10 ** math.floor(math.log10(lo_value))
        hi = 10 ** math.ceil(math.log10(hi_value))
        ticks = log_ticks(lo, hi)
        scale = lambda v: top + plot_h * (
            1 - (math.log10(max(v, lo)) - math.log10(lo)) / (math.log10(hi) - math.log10(lo))
        )
    else:
        lo = 0.0
        hi = hi_value * 1.08
        ticks = linear_ticks(lo, hi)
        if ticks:
            hi = max(hi, ticks[-1])
        scale = lambda v: top + plot_h * (1 - (v - lo) / (hi - lo))

    x_scale = lambda p: left + plot_w * p / 100.0

    parts = []
    parts.append(
        f'<g><rect x="{x}" y="{y}" width="{width}" height="{height}" rx="10" '
        f'fill="{PANEL_BG}" stroke="{GRID}"/>'
    )
    parts.append(
        f'<text x="{x + 18}" y="{y + 26}" font-size="14" font-weight="600" '
        f'fill="{TEXT}">{esc(title)}</text>'
    )

    # One p50 speedup per baseline and reference implementation, e.g.
    # "Forma 3.4x vs Foundation (pull_request) - 2.1x vs Serialization".
    for index, line in enumerate(summary_lines):
        prefix = "Forma " if index == 0 else ""
        suffix = " (p50)" if index == len(summary_lines) - 1 else ""
        parts.append(
            f'<text x="{x + 18}" y="{y + 45 + index * 13}" font-size="11" fill="{MUTED}">'
            f"{prefix}{line}{suffix}</text>"
        )

    # legend (line style per baseline is explained in the figure subtitle)
    legend_x = x + width - right
    for label in reversed(IMPL_ORDER):
        if not any(item[0] == label for item in series):
            continue
        color = IMPL_COLORS[label]
        text_width = 8 + len(label) * 6.2
        legend_x -= text_width
        parts.append(
            f'<line x1="{legend_x:.1f}" y1="{y + 21}" x2="{legend_x + 14:.1f}" '
            f'y2="{y + 21}" stroke="{color}" stroke-width="2.5"/>'
        )
        parts.append(
            f'<text x="{legend_x + 18:.1f}" y="{y + 25}" font-size="11" '
            f'fill="{MUTED}">{esc(label)}</text>'
        )
        legend_x -= 12

    gx0, gy0 = x + left, y + top
    gx1, gy1 = gx0 + plot_w, gy0 + plot_h

    for tick in ticks:
        ty = y + scale(tick)
        if ty < gy0 - 0.5 or ty > gy1 + 0.5:
            continue
        parts.append(
            f'<line x1="{gx0}" y1="{ty:.1f}" x2="{gx1}" y2="{ty:.1f}" '
            f'stroke="{GRID}" stroke-width="1"/>'
        )
        parts.append(
            f'<text x="{gx0 - 8}" y="{ty + 3.5:.1f}" font-size="10" '
            f'text-anchor="end" fill="{MUTED}">{fmt_value(tick)}</text>'
        )

    for percentile in (0, 25, 50, 75, 100):
        tx = x + x_scale(percentile)
        parts.append(
            f'<line x1="{tx:.1f}" y1="{gy1}" x2="{tx:.1f}" y2="{gy1 + 4}" '
            f'stroke="{AXIS}"/>'
        )
        parts.append(
            f'<text x="{tx:.1f}" y="{gy1 + 17}" font-size="10" '
            f'text-anchor="middle" fill="{MUTED}">p{percentile}</text>'
        )

    parts.append(
        f'<line x1="{gx0}" y1="{gy1}" x2="{gx1}" y2="{gy1}" stroke="{AXIS}"/>'
    )
    axis_label = f"{metric_name} ({unit})" if unit else metric_name
    parts.append(
        f'<text x="{x + 14}" y="{gy0 + plot_h / 2:.1f}" font-size="10" '
        f'fill="{MUTED}" text-anchor="middle" '
        f'transform="rotate(-90 {x + 14} {gy0 + plot_h / 2:.1f})">'
        f"{esc(axis_label)}{' - log scale' if use_log else ''}</text>"
    )

    for label, baseline, color, values in series:
        points = []
        for percentile in range(0, 101):
            if percentile not in values:
                continue
            px = x + x_scale(percentile)
            py = y + scale(values[percentile])
            points.append(f"{px:.1f},{py:.1f}")
        dash = line_dash(baseline)
        dash_attr = f' stroke-dasharray="{dash}" stroke-opacity="0.8"' if dash else ""
        parts.append(
            f'<polyline points="{" ".join(points)}" fill="none" stroke="{color}"'
            f'{dash_attr} stroke-width="2" stroke-linejoin="round" '
            f'stroke-linecap="round"/>'
        )

    parts.append("</g>")
    return "".join(parts)


def figure(width, height, title, subtitle, body):
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" '
        f'viewBox="0 0 {width} {height}" font-family="{FONT}" role="img">'
        f'<title>{esc(title)}</title>'
        f'<rect width="{width}" height="{height}" fill="{PAGE_BG}"/>'
        f'<text x="32" y="46" font-size="24" font-weight="700" fill="{TEXT}">'
        f"{esc(title)}</text>"
        f'<text x="32" y="70" font-size="13" fill="{MUTED}">{esc(subtitle)}</text>'
        f"{body}</svg>"
    )


def baseline_style_note(baselines):
    if len(baselines) <= 1:
        return ""
    if baselines == BASELINE_ORDER:
        return "solid: pull_request, dashed: main - "
    dashed = ", ".join(name for name in baselines if line_dash(name))
    return f"dashed: {dashed} - "


def section_svgs(target, entries):
    """Render one SVG per metric: [(file name, svg text), ...]."""
    outputs = []
    section_name = "decode" if target == "FormaDecoderBenchmark" else "encode"

    for metric in METRICS:
        metric_entries = [
            (key, entry["metrics"][metric])
            for key, entry in entries
            if metric in entry["metrics"]
        ]
        if not metric_entries:
            continue

        metric_name = METRIC_NAMES[metric]
        bigger_is_better = metric in BIGGER_IS_BETTER
        panels = []
        columns = 2
        panel_w, panel_h = 540, 300
        gap = 20
        rows = math.ceil(len(metric_entries) / columns)
        width = 32 * 2 + columns * panel_w + gap * (columns - 1)
        top = 92
        height = top + rows * panel_h + gap * (rows - 1) + 28

        for index, (key, metric_entry) in enumerate(metric_entries):
            column = index % columns
            row = index // columns
            px = 32 + column * (panel_w + gap)
            py = top + row * (panel_h + gap)
            series = []
            # Draw the reference baselines first so pull_request stays on top.
            baselines = sorted(
                metric_entry["baselines"].items(),
                key=lambda item: baseline_rank(item[0]),
                reverse=True,
            )
            for baseline, impls in baselines:
                for impl in reversed(IMPL_ORDER):
                    if impl in impls:
                        series.append((impl, baseline, IMPL_COLORS[impl], impls[impl]))
            panels.append(
                render_panel(
                    px,
                    py,
                    panel_w,
                    panel_h,
                    display_name(key),
                    metric_name,
                    metric_entry["unit"],
                    bigger_is_better,
                    series,
                )
            )

        baselines = sorted(
            {b for _, metric_entry in metric_entries for b in metric_entry["baselines"]},
            key=baseline_rank,
        )
        direction = "higher" if bigger_is_better else "lower"
        subtitle = (
            baseline_style_note(baselines)
            + f"{metric_name} - x: percentile p0-p100 - "
            + f"y: unit reported for each benchmark - {direction} is better - "
            + "chip: Forma vs Foundation/Serialization at p50"
        )
        outputs.append(
            (
                f"{section_name}{METRIC_FILE_SUFFIX[metric]}.svg",
                figure(
                    width,
                    height,
                    f"{SECTION_TITLES[target]} - {metric_name}",
                    subtitle,
                    "".join(panels),
                ),
            )
        )
    return outputs


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 1
    data_dir = sys.argv[1]
    out_dir = sys.argv[2] if len(sys.argv) > 2 else "."
    os.makedirs(out_dir, exist_ok=True)

    groups = load(data_dir)
    if not groups:
        print(f"no percentile exports found in {data_dir}", file=sys.stderr)
        return 1

    written = []
    for target in ("FormaDecoderBenchmark", "FormaEncoderBenchmark"):
        entries = sorted(
            [(key, entry) for (t, key), entry in groups.items() if t == target],
            key=lambda item: item[0].lower(),
        )
        if not entries:
            continue
        for name, svg in section_svgs(target, entries):
            path = os.path.join(out_dir, name)
            with open(path, "w", encoding="utf-8") as handle:
                handle.write(svg)
            written.append(path)

    for path in written:
        print(path)
    return 0


if __name__ == "__main__":
    sys.exit(main())
