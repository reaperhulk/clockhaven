"""Measure four cyan indexes in the fixed 1280 × 800 Brassworks camera."""

from pathlib import Path
import sys

import numpy as np
from PIL import Image

path = Path(sys.argv[1])
turn = np.loadtxt(path / "trace.csv", delimiter=",", skiprows=1, usecols=[2])
yaw = -0.56
pitch = 1.18
cy, sy, cp, sp = np.cos(yaw), np.sin(yaw), np.cos(pitch), np.sin(pitch)
# Orthographic projection in pixels at five world units per 800 pixels.
basis = 160 * np.array([[cy, 0, -sy], [sy * sp, -cp, cy * sp]])


def track(x, y, z, r, lo, hi):
    center = [640, 400] + basis @ (np.array([x, y, z]) - [1.8, 0.76, -0.15])
    box = int(np.ceil(r * hi * 160)) + 1
    u, v = (center - box).astype(int)
    j, i = np.mgrid[v : v + 2 * box, u : u + 2 * box]
    a, b = np.linalg.inv(basis[:, ::2]) @ np.array(
        [i.ravel() + 0.5 - center[0], j.ravel() + 0.5 - center[1]]
    )
    d = np.hypot(a, b) / r
    mask = (d > lo) & (d < hi)
    a, b = a[mask], b[mask]
    j, i = j.ravel()[mask], i.ravel()[mask]

    def angle(frame):
        red, g, blue = frame[j, i].T
        score = (np.minimum(g, blue) - red).astype(float)
        weight = np.maximum(0, np.minimum(g - 155, score - 32))
        if weight.sum() < 150:
            return np.nan
        return np.arctan2(np.dot(a, weight), np.dot(b, weight))

    return angle


# Center, idler and roof marker heights measured from the cast faces.
probes = [
    track(0, 0.39 + 0.15 * 1.13, -1.4, 40 * 2.326 / 58, 0.57, 0.89),
    track(2.028505, 0.39 + 0.602 * 0.21 * 1.13, -0.533838, 0.602, 0.50, 0.75),
    track(2.885372, 3.3 + 0.46 * 0.21 * 1.13, 1.295363, 0.46, 0.52, 0.81),
    track(3.861123, 3.3 + 0.575 * 0.21 * 1.13, 1.640522, 0.575, 0.52, 0.81),
]
assert len(turn) == 84
angles = []
for i in range(len(turn)):
    frame = np.asarray(Image.open(path / f"{i:03}.jpg"), dtype=float)
    angles.append([probe(frame) for probe in probes])
for name, samples, ratio in zip(
    ["Center", "Idler", "Roof driver", "Roof follower"],
    np.array(angles).T,
    [18 / 40, -18 / 15, -1, 0.8],
):
    print(name, len(samples), np.isnan(samples).sum())
    angle = np.unwrap(samples)
    fit = np.polyfit(turn, angle, 1)
    # Ignore the fixed mounting phase. Check every frame for slip on shifts.
    err = np.degrees((angle - turn * ratio) - (angle - turn * ratio).mean())
    print("target", ratio, "fit", fit[0], "peak", abs(err).max(), "deg")
    assert np.isfinite(angle).all(), f"Missing index on {name}"
    assert abs(fit[0] - ratio) < 0.005, f"Wrong gear ratio for {name}"
    assert abs(err).max() < 1.5, f"Phase drift on {name}"
print("PASS: 336 visible marker samples")
