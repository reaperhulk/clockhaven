"""Compare generated and prebuilt castings in independent, interleaved runs."""
import argparse
import json
from pathlib import Path
from statistics import median
import subprocess

strategies = ["GENERATE", "WHEELS", "LIBRARY", "INDIVIDUAL", "STAGED"]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("runs", nargs="?", type=int, default=8)
parser.add_argument("--opening", action="store_true", help="Time the first 180 updates with skyline preparation")
parser.add_argument("--json", type=Path, help="Write all samples for further analysis")
parser.add_argument("--modes", choices=strategies, nargs="+", default=strategies,
                    help="Rotate only the selected mesh sources")
args = parser.parse_args()
if len(set(args.modes)) != len(args.modes):
    parser.error("each mode must be unique")
if args.runs < 1:
    parser.error("runs must be positive")

modes = args.modes
samples = {k: [] for k in modes}
for n in range(args.runs):
    counts = {}
    for mode in modes:
        command = ["godot", "--headless", "--max-fps", "60", "-s", "tests/asset_cost.gd", "--", mode]
        if args.opening:
            command.append("--opening")
        log = subprocess.check_output(command, text=True, stderr=subprocess.STDOUT, timeout=45)
        if "ERROR:" in log or f"COST {mode} " not in log:
            raise RuntimeError(log)
        record = json.loads(log.split(f"COST {mode} ")[1].splitlines()[0])
        for stage, row in record.items():
            hits, made = row["hits"], row["generated"]
            if counts.setdefault(stage, hits + made) != hits + made:
                raise RuntimeError(f"{mode} requested different castings at {stage}")
            if mode == "GENERATE":
                valid = made > 0 and not hits
            elif mode == "WHEELS":
                valid = hits > 0 and made == row["parts"] > 0
            else:
                valid = hits > 0 and not made
            if not valid:
                raise RuntimeError(f"{mode} at {stage}: {row}. Bake with -- --compare first.")
        samples[mode].append(record)
    modes.append(modes.pop(0))

if args.json:
    args.json.write_text(json.dumps(samples, indent=2) + "\n")
for mode, records in samples.items():
    print(mode)
    for stage, row in records[0].items():
        def middle(key):
            return median(sample[stage][key] for sample in records)

        if stage == "opening":
            print(f"180 ticks   median {middle('median')/1000:.2f} ms  p95 {middle('p95')/1000:.2f} ms  "
                  f"peak {middle('peak')/1000:.2f} ms  skyline {middle('prep')/1000:.2f} ms total, ready frame {middle('ready'):g}")
            worst = [sample[stage]["worst"] for sample in records]
            print("  peak ticks (frame, step, update ms, preparation ms)")
            for tick in worst:
                print(f"  {tick['frame']:3}  {tick['step']:10}  {tick['update']/1000:6.2f}  {tick['prepare']/1000:6.2f}")
            for kind in sorted(row["steps"]):
                times = [sample[stage]["steps"][kind] for sample in records]
                print(f"  {kind:10s} {median(map(sum, times))/1000:6.2f} ms total  "
                      f"{median(map(max, times))/1000:6.2f} ms peak")
        else:
            print(f"{stage:10s} {middle('ms'):7.2f} ms  {middle('MiB'):6.2f} MiB  "
                  f"{row['hits']} hits / {row['generated']} generated")
