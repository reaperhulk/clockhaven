"""Run two imported Godot projects on one display, alternating the launch order."""
import argparse
import json
import os
from pathlib import Path
from statistics import median
import subprocess
import sys
from tempfile import TemporaryDirectory

from compare_gallery import compare


def measure(project, folder, godot):
    folder.mkdir()
    wrapper = Path(__file__).with_name("check_godot.py").resolve()
    with TemporaryDirectory() as saves, (folder / "engine.log").open("w") as log:
        cmd = [sys.executable, str(wrapper), "--expect", "PASS: render", godot,
               "--audio-driver", "Dummy", "--script", "tests/render.gd"]
        env = dict(os.environ, CAPTURE_DIR=str(folder), XDG_DATA_HOME=saves)
        result = subprocess.run(cmd, cwd=project, env=env, stdout=log, stderr=subprocess.STDOUT)
    if result.returncode:
        raise SystemExit((folder / "engine.log").read_text())
    return json.loads((folder / "render.json").read_text())


def run(args):
    root = args.output.resolve()
    root.mkdir(parents=True, exist_ok=False)
    reports = []
    for i, label in enumerate(("before", "after", "after", "before")):
        folder = root / f"{i+1}-{label}"
        print(f"Measuring {folder.name}", flush=True)
        data = measure(getattr(args, label), folder, args.godot)
        if i:
            for key in ("renderer", "api", "resolution", "vsync_mode", "frames", "warmup"):
                if reports[0][key] != data[key]:
                    raise SystemExit(f"Cannot compare runs with different {key}")
            changed = compare(root / "1-before", folder, None)
            if changed and (args.exact or label == "before"):
                raise SystemExit(f"{changed} pixels changed in {folder.name}")
        reports.append(data)
    print("Each delta is after minus before. Time is wall time in milliseconds.")
    for stage in ("start", "construction", "complete"):
        rows = [report["stages"][stage] for report in reports]
        print(stage)
        for metric in ("draw_calls", "primitives", "casting_vertices", "attribute_bytes", "median_ms", "p95_ms"):
            if not all(metric in row for row in rows):
                continue
            a, b, c, d = (row[metric] for row in rows)
            first, second = b - a, c - d
            print(f"  {metric:18} {a:g} -> {b:g} | {d:g} -> {c:g} | "
                  f"paired delta {median([first, second]):+.3f} | baseline drift {d-a:+.3f}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    parser.add_argument("output", type=Path, help="new directory for traces and images")
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--exact", action="store_true", help="require matching pixels throughout")
    run(parser.parse_args())
