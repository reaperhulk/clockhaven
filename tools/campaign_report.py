"""Compare full campaign traces in the Actions job summary."""
import csv
import json
import math
import sys
from pathlib import Path
from statistics import median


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
    "dawn_carillon": "Dawn Carillon", "echo_rings": "Echo Rings", "high_line": "High Line", "starfall": "Starfall", "aurora": "Aurora", "daybreak": "Daybreak",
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
        duration = float(row["duration_s"])
        start = end - duration
        if not math.isfinite(end) or not math.isfinite(duration) or duration <= 0:
            raise ValueError(f"Invalid clock at {row['section']}")
        if previous is not None and abs(start - previous) > 0.02:
            raise ValueError(f"Non-contiguous campaign clock at {row['section']}")
        if row["section"] in ("sun", "crown"):
            if any(row[key] for key in ("gestures", "p95_s", "longest_s", "start_s", "over_60s", "held_s", "beyond_15s")):
                raise ValueError(f"Unexpected gesture data in {row['section']}")
        elif not start - 0.02 <= float(row["start_s"]) <= end - float(row["longest_s"]) + 0.02:
            raise ValueError(f"Gap outside {row['section']}")
        else:
            held, excess = float(row["held_s"]), float(row["beyond_15s"])
            minimum = max(0., float(row["longest_s"])-15.)
            if not (held >= 0 and excess >= minimum-.01 and held+excess <= duration+.02):
                raise ValueError(f"Invalid pointer durations at {row['section']}")
        if "decision_s" in row and row["section"] in ("score", "duet"):
            if not 0 < float(row["decision_s"] or 0) <= duration:
                raise ValueError(f"Invalid decision time at {row['section']}")
        previous = end
    return rows


def gap(row):
    return row["longest_s"] + " s" if row["longest_s"] else "—"


def openings(folder):
    with (folder / "pacing.csv").open(newline="", encoding="utf-8") as source:
        finishes = [row for row in csv.DictReader(source) if row["Project"] == "Eternal sun"]
    with (folder / "active-fork.csv").open(newline="", encoding="utf-8") as source:
        paired = list(csv.DictReader(source))
    def unique(rows, columns):
        return len({tuple(row[col] for col in columns) for row in rows})

    plan = ("Route", "Policy", "Delay", "Gearing")
    if (len(finishes) != 432 or unique(finishes, plan) != 432
            or len(paired) != 72 or unique(paired, plan + ("First",)) != 72):
        raise ValueError("Incomplete opening traces")

    def spread(values):
        if not values or not all(math.isfinite(x) and x > 0 for x in values):
            raise ValueError("Invalid opening times")
        return f"{clock(min(values))} | {clock(median(values))} | {clock(max(values))}"

    print("\n### How much the opening varies\n")
    print("All four full campaigns start with the same scripted purchases and winding. "
          "The separate trials below vary placement delay, upgrade order and assistance. "
          "Each combination counts once. The ranges describe simulated strategies.\n")
    print("| Opening policy | Runs | Fastest | Median | Slowest | Under 12 min |")
    print("| --- | ---: | ---: | ---: | ---: | ---: |")
    for policy in dict.fromkeys(row["Policy"] for row in finishes):
        times = [float(row["Completion"]) for row in finishes if row["Policy"] == policy]
        if len(times) != 54:
            raise ValueError(f"Incomplete policy sweep for {policy}")
        print(f"| {policy} | {len(times)} | {spread(times)} | {sum(t < 720 for t in times)} |")

    print("\n### Opening by purchase order\n")
    print("Each order uses the same eight policies, three placement delays and three gearing choices. "
          "The last column compares the same run with and without the payment clutch while following workshop advice.\n")
    print("| Order | Fastest | Median | Slowest | Under 12 min | Median clutch saving |")
    print("| --- | ---: | ---: | ---: | ---: | ---: |")
    for route in dict.fromkeys(row["Route"] for row in finishes):
        times = {(r["Policy"], r["Delay"], r["Gearing"]): float(r["Completion"])
                 for r in finishes if r["Route"] == route}
        saved = [times["Workshop advice", d, g] - t for (p, d, g), t in times.items() if p == "Combined"]
        if len(times) != 72 or len(saved) != 9:
            raise ValueError(f"Incomplete purchase order sweep for {route}")
        print(f"| {route} | {spread(times.values())} | {sum(t < 720 for t in times.values())} | {median(saved):g} s |")

    print("\n### Carrying the opening into Northreach\n")
    print("72 matched pairs alternate Tideforge and Cloudspire. One waits for each lift, "
          "the other leaves once funding and the current hand stroke allow. Both carry the "
          "actual drive and balance through Dawn Gate. After Exchange, each state branches "
          "again to compare a fixed drum with automatic shifts, including time to enable them.\n")
    print("| Milestone | Fastest | Median | Slowest | Overlap finished first |")
    print("| --- | ---: | ---: | ---: | ---: |")
    def column(stage):
        return [float(row[mode + " " + stage]) for row in paired for mode in ("Serial", "Overlap")]

    for stage, label in [("sun", "Eternal Sun"), ("Dawn Gate", "Dawn Gate"),
                         ("Exchange", "Exchange"), ("Crown", "Crown, fixed drum"),
                         ("governed", "Crown, governor")]:
        times = column(stage)
        wins = sum(b < a for a, b in zip(times[::2], times[1::2]))
        print(f"| {label} | {spread(times)} | {wins} / 72 |")
    savings = [a-b for a, b in zip(column("Crown"), column("governed"))]
    print(f"\nThe governor saved a median {median(savings):.1f} s "
          f"across {len(savings)} runs (range {min(savings):.1f} to {max(savings):.1f} s).")


