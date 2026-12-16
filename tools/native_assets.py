"""Measure scene setup on the same release binary in fresh headless processes."""
import json
import os
import platform
from pathlib import Path
from statistics import median
import subprocess
import sys

data = {"Generated": [], "Wheels only": [], "Assets": []}
modes = list(data)
# Prime the executable cache once for each path, then balance launch order.
for pair in range(7):
    for mode in modes:
        args = [sys.argv[1], "--headless", "--quit-after", "2", "--", "--asset-trial"]
        if mode == "Generated":
            args.append("--generate-wheels")
        elif mode == "Wheels only":
            args.append("--generate-parts")
        log = subprocess.check_output(args, text=True, stderr=subprocess.STDOUT, timeout=30)
        report = next((line[9:] for line in log.splitlines() if line.startswith("CASTINGS ")), "")
        if not report or "ERROR:" in log:
            raise RuntimeError(log)
        row = json.loads(report)
        hits, made = row["assets"], row["generated"]
        if (not 0 < row["ready_us"] <= row["engine_us"] or
                (mode == "Generated" and (not made or hits)) or
                (mode == "Wheels only" and not (made and hits)) or
                (mode == "Assets" and (not hits or made))):
            raise ValueError(row)
        if pair:
            data[mode].append(row)
    modes.append(modes.pop(0))

if len({r["generated"] + r["assets"] for rows in data.values() for r in rows}) != 1:
    raise ValueError("Different casting counts")
folder = Path(os.environ["CAPTURE_DIR"])
(folder / "asset-cost.json").write_text(json.dumps(data, indent=2))
print(f"### Opening scene setup on {platform.system()} {platform.machine()}\n")
print("Six headless processes per strategy after warmup. Both medians end at scene setup. "
      "Engine time starts at Godot timer initialization and includes scene setup. "
      "Setup covers the main scene ready callback. Neither measures OS launch, GPU uploads or drawing.\n")
print("| Casting source | Engine ms | Setup ms | Static MiB | Loaded | Generated |")
print("|---|---:|---:|---:|---:|---:|")
for mode, rows in data.items():
    engine = median(r["engine_us"] for r in rows)/1000
    ms = median(r["ready_us"] for r in rows)/1000
    # Godot release templates can omit the static allocation tracker.
    allocated = [r["static_bytes"] for r in rows]
    mib = f"{median(allocated)/1048576:.2f}" if min(allocated) > 0 else "Unavailable"
    print(f"| {mode} | {engine:.2f} | {ms:.2f} | {mib} | {rows[0]['assets']} | {rows[0]['generated']} |")
print()
