"""Measure the visible pin and impact timing in tests/press.gd's 30 Hz movie."""
from pathlib import Path
import subprocess
import sys
import numpy as np


def check(movie):
    trace = np.loadtxt(movie.with_suffix(".csv"), delimiter=",", skiprows=1)
    assert trace.shape == (420, 8)
    decode = ["ffmpeg", "-v", "error", "-i", str(movie)]
    offsets = []
    with subprocess.Popen(decode + ["-an", "-frames:v", "420", "-pix_fmt", "rgb24", "-f", "rawvideo", "-"],
                          stdout=subprocess.PIPE) as stream:
        for frame, x, y, _, ax, ay, dx, dy in trace:
            rgb = np.frombuffer(stream.stdout.read(1280*800*3), dtype=np.uint8)
            assert rgb.size == 1280*800*3, f"Missing frame {frame}"
            pixels = rgb.reshape(800, 1280, 3)
            # Median patches tolerate compression and edge smoothing.
            # Check both finishes independently of the enamel pin.
            for name, u, v, low, high in (("bronze anvil", ax, ay, 0.27, 0.53),
                                          ("gold die", dx, dy, 0.54, 0.83)):
                col, row = round(u), round(v)
                assert 3 <= col < 1277 and 2 <= row < 798, f"{name} out of frame at {frame}"
                r, g, b = np.median(pixels[row-2:row+3, col-3:col+4], axis=(0, 1))
                assert r > 75 and low*r < g < high*r and b < 0.65*g, (
                    f"{name} obscured at frame {frame}, RGB {r}, {g}, {b}")
            left, top = round(x)-24, round(y)-24
            red, green, blue = pixels[top:top+48, left:left+48].astype(float).T
            weights = np.clip(np.minimum(green, blue)-red-38, 0, 120)
            weights[green < 158] = 0
            assert weights.sum() > 250, f"Crank pin hidden at frame {frame}"
            dx, dy = np.mgrid[:48, :48]+0.5
            offsets.append(np.hypot(np.average(dx, weights=weights)+left-x,
                                    np.average(dy, weights=weights)+top-y))
        assert stream.wait() == 0
    pcm = subprocess.check_output(decode + ["-vn", "-ac", "1", "-ar", "48000", "-f", "f32le", "-"])
    peak = np.abs(np.frombuffer(pcm, "<f4")[:420*1600]).reshape(420, -1).max(axis=1)
    events = np.flatnonzero((peak > 0.018) & (peak > 2*np.roll(peak, 1)))
    contacts = np.flatnonzero(trace[:, 3])
    print("Peak pin error", max(offsets), "px at", np.argmax(offsets),
          "| audio events", events, "| die contacts", contacts)
    assert max(offsets) < 3
    assert peak.max() < 0.8 and peak[212:259].max() < 0.0001
    expected = np.sort(np.r_[contacts, 87, 336])  # Include the two gear changes.
    assert events.shape == expected.shape and max(abs(events-expected)) <= 2
    print("PASS: visible crank, die and anvil, synchronized impacts and silent stall")


if __name__ == "__main__":
    check(Path(sys.argv[1]))
