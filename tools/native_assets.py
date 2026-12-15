"""Measure scene setup on the same release binary in fresh headless processes."""
import json
import os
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
        if (row["ready_us"] <= 0 or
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
print("### Opening scene setup\n")
print("Six headless processes per strategy after warmup. Medians cover the main scene's "
      "ready callback, excluding process startup, GPU uploads and drawing.\n")
print("| Casting source | Ready ms | Static MiB | Loaded | Generated |")
print("|---|---:|---:|---:|---:|")
for mode, rows in data.items():
    ms = median(r["ready_us"] for r in rows)/1000
    # Godot release templates can omit the static allocation tracker.
    allocated = [r["static_bytes"] for r in rows]
    mib = f"{median(allocated)/1048576:.2f}" if min(allocated) > 0 else "Unavailable"
    print(f"| {mode} | {ms:.2f} | {mib} | {rows[0]['assets']} | {rows[0]['generated']} |")
print()
