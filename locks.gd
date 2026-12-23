extends RefCounted
const F = preload("res://thaw.gd")
const SOURCE := [0,1,3]
const CLOSED := [0,0,0]
const NAME := ["West","Crown","East"]
const MARKS := [
	[[17],[12,22],[5,13,24],[7,18,23],[8,20,24],[4,16,24]],
	[[18],[13,23],[8,20,25],[6,17,24],[12,22,18],[9,21,25]],
	[[20],[7,19],[8,13,24],[14,21,26],[9,20,25],[7,11,18]]]
const LIMIT := [7,9,10,11,12,13]

static func open(s) -> bool:
	return F.count(s)==F.SIZE

static func levels(s) -> Array:
	return s.fleet.ice.get("locks",CLOSED) if s.fleet.has("ice") else CLOSED

static func count(s) -> int:
	var n := levels(s)
	return n[0]+n[1]+n[2]

static func active(s) -> bool:
	return s.fleet.has("ice") and s.fleet.ice.has("raising")

static func progress(s,g: int) -> float:
	if not active(s) or s.fleet.ice.raising.gate!=g: return 0.
	var h: Dictionary = s.fleet.hive
	return lerpf(s.fleet.ice.raising.base,1.,clampf(inverse_lerp(h.start,h.stop,s.Honey.travel(s)),0.,1.))

# The first untrained outlet still ahead of the pulse gets a socket.
# Returning the cam early must never change progress or train a valve.
static func socket(s) -> int:
	if not active(s): return -1
	var f: Dictionary = s.fleet.ice
	var job: Dictionary = f.raising
	if job.has("cam"): return -1
	var at: float = progress(s,job.gate)*(job.path.size()-1)
	var first := int(at)+int(at-int(at)>.92)
	for j in range(maxi(job.last+1,first),job.path.size()-1):
		var i: int = job.path[j+1]
		if not (f.get("valves",0)&(1<<i)): return i
	return -1

# Only untrained outlets ahead of the pulse need the travelling cam.
# A continuous drag can reserve a prefix, never skip an untrained site.
static func outlets(s) -> Array:
	var first := socket(s)
	if first<0: return []
	var path: Array = s.fleet.ice.raising.path
	var valves: int = s.fleet.ice.get("valves",0)
	var line := []
	for i in range(path.find(first),path.size()):
		if not (valves & (1<<path[i])): line.append(path[i])
	return line

static func program(s,line: Array) -> bool:
	var open_sites := outlets(s)
	if not line or open_sites.slice(0,line.size())!=line: return false
	if line.size()>1:
		s.fleet.ice.raising.cam_queue = line.slice(1)
		if line==open_sites: s.fleet.ice.raising.linked = true
	# A live drop can open the first valve immediately.
	return set_cam(s,line[0])

static func set_cam(s,site: int) -> bool:
	if site<0 or site!=socket(s): return false
	var job: Dictionary = s.fleet.ice.raising
	job.cam = site
	if valve(s)==site: return relieve(s,site)
	job.cam_start = progress(s,job.gate)*(job.path.size()-1)
	plan_trip(s)
	return true

static func recall(s,site: int) -> bool:
	if site<0 or not active(s) or s.fleet.ice.raising.get("cam",-1)!=site: return false
	s.fleet.ice.raising.erase("cam")
	s.fleet.ice.raising.erase("cam_start")
	s.fleet.ice.raising.erase("cam_queue")
	s.fleet.ice.raising.erase("linked")
	plan_trip(s)
	return true

# Calibrated valves trip at a shaft angle, even across gear changes and offline time.
static func plan_trip(s):
	var f: Dictionary = s.fleet.ice
	var job: Dictionary = f.raising
	var h: Dictionary = s.fleet.hive
	job.trip = h.stop
	for j in range(job.last+1,job.path.size()-1):
		if job.get("cam",-1)==job.path[j+1] or f.get("valves",0)&(1<<job.path[j+1]):
			var at: float = (j+.2)/(job.path.size()-1)
			job.trip = lerpf(h.start,h.stop,inverse_lerp(job.base,1.,at))
			break

static func valve(s) -> int:
	if not active(s): return -1
	var job: Dictionary = s.fleet.ice.raising
	var at: float = progress(s,job.gate)*(job.path.size()-1)
	if at>=job.path.size()-1 or int(at)==job.last or at-int(at)<.16 or at-int(at)>.92: return -1
	return job.path[int(at)+1]

static func relief(remaining_segments: int) -> float:
	return .78/remaining_segments

