"""Track the Bell minute hand from pixels without using the shaft as a prior."""

from pathlib import Path
import sys

import numpy as np
from PIL import Image


def track(frames, projection):
    cx, cy, xx, xy, zx, zy = projection
    background = np.median(frames, axis=0)
    angles = np.arange(720) * np.pi / 360
    sine, cosine = np.sin(angles)[:, None], np.cos(angles)[:, None]
    radius = np.linspace(.24, .86, 42)
    score = np.zeros((len(frames), len(angles)))

    # Five strips taper towards the tip. Reward movement and cool enamel.
    for offset in (0, .014, -.014, .028, -.028):
        width = offset * (1 - radius) / .6
        x = sine * radius + width * cosine
        z = cosine * radius - width * sine
        u = (cx + xx*x + zx*z).astype(int)
        v = (cy + xy*x + zy*z).astype(int)
        pixels = frames[:, v, u, :].astype(float)
        change = np.abs(pixels - background[v, u]).mean(axis=3)
        enamel = (pixels[..., 1] - pixels[..., 0] + 22).clip(0, 80)
        score += ((change - 25).clip(0, 125) + .65 * enamel).mean(axis=2)

    # Find the strongest continuous path in either direction, up to 8° per
    # sample. This prevents individual gear teeth from stealing the track.
    totals = score.copy()
    previous = []
    for i in range(1, len(score)):
        choices = np.array([np.roll(totals[i-1], k) for k in range(-16, 17)])
        totals[i] += choices.max(axis=0)
        previous.append((np.arange(len(angles)) - choices.argmax(axis=0) + 16) % len(angles))
    path = [totals[-1].argmax()]
    for row in reversed(previous):
        path.append(row[path[-1]])
    weights = np.maximum(0, score - np.median(score, axis=1)[:, None])
    weights *= np.cos(angles - angles[path[::-1], None]) > np.cos(np.radians(5.5))
    return -np.unwrap(np.angle(weights @ np.exp(1j * angles)))


def check(folder):
    data = np.loadtxt(folder / 'shaft.csv', delimiter=',')
    if not np.all(np.diff(data[:, 0]) == 1) or not np.allclose(data[:, 1:7], data[0, 1:7]):
        sys.exit('Missing frame or moving dial projection')
    frames = np.stack([np.asarray(Image.open(folder / f'{int(i):03}.png').convert('RGB'))
                       for i in data[:, 0]])
    measured = track(frames, data[0, 1:7])
    expected = data[:, 7] / 3 - 2 * np.pi / 3
    measured += 2*np.pi * round((expected[0] - measured[0]) / (2*np.pi))
    error = np.degrees(measured - expected)
    seconds = (data[:, 0] - data[0, 0]) / 6  # 24 frames/s at 4x
    np.savetxt(folder / 'hand.csv', np.c_[seconds, np.degrees(expected), np.degrees(measured), error],
               delimiter=',', header='seconds,expected_deg,measured_deg,error_deg', comments='')
    p95, peak = np.percentile(abs(error), [95, 100])
    print(f'Phase error p95 {p95:.2f}°, peak {peak:.2f}°')
    if not (p95 < 3 and peak < 5):
        sys.exit('Hand lost phase or tracking failed')
    speeds = []
    for stage, mask in [('loaded', data[:, 8] == 0), ('released', data[:, 8] > 0)]:
        if mask.sum() < 15:
            sys.exit(f'Too few {stage} samples')
        rpm, reference = [np.polyfit(seconds[mask], a[mask], 1)[0] * 30 / np.pi
                          for a in (measured, expected)]
        print(f'{stage} {rpm:.2f} rpm, shaft predicts {reference:.2f}')
        if abs(rpm - reference) > .25:
            sys.exit('Hand speed inconsistent with shaft')
        speeds.append(rpm)
    if speeds[1] <= speeds[0]:
        sys.exit('No acceleration after release')
    print('PASS: visible minute hand follows the loaded and released shaft')


if __name__ == '__main__':
    check(Path(sys.argv[1]))
