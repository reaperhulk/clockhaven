"""Compare both rendered tooth patterns to the belt through two gear changes."""
from pathlib import Path
import sys

import numpy as np
from PIL import Image

root = Path(sys.argv[1])
axes = np.loadtxt(root / "race.csv", delimiter=",", max_rows=2)
rows = np.loadtxt(root / "race.csv", delimiter=",", skiprows=2)
if axes.shape != (2, 6) or not np.isfinite(axes).all():
    sys.exit("Invalid race projection")
if rows.shape != (72, 3) or not np.isfinite(rows).all():
    sys.exit("Incomplete race recording")
frame, drive, fast = rows.T
if not np.array_equal(frame, np.arange(72)) or not np.array_equal(fast, (frame >= 24) & (frame < 50)):
    sys.exit("Missing samples or shift")
expected = (drive-drive[0])*18
if np.max(np.abs(np.diff(expected))) >= np.pi or np.ptp(np.diff(expected)) < 0.2:
    sys.exit("Aliased or constant input speed")


def annulus(teeth, projection):
    # The large ring extends past the image. Keep complete radial
    # samples on the visible arc, spanning both sides of the pitch circle.
    cx, cy, xx, xy, zx, zy = projection
    theta = np.linspace(-np.pi, np.pi, 3600, endpoint=False)
    r = teeth + np.linspace(-0.8, 1.35, 14)[:, None]
    x = cx + r*(xx*np.sin(theta) + zx*np.cos(theta))
    y = cy + r*(xy*np.sin(theta) + zy*np.cos(theta))
    keep = ((x >= 0) & (x < 1280) & (y >= 0) & (y < 800)).all(axis=0)
    if keep.sum()*teeth < 3600*5:
        sys.exit("Fewer than five teeth in view")
    return y[:, keep].astype(int), x[:, keep].astype(int), np.exp(1j*teeth*theta[keep])


samples = [annulus(n, p) for n, p in zip((18, 144), axes)]
signals = [[], []]
for i in range(72):
    with Image.open(root / f"{i:03}.jpg") as image:
        if image.size != (1280, 800):
            sys.exit("Unexpected race frame size")
        red = np.asarray(image)[:, :, 0]
        for signal, (y, x, _) in zip(signals, samples):
            signal.append(red[y, x].mean(axis=0))

# Brass and copper both have high red contrast against the dark deck.
# Subtract stationary detail, then track a cycle for every passing tooth.
phases = []
for teeth, (_, _, wave), signal in zip((18, 144), samples, signals):
    contrast = signal - np.mean(signal, axis=0)
    phasor = contrast @ wave / wave.size
    phase = np.unwrap(np.angle(phasor))
    visible = phase-phase[0]
    phases.append(phase)
    target = expected if teeth == 18 else -expected
    error = np.abs(visible-target)/(2*np.pi)
    print(teeth, "teeth | contrast", abs(phasor).min(), "| peak error in teeth", error.max(),
          "| radians", visible[-1]/teeth, "| expected", target[-1]/teeth)
    if abs(phasor).min() < 1 or error.max() > 0.08:
        sys.exit("Lost tooth or incorrect travel")

# Convert the axle separation back into deck coordinates. Viewed along
# the line of centers one crest must face a valley, half a cycle away.
# The pinion faces the reverse direction, an integer nine extra cycles.
basis = axes[0, 2:].reshape(2, 2).T
dx, dz = np.linalg.solve(basis, axes[0, :2]-axes[1, :2])
if abs(np.hypot(dx, dz) - 162) > 0.1:
    sys.exit("Axles separated beyond pitch contact")
bearing = np.arctan2(dx, dz)
cycles = (phases[0]+phases[1]-(18+144)*bearing)/(2*np.pi)
alignment = np.abs(cycles % 1 - 0.5).max()
slip = np.abs(cycles-cycles[0]).max()
print("Peak visible contact error in teeth", alignment, "| change from first frame", slip)
if alignment > 0.1 or slip > 0.08:
    sys.exit("Input pinion and ring lost contact phase")
