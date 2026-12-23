extends RefCounted
# Each row specifies the number of meshes, output speed range relative to
# the spine, output torque and the safe load for each intermediate shaft.
const PLAN := [
	[1,.48,.52,18.,0.,0.], [1,1.36,1.44,7.,0.,0.],
	[2,.94,1.06,12.,9.,0.], [2,.48,.75,19.,14.,0.],
	[2,1.35,2.01,8.,10.,0.], [2,.68,1.02,15.,11.,0.],
	[2,.49,.55,22.,13.,0.], [2,1.39,1.5,10.,11.,0.],
	[3,.95,1.05,14.,11.,8.], [3,.67,.76,20.,11.,16.],
	[3,1.3,1.48,11.,12.,8.], [3,.48,.55,22.,12.,12.],
	[3,1.92,2.01,8.,10.,9.], [3,.68,1.01,16.,9.,12.],
	[3,.49,.72,23.,12.,17.], [3,1.36,1.47,12.,9.,9.],
	[3,.97,1.04,18.,10.,10.], [3,1.39,2.01,10.,11.,8.]]
const TEETH := [24,30,36,42,48]
const SIZE := 18
static func open(s) -> bool:
	return s.Locks.count(s)==18

static func init(s):
	if not s.fleet.has("wind"):
		s.fleet.wind = {"built":[],"orders":[],"draft":[],"drag":0.}

static func count(s) -> int:
	return s.fleet.wind.built.size() if s.fleet.has("wind") else 0

static func active(s) -> bool:
	return s.fleet.has("wind") and not s.fleet.wind.orders.is_empty()

static func next(s) -> int:
	return count(s)+s.fleet.wind.orders.size()

static func step(k: int) -> float:
	return float(TEETH[k])/(72-TEETH[k])

static func ratio(path: Array,start := 0) -> float:
	var r := 1.
	for j in range(start,path.size()): r *= step(path[j])
	return r

static func fault(i: int,path: Array) -> int:
	if i<0 or i>=SIZE or path.size()!=PLAN[i][0]: return -1
	for k in path:
		if k not in range(5): return -1
	var spec: Array = PLAN[i]
	if ratio(path)<spec[1] or ratio(path)>spec[2]: return -1
	for j in range(1,path.size()):
		if ratio(path,j)*spec[3]>spec[3+j]+.0001: return j
	return 0

static func solutions(i: int,path: Array) -> Array:
	if path.size()==PLAN[i][0]: return [path] if fault(i,path)==0 else []
	var out := []
	for k in 5: out.append_array(solutions(i,path+[k]))
	return out

static func reverse_pair(k: int) -> int:
	return TEETH.find(72-TEETH[k])

# Breadth-first search from the player's draft. A tower has at most
# 156 drafts. Among equally short repairs prefer reusing installed pairs.
# Return the destination slot, new pair and optional swap source.
static func repair(i: int,path: Array) -> Vector3i:
	var none := Vector3i(-1,-1,-1)
	if i not in range(SIZE) or fault(i,path)==0: return none
	var queue := [[path,none]]
	var head := 0
	var seen := {}
	seen[path] = true
	while head<queue.size():
		var n: Array = queue[head][0]
		var at: Vector3i = queue[head][1]
		head += 1
		var moves := []
		for j in n.size():
			for k in j:
				if n[k]!=n[j]: moves.append(Vector3i(k,n[j],j))
		for j in n.size():
			var flip := reverse_pair(n[j])
			if flip!=n[j]: moves.append(Vector3i(j,flip,-1))
		for j in mini(n.size()+1,PLAN[i][0]):
			for k in TEETH.size():
				if j==n.size() or k!=n[j]: moves.append(Vector3i(j,k,-1))
		for m in moves:
			var draft: Array = n.duplicate()
			if m.z>=0: draft[m.z] = draft[m.x]
			if m.x==draft.size(): draft.append(m.y)
			else: draft[m.x] = m.y
			if seen.has(draft): continue
			seen[draft] = true
			var step: Vector3i = m if at==none else at
			if not fault(i,draft): return step
			queue.append([draft,step])
	return none

