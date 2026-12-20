"""Rebuild the original mechanism samples with Python and NumPy."""
from pathlib import Path
import wave
import numpy as np

ROOT = Path(__file__).resolve().parents[1] / "audio"
RATE = 32000
rng = np.random.default_rng(171)

def write(name, samples, peak):
    samples *= np.minimum(1, np.arange(len(samples))[::-1] / (RATE*.012))
    data = np.round(samples / np.max(abs(samples)) * peak * 32767)
    with wave.open(str(ROOT / (name+".wav")), "wb") as f:
        f.setparams((1, 2, RATE, 0, "NONE", ""))
        f.writeframes(data.astype("<i2").tobytes())

def hit(length, start, modes, grit=.17, attack=.0007):
    t = np.arange(int(RATE*length)) / RATE - start
    dt = np.maximum(t, 0)
    noise = np.convolve(rng.standard_normal(len(t)), [.18,.32,.32,.18], "same")
    out = grit * noise * np.exp(-dt/.007)
    for hz, gain, decay in modes:
        out += gain * np.sin(2*np.pi*(hz*dt + rng.random())) * np.exp(-dt/decay)
    return out * (1 - np.exp(-dt/attack))

# Preserve the tuned body of each impact under an independent layer
# of sliding friction, spring recoil and short frame reflections.
contact_rng = np.random.default_rng(405)

def contact(body, name):
    t = np.arange(len(body)) / RATE
    def grain(at, decay, width, attack=.0002):
        dt = np.maximum(t-at, 0)
        noise = contact_rng.normal(size=len(t))
        band = np.convolve(noise, np.ones(width)/np.sqrt(width), "same")
        band -= np.convolve(band, np.ones(3*width)/(3*width), "same")
        return band*(1-np.exp(-dt/attack))*np.exp(-dt/decay)
    def metal(at, hz, decay):
        dt = np.maximum(t-at,0)
        return np.sin(2*np.pi*hz*dt)*np.exp(-dt/decay)
    if name.startswith("pawl"):
        stop = .012 + int(name[-1])*.0015
        out = .24*body + .44*grain(0,.005,4) + .28*grain(stop,.006,7)
        out += .15*metal(stop,1970,.009) + .18*metal(0,3340,.005)
    elif name == "seat":
        out = .32*body + .18*grain(0,.012,4)
        out += .6*grain(.029,.018,17) + .42*grain(.03,.008,4)
        out += .73*metal(.031,106,.061)+.22*metal(.033,863,.031)
        out += .33*grain(.068,.014,7) + .13*grain(.095,.016,9)
    elif name == "latch":
        out = .21*body + .4*grain(0,.008,5) + .52*grain(.019,.008,3)
        out += .16*metal(.019,3167,.016)+.35*metal(.019,1363,.016)
        out += .16*grain(.039,.009,4)
    else:
        assert name == "shift"
        out = .25*body + .25*grain(0,.01,5) + .39*grain(0,.084,8,.027)
        for at in (.024,.062,.093,.117,.132):
            out += .21*grain(at,.006,5)
        out += .72*grain(.149,.014,11)+.33*grain(.15,.012,4)
        out += .64*metal(.149,148,.036)+.21*metal(.149,608,.045)
        out += .24*grain(.182,.014,16)
        # The case damps the sliding fork after the first contact. Keep
        # the upper band clear for workshop ticks during the shift.
        felt = np.hanning(39)
        low = np.convolve(out, felt / felt.sum(), "same")
        out += np.clip((t-.035)/.025, 0, 1)*.9*(low-out)
    return out + np.pad(.17*out[:-228], (228,0)) + np.pad(.10*out[:-505], (505,0))

# Two impacts per detent. The spring flexes and the pawl strikes the stop.
for i in range(3):
    pitch = [1.,.946,1.06][i]
    click = hit(.145,0,[(580*pitch,.4,.011),(1670*pitch,.46,.008),(3360,.17,.014)],.38)
    click += hit(.145,.016+i*.001,[(281,.31,.022),(920,.26,.019),(2206,.15,.021)])
    write("pawl"+str(i),contact(click,"pawl"+str(i)),.11)

