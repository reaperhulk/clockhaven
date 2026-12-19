extends RefCounted
## The hand has its own clutch. The two spur wheels turn continuously.
const SIZE := 36
const NAME := ["Gale Reach","Emberfall","Crown Weir"]
const TEETH := [24,30,36]
const COST := 280000000

static func open(s) -> bool:
	return s.Weir.count(s)==s.Weir.SIZE

static func count(s) -> int:
	return s.fleet.hours.log.size() if s.fleet.has("hours") else 0

static func active(s) -> bool:
	return s.fleet.has("hours") and s.fleet.hours.start>=0.

static func reward(s) -> int:
	return s.fleet.hours.reward if s.fleet.has("hours") else 0

static func site(n: int) -> int:
	return n%3

static func feed(s,i: int) -> float:
	return 1. if not i else s.Rime.ratio(s)*(-1. if i==1 else 1.)

static func gain(k: int) -> float:
	return float(TEETH[k])/(60-TEETH[k])

static func turns(n: int) -> float:
	return 6.5+(n+2*(n/3))%4

static func sweep(n: int,k: int) -> int:
	return roundi(turns(n)*12*gain(k))*(-1 if site(n)==1 else 1)

# Each signal hands its arrival to the next clock. Lay out the route
# forward so every handoff has exactly one compatible transmission.
static var schedule := timetable()

static func timetable() -> Array:
	var times := [8]
	for n in SIZE:
		var prev := maxi(0,n-1)
		var cam := (5+7*prev+3*(prev/3)+prev/6+n/3+n/9)%3
		times.append(posmod(times.back()+sweep(n,cam),12))
	return times

static func target(n: int) -> int:
	return schedule[n+1]

static func launch(n: int,k: int) -> int:
	return posmod(target(n)-sweep(n,k),12)

static func gold(n: int) -> int:
	# Each close is passed to the next town as a requested departure.
	return schedule[n]

static func fitted(s,i: int) -> int:
	return s.fleet.hours.pairs[i] if s.fleet.has("hours") else -1

static func load_for(s,n: int,k: int) -> float:
	return (3.+.25*(n/3))*gain(k)*absf(feed(s,site(n)))

static func load_at(s) -> float:
	if not active(s): return 0.
	var load := load_for(s,count(s),fitted(s,site(count(s))))
	return load*.6 if released(s) else load

# The setter shares the feed until the player parks it. Only a pair
# already aligned before launch can skip its setting stroke.
static func released(s) -> bool:
	return active(s) and s.fleet.hours.get("parked",false)

static func return_slot(s) -> int:
	if not active(s) or linked(s) or released(s) or not s.fleet.hours.get("reuse",false): return -1
	var n := count(s)+1
	if n==SIZE:
		return -1 if s.fleet.hours.has("dawn") else fitted(s,site(n-1))
	return fitted(s,site(n)) if aligned(s) else -1

static func park(s,k: int) -> bool:
	if k<0 or k!=return_slot(s): return false
	s.fleet.hours.parked = true
	s.Honey.tune(s)
	return true

# A single prepaid handoff can be latched during the second half of
# input travel. The outgoing dial must drive the next gold departure.
static func linked(s) -> bool:
	return active(s) and s.fleet.hours.get("linked",false)

static func aligned(s) -> bool:
	var n := count(s)+1
	if not active(s) or n>=SIZE: return false
	var k := fitted(s,site(n))
	return k>=0 and launch(n,k)==target(n-1)

static func link(s,hour: int) -> bool:
	if linked(s) or not aligned(s) or hour!=target(count(s)): return false
	if progress(s)<.5 or s.brass<COST: return false
	s.brass -= COST
	s.fleet.hours.linked = true
	return true

static func unlink(s) -> bool:
	if not linked(s): return false
	s.fleet.hours.erase("linked")
	s.brass += COST
	return true

static func fit(s,n: int,k: int) -> bool:
	if linked(s) or not open(s) or n>=SIZE or k not in range(3): return false
	if n!=count(s)+int(active(s)) or fitted(s,site(n))==k: return false
	if not s.fleet.has("hours"):
		s.fleet.hours = {"log":[],"pairs":[-1,-1,-1],"reward":0,"start":-1.,"hand":[0,0,0]}
	if active(s):
		s.fleet.hours.erase("reuse")
		var retune := released(s)
		s.fleet.hours.erase("parked")
		if retune: s.Honey.tune(s)
	s.fleet.hours.pairs[site(n)] = k
	return true

static func engage(s,hour: int) -> bool:
	var n := count(s)
	var i := site(n)
	var k := fitted(s,i)
	if n>=SIZE or k<0 or active(s) or s.brass<COST or s.Honey.pending(s) or s.Peal.active(s): return false
	if hour!=launch(n,k): return false
	var w: Dictionary = s.fleet.hours
	w.hand[i] = hour
	w.start = s.Honey.travel(s)
	if n==SIZE-1 or aligned(s): w.reuse = true
	s.brass -= COST
	s.Honey.tune(s)
	return true

static func progress(s) -> float:
	if not active(s): return 0.
	var n := count(s)
	return clampf((s.Honey.travel(s)-s.fleet.hours.start)*absf(feed(s,site(n)))/(TAU*turns(n)),0.,1.)

static func limit(s) -> float:
	if not active(s): return INF
	var n := count(s)
	var h: Dictionary = s.fleet.hive
	var stop: float = s.fleet.hours.start+TAU*turns(n)/absf(feed(s,site(n)))
	return h.anchor+(stop-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var n := count(s)
	var i := site(n)
	var w: Dictionary = s.fleet.hours
	var relay := unlink(s)
	var perfect: bool = w.hand[i]==gold(n)
	w.reward += 14 if perfect else 6
	w.log.append([w.pairs[i],perfect])
	w.hand[i] = target(n)
	w.start = -1.
	w.erase("reuse")
	w.erase("parked")
	# Return the deposit before using the normal launch checks. If the
	# machinery is unavailable, the next clock stays idle with a refund.
	if relay and engage(s,target(n)): return
	s.Honey.tune(s)