def compare(active, hands_on):
    print("\n### One-second decisions with the new controls\n")
    print("Hands-on uses temporary cylinders, two-speed hoists, brass recovery, "
          "earlier polishing passes, steam recovery, grafts across walkways, opals returned to mature trees, light trim and manual contrasts in Starloom instead of brocade and automatic matches, Rainworks crossflow, Highlift water planning, linked Eastworks hoists, early bridges, automatic weight catches, street plans, paired Twinfalls pumps, Crown Line reservations, borrowed gallery drums, the loom comb, pattern cards and the halfway guide. The same save carries "
          "forward through every section of each run. Both routes earn a Starloom card on tapestry twelve and use double rows from bay three. Time saved is local to the section. "
          "Gestures and net brass compare active → hands-on. Net brass includes spending and earnings during the section. "
          "Earlier choices still affect income.\n")
    print("| Section | Time saved | Gestures | Longest gap | Net brass |")
    print("| --- | ---: | ---: | ---: | ---: |")
    for i, (a, b) in enumerate(zip(active, hands_on)):
        if a["section"] not in ("garden", "gale", "delta", "prism", "ember", "orchard", "loom", "rain", "highlift", "eastworks", "twinfalls", "canopy", "crown_line"):
            continue
        saved = float(a["duration_s"]) - float(b["duration_s"])
        earned_a = float(a["brass"]) - float(active[i-1]["brass"])
        earned_b = float(b["brass"]) - float(hands_on[i-1]["brass"])
        print(f"| {title(a)} | {saved:+.1f} s | {a['gestures']} → {b['gestures']} | "
              f"{gap(a)} → {gap(b)} | {earned_a:+,.0f} → {earned_b:+,.0f} |")


def explorer(folder, names, routes):
    data = {}
    fields = ("cumulative_s", "duration_s", "longest_s", "beyond_15s", "brass", "gestures")
    for name, rows in zip(names, routes):
        data[name] = [
            [title(row), *(float(row[key]) if row[key] else None for key in fields)]
            for row in rows
        ]
    template = Path(__file__).with_name("campaign.html").read_text(encoding="utf-8")
    payload = json.dumps(data, allow_nan=False).replace("<", "\\u003c")
    (folder / "campaign.html").write_text(template.replace("/*DATA*/", payload), encoding="utf-8")


