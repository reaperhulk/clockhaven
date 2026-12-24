extends RefCounted
## The light pipes connect the central spindles of the 25 Starfall spans.
## Each shutter opens over one quarter revolution of the departing spindle.
const Day = preload("res://daybreak.gd")
const ORDER := [0,1,2,3,7,6,5,4,8,9,10,11,15,14,13,12,16,17,18,19,21,20,22,23,24]
const EDGES := [
	[0,1],[1,2],[2,3],[4,5],[5,6],[6,7],[0,4],[1,5],[2,6],[3,7],
	[8,9],[9,10],[10,11],[4,8],[5,9],[6,10],[7,11],
	[12,13],[13,14],[14,15],[8,12],[9,13],[10,14],[11,15],
	[16,17],[17,18],[18,19],[12,16],[13,17],[14,18],[15,19],
	[20,21],[17,20],[18,21],[22,23],[20,22],[21,23],[22,24]]
# Source, wire allowance, optional star, then ordered waypoints.
const JOBS := [
	[0,1,-1],[0,2,-1],[0,3,-1],[0,4,-1,1],[1,4,-1,3],[3,5,7,6],
	[2,5,3,5],[2,6,6,5],[4,6,0,5],[6,7,2,8],[10,7,1,9,6],[5,8,3,1,10],
	[6,8,10,2,3],[11,9,1,14,10],[10,9,5,6,15],[5,10,7,6,4],[14,10,12,7,10],
	[13,10,11,12,5,9],[12,10,17,9,13,11],[9,10,4,12,15,18],[5,10,0,4,9,12],
	[4,10,14,8,16,18],[13,10,10,8,12,22],[23,10,10,18,14,20]]
const SIZE := 24
const BASE := 600
const BONUS := 250

static func inside(s) -> bool:
	return s.fleet.has("beacons") and s.fleet.beacons.get("aurora",{}).get("inside",false)

static func count(s) -> int:
	return s.fleet.beacons.get("aurora",{}).get("routes",[]).size() if s.fleet.has("beacons") else 0

# A completed network can gain additional pipes. Keep every original
# connection, including the short routes in saves from before star hunts.
static func current(s) -> int:
	return s.fleet.beacons.aurora.get("hunt",count(s))

static func earned(d: Dictionary,i: int) -> bool:
	return i>=0 and i<d.routes.size() and JOBS[i][2]>=0 and (
		JOBS[i][2] in d.routes[i] or d.get("extras",{}).has(i))

static func missing(d: Dictionary,i: int) -> bool:
	return i>=0 and i<d.routes.size() and JOBS[i][2]>=0 and not earned(d,i)

static func hunt(s,i: int) -> bool:
	if not inside(s) or Day.inside(s) or s.Post.busy(s) or current(s)!=SIZE: return false
	var d: Dictionary = s.fleet.beacons.aurora
	if not missing(d,i): return false
	d.hunt = i
	d.path = [JOBS[i][0]]
	return true

static func cancel(s) -> bool:
	if not inside(s) or Day.inside(s) or s.Post.busy(s): return false
	var d: Dictionary = s.fleet.beacons.aurora
	if not d.has("hunt"): return false
	d.erase("hunt")
	d.path = []
	return true

static func enter(s) -> bool:
	var sky = s.Beacons.High.Stars
	if not sky.inside(s) or sky.count(s)!=sky.SIZE or s.Post.busy(s): return false
	var b: Dictionary = s.fleet.beacons
	if not b.has("aurora"): b.aurora = {"routes":[],"path":[0]}
	b.aurora.inside = true
	return true

static func leave(s) -> bool:
	if not inside(s) or Day.inside(s) or s.Post.busy(s): return false
	s.fleet.beacons.aurora.inside = false
	return true

static func adjacent(a: int,b: int) -> bool:
	return [mini(a,b),maxi(a,b)] in EDGES

static func next_mark(i: int,path: Array) -> int:
	for k in range(3,JOBS[i].size()):
		if JOBS[i][k] not in path: return JOBS[i][k]
	return ORDER[i+1]

static func allowed(i: int,path: Array,k: int) -> bool:
	if i<0 or i>=SIZE or path.is_empty() or k not in range(25): return false
	var job: Array = JOBS[i]
	if ORDER.find(k)>i+1 or path.size()>job[1] or path.back()==ORDER[i+1]: return false
	if k in path or not adjacent(path.back(),k): return false
	if k==ORDER[i+1] or job.find(k,3)>=3: return k==next_mark(i,path)
	return path.size()<job[1]

static func extend(s,k: int) -> bool:
	if not inside(s) or Day.inside(s) or s.Post.busy(s): return false
	var i := current(s)
	if i==SIZE: return false
	var path: Array = s.fleet.beacons.aurora.path
	if k in path:
		path.resize(path.find(k)+1)
	elif k==ORDER[i+1] and count(s)==SIZE and JOBS[i][2] not in path: return false
	elif allowed(i,path,k): path.append(k)
	else: return false
	return true

static func valid(i: int,path: Array) -> bool:
	if i<0 or i>=SIZE or path.size()<2 or path.front()!=JOBS[i][0] or path.back()!=ORDER[i+1]: return false
	for k in range(1,path.size()):
		if not allowed(i,path.slice(0,k),path[k]): return false
	return true

static func reward(i: int,path: Array) -> int:
	return BASE+(BONUS if JOBS[i][2] in path else 0)

static func ratio(s,k: int) -> float:
	var high = s.Beacons.High
	var step: int = high.level(s,k)
	var parts: Array = s.fleet.beacons.high.built[k].parts
	for j in 3: step += parts[j]-1
	return s.Rime.ratio(s)*high.factor(step)

static func load_for(s,path: Array) -> float:
	var effort := 0.
	for k in path: effort += .55*ratio(s,k)
	return effort

