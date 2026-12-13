"""Recover both front idlers from the copper spokes in the Tideforge replay."""
from pathlib import Path
import sys

import numpy as np
from PIL import Image

root = Path(sys.argv[1])
data = np.loadtxt(root / "lift.csv", skiprows=1, delimiter=",")
if data.shape != (204, 7) or not np.array_equal(data[:, 0], np.arange(204)) or not np.isfinite(data).all():
    sys.exit("Expected 204 complete frames at 24 Hz")

# The wheel rims deploy vertically. Begin when the player takes the
# handle and all ten wheels are seated in the same horizontal plane.
frame, x, y, radius, squash, yaw, shaft = data[44:].T
if not np.allclose(data[44:, 1:6], data[44, 1:6]) or shaft[-1]-shaft[0] < 6:
    sys.exit("Expected a fixed view and at least six radians of travel")
scale = radius[0]/0.302
s = squash[0]
a = yaw[0]
theta = np.arange(720)*np.pi/360
r = scale*np.linspace(0.15, 0.31, 16)[:, None]
samples = {}
for side in [-1, 1]:
    # Project from the capstan axis to the top face of the spokes.
    dx, dz = 0.82*side, 1.38-1.64
    cx = x[0]+scale*(dx*np.cos(a)-dz*np.sin(a))
    cy = y[0]+scale*((dx*np.sin(a)+dz*np.cos(a))*s+(0.88-0.586)*np.sqrt(1-s*s))
    samples[side] = ((cx+r*np.sin(theta)).astype(int), (cy+s*r*np.cos(theta)).astype(int))

signals = {-1: [], 1: []}
for n in frame:
    with Image.open(root / f"{int(n):03}.jpg") as image:
        red = np.asarray(image.getchannel("R"))
        for side, (px, py) in samples.items():
            if min(px.min(), py.min()) < 0 or px.max() >= image.width or py.max() >= image.height:
                sys.exit("Spoke samples outside the image")
            signals[side].append(red[py, px].mean(axis=0))

for side, signal in signals.items():
    # The eight spokes repeat every 45 degrees. A neighboring gear
    # needs a half-tooth offset at the actual line of centers.
    observed = np.unwrap(np.angle(np.array(signal) @ np.exp(8j*theta)))/8
    direction = np.arctan2(0.82*side, -0.26)
    expected = shaft/2+2*direction-np.pi/24-a
    residual = np.angle(np.exp(8j*(observed-expected)))/8
    phase = np.max(np.abs(np.degrees(residual)))
    delta = observed-expected
    speed = np.max(np.abs(delta[5:]-delta[:-5]))*24/5
    ratio = (observed[-1]-observed[0])/(shaft[-1]-shaft[0])
    print(f"Idler {side:+d} | ratio {ratio:.4f} | peak {phase:.2f} degrees | five-frame error {speed:.3f} rad/s")
    if not np.isfinite([phase, speed, ratio]).all() or phase > 2 or speed > 0.15 or abs(ratio-0.5) > 0.01:
        sys.exit("Rendered lift gear diverged from shaft")
print("PASS: rendered capstan gearing")
