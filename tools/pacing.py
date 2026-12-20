"""Build the offline route comparison from the Godot timing traces."""
import csv
import html
import json
import os
from pathlib import Path
import re
from statistics import median

folder = Path(os.environ["CAPTURE_DIR"])
template = Path(__file__).with_suffix(".html")
config = (template.parent.parent / "project.godot").read_text()
version = re.search(r'^config/version="([\d.]+)"', config, re.M).group(1)
# Each tracked lift must show a hand stroke before funding in at least
# one route. Other jobs also support early tools without a gap target.
quay = ("Sky docks", "Mooring masts", "Silk balloons", "Trade fleet")
tracked = quay + (
    "Brassworks 2",
    "Terraces", "Roof spires", "Windmill", "Lantern row", "Observatory", "Orrery", "Floodgates", "Lift towers", "Tidal wheel",
    "Power coupling", "Viaduct", "Zodiac dial", "Celestial rings", "Eternal sun",
)
early_tools = set(tracked) | {
    "Gearmill 2", "Gearmill 3", "Gearmill 4", "Gearmill 5", "Brassworks 1", "Brassworks 3", "Brassworks 4", "Brassworks 5",
    "Skyport 1", "Skyport 2", "Skyport 3", "Skyport 4", "Skyport 5", "Great Bell 1",
}
runs = {}
shaft_starts = {"saving": 0, "funded": 0}
with (folder / "pacing.csv").open() as stream:
    reader = csv.reader(stream)
    next(reader)
    for route, policy, delay, job, *numbers, gears, shifted, clicks, actions, changes, second, recorded, activity in reader:
        key = "|".join([route, policy, str(int(float(delay))), gears])
        stages = runs.setdefault(key, [])
        start, wait, lift, end, travel, gap, roof, tool = map(float, numbers)
        assert 0 <= roof <= travel
        if job == "Gearmill 2" and policy == "Hand only":
            assert tool >= 0, (key, "missed the locking ring")
        if tool != -1:
            assert policy != "Automatic" and job in early_tools
            assert 0 <= tool < wait and travel > 0
        second = float(second)
        if second != -1:
            assert job in {"Zodiac dial", "Brassworks 1", "Skyport 1", "Brassworks 5", "Skyport 5", "Observatory", "Orrery", "Lift towers", "Tidal wheel", "Power coupling", "Celestial rings", "Eternal sun"}
            assert 0 <= tool < second < wait
        if policy in {"Automatic", "No roof"} or not job.startswith(("Gearmill", "Brassworks", "Skyport")):
            assert roof == 0
        assert start >= (stages[-1][4] if stages else 6)
        assert min(wait, lift, travel, gap) >= 0
        assert abs(start + wait + lift - end) < 0.001 and gap <= wait + lift <= (83 if route == "Second press" and job == "Eternal sun" else 80)
        assert gears in {"Hold", "Lift", "Next"} and shifted in {"0", "1"}
        assert gears != "Hold" or shifted == "0"
        clicks, actions, changes = map(int, (clicks, actions, changes))
        assert 0 <= actions <= clicks <= 6*actions and changes >= 0
        if policy == "Payment clutch":
            assert changes in (0, 2) and not clicks
        elif policy == "Combined":
            if not job.startswith(("Gearmill", "Brassworks", "Skyport", "Great Bell")):
                # One shift can restore Torque on entry. An armed payment
                # clutch always adds two more, without workshop winding.
                assert not clicks and changes <= 3
        elif policy not in {"Workshop advice", "Small gains"}:
            assert changes == 0 and clicks == actions
            assert not clicks or policy == "Wind every 6s"
        grips = json.loads(recorded or "{}")
        if grips:
            assert policy != "Automatic" and job in {"Roof spires", "Windmill", "Eternal sun"}
            names = ["Crown", "Powered crown"] if job == "Roof spires" else [
                "Copper gear", "Collar", "Sail shaft", "Sail tip"]
            if job == "Eternal sun": names = ["Zodiac dial", "Copper gear"]
            at = -1
            for part, when in sorted(grips.items(), key=lambda item: item[1]):
                assert part in names and at < when < wait + lift
                if part == "Sail shaft":
                    shaft_starts["saving" if when < wait else "funded"] += 1
                    if "Collar" in grips:
                        assert grips["Collar"] < when, (key, grips)
                    if "Sail tip" in grips:
                        assert when < grips["Sail tip"], (key, grips)
                elif part != "Collar":
                    assert (part in {"Powered crown", "Sail tip"}) == (when >= wait)
                at = when
        intervals = json.loads(activity)
        cursor = 0.0
        manual = 0.0
        gaps = []
        for a, b, kind in intervals:
            assert kind in {"hand", "wind", "shift"} and 0 <= cursor <= a <= b <= wait + lift
            assert (kind == "hand") == (b > a)
            gaps.append((a - cursor, cursor))
            manual += b - a
            cursor = b
        assert bool(manual) == bool(travel)
        assert sum(kind == "wind" for _, _, kind in intervals) == actions
        gaps.append((wait + lift - cursor, cursor))
        quiet, onset = max(gaps, key=lambda pair: pair[0])
        assert abs(sum(length for length, _ in gaps) + manual - wait - lift) < 0.001
        stages.append([html.escape(job), start, wait, lift, end, travel, gap,
                       int(shifted), roof, tool, clicks, actions, changes, second, grips, intervals, manual, quiet, onset])