static func start(s) -> bool:
	if not inside(s) or Day.inside(s) or s.Post.busy(s): return false
	var b: Dictionary = s.fleet.beacons
	var path: Array = b.aurora.path
	var i := current(s)
	if not valid(i,path): return false
	if count(s)==SIZE and (not missing(b.aurora,i) or JOBS[i][2] not in path): return false
	var stops := [0.]
	for j in path.size()-1: stops.append(stops.back()+TAU*.25/ratio(s,path[j]))
	var reference: float = s.Beacons.ratio(s,s.Beacons.High.SPANS[path.front()])
	b.proof = {"index":path.front(),"start":s.Honey.travel(s),"load":load_for(s,path),
		"stroke":stops.back()*reference/TAU,"stops":stops}
	s.Honey.tune(s)
	return true

static func position(s,returning := false) -> float:
	var proof: Dictionary = s.fleet.beacons.proof
	var dist: float = s.Honey.travel(s)-proof.start
	var stops: Array = proof.return_stops if returning else proof.stops
	for j in stops.size()-1:
		if dist<=stops[j+1]: return j+clampf(inverse_lerp(stops[j],stops[j+1],dist),0.,1.)
	return stops.size()-1

static func finish(s):
	var b: Dictionary = s.fleet.beacons
	if b.get("proof",{}).has("return_stops"): return Day.finish(s)
	if not b.get("proof",{}).has("stops") or s.Beacons.High.progress(s)<.999999: return
	var d: Dictionary = b.aurora
	if d.has("hunt"):
		if not d.has("extras"): d.extras = {}
		d.extras[d.hunt] = d.path
		b.trade += BONUS
		d.erase("hunt")
		d.path = []
	else:
		b.trade += reward(count(s),d.path)
		d.routes.append(d.path)
		if count(s)<SIZE: d.path = [JOBS[count(s)][0]]
	b.erase("proof")
	s.Honey.tune(s)

# Time to sweep the requested input angle with a constant load. Include
# flywheel run-down, stopping at zero instead of integrating backwards.
static func sweep(s,angle: float,initial: float,steady: float,tau: float) -> float:
	if angle<=0.: return 0.
	if steady<=0. and initial<=0.: return INF
	var hi := 0.
	if steady>0.:
		hi = angle/steady+tau
	elif steady<0.:
		hi = tau*log(1.-initial/steady)
		if s.integrated_angle(hi,initial,steady,tau)<angle: return INF
	else:
		if angle>=initial*tau: return INF
		return -tau*log(1.-angle/(initial*tau))
	var lo := 0.
	for j in 28:
		var mid := (lo+hi)*.5
		if s.integrated_angle(mid,initial,steady,tau)<angle: lo = mid
		else: hi = mid
	return hi

static func duration(s,angle: float,steady: float,resistance: float) -> float:
	var r: float = s.ratio(s.drive)
	var tau: float = (s.FLYWHEEL+s.ROTOR*r*r)/resistance
	var charged := minf(angle,s.reserve*s.charge_angle())
	if charged<=0.: return sweep(s,angle,s.speed,steady,tau)
	var boosted: float = steady+(s.motor_torque()-s.stall_torque())/resistance
	var first := sweep(s,charged,s.speed,boosted,tau)
	if not is_finite(first) or charged>=angle: return first
	var speed: float = boosted+(s.speed-boosted)*exp(-first/tau)
	return first+sweep(s,angle-charged,speed,steady,tau)

# Each slot gets its own load, capacity, steady hive RPM and seconds
# to the destination. Never change the player's gear to test a route.
static func forecast(s,path: Array,stroke := -1.) -> Array:
	var live: bool = s.Beacons.High.active(s)
	var torque: float = s.Honey.torque(s)
	var gear: int = s.Honey.gear(s)
	var fixed: float = s.North.cam_load(s)-torque*s.Honey.ratio(gear)
	if not live: torque += load_for(s,path)
	var travel := 0.
	if live:
		var proof: Dictionary = s.fleet.beacons.proof
		travel = maxf(0.,proof.stops.back()-(s.Honey.travel(s)-proof.start))
	elif stroke>=0.: travel = stroke
	else:
		for j in path.size()-1: travel += TAU*.25/ratio(s,path[j])
	var r: float = s.ratio(s.drive)
	var current: float = s.gearing(s.couplings[4])
	var drag: float = s.drag()
	var line: float = s.North.line_drag(s)
	var motor: float = s.stall_torque()
	var result := [Vector4(fixed+torque*s.Honey.ratio(gear),0.,0.,INF)]
	for slot in [1,2]:
		var g: float = s.gearing(slot)
		var resistance: float = motor/s.FREE_SPEED+(drag+line*(g*g-current*current))*r*r
		var capacity: float = s.North.forecast(s,slot,0.).x
		var ratio_h: float = s.Honey.ratio(gear)
		var load: float = fixed+torque*ratio_h
		if not live and s.Honey.shifting(s):
			for k in 3:
				var other: float = s.Honey.ratio(k)
				var weight: float = fixed+torque*other
				if (capacity-weight)*other>maxf(0.,(capacity-load)*ratio_h):
					ratio_h = other
					load = weight
		var steady := (capacity-load)*g*r/resistance
		var rpm := maxf(0.,steady)*r*g*ratio_h*60./TAU
		var seconds := duration(s,travel/(r*g*ratio_h),steady,resistance)
		result.append(Vector4(load,capacity,rpm,seconds))
	return result

static func selected(s,plans: Array) -> int:
	var slot: int = s.couplings[4]
	if slot and s.governor and not s.Beacons.High.active(s):
		if plans[3-slot].z>plans[slot].z: slot = 3-slot
	return slot
