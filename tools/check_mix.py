"""Check the PCM mix of the 30 Hz lift replay, before lossy encoding."""
import math
from pathlib import Path
import subprocess
import sys
import wave

import numpy as np


def check_press(signal):
    # Align by audible onset. The mixer can start a block before the picture.
    for channel in range(2):
        samples = signal[channel::2]
        audible = np.flatnonzero(abs(samples) > .001)
        starts = audible[np.diff(audible, prepend=-5000) > 2000]
        assert len(starts) == 42, starts
        hits = np.array([samples[t:t+18000] for t in starts])
        levels = 20*np.log10(np.std(hits, axis=1))
        assert np.ptp(levels) < .5 and abs(hits).max() < .2, levels
        # Each seventh strike has the same tuning in both takes.
        repeats = np.diag(np.corrcoef(hits), 7)
        assert repeats[:14].min() > .99 and repeats[21:].max() < .9, repeats
    print("PASS: 21 distinct press strikes within 0.5 dB of the reference")


def settled_pan(clip):
    # Godot 4.8 ramps the previous impact's pan over the first mixer block.
    # Measure the stereo position on the sustained part of this mono sample.
    onset = np.flatnonzero(abs(clip).max(axis=1) > .001)
    assert onset.size, "Silent contact"
    left, right = abs(clip[onset[0]+512:]).max(axis=0)
    assert left+right > .001, "Missing tail after pan interpolation"
    return (right-left)/(right+left)


def check_levels(signal):
    # Same five sounds of the game mix on three successive passes.
    takes = signal[:3*192*3200].reshape(3, 192, 1600, 2)
    for name, start, end in [("press", 6, 22), ("ratchet", 22, 37),
                             ("bell", 37, 89), ("gears", 98, 124),
                             ("score", 136, 185)]:
        clips = takes[:, start:end]
        if name in ("press", "ratchet"):
            expected = ((230 if name == "press" else 1010)-640)/1280
            assert abs(clips[2]).max() < .000001, name
            for clip in clips[:2]:
                assert abs(settled_pan(clip.reshape(-1, 2))-expected) < .01, name
            # Panning preserves the sum. Compare gain across the full attack
            # even when the earlier strike on this pooled voice was elsewhere.
            clips = clips.mean(axis=3, keepdims=True)
        rms = np.sqrt(np.mean(clips**2, axis=(1, 2)))
        assert rms[0].min() > .0001, (name, rms)
        delta = 20 * np.log10(np.maximum(rms[1:], 1e-10) / rms[0])
        if name in ("gears", "score"):
            assert np.all(abs(delta) < .15), (name, delta)
        else:
            assert np.all(abs(delta[0] + 9) < .15), (name, delta)
            assert rms[2].max() < .000001, (name, rms)
        print(name, "Soft and Off relative to Full (dB)", delta.astype(float).round(2).tolist())
    print("PASS: effects levels and independent score and gears")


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


