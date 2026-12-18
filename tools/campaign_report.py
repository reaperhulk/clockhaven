"""Compare full campaign traces in the Actions job summary."""
import csv
import sys
from pathlib import Path


TITLES = {
    "sun": "Eternal Sun", "crown": "Crown beacon",
    "indexing": "Crown mill cam plates", "rose": "Rose lathe", "garden": "Conservatory",
    "atlas": "Star Atlas", "locks": "North Locks", "gale": "Gale Reach",
    "organ": "Windglass Hall", "delta": "Saltglass Delta", "prism": "Prism Fjord",
    "synchronizer": "Confluence",
    "peal": "Belfry",
    "engraving": "Celestial engraver",
    "causeway": "North Causeway",
    "weir": "Crown Weir",
    "hours": "Kingdom Clocks",
    "chorus": "Grand Chime",
    "sunline": "Sunline",
    "mosaic": "Sunburst",
    "eastworks": "Eastworks",
    "twinfalls": "Twinfalls",
    "canopy": "Hanging Gardens",
    "score": "Rain Choir",
    "duet": "Duets (optional)",
    "skywire": "Skywire",
    "post": "Night Post",
    "skybells": "Sky Bells",
    "crown_line": "Crown Line",
    "skybridge": "Skybridges",
    "lantern_freight": "Lantern Freight",
    "banner": "Banner Looms",
    "songlines": "Songlines",
    "procession": "Procession", "firewatch": "Firewatch", "night_signals": "Night Signals",
    "optics": "Luminarium", "crossdrive": "Crossdrive", "highlift": "Highlift", "rain": "Rainworks", "dials": "Astrolabes", "loom": "Starloom", "orchard": "Opal Orchard", "rime": "Rimeworks", "ember": "Emberfall", "silk": "East silk mill",
    "glass": "Glassworks", "arcade": "Lantern Arcade", "fleet": "Silk fleet",
}


def title(row):
    return TITLES.get(row["section"], row["section"].capitalize())


def clock(seconds):
    minutes, seconds = divmod(round(float(seconds)), 60)
    hours, minutes = divmod(minutes, 60)
    return f"{hours}:{minutes:02d}:{seconds:02d}"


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
        if row["section"] in ("sun", "crown"):
            if any(row[key] for key in ("gestures", "p95_s", "longest_s", "start_s", "over_60s")):
                raise ValueError(f"Unexpected gesture data in {row['section']}")
        elif not start - 0.02 <= float(row["start_s"]) <= end - float(row["longest_s"]) + 0.02:
            raise ValueError(f"Gap outside {row['section']}")
        previous = end
    return rows


def gap(row):
    return row["longest_s"] + " s" if row["longest_s"] else "—"


def report(folder):
    active = read(folder / "active.csv")
    explore = read(folder / "explore.csv")
    if [x["section"] for x in active] != [x["section"] for x in explore]:
        raise ValueError("Campaign routes covered different sections")
    print("## Simulated campaign pacing\n")
    print("Times use h:mm:ss from the first wind. Gaps include keyboard use. A dash means there was no pointer trace.\n")
    if active[0]["section"] == "sun":
        routes = [{r["section"]: r for r in rows} for rows in (active, explore)]
        last = active[-1]["section"]
        regional = "highlift" if "highlift" in routes[0] else last
        checkpoints = [
            ("0:15", "sun"), ("0:45", "indexing"), ("1:30", "arcade"),
            ("3:00", "delta"), ("8:00", regional),
        ]
        if last != regional:
            checkpoints.append(("Current", last))
        print("### Campaign milestones\n")
        if "crossdrive" in routes[0]:
            print("The active route balances valves at each press and finishes freight before fitting transmissions. The exploratory route returns pressure on the map and fits transmissions during freight.\n")
        print("| Target (h:mm) | Checkpoint | Active | Exploratory |")
        print("| ---: | --- | ---: | ---: |")
        for target, key in checkpoints:
            a, b = (route[key] for route in routes)
            print(f"| {target} | {title(a)} | {clock(a['cumulative_s'])} | {clock(b['cumulative_s'])} |")
        print("\n### All sections\n")
    print("| Section | Active | Exploratory | Longest active gap | Longest exploratory gap |")
    print("| --- | ---: | ---: | ---: | ---: |")
    for a, b in zip(active, explore):
        print(f"| {title(a)} | {clock(a['cumulative_s'])} | {clock(b['cumulative_s'])} "
              f"| {gap(a)} | {gap(b)} |")
    for name, rows in [("Active", active), ("Exploratory", explore)]:
        gaps = [row for row in rows if row["over_60s"] and int(row["over_60s"])]
        print(f"\n**{name} gaps over one minute** · {sum(int(row['over_60s']) for row in gaps)}\n")
        for row in sorted(gaps, key=lambda x: -float(x["longest_s"])):
            print(f"- {title(row)} had {row['over_60s']}. The longest began at "
                  f"{clock(row['start_s'])} and lasted {row['longest_s']} s.")


if __name__ == "__main__":
    report(Path(sys.argv[1]))
