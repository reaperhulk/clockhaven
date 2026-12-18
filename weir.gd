extends RefCounted
## Equal spur trains close each gap between adjacent lanes. The outer
## screws lift the gate, the opposite-handed motion lowers the ballast.
const SIZE := 32
const COST := 76000000
const LEAD := .32

static func open(s) -> bool:
	return s.Road.count(s)==2*s.Road.SIZE

static func count(s) -> int:
	return s.fleet.weir.done if s.fleet.has("weir") else 0

static func index(s) -> int:
	return mini(count(s),SIZE-1)

static func links(s) -> int:
	return s.fleet.weir.links if s.fleet.has("weir") else 0

static func active(s) -> bool:
	return links(s)==3

static func reward(s) -> int:
	return s.fleet.weir.reward if s.fleet.has("weir") else 0

static func target(s,n: int,upper: bool) -> int:
	# The last press fitted on each lane sets its spillway cam.
	var a: int = s.fleet.road.parts[2*(55+n%4)]
	var b: int = s.fleet.road.parts[2*(56+n%4)]
	var low: int = (a+n/4+n%4)%3
	if not upper or n<4: return low+1
	return 1+(low+1+(n/4+n+b)%2)%3

static func turns(n: int) -> float:
	return 7.+.5*(n/8)

static func progress(s) -> float:
	if not active(s): return 0.
	var w: Dictionary = s.fleet.weir
	return clampf((s.Honey.travel(s)-w.start)*s.Rime.ratio(s)/(TAU*turns(w.done)),0.,1.)

# A right-facing spillway can meet its neighbour in the same tier.
# Original saves store three values per finished gate and no spillway.
static func outlet(s,n: int) -> int:
	if n<0 or n>count(s) or not s.fleet.has("weir"): return 0
	if n==count(s): return s.fleet.weir.get("outlet",0)
	var record: Array = s.fleet.weir.finished[n]
	return record[3] if record.size()>3 else 0

static func joins(s,n: int,side: int) -> bool:
	return side==1 and n%4!=0 and outlet(s,n-1)==2

static func can_route(s) -> bool:
	if not active(s) or not s.fleet.weir.upper: return false
	var n := count(s)
	return not outlet(s,n) and s.fleet.weir.mass==target(s,n,true)

static func route(s,side: int) -> bool:
	if side not in [1,2] or not can_route(s): return false
	s.fleet.weir.outlet = side
	s.fleet.weir.opened = progress(s)
	s.Honey.tune(s)
	return true

static func flow(s,n: int) -> float:
	if n<count(s): return 1.
	if not outlet(s,n): return 0.
	var start: float = s.fleet.weir.opened
	return clampf((progress(s)-start)/minf(.14,maxf(.000001,1.-start)),0.,1.)

static func load_for(s,n: int,upper: bool,mass: int) -> float:
	var error := absi(target(s,n,upper)-mass)
	var side := outlet(s,n)
	var pressure := 4.+.45*(n/4)
	if upper and side and not joins(s,n,side): pressure *= .7
	return (pressure+3.4*error)*s.Rime.ratio(s)

static func load_at(s) -> float:
	if not active(s): return 0.
	var w: Dictionary = s.fleet.weir
	return load_for(s,w.done,w.upper,w.mass)

static func connect_side(s,side: int) -> bool:
	if not open(s) or count(s)>=SIZE or side not in [1,2] or links(s)&side: return false
	if s.brass<COST or s.Honey.pending(s) or s.Peal.active(s): return false
	if not s.fleet.has("weir"):
		s.fleet.weir = {"done":0,"links":0,"reward":0,"finished":[],"mass":0,"upper":false,"reserve":0}
	var w: Dictionary = s.fleet.weir
	w.links |= side
	s.brass -= COST
	if active(s):
		w.start = s.Honey.travel(s)
		s.Honey.tune(s)
	return true

static func balance(s,mass: int) -> bool:
	if not links(s) or mass not in [1,2,3] or mass==s.fleet.weir.mass: return false
	s.fleet.weir.mass = mass
	if active(s): s.Honey.tune(s)
	return true

static func can_stage(s) -> bool:
	return active(s) and count(s)>=8 and not s.fleet.weir.upper

static func stage(s,mass: int) -> bool:
	if not can_stage(s) or mass not in [1,2,3] or s.fleet.weir.reserve==mass: return false
	s.fleet.weir.reserve = mass
	return true

static func limit(s) -> float:
	if not active(s): return INF
	var w: Dictionary = s.fleet.weir
	var h: Dictionary = s.fleet.hive
	var stop: float = w.start+TAU*turns(w.done)*(1. if w.upper else .5)/s.Rime.ratio(s)
	return h.anchor+(stop-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var w: Dictionary = s.fleet.weir
	var matched: bool = w.mass==target(s,w.done,w.upper)
	if not w.upper:
		w.lower = matched
		w.upper = true
		if w.reserve:
			w.mass = w.reserve
			w.reserve = 0
	else:
		w.reward += 4+3*int(matched)+3*int(w.lower)
		var side := outlet(s,w.done)
		if joins(s,w.done,side): w.reward += 6
		w.finished.append([w.mass,w.lower,matched,side])
		w.erase("outlet")
		w.erase("opened")
		w.done += 1
		w.links = 0
		w.mass = 0
		w.upper = false
	s.Honey.tune(s)