def check_workshop_stereo(signal):
    stereo = signal.reshape(-1, 2)
    # Every second tooth of the 16-tooth roof input. The grip reverses
    # after the first hit, payment occurs at frame 90, mute at 185.
    for start, stop in [(0, 23), (35, 64), (76, 86), (191, 209)]:
        assert np.max(abs(stereo[1600*start:1600*stop])) < .0001, (start, stop)
    gains = []
    sustained = []
    pitches = []
    for index, frame in enumerate([27, 68, 99, 114, 130, 145, 162, 181]):
        sample = Path(__file__).resolve().parents[1] / "audio" / f"workshop{1-index%2}.wav"
        with wave.open(str(sample)) as stream:
            assert stream.getparams()[:3] == (1, 2, 32000)
            raw = np.frombuffer(stream.readframes(1000), dtype="<i2") / 32768
        # Resample to 48 kHz. Differencing removes the low shift tail
        # that would mask a quiet mechanical contact at frame 145.
        # Identify the played pitch from the recording independently of
        # the game's torque calculation. Keep the original gain threshold.
        segment = stereo[frame*1600-2000:frame*1600+3200]
        window = np.diff(segment.mean(axis=1))

        def match(pitch):
            ref = np.diff(np.interp(np.arange(1440)*2/3*pitch, np.arange(len(raw)), raw))
            return np.correlate(window, ref) / np.dot(ref, ref), ref

        candidates = ((p, *match(p)) for p in np.arange(.90, 1.021, .002))
        pitch, score, ref = max(candidates, key=lambda pair: pair[1].max())
        pitches.append(pitch)
        assert abs(score.argmax()-2000) <= 1600, f"Late or early contact at {frame}"
        assert score.max() > .20, f"Missing workshop strike at {frame}"
        # Both channels must contain the same event at the same
        # pitch and time, including under the gear shift at frame 145.
        start = score.argmax()
        event = np.diff(segment[start:start+len(ref)+1], axis=0)
        gains.append(ref @ event / (ref @ ref))
        # Match both channels after the first panner block, still rejecting
        # the overlapping gear shift by correlating with the pitched tooth.
        sustained.append((np.hanning(len(ref)-512)*ref[512:]) @ event[512:])
    left, right = np.array(gains).T
    for channel in (left, right):
        assert min(channel) > .20, channel
        assert max(channel[2:]) < min(channel[:2])*.6, "Motor masks hand strokes"
    print("Workshop pitches", np.round(pitches, 3))
    assert np.allclose(pitches[:2], [1.014, 1.009], atol=.003)
    assert max(pitches[2:]) < 1., "Missing torque response"
    left, right = np.array(sustained).T
    pan = (right-left)/(right+left)
    print("Workshop pan", pan.round(3))
    assert np.all(abs(pan[2:]-[-.325,-.325,.325,.325,0,0]) < .045), pan
    print("PASS: eight workshop contacts, quiet retrace, powered handoff, stereo tracking and mute")


STARTER_PITCHES = [392, 440, 494, 587, 659, 784]


def check_scored_opening(signal):
    # Same 24 fps gestures, with Lanterns already playing at Full.
    frames = signal[:405*2000].reshape(405, 2000)
    for frame, hz in zip(range(35,111,15), STARTER_PITCHES):
        tail = frames[frame+1:frame+5].ravel()
        # A bass note may legitimately dominate the whole spectrum.
        band = abs(np.fft.rfft(tail, 48000))[350:900]
        assert abs(band.argmax()+350-hz) <= 3, (frame, hz, band.argmax()+350)
    # Between notes and before the player picks up the loose wheel.
    for start, end in [(45,49), (56,63), (129,153)]:
        assert np.sqrt(np.mean(frames[start:end]**2)) > .002, "Accompaniment dropped out"
    assert np.abs(frames[155:162]).max() > .15, "Missing gear placement"
    assert np.sqrt(np.mean(frames[220:250]**2)) > .009, "Missing assembly crescendo"


def check_opening(signal):
    # Opening film is 24 fps. The mixer gets input one frame before draw.
    assert len(signal) >= 405*2000
    peak = np.abs(signal[:405*2000].reshape(-1, 2000)).max(axis=1)
    onsets = np.flatnonzero((peak > .015) & (peak > 2*np.roll(peak, 1)))
    hand = onsets[onsets < 150]
    assert len(hand) == 6 and np.max(abs(hand-np.arange(35,111,15))) <= 2, hand
    for frame, hz in zip(hand, STARTER_PITCHES):
        tail = signal[(frame+1)*2000:(frame+5)*2000]
        pitch = np.argmax(abs(np.fft.rfft(tail, 48000)))
        assert abs(pitch-hz) <= 3, (frame, pitch, hz)
    # The lower pinion engages once, between the fourth and fifth ticks.
    coupled = onsets[abs(onsets-222) <= 2]
    assert len(coupled) == 1, onsets
    motor = onsets[(onsets >= 170) & (onsets < 313) & (onsets != coupled[0])]
    frames = signal[:405*2000].reshape(405, 2000)
    assert np.max(abs(frames[213:216])) < .0001, "Rolling before contact"
    for gap in (frames[234:238], frames[267:271], frames[301:304]):
        assert .0003 < np.sqrt(np.mean(gap**2)) < .003, "Check the roll between ticks"
    expected = [181,194,206,218,229,241,252,263,274,285,296,307]
    assert len(motor) == 12 and np.max(abs(motor-expected)) <= 2, motor
    assert peak[motor].max() < .5*peak[hand].min()
    seat = peak[155:162].max()
    assert 1.8*peak[motor].max() < peak[coupled[0]] < .6*seat
    assert seat > 1.6*peak[hand].max(), "Gear placement lost in starter sounds"
    assert peak[313:320].max() > .12 and peak[358:364].max() > .10
    print("PASS: six starter pitches, gear placement, pinion engagement, twelve motor ticks and completion")


