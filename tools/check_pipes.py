"""Measure individual pipes, previews and harmonies in a fixed 30 fps Windglass replay."""

import csv
import sys
import wave
from pathlib import Path

import numpy as np


stem = Path(sys.argv[1])
audition = "--audition" in sys.argv[2:]
harmony = "--harmony" in sys.argv[2:]
keyboard = "--keyboard" in sys.argv[2:]
if keyboard:
    # Independent concert score in MIDI notes, one stop every 24 frames.
    score = [
        (48,), (62,), (71,),
        (53, 60), (62, 71), (50, 67),
        (64, 72), (53, 69), (55, 64),
        (48, 64, 67), (52, 60, 67), (50, 62, 71),
        (55, 62, 70), (53, 60, 69), (52, 64, 72),
        (50, 62, 71), (55, 62, 70), (48, 64, 72),
    ]
    cues = []
    offsets = []
    for key, chord in enumerate(score):
        for midi in chord:
            cues.append((f"key {key + 1}, MIDI {midi}", 440 * 2 ** ((midi - 69) / 12)))
            offsets.append(key * 24 / 30 + 0.12)
elif harmony:
    cues = [("C3", 130.813), ("E4", 329.628), ("G4", 391.995)]
elif audition:
    # Cancel a Bass preview, queue a Reed, then connect Bass directly.
    cues = [("C3", 130.813), ("D4", 293.665), ("C3", 130.813)]
else:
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

# Auditions are three seconds apart. Skip the initial air noise
# and window the sustained portion before the next note starts.
size = round(rate * 0.4)
window = np.hanning(size)
worst = 0.0
levels = []
interval = 3 if audition else 21 / 30
for i, (name, frequency) in enumerate(cues):
    # For a sweep, measure all three voices in the same window after
    # the third attack. The two earlier notes must still be audible.
    offset = 0.46 if harmony else i * interval + 0.055
    if keyboard:
        offset = offsets[i]
    start = onsets[0] + round(rate * offset)
    tone = signal[start : start + size]
    if len(tone) != size or np.std(tone) < 0.015:
        sys.exit(f"Missing or quiet pipe {i + 1} ({name})")
    levels.append(np.std(tone))
    spectrum = np.abs(np.fft.rfft(tone * window, n=4 * rate))
    if harmony or keyboard:
        lo = round(4 * (frequency - 5))
        peak = lo + spectrum[lo:lo + 40].argmax()
        if spectrum[peak] < 0.1 * spectrum.max():
            sys.exit(f"Missing {name} in the sustained chord")
        hz = peak / 4
    else:
        hz = spectrum.argmax() / 4
    if hz == 0:
        sys.exit(f"No tone for pipe {i + 1}")
    cents = abs(1200 * np.log2(hz / float(frequency)))
    if cents > 5:
        sys.exit(f"Pipe {i + 1} ({name}) played {hz} Hz, expected {frequency} Hz")
    worst = max(worst, cents)

if keyboard:
    print(f"PASS: Windglass keyboard, {len(score)} chords, {len(cues)} pitches, maximum error {worst:.2f} cents")
elif harmony:
    print(f"PASS: Windglass C3 E4 G4 together, maximum error {worst:.2f} cents")
elif audition:
    gain = 20 * np.log10(levels[0] / levels[2])
    if abs(gain + 6) > 1:
        sys.exit(f"Expected a −6 dB preview, measured {gain:.2f} dB")
    print(f"PASS: Windglass previews, {gain:.2f} dB, maximum error {worst:.2f} cents")
else:
    print(f"PASS: 42 Windglass pitches, maximum error {worst:.2f} cents")
