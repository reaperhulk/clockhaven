"""Render Clockhaven's chamber score. Requires NumPy, SciPy and FFmpeg."""
import subprocess
from pathlib import Path

import numpy as np
from scipy.signal import fftconvolve, butter, sosfilt

OUTPUT = Path(__file__).resolve().parents[1] / "audio" / "score"
RATE = 32000
# Bass and three moving inner lines. G major, with excursions to E minor.
VOICES = {
    "G": (43, 59, 62, 67), "g": (35, 55, 62, 69),
    "E": (40, 55, 59, 66), "e": (40, 54, 59, 67),
    "C": (36, 55, 60, 64), "c": (40, 55, 60, 67),
    "D": (38, 54, 62, 69), "d": (42, 57, 62, 64),
    "A": (33, 55, 60, 64), "a": (45, 57, 60, 67),
    "B": (35, 54, 59, 62), "b": (35, 57, 63, 66),
    "F": (41, 57, 60, 65), "S": (38, 55, 62, 69),
}
# Each character is one eighth note. A dash sustains a note, a dot leaves space.
SCALE = [59,60,62,64,66,67,69,71,72,74,76,78,79]
PIECES = [
    ("lanterns", 74, "GdECgADSGBeCaSDG", [
        "..5-79", "6--4--", "3-2-0-", "1---..", "..2-57", "6-53--", "2--.46", "5---..",
        "7-9-:9", "7--4--", "5-4-3-", "1-3-5-", "6-8-7-", "5--.32", "4-6-4-", "5-----"]),
    ("frost", 61, "EeCBaCbEeGFCABbE", [
        "7---.6", "5-4-3-", "..5-8-", "7---..", "6-3-1-", "0-13--", "4--.20", "3-----",
        "..7-9-", ":--9--", "8-6-5-", "3--.5-", "6---31", "2--0--", "4-----", "3-----"]),
    ("wings", 92, "CGaDgCSDGdECaCDG", [
        "3-5.8-", "7--.52", "1--36-", "4-2-..", "2-5.7-", "8-7-5-", "6-5-2-", "4---..",
        "5-7.9-", "6--.49", ":-9-7-", "8--53-", "1-3-6-", "5--.31", "2-4-6-", "5-----"]),
    ("river", 68, "gCGeaBCEcDgCAaSG", [
        "..2-0-", "1--35-", "2---..", "0---..", "1-3-6-", "7--42-", "3--.1-", "0-----",
        "5--3--", "4--.62", "7-652-", "3---..", "1-3-5-", "6--8--", "9-7-6-", "5-----"]),
    # The second set changes meter and articulation between districts.
    # Foundry, in four. The upper strings answer the bass on the offbeats.
    ("foundry", 88, "EeCgAcDb" "ECGdaCDS" "EgCaBbeE", [
        "3--.7-54", "3-2-0-..", ".13-5--3", "2---..0-", "1-36--53", "5--31-..", "2-4-69-6", "4---.20-",
        "7--9:-97", "8-5-3---", "9-75--2-", "4--.6-9-", "8--6:--8", "5-3-1-..", "4-6-9-:9", "6---5---",
        "3--.7-54", "2-0-.25-", ".13-5--8", "6-53--1-", "2-4-7--2", "4---..0-", "3-57--54", "3-------"]),
    # Sluices, five eighths grouped 3+2. A brief answer reverses the grouping.
    ("sluices", 69, "aECGADSG" "CBaEFCSD" "aECgADSG", [
        "6--31", "0-3--", ".13-5", "2--..", "1--36", "4-26-", "5-2--", "0----",
        "8-5-3", "7-4-2", "6-3-1", "5----", "6-81-", "3-5--", "2-5-6", "4---.",
        "6--38", "7-53-", ".13-5", "2--70", "1--36", "4-69-", "6--25", "5----"]),
    # Canopy, two swaying dotted quarters. A reed takes the second phrase.
    ("canopy", 81, "CeGDCaSG" "eBaCGdSD" "CeGDAaSG", [
        "8--5-3", "7--5--", "2-57-9", "6---..", "8-53-1", "3-16--", "5-2-6-", "7-----",
        "3-57-:", "9--74-", "6-8-:-", "8--.53", "2-5-7-", "6--4-2", "5--96-", "4-----",
        "3--5-8", "7--3--", "2-57-9", "6--.42", "1-36-8", "6-35-1", "2--5-6", "5-----"]),
    # Meridian, a slow hymn in four with a low register opening.
    ("meridian", 65, "GcEaCDSG" "CBaEeCDS" "GcEaCSDG", [
        "2---.0-2", "3-----..", "5---4-3-", "1-------", "3--5--8-", "6---4---", "5-6-5-2-", "0-------",
        "8---5-3-", "7---4-2-", "6--8:---", "7-----..", "5-7-:-9-", "8---3---", "4-6-9--:", "9---6---",
        "7---.5-7", "8-----..", "7---5-3-", "6-----1-", "3--5--8-", "9---5---", "6-4-2-4-", "5-------"]),
]