def check_mechanism(peak):
    # Keep a quiet gap between detents. Distinguish the loaded shift
    # from a single click by its delayed, heavier second contact.
    for frame in range(5, 46, 5):
        assert peak[frame-2:frame+1].max() > .06, frame
        assert peak[frame+2] < .01, frame
    for frame in [57, 71, 86, 100, 115, 129, 158]:
        assert peak[frame-2:frame+2].max() > .10, frame
    slide = peak[141:144].max()
    assert slide > .03 and peak[145:149].max() > slide*1.5
    for frame in [204, 217, 229, 242]:
        assert peak[frame-2:frame+3].max() > .04, frame
    print("PASS: ratchet, seats, latches, sliding shift, finish and carillon")


def check_weir(peak, log):
    line = next(x for x in Path(log).read_text().splitlines() if x.startswith("PASS: spillway mix"))
    arrival, seat = map(int, line.split("|")[1:])
    # Initial scene load can add extra frames. Align to the recorded tail.
    peak = peak[-660:]
    assert len(peak) == 660
    # A latch on release, water at the lane and one impact at the sill.
    # Include the entire drive interruption in the silence check.
    for frame, length, minimum in [(30, 14, .07), (arrival, 39, .09), (seat, 25, .14)]:
        start, stop = frame-2, frame+length
        assert peak[start:frame+2].max() > .02, f"Missing onset near {frame}"
        assert peak[start:stop].max() > minimum, f"Weak cue at {frame}"
        peak[start:stop] = 0
    assert peak.max() < .0001, f"Unexpected spillway audio at {peak.argmax()}"
    print(f"PASS: latch, stalled drive, water at {arrival}, sill at {seat}")


def check_race(signal):
    # Measure tooth passages in the rendered audio, independently of
    # the engine's pitch property. RMS windows sample the envelope at 120 Hz.
    assert len(signal) >= (360+210+780)*1600
    roll = signal[:360*1600].reshape(360, 1600)
    for start, stop, expected in [(25,116,6.71), (164,236,12.45)]:
        samples = roll[start:stop].reshape(-1,400)
        envelope = np.sqrt(np.mean(samples**2, axis=1))
        spectrum = abs(np.fft.rfft((envelope-envelope.mean())*np.hanning(len(envelope)),12000))
        hz = (spectrum[300:1700].argmax()+300)/100
        assert abs(hz-expected) < .2, (start, hz)
        assert .003 < envelope.mean() < .007, "Rolling level outside mix budget"
    near = np.sqrt(np.mean(roll[164:236]**2))
    far = np.sqrt(np.mean(roll[272:299]**2))
    assert .14 < far/near < .23, "Zoom attenuation changed"
    assert np.max(abs(roll[310:349])) < .0001, "Rolling after mute"
    # A quarter turn per second on two opposite-handed 32-tooth hubs.
    street = signal[360*1600:570*1600].reshape(210, 1600)
    for start, end in [(20, 87), (106, 148)]:
        samples = street[start:end].reshape(-1, 400)
        envelope = np.sqrt(np.mean(samples**2, axis=1))
        spectrum = abs(np.fft.rfft((envelope-envelope.mean())*np.hanning(len(envelope)), 12000))
        hz = (spectrum[300:1700].argmax()+300)/100
        assert abs(hz-8) < .35, (start, hz)
        assert .002 < envelope.mean() < .007, (start, envelope.mean())
    assert np.max(abs(street[155:206])) < .0001, "Audible stalled or distant hub"
    print("PASS: both Northreach streets at 8 teeth/s, stall and distance cutoff")
    print(f"PASS: gear roll at both ratios, zoom {20*math.log10(far/near):.1f} dB and mute")


