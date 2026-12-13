"""Summarize the native release benchmark without enforcing noisy time limits."""
import json
import math
import os
from pathlib import Path

folder = Path(os.environ["CAPTURE_DIR"])
data = json.loads((folder / "render.json").read_text())
print("### Apple silicon release benchmark")
print(f"\n{data['renderer']} · {data['api']} · {data['resolution']} · "
      f"{data['frames']} frames after {data['warmup']} warmup frames per stage\n")
print("| Kingdom | Median ms | p95 ms | Draw calls | Primitives |")
print("|---|---:|---:|---:|---:|")
for name in ("start", "construction", "complete"):
    row = data["stages"][name]
    if not all(math.isfinite(value) and value > 0 for value in row.values()):
        raise ValueError(f"Invalid benchmark measurements for {name}")
    if (folder / f"{name}.png").stat().st_size < 10000:
        raise ValueError(f"Empty screenshot for {name}")
    print(f"| {name} | {row['median_ms']:.2f} | {row['p95_ms']:.2f} | "
          f"{row['draw_calls']} | {row['primitives']} |")
print("\nWall-clock frame intervals on the hosted runner. Hardware and scheduling vary.")

if "profile" in data:
    profile = data["profile"]
    modes = ["full", "all_dials", "fine_trim", "no_roof_wheels", "no_grain", "no_sky", "msaa_2x", "no_msaa", "hud_only"]
    rows = profile["runs"]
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
    for i, name in enumerate(("Full", "Draw hidden clock gears", "Full wheel trim", "Without roof wheels", "Without grain", "Without sky", "2× MSAA", "Without MSAA", "HUD only")):
        print(f"| {name} | {rows[i]['median_ms']:.2f} | {rows[-1-i]['median_ms']:.2f} |")
    print("\nCompare each mode with Full in the same column. Differences between Full readings "
          "indicate runner drift. Savings from separate modes can overlap.")
    for sweep in (rows[:len(modes)], rows[len(modes):]):
        by_mode = {row["mode"]: row for row in sweep}
        full, uncull = by_mode["full"], by_mode["all_dials"]
        if not full["matches_reference"] or not uncull["matches_reference"]:
            raise ValueError("Rear clock gear culling changed the rendered pose")
        fine, bare = by_mode["fine_trim"], by_mode["no_roof_wheels"]
        trim_saved = fine["primitives"] - full["primitives"]
        roof_cost = full["primitives"] - bare["primitives"]
        calls = full["draw_calls"] - bare["draw_calls"]
        if roof_cost <= 0 or calls <= 0 or trim_saved < 0:
            raise ValueError("Invalid wheel comparison")
        if data["resolution"] == "(1280, 800)" and trim_saved == 0:
            raise ValueError("Distant wheel detail never engaged")
        if fine["changed"] > fine["pixel_count"] * 0.005 or fine["strong"] > fine["pixel_count"] * 0.0005:
            raise ValueError("Distant wheel trim changed too many pixels")
        saved = uncull["primitives"] - full["primitives"]
        if saved <= 0:
            raise ValueError("No hidden clock geometry was removed")
    print(f"\nSkipping hidden clock gears saved {saved:,} primitives with identical pixels in both passes.")
    print(f"\nDistant trim saved {trim_saved:,} primitives. {fine['changed']:,} pixels changed, "
          f"including {fine['strong']:,} with an RGB channel difference over 32.")
    print(f"\nThe two workshop roofs contribute {calls} wheel draws and {roof_cost:,} wheel primitives.")
    if all(row["matches_reference"] for row in rows if row["mode"] == "msaa_2x"):
        print("\n2× and 4× MSAA rendered identical images in both passes.")
