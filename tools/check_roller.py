"""Check the enamel index against the input axle during a roller handoff."""
from pathlib import Path
import sys

import numpy as np
from PIL import Image


root = Path(sys.argv[1])
trace = np.loadtxt(root / "roller.csv", delimiter=",")
if trace.ndim != 2 or trace.shape[1] != 9 or not np.isfinite(trace).all():
    sys.exit("Invalid roller trace")
frame, slot, angle = trace.T[:3]
if not np.array_equal(frame, np.arange(len(frame))):
    sys.exit("Missing roller frames")
held = np.flatnonzero(slot == 0)
if len(held) != 50 or not np.array_equal(held, np.arange(held[0], held[0]+50)):
    sys.exit("Incomplete hand stroke")
if held[0] < 30 or len(frame)-held[-1] < 30 or not np.all(slot[slot != 0] == 2):
    sys.exit("Missing powered motion")
if np.ptp(angle[:held[0]]) < 2*np.pi or np.ptp(angle[held[:12]]) > 1e-6:
    sys.exit("Expected a full revolution followed by a pause")
if not np.allclose(np.diff(angle[held[11:44]]), -.08, atol=1e-6):
    sys.exit("Incorrect manual travel")

observed = []
errors = []
for i, motor, _, cx, cy, x, y, scale, tilt in trace:
    with Image.open(root / f"{int(i):03}.jpg") as image:
        if image.size != (1280, 800):
            sys.exit("Record at 1280x800")
        u, v = int(cx)-32, int(cy)-32
        r, g, b = np.asarray(image.crop((u, v, u+64, v+64)), dtype=float).T
    # Only the index inside the dark face, excluding the outer gold rim.
    xx, yy = np.indices(r.shape)+.5
    xx += u
    yy += v
    face = np.hypot(xx-cx, (yy-cy)/tilt) < .054*scale
    enamel = (g-r > 65) & (b-r > 65) if motor else (r-b > 100) & (g > 80)
    # The surrounding gold collar can enter the projected ellipse at
    # a shallow angle. Follow only the patch crossing the spindle.
    mask = np.zeros_like(face)
    pending = [(32, 32)]
    while pending:
        a, b0 = pending.pop()
        if not (0 <= a < 64 and 0 <= b0 < 64):
            continue
        if mask[a, b0] or not (face[a, b0] and enamel[a, b0]):
            continue
        mask[a, b0] = True
        pending.extend(((a-1, b0), (a+1, b0), (a, b0-1), (a, b0+1)))
    if mask.sum() < 200:
        sys.exit(f"Lost {'motor' if motor else 'hand'} index at frame {i}")
    center = np.array([xx[mask].mean(), yy[mask].mean()])
    observed.append(center)
    errors.append(np.linalg.norm(center-[x, y]))
drift = np.ptp(np.array(observed)[held[:12]], axis=0)
print(f"{len(frame)} frames | maximum error {max(errors):.3f} px | held drift {drift} px")
if max(errors) > 1.5 or drift.max() > .5:
    sys.exit("Punch index slipped")
