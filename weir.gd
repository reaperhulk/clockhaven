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

# The joined channel can trip both clutches at the next gate. Keep
# the paid links separate until the current screws finish their travel.
static func can_prime(s) -> bool:
	var n := count(s)
	return active(s) and n+1<SIZE and joins(s,n,outlet(s,n))

static func order(s) -> int:
	return s.fleet.weir.get("next_mass",0) if active(s) else 0

static func prime(s,mass: int) -> bool:
	if not can_prime(s) or mass not in [1,2,3] or order(s)==mass: return false
	if not order(s):
		if s.brass<2*COST: return false
		s.brass -= 2*COST
	s.fleet.weir.next_mass = mass
	return true

static func cancel(s) -> bool:
	if not order(s): return false
	s.fleet.weir.erase("next_mass")
	s.brass += 2*COST
	return true

static func lesson(s) -> Array:
	var n := count(s)
	if n==SIZE: return ["Set the Kingdom Clocks   [0]","All eight tiers complete"]
	if not links(s): return ["Drag a gold hub to the centre","76M brass per link   •   Two links drive a gate"]
	var w: Dictionary = s.fleet.weir
	var match_mass := target(s,n,w.upper)
	if w.mass!=match_mass:
		return ["Drag weight %d to the centre"%match_mass,"Earn +3 trade at %s"%("the top" if w.upper else "halfway")]
	if not active(s): return ["Connect the other gold hub","Start both lifting screws"]
	if not s.couplings[4] or s.Honey.forecast(s,s.Honey.gear(s)).z<=0.:
		return ["Engage Reduction","The lift keeps its position"]
	if can_stage(s):
		if w.reserve==target(s,n,true): return ["Weight %d staged"%w.reserve,"Switches automatically at halfway"]
		return ["Drag weight %d to the gold +"%target(s,n,true),"It takes over at halfway"]
	if can_route(s):
		if joins(s,n,1): return ["Pull the weight left to join","+6 trade   •   Or pull right to ease pressure"]
		if n%4!=3: return ["Pull the centre weight right","Reduce pressure and let the next gate join"]
		return ["Pull the weight to either lane","Ease water pressure by 30%"]
	if can_prime(s):
		if order(s)==target(s,n+1,false): return ["Next gate primed","Both lanes start when this gate seats"]
		return ["Drag weight %d to the joined lane"%target(s,n+1,false),"Prime the next gate   •   152M for both links" if not order(s) else "Replace the weight for free"]
	if not w.upper and match_mass!=target(s,n,true):
		return ["At 50% switch to weight %d"%target(s,n,true),"Earn +3 trade at the top"]
	return ["Raising gate %d"%(n+1),"%d%%   •   +3 trade at the next mark"%int(100*progress(s))]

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
		if w.has("next_mass"):
			w.mass = w.next_mass
			w.erase("next_mass")
			w.links = 3
			w.start = s.Honey.travel(s)
	s.Honey.tune(s)
