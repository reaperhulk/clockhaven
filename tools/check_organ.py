"""Check the Master bus recording from the Windglass keyboard replay."""

import math
import sys
import wave
from array import array

with wave.open(sys.argv[1], "rb") as recording:
    if recording.getsampwidth() != 2 or recording.getnchannels() != 2:
        sys.exit("Expected stereo 16-bit PCM")
    seconds = recording.getnframes() / recording.getframerate()
    if seconds < 8:
        sys.exit(f"Incomplete keyboard replay ({seconds:.2f} s)")
    samples = array("h", recording.readframes(recording.getnframes()))
    if sys.byteorder != "little":
        samples.byteswap()

peak = max(map(abs, samples)) / 32768
rms = math.sqrt(sum(x * x for x in samples) / len(samples)) / 32768
if rms < 0.003 or peak >= 0.99:
    sys.exit(f"Quiet or overloaded organ mix (peak {peak}, RMS {rms})")
print(f"Windglass replay {seconds:.2f} s, peak {20 * math.log10(peak):.2f} dBFS")