def check_aurora(mix, log):
    # Route six visits the right and centre columns alternately. The
    # mixer can deliver an impact one frame before its displayed crossing.
    events = [int(line.split()[-1]) for line in Path(log).read_text().splitlines()
              if line.startswith("Shutter ")]
    assert len(events) == 4, events
    frames = mix.reshape(-1, 1600, 2)
    for frame, hz, right in zip(events, [659, 587, 494, 440], [True, False, True, False]):
        assert abs(frames[frame-4:frame-1]).max() < .02, frame
        assert abs(frames[frame-1:frame+1]).max() > .03, frame
        window = frames[frame:frame+6].reshape(-1, 2)
        spectrum = abs(np.fft.rfft(window*np.hanning(len(window))[:, None], 48000, axis=0))
        peaks = spectrum.argmax(axis=0)
        assert np.all(abs(peaks-hz) <= 3), (frame, hz, peaks)
        left, right_level = spectrum[hz]
        ratio = right_level/left
        assert abs(ratio-(1.36 if right else 1.)) < .08, (frame, ratio)
    print("PASS: four Aurora handoffs synchronized to shutter motion, pitch and stereo position")


def check_daybreak(signal, log):
    events = [int(line.split()[-1]) for line in Path(log).read_text().splitlines()
              if line.startswith("Pair ")]
    assert len(events) == 2, events
    frames = signal.reshape(-1, 1600, 2)
    for frame, glass, pan in zip(events, [494, 587], [.75, 1.]):
        assert abs(frames[frame-3:frame-1]).max() < .02, frame
        assert .03 < abs(frames[frame-1:frame+1]).max() < .12, frame
        window = frames[frame:frame+6].reshape(-1, 2)
        spectrum = abs(np.fft.rfft(window*np.hanning(len(window))[:, None], 48000, axis=0))
        # Both amber shutters sit on the centre line. The mint shutter
        # moves from the left to the centre on the second route.
        for hz, ratio in [(294, 1.), (glass, pan)]:
            left, right = spectrum[hz-3:hz+4].max(axis=0)
            assert min(left, right) > 14, (frame, hz, left, right)
            assert abs(right/left-ratio) < .08, (frame, hz, right/left)
    print("PASS: Daybreak glass and wood strike together at distinct pitches and correct stereo positions")


def check_music(signal):
    # Align on the end so asynchronous loading cannot shift the measurements.
    assert len(signal)>=780*1600
    mix = signal[-780*1600:].reshape(780,-1)
    def rms(first, stop):
        return np.sqrt(np.mean(mix[first:stop]**2))
    assert rms(30,70)>.004, "Missing opening accompaniment"
    assert rms(185,230)>.015, "Missing ensemble"
    assert rms(277,300)>.008, "Missing carillon"
    assert rms(380,398)<.001, "Score returned before the bell decayed"
    assert rms(420,431)>.004, "Missing fade back in"
    # Inspect each attack and the two earlier tails under the third bell.
    for frame, minimum in [(451, [65, 0, 0]), (457, [30, 65, 0]),
                           (464, [20, 18, 60]), (541, [65, 65, 65])]:
        window = mix[frame:frame+5].ravel()
        spectrum = abs(np.fft.rfft(window*np.hanning(len(window)), 48000))
        bells = spectrum[[392, 494, 659]]
        assert np.all(bells >= minimum), (frame, bells)
    print("PASS: Canon bell attacks, overlapping tails and simultaneous arrivals")
    for frame, frequencies in [(616, [440]), (625, [440]), (649, [587, 784])]:
        window = mix[frame:frame+5].ravel()
        spectrum = abs(np.fft.rfft(window*np.hanning(len(window)), 48000))
        assert np.all(spectrum[frequencies] > 60), (frame, spectrum[frequencies])
    print("PASS: repeated Dawn Carillon pitch and two contacts in one frame")
    assert np.abs(mix[749:]).max()<.0001, "Master mute did not silence the score"
    print(f"PASS: chamber mix, solo, return and mute, {20*math.log10(abs(mix).max()):.1f} dBFS peak")


def check_ensemble(effects, path, opening=False):
    with wave.open(str(path), "rb") as stream:
        assert stream.getparams()[:3] == (2, 4, 48000)
        pcm = stream.readframes(stream.getnframes())
    mix = np.frombuffer(pcm, dtype="<i4").astype(np.float64) / 2**31
    if opening:
        # The same gestures with Lanterns at Full. Check the coupling
        # and both adjacent ticks in each ear, before the crescendo.
        for frame in (218, 222, 229):
            for ear in range(2):
                section = slice(frame*4000+ear, (frame+2)*4000, 2)
                cue, heard = effects[section], mix[section]
                power = np.mean(cue**2)
                projection = np.mean(cue*heard)/power
                assert .75 < projection < 1.25, (frame, ear, projection)
                assert power > np.mean((heard-cue)**2), (frame, ear)
        print("PASS: gearbox coupling and adjacent ticks over Lanterns at Full")
        return
    assert mix.shape == effects.shape and abs(mix).max() < .6
    # The same 30 Hz performance with Foundry playing at Full. Verify
    # both parts of the governor trip separately, before the bell.
    for frame in [30, 70, 110, 150, 190, 197, 285]:
        section = slice((frame-1)*3200, (frame+5)*3200)
        cue = effects[section]
        music = mix[section]-cue
        power = np.mean(cue**2)
        projection = np.mean(cue*mix[section])/power
        assert .75 < projection < 1.25, (frame, projection)
        background = np.mean(music**2)
        assert background > .00001, frame
        margin = 10*math.log10(power/background)
        assert margin > (2 if frame == 285 else -5), (frame, margin)
    print("PASS: Crown mill contacts over Foundry at Full")


