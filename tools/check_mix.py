"""Check the PCM mix of the 30 Hz lift replay, before lossy encoding."""
import math
from pathlib import Path
import subprocess
import sys
import wave

import numpy as np


def check_cam(signal):
    # Each four-second scene crosses its cam 1.5 seconds in. Isolate
    # the two strikes in the actual mix, including the moving pallets.
    for frame, notes in [(45, (392, 494)), (165, (494, 392))]:
        for offset, hz in zip((0, 5), notes):
            start = (frame + offset) * 1600
            window = signal[start:start+4800]
            spectrum = abs(np.fft.rfft(window * np.hanning(len(window)), 48000))
            measured = np.argmax(spectrum)
            assert abs(measured-hz) <= 4 and spectrum[hz] > 15, (frame, hz, measured)
    print("PASS: lighter and heavier chimes in the motor mix at both load changes")


def check_tables(signal, log):
    # Match the die waveform even when the shifter lands in the same
    # frame. Godot mixes the sound slightly before drawing the contact.
    events = []
    for line in Path(log).read_text().splitlines():
        if line.startswith("Strike "):
            site, frame, side = map(int, line.split()[1:])
            events.append((frame + (180 if site == 8 else 0), side))
    assert len(events) == 40 and sum(side for _, side in events) == 14
    errors = []
    for face in range(2):
        sample = Path(__file__).resolve().parents[1] / "audio" / f"die{face}.wav"
        raw = subprocess.check_output([
            "ffmpeg", "-v", "error", "-i", sample, "-ar", "48000",
            "-ac", "1", "-f", "f32le", "-",
        ])
        ref = np.frombuffer(raw, dtype="<f4")[:1600]
        for frame, side in events:
            if side != face:
                continue
            window = signal[(frame-2)*1600:(frame+2)*1600]
            score = np.correlate(window, ref) / np.dot(ref, ref)
            assert score.max() > .15, (frame, face, score.max())
            errors.append(abs(score.argmax()/1600 - 2))
    assert max(errors) <= 1.5, max(errors)
    print(f"PASS: {len(events)} coin impacts within {max(errors):.2f} frames of contact")


def check(path, cam=False, mint_log=None):
    if Path(path).suffix == ".wav":
        # Godot's PNG writer stores the stereo mix alongside the frames.
        with wave.open(str(path), "rb") as stream:
            assert stream.getparams()[:3] == (2, 4, 48000), stream.getparams()
            pcm = stream.readframes(stream.getnframes())
        signal = np.frombuffer(pcm, dtype="<i4").astype(np.float32) / 2**31
    else:
        pcm = subprocess.check_output([
            "ffmpeg", "-v", "error", "-i", path, "-map", "0:a:0",
            "-ar", "48000", "-ac", "2", "-f", "f32le", "-",
        ])
        signal = np.frombuffer(pcm, dtype="<f4")
    frames = len(signal) // 3200
    assert frames >= (240 if cam else 360), f"Short recording at {frames} frames"
    peak = np.abs(signal[:3200*frames].reshape(frames, -1)).max(axis=1)
    assert np.isfinite(peak).all() and peak.max() < 0.8, "No mix headroom"
    if mint_log:
        return check_tables(signal[::2], mint_log)
    if cam:
        return check_cam(signal[::2])
    for first, end in [(0, 21), (65, 82), (176, 218)]:
        assert peak[first:end].max() < 0.0001, f"Unexpected audio at {first}:{end}"
    # The mixer can start one video frame before the corresponding draw.
    # Detect fresh transients independently of each sample's decaying tail.
    onsets = np.flatnonzero((peak > 0.02) & (peak > 2*np.roll(peak, 1)))
    hand = onsets[onsets < 140]
    expected = [25, 31, 37, 43, 49, 55, 85, 91, 97, 103, 109, 115, 121]
    assert len(hand) == len(expected) and np.max(np.abs(hand-expected)) <= 2, hand
    for shift in [156, 222, 266]:
        assert peak[shift-2:shift+5].max() > 0.12, f"Missing shift at {shift}"
    assert peak[154:163].max() > 0.19, "Missing loaded stop"
    powered = onsets[onsets > 280]
    assert len(powered) == 3 and np.max(np.abs(powered-[284, 321, 357])) <= 2, powered
    assert peak[powered].mean() < peak[hand].mean(), "Motor masks hand strokes"
    print(f"PASS: {len(hand)} hand ticks, quiet retrace and stall, "
          f"powered restart, {20*math.log10(peak.max()):.1f} dBFS peak")


if __name__ == "__main__":
    check(sys.argv[1], "--cam" in sys.argv, sys.argv[3] if "--mint" in sys.argv else None)
