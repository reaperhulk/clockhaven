"""Replay four-second decisions with optional assists, using isolated saves."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile

from campaign_report import clock, read, title


def replay(folder):
    folder.mkdir(parents=True, exist_ok=True)
    trace = (folder / "fieldwork.csv").resolve()
    with tempfile.TemporaryDirectory() as saves:
        subprocess.run([
            sys.executable, "tools/check_godot.py", "--timeout", "780", "--idle-timeout", "180",
            "--expect", "PASS: industrial route and automatic cams",
            "godot", "--headless", "--script", "tests/industrial_route.gd", "--",
            "--explore", "--fieldwork", "--fleet-thread", "--sky-harness",
            "--silk-cards", "--rim-stops", "--lift-water", "--bellows",
            "--voice-bellows", "--lock-cams", "--delta-pumps",
        ], check=True, env={**os.environ, "XDG_DATA_HOME": saves,
                            "NORTH_CADENCE": str(trace), "NORTH_SAVE_TEST": "1"})
    return read(trace)


def summarize(rows):
    traced = [row for row in rows if row["longest_s"]]
    if len(traced) != len(rows) - 2 or rows[-1]["section"] != "daybreak":
        raise ValueError("Incomplete fieldwork replay")
    traced.sort(key=lambda row: -float(row["longest_s"]))
    lines = ["## Four-second decisions with hands-on assists", "",
             f"Reached {title(rows[-1])} at {clock(rows[-1]['cumulative_s'])}. "
             "Pointer timing starts after the Crown beacon.", "",
             "| Longest gaps by section | Duration | Started at |",
             "| --- | ---: | ---: |"]
    for row in traced[:8]:
        lines.append(f"| {title(row)} | {row['longest_s']} s | {clock(row['start_s'])} |")
    return "\n".join(lines) + "\n"


if __name__ == "__main__":
    output = Path(sys.argv[1])
    data = replay(output)
    summary = summarize(data)
    (output / "fieldwork.md").write_text(summary, encoding="utf-8")
    print(summary)
    if any(int(row["over_60s"] or 0) for row in data):
        sys.exit("Assisted campaign exceeded a minute between gestures")