for name, pitch, peak, gap in [("seat",1.,.21,.032),("shift",.8,.17,.061),("latch",1.46,.135,.018)]:
    knock = hit(.42,0,[(160,.28,.025),(370,.22,.016),(1440,.11,.028)],.25)
    knock += hit(.42,gap,[(118*pitch,.47,.054),(245*pitch,.44,.048),
                          (546*pitch,.25,.073),(1350*pitch,.16,.056),(2850,.07,.019)],.39)
    knock += .24*hit(.42,gap+.048,[(830,.19,.032),(1760,.17,.04)])
    write(name,contact(knock,name),peak*(1. if name=="seat" else 1.3))

# Split modes decay separately in the bell casting. The high partials
# lose energy first and leave the lower pair gently beating.
for name, root, length, peak in [("bell",196,3.5,.23),("finish",392,1.45,.15)]:
    modes = []
    for ratio, amp, decay in [(0.501,.32,.22),(1,.56,.26),(1.194,.21,.14),
                              (1.502,.27,.18),(2.009,.21,.12),(2.69,.09,.05),(4.11,.06,.026)]:
        modes += [(root*ratio,amp,length*decay),(root*ratio+1.6,amp*.51,length*decay*.89)]
    tone = hit(length,0,modes,.21,.003)
    if name=="finish":
        tone += hit(length,.105,[(root*1.5,.53,.26),(root*3.007,.21,.11)],.03,.005)
    for delay, amount in [(37,.13),(71,.085),(104,.05)]:
        n = int(RATE*delay/1000)
        tone[n:] += amount*tone[:-n]
    write(name,tone,peak)

# The lift has two alternating pallet faces. A small, bright impact at
# contact is followed by the lower response of the wooden soundboard.
for i, tune in enumerate([1., .915]):
    lock = hit(.21, 0, [(395*tune,.27,.017),(1450*tune,.27,.009),
                         (2620,.11,.014)], .15)
    lock += hit(.21, .009+i*.004, [(181,.41,.038),(301*tune,.49,.035),
                                    (606,.15,.056),(1877,.035,.019)], .055,.0018)
    write("pallet"+str(i), lock, .075)

# A weighted stop seats once as the load catches. Damp the metal much
# faster than the low note so it cannot ring like a finished project.
stop = hit(.48, 0, [(112,.65,.073),(241,.36,.045),(498,.29,.032),
                     (2155,.13,.009)], .21,.0012)
stop += hit(.48, .053, [(92,.48,.074),(288,.2,.035),(856,.17,.021)], .07)
stop += .28*hit(.48, .092, [(186,.46,.045),(966,.13,.017)], .13)
write("catch", stop, .205)

# The small die hits a bronze anvil. A short high partial gives the
# contact a clear onset and the wooden bed absorbs the lower resonance.
strike = hit(.32, 0, [(165,.64,.049),(347,.41,.032),(717,.27,.021),
                      (2190,.18,.012),(3642,.055,.008)],.24,.0006)
strike += hit(.32, .011, [(116,.42,.063),(235,.26,.057),(912,.10,.029)],.08,.002)
write("press", strike, .135)

# A cam lifts or drops a pair of tuned bars. Keep the interval distinct
# from the open fifth of the project completion bell.
for name, notes in [("lighter", (392,494)), ("heavier", (494,392))]:
    bars = hit(.68, 0, [(156,.35,.045),(298,.2,.025)], .09)
    for onset, hz in zip((.008,.148), notes):
        bars += hit(.68, onset, [(hz,.64,.105),(hz*2.01,.19,.062),
                                (hz*3.94,.085,.032)], .035,.003)
    write(name, bars, .135)

# Coin die and its felt-lined block. The two sides of an odd table
# alternate. Even tables land both dies together, using one voice.
for i, tune in enumerate((1., .974)):
    tap = hit(.22, 0, [(237*tune,.32,.016),(565*tune,.18,.008),
                       (1230*tune,.18,.011),(2570*tune,.12,.009),
                       (4115*tune,.07,.006)], .55, .00035)
    tap += hit(.22, .004, [(141,.27,.029),(319,.12,.018),
                           (1877*tune,.07,.042),(1891*tune,.045,.039)], .10,.001)
    tap += hit(.22, .014+i*.001, [(870,.12,.009),(3100,.06,.007)], .15,.00045)
    write("die"+str(i), tap, .082)

