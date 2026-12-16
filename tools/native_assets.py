"""Measure casting strategies in fresh processes with the same game executable."""
import argparse
import json
import os
import platform
from pathlib import Path
from statistics import median
import subprocess
import sys

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("executable")
parser.add_argument("--flight", action="store_true", help="Read back the opening frame and move the camera for 48 frames")
options = parser.parse_args()
folder = Path(os.environ["CAPTURE_DIR"])
folder.mkdir(parents=True, exist_ok=True)
runs = 3 if options.flight else 6
data = {"Generated": [], "Wheels only": [], "Assets": []}
modes = list(data)
# Prime the executable cache once for each path, then balance launch order.
for pair in range(runs + 1):
    for mode in modes:
        args = [options.executable]
        env = os.environ.copy()
        if options.flight:
            args += ["--resolution", "1280x800", "--audio-driver", "Dummy", "--", "--asset-trial", "--asset-flight"]
            env.pop("FLIGHT_CAPTURE", None)
            if not pair:
                capture = folder / mode.replace(" ", "-").lower()
                capture.mkdir(exist_ok=True)
                env["FLIGHT_CAPTURE"] = str(capture)
        else:
            args += ["--headless", "--quit-after", "2", "--", "--asset-trial"]
        if mode == "Generated":
            args.append("--generate-wheels")
        elif mode == "Wheels only":
            args.append("--generate-parts")
        log = subprocess.check_output(args, text=True, stderr=subprocess.STDOUT, env=env, timeout=150 if options.flight else 30)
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
        if options.flight:
            line = next((line[7:] for line in log.splitlines() if line.startswith("FLIGHT ")), "")
            if not line:
                raise RuntimeError(log)
            flight = row["flight"] = json.loads(line)
            if (len(flight["frames"]) != 48 or flight["first_us"] <= row["engine_us"] or
                    flight["primitives"] <= 0 or flight["draws"] <= 0 or
                    flight["orbit_us"] != sum(f[0] for f in flight["frames"]) + flight["drain_us"]):
                raise ValueError(flight)
            elapsed = flight["first_us"] - row["engine_us"] + row["ready_us"]
            print(f"Round {pair} {mode} {elapsed/1000:.1f} ms from setup to image", file=sys.stderr, flush=True)
        if pair:
            data[mode].append(row)
    modes.append(modes.pop(0))

if len({r["generated"] + r["assets"] for rows in data.values() for r in rows}) != 1:
    raise ValueError("Different casting counts")
(folder / ("asset-flight.json" if options.flight else "asset-cost.json")).write_text(json.dumps(data, indent=2))
if options.flight:
    flights = [r["flight"] for rows in data.values() for r in rows]
    if len({(f["renderer"], f["resolution"], f["vsync"]) for f in flights}) != 1:
        raise ValueError("Different rendering configurations")
    first = flights[0]
    print(f"### Rendered opening on {platform.system()} {first['renderer']} at {first['resolution']}\n")
    print("Three launches per strategy after warmup. Times in ms. Setup and first image are timed "
          "from the scene ready callback. The first image includes pixel readback. "
          "The camera moves over the next 48 frames. Each column shows the median across launches.\n")
    print("| Casting source | Setup | First image | Orbit total | Frame median | Frame p95 | Update p95 |")
    print("|---|---:|---:|---:|---:|---:|---:|")
    for mode, rows in data.items():
        stats = []
        for row in rows:
            f = row["flight"]
            frames, updates = map(sorted, zip(*f["frames"]))
            # Nearest-rank 95th percentile of 48 intervals.
            stats.append((row["ready_us"], f["first_us"] - row["engine_us"] + row["ready_us"],
                          f["orbit_us"], median(frames), frames[45], updates[45]))
        print(f"| {mode} | " + " | ".join(f"{median(col)/1000:.2f}" for col in zip(*stats)) + " |")
    print()
    for shot in ("first.png", "orbit.png"):
        captures = [folder / mode.replace(" ", "-").lower() / shot for mode in data]
        if any(not p.is_file() or not p.stat().st_size for p in captures):
            raise ValueError(f"Missing {shot}")
        same = len({p.read_bytes() for p in captures}) == 1
        print(f"- {shot} " + ("matched byte for byte." if same else "differs across warmup captures. Inspect the PNGs."))
    sites = [f["sites"] for f in flights]
    if min(sites) == max(sites):
        print(f"- All runs had {sites[0]} northern sites ready at the last frame.")
    else:
        print(f"- Preparation differed across launches. Completed sites ranged from {min(sites)} to {max(sites)}.")
    workload = {(f["primitives"], f["draws"]) for f in flights}
    if len(workload) == 1:
        print(f"- The last frame had {first['primitives']} primitives and {first['draws']} draw calls in every run.")
    else:
        print("- Final draw counts differ. Inspect the traces before comparing timings.")
    print("- Frame intervals include engine and presentation waits. Update time includes camera and scene preparation.\n")
    sys.exit(0)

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