# Compare the same remaining stroke with and without a prefix of the
# untrained outlets. Every opening shortens all later segments, including
# the ones a trained valve would already have saved without this sweep.
static func sweep_saving(s,links: int) -> float:
	var site := socket(s)
	if links<=0 or site<0: return 0.
	var f: Dictionary = s.fleet.ice
	var job: Dictionary = f.raising
	var steps: int = job.path.size()-1
	var at := progress(s,job.gate)*steps
	var first: int = job.path.find(site)-1
	var scaled := 1.
	var baseline := 1.
	var extra := 0.
	for j in range(job.last+1,steps):
		var trigger := j+.2
		var trained: bool = bool(f.get("valves",0)&(1<<job.path[j+1]))
		if trained:
			if trigger<=at: continue
		elif j>=first and links>0:
			links -= 1
			if j==first and valve(s)==job.path[j+1]: trigger = at
		else: continue
		var cut := relief(steps-j)
		extra += (steps-trigger)*cut*(scaled-(baseline if trained else 0.))
		scaled *= 1.-cut
		if trained: baseline *= 1.-cut
	return extra*(s.fleet.hive.stop-s.Honey.travel(s))/(TAU*(steps-at))

static func relieve(s,i: int) -> bool:
	if i<0 or valve(s)!=i: return false
	var job: Dictionary = s.fleet.ice.raising
	var h: Dictionary = s.fleet.hive
	job.base = progress(s,job.gate)
	var steps: int = job.path.size()-1
	job.last = int(job.base*steps)
	job.hits += 1
	if job.hits%3==2 and not job.has("bank"):
		job.bank = job.last+1
	if job.get("cam",-1)==i:
		job.erase("cam")
		job.erase("cam_start")
		if job.has("cam_queue"):
			job.cam = job.cam_queue.pop_front()
			job.cam_start = job.base*steps
			if not job.cam_queue: job.erase("cam_queue")
		else: job.erase("linked")
	s.fleet.ice.valves = s.fleet.ice.get("valves",0) | (1<<i)
	h.travel = s.Honey.travel(s)
	h.anchor = s.shafts[4]
	h.start = h.travel
	var end: float = h.stop
	h.stop = lerpf(h.start,end,1.-relief(steps-job.last))
	job.saved = job.get("saved",0.)+(end-h.stop)/TAU
	plan_trip(s)
	s.Honey.tune(s)
	return true

static func next_mark(g: int,n: int,path: Array) -> int:
	var marks: Array = MARKS[g][n]
	var k := 0
	for i in path:
		if k<marks.size() and i==marks[k]: k += 1
	return marks[k] if k<marks.size() else 27+g

static func accepts(g: int,n: int,path: Array,i: int) -> bool:
	if n>=6 or i<0 or i>=30 or path.size()>=LIMIT[n]: return false
	if not path: return i==SOURCE[g]
	if i<4 or i in path or path.back()>=27 or not F.adjacent(path.back(),i): return false
	return (i<27 and i not in MARKS[g][n]) or i==next_mark(g,n,path)

# Bounded search keeps a partial pipe editable and never suggests a dead end.
static func solve(g: int,n: int,path: Array,limit: int,collect=null) -> Array:
	if path and path.back()==27+g:
		if collect==null: return path
		collect.append(path)
		return []
	if path.size()>=limit: return []
	var a := F.address(path.back() if path else SOURCE[g])
	var distance := 0
	for j in MARKS[g][n]+[27+g]:
		if j in path: continue
		var b := F.address(j)
		distance += absi(a.x-b.x)+absi(a.y-b.y)
		a = b
	if distance+path.size()>limit: return []
	for j in 30:
		if accepts(g,n,path,j):
			var route := solve(g,n,path+[j],limit,collect)
			if route: return route
	return []

static func turns(s,g: int,path: Array,after := -1) -> float:
	return (4.+path.size()+levels(s)[g])*(1.-.045*(levels(s)[1]+int(after==1)))

static func torque(s,g: int,path: Array,after := -1) -> float:
	var mills := 0
	for i in path:
		if F.TYPES[i]==1: mills += 1
	return (14.+levels(s)[g]*2.)*(1.-.05*(levels(s)[0]+int(after==0)))*(1.-.065*mills)

static func seated(mask: int,path: Array) -> int:
	for i in range(1,path.size()): mask |= 1<<path[i]
	return mask

# Each scheduled trip only shortens the remaining stroke.
static func stroke_fraction(path: Array,mask: int) -> float:
	var steps: int = path.size()-1
	var scaled := 1.
	var saved := 0.
	for j in steps:
		if not mask&(1<<path[j+1]): continue
		var cut := relief(steps-j)
		saved += scaled*(steps-j-.2)*cut/steps
		scaled *= 1.-cut
	return 1.-saved

