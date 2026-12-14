"""Measure both translating gear faces in the player's view of Tideforge."""

from pathlib import Path
import sys

import numpy as np
from PIL import Image

from check_tidal import track


def check(folder):
    rows = np.loadtxt(folder / "coupling.csv", delimiter=",")
    frame, shaft, contact, held = rows[:, :4].T
    assert np.all(frame == np.arange(len(rows)))
    assert np.all(np.diff(shaft) > 0)
    assert np.all(contact == contact[0])
    crossing = np.searchsorted(shaft, contact[0])
    assert held[crossing - 1] and held[crossing]
    assert (held[:crossing].sum() > 20 and held[crossing:].sum() >= 6
            and not held[-1])
    # Reproject each frame as the pinion travels along its journal.
    # Unwrap after sampling so whole tooth periods survive the stroke.
    phases = {12: [], 24: []}
    for row in rows:
        with Image.open(folder / f"{int(row[0]):03d}.jpg") as image:
            data = np.asarray(image)[None, ...]
            for circle in row[4:].reshape(2, 7):
                phases[int(circle[0])].append(track(data, circle)[0])
    for teeth, samples in phases.items():
        measured = np.unwrap(np.array(samples) * teeth) / teeth
        expected = np.maximum(shaft - contact, 0) if teeth == 12 else -shaft / 2
        residual = measured - expected
        error = np.abs(np.degrees(residual - residual.mean()))
        print(f"{teeth} teeth | peak {error.max():.2f}° | contact frame {crossing} | "
              f"contact error {error[crossing]:.2f}°")
        assert len(samples) == len(rows) and error.max() < 3
    print("PASS: visible paddle drive through first tooth contact and motor return")


if __name__ == "__main__":
    check(Path(sys.argv[1]))
