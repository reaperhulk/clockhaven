"""Compare the rendered blade pattern against Tideforge shaft travel."""

from pathlib import Path
import sys

import numpy as np
from PIL import Image


def measure(folder, indices, projection):
    center, axis, normal, tangent = projection.reshape(4, 2, 1, 1)
    # Unroll only the front of the drum. Stay clear of the cursor in
    # the middle, the studs and the rims. Keep the motor frames too.
    angle = np.linspace(-.94, .94, 512)
    band = np.linspace(.15, .32, 14)
    xy = (center + normal*np.cos(angle[:, None]) + tangent*np.sin(angle[:, None])
          + axis*np.r_[band, -band])
    harmonic = np.hanning(len(angle)) * np.exp(16j * angle)
    phase = []
    for index in indices:
        with Image.open(folder / f"{int(index):03}.jpg") as image:
            w, h = image.size
            if w*5 != h*8:
                sys.exit("Expected a 16:10 capture")
            x, y = (xy * (w / 1280)).astype(int)
            pixels = np.asarray(image)[y, x].astype(float)
        contrast = np.median(pixels[..., 0] - pixels[..., 2], axis=1)
        phase.append(np.angle(contrast @ harmonic))
    return np.unwrap(phase) / 16


def check(folder):
    with (folder / "paddles.csv").open() as trace:
        projection = np.loadtxt(trace, delimiter=",", max_rows=1)
        samples = np.loadtxt(trace, delimiter=",")
    indices, shaft, down = samples.T
    if not np.all(np.diff(indices) == 1):
        sys.exit("Missing frames")
    measured = measure(folder, indices, projection)
    motion = shaft / 2
    residual = measured - motion
    peak = np.max(np.abs(np.degrees(residual - residual.mean())))
    print(f"Peak blade travel error {peak:.2f}°")
    if not peak < 2:
        sys.exit("Blades slipped relative to shaft or tracking failed")
    pulls = np.flatnonzero(down)
    strokes = np.split(pulls, np.flatnonzero(np.diff(pulls) > 1) + 1)
    if len(strokes) < 2 or min(map(len, strokes)) < 8:
        sys.exit("Expected two paddle strokes")
    for stroke in strokes:
        travel = measured[stroke[-1]] - measured[stroke[0]]
        expected = (len(stroke)-1) * 1.66 / 24
        print(f"Visible stroke {travel:.3f} rad | pointer {expected:.3f} rad")
        if not abs(travel - expected) < .04:
            sys.exit("Visible paddle lost the pointer")
    print("PASS: visible paddle travel matches the pointer and drive shaft")


if __name__ == "__main__":
    check(Path(sys.argv[1]))
