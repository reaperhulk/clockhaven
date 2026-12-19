extends RefCounted
## The light pipes connect the central spindles of the 25 Starfall spans.
## Each shutter opens over one quarter revolution of the departing spindle.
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
	if not inside(s) or s.Post.busy(s) or current(s)!=SIZE: return false
	var d: Dictionary = s.fleet.beacons.aurora
	if not missing(d,i): return false
	d.hunt = i
	d.path = [JOBS[i][0]]
	return true

static func cancel(s) -> bool:
	if not inside(s) or s.Post.busy(s): return false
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
	if not inside(s) or s.Post.busy(s): return false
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
	if not inside(s) or s.Post.busy(s): return false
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
	if not inside(s) or s.Post.busy(s): return false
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

static func position(s) -> float:
	var proof: Dictionary = s.fleet.beacons.proof
	var dist: float = s.Honey.travel(s)-proof.start
	var stops: Array = proof.stops
	for j in stops.size()-1:
		if dist<=stops[j+1]: return j+clampf(inverse_lerp(stops[j],stops[j+1],dist),0.,1.)
	return stops.size()-1

static func finish(s):
	var b: Dictionary = s.fleet.beacons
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