# A trial train stays off the live shaft and out of saves. Only the
# unfinished tower can be edited, even if a queued lift finishes mid-drag.
static func trial(s,j: int,k: int,source := -1) -> Array:
	if not open(s) or k not in range(5) or not s.fleet.has("wind"): return []
	var i := next(s)
	var path: Array = s.fleet.wind.draft
	if i>=SIZE or j<0 or j>path.size() or j>=PLAN[i][0]: return []
	var out := path.duplicate()
	if source>=0:
		if source>=path.size() or j>=path.size() or path[source]!=k or source==j: return []
		out[source] = path[j]
	if j==path.size(): out.append(k)
	else: out[j] = k
	return out

static func fit(s,j: int,k: int,source := -1) -> bool:
	if not open(s): return false
	init(s)
	var path := trial(s,j,k,source)
	if not path: return false
	s.fleet.wind.draft = path
	return true

static func submit(s,set_sail := false) -> bool:
	if not open(s) or s.Honey.pending(s): return false
	init(s)
	var w: Dictionary = s.fleet.wind
	if w.orders.size()>=3 or fault(next(s),w.draft)!=0: return false
	if set_sail:
		if not automatic(s): return false
		if not w.has("sails"): w.sails = []
		w.sails.append(next(s))
	w.orders.append(w.draft)
	w.draft = []
	if w.orders.size()==1: start(s)
	return true

static func start(s):
	var h: Dictionary = s.fleet.hive
	var w: Dictionary = s.fleet.wind
	w.trim = false
	w.erase("rigged")
	if count(s) in w.get("sails",[]):
		w.rigged = true
		w.sails.erase(count(s))
		if not w.sails: w.erase("sails")
	w.erase("checked")
	w.erase("origin")
	w.erase("high")
	h.travel = s.Honey.travel(s)
	h.anchor = s.shafts[4]
	h.start = h.travel
	h.stop = h.start+TAU*(5.+count(s)/4)/ratio(w.orders[0])
	s.Honey.tune(s)

static func drag(s) -> float:
	return s.fleet.wind.drag if s.fleet.has("wind") else 0.

static func work(s) -> float:
	if not active(s): return 0.
	return PLAN[count(s)][3]*ratio(s.fleet.wind.orders[0])*(.35 if s.fleet.wind.trim else 1.)*(2. if high(s) else 1.)

# A stepped hoist takes twice the cable and twice the load per turn on
# its outer drum. Keep the rotor clutch angle separate from the lift scale.
const SAIL_AT := .1
const SHIFT_AT := .45
const CAM_UNLOCK := 6

static func unlocked(s) -> bool:
	return count(s)>=CAM_UNLOCK and count(s)<SIZE

static func automatic(s) -> bool:
	return unlocked(s) and s.fleet.wind.get("cam",false)

static func toggle_cam(s) -> bool:
	if not unlocked(s): return false
	s.fleet.wind.cam = not automatic(s)
	if automatic(s) and can_shift(s): check_cam(s)
	return true

static func rigged(s) -> bool:
	return active(s) and s.fleet.wind.get("rigged",false)

static func can_rig(s) -> bool:
	return active(s) and not s.fleet.wind.trim and not rigged(s)

# Split the shaft integration at both changes of load, even offline.
static func trip(s) -> float:
	if rigged(s): return lerpf(s.fleet.hive.start,s.fleet.hive.stop,SAIL_AT)
	if not active(s) or not automatic(s): return INF
	var w: Dictionary = s.fleet.wind
	if not w.trim or w.get("checked",false) or high(s): return INF
	return lerpf(s.fleet.hive.start,s.fleet.hive.stop,SHIFT_AT)

static func engage(s):
	if rigged(s):
		trim(s,count(s),bearing(count(s)))
	else:
		check_cam(s)

static func check_cam(s):
	if not is_finite(trip(s)) or not can_shift(s): return
	s.fleet.wind.checked = true
	var eta := times(s)
	if eta.y>0 and (eta.x<0 or eta.y<eta.x):
		shift(s,count(s),true)

static func high(s) -> bool:
	return active(s) and s.fleet.wind.get("high",false)

static func origin(s) -> float:
	return s.fleet.wind.get("origin",s.fleet.hive.start)