policies = {"Automatic", "No roof", "Hand only", "Wind every 6s", "Payment clutch",
            "Workshop advice", "Small gains", "Combined"}
assert {key.split("|")[1] for key in runs} == policies
assert len(runs) == 54 * len(policies)
assert all(shaft_starts.values()), shaft_starts
print("Windmill shaft pickups", shaft_starts)
for key, stages in runs.items():
    if "|Hand only|" in key:
        assert sum(bool(row[8]) for row in stages) >= 3
    if "|Combined|" in key:
        tips = runs[key.replace("|Combined|", "|Workshop advice|")]
        # The first district is the earliest opportunity to use the
        # payment clutch. Every workshop action before it must match.
        first = next(i for i, row in enumerate(stages) if row[0] == "Terraces")
        assert stages[:first] == tips[:first] and stages[first][1] == tips[first][1]
    held = runs[key.rsplit("|", 1)[0] + "|Hold"]
    assert [row[0] for row in held] == [row[0] for row in stages]
    # Every difference in elapsed time must be accounted for by saving or lifting.
    delta = sum(b[2] + b[3] - a[2] - a[3] for a, b in zip(held, stages))
    assert abs(stages[-1][4] - held[-1][4] - delta) < 0.001
assert all(stages[-1][0] == "Eternal sun" for stages in runs.values())


def check_gaps(job, limit):
    for key, stages in runs.items():
        if "|Hand only|" in key:
            gap = next(max(row[6], row[17]) for row in stages if row[0] == job)
            assert gap <= limit, (key, job, gap, limit)


for name, cap in (("Brassworks 5", 9), ("Skyport 5", 9)):
    final_pairs = [row for key, stages in runs.items() if "|Hand only|" in key
                   for row in stages if row[0] == name]
    assert len(final_pairs) == 9
    assert all(row[13] >= 0 and max(row[6], row[17]) <= cap for row in final_pairs), name

# The short final copper stroke can finish under power during the
# reaction interval. The gold wheel should still be reachable then.
for level, limit in enumerate((8, 8, 9.5, 9), start=2):
    name = f"Brassworks {level}"
    samples = [row for key, stages in runs.items() if "|Hand only|" in key
               for row in stages if row[0] == name]
    assert len(samples) == (54 if level == 2 else 9)
    for row in samples:
        paid = [(a, b) for a, b, kind in row[15] if kind == "hand" and a >= row[2]]
        assert len(paid) == (1 if level == 5 else 2) and row[8] > 0, (name, paid)
        if len(paid) == 2:
            assert paid[1][0] - paid[0][1] >= 1, (name, paid)
        assert max(row[6], row[17]) <= limit, (name, row[6], row[17])

# Each Skyport upgrade needs two paid strokes separated by a new grip.
for level, limit in enumerate((6.5, 8, 10, 9), start=2):
    name = f"Skyport {level}"
    samples = [row for key, stages in runs.items() if "|Hand only|" in key
               for row in stages if row[0] == name]
    assert len(samples) == (54, 54, 18, 9)[level-2]
    for row in samples:
        paid = [(a, b) for a, b, kind in row[15] if kind == "hand" and a >= row[2]]
        assert len(paid) == 2 and paid[1][0] - paid[0][1] >= 1, (name, paid)
        assert max(row[6], row[17]) <= limit, (name, row[6], row[17])