# Workshop ratchet. Two slightly different steel tongues excite the
# same hollow wooden housing. Felt damps the high modes within 10 ms.
for i, tune in enumerate((1., .948)):
    tongue = hit(.185, 0, [(824*tune,.28,.009),(1703*tune,.14,.006),
                           (3128*tune,.05,.004)],.25,.00065)
    block = hit(.185, .006+i*.002, [(207,.44,.030),(324*tune,.26,.033),
                                    (512,.14,.019),(1120,.08,.014)],.08,.0014)
    write("workshop"+str(i), tongue+block, .078)

# Six sprung tongues on the starter ring. Keep the pawl transient and
# let the last tongue sustain into the pause before fitting the gear.
for i, hz in enumerate((392, 440, 494, 587, 659, 784)):
    with wave.open(str(ROOT / f"pawl{i%3}.wav"), "rb") as sample:
        pawl = np.frombuffer(sample.readframes(sample.getnframes()), "<i2") / 32768
    decay = .165 if i == 5 else .081
    ring = hit(5*decay, .014, [(hz, .8, decay), (hz*2.012,.21,.046),
                               (hz*3.85,.085,.023)], .018, .004)
    ring *= .052 / np.max(abs(ring))
    ring[:len(pawl)] += pawl
    write(f"starter{i}", ring, .105)

# Conservatory. A brass stop followed by air through a small vent.
t = np.arange(round(.37*RATE))/RATE
noise = rng.standard_normal(len(t))
air = np.convolve(noise, np.hanning(12)/6, 'same')
air -= np.convolve(noise, np.hanning(60)/30, 'same')
air *= (1-np.exp(-t/.015))*np.exp(-t/.076)
write("vent", air+.67*hit(.37,0,[(229,.7,.036),(847,.24,.029)],.09), .108)

# The pitch of each small trapped bubble rises as it collapses.
t = np.arange(round(.47*RATE))/RATE
pour = np.zeros_like(t)
for onset, hz in [(0.,360.),(.064,537.),(.158,479.),(.212,755.)]:
    u = np.maximum(0,t-onset)
    pour += np.sin(2*np.pi*hz*(u+2.5*u*u))*(1-np.exp(-u/.002))*np.exp(-u/.025)
write("return",pour,.109)

# Two overlapping sprung petals and the last, longer resonant mode.
flowers = hit(.91,0.,[(330,.45,.12),(671,.17,.054)],.05,.004)
flowers += hit(.91,.062,[(494,.33,.126),(995,.11,.076)],.03,.005)
flowers += hit(.91,.136,[(659,.31,.165),(1314,.09,.063)],.018,.006)
write("bloom",flowers,.11)

# Windglass pipe ranks. The lip starts with a soft jet of air. The upper
# partials settle earlier than the fundamental and fade before the release.
for i, spectrum in enumerate([(1., .43, .22, .09), (.9, .16, .51, .06, .13), (1., .13, .04)]):
    t = np.arange(round(1.68*RATE))/RATE
    noise = np.random.default_rng(421+i).standard_normal(len(t))
    chiff = np.convolve(noise, np.hanning(24)/12, 'same')
    tone = .24*chiff*np.exp(-t/.055)
    phase = 2*np.pi*220*(t-.00023*(1-np.exp(-t/.017)))
    for k, gain in enumerate(spectrum, 1):
        tone += gain*np.sin(k*phase+.73*k)*np.exp(-t*k*.47)
    tone *= (1-np.exp(-t/.03))**2 * np.exp(-np.maximum(0,t-.51)/.26)
    write(f"pipe{i}", tone, .134)

# Crown Weir. A short turbulent surge breaks into separate droplets as
# the leading edge pours over the lip. The tail leaves room for the gate.
water_rng = np.random.default_rng(409)
t = np.arange(round(1.18*RATE))/RATE
noise = water_rng.normal(size=t.size)
def smoothed(width):
    window = np.hanning(width)
    return np.convolve(noise, window/window.sum(), 'same')

