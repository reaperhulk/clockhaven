"""Measure scene setup on the same release binary in fresh headless processes."""
import json
import os
from pathlib import Path
from statistics import median
import subprocess
import sys

data = {"Generated": [], "Assets": []}
# Prime the executable cache once for each path, then balance launch order.
for pair in range(7):
    for mode in list(data)[::1 if pair % 2 else -1]:
        args = [sys.argv[1], "--headless", "--quit-after", "2", "--", "--asset-trial"]
        if mode == "Generated":
            args.append("--generate-wheels")
        log = subprocess.check_output(args, text=True, stderr=subprocess.STDOUT, timeout=30)
        report = next((line[9:] for line in log.splitlines() if line.startswith("CASTINGS ")), "")
        if not report or "ERROR:" in log:
            raise RuntimeError(log)
        row = json.loads(report)
        want, other = ("assets", "generated") if mode == "Assets" else ("generated", "assets")
        if row[want] <= 0 or row[other] != 0 or row["ready_us"] <= 0:
            raise ValueError(row)
        if pair:
            data[mode].append(row)

if {r["generated"] for r in data["Generated"]} != {r["assets"] for r in data["Assets"]}:
    raise ValueError("Different casting counts")
folder = Path(os.environ["CAPTURE_DIR"])
(folder / "asset-cost.json").write_text(json.dumps(data, indent=2))
print("### Opening scene setup\n")
print("Six headless processes per strategy after warmup. Medians cover the main scene's "
      "ready callback, excluding process startup, GPU uploads and drawing.\n")
print("| Wheel source | Ready ms | Static MiB | Profile requests |")
print("|---|---:|---:|---:|")
for mode, rows in data.items():
    ms = median(r["ready_us"] for r in rows)/1000
    mib = median(r["static_bytes"] for r in rows)/1048576
    print(f"| {mode} | {ms:.2f} | {mib:.2f} | {rows[0]['assets']+rows[0]['generated']} |")
print()
