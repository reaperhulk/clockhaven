extends RefCounted
## Five normalized gallery outputs run one twelve-beat line. Each
## completed voice leaves a playable pin mask on its cylinder.
const ROWS := 5
const SCORES := 11
const SIZE := ROWS*SCORES
const STEP := TAU/12.
const PRICE := [68000000,52000000,68000000]
const NAMES := ["Dawn","Market","Ferrymen","Solstice","Snowfall","Parade","High tide","Comets","Harvest","Moonrise","Jubilee"]
const NOTES := [0,4,7,9,12]

static func open(s) -> bool:
	return s.Sync.count(s)==s.Sync.SIZE

static func count(s) -> int:
	return s.fleet.peal.scores.size() if s.fleet.has("peal") else 0

static func built(s) -> int:
	return s.fleet.peal.gears.size() if s.fleet.has("peal") else 0

static func row(s) -> int:
	return mini(count(s),SIZE-1)%ROWS

static func input(s,i: int) -> int:
	return s.Cross.target(11+6*i)

static func active(s) -> bool:
	return s.fleet.has("peal") and s.fleet.peal.load>0.

static func load_at(s) -> float:
	return s.fleet.peal.load if active(s) else 0.

static func reward(s) -> int:
	return s.fleet.peal.reward if s.fleet.has("peal") else 0

static func phase(s) -> float:
	return s.Honey.travel(s)*s.Rime.ratio(s)

static func install(s,k: int) -> bool:
	var i := built(s)
	if not open(s) or i>=ROWS or count(s)!=i or k!=1-input(s,i) or s.brass<PRICE[k]: return false
	if not i:
		s.fleet.peal = {"gears":[],"scores":[],"load":0.,"pins":0,"reward":0,"replay":-1}
	s.fleet.peal.gears.append(k)
	s.brass -= PRICE[k]
	return true

# Each requested pair accepts a strong strike or its lighter offbeat.
# Rotate the pattern at each change of voice and score.
static func pairs(n: int) -> int:
	var length := 2+mini(3,(n+2)/10)
	var mask := 0
	for j in length:
		var slot := (n*2+n/ROWS+int(6*j/length))%6
		mask |= 3<<(2*slot)
	return mask

static func missing(n: int,pins: int) -> int:
	var mask := pairs(n)
	for j in 6:
		var pair := 3<<(j*2)
		if pins&pair: mask &= ~pair
	return mask

static func accents(pins: int) -> int:
	var total := 0
	for j in 6: total += (pins>>(j*2))&1
	return total

static func voice(s,i: int) -> int:
	if i<0 or i>=built(s): return 0
	var p: Dictionary = s.fleet.peal
	if p.replay>=0: return p.scores[ROWS*p.replay+i]
	var n := count(s)
	if n<SIZE and i==row(s): return p.pins
	var last := n-1-posmod(n-1-i,ROWS)
	return p.scores[last] if last>=0 else 0

static func demand(s,score: int,strong: int) -> float:
	return (9.+.86*score+1.65*strong)*s.Rime.ratio(s)

static func quote(s,pins: int) -> Vector3:
	return s.Rain.forecast(s,demand(s,count(s)/ROWS,accents(pins)))

static func lesson(s) -> Array:
	var n := count(s)
	if n==SIZE: return ["Play a score or open the engraver","Eleven scores   •   +%d trade"%reward(s)]
	if built(s)<=row(s): return ["Drag gold to the pair giving 1×","Connect bell %d to the common shaft"%(row(s)+1)]
	if not active(s): return ["Trace one pin per number","Gold adds trade   •   Teal needs less torque"]
	if not s.couplings[4] or s.Honey.forecast(s,s.Honey.gear(s)).z<=0.:
		return ["Press 1 for Reduction","Restart the drum before catching the hammer"]
	if not s.fleet.peal.assisted: return ["Tap the hammer on teal","Cut the drum load by 48%"]
	return ["Casting bell %d"%(row(s)+1),"%d%%   •   Earn +%d trade"%[100*progress(s),2+accents(s.fleet.peal.pins)]]

static func run(s,score: int,strong: int):
	var p: Dictionary = s.fleet.peal
	p.assisted = false
	p.start = s.Honey.travel(s)
	p.stop = p.start+TAU*(2.+.125*score)/s.Rime.ratio(s)
	p.load = demand(s,score,strong)
	s.Honey.tune(s)

# Catch a pinned beat at the hammer to engage its counterweight.
# Only the reflected load changes. No travel or progress is granted.
static func ready(s) -> bool:
	return active(s) and count(s)<SIZE and not s.fleet.peal.assisted and s.Honey.rpm(s)>.01

static func contact(s) -> bool:
	if not ready(s): return false
	var index := phase(s)/STEP
	var pin := roundi(index)
	return absf(index-pin)<=.48 and bool(voice(s,row(s))&(1<<posmod(pin,12)))

static func assist(s) -> bool:
	if not contact(s): return false
	s.fleet.peal.assisted = true
	s.fleet.peal.engaged_at = phase(s)
	s.fleet.peal.load *= .52
	s.Honey.tune(s)
	return true

static func pin(s,beat: int) -> bool:
	var n := count(s)
	if n>=SIZE or beat not in range(12) or row(s)>=built(s): return false
	var p: Dictionary = s.fleet.peal
	if not (pairs(n)&(1<<beat)): return false
	if p.pins&(1<<beat): return arrange(s,p.pins^(1<<beat))
	return arrange(s,(p.pins & ~(3<<(beat/2*2))) | (1<<beat))

# A sweep may cross the final empty column before it ends. Start
# the clutch only on release, with one validated mask for the drum.
static func arrange(s,pins: int) -> bool:
	var n := count(s)
	if n>=SIZE or active(s) or row(s)>=built(s) or s.Honey.pending(s): return false
	if pins & ~pairs(n) or pins & (pins>>1) & 0x555: return false
	s.fleet.peal.pins = pins
	if not missing(n,pins): run(s,n/ROWS,accents(pins))
	return true

static func replay(s,score: int) -> bool:
	if s.Road.active(s) or s.Weir.active(s) or s.Hours.active(s) or s.Chorus.active(s) or s.Rail.active(s) or s.East.active(s) or s.Falls.active(s) or s.Canopy.active(s) or s.Score.active(s) or s.Duet.active(s) or s.Wire.active(s) or s.Post.active(s) or (s.Line.active(s) or s.Skybridge.busy(s)) or s.Etch.active(s) or count(s)!=SIZE or score not in range(SCORES) or active(s) or s.Honey.pending(s): return false
	s.fleet.peal.replay = score
	run(s,score,0)
	return true

static func progress(s) -> float:
	if not active(s): return 0.
	var p: Dictionary = s.fleet.peal
	return clampf(inverse_lerp(p.start,p.stop,s.Honey.travel(s)),0.,1.)

static func limit(s) -> float:
	if not active(s): return INF
	var h: Dictionary = s.fleet.hive
	return h.anchor+(s.fleet.peal.stop-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var p: Dictionary = s.fleet.peal
	if p.replay<0:
		p.scores.append(p.pins)
		p.reward += 2+accents(p.pins)
		p.pins = 0
	p.load = 0.
	s.Honey.tune(s)
