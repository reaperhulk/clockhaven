"""Measure Zodiac motion from the twelve hours and 72 gold ticks on the dial."""

from pathlib import Path
import sys

import numpy as np
from PIL import Image


def check(folder):
    trace = np.loadtxt(folder / 'dial.csv', delimiter=',')
    if not np.all(np.diff(trace[:, 0]) == 1):
        sys.exit("Missing dial frames")
    angles = np.linspace(0, 2*np.pi, 1440, endpoint=False)
    radii = np.r_[np.linspace(1.40, 1.68, 10), np.linspace(1.76, 1.98, 10)]
    x = np.sin(angles[:, None])*radii
    z = np.cos(angles[:, None])*radii
    sector = angles[:len(angles)//12]
    hours = np.exp(-12j*sector)
    ticks = np.exp(-72j*sector)
    phase = []
    for i, cx, cy, xx, xy, zx, zy, _, _ in trace:
        with Image.open(folder / f'{int(i):03}.jpg') as image:
            w, h = image.size
            if w*5 != h*8:
                sys.exit("Use a 16:10 viewport")
            u = ((cx + xx*x + zx*z)*w/1280).astype(int)
            v = ((cy + xy*x + zy*z)*h/800).astype(int)
            pixels = np.asarray(image)[v,u].astype(float)
        gold = (pixels[..., 0] - pixels[..., 2]).clip(0, 110)
        # Fold the dial onto one hour. The twelve repetitions agree on
        # the inlay, while the rising bands and cursor cover a minority.
        gold = np.median(gold.reshape(12, len(sector), len(radii)), axis=0)
        phase.append([gold[:, :10].mean(axis=1) @ hours, gold[:, 10:].mean(axis=1) @ ticks])
    # The hour marks resolve whole ticks even if a fast frame travels
    # more than half a tick. Align both tracks using only image data.
    coarse, fine = np.angle(phase).T
    coarse = np.unwrap(coarse)/12
    residual = fine - 72*coarse
    offset = np.angle(np.exp(1j*residual).mean())
    correction = np.angle(np.exp(1j*(residual-offset)))/72
    visible = coarse + correction
    shaft = trace[:, 7]/5
    error = visible-shaft
    peak = np.max(np.abs(np.degrees(error - np.median(error))))
    print(f"Peak travel error {peak:.2f}°")
    pressed = np.flatnonzero(trace[:, 8])
    if len(pressed) < 30:
        sys.exit("Missing clockwise drag")
    for label, span in [('motor',slice(0,pressed[0])), ('hand',pressed),
                        ('release',slice(pressed[-1]+1,None))]:
        a, b = visible[span], shaft[span]
        print(f"{label} | visible {np.ptp(a):.3f} rad | predicted {np.ptp(b):.3f} rad")
        if len(a)<10 or not (a[-1]-a[0]>.05 and abs(np.ptp(a)-np.ptp(b))<.05):
            sys.exit("Incorrect direction or speed")
    if not peak < 0.5:
        sys.exit("Zodiac dial lost phase or tracking failed")
    print("PASS: rendered ticks follow the 5:1 drive under power and by hand")


if __name__ == '__main__':
    check(Path(sys.argv[1]))