static func can_shift(s) -> bool:
	return active(s) and s.fleet.wind.trim and progress(s)>=SHIFT_AT-1e-9

static func preview(s) -> Vector3:
	if not can_shift(s) or not s.couplings[4]: return Vector3.ZERO
	var extra := work(s)*(-.5 if high(s) else 1.)
	var k: int = s.Honey.best_gear(s,extra) if s.Honey.shifting(s) else s.Honey.gear(s)
	return s.Honey.forecast(s,k,extra)

# Compare steady finishes for the same remaining length of cable.
# Negative time marks a stalled or disconnected drive.
static func times(s) -> Vector2i:
	if not can_shift(s) or not s.couplings[4]: return Vector2i(-1,-1)
	var live: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
	var other := preview(s)
	var turns: float = (s.fleet.hive.stop-s.Honey.travel(s))/TAU
	return Vector2i(ceili(60.*turns/live.z) if live.z>0 else -1,
		ceili(60.*turns*(2. if high(s) else .5)/other.z) if other.z>0 else -1)

static func shift(s,i: int,outer: bool) -> bool:
	if not can_shift(s) or i!=count(s) or outer==high(s): return false
	var h: Dictionary = s.fleet.hive
	var w: Dictionary = s.fleet.wind
	var at: float = s.Honey.travel(s)
	var scale := .5 if outer else 2.
	w.origin = origin(s)
	# A deliberate shift owns the rest of this lift. A later cam
	# installation must not reschedule a tooth already passed.
	w.checked = true
	w.high = outer
	h.start = at+(h.start-at)*scale
	h.stop = at+(h.stop-at)*scale
	s.Honey.tune(s)
	return true

static func bearing(i: int) -> float:
	return (i*137+32)*PI/180.

static func rig(s,i: int,angle: float) -> bool:
	if not can_rig(s) or count(s)!=i or absf(angle_difference(angle,bearing(i)))>.31: return false
	if progress(s)>=SAIL_AT-1e-9: return trim(s,i,angle)
	s.fleet.wind.rigged = true
	return true

static func trim(s,i: int,angle: float) -> bool:
	if not active(s) or count(s)!=i or s.fleet.wind.trim or progress(s)<SAIL_AT-1e-9: return false
	if absf(angle_difference(angle,bearing(i)))>.31: return false
	s.fleet.wind.erase("rigged")
	s.fleet.wind.trim = true
	s.Honey.tune(s)
	if automatic(s) and can_shift(s): check_cam(s)
	return true

static func progress(s) -> float:
	if not active(s): return 0.
	var h: Dictionary = s.fleet.hive
	return clampf(inverse_lerp(h.start,h.stop,s.Honey.travel(s)),0.,1.)

# The last three lifts expose the two earlier rotors on the same bank.
# Store only their tower indices. Air and torque begin at the handoff.
static func preparing(s) -> bool:
	return active(s) and next(s)==SIZE

static func prepare(s,tower: int,rank: int) -> bool:
	if not preparing(s) or rank not in [0,1]: return false
	var w: Dictionary = s.fleet.wind
	var stops: Array = w.get("stops",[])
	if tower==-1:
		if rank!=stops.size()-1: return false
		stops.pop_back()
		if not stops: w.erase("stops")
		return true
	if count(s)-tower not in [2,4] or rank>stops.size() or tower in stops: return false
	if rank==stops.size(): stops.append(tower)
	else: stops[rank] = tower
	w.stops = stops
	return true

static func finish(s):
	var w: Dictionary = s.fleet.wind
	var path: Array = w.orders.pop_front()
	w.built.append({"path":path,"start":origin(s)})
	w.erase("origin")
	w.erase("high")
	w.drag += .11*ratio(path)
	if w.orders: start(s)
	elif w.has("stops"):
		# Wind and organ share the same input. Hand it over only after
		# the last drum releases and all eighteen ratios are final.
		var stops: Array = w.stops
		w.erase("stops")
		if not s.Organ.route(s,stops[0],0): s.Honey.tune(s)
		elif stops.size()==2: s.Organ.queue(s,stops[1],1)
	else: s.Honey.tune(s)
