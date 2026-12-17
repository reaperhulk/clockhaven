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

static func valid(s,path: Array) -> bool:
	if not open(s) or s.Honey.pending(s) or not path: return false
	init(s)
	var f: Dictionary = s.fleet.ice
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

static func turns(s,i: int,chain: int) -> float:
	var f: Dictionary = s.fleet.ice
	return (6.+2.*thickness(i))*(1.-.14*f.lining)*(1.-.036*f.built[0])*(1.-.09*chain)

static func torque(s) -> float:
	if not active(s): return 0.
	var f: Dictionary = s.fleet.ice
	return (7.+1.9*thickness(current(s)))*(1.-.18*spare(s))*(1.-.032*f.built[1])*(.64 if f.cut else 1.)

static func plan(s):
	var h: Dictionary = s.fleet.hive
	var f: Dictionary = s.fleet.ice
	h.anchor = s.shafts[4]
	h.start = h.travel
	f.cut = false
	f.base = 0.
	h.stop = h.start+TAU*turns(s,current(s),f.index)
	s.Honey.tune(s)

static func launch(s,path: Array) -> bool:
	if not valid(s,path): return false
	var f: Dictionary = s.fleet.ice
	if active(s):
		f.queue = path.duplicate()
		return true
	s.fleet.hive.travel = s.Honey.travel(s)
	f.path = path.duplicate()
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
	h.stop = lerpf(h.start,h.stop,.72-.025*f.built[2])
	f.cut = true
	f.cuts += 1
	s.Honey.tune(s)
	return true

static func finish(s):
	var f: Dictionary = s.fleet.ice
	var i := current(s)
	f.order.append(i)
	f.built[TYPES[i]] += 1
	f.axes[i] = s.fleet.hive.travel
	f.index += 1
	if f.index==f.path.size():
		f.path.clear()
		f.index = 0
		if f.queue:
			f.path = f.queue
			f.queue = []
			f.runs += 1
			plan(s)
		elif s.Honey.shifting(s): s.Honey.shift(s,0)
	else: plan(s)
