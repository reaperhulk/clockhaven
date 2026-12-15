"""Recover both front idlers from the teeth and spokes in the Tideforge replay."""
from pathlib import Path
import sys

import numpy as np
from PIL import Image

root = Path(sys.argv[1])
data = np.loadtxt(root / "lift.csv", skiprows=1, delimiter=",")
if data.shape != (218, 7) or not np.array_equal(data[:, 0], np.arange(218)) or not np.isfinite(data).all():
    sys.exit("Expected 218 complete frames at 24 Hz")

# The wheel rims deploy vertically. Begin when the player takes the
# handle and all ten wheels are seated in the same horizontal plane.
frame, x, y, radius, squash, yaw, shaft = data[44:].T
if not np.allclose(data[44:, 1:6], data[44, 1:6]) or shaft[-1]-shaft[0] < 6:
    sys.exit("Expected a fixed view and at least six radians of travel")
scale = radius[0]/0.302
s = squash[0]
a = yaw[0]
theta = np.arange(720)*np.pi/360
pitch = np.hypot(0.82, 0.26)/2
height = pitch*0.21
edge = pitch*(1-3.5/24)
samples = {}
for side in [-1, 1]:
    dx, dz = 0.82*side, 1.38-1.64
    cx = x[0]+scale*(dx*np.cos(a)-dz*np.sin(a))
    # Project each band at its own height above the 0.55 axle plane.
    for count, face, inner, outer in [(8, 0.4, 0.15, 0.31),
                                      ("tip", 1.1, edge*0.90, edge*0.98),
                                      (24, 0.5, pitch*0.93, pitch*1.05)]:
        r = scale*np.linspace(inner, outer, 16)[:, None]
        cy = y[0]+scale*((dx*np.sin(a)+dz*np.cos(a))*s+(0.88-0.55-height*face)*np.sqrt(1-s*s))
        samples[side, count] = ((cx+r*np.sin(theta)).astype(int), (cy+s*r*np.cos(theta)).astype(int))

signals = {key: [] for key in samples}
for n in frame:
    with Image.open(root / f"{int(n):03}.jpg") as image:
        red = np.asarray(image.getchannel("R"))
        for key, (px, py) in samples.items():
            if min(px.min(), py.min()) < 0 or px.max() >= image.width or py.max() >= image.height:
                sys.exit("Gear samples outside the image")
            signals[key].append(red[py, px].mean(axis=0))

for side in [-1, 1]:
    # Check spokes for whole-tooth indexing errors. Measure velocity on
    # the rim where the blue gate is less visible through the fading gear.
    direction = np.arctan2(0.82*side, -0.26)
    expected = shaft/2+2*direction-np.pi/24-a
    for count in (8, 24):
        signal = np.array(signals[side, count])
        if count == 8:
            # Each copper spoke ends in a dark inlay. Contrast the two
            # surfaces to reject light from the gate through the gaps.
            signal -= np.array(signals[side, "tip"])
        observed = np.unwrap(np.angle(signal @ np.exp(count*1j*theta)))/count
        delta = observed-expected
        residual = np.angle(np.exp(count*1j*delta))/count
        phase = np.max(np.abs(np.degrees(residual)))
        ratio = (observed[-1]-observed[0])/(shaft[-1]-shaft[0])
        print(f"Idler {side:+d} | {count} repeats | ratio {ratio:.4f} | peak {phase:.2f} degrees")
        if not np.isfinite([phase, ratio]).all() or phase > (2 if count == 8 else 1) or abs(ratio-0.5) > 0.01:
            sys.exit("Rendered lift gear diverged from shaft")
        if count == 24:
            speed = np.max(np.abs(delta[5:]-delta[:-5]))*24/5
            print(f"Idler {side:+d} | five-frame error {speed:.3f} rad/s")
            if not np.isfinite(speed) or speed > 0.15:
                sys.exit("Rendered tooth speed diverged from shaft")
print("PASS: rendered capstan gearing")
