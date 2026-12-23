extends RefCounted
## Grid addresses in the order of the six terraces, south to north.
const BANK := [2,3,4,5, 7,8,9,10,11,12, 14,15,16,17,19,20,
	22,23,24,25,26,27, 29,30,31,32,33, 37,38,39]
const TYPES := [0,1,2,1, 2,1,0,2,1,0, 0,2,2,1,0,1,
	1,0,2,1,2,0, 2,0,1,0,1, 1,2,0]
const NAMES := ["Kiln","Mill","Baths"]
const GATE := 1
const SIZE := 30

static func open(s) -> bool:
	return s.Stars.count(s)==24

static func init(s):
	if not s.fleet.has("ice"):
		s.fleet.ice = {"order":[],"path":[],"queue":[],"index":0,"links":1,"lining":1,
			"built":[0,0,0],"axes":{},"cuts":0,"runs":0}

static func count(s) -> int:
	return s.fleet.ice.order.size() if s.fleet.has("ice") else 0

static func active(s) -> bool:
	return s.fleet.has("ice") and not s.fleet.ice.path.is_empty()

static func current(s) -> int:
	if not active(s): return -1
	var f: Dictionary = s.fleet.ice
	return f.path[f.index]

static func address(i: int) -> Vector2i:
	return Vector2i(BANK[i]%7-3,BANK[i]/7)

static func adjacent(i: int,j: int) -> bool:
	return address(i).distance_squared_to(address(j))==1

static func edge(s,i: int) -> bool:
	if i not in range(SIZE): return false
	var f: Dictionary = s.fleet.ice
	if i in f.order or i in f.path: return false
	if i==GATE: return true
	for j in f.order+f.path:
		if adjacent(i,j): return true
	return false

static func spare(s) -> int:
	return s.Stars.keys(s)-s.fleet.ice.lining-s.fleet.ice.links

static func key(s,slot: int,delta: int) -> bool:
	if not open(s) or active(s) or count(s)==SIZE or slot not in [0,1] or delta not in [-1,1]: return false
	init(s)
	var f: Dictionary = s.fleet.ice
	var name := "links" if not slot else "lining"
	if f[name]+delta<0 or spare(s)<delta: return false
	f[name] += delta
	return true

# A working building can feed a route through one adjacent gear.
# Its contribution does not occupy a route slot or add another stop.
static func feeds(s,source: int,i: int) -> bool:
	return source in range(SIZE) and source in s.fleet.ice.order and i in range(SIZE) and adjacent(source,i)

static func available(s,source: int) -> bool:
	var f: Dictionary = s.fleet.ice
	if f.queue or source not in f.order or s.Honey.pending(s): return false
	for i in SIZE:
		if i not in f.order and i not in f.path and adjacent(source,i): return true
	return false

static func valid(s,path: Array,source := -1) -> bool:
	if not open(s) or s.Honey.pending(s) or not path: return false
	init(s)
	var f: Dictionary = s.fleet.ice
	if source!=-1 and not feeds(s,source,path[0]): return false
	if f.queue or path.size()>1+f.links or not edge(s,path[0]): return false
	var mask := 0
	for j in path.size():
		var i: int = path[j]
		if i not in range(SIZE) or i in f.order or i in f.path or (mask&(1<<i)): return false
		if j and not adjacent(i,path[j-1]): return false
		mask |= 1<<i
	return true

static func thickness(i: int) -> int:
	return 1+address(i).y+(BANK[i]*7+i*3)%4

static func kind(source: int) -> int:
	return TYPES[source] if source in range(SIZE) else -1

# A bath's timed release can send steam to one neighboring bearing.
# Keep the charge on the site, independent of how it gets routed later.
const PREHEAT := .25

static func outlet(s,origin: int,i: int) -> bool:
	if i not in range(SIZE) or origin<0 or origin!=current(s): return false
	var f: Dictionary = s.fleet.ice
	return adjacent(origin,i) and i not in f.order and i not in f.get("primed",{})

