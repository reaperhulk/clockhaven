"""Compare full campaign traces in the Actions job summary."""
import csv
import sys
from pathlib import Path


TITLES = {
    "indexing": "Crown mill", "rose": "Rose lathe", "garden": "Conservatory",
    "atlas": "Star Atlas", "locks": "North Locks", "gale": "Gale Reach",
    "organ": "Windglass Hall", "delta": "Saltglass Delta", "prism": "Prism Fjord",
    "dials": "Astrolabes", "loom": "Starloom", "orchard": "Opal Orchard", "rime": "Rimeworks", "ember": "Emberfall", "silk": "East silk mill",
    "glass": "Glassworks", "arcade": "Lantern Arcade", "fleet": "Silk fleet",
}


def title(row):
    return TITLES.get(row["section"], row["section"].capitalize())


def clock(seconds):
    minutes, seconds = divmod(round(float(seconds)), 60)
    return f"{minutes}:{seconds:02d}"


def read(path):
    with path.open(newline="", encoding="utf-8") as source:
        rows = list(csv.DictReader(source))
    if not rows or len({row["section"] for row in rows}) != len(rows):
        raise ValueError(f"{path} has missing or duplicate sections")
    previous = None
    for row in rows:
        end = float(row["cumulative_s"])
        start = end - float(row["duration_s"])
        if previous is not None and abs(start - previous) > 0.02:
            raise ValueError(f"Non-contiguous campaign clock at {row['section']}")
        if not start - 0.02 <= float(row["start_s"]) <= end - float(row["longest_s"]) + 0.02:
            raise ValueError(f"Gap outside {row['section']}")
        previous = end
    return rows


def report(folder):
    active = read(folder / "active.csv")
    explore = read(folder / "explore.csv")
    if [x["section"] for x in active] != [x["section"] for x in explore]:
        raise ValueError("Campaign routes covered different sections")
    print("## Simulated campaign pacing\n")
    print("Times are cumulative minutes and seconds. Gaps count time between pointer gestures, including keyboard use.\n")
    print("| Section | Active | Exploratory | Longest active gap | Longest exploratory gap |")
    print("| --- | ---: | ---: | ---: | ---: |")
    for a, b in zip(active, explore):
        print(f"| {title(a)} | {clock(a['cumulative_s'])} | {clock(b['cumulative_s'])} "
              f"| {a['longest_s']} s | {b['longest_s']} s |")
    for name, rows in [("Active", active), ("Exploratory", explore)]:
        gaps = [row for row in rows if int(row["over_60s"])]
        print(f"\n**{name} gaps over one minute** · {sum(int(row['over_60s']) for row in gaps)}\n")
        for row in sorted(gaps, key=lambda x: -float(x["longest_s"])):
            print(f"- {title(row)} had {row['over_60s']}. The longest began at "
                  f"{clock(row['start_s'])} and lasted {row['longest_s']} s.")


if __name__ == "__main__":
    report(Path(sys.argv[1]))
