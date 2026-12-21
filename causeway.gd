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

# The saved strikes are also the record of which plates have
# printed a crest. Only a completed press teaches its lane.
static func learned(s,n: int) -> bool:
	if n<5 or n>=SIZE or not s.fleet.has("road"): return false
	for i in range(n%5,mini(n,count(s)/2),5):
		if s.fleet.road.strikes[i]>=0.: return true
	return false

static func next_bay(s) -> int:
	if not active(s) or fitted(s)!=2*bay(s)+2: return -1
	var n := bay(s)+1
	return n if learned(s,n) else -1

static func planned(s) -> int:
	return s.fleet.road.get("plan",-1) if s.fleet.has("road") else -1

static func matching(n: int,k: int) -> int:
	return target(n)+2-k

static func cost(n: int,k: int) -> int:
	return COST[k]+COST[matching(n,k)]

static func cam(n: int) -> int:
	return n%5*3+n/5%3

# Reserve just one arch. Keep it out of parts until the outgoing
# press stops so neither load nor gear phases can change early.
static func book(s,n: int,k: int) -> bool:
	if n!=next_bay(s) or n<0 or planned(s)>=0 or not legal(s,n*2,k): return false
	if s.brass<cost(n,k): return false
	s.brass -= cost(n,k)
	s.fleet.road.plan = k
	return true

static func cancel(s,n: int) -> bool:
	var k := planned(s)
	if k<0 or n<0 or n!=next_bay(s): return false
	s.fleet.road.erase("plan")
	s.brass += cost(n,k)
	return true

static func lesson(s) -> Array:
	var n := bay(s)
	if count(s)==SIZE*2: return ["Open the Crown Weir   [8]","All 60 arches locked"]
	if not active(s):
		if count(s)%2: return ["Drag a pair to the second shaft","Match %.2f× to start the press"%gain(target(n))]
		return ["Drag a pair to the gold hub","A slower lift earns more trade"]
	if not s.couplings[4] or s.Honey.forecast(s,s.Honey.gear(s)).z<=0.:
		return ["Use Reduction or enable the governor","The press needs a turning shaft"]
	if stage(s): return ["Stage the second pair","It engages when the arch seats"]
	if foil_available(s):
		return ["Drag gold to the anvil on mint","+3 trade" if learned(s,n) else "Teach plate %d to plan arches"%(n%5+1)]
	if planned(s)>=0: return ["Next arch paid   •   Plate %d"%((n+1)%5+1),"Both pairs start in sequence"]
	if next_bay(s)>=0: return ["Drag a lift to the engraved plate","Queue both pairs for the next arch"]
	if count(s)%2: return ["Locking arch %d"%(n+1),"%d / 60 complete   •   Opens Crown Weir"%n]
	return ["Raising the arch","Stage the press at 40%" if fitted(s)==count(s)+1 else "Press staged"]

static func turns(s,id: int) -> float:
	var n := id/2
	# The engraved lobes index the cam throw for each successive row.
	var lobes: int = s.Etch.lobes(s.Etch.index(cam(n)))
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
	return reflected(id,ratio(s,id,k))

static func reflected(id: int,speed: float) -> float:
	return (5.+.5*(id/30)+(2. if id%2==0 else 0.))*speed

# Each stage replaces the current feed. Quote both at steady speed
# without modifying parts or assuming the press runs during the lift.
static func seconds(s,id: int,k: int) -> float:
	var speed: float = s.Rime.ratio(s)*gain(target(id/2) if id%2 else k-1)
	var rpm: float = s.Rain.forecast(s,reflected(id,speed)-load_at(s)).z*speed
	return turns(s,id)*60./rpm if rpm>0. else INF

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
		if r.has("plan"):
			var k: int = r.plan
			r.erase("plan")
			r.parts.append(k)
			r.parts.append(matching(r.done/2,k))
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