def check_mill(signal):
    stereo = signal.reshape(-1, 1600, 2)
    peaks = abs(stereo).max(axis=(1, 2))
    quiet = peaks.copy()
    # Oil, coarse, fine, ejected steel blank, automatic oil and shift,
    # and one centred bell for the sixth blank of the plate.
    for frame, hz, tail in [(30, 441, 15), (70, 168, 13), (110, 215, 12),
                            (150, 262, 18), (190, 168, 20), (285, 196, 110)]:
        clip = stereo[frame-2:frame+tail].reshape(-1, 2)
        level = abs(clip).max(axis=0)
        assert .045 < level.max() < .12, (frame, level)
        pan = settled_pan(clip)
        assert abs(pan-(0 if frame==285 else -.26)) < .025, (frame, pan)
        spectrum = abs(np.fft.rfft(clip.mean(axis=1), 48000))
        assert abs(spectrum.argmax()-hz) <= 5, (frame, spectrum.argmax())
        quiet[frame-2:frame+tail] = 0
    # The valve must be audible before the automatic shift. The bell
    # should sustain, and entering either a fresh or serviced mill is quiet.
    assert peaks[188:192].max() > .035 and peaks[195:199].max() > .055
    assert peaks[300:305].max() > .01
    assert quiet.max() < .0001, quiet.argmax()
    print("PASS: Crown mill valve, feed ratios, steel release and plate bell")


def check_orchard(signal):
    stereo = signal.reshape(-1, 1600, 2)
    peaks = abs(stereo).max(axis=(1, 2))
    quiet = peaks.copy()
    pans = []
    for frame, hz, tail in [(30, 131, 16), (64, 147, 16), (98, 165, 16),
                            (132, 147, 16), (166, 131, 16), (210, 659, 26),
                            (239, 196, 21), (263, 217, 13), (300, 659, 26),
                            (344, 196, len(stereo)-344)]:
        clip = stereo[frame-2:frame+tail].reshape(-1, 2)
        level = abs(clip).max(axis=0)
        assert .045 < level.max() < .14, (frame, level)
        pans.append(settled_pan(clip))
        spectrum = abs(np.fft.rfft(clip.mean(axis=1), 48000))
        assert abs(spectrum.argmax()-hz) <= 4, (frame, spectrum.argmax())
        if frame == 210:
            assert spectrum[988] < 2
        if frame == 300:
            assert spectrum[988] > 55
        quiet[frame-2:frame+tail] = 0
    # Left-to-right planting, centred row bell, silent rejected drop.
    assert min(np.diff(pans[:5])) > .03 and abs(pans[-1]) < .01, pans
    assert quiet.max() < .0001, quiet.argmax()
    assert any(peaks[i-1] > .045 and peaks[i] < .03 and peaks[i+1] > .045 for i in range(262, 265))
    assert peaks[358:362].max() > .01
    print("PASS: Orchard socket pitch, spring clips, opal harmony and row bell")


