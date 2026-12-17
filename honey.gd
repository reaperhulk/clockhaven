extends RefCounted
## One carriage turn advances five units along the rail. Each landing
## also spends .21 turns lowering and raising the spindle.
const DOCK := Vector3(0,0,-13.42)
const AXLE := Vector3(0,0,-16)
const TEETH := [24,32,40]
const NEED := [[1,0,0],[0,2,0],[1,1,1],[0,1,2],[2,0,2],[1,2,1],
	[3,1,1],[2,2,1],[1,1,3],[2,2,2],[3,3,0],[0,3,3],
	[3,1,3],[2,3,2],[3,2,2],[2,2,4],[4,2,2],[3,3,3]]
const PAR := [2.5,2.,5.,3.5,6.,5.,6.5,6.,6.5,6.5,5.,5.,7.5,6.5,7.,7.5,7.5,8.]

static func open(s) -> bool:
	return s.Water.total(s)==18

static func init(s):
	if not s.fleet.has("hive"):
		s.fleet.hive = {"orders":[],"next":0,"leg":0,"stop":-1.,"gear":1,"travel":0.,"anchor":s.shafts[4],"gold":0,"done":0}

static func count(s) -> int:
	return s.fleet.hive.done if s.fleet.has("hive") else 0

static func gold(s) -> int:
	return s.fleet.hive.gold if s.fleet.has("hive") else 0

static func stars(s) -> int:
	var mask := gold(s)
	var n := 0
	while mask:
		n += 1
		mask &= mask-1
	return n

static func pending(s) -> int:
	if not s.fleet.has("hive"): return 0
	return s.fleet.hive.orders.size()-s.fleet.hive.next

static func gear(s) -> int:
	return s.fleet.hive.gear if s.fleet.has("hive") else 1

static func ratio(k: int) -> float:
	return float(TEETH[k])/(64-TEETH[k])

static func place(id: int) -> Vector3:
	if id<0: return DOCK
	return Vector3(6.4*(id/6-1)+1.87*(id%3-1),0.,-9.58-2.04*((id/3)%2))

static func cost(a: int,b: int) -> float:
	return place(a).distance_to(place(b))/5.+.21

static func turns(path: Array) -> float:
	var sum := 0.
	var last := -1
	for id in path:
		sum += cost(last,id)
		last = id
	return sum+cost(last,-1) if last!=-1 else 0.

static func need(n: int,path: Array) -> Array:
	var remaining: Array = NEED[n].duplicate()
	for id in path: remaining[id/6] -= 1
	return remaining

static func current(s) -> Dictionary:
	var h: Dictionary = s.fleet.hive
	return h.orders[h.next]

static func travel(s) -> float:
	if not s.fleet.has("hive"): return 0.
	var h: Dictionary = s.fleet.hive
	return h.travel+((s.shafts[4]-h.anchor)*ratio(h.gear) if pending(s) else 0.)

static func limit(s) -> float:
	if not pending(s): return INF
	var h: Dictionary = s.fleet.hive
	return h.anchor+(h.stop-h.travel)/ratio(h.gear)

static func plan(s):
	var h: Dictionary = s.fleet.hive
	var job := current(s)
	var a: int = job.path[h.leg-1] if h.leg else -1
	var b: int = job.path[h.leg] if h.leg<job.path.size() else -1
	h.from = a
	h.to = b
	h.start = h.travel
	h.stop = h.start+TAU*cost(a,b)

static func fraction(s) -> float:
	if not pending(s): return 0.
	var h: Dictionary = s.fleet.hive
	return clampf(inverse_lerp(h.start,h.stop,travel(s)),0.,1.)

static func torque(s) -> float:
	if not pending(s): return 0.
	var h: Dictionary = s.fleet.hive
	return (3.2+current(s).cell*.42+1.8*h.leg)*(1.-.012*stars(s))

static func load_at(s) -> float:
	return torque(s)*ratio(gear(s))

static func forecast(s,k: int) -> Vector3:
	var r := ratio(k)
	var load: float = torque(s)*r+(s.Rounds.LOAD if s.round_stop>0 else 0.)
	var best: Vector2 = s.North.forecast(s,s.couplings[4],load)
	if s.governor:
		for slot in [1,2]:
			var f: Vector2 = s.North.forecast(s,slot,load)
			if f.y>best.y or (best.y==0 and f.x>best.x): best = f
	return Vector3(load,best.x,best.y*r)

static func shift(s,k: int) -> bool:
	if not open(s) or k not in range(3) or k==gear(s): return false
	init(s)
	var h: Dictionary = s.fleet.hive
	h.travel = travel(s)
	h.anchor = s.shafts[4]
	h.gear = k
	s.North.govern(s)
	return true

static func submit(s,cell: int,path: Array) -> bool:
	if not open(s) or cell not in range(18) or pending(s)>=2: return false
	if count(s)<18:
		if cell!=count(s)+pending(s): return false
	elif pending(s) or gold(s)&(1<<cell): return false
	var used := 0
	for id in path:
		if id not in range(18) or used & (1<<id): return false
		used |= 1<<id
	if need(cell,path)!=[0,0,0]: return false
	init(s)
	var h: Dictionary = s.fleet.hive
	h.orders.append({"cell":cell,"path":path.duplicate()})
	if pending(s)==1:
		h.anchor = s.shafts[4]
		plan(s)
		s.North.govern(s)
	return true

static func finish(s):
	if s.shafts[4]<limit(s)-1e-8: return
	var h: Dictionary = s.fleet.hive
	h.travel = h.stop
	h.anchor = s.shafts[4]
	var job := current(s)
	h.leg += 1
	if h.leg>job.path.size():
		if turns(job.path)<=PAR[job.cell]: h.gold |= 1<<job.cell
		if h.done<18: h.done += 1
		else:
			# Replace a practice run in place to keep repeated attempts bounded.
			if h.gold & (1<<job.cell): h.orders[job.cell] = job
			h.orders.pop_back()
		h.leg = 0
		h.next = h.done
	if pending(s): plan(s)