spray = smoothed(14) - smoothed(40)
surge = smoothed(53) - smoothed(150)
water = (1-np.exp(-t/.05))*np.exp(-t/.23)*(spray + 4*surge)
for onset in water_rng.exponential(.009, 80).cumsum():
    u = np.maximum(0, t-onset)
    hz = water_rng.uniform(330, 1650)
    drop = np.sin(2*np.pi*hz*(u+1.8*u*u))
    water += drop*(1-np.exp(-u/.001))*np.exp(-u/.015-onset/.31)*water_rng.uniform(.05,.37)
write("spill", water, .14)

# The leaf meets the sill, then the two retaining hooks drop into place.
gate = hit(.74, 0, [(82,1.,.099),(175,.64,.07),(459,.23,.043)],.22,.003)
for onset, pitch in [(.072,681),(.114,820)]:
    gate += .44*hit(.74,onset,[(pitch,.6,.045),(pitch*2.7,.4,.018)],.5)
write("sluice", gate, .21)

# One three-second revolution of each driver. Synthesize
# circular noise in frequency space so every band wraps without a seam.
def race(north=False):
    n = 3 * RATE
    phase = np.arange(n) * (2*np.pi/n)
    freq = np.fft.rfftfreq(n, 1/RATE)
    noise = np.random.default_rng(421 if north else 420)

    def band(hz, spread):
        shape = np.exp(-.5*((freq-hz)/spread)**2)
        samples = np.fft.irfft(shape*np.exp(2j*np.pi*noise.random(len(freq))))
        return samples / samples.std()

    if north:
        # Larger cast hubs under an open street. A lower rumble and a
        # shorter contact leave space for the nearby stamps and dies.
        bed = .38*band(106, 26) + .22*band(232, 48)
        brush = .42*band(506, 102) + .13*band(995, 170)
        contact = (.5+.5*np.cos(32*phase))**3
    else:
        # Dull case resonance under a softer brush of metal at each mesh.
        bed = .49*band(148, 36) + .3*band(295, 65)
        brush = .32*band(625, 122) + .16*band(1280, 270)
        contact = (.5+.5*np.cos(18*phase))**2
    body = (bed + brush*(.35+contact))*(1+.1*np.sin(phase)+.2*contact)
    side = .18*band(470, 115) + .09*band(910, 160)
    stereo = np.column_stack((body+side, body-side))
    pcm = np.rint(stereo*(.65*32767/np.max(abs(stereo))))
    with wave.open(str(ROOT / ("arbor.wav" if north else "race.wav")), "wb") as out:
        out.setparams((2, 2, RATE, 0, "NONE", ""))
        out.writeframes(pcm.astype("<i2").tobytes())


race()
race(north=True)

# Light-pipe shutter. A felted brass tongue opens just before the split
# G4 resonance of the glass sleeve. Playback transposes the whole assembly.
glass = hit(.9, 0, [(210,.36,.024),(875,.19,.014),(1970,.09,.012)], .22)
glass += hit(.9,.012,[(392,.54,.19),(394,.23,.15),(784,.19,.11),
                      (1178,.12,.083),(2098,.055,.041)], .035,.004)
glass += hit(.9,.048,[(191,.15,.028),(505,.08,.032)], .06)
for delay, gain in [(943,.11),(1829,.063)]:
    glass[delay:] += gain*glass[:-delay]
write("shutter",glass,.18)

# Pulling wire back through the guide releases three teeth in quick succession.
reel = np.zeros(int(.24*RATE))
for at, gain, hz in [(0,1.,840),(.029,.76,672),(.073,.54,490)]:
    reel += gain*hit(.24,at,[(hz,.3,.016),(hz*2.2,.18,.008),(202,.23,.032)],.44)
write("reel",reel,.155)

# Daybreak's returning pulse strikes a wooden resonator one octave below
# the glass. Keep the attack short even at G3 so paired contacts stay in time.
wood = hit(.65,0,[(158,.28,.025),(926,.11,.012),(1539,.08,.009)],.16)
wood += hit(.65,.006,[(196,.65,.13),(587,.12,.057),(1010,.07,.034)],.018,.002)
wood += hit(.65,.025,[(193,.1,.086),(327,.08,.026)],.025)
write("resonator",wood,.18)