# The active pipe finishes before a queued one can turn. Include
# its collars and gate reward without mutating the running lift.
static func plans(s,g: int,draft: Array) -> Array:
	var f: Dictionary = s.fleet.ice
	var mask: int = f.get("valves",0)
	var after := -1
	if active(s):
		after = f.raising.gate
		mask = seated(mask,f.raising.path)
	var routes := []
	var n: int = levels(s)[g]
	if n>=6 or after==g or f.has("waiting"): return []
	solve(g,n,draft,LIMIT[n],routes)
	var result := []
	for path in routes:
		var fresh := 0
		for i in path.slice(1):
			if not mask&(1<<i): fresh += 1
		var base := turns(s,g,path,after)
		var load := torque(s,g,path,after)*(LOAD_FACTOR if primed(s)==g else 1.)
		result.append({"path":path,"fresh":fresh,"load":load,"turns":base*stroke_fraction(path,mask),"linked":base*stroke_fraction(path,-1)})
	result.sort_custom(func(a,b): return a.load<b.load if a.turns==b.turns else a.turns<b.turns)
	return result

static func submit(s,g: int,path: Array,threaded := false) -> bool:
	if not open(s) or g not in range(3) or not path or path.back()!=27+g or s.Honey.pending(s): return false
	var f: Dictionary = s.fleet.ice
	if f.has("waiting") or (active(s) and f.raising.gate==g): return false
	var prefix := []
	for i in path:
		if not accepts(g,levels(s)[g],prefix,i): return false
		prefix.append(i)
	var job := {"gate":g,"path":prefix,"base":0.,"last":-1,"hits":0}
	if threaded: job.threaded = true
	if active(s): f.waiting = job
	else: start(s,job)
	return true

static func start(s,job: Dictionary):
	var h: Dictionary = s.fleet.hive
	h.travel = s.Honey.travel(s)
	h.anchor = s.shafts[4]
	s.fleet.ice.raising = job
	if primed(s)==job.gate:
		s.fleet.ice.erase("primed")
		job.primed = true
		job.assist = LOAD_FACTOR
	h.start = h.travel
	h.stop = h.start+TAU*turns(s,job.gate,job.path)
	plan_trip(s)
	if job.erase("threaded"):
		var line := outlets(s)
		if line: program(s,line)
	s.Honey.tune(s)

static func finish(s):
	var f: Dictionary = s.fleet.ice
	var n := levels(s).duplicate()
	n[f.raising.gate] += 1
	# A full stroke seats each outlet on the pipe. Only early
	# openings give pressure or shorten this first passage.
	f.valves = seated(f.get("valves",0),f.raising.path)
	f.locks = n
	f.erase("raising")
	if f.has("waiting"):
		var job: Dictionary = f.waiting
		f.erase("waiting")
		start(s,job)
	else: s.Honey.tune(s)

# Opened outlets feed one accumulator. The first pair charges it, then
# every third outlet refills it. It cannot bank several charges while idle.
const LOAD_FACTOR := .75
const STROKE_FACTOR := .85

static func pressure(s) -> int:
	if not active(s): return -1
	var job: Dictionary = s.fleet.ice.raising
	if job.hits<2 or not job.has("bank"): return -1
	var index: int = job.bank
	# A complete cam route frees the inlet for pressure work. Wait
	# until the cam has cleared both neighbouring pressure handles.
	if job.has("cam"):
		if not job.get("linked",false) or job.path.find(job.cam)<=index+1: return -1
	elif socket(s)>=0: return -1
	return index if index>0 and index<job.path.size()-1 else -1

# A single accumulator can feed another gate, even before its route
# is drawn. It discharges only when that gate takes up the load.
static func primed(s) -> int:
	return s.fleet.ice.get("primed",-1)

static func can_prime(s,gate: int) -> bool:
	return gate in range(3) and active(s) and count(s)>=2 and primed(s)<0 and gate!=s.fleet.ice.raising.gate and levels(s)[gate]<6

static func prime(s,source: int,gate: int) -> bool:
	if not can_prime(s,gate): return false
	var j := pressure(s)
	if j<0: return false
	var job: Dictionary = s.fleet.ice.raising
	if job.path[j]!=source: return false
	job.erase("bank")
	s.fleet.ice.primed = gate
	return true

static func divert(s,source: int,target: int) -> bool:
	var j := pressure(s)
	if j<0: return false
	var job: Dictionary = s.fleet.ice.raising
	if job.path[j]!=source or target not in [job.path[j-1],job.path[j+1]]: return false
	var h: Dictionary = s.fleet.hive
	job.erase("bank")
	job.used = true
	if target==job.path[j-1]:
		job.assist = job.get("assist",1.)*LOAD_FACTOR
	else:
		# Re-anchor the stroke at its current height before shortening
		# the remaining travel. Future valve trips use the same mapping.
		job.base = progress(s,job.gate)
		h.travel = s.Honey.travel(s)
		h.anchor = s.shafts[4]
		h.start = h.travel
		h.stop = lerpf(h.start,h.stop,STROKE_FACTOR)
		plan_trip(s)
	s.Honey.tune(s)
	return true
