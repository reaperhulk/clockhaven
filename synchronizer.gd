extends RefCounted
## A bridge has two external meshes on a shared intermediate axle.
## Commission both before taking power from the next gallery spindle.
const SIZE := 50
const PRICE := [42000000,54000000,72000000]

static func open(s) -> bool:
	return s.Optics.count(s)==s.Optics.SIZE

static func count(s) -> int:
	return s.fleet.sync.done if s.fleet.has("sync") else 0

static func active(s) -> bool:
	return s.fleet.has("sync") and s.fleet.sync.load>0.

static func load_at(s) -> float:
	return s.fleet.sync.load if active(s) else 0.

static func spindle(link: int) -> int:
	return link/5*6+link%5

static func source(s) -> int:
	return s.Cross.target(6+spindle(count(s)/2))

static func goal(s) -> int:
	return s.Cross.target(7+spindle(count(s)/2))

static func input_power(s) -> int:
	var n := count(s)
	return source(s)+(s.fleet.sync.kits[n-1]-1 if n%2 else 0)

static func legal(s,k: int) -> bool:
	if k not in range(3) or not open(s) or count(s)>=SIZE or active(s): return false
	var power := input_power(s)+k-1
	return absi(power-goal(s))<=1-count(s)%2

static func gain(s,k: int) -> float:
	return s.Rime.ratio(s)*s.Cross.factor(input_power(s)+k-1)

static func demand(s,k: int) -> float:
	return reflected(count(s),gain(s,k))

static func reflected(n: int,ratio: float) -> float:
	return (10.+2.*(n/10)+4.*(n%2))*ratio

static func turns(s) -> float:
	return 1.75+.125*(count(s)/10)+.25*(count(s)%2)

# Once the input is selected the target spindle fixes the output teeth.
static func matching(s,k: int) -> int:
	return goal(s)-source(s)+2-k

static func output_quote(s) -> Vector3:
	var power: float = s.Rime.ratio(s)*s.Cross.factor(goal(s))
	return s.Rain.forecast(s,reflected(count(s)+1,power)-load_at(s))

static func queued(s) -> bool:
	return active(s) and s.fleet.sync.has("output")

static func book(s) -> bool:
	if not active(s) or count(s)%2 or queued(s) or s.Honey.pending(s): return false
	var b: Dictionary = s.fleet.sync
	var k := matching(s,b.kits.back())
	if s.brass<PRICE[k]: return false
	s.brass -= PRICE[k]
	b.output = k
	return true

static func lesson(s) -> Array:
	var n := count(s)
	if n==SIZE: return ["Open the Belfry   [5]","All 25 links turning"]
	if not active(s):
		if n%2: return ["Drag gold to the matching pair","Complete the link for +5 trade"]
		return ["Drag gold to a ratio","Each link earns +5 trade   •   25 open the Belfry"]
	if not s.couplings[4] or s.Honey.forecast(s,s.Honey.gear(s)).z<=0.:
		return ["Engage reduction","The gears keep their progress"]
	if n%2==0 and not queued(s):
		return ["Drag the middle hub to the right","Queue the matching output while the input turns"]
	if can_assist(s): return ["Drag gold to the teal pin","Halve remaining travel and cut load by 45%"]
	return ["Output queued" if queued(s) else "Finishing the link","%d%% seated   •   +5 trade per link"%int(100*fraction(s))]

static func fit(s,k: int) -> bool:
	if not legal(s,k) or s.brass<PRICE[k] or s.Honey.pending(s): return false
	s.brass -= PRICE[k]
	engage(s,k)
	return true

static func engage(s,k: int):
	if not s.fleet.has("sync"):
		s.fleet.sync = {"done":0,"load":0.,"kits":[],"anchors":{},"assists":0}
	var b: Dictionary = s.fleet.sync
	var n := count(s)
	var left := spindle(n/2)
	b.start = s.Honey.travel(s)
	b.ratio = gain(s,k)
	b.span = TAU*turns(s)/b.ratio
	b.stop = b.start+b.span
	b.load = demand(s,k)
	b.helped = false
	b.depth = 0.
	if n%10==0: b.anchors[left] = b.start
	if n%2: b.anchors[left+1] = b.start
	b.kits.append(k)
	s.Honey.tune(s)

# Each collet keeps the exact orientation left by its final polish.
# A friction clutch couples it to the running shaft without a phase jump.
static func rotation(s,n: int) -> float:
	if not s.fleet.has("sync") or not s.fleet.sync.anchors.has(n): return 0.
	return rotation_at(s,n,s.Honey.travel(s),s.Rime.ratio(s))

static func rotation_at(s,n: int,travel: float,ratio: float) -> float:
	if not s.fleet.has("sync") or not s.fleet.sync.anchors.has(n): return 0.
	return (travel-s.fleet.sync.anchors[n])*ratio*s.Cross.factor(s.Cross.target(n+6))

static func fraction(s) -> float:
	if not active(s): return 0.
	var b: Dictionary = s.fleet.sync
	return b.depth+(1.-b.depth)*clampf(inverse_lerp(b.start,b.stop,s.Honey.travel(s)),0.,1.)

static func can_assist(s) -> bool:
	return active(s) and not s.fleet.sync.helped and fraction(s)>.08

# Seating the keeper by hand removes the spring preload and half
# the remaining travel. No motor angle or brass is awarded.
static func assist(s) -> bool:
	if not can_assist(s): return false
	var b: Dictionary = s.fleet.sync
	b.depth = fraction(s)
	b.start = s.Honey.travel(s)
	b.stop = lerpf(b.start,b.stop,.5)
	b.load *= .55
	b.helped = true
	b.assists += 1
	s.Honey.tune(s)
	return true

static func limit(s) -> float:
	if not active(s): return INF
	var h: Dictionary = s.fleet.hive
	return h.anchor+(s.fleet.sync.stop-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	s.fleet.sync.load = 0.
	s.fleet.sync.done += 1
	if s.fleet.sync.has("output"):
		var k: int = s.fleet.sync.output
		s.fleet.sync.erase("output")
		engage(s,k)
	else: s.Honey.tune(s)