def render(index):
    name, tempo, chords, melody = PIECES[index]
    rng = np.random.default_rng(1771 + index)
    beat = 60 / tempo
    ticks_per_bar = len(melody[0])
    bars = len(chords)
    size = int((bars*ticks_per_bar/2*beat + 4.5)*RATE)
    parts = np.zeros((3, size, 2), dtype=np.float32)

    def voice(layer, note, start, length, gain, pan, kind):
        note += (0, 0, 2, -5, 3, -2, 5, -4)[index]
        hz = 440 * 2**((note-69)/12)
        start = max(0, int((start + rng.normal(0, .009))*RATE))
        t = np.arange(min(size-start, int((length+1.8)*RATE))) / RATE
        drift = rng.uniform(-.003,.003)
        phase = 2*np.pi*hz*t*(1+drift)
        if kind in ("pluck", "key"):
            key = kind == "key"
            decay = (.57 if key else .27) * (360/hz)**.21
            partials = [(1,1), (2.002,.26), (3.01,.10), (5.41,.14)] if key else [(1,.86),(2,.42),(3,.22),(4.02,.11),(6,.04)]
            sound = sum(vol*np.sin(f*phase)*np.exp(-t*f**.62/decay) for f,vol in partials)
            sound += .13*rng.normal(size=len(t))*np.exp(-t/.008)
            sound *= (1-np.exp(-t/.003))*np.exp(-np.maximum(t-length,0)/.25)
        else:
            bow = kind in ("bow", "short")
            vibrato = np.sin(t*2*np.pi*rng.uniform(4.6,5.6)+rng.uniform(0,6))
            phase += (.0045 if bow else .0027)*hz/5*vibrato*(1-np.exp(-t/.29))
            # A small section, with independent bow changes and intonation.
            harmonics = [1,.51,.36,.31,.22,.15,.12,.09,.06,.05,.04,.03] if bow else [1,.16,.085,.021,.009]
            sound = np.zeros_like(t)
            for k,vol in enumerate(harmonics,1):
                partial = hz*k
                if partial>9500: break
                body = .65+.45*np.exp(-((partial-520)/240)**2)+.4*np.exp(-((partial-2000)/700)**2)
                sound += vol*body*np.sin(phase*k+rng.uniform(0,6))
            breath = rng.normal(size=len(t))
            sound += sosfilt(butter(2,[700,4200],fs=RATE,btype="bandpass",output="sos"),breath)*(.045 if bow else .075)
            attack, release = (.39,.37) if bow else (.095,.16)
            if kind=="short": attack, release = .055,.125
            sound *= (1-np.exp(-t/attack))*np.exp(-np.maximum(t-length,0)/release)
            sound *= .85+.15*np.sin(t*3.7+drift*500)
        sound *= gain
        sound[-640:] *= np.linspace(1,0,640)
        parts[layer,start:start+len(t)] += sound[:,None]*np.sqrt([1-pan,pan])

    for bar,(chord,motif) in enumerate(zip(chords,melody,strict=True)):
        assert len(motif)==ticks_per_bar
        line = VOICES[chord]
        at = bar*ticks_per_bar/2*beat + .18
        swell = .78 + .24*np.sin(np.pi*(bar%8)/8)
        if bar==bars-1: swell *= .74
        voice(0,line[0],at,beat*1.6,.67*swell,.47,"pluck")
        if name=="foundry":
            pattern = [(1,2),(3,3),(4,1),(6,2)]
        elif name=="sluices":
            pattern = [(1,1),(3,3),(4,2)] if bar//8!=1 else [(2,3),(3,2)]
        elif name=="canopy":
            pattern = [(1,2),(2,1),(3,3),(5,2)]
        elif name=="meridian":
            pattern = [(2,1),(4,2),(5,3)] if bar%2==0 else [(3,2),(4,1)]
        else:
            notes = [(1,2,3,2), (2,1,3), (1,2,3,1,2), (2,3,1,2)][index]
            pattern = list(enumerate(notes,1))
        if bar%4==3: pattern = pattern[:2]
        for step,j in pattern:
            voice(0,line[j],at+step*beat/2,beat*.9,.29*swell,.3+.11*j,"pluck")
        for j,pitch in enumerate(line):
            for seat in range(3):
                pan = .13+.23*j+seat*.04
                accents = ()
                if bar%4!=3 and j:
                    if name=="wings": accents = (1.,2.)
                    elif name=="foundry": accents = (.5,2.5) if j==1 else (1.5,3.5)
                    elif name=="sluices": accents = (0.,1. if bar//8==1 else 1.5)
                if accents:
                    for step in accents:
                        voice(1,pitch,at+step*beat,beat*.36,.115*swell,pan,"short")
                else:
                    voice(1,pitch,at+rng.uniform(-.09,.09),beat*(ticks_per_bar/2-.18),
                          (.21 if not j else .12)*swell,pan,"bow")
        for pos,char in enumerate(motif):
            if char in ".-": continue
            pitch = SCALE[ord(char)-48]
            ticks = 1
            while pos+ticks<ticks_per_bar and motif[pos+ticks]=="-": ticks += 1
            moment = at+pos*beat/2
            length = ticks*beat/2
            if bar%8<4 or bar>=bars-2:
                voice(0,pitch+(0 if name in ("river","meridian","canopy") else 12),moment,length,.28*swell,.38,"key")
            if bar%8>=3 or 8<=bar<16:
                voice(2,pitch,moment,length*.93,.46*swell,.6,"wind")
        if bar%8<3:
            voice(2,line[3],at+beat*.45,beat*(ticks_per_bar/2-1),.31*swell,.62,"wind")
    # Stereo room reflections and a diffuse tail, baked once per channel.
    for channel in range(2):
        t = np.arange(int(2.4*RATE))/RATE
        room = rng.normal(size=len(t))*np.exp(-t/.39)*(1-np.exp(-t/.04))
        room = sosfilt(butter(2,4100,fs=RATE,output="sos"),room)
        room /= np.linalg.norm(room)
        for layer in parts:
            wet = fftconvolve(layer.mean(axis=1),room)[:size]
            layer[:,channel] += .27*wet
    output = []
    for stem,layer in zip(("keys","strings","wind"),parts):
        layer *= .075 / np.sqrt(np.mean(layer**2))
        layer[-RATE:] *= np.linspace(1,0,RATE)[:,None]
        path = OUTPUT / f"{name}_{stem}.ogg"
        subprocess.run(["ffmpeg","-v","error","-y","-f","f32le","-ar",str(RATE),"-ac","2",
                        "-i","-","-c:a","libvorbis","-q:a","3",str(path)],input=layer.tobytes(),check=True)
        output.append(float(np.max(abs(layer))))
    print(name, output,flush=True)


if __name__=="__main__":
    OUTPUT.mkdir(exist_ok=True)
    for piece in range(len(PIECES)):
        render(piece)
