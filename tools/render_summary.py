"""Summarize the native release benchmark without enforcing noisy time limits."""
import json
import math
import os
from statistics import mean, median
from pathlib import Path

folder = Path(os.environ["CAPTURE_DIR"])
data = json.loads((folder / "render.json").read_text())
print("### Apple silicon release benchmark")
print(f"\n{data['renderer']} · {data['api']} · {data['resolution']} · "
      f"{data['frames']} frames after {data['warmup']} warmup frames per stage\n")
print("| Kingdom | Median ms | p95 ms | Draw calls | Primitives | Casting vertices | Attribute bytes |")
print("|---|---:|---:|---:|---:|---:|---:|")
stages = ["start", "construction", "complete"]
if "dawn_gate" in data["stages"]:
    stages.append("dawn_gate")
if "northreach" in data["stages"]:
    stages.append("northreach")
for name in stages:
    row = data["stages"][name]
    if not all(math.isfinite(value) and value > 0 for value in row.values()):
        raise ValueError(f"Invalid benchmark measurements for {name}")
    if (folder / f"{name}.png").stat().st_size < 10000:
        raise ValueError(f"Empty screenshot for {name}")
    print(f"| {name} | {row['median_ms']:.2f} | {row['p95_ms']:.2f} | "
          f"{row['draw_calls']} | {row['primitives']} | {row.get('casting_vertices', '—')} | {row.get('attribute_bytes', '—')} |")
print("\nGeometry counts include each visible ArrayMesh instance before camera culling. Attribute bytes cover color, UVs and custom channels.")
print("\nWall-clock frame intervals on the hosted runner. Hardware and scheduling vary.")

