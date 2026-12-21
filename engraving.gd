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

static func demand(s,k: int,bore: int) -> float:
	# Tool drag reflects through the planet's absolute speed ratio.
	return (4.+(2.+2.*bore)*(1.+float(SUN[k/3])/TEETH[k]))*s.Rime.ratio(s)

static func quote(s,bore: int) -> Vector3:
	return s.Rain.forecast(s,demand(s,index(count(s)),bore))

static func pattern(k: int) -> String:
	return "%d lobes in %d %s"%[lobes(k),turns(k),"turn" if turns(k)==1 else "turns"]

static func lesson(s) -> Array:
	var n := count(s)
	if n==SIZE: return ["Open the North Causeway   [7]","Five plates drive five lanes"]
	if s.Peal.active(s): return ["Wait for the bells to finish","The carrier shares their drive"]
	var k := index(n)
	if not job(s): return ["Drag a gear to the carrier","Match "+pattern(k)+"   •   54M brass"]
	if not active(s): return ["Drag from the centre to preview","Fine earns +4 trade   •   Bold earns +7"]
	if not s.couplings[4] or s.Honey.forecast(s,s.Honey.gear(s)).z<=0.:
		return ["Use Reduction or the governor","The stylus holds its position"]
	if capacity(s): return ["Drag from the centre to 1","Each stop cuts the tool load by 15%"]
	return ["Cutting plate %d"%(station(s)+1),"%.1f / %d turns   •   +%d trade"%[angle(s)/TAU,turns(k),4+3*job(s).bore]]

static func start(s,bore: int) -> bool:
	var j := job(s)
	if not j or active(s) or s.Peal.active(s) or s.Honey.pending(s) or bore not in [0,1]: return false
	j.bore = bore
	j.start = s.Honey.travel(s)
	j.stop = j.start+TAU*turns(j.tooth)/s.Rime.ratio(s)
	j.load = demand(s,j.tooth,bore)
	j.balanced = 0
	j.adjustments = 0
	s.Honey.tune(s)
	return true

static func angle(s) -> float:
	if not active(s): return 0.
	var j := job(s)
	return clampf((s.Honey.travel(s)-j.start)*s.Rime.ratio(s),0.,TAU*turns(j.tooth))

const TRIGGER := .35

# A stop can be set before its turn. Only the carrier crossing the
# corresponding cam (or fitting it while raised) releases the weight.
static func pending(s) -> int:
	return job(s).get("pending",0)

static func capacity(s) -> int:
	if not active(s) or pending(s): return 0
	var j := job(s)
	var next := maxi(j.balanced,floori(angle(s)/TAU))
	return mini(1 if count(s)<3 else 3,turns(j.tooth)-next)

static func ready(s) -> bool:
	if not capacity(s): return false
	var turn := angle(s)/TAU
	return floori(turn)>=job(s).balanced and fmod(turn,1.)>=TRIGGER and s.Honey.rpm(s)>.01

static func engage(s):
	var j := job(s)
	j.trim_start = angle(s)
	j.adjustments += 1
	j.balanced += 1
	j.pending -= 1
	j.load *= .85
	s.Honey.tune(s)

static func set_stops(s,amount: int) -> bool:
	if amount<=0 or amount>capacity(s) or s.Honey.rpm(s)<=.01: return false
	var j := job(s)
	var now := ready(s)
	j.balanced = maxi(j.balanced,floori(angle(s)/TAU))
	j.pending = amount
	if now: engage(s)
	return true

static func limit(s) -> float:
	if not active(s): return INF
	var h: Dictionary = s.fleet.hive
	var j := job(s)
	var target: float = j.stop
	if pending(s): target = j.start+TAU*(j.balanced+TRIGGER)/s.Rime.ratio(s)
	return h.anchor+(target-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	if pending(s):
		engage(s)
		return
	var p: Dictionary = s.fleet.peal
	if not p.has("cuts"): p.cuts = []
	p.cuts.append(p.etch.bore)
	p.erase("etch")
	s.Honey.tune(s)