def check_skywire(signal, log):
    events = [line.split() for line in Path(log).read_text().splitlines() if line.startswith("Wire ")]
    clips = [[], []]
    docks = []
    stops = []
    for _, kind, frame, *pump in events:
        if kind == "clip":
            clips[int(pump[0]) // 27].append(int(frame))
        elif kind == "dock":
            docks.append(int(frame))
        elif kind == "stop":
            stops.append(int(frame))
    assert len(docks) == 2 and stops == [200] and list(map(len, clips)) == [6, 6], events
    stereo = signal.reshape(-1, 1600, 2)
    quiet = abs(stereo).max(axis=(1, 2))

    def contact(frame, hz, pan, tail):
        window = stereo[frame-2:frame+5].reshape(-1, 2)
        peaks = abs(window).max(axis=0)
        balance = settled_pan(window)
        assert abs(balance-pan) < .025, (frame, balance)
        measured = np.argmax(abs(np.fft.rfft(window.mean(axis=1), 48000)))
        assert abs(measured-hz) <= 4, (frame, measured, hz)
        assert .015 < peaks.max() < .12, (frame, peaks)
        quiet[frame-2:frame+tail] = 0

    # High, low, then direct-pitch latch. The second winch is queued
    # while the west cable runs. The catch must ring only once.
    for frame, hz in [(30, 196), (60, 148), (90, 172)]:
        contact(frame, hz, -.417, 17)
    contact(120, 106, -.322, 15)
    contact(150, 208, .322, 10)
    contact(200, 112, -.322, 17)
    for side, pan in enumerate([-.322, .322]):
        for index, frame in enumerate(clips[side]):
            contact(frame, 319 if index % 2 else 283, pan, 8)
        contact(docks[side], 106, pan, 15)
    assert quiet.max() < .0001, (quiet.argmax(), quiet.max())
    print("PASS: Skywire selector pitches, brake, twelve lantern clips and stereo handoff")


def check_twinfalls(signal, log):
    line = next(x for x in Path(log).read_text().splitlines() if x.startswith("PASS: Twinfalls mix"))
    end = int(line.split("|")[-1])
    stereo = signal.reshape(-1, 1600, 2)
    peaks = abs(stereo).max(axis=(1, 2))
    # The wrong crank at 142, setup and idle frames must all be silent.
    quiet = peaks.copy()
    for frame, tail, pan in [(30, 16, .086), (78, 18, -.146), (165, 20, .146), (end, 40, 0.)]:
        clip = stereo[frame-2:frame+tail].reshape(-1, 2)
        level = abs(clip).max(axis=0)
        assert .025 < peaks[frame-2:frame+3].max() < .11, (frame, level)
        assert abs(settled_pan(clip)-pan) < .02, (frame, level)
        quiet[frame-2:frame+tail] = 0
    assert quiet.max() < .0001, quiet.argmax()
    # Distinguish the low hoist catch from a repeated latch click, and
    # the sustained cascade from the short bubbles of pressure transfer.
    catch = stereo[163:181].reshape(-1, 2).mean(axis=1)
    dominant = abs(np.fft.rfft(catch, 48000)).argmax()
    assert abs(dominant-112) <= 3, dominant
    assert peaks[81:85].max() > .025 and peaks[92:96].max() < .001
    assert peaks[end+12:end+17].min() > .004
    print("PASS: Twinfalls latch, west pump, east hoist and basin arrival")


def check(path, cam=False, mint_log=None, workshop=False, opening=False, mechanism=False, music=False, weir_log=None, scored=False, aurora_log=None, daybreak_log=None, falls_log=None, wire_log=None, orchard=False, mill=False, ensemble=None, levels=False, press=False):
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
    minimum = 210 if workshop else (240 if cam else 360)
    assert frames >= minimum, f"Short recording at {frames} frames"
    peak = np.abs(signal[:3200*frames].reshape(frames, -1)).max(axis=1)
    assert np.isfinite(peak).all() and peak.max() < 0.8, "No mix headroom"
    if press:
        return check_press(signal)
    if levels:
        return check_levels(signal)
    if mill:
        check_mill(signal)
        if ensemble:
            check_ensemble(signal, ensemble)
        return
    if orchard:
        return check_orchard(signal)
    if wire_log:
        return check_skywire(signal, wire_log)
    if falls_log:
        return check_twinfalls(signal, falls_log)
    if daybreak_log:
        return check_daybreak(signal, daybreak_log)
    if aurora_log:
        return check_aurora(signal, aurora_log)
    if weir_log:
        return check_weir(peak, weir_log)
    if music:
        for channel in range(2):
            check_race(signal[channel::2])
        return check_music(signal[::2])
    if mechanism:
        return check_mechanism(peak)
    if scored:
        for channel in range(2):
            check_scored_opening(signal[channel::2])
        print("PASS: continuous accompaniment, six crank pitches and Gearmill crescendo at Full")
        return
    if opening:
        check_opening(signal[::2])
        if ensemble:
            check_ensemble(signal, ensemble, opening=True)
        return
    if workshop:
        return check_workshop_stereo(signal)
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
    impacts = np.abs(signal[:frames*3200].reshape(frames, 1600, 2)[powered]).max(axis=1)
    balance = (impacts[:,1]-impacts[:,0])/impacts.sum(axis=1)
    assert np.allclose(balance, [-.25,.25,0], atol=.01), balance
    print(f"PASS: {len(hand)} hand ticks, quiet retrace and stall, "
          f"powered restart, {20*math.log10(peak.max()):.1f} dBFS peak")


def check_choir(path, log):
    # This fixed chapter plays the coral D5 pin on beat five of score
    # 85. The mixer can deliver its first block one frame before draw.
    lines = Path(log).read_text().splitlines()
    cue, = [line for line in lines if line.startswith("Bass contact frame ")]
    assert cue.endswith("| beat 5 | voice 3"), cue
    frame = int(cue.split()[3])
    with wave.open(str(path), "rb") as stream:
        assert stream.getparams()[:3] == (2, 4, 48000)
        samples = np.frombuffer(stream.readframes(stream.getnframes()), "<i4")
    mix = samples.reshape(-1, 2).astype(float) / 2**31
    assert .04 < np.max(abs(mix)) < .6, "Check choir gain or clipping"
    for channel in mix.T:
        at = (frame - 1) * 2000
        window = channel[at:at+9600]
        spectrum = abs(np.fft.rfft(window * np.hanning(len(window)), 48000))
        for pitch in (294, 587):
            amplitude = spectrum[pitch-3:pitch+4].max()
            assert amplitude > 5, (frame, pitch, amplitude)
        assert abs(channel[at-6000:at-2000]).max() < .003, "Early accent"
    print("PASS: Rain Choir pin and bass octave at shaft contact")


def check_echo(path):
    # Tower 16 in the active route starts its bass at the second note
    # and reads backward. Use measured attacks since shaft speed can vary.
    with wave.open(str(path), "rb") as stream:
        assert stream.getsampwidth() == 2
        rate = stream.getframerate()
        samples = np.frombuffer(stream.readframes(stream.getnframes()), "<i2")
        signal = samples[::stream.getnchannels()].astype(float) / 32768
    assert np.max(abs(signal)) < .8, "Echo mix lacks headroom"
    step = rate // 100
    peaks = abs(signal[:len(signal)//step*step].reshape(-1, step)).max(axis=1)
    hits = []
    for index in peaks.argsort()[::-1]:
        if all(abs(index-other) > 45 for other in hits):
            hits.append(index)
        if len(hits) == 8:
            break
    assert len(hits) == 8
    melody = [784, 587, 494, 659, 587, 784, 587, 659]
    bass = [294, 392, 330, 294, 392, 294, 330, 247]
    for index, high, low in zip(sorted(hits), melody, bass):
        window = signal[index*step:index*step+rate//4]
        spectrum = abs(np.fft.rfft(window*np.hanning(len(window)), rate))
        for freq in (high, low):
            amplitude = spectrum[freq-2:freq+3].max()
            assert amplitude > 35, (index, freq, amplitude)
    print("PASS: all eight outer pitches and their reversed bass echoes")


if __name__ == "__main__":
    if "--choir" in sys.argv:
        sys.exit(check_choir(sys.argv[1], sys.argv[3]))
    if "--echo" in sys.argv:
        sys.exit(check_echo(sys.argv[1]))
    check(sys.argv[1], "--cam" in sys.argv, sys.argv[3] if "--mint" in sys.argv else None,
          "--workshop" in sys.argv, "--opening" in sys.argv, "--mechanism" in sys.argv, "--music" in sys.argv,
          sys.argv[3] if "--weir" in sys.argv else None, "--scored" in sys.argv,
          sys.argv[3] if "--aurora" in sys.argv else None, sys.argv[3] if "--daybreak" in sys.argv else None,
          sys.argv[3] if "--twinfalls" in sys.argv else None, wire_log=sys.argv[3] if "--skywire" in sys.argv else None,
          orchard="--orchard" in sys.argv, mill="--mill" in sys.argv, levels="--levels" in sys.argv, press="--press" in sys.argv,
          ensemble=sys.argv[sys.argv.index("--ensemble")+1] if "--ensemble" in sys.argv else None)