# A valve can only choose when there is exactly one cold bearing left.
# Use the same rule for the live release and projected routes.
static func single(origin: int,closed: Dictionary) -> int:
	var only := -1
	for i in SIZE:
		if i in closed or not adjacent(origin,i): continue
		if only>=0: return -1
		only = i
	return only

static func blocked(f: Dictionary) -> Dictionary:
	var closed := {}
	for i in f.order: closed[i] = true
	for i in f.get("primed",{}): closed[i] = true
	return closed

static func can_prime(s,origin: int,i: int) -> bool:
	return outlet(s,origin,i) and s.fleet.ice.get("steam",false)

static func prime(s,origin: int,i: int) -> bool:
	if not can_prime(s,origin,i): return false
	var f: Dictionary = s.fleet.ice
	var start: float = s.Honey.travel(s)
	var end: float = minf(start+TAU,s.fleet.hive.stop)
	if end<=start: return false
	if not f.has("primed"): f.primed = {}
	f.primed[i] = [start,end]
	if not f.has("valve"):
		f.valve = false
		f.learned = true
	f.erase("steam")
	return true

static func toggle_valve(s) -> bool:
	if not open(s) or count(s)==SIZE or not s.fleet.has("ice"): return false
	var f: Dictionary = s.fleet.ice
	if not f.has("valve"): return false
	f.valve = not f.valve
	f.erase("learned")
	return true

static func warmth(f: Dictionary,i: int,turn: float) -> float:
	if not f.has("primed") or not f.primed.has(i): return 0.
	var span: Array = f.primed[i]
	return PREHEAT*smoothstep(span[0],span[1],turn)

static func turns(s,i: int,chain: int,source := -1,kilns := 0) -> float:
	return required(s,i,chain,source,kilns,i in s.fleet.ice.get("primed",{}))

static func required(s,i: int,chain: int,source: int,kilns: int,primed: bool) -> float:
	var f: Dictionary = s.fleet.ice
	return (1.-PREHEAT if primed else 1.)*(6.+2.*thickness(i))*(1.-.14*f.lining)*(1.-.036*(f.built[0]+kilns))*(1.-.09*chain)*(.86 if kind(source)==0 else 1.)

static func heat(s,i: int,source: int,mills := 0) -> float:
	return (7.+1.9*thickness(i))*(1.-.18*spare(s))*(1.-.032*(s.fleet.ice.built[1]+mills))*(.82 if kind(source)==1 else 1.)

static func threshold(baths: int) -> float:
	return maxf(.2,.5-.035*maxi(0,baths-1))

static func retained(baths: int) -> float:
	return .72-.025*baths

# Include new production from earlier stops, including any active route
# preceding this one. Assume no manual splits on the proposed path.
static func budget(s,path: Array,source: int) -> Vector2:
	var estimate := project(s,path,source)
	return Vector2(estimate.x,estimate.y)

# x and y describe the proposed route. z measures an optional target in
# the active or proposed route, or a single stop after both routes.
static func project(s,path: Array,source: int,target := -1,send := false) -> Vector3:
	var f: Dictionary = s.fleet.ice
	var extra := [0,0,0]
	var closed := blocked(f)
	if send: closed[target] = true
	var valve: bool = f.get("valve",false)
	var result := Vector3.ZERO
	for pass_id in 2:
		var route: Array = f.path if not pass_id else path
		var supplier: int = f.get("source",-1) if not pass_id else source
		for j in range(f.index if not pass_id else 0,route.size()):
			var i: int = route[j]
			var work := required(s,i,j,supplier,extra[0],i in closed)
			if kind(supplier)==2:
				var baths: int = f.built[2]+extra[2]
				work *= lerpf(retained(baths),1.,threshold(baths))
				if valve and (pass_id or j!=f.index or not f.cut):
					var only := single(i,closed)
					if only>=0: closed[only] = true
			if pass_id:
				result.x += work
				result.y = maxf(result.y,heat(s,i,supplier,extra[1]))
			if target==i: result.z = work
			closed[i] = true
			extra[TYPES[i]] += 1
	if target>=0 and target not in f.path and target not in path:
		result.z = required(s,target,0,-1,extra[0],target in closed)
	return result