print("\n### Longest frame in each stage")
print("\n| Stage | Frame | Total ms | Game update ms | Outside draw and update ms | Draw ms | Frames ≥2× median |")
print("|---|---:|---:|---:|---:|---:|---:|")
for stage in stages:
    intervals = data["intervals_us"][stage]
    if len(intervals) != data["frames"]:
        raise ValueError(f"Incomplete frame trace for {stage}")
    for row in intervals:
        parts = [row[key] for key in ("update", "outside", "draw")]
        if (any(type(us) is not int or us < 0 for us in parts)
                or sum(parts) != row["total"] or row["total"] <= 0):
            raise ValueError(f"Invalid frame intervals for {stage}: {row}")
    times = sorted(row["total"] for row in intervals)
    n = len(times)
    twice_median = times[(n-1)//2] + times[n//2]
    metrics = data["stages"][stage]
    if (not math.isclose(twice_median/2000, metrics["median_ms"])
            or not math.isclose(times[math.ceil(0.95*n)-1]/1000, metrics["p95_ms"])):
        raise ValueError(f"Frame trace disagrees with stage statistics for {stage}")
    index, worst = max(enumerate(intervals, 1), key=lambda item: item[1]["total"])
    count = sum(t >= twice_median for t in times)
    line = (f"{stage} | {index} | {worst['total']/1000:.3f} | {worst['update']/1000:.3f} | "
            f"{worst['outside']/1000:.3f} | {worst['draw']/1000:.3f} | {count} / {n}")
    print(f"| {line} |")

print("\nFrame numbers exclude warmup. Draw spans the rendering server’s pre-draw and post-draw "
      "signals. Outside includes the rest of the engine loop and may include presentation waits. "
      "All columns measure elapsed time. They cannot isolate GPU execution. "
      "See intervals_us in render.json for every frame in order.")

print("\n### Where the slowest frames spent time")
print("\n| Stage | Slowest 5% | Mean ms | Game update ms | Outside ms | Draw ms | Longest streak ≥2× median |")
print("|---|---:|---:|---:|---:|---:|---:|")
for stage in stages:
    frames = data["intervals_us"][stage]
    slow = sorted(frames, key=lambda row: -row["total"])[:math.ceil(len(frames)*0.05)]
    columns = [mean(row[key] for row in slow)/1000 for key in ("total","update","outside","draw")]
    threshold = 2000*data["stages"][stage]["median_ms"]
    streak = longest = 0
    for row in frames:
        streak = streak+1 if row["total"] >= threshold else 0
        longest = max(longest, streak)
    timings = " | ".join(f"{value:.3f}" for value in columns)
    print(f"| {stage} | {len(slow)} | {timings} | {longest} |")
print("\nTimes are means over the same slow frames in each row. Streaks use the full recording.")

if "profile" in data:
    profile = data["profile"]
    modes = ["full", "separate_bridges", "all_dials", "fine_trim", "no_roof_wheels", "no_grain", "no_sky", "msaa_2x", "no_msaa", "hud_only"]
    rows = profile["runs"]
    # Keep profiles from releases before the independent instance pass readable.
    labels = ["Full", "Separate bridge draws", "Draw hidden clock gears", "Full wheel detail", "Without roof wheels", "Without grain", "Without sky", "2× MSAA", "Without MSAA", "HUD only"]
    # Before 0.11.29 the Full pass used instances. Keep signed differences
    # consistent across the switch to individual draws in the shipping game.
    grouping_default = any(row["mode"] == "separate_repeats" for row in rows)
    alternate = "separate_repeats" if grouping_default else "grouped_repeats"
    if any(row["mode"] == alternate for row in rows):
        modes.insert(2, alternate)
        label = "Separate" if grouping_default else "Grouped"
        labels.insert(2, f"{label} clock, workshop and district draws")
    if [row["mode"] for row in rows] != modes + modes[::-1]:
        raise ValueError("Incomplete render comparison")
    for row in rows:
        if not all(math.isfinite(row[key]) and row[key] > 0 for key in ("median_ms", "p95_ms")):
            raise ValueError(f"Invalid timing in {row}")
    print("\n### Fixed camera, completed kingdom")
    print(f"\n{profile['frames']} frames per mode after {profile['warmup']} warmup frames. "
          "The second pass reverses the order. Each column shows the median frame interval.\n")
    print("| Mode | Forward ms | Reverse ms |")
    print("|---|---:|---:|")
    for i, name in enumerate(labels):
        print(f"| {name} | {rows[i]['median_ms']:.2f} | {rows[-1-i]['median_ms']:.2f} |")
    print("\nCompare each mode with Full in the same column. Differences between Full readings "
          "indicate runner drift. Savings from separate modes can overlap.")
    for sweep in (rows[:len(modes)], rows[len(modes):]):
        by_mode = {row["mode"]: row for row in sweep}
        full, uncull = by_mode["full"], by_mode["all_dials"]
        if not full["matches_reference"] or not uncull["matches_reference"]:
            raise ValueError("Rear clock gear culling changed the rendered pose")
        separate = by_mode["separate_bridges"]
        bridge_savings = separate["draw_calls"] - full["draw_calls"]
        if bridge_savings <= 0 or separate["primitives"] != full["primitives"] or not separate["matches_reference"]:
            raise ValueError("Bridge batching must save draws with identical geometry and pixels")
        if alternate in by_mode:
            other = by_mode[alternate]
            extra_savings = (other["draw_calls"] - full["draw_calls"]) * (1 if grouping_default else -1)
            if extra_savings <= 0 or other["primitives"] != full["primitives"] or not other["matches_reference"]:
                raise ValueError("Grouping repeated parts must save draws with identical geometry and pixels")
        fine, bare = by_mode["fine_trim"], by_mode["no_roof_wheels"]
        trim_saved = fine["primitives"] - full["primitives"]
        roof_cost = full["primitives"] - bare["primitives"]
        calls = full["draw_calls"] - bare["draw_calls"]
        if roof_cost <= 0 or calls <= 0 or trim_saved < 0:
            raise ValueError("Invalid wheel comparison")
        if data["resolution"] == "(1280, 800)" and trim_saved == 0:
            raise ValueError("Distant wheel detail never engaged")
        if fine["changed"] > fine["pixel_count"] * 0.005 or fine["strong"] > fine["pixel_count"] * 0.0005:
            raise ValueError("Distant wheel geometry changed too many pixels")
        saved = uncull["primitives"] - full["primitives"]
        if saved <= 0:
            raise ValueError("No hidden clock geometry was removed")
    print(f"\nGrouping bridge parts saved {bridge_savings} draws with identical pixels in both passes.")
    if alternate in modes:
        print(f"\nGrouping matching clock, workshop and district parts saved {extra_savings} additional draws with identical pixels in both passes.")
    print(f"\nSkipping hidden clock gears saved {saved:,} primitives with identical pixels in both passes.")
    print(f"\nDistant wheel geometry saved {trim_saved:,} primitives. {fine['changed']:,} pixels changed, "
          f"including {fine['strong']:,} with an RGB channel difference over 32.")
    print(f"\nThe two workshop roofs contribute {calls} wheel draws and {roof_cost:,} wheel primitives.")
    if all(row["matches_reference"] for row in rows if row["mode"] == "msaa_2x"):
        print("\n2× and 4× MSAA rendered identical images in both passes.")

if data.get("profile", {}).get("pairs") is not None:
    pairs = data["profile"]["pairs"]
    if [row["mode"] for row in pairs] != ["full", alternate, alternate, "full"] * 3:
        raise ValueError("Missing alternating instance comparisons")
    deltas, updates = [], []
    for i in range(0, len(pairs), 2):
        by_mode = {row["mode"]: row for row in pairs[i:i+2]}
        grouped = by_mode["full" if grouping_default else alternate]
        separate = by_mode[alternate if grouping_default else "full"]
        if grouped["primitives"] != separate["primitives"] or separate["draw_calls"] - grouped["draw_calls"] != extra_savings:
            raise ValueError("The paired benchmark changed geometry or draw counts")
        deltas.append(grouped["median_ms"] - separate["median_ms"])
        updates.append(grouped["update_ms"] - separate["update_ms"])
    print(f"\nMatching parts rendered faster in {sum(d < 0 for d in deltas)}/6 alternating pairs. "
          f"Median grouped minus separate was {median(deltas):+.3f} ms per frame "
          f"and {median(updates):+.3f} ms for the game update alone.")
    print("Frame differences in ms by pair " + ", ".join(f"{d:+.3f}" for d in deltas))