# Orchard. The socket catches the shaft, the graft closes a pair of
# spring clips, and an opal rings on a brass collar. A climate match
# excites a second mode a fifth above the first after the initial impact.
socket = hit(.39,0,[(710,.28,.012),(1340,.12,.009)],.38)
socket += hit(.39,.036,[(147,.65,.072),(299,.28,.035),(834,.12,.024)],.23)
socket += hit(.39,.078,[(148,.14,.048),(622,.13,.018)],.09)
write("plant",socket,.17)
clips = hit(.29,0,[(393,.26,.021),(1112,.14,.012)],.43)
clips += hit(.29,.082,[(490,.3,.032),(1566,.18,.014)],.31)
clips += hit(.29,.094,[(234,.28,.041),(912,.1,.022)],.08)
write("graft",clips,.155)
stone = hit(.8,0,[(246,.53,.033),(1250,.12,.01)],.19)
stone += hit(.8,.019,[(659,.45,.145),(662,.17,.112),(1815,.071,.054)],.045,.002)
write("opal",stone.copy(),.145)
stone += hit(.8,.128,[(988,.32,.14),(991,.097,.106),(2410,.04,.055)],.018,.004)
write("opal_match",stone,.145)

# Crown mill. A sprung valve expels two drops before the feed screw
# seats. Offset the second contact when both trips share a shaft angle.
valve = hit(.39,0,[(1210,.19,.012),(288,.26,.022)],.29)
t = np.arange(len(valve))/RATE
for at, hz, gain in [(.027,416,.48),(.103,558,.34)]:
    u = np.maximum(0,t-at)
    valve += gain*np.sin(2*np.pi*hz*(u+1.3*u*u))*(1-np.exp(-u/.002))*np.exp(-u/.035)
write("oil_valve",valve,.123)
feed = hit(.35,0,[(636,.16,.014),(1070,.08,.01)],.36)
feed += hit(.35,.04,[(168,.52,.058),(330,.24,.032),(1213,.15,.014)],.24)
write("feed_screw",feed,.153)
combined = np.zeros(round(RATE*.56))
combined[:len(valve)] = valve
delay = round(RATE*.21)
combined[delay:delay+len(feed)] += .93*feed
write("mill_trip",combined,.143)

# The collet springs open, followed by the blank landing in a lined tray.
eject = hit(.51,0,[(820,.17,.013),(1624,.13,.009)],.28)
eject += hit(.51,.081,[(294,.47,.083),(732,.21,.054),(1480,.074,.02)],.14)
eject += hit(.51,.134,[(178,.18,.033),(590,.086,.018)],.086)
write("eject",eject,.129)

# A steel dog bottoms in a bronze socket. The short return of the
# spring clip should die away before the next escapement tick.
coupling = hit(.32, 0, [(157,.58,.052), (365,.32,.039), (1095,.18,.014)], .31)
coupling += hit(.32, .027, [(201,.48,.047), (653,.29,.068), (1841,.15,.023)], .24)
coupling += hit(.32, .047, [(2640,.10,.011), (977,.12,.019)], .13)
write("coupling", coupling, .19)

# Same anvil modes, two more strikes. Vary where the blank lands and
# how quickly the die rebounds. Match the energy of the original hit.
for name, delay, bed, edge in [("press_edge", .014, .84, 1.24),
                               ("press_bed", .009, 1.18, .74)]:
    blow = hit(.32, 0, [(165,.64,.049),(347,.41,.032),(717,.27*edge,.021),
                        (2190,.18*edge,.012),(3642,.055,.008)],.24*edge,.0006)
    blow += bed*hit(.32, delay, [(116,.42,.063),(235,.26,.057),(912,.10,.029)],.08,.002)
    blow += hit(.32, .04+delay, [(347,.085,.019),(717,.045,.013)],.075)
    gain = .135 * np.linalg.norm(strike) / np.max(abs(strike))
    write(name, blow, gain*np.max(abs(blow))/np.linalg.norm(blow))
