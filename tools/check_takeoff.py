"""Measure four cyan indexes, the copper race and its fixed scale in the fixed 1280 × 800 Brassworks camera."""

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


def graduation_probe(height, inner, outer, channel):
    # The workshop hides parts of the race. Accumulate the 38th harmonic
    # of the visible copper teeth or fixed brass lines around its axis.
    center = [640, 400] + basis @ (np.array([3.56, height, 0.94]) - [1.8, 0.76, -0.15])
    x, y = center.astype(int)
    j, i = np.mgrid[y - 260 : y + 260, x - 260 : x + 260]
    a, b = np.linalg.inv(basis[:, ::2]) @ np.array(
        [i.ravel() + 0.5 - center[0], j.ravel() + 0.5 - center[1]]
    )
    r = np.hypot(a, b)
    mask = (r > inner) & (r < outer)
    if channel == 1:
        # The roof covers the back, the raised copper lip hides the
        # front. Read the two side arcs in this camera.
        mask &= np.abs(cy * a - sy * b) > 0.85 * r
    phase = np.exp(38j * np.arctan2(a[mask], b[mask]))
    j, i = j.ravel()[mask], i.ravel()[mask]

    def sample(frame):
        # Red minus green separates copper from the deck. Green minus
        # blue isolates gold on the navy scale.
        weights = np.maximum(0, frame[j, i, channel] - frame[j, i, channel + 1])
        signal = (phase * weights).sum()
        assert abs(signal) > 0.08 * weights.sum(), "Lost the 38 divisions"
        return np.angle(signal)

    return sample


# Center, idler and roof marker heights measured from the cast faces.
probes = [
    track(0, 0.39 + 0.15 * 1.13, -1.4, 40 * 2.326 / 58, 0.57, 0.89),
    track(2.028505, 0.39 + 0.602 * 0.21 * 1.13, -0.533838, 0.602, 0.50, 0.75),
    track(2.885372, 3.3 + 0.46 * 0.21 * 1.13, 1.295363, 0.46, 0.52, 0.81),
    track(3.861123, 3.3 + 0.575 * 0.21 * 1.13, 1.640522, 0.575, 0.52, 0.81),
]
assert len(turn) == 84
teeth = graduation_probe(0.45, 1.54, 1.59, 0)
# Sample inside the 1.316–1.370 engraved band, away from the gold rim.
marks = graduation_probe(0.323, 1.325, 1.350, 1)
race = []
angles = []
for i in range(len(turn)):
    frame = np.asarray(Image.open(path / f"{i:03}.jpg"), dtype=float)
    race.append([teeth(frame), marks(frame)])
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

# Unwrap only when the pinion travels less than half a tooth per frame.
assert np.max(np.abs(np.diff(turn))) * 18 < np.pi
for name, samples, ratio in zip(["Race", "Scale"], np.array(race).T, [18 / 38, 0]):
    angle = np.unwrap(samples) / 38
    err = np.degrees(angle - turn * ratio)
    phase = np.max(np.abs(err - err.mean()))
    step = np.max(np.abs(np.diff(err)))
    change = np.max(np.abs(np.diff(err, 2)))
    print(f"{name} peak errors in degrees: phase {phase:.3f}, step {step:.3f}, change {change:.3f}")
    assert phase < 0.5 and step < 0.6 and change < 1.0, f"{name} slipped during shift"
print("PASS: 84 frames of copper teeth and fixed graduations")
