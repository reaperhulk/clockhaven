"""Measure the 42 pipe taps in a fixed 30 fps Windglass replay."""

import csv
import sys
import wave
from pathlib import Path

import numpy as np


stem = Path(sys.argv[1])
with stem.with_suffix(".csv").open(encoding="utf-8") as f:
    cues = list(csv.reader(f))
if len(cues) != 42:
    sys.exit(f"Expected 42 pipe taps, got {len(cues)}")

with wave.open(str(stem.with_suffix(".wav")), "rb") as f:
    if f.getsampwidth() != 4 or f.getnchannels() != 2:
        sys.exit("Expected the stereo 32-bit Godot movie mix")
    rate = f.getframerate()
    stereo = np.frombuffer(f.readframes(f.getnframes()), dtype="<i4") / 2**31

if not stereo.size or np.max(np.abs(stereo)) >= 0.99:
    sys.exit("Missing or clipped Windglass recording")
signal = stereo.reshape(-1, 2).mean(axis=1)
onsets = np.flatnonzero(np.abs(signal) > 0.004)
if not onsets.size:
    sys.exit("Silent Windglass recording")

# The replay taps one pipe every 21 frames. Skip its initial air noise
# and window the sustained portion before the next note starts.
size = round(rate * 0.4)
window = np.hanning(size)
worst = 0.0
for i, (name, frequency) in enumerate(cues):
    start = onsets[0] + round(rate * (i * 21 / 30 + 0.055))
    tone = signal[start : start + size]
    if len(tone) != size or np.std(tone) < 0.015:
        sys.exit(f"Missing or quiet pipe {i + 1} ({name})")
    spectrum = np.abs(np.fft.rfft(tone * window, n=4 * rate))
    hz = spectrum.argmax() / 4
    if hz == 0:
        sys.exit(f"No tone for pipe {i + 1}")
    cents = abs(1200 * np.log2(hz / float(frequency)))
    if cents > 5:
        sys.exit(f"Pipe {i + 1} ({name}) played {hz} Hz, expected {frequency} Hz")
    worst = max(worst, cents)

print(f"PASS: 42 Windglass pitches, maximum error {worst:.2f} cents")
