"""Render six bronze bells in the starter mechanism's pentatonic scale."""
from pathlib import Path
import wave

import numpy as np

RATE = 32000
ROOT = Path(__file__).resolve().parents[1] / "audio"


def bell(hz):
    t = np.arange(round(RATE * 1.65)) / RATE
    tone = np.zeros_like(t)
    # Slightly split modes give the body a slow beat. Keep the minor
    # third short so four consecutive pitches can overlap cleanly.
    for ratio, level, decay in (
        (.501, .29, .34), (1., .69, .4), (1.196, .10, .088),
        (1.505, .13, .15), (2.005, .29, .20), (2.73, .11, .07),
        (4.14, .055, .035),
    ):
        freq = ratio * hz
        pair = np.sin(2*np.pi*freq*t) + .38*np.sin(2*np.pi*(freq+1.3)*t)
        tone += pair * level * np.exp(-t/decay)
    tone *= (1 - np.exp(-t/.003)) * np.minimum(1, (t[-1]-t)/.055)
    return np.round(tone * (.26 * 32767 / np.max(abs(tone)))).astype("<i2")


if __name__ == "__main__":
    for i, hz in enumerate((392, 440, 494, 587, 659, 784)):
        with wave.open(str(ROOT / f"sky_bell{i}.wav"), "wb") as out:
            out.setparams((1, 2, RATE, 0, "NONE", ""))
            out.writeframes(bell(hz).tobytes())