def report(folder):
    names = ["Active", "Hands-on", "Assisted", "Exploratory"]
    routes = [read(folder / f"{name}.csv") for name in ("active", "hands-on", "fieldwork", "explore")]
    sections = [row["section"] for row in routes[0]]
    if any([r["section"] for r in rows] != sections for rows in routes[1:]):
        raise ValueError("Campaign routes covered different sections")
    if sections[:2] != ["sun", "crown"] or sections[-1] != "daybreak":
        raise ValueError("Incomplete campaign trace")
    print("## Simulated campaign pacing\n")
    print("Times run from the first wind in h:mm:ss. Active and hands-on use one-second decisions. "
          "Assisted and exploratory use four seconds. Assisted uses optional hands-on tools and revisits missed Aurora stars after linking all clocks.\n")
    if all("decision_s" in rows[0] for rows in routes):
        print("### Music chapter timing\n")
        print("Choosing counts explicit replay decision delays. The drive can turn during those delays. "
              "Other time includes playing the music and changing cylinders.\n")
        print("| Chapter | Route | Choosing | Other time | Total |")
        print("| --- | --- | ---: | ---: | ---: |")
        for key in ("score", "duet"):
            for name, rows in zip(names, routes):
                row = rows[sections.index(key)]
                total, choosing = float(row["duration_s"]), float(row["decision_s"])
                print(f"| {title(row)} | {name} | {clock(choosing)} | {clock(total-choosing)} | {clock(total)} |")
        print()
    print("### Campaign milestones\n")
    print("| Target (h:mm) | Checkpoint | Active | Hands-on | Assisted | Exploratory |")
    print("| ---: | --- | ---: | ---: | ---: | ---: |")
    for hours, key in [(.25, "sun"), (.75, "indexing"), (1.5, "arcade"),
                       (3, "delta"), (8, "highlift"), (20, sections[-1])]:
        index = sections.index(key)
        times = [clock(rows[index]["cumulative_s"]) for rows in routes]
        print(f"| {clock(hours*3600)[:-3]} | {title(routes[0][index])} | {' | '.join(times)} |")

    compare(routes[0], routes[1])
    explorer(folder, names, routes)
    openings(folder)
    print("\n### Distance from the 20-hour target\n")
    print("All routes include optional Duets. The last column subtracts only time spent in "
          "that chapter. It does not simulate the downstream effects of skipping it.\n")
    print("| Route | Difference from 20 h | Duets | Time outside Duets |")
    print("| --- | ---: | ---: | ---: |")
    for name, rows in zip(names, routes):
        total = float(rows[-1]["cumulative_s"])
        duet = float(rows[sections.index("duet")]["duration_s"])
        delta = total - 20*3600
        direction = "over" if delta > 0 else "under" if delta < 0 else "on target"
        print(f"| {name} | {clock(abs(delta))} {direction} | {clock(duet)} | {clock(total-duet)} |")

    print("\n### Pointer activity after the Crown beacon\n")
    print("Held time counts simulated time with the pointer down. For each gap, only seconds "
          "after the first 15 count toward long gaps. A 24-second gap contributes nine seconds. "
          "Gaps can include keyboard input, planning and travel.\n")
    print("| Route | Gestures | Held time | Long gaps | Share of traced time |")
    print("| --- | ---: | ---: | ---: | ---: |")
    for name, rows in zip(names, routes):
        traced = rows[2:]
        duration = sum(float(r["duration_s"]) for r in traced)
        held = sum(float(r["held_s"]) for r in traced)
        excess = sum(float(r["beyond_15s"]) for r in traced)
        count = sum(int(r["gestures"]) for r in traced)
        print(f"| {name} | {count:,} | {clock(held)} | {clock(excess)} | {excess/duration:.1%} |")

    print("\n### Largest contributions to long gaps on the active route\n")
    print("| Section | Active | Hands-on | Assisted | Exploratory | Longest active gap starts at |")
    print("| --- | ---: | ---: | ---: | ---: | ---: |")
    groups = list(zip(*routes))
    for group in sorted(groups[2:], key=lambda g: -float(g[0]["beyond_15s"]))[:8]:
        totals = " | ".join(clock(r["beyond_15s"]) for r in group)
        print(f"| {title(group[0])} | {totals} | {clock(group[0]['start_s'])} |")

    if all("update_s" in rows[0] for rows in routes):
        print("\n### Most expensive replay sections by update time\n")
        print("Wall time includes test setup, input checks and any captures. Updates measure "
              "synchronous game processing during drive steps. GPU frame times require a rendered benchmark.\n")
        print("| Route | Section | Wall | Updates | Update time | p95 per update |")
        print("| --- | --- | ---: | ---: | ---: | ---: |")
        for name, rows in zip(names, routes):
            for row in sorted(rows[2:], key=lambda r: -float(r["update_s"]))[:4]:
                print(f"| {name} | {title(row)} | {row['wall_s']} s | {row['updates']} "
                      f"| {row['update_s']} s | {row['update_p95_ms']} ms |")

    print("\n### All sections\n")
    print("| Section | Active | Hands-on | Assisted | Exploratory | Longest gaps in route order |")
    print("| --- | ---: | ---: | ---: | ---: | --- |")
    for group in groups:
        times = " | ".join(clock(r["cumulative_s"]) for r in group)
        gaps = " / ".join(gap(r) for r in group) if group[0]["longest_s"] else "—"
        print(f"| {title(group[0])} | {times} | {gaps} |")
    for name, rows in zip(names, routes):
        gaps = [r for r in rows[2:] if int(r["over_60s"])]
        print(f"\n**{name} gaps over one minute** · {sum(int(r['over_60s']) for r in gaps)}\n")
        for row in sorted(gaps, key=lambda x: -float(x["longest_s"])):
            print(f"- {title(row)} had {row['over_60s']}. The longest began at "
                  f"{clock(row['start_s'])} and lasted {row['longest_s']} s.")


if __name__ == "__main__":
    report(Path(sys.argv[1]))