check_gaps("Gearmill 2", 6)
# Building before the first press is the route with time to use the
# second ring. Stocked arrivals are allowed to skip directly to power.
for key, steps in runs.items():
    if key.startswith("Mill before Works|Hand only|"):
        mill = next(row for row in steps if row[0] == "Gearmill 3")
        assert 0 < mill[9] < mill[2], (key, mill)
        assert max(mill[6], mill[17]) <= 6.5, (key, mill)
check_gaps("Great Bell 1", 9)
for job in tracked:
    samples = [row for key, stages in runs.items() if "|Hand only|" in key
               for row in stages if row[0] == job]
    early = sum(row[9] >= 0 for row in samples)
    assert len(samples) == 54 and early > 0
    if job in {"Terraces", "Zodiac dial"}:
        assert sorted(row[6] for row in samples)[len(samples) // 2] <= 10
    if job in {"Observatory", "Orrery", "Power coupling", "Zodiac dial", "Celestial rings", "Eternal sun"}:
        repeated = sum(row[13] >= 0 for row in samples)
        assert repeated > 0
        print(f"{job} | {repeated} second grips in {len(samples)} runs")
    if job == "Brassworks 2":
        check_gaps(job, 8)
    elif job == "Roof spires":
        check_gaps(job, 9.5)
        assert median(row[6] for row in samples) <= 8
    elif job == "Windmill":
        check_gaps(job, 10)
        assert median(row[6] for row in samples) <= 8
        assert any(len(row[14]) == 4 for row in samples)
    elif job == "Orrery":
        check_gaps(job, 9.5)
        # On the direct route the rim, copper gear, roof strokes and globe
        # all fit before payment. Check the second pull after funding too.
        for key, stages in runs.items():
            if not key.startswith("Direct|Hand only|"):
                continue
            stage = next(row for row in stages if row[0] == job)
            strokes = [(a, b) for a, b, kind in stage[15] if kind == "hand" and b <= stage[2]]
            assert len(strokes) == 5, (key, strokes)
            paid = [(a, b) for a, b, kind in stage[15] if kind == "hand" and a >= stage[2]]
            assert len(paid) == 1, (key, paid)
            strokes.extend(paid)
            assert max(b[0] - a[1] for a, b in zip(strokes[1:], strokes[2:])) <= 6, (key, strokes)
    elif job in {"Terraces", "Lantern row"}:
        check_gaps(job, 9.5)
        row = next(row for row in runs["Direct|Hand only|2|Hold"] if row[0] == job)
        paid = [(a, b) for a, b, kind in row[15] if kind == "hand" and a >= row[2]]
        assert len(paid) == 2 and paid[1][0] - paid[0][1] <= 4.5, paid
    elif job == "Floodgates":
        check_gaps(job, 8)
        # Longer travel between sites can make both grates affordable
        # on one pull. At the default delay they should be distinct.
        stage = next(row for row in runs["Direct|Hand only|2|Hold"] if row[0] == job)
        strokes = [(a, b) for a, b, kind in stage[15] if kind == "hand"]
        assert len(strokes) == 4 and strokes[2][1] <= stage[2] < strokes[3][0], strokes
        assert stage[17] <= 6.5, stage
    elif job == "Lift towers":
        check_gaps(job, 10)
        assert early == sum(row[13] >= 0 for row in samples)
        for key, stages in runs.items():
            if not key.startswith("Direct|Hand only|"):
                continue
            stage = next(row for row in stages if row[0] == job)
            strokes = [(a, b) for a, b, kind in stage[15] if kind == "hand"]
            assert len(strokes) == 5 and strokes[2][1] <= stage[2] <= strokes[3][0], (key, strokes)
            assert strokes[4][0] - strokes[3][1] <= 4.5, (key, strokes)
            assert max(strokes[i][0] - strokes[i-1][1] for i in (2, 3)) <= 6, (key, strokes)
    elif job == "Observatory":
        check_gaps(job, 9)
        assert median(row[6] for row in samples) <= 8
    elif job == "Viaduct":
        check_gaps(job, 9.5)
    elif job == "Celestial rings":
        # A funded motor can catch the first turn before the second
        # grip opens. Only count that as continuous if input spans payment.
        assert repeated >= 51
        for row in samples:
            if row[9] >= 0 and row[13] < 0:
                assert any(a <= row[9] < row[2] < b and kind == "hand"
                           for a, b, kind in row[15]), row
        check_gaps(job, 9.5)
    elif job == "Zodiac dial":
        check_gaps(job, 8)
        assert repeated == early
        direct = next(row for row in runs["Direct|Hand only|2|Hold"] if row[0] == job)
        assert direct[17] <= 6 and 0 < direct[9] < direct[13] < direct[2]
    elif job == "Power coupling":
        check_gaps(job, 8)
        # A stocked workshop can catch the motor immediately. With the
        # default starting balance the rim and all three casts are distinct.
        stocked = [row for row in samples if row[2] == 0]
        assert stocked and all(row[15][0][0] <= 1 and row[15][0][2] == "hand" for row in stocked)
        row = next(row for row in runs["Direct|Hand only|2|Hold"] if row[0] == job)
        strokes = [(a, b) for a, b, kind in row[15] if kind == "hand" and b <= row[2]]
        assert len(strokes) == 4 and row[17] <= 7, strokes
    elif job == "Tidal wheel":
        check_gaps(job, 9)
        for key, stages in runs.items():
            if not key.startswith("Direct|Hand only|"):
                continue
            stage = next(row for row in stages if row[0] == job)
            strokes = [(a, b) for a, b, kind in stage[15] if kind == "hand" and b <= stage[2]]
            assert len(strokes) == 3 and strokes[2][0] == stage[13], (key, strokes)
    elif job in quay:
        assert max(row[6] for row in samples) <= 10
    elif job == "Eternal sun":
        assert repeated == len(samples)
        check_gaps(job, 9.5)
        for row in samples:
            assert row[9] == row[14]["Zodiac dial"] < row[14]["Copper gear"] < row[13] < row[2]
        direct = next(row for row in runs["Direct|Hand only|2|Hold"] if row[0] == job)
        assert direct[17] <= 8.5
    else:
        check_gaps(job, 15)
    print(f"{job} | {early} early tool uses in {len(samples)} runs | longest gap {max(row[6] for row in samples)} s")

for job in ("Brassworks 1", "Skyport 1"):
    first = [row for key, stages in runs.items() if "|Hand only|" in key
             for row in stages if row[0] == job]
    assert len(first) == 54
    check_gaps(job, 6 if job == "Brassworks 1" else 8)
    shutters = sum(row[13] >= 0 for row in first)
    assert shutters >= 40, (job, shutters)
    print(f"{job} | shutter grip used in {shutters} of {len(first)} runs")
    assert any(row[8] > 0 for row in first)

# Revisit the mill after the spires with precisely the same opening.
savings = []
for key, stages in runs.items():
    if not key.startswith("Second press|"):
        continue
    upgrade = runs[key.replace("Second press|", "Mill before Windmill|")]
    assert stages[:6] == upgrade[:6] and stages[5][0] == "Roof spires"
    assert upgrade[6][0] == "Gearmill 3" and stages[6][0] == "Windmill"
    savings.append(stages[-1][4] - upgrade[-1][4])
assert len(savings) == 9 * len(policies) and min(savings) > 0
print(f"Mill before Windmill saves {min(savings)} to {max(savings)} s through Meridian")

# Measure effects within the same route, reaction delay and gearing.
for baseline, alternative in (("Automatic", "Hand only"), ("Hand only", "Wind every 6s"),
                              ("Hand only", "Payment clutch"), ("Workshop advice", "Small gains"),
                              ("Workshop advice", "Combined")):
    gains = []
    for key, stages in runs.items():
        if f"|{baseline}|" not in key:
            continue
        other = runs[key.replace(f"|{baseline}|", f"|{alternative}|")]
        gains.append(stages[-1][4] - other[-1][4])
    assert len(gains) == 54
    print(f"{baseline} to {alternative} | paired savings {min(gains)} to {max(gains)} s, median {median(gains)} s")
    if alternative in {"Payment clutch", "Combined"}:
        assert min(gains) >= 0 and median(gains) >= 15

# A faster cam should carry its saving through subsequent purchases.
# Include hand work, winding and the same placement delays on both paths.
for strategy in ("Lift", "Next"):
    savings = [runs[key.rsplit("|", 1)[0] + "|Hold"][-1][4] - stages[-1][4]
               for key, stages in runs.items() if key.endswith("|" + strategy)]
    assert len(savings) == 18 * len(policies) and min(savings) >= 0 and median(savings) >= 8
    print(f"{strategy} vs Reduction | {len(savings)} paired routes, "
          f"{min(savings)} to {max(savings)} s saved, median {median(savings)} s")

# Replay both thresholds with matching routes, reaction times and ratios.
def totals(stages):
    return [stages[-1][4], *(sum(row[i] for row in stages) for i in (10, 11, 12))]


pairs = [(totals(stages), totals(runs[key.replace("|Workshop advice|", "|Small gains|")]))
         for key, stages in runs.items() if "|Workshop advice|" in key]
assert len(pairs) == 54
for i, label in enumerate(["seconds", "clicks", "wind actions", "main shifts"]):
    current, old = zip(*[(a[i], b[i]) for a, b in pairs])
    print(f"{label} | median {median(current)} vs {median(old)} with small gains")
assert all(a[2] < b[2] for a, b in pairs)
assert max(a[0]-b[0] for a, b in pairs) <= 15

payload = json.dumps(runs, separators=(",", ":"), allow_nan=False).replace("<", r"\u003c")
tools = {
    **{f"Gearmill {i}": "Locking ring" for i in range(2, 6)},
    **dict.fromkeys(quay, "Quay rail"),
    **dict.fromkeys(("Brassworks 1", "Skyport 1"), "Bearing ring"),
    **{f"Brassworks {i}": "Gold wheel" for i in range(2, 6)},
    **{f"Skyport {i}": "Lifting nut" for i in range(2, 6)},
    "Great Bell 1": "Bell ring", "Power coupling": "Paddles", "Tidal wheel": "Axle",
    "Terraces": "Center gear", "Roof spires": "Blue crown", "Lantern row": "Center gear",
    "Floodgates": "Gate handle", "Lift towers": "Lift crank", "Viaduct": "Winch",
    "Windmill": "Windmill collar", "Observatory": "Lantern key", "Orrery": "Orrery drive",
    "Zodiac dial": "Zodiac dial", "Celestial rings": "Zodiac dial", "Eternal sun": "Zodiac dial",
}
assert tools.keys() == early_tools
report = template.read_text().replace("VERSION", version).replace("TOOLS", json.dumps(tools)).replace("DATA", payload)
(folder / "pacing.html").write_text(report)


# Keep the player-facing comparison on the same route and placement
# delay. Count gaps between effective strokes, including the final coast.
def clock(seconds):
    minutes, remainder = divmod(seconds, 60)
    return f"{int(minutes)}:{remainder:05.2f}".rstrip("0").rstrip(".")


summary = [
    f"### Opening through Meridian · {version}",
    "",
    "Direct route with Reduction held. Placement takes two seconds, or four on a site change. "
    "Gaps measure time without effective input inside a project. Travel between sites is excluded from gaps.",
    "",
    "| Assistance | Finish | Longest gap | Project | Gap starts after placement |",
    "| --- | ---: | ---: | --- | ---: |",
]
for policy in ("Automatic", "Hand only", "Payment clutch", "Wind every 6s", "Workshop advice", "Combined"):
    stages = runs[f"Direct|{policy}|2|Hold"]
    peak = max(stages, key=lambda row: row[17])
    summary.append(f"| {policy} | {clock(stages[-1][4])} | {peak[17]:g} s | {peak[0]} | {peak[18]:g} s |")
summary.extend(["", "| Project | Motor only gap | Hand fitting gap |", "| --- | ---: | ---: |"])
for motor, hand in zip(runs["Direct|Automatic|2|Hold"], runs["Direct|Hand only|2|Hold"]):
    summary.append(f"| {motor[0]} | {motor[17]:g} s | {hand[17]:g} s |")
(folder / "opening.md").write_text("\n".join(summary) + "\n")
