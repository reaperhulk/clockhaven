extends RefCounted
## The clutch drives the carrier. A stationary sun rolls the planet.
const SUN := [36,32,30,28,24]
const TEETH := [24,27,30, 24,20,16, 18,20,25, 21,24,18, 18,20,21]

# Reduce the sun to planet ratio to determine the first closed orbit.
static func divisor(k: int) -> int:
	var a: int = SUN[k/3]
	var b: int = TEETH[k]
	while b:
		var r := a%b
		a = b
		b = r
	return a

static func turns(k: int) -> int:
	return TEETH[k]/divisor(k)

static func lobes(k: int) -> int:
	return SUN[k/3]/divisor(k)

const SIZE := 15
const PRICE := 54000000

static func open(s) -> bool:
	return s.Peal.count(s)==s.Peal.SIZE

static func cuts(s) -> Array:
	return s.fleet.peal.get("cuts",[]) if s.fleet.has("peal") else []

static func count(s) -> int:
	return cuts(s).size()

static func index(n: int) -> int:
	return n/3*3+(n+n/3)%3

static func station(s) -> int:
	return mini(count(s)/3,4)

static func job(s) -> Dictionary:
	return s.fleet.peal.get("etch",{}) if s.fleet.has("peal") else {}

static func active(s) -> bool:
	return s.fleet.has("peal") and s.fleet.peal.has("etch") and s.fleet.peal.etch.has("stop")

static func reward(s) -> int:
	if not s.fleet.has("peal"): return 0
	var value := 0
	for k in cuts(s): value += 4+3*k
	return value

static func load_at(s) -> float:
	return s.fleet.peal.etch.load if active(s) else 0.

static func mount(s,k: int) -> bool:
	if not open(s) or count(s)>=SIZE or not job(s).is_empty() or s.Peal.active(s): return false
	if k!=index(count(s)) or s.brass<PRICE: return false
	s.brass -= PRICE
	s.fleet.peal.etch = {"tooth":k}
	return true

static func start(s,bore: int) -> bool:
	var j := job(s)
	if not j or active(s) or s.Peal.active(s) or s.Honey.pending(s) or bore not in [0,1]: return false
	j.bore = bore
	j.start = s.Honey.travel(s)
	j.stop = j.start+TAU*turns(j.tooth)/s.Rime.ratio(s)
	# The tool drag on the planet reflects through its absolute speed ratio.
	j.load = (4.+(2.+2.*bore)*(1.+float(SUN[j.tooth/3])/TEETH[j.tooth]))*s.Rime.ratio(s)
	j.balanced = 0
	j.adjustments = 0
	s.Honey.tune(s)
	return true

static func angle(s) -> float:
	if not active(s): return 0.
	var j := job(s)
	return clampf((s.Honey.travel(s)-j.start)*s.Rime.ratio(s),0.,TAU*turns(j.tooth))

static func ready(s) -> bool:
	if not active(s): return false
	var turn := angle(s)/TAU
	return floori(turn)>=job(s).balanced and fmod(turn,1.)>=.35 and s.Honey.rpm(s)>.01

static func balance(s) -> bool:
	if not ready(s): return false
	var j := job(s)
	j.trim_start = angle(s)
	j.adjustments += 1
	j.balanced = floori(angle(s)/TAU)+1
	j.load *= .85
	s.Honey.tune(s)
	return true

static func limit(s) -> float:
	if not active(s): return INF
	var h: Dictionary = s.fleet.hive
	return h.anchor+(job(s).stop-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var p: Dictionary = s.fleet.peal
	if not p.has("cuts"): p.cuts = []
	p.cuts.append(p.etch.bore)
	p.erase("etch")
	s.Honey.tune(s)
