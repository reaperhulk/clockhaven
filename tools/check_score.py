"""Check decoded chamber parts and optionally export a listening copy."""
import argparse
import json
from pathlib import Path
import subprocess
import zipfile

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
SCORE = ROOT / "audio" / "score"
RATE = 32000


def decode(path):
    raw = subprocess.check_output([
        "ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "2", "-ar", str(RATE), "-"
    ])
    samples = np.frombuffer(raw, "<f4").reshape(-1, 2)
    level = np.sqrt(np.mean(samples**2))
    assert .065 < level < .085 and np.max(abs(samples)) < .9, (path, level)
    assert abs(samples[-RATE//20:]).max() < .001, f"Abrupt ending in {path}"
    return samples


def full_mix(name):
    mix = decode(SCORE / f"{name}_keys.ogg").copy()
    for part, gain in [("strings", .76), ("wind", .62)]:
        layer = decode(SCORE / f"{name}_{part}.ogg")
        assert layer.shape == mix.shape, (name, part, layer.shape, mix.shape)
        mix += gain*layer
    peak = abs(mix).max()
    assert peak*.34 < .45, (name, peak)
    balance = np.sqrt(np.mean(mix**2, axis=0))
    assert .8 < balance[0]/balance[1] < 1.25, (name, balance)
    print(f"{name} | {len(mix)/RATE:.2f}s | full level {20*np.log10(peak*.34):.1f} dBFS peak")
    return mix


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--album", type=Path)
    args = parser.parse_args()
    # Use the playback order from Godot without importing the synthesis stack.
    source = (ROOT / "chamber.gd").read_text()
    names = json.loads(source.split("const PIECES = ")[1].splitlines()[0])
    assert len(set(names)) == len(names)
    assert set(SCORE.glob("*.ogg")) == {SCORE / f"{name}_{part}.ogg" for name in names
                                        for part in ("keys", "strings", "wind")}
    total = 0
    for i, name in enumerate(names, 1):
        mix = full_mix(name)
        total += len(mix)
        if args.album:
            mp3 = subprocess.check_output([
                "ffmpeg", "-v", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-",
                "-metadata", "album=Clockhaven", "-metadata", f"title={name.title()}",
                "-metadata", f"track={i}", "-c:a", "libmp3lame", "-b:a", "160k", "-f", "mp3", "-"
            ], input=(mix*.85).tobytes())
            with zipfile.ZipFile(args.album, "w" if i==1 else "a") as album:
                album.writestr(f"{i:02} - {name.title()}.mp3", mp3)
    print(f"PASS: {len(names)} pieces, {total/RATE:.2f}s of chamber music")


if __name__ == "__main__":
    main()
