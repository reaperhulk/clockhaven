"""Recover travel from the tooth pattern of each running Tideforge gear."""

from pathlib import Path
import sys

import numpy as np
from PIL import Image


def track(images, projection):
    teeth, cx, cy, xx, xy, zx, zy = projection
    a = np.linspace(0, 2 * np.pi, 1440, endpoint=False)[:, None]
    radii = np.linspace(.95, 1.05, 10)
    scale = images.shape[2] / 1280
    x = ((cx + (np.sin(a)*xx + np.cos(a)*zx)*radii) * scale).astype(int)
    y = ((cy + (np.sin(a)*xy + np.cos(a)*zy)*radii) * scale).astype(int)
    # Project warm metal against the blue background onto the harmonic
    # of the tooth count. Each full cycle is one tooth of angular travel.
    pixels = images[:, y, x, :].astype(float)
    warmth = pixels[..., 0] - pixels[..., 2]
    harmonic = warmth.mean(axis=2) @ np.exp(1j * teeth * a[:, 0])
    return np.unwrap(np.angle(harmonic)) / teeth


def rpm(angle):
    return np.polyfit(np.arange(len(angle)) / 24, angle, 1)[0] * 30 / np.pi


def check(folder, waiting=False):
    name = "waiting.csv" if waiting else "gears.csv"
    count = 24 if waiting else 36
    with (folder / name).open() as trace:
        circles = np.loadtxt(trace, delimiter=",", max_rows=2)
        samples = np.loadtxt(trace, delimiter=",")
    if samples.shape != (count, 2) or not np.all(np.diff(samples[:, 0]) == 1):
        sys.exit(f"Expected {count} consecutive frames in {name}")
    if not np.all(np.diff(samples[:, 1]) > 0):
        sys.exit("The shaft must turn during the measurement")
    if sorted(circles[:, 0]) != [12, 24]:
        sys.exit("Missing one of the two pitch circles")
    images = np.stack([np.array(Image.open(folder / f"{int(i):03}.jpg"))
                       for i in samples[:, 0]])
    if images.shape[1] * 8 != images.shape[2] * 5:
        sys.exit("Capture a 16:10 viewport")
    for circle in circles:
        teeth = int(circle[0])
        actual = track(images, circle)
        ratio = -.5 if teeth == 24 else (0 if waiting else 1)
        expected = samples[:, 1] * ratio
        residual = actual - expected
        peak = np.max(np.abs(np.degrees(residual - residual.mean())))
        print(f"{teeth} teeth | measured {rpm(actual):.2f} RPM | "
              f"predicted {rpm(expected):.2f} RPM | peak travel error {peak:.2f}°")
        if not (peak < 3 and abs(rpm(actual) - rpm(expected)) < .35):
            sys.exit("Gear speed inconsistent with shaft or tracking failed")
    if waiting:
        print("PASS: pinion stays parked while paddle gear turns")
    else:
        print("PASS: both rendered gears follow the 2:1 reduction")


if __name__ == "__main__":
    folder = Path(sys.argv[1])
    if "--engagement" in sys.argv[2:]:
        check(folder, waiting=True)
    check(folder)
