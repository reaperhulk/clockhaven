"""Compare fixed-step drive timing and joint traces across two baked checkouts."""
import argparse
import json
from pathlib import Path
from statistics import median
import subprocess

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("baseline", type=Path, help="previous baked Godot project")
parser.add_argument("--runs", type=int, default=8, help="launches per revision")
parser.add_argument("--json", type=Path)
args = parser.parse_args()
if args.runs < 1:
    parser.error("runs must be positive")
projects = {"baseline": args.baseline.resolve(), "candidate": root}
for path in projects.values():
    if not (path / "frozen.scn").is_file():
        parser.error(f"Bake the skyline in {path} before comparing")
results = {k: [] for k in projects}
reference = None
for run in range(args.runs):
    for version in reversed(projects) if run % 2 else projects:
        # Run the same fixture against the project selected by cwd.
        command = ["godot", "--headless", "-s", str(root / "tests/drive_cost.gd")]
        log = subprocess.check_output(command, cwd=projects[version], text=True,
                                      stderr=subprocess.STDOUT, timeout=60)
        if "ERROR:" in log or "DRIVE " not in log:
            raise RuntimeError(log)
        data = json.loads(log.split("DRIVE ")[1].splitlines()[0])
        trace = {k: (v["values"], v["sha256"]) for k, v in data.items()}
        if reference is None:
            reference = trace
        if trace != reference:
            mismatches = [k for k in trace.keys() | reference.keys() if trace.get(k) != reference.get(k)]
            raise SystemExit(f"Drive motion changed in {version} run {run+1} for {mismatches}")
        results[version].append(data)
if args.json:
    args.json.write_text(json.dumps(results, indent=2) + "\n")
print("Matched", sum(n for n, _ in reference.values()), "joint values per launch")
for stage in reference:
    for version, entries in results.items():
        values = [median(e[stage][key] for e in entries) for key in ("median_us", "p95_us", "peak_us")]
        print(f"{stage:10} {version:10} median {values[0]:6.1f} us  p95 {values[1]:6.1f} us  peak {values[2]:8.1f} us")
