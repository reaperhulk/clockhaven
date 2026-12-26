"""Measure shaft travel using the sixfold pattern of rendered Windmill blades."""
from pathlib import Path
import sys

import numpy as np
from PIL import Image

root = Path(sys.argv[1])
rows = np.loadtxt(root / "sails.csv", delimiter=",", usecols=range(9))
if rows.shape != (78, 9) or not np.array_equal(rows[:, 0], np.arange(78)) or not np.isfinite(rows).all():
    sys.exit("Missing sail samples")

# Sample an annulus in the tilted plane of the rotor. The camera stays
# still, so a temporal median removes the bright roof behind the blades.
angle = np.arange(1080)*np.pi/540
radius = np.linspace(1.09, 1.83, 60)[:, None]
samples = []
# A sixfold phase check alone accepts a rotor that is one whole blade
# out of phase. Project the grip from shaft travel and the fixed bearing,
# independently of the joint transform or the game's hit-test coordinates.
grip_angles = np.arange(6)[:, None, None] * np.pi/3 + np.pi/2
side, reach = np.meshgrid(np.linspace(-.043, .043, 9), np.linspace(1.75, 1.91, 11))
grips = []
for n, shaft, cx, cy, xx, xy, yx, yy, slot in rows:
    with Image.open(root / f"{int(n):03}.jpg") as image:
        if xx*yy-xy*yx <= 0:
            sys.exit("Degenerate or back-facing sail projection")
        x = (cx + radius*(xx*np.cos(angle) + yx*np.sin(angle))).astype(int)
        y = (cy + radius*(xy*np.cos(angle) + yy*np.sin(angle))).astype(int)
        if min(x.min(), y.min()) < 0 or x.max() >= image.width or y.max() >= image.height:
            sys.exit("Blade sampling ring outside frame")
        rgb = np.asarray(image)
        samples.append(rgb[y, x, 1])
        a = shaft + grip_angles
        u = reach*np.cos(a) + side*np.sin(a)
        v = reach*np.sin(a) - side*np.cos(a)
        px = (cx + xx*u + yx*v).astype(int)
        py = (cy + xy*u + yy*v).astype(int)
        if px.min() < 0 or py.min() < 0 or px.max() >= image.width or py.max() >= image.height:
            sys.exit("Blade grips outside frame")
        colors = rgb[py, px].mean(axis=(1, 2))
        grips.append(np.minimum(colors[:, 1], colors[:, 2]) - colors[:, 0])
grips = np.array(grips)
margin = grips[:, 0] - grips[:, 1:].max(axis=1)
print("Minimum grip cyan contrast", round(grips[:, 0].min(), 1),
      "separation from other tips", round(margin.min(), 1))
if grips[:, 0].min() < 40 or margin.min() < 60:
    sys.exit("Lost the blue handhold or found it on the wrong blade")
frames = np.array(samples)
signal = np.clip((frames - np.median(frames, axis=0) - 15)/65, 0, 1)
# Six identical blades repeat every 60 degrees. Adjacent samples must
# move less than half that angle for phase unwrapping to be unambiguous.
phasor = signal.mean(axis=1) @ np.exp(6j*angle)
measured = np.unwrap(np.angle(phasor))/6
predicted = rows[:, 1] - rows[0, 1]
if np.max(np.abs(np.diff(predicted))) >= np.pi/6 or np.min(np.abs(phasor)) < 1:
    sys.exit("Ambiguous or lost sail index")
error = np.degrees(measured - measured[0] - predicted)
print("Shaft radians", predicted[-1], "visible", measured[-1]-measured[0], "peak degrees", abs(error).max())


def velocity(phase):
    return (phase[5:] - phase[:-5])*30/5


observed = velocity(measured)
target = velocity(predicted)
peak = np.max(np.abs(observed-target))
print("Peak five-frame speed error", round(peak, 3), "rad/s")
if not np.isfinite(peak) or peak > 0.30 or np.max(np.abs(error)) > 2:
    sys.exit("Sail travel or angular velocity mismatch")
if not (observed[33] > observed[24]*1.3 and observed[56] < observed[45]*0.8):
    sys.exit("Missing gear shift response")
