extends RefCounted
## A row of five bays advances from the five engraving plates.
## The first pair raises the arch. A second turns the locking press.
const ROWS := 12
const SIZE := ROWS*5
const TEETH := [24,32,40]
const COST := [46000000,39000000,58000000]

static func open(s) -> bool:
	return s.Etch.count(s)==s.Etch.SIZE

static func count(s) -> int:
	return s.fleet.road.done if s.fleet.has("road") else 0

static func bay(s) -> int:
	return mini(count(s)/2,SIZE-1)

static func target(n: int) -> int:
	return [0,1,-1,0,1,-1,0][(n+n/5)%7]

static func gain(power: int) -> float:
	return pow(5./3.,power)

static func fitted(s) -> int:
	return s.fleet.road.parts.size() if s.fleet.has("road") else 0

static func active(s) -> bool:
	return fitted(s)>count(s)

static func load_at(s) -> float:
	return s.fleet.road.load if active(s) else 0.

static func reward(s) -> int:
	return s.fleet.road.reward if s.fleet.has("road") else 0

static func turns(s,id: int) -> float:
	var n := id/2
	# The engraved lobes index the cam throw for each successive row.
	var lobes: int = s.Etch.lobes(s.Etch.index(n%5*3+n/5%3))
	return (2.25 if id%2 else 3.25)+.25*(lobes%5)+.25*(n/20)

static func power(s,id: int,k: int) -> int:
	if id%2: return s.fleet.road.parts[id-1]+k-2
	return k-1

static func legal(s,id: int,k: int) -> bool:
	if k not in range(3) or id>=SIZE*2 or id<0: return false
	if id%2 and fitted(s)<id: return false
	return absi(power(s,id,k)-target(id/2))<=1-id%2

static func ratio(s,id: int,k: int) -> float:
	return s.Rime.ratio(s)*gain(power(s,id,k))

static func load_for(s,id: int,k: int) -> float:
	return (5.+.5*(id/30)+(2. if id%2==0 else 0.))*ratio(s,id,k)

static func progress(s) -> float:
	if not active(s): return 0.
	var r: Dictionary = s.fleet.road
	return clampf(inverse_lerp(r.start,r.stop,s.Honey.travel(s)),0.,1.)

static func stage(s) -> bool:
	return active(s) and count(s)%2==0 and fitted(s)==count(s)+1 and progress(s)>=.4

static func engage(s):
	var r: Dictionary = s.fleet.road
	var k: int = r.parts[r.done]
	r.start = s.Honey.travel(s)
	if r.done%2:
		r.anchors.append(r.start)
		r.strikes.append(-1.)
	r.stop = r.start+TAU*turns(s,r.done)/ratio(s,r.done,k)
	r.load = load_for(s,r.done,k)
	s.Honey.tune(s)

static func fit(s,k: int) -> bool:
	var id := fitted(s)
	if not open(s) or not legal(s,id,k) or s.brass<COST[k] or s.Peal.active(s) or s.Honey.pending(s): return false
	if active(s) and not stage(s): return false
	if id==0: s.fleet.road = {"done":0,"parts":[],"anchors":[],"strikes":[],"reward":0,"load":0.}
	s.fleet.road.parts.append(k)
	s.brass -= COST[k]
	if count(s)==id: engage(s)
	return true

static func limit(s) -> float:
	if not active(s): return INF
	var h: Dictionary = s.fleet.hive
	return h.anchor+(s.fleet.road.stop-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var r: Dictionary = s.fleet.road
	r.done += 1
	if r.done%2==0:
		# The slower first pass sets a finer grade of paving.
		r.reward += 7-2*r.parts[r.done-2]+(3 if r.strikes.back()>=0. else 0)
	if active(s): engage(s)
	else:
		r.load = 0.
		s.Honey.tune(s)

# Index each crank at top dead centre as the press clutch engages.
# After that the pin and output wheel keep the same angular offset.
static func stroke(s,n: int) -> float:
	return stroke_at(s,n,s.Honey.travel(s),s.Rime.ratio(s))

static func stroke_at(s,n: int,travel: float,ratio: float) -> float:
	return (travel-s.fleet.road.anchors[n])*ratio*gain(target(n))

static func foil_available(s) -> bool:
	if not active(s) or count(s)%2==0 or s.fleet.road.strikes.back()>=0.: return false
	var last_return := floorf(turns(s,count(s))-.5)
	return stroke(s,bay(s))<last_return*TAU+acos(.12)

static func can_stamp(s) -> bool:
	return foil_available(s) and cos(stroke(s,bay(s)))>.12

static func stamp(s) -> bool:
	if not can_stamp(s): return false
	var n := bay(s)
	s.fleet.road.strikes[n] = (ceilf(stroke(s,n)/TAU-.5)+.5)*TAU
	return true