static func saving(s,target: int) -> float:
	var f: Dictionary = s.fleet.ice
	var source: int = f.get("next_source",-1)
	return project(s,f.queue,source,target).z-project(s,f.queue,source,target,true).z

static func torque(s) -> float:
	if not active(s): return 0.
	var f: Dictionary = s.fleet.ice
	return heat(s,current(s),f.get("source",-1))*(.64 if f.cut else 1.)

static func seam(s) -> float:
	var f: Dictionary = s.fleet.ice
	if f.cut or kind(f.get("source",-1))!=2: return INF
	var h: Dictionary = s.fleet.hive
	return lerpf(h.start,h.stop,threshold(f.built[2]))

static func plan(s):
	var h: Dictionary = s.fleet.hive
	var f: Dictionary = s.fleet.ice
	h.anchor = s.shafts[4]
	h.start = h.travel
	f.cut = false
	f.base = 0.
	h.stop = h.start+TAU*turns(s,current(s),f.index,f.get("source",-1))
	s.Honey.tune(s)

static func launch(s,path: Array,source := -1) -> bool:
	if not valid(s,path,source): return false
	var f: Dictionary = s.fleet.ice
	if active(s):
		f.queue = path.duplicate()
		f.next_source = source
		return true
	s.fleet.hive.travel = s.Honey.travel(s)
	f.path = path.duplicate()
	f.source = source
	f.index = 0
	f.runs += 1
	plan(s)
	return true

static func fraction(s) -> float:
	if not active(s): return 0.
	var h: Dictionary = s.fleet.hive
	return lerpf(s.fleet.ice.base,1.,clampf(inverse_lerp(h.start,h.stop,s.Honey.travel(s)),0.,1.))

static func can_cut(s) -> bool:
	if not active(s) or s.fleet.ice.cut: return false
	var u := fraction(s)
	return u>=.18 and u<.92

static func split(s,i: int) -> bool:
	if current(s)!=i or not can_cut(s): return false
	var f: Dictionary = s.fleet.ice
	var h: Dictionary = s.fleet.hive
	f.base = fraction(s)
	h.travel = s.Honey.travel(s)
	h.anchor = s.shafts[4]
	h.start = h.travel
	h.stop = lerpf(h.start,h.stop,retained(f.built[2]))
	f.cut = true
	f.cuts += 1
	s.Honey.tune(s)
	return true

# Only the drive reaching the bath trip point charges the outlet.
# A hand split closes the valve early.
static func auto_split(s):
	if not active(s) or s.Honey.travel(s)<seam(s)-.000001: return
	var origin := current(s)
	if not split(s,origin): return
	var f: Dictionary = s.fleet.ice
	f.steam = true
	if f.get("valve",false):
		var only := single(origin,blocked(f))
		if only>=0 and prime(s,origin,only): f.sent = only

static func finish(s):
	var f: Dictionary = s.fleet.ice
	var i := current(s)
	f.erase("steam")
	f.erase("learned")
	f.erase("sent")
	if f.has("primed"):
		f.primed.erase(i)
		if not f.primed: f.erase("primed")
	f.order.append(i)
	f.built[TYPES[i]] += 1
	f.axes[i] = s.fleet.hive.travel
	f.index += 1
	if f.index==f.path.size():
		f.path.clear()
		f.erase("source")
		f.index = 0
		if f.queue:
			f.path = f.queue
			f.source = f.get("next_source",-1)
			f.erase("next_source")
			f.queue = []
			f.runs += 1
			plan(s)
		elif s.Honey.shifting(s): s.Honey.shift(s,0)
	else: plan(s)
