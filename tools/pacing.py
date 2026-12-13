"""Build the offline route comparison from the Godot timing traces."""
import csv
import html
import json
import os
from pathlib import Path
import re

folder = Path(os.environ["CAPTURE_DIR"])
template = Path(__file__).with_suffix(".html")
config = (template.parent.parent / "project.godot").read_text()
version = re.search(r'^config/version="([\d.]+)"', config, re.M).group(1)
runs = {}
with (folder / "pacing.csv").open() as stream:
    reader = csv.reader(stream)
    next(reader)
    for route, policy, delay, job, *numbers in reader:
        key = "|".join([route, policy, str(int(float(delay)))])
        stages = runs.setdefault(key, [])
        start, wait, lift, end, travel, gap = map(float, numbers)
        assert start >= (stages[-1][4] if stages else 6)
        assert min(wait, lift, travel, gap) >= 0
        assert abs(start + wait + lift - end) < 0.001 and gap <= wait + lift <= 80
        stages.append([html.escape(job), start, wait, lift, end, travel, gap])

assert len(runs) == 27
assert all(stages[-1][0] == "Eternal sun" for stages in runs.values())
payload = json.dumps(runs, separators=(",", ":"), allow_nan=False).replace("<", r"\u003c")
report = template.read_text().replace("VERSION", version).replace("DATA", payload)
(folder / "pacing.html").write_text(report)
