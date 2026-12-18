"""Rebuild a Grand Chime preview from the recorded bell events and frames."""
import array
import csv
from pathlib import Path
import subprocess
import sys
import wave


def render(folder, output):
    with wave.open(str(Path(__file__).resolve().parents[1] / "audio/bell.wav")) as src:
        assert src.getnchannels() == 1 and src.getsampwidth() == 2
        rate = src.getframerate()
        samples = array.array("h", src.readframes(src.getnframes()))
        if sys.byteorder != "little":
            samples.byteswap()
    with (folder / "notes.csv").open(newline="", encoding="utf-8") as source:
        notes = list(csv.DictReader(source))
    if not notes or len(list(folder.glob("???.jpg"))) != 288:
        raise ValueError("Expected a full 12-second performance")
    mix = [0.] * (12 * rate)
    # Each clock has one voice. A second strike replaces its own tail.
    ends = [len(mix)] * 3
    for event in reversed(notes):
        i = int(event["clock"])
        start = round(int(event["frame"]) * rate / 24)
        pitch = float(event["pitch"])
        gain = 10 ** (float(event["gain"]) / 20)
        stop = min(ends[i], start + int((len(samples) - 1) / pitch))
        for j in range(start, stop):
            at = (j - start) * pitch
            lo = int(at)
            value = samples[lo] + (at - lo) * (samples[lo + 1] - samples[lo])
            mix[j] += gain * value * min(1., (stop - j) / (rate * .01))
        ends[i] = start
    peak = max(map(abs, mix)) / 32768
    if not 0 < peak < 1:
        raise ValueError(f"Check bell mix peak {peak}")
    print(f"{len(notes)} hits, peak {peak:.3f}")
    audio = array.array("h", map(round, mix))
    if sys.byteorder != "little":
        audio.byteswap()
    subprocess.run([
        "ffmpeg", "-v", "error", "-framerate", "24", "-i", str(folder / "%03d.jpg"),
        "-f", "s16le", "-ar", str(rate), "-ac", "1", "-i", "pipe:0",
        "-c:v", "libx264", "-threads", "3", "-pix_fmt", "yuv420p", "-crf", "16",
        "-c:a", "aac", "-b:a", "128k", "-movflags", "+faststart", str(output)
    ], input=audio.tobytes(), check=True)


if __name__ == "__main__":
    render(Path(sys.argv[1]), Path(sys.argv[2]))
