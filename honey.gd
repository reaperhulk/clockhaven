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

static func rpm(s) -> float:
	return s.speed*s.ratio(s.drive)*s.gearing(s.couplings[4])*ratio(gear(s))*60/TAU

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

static func driving(s) -> bool:
	return pending(s)>0 or external_load(s)

static func external_load(s) -> bool:
	return s.Stars.active(s) or s.Ice.active(s) or s.Locks.active(s) or s.Wind.active(s) or s.Organ.active(s) or s.Ballast.active(s) or s.Rain.active(s) or s.Dial.active(s) or s.Weave.active(s) or s.Orchard.active(s) or s.Ember.active(s) or s.Rime.active(s) or s.Helio.active(s) or s.Prism.active(s) or s.Delta.active(s)

static func travel(s) -> float:
	if not s.fleet.has("hive"): return 0.
	var h: Dictionary = s.fleet.hive
	return h.travel+((s.shafts[4]-h.anchor)*ratio(h.gear) if s.Ice.count(s)>0 or driving(s) else 0.)

static func limit(s) -> float:
	if not driving(s): return INF
	var h: Dictionary = s.fleet.hive
	var stop: float = s.fleet.ice.raising.trip if s.Locks.active(s) else h.stop
	if s.Ice.active(s): stop = minf(stop,s.Ice.seam(s))
	if s.Ballast.active(s): stop = minf(stop,s.Ballast.next_port(s))
	if s.Rime.active(s): stop = minf(stop,s.Rime.trip(s))
	if s.Ember.active(s): stop = minf(stop,s.Ember.trip(s))
	if s.Orchard.active(s): stop = minf(stop,s.Orchard.trip(s))
	if s.Wind.active(s): stop = minf(stop,s.Wind.trip(s))
	if s.Delta.active(s): stop = minf(stop,minf(s.Delta.gate_stop(s),s.Delta.screen_stop(s)))
	return h.anchor+(stop-h.travel)/ratio(h.gear)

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
	return .16*s.Ice.count(s)+s.Optics.load_at(s)+s.Sync.load_at(s)+s.Peal.load_at(s)+s.Etch.load_at(s)+s.Road.load_at(s)+s.Weir.load_at(s)+s.Hours.load_at(s)+s.Chorus.load_at(s)+s.Rail.load_at(s)+s.East.load_at(s)+s.Falls.load_at(s)+s.Canopy.load_at(s)+s.Score.load_at(s)+s.Duet.load_at(s)+s.Wire.load_at(s)+s.Post.load_at(s)+s.Line.load_at(s)+s.Skybridge.load_at(s)+s.Lantern.load_at(s)+s.Banner.load_at(s)+s.Song.load_at(s)+s.Parade.load_at(s)+s.Beacons.load_at(s)+s.Cross.load_at(s)+work(s)+s.Wind.drag(s)+s.Delta.idle_load(s)

static func work(s) -> float:
	if s.Ballast.active(s): return s.fleet.ballast.load
	if s.Rain.active(s): return s.Rain.load_at(s)
	if s.Dial.active(s): return s.Dial.load_at(s)
	if s.Weave.active(s): return s.Weave.load_at(s)
	if s.Orchard.active(s): return s.Orchard.load_at(s)
	if s.Ember.active(s): return s.Ember.load_at(s)
	if s.Rime.active(s): return s.Rime.load_at(s)
	if s.Helio.active(s): return s.Helio.load_at(s)
	if s.Prism.active(s): return s.Prism.load_at(s)
	if s.Delta.active(s): return s.Delta.load_at(s)
	if s.Organ.active(s): return s.fleet.organ.load
	if s.Wind.active(s): return s.Wind.work(s)
	if s.Locks.active(s):
		var job: Dictionary = s.fleet.ice.raising
		return s.Locks.torque(s,job.gate,job.path)*(1.-.04*job.hits)*job.get("assist",1.)
	if s.Ice.active(s): return s.Ice.torque(s)
	if s.Stars.active(s): return s.Stars.effort(s,s.fleet.atlas.mask)
	if not pending(s): return 0.
	var h: Dictionary = s.fleet.hive
	return (3.2+current(s).cell*.42+1.8*h.leg)*(1.-.012*stars(s))*(1.-.04*bearings(s))*(.68 if current(s).get("boost",false) else 1.)

static func load_at(s) -> float:
	return torque(s)*ratio(gear(s))

static func forecast(s,k: int,extra := 0.) -> Vector3:
	var r := ratio(k)
	var load: float = (torque(s)+extra)*r+(s.Rounds.LOAD if s.round_stop>0 else 0.)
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
	if external_load(s) or s.Peal.active(s) or s.Etch.active(s) or s.Road.active(s) or s.Weir.active(s) or s.Hours.active(s) or s.Chorus.active(s) or s.Rail.active(s) or s.East.active(s) or s.Falls.active(s) or s.Canopy.active(s) or s.Score.active(s) or s.Duet.active(s) or s.Wire.active(s) or s.Post.active(s) or (s.Line.busy(s) or s.Skybridge.busy(s)) or not open(s) or cell not in range(18) or pending(s)>=2: return false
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
	if s.Ice.count(s): h.travel = travel(s)
	h.orders.append({"cell":cell,"path":path.duplicate()})
	if pending(s)==1:
		h.anchor = s.shafts[4]
		plan(s)
		s.North.govern(s)
	return true

static func finish(s):
	if s.shafts[4]<limit(s)-1e-8: return
	var h: Dictionary = s.fleet.hive
	if s.Ice.active(s) and s.Ice.seam(s)<h.stop:
		s.Ice.split(s,s.Ice.current(s))
		return
	if s.Orchard.active(s) and s.Orchard.trip(s)<h.stop:
		h.travel = s.Orchard.trip(s)
		h.anchor = s.shafts[4]
		s.Orchard.harvest(s)
		return
	if s.Ember.active(s) and s.Ember.trip(s)<h.stop:
		h.travel = s.Ember.trip(s)
		h.anchor = s.shafts[4]
		s.Ember.run_valve(s)
		return
	if s.Rime.active(s) and s.Rime.trip(s)<h.stop:
		h.travel = s.Rime.trip(s)
		h.anchor = s.shafts[4]
		s.Rime.rig(s)
		return
	if s.Wind.active(s) and s.Wind.trip(s)<h.stop:
		h.travel = s.Wind.trip(s)
		h.anchor = s.shafts[4]
		s.Wind.check_cam(s)
		return
	if s.Delta.active(s) and s.Delta.gate_stop(s)<h.stop:
		s.Delta.trip(s)
		return
	if s.Delta.active(s) and s.Delta.screen_stop(s)<h.stop:
		s.Delta.collect(s)
		return
	if s.Ballast.active(s) and s.Ballast.next_port(s)<h.stop:
		s.Ballast.meter(s)
		return
	if s.Locks.active(s) and s.fleet.ice.raising.trip<h.stop:
		s.Locks.relieve(s,s.Locks.valve(s))
		return
	h.travel = h.stop
	h.anchor = s.shafts[4]
	if s.Locks.active(s):
		s.Locks.finish(s)
		return
	if s.Ballast.active(s):
		s.Ballast.finish(s)
		return
	if s.Rain.active(s):
		s.Rain.finish(s)
		return
	if s.Dial.active(s):
		s.Dial.finish(s)
		return
	if s.Weave.active(s):
		s.Weave.finish(s)
		return
	if s.Orchard.active(s):
		s.Orchard.finish(s)
		return
	if s.Ember.active(s):
		s.Ember.finish(s)
		return
	if s.Rime.active(s):
		s.Rime.finish(s)
		return
	if s.Helio.active(s):
		s.Helio.finish(s)
		return
	if s.Prism.active(s):
		s.Prism.finish(s)
		return
	if s.Delta.active(s):
		s.Delta.finish(s)
		return
	if s.Organ.active(s):
		s.Organ.finish(s)
		return
	if s.Wind.active(s):
		s.Wind.finish(s)
		return
	if s.Ice.active(s):
		s.Ice.finish(s)
		return
	if s.Stars.active(s):
		s.Stars.finish(s)
		return
	var job := current(s)
	h.leg += 1
	if h.leg>job.path.size():
		if running(s):
			h.orders.pop_back()
			h.leg = 0
			h.index += 1
			if h.index==slots(h.lit):
				h.lit += 1
				h.index = 0
			if running(s): dispatch(s)
			return
		if turns(job.path)<=PAR[job.cell]: h.gold |= 1<<job.cell
		if h.done<18: h.done += 1
		else:
			# Replace a practice run in place to keep repeated attempts bounded.
			if h.gold & (1<<job.cell): h.orders[job.cell] = job
			h.orders.pop_back()
		h.leg = 0
		h.next = h.done
	if pending(s):
		plan(s)
		if running(s) and shifting(s): tune(s)

# The arcade reads the actual flower stops recorded in the honeycomb.
# Only the current flight enters the carriage, even across an offline run.
const MIX := [[1,1,1],[1,3,3],[3,3,2],[2,4,4],[5,3,5],
	[4,6,6],[7,5,4],[5,4,7],[6,5,6],[6,7,5],[7,5,6],[7,5,7]]

static func slots(n: int) -> int:
	return 1 if n==0 else (2 if n<5 else 3)

static func lit(s) -> int:
	return s.fleet.hive.get("lit",0) if count(s)==18 else 0

static func batch(s) -> int:
	return s.fleet.hive.get("batches",[]).size() if count(s)==18 else 0

static func shifting(s) -> bool:
	return lit(s)>0 and s.fleet.hive.get("shift",false)

static func buffer_size(s) -> int:
	return s.fleet.hive.get("buffer",0) if lit(s) else 0

static func bearings(s) -> int:
	return lit(s)-int(shifting(s))-buffer_size(s)

static func running(s) -> bool:
	return batch(s)>lit(s)

static func ready(s) -> bool:
	return count(s)==18 and (not pending(s) or running(s))

static func remaining(n: int,cells: Array) -> Array:
	var left: Array = MIX[n].duplicate()
	for cell in cells:
		for j in 3: left[j] -= NEED[cell][j]
	return left

static func fits(n: int,cells: Array) -> bool:
	if n not in range(MIX.size()) or cells.size()>slots(n): return false
	var mask := 0
	for cell in cells:
		if cell not in range(18) or (mask & (1<<cell)): return false
		mask |= 1<<cell
	var left := remaining(n,cells)
	return left==[0,0,0] if cells.size()==slots(n) else left.min()>=0

# Enumerate unordered sets once per lamp. Flight order remains the player's.
static func recipes(n: int, first := 0, cells := [], mask := 0) -> Array:
	var options := []
	for i in range(first,18):
		var trial := cells+[i]
		if not fits(n,trial): continue
		var next := mask | (1<<i)
		if trial.size()==slots(n): options.append(next)
		else: options.append_array(recipes(n,i+1,trial,next))
	return options

static func remembers(s, donor: int, cell: int) -> bool:
	return donor>=0 and donor<lit(s) and cell in s.fleet.hive.batches[donor]

static func program(s,cells: Array, donor := -1, relay := -1) -> bool:
	var n := batch(s)
	if not ready(s) or n-lit(s)>buffer_size(s) or not fits(n,cells) or cells.size()!=slots(n): return false
	var h: Dictionary = s.fleet.hive
	if donor!=-1 or relay!=-1:
		if relay not in cells or not remembers(s,donor,relay): return false
		if not h.has("relays"): h.relays = {}
		h.relays[n] = [donor,relay]
	if not h.has("batches"):
		h.batches = []
		h.lit = 0
		h.index = 0
	h.batches.append(cells.duplicate())
	if not pending(s): dispatch(s)
	return true

static func dispatch(s):
	var h: Dictionary = s.fleet.hive
	var cell: int = h.batches[h.lit][h.index]
	var flight: Dictionary = h.orders[cell].duplicate(true)
	var link: Array = h.get("relays",{}).get(h.lit,[])
	if link and link[1]==cell and remembers(s,link[0],cell):
		flight.boost = true
		flight.donor = link[0]
		h.relays.erase(h.lit)
	h.orders.append(flight)
	h.anchor = s.shafts[4]
	plan(s)
	tune(s)

static func best_gear(s,extra := 0.) -> int:
	var best := gear(s)
	var speed := forecast(s,best,extra).z
	for k in 3:
		if k==best: continue
		var trial := forecast(s,k,extra).z
		if trial>speed:
			best = k
			speed = trial
	return best

static func tune(s):
	if shifting(s) and s.Ice.count(s) and not driving(s) and not s.Cross.active(s) and not s.Optics.active(s) and not s.Sync.active(s) and not (s.Peal.active(s) or s.Etch.active(s) or s.Road.active(s) or s.Weir.active(s) or s.Hours.active(s) or s.Chorus.active(s) or s.Rail.active(s) or s.East.active(s) or s.Falls.active(s) or s.Canopy.active(s) or s.Score.active(s) or s.Duet.active(s) or s.Wire.active(s) or s.Post.active(s) or (s.Line.busy(s) or s.Skybridge.busy(s))):
		if shift(s,0): return
	if (running(s) or external_load(s) or s.Cross.active(s) or s.Optics.active(s) or s.Sync.active(s) or s.Peal.active(s) or s.Etch.active(s) or s.Road.active(s) or s.Weir.active(s) or s.Hours.active(s) or s.Chorus.active(s) or s.Rail.active(s) or s.East.active(s) or s.Falls.active(s) or s.Canopy.active(s) or s.Score.active(s) or s.Duet.active(s) or s.Wire.active(s) or s.Post.active(s) or (s.Line.busy(s) or s.Skybridge.busy(s))) and shifting(s) and s.couplings[4]:
		if shift(s,best_gear(s)): return
	s.North.govern(s)

static func allocate(s,change: int) -> bool:
	if not lit(s): return false
	var h: Dictionary = s.fleet.hive
	if change==0:
		if not shifting(s) and not bearings(s): return false
		h.shift = not shifting(s)
	elif change==1:
		if buffer_size(s)>=3 or not bearings(s): return false
		h.buffer = buffer_size(s)+1
	elif change==-1:
		if buffer_size(s)<1 or batch(s)-lit(s)>buffer_size(s): return false
		h.buffer = buffer_size(s)-1
	else: return false
	tune(s)
	return true

# The charged lantern hands off once per flight, even across a save.
static func source(s) -> int:
	if not running(s) or lit(s)==0 or current(s).get("boost",false): return -1
	return (current(s).cell+s.fleet.hive.index)%lit(s)

static func assist(s,i: int) -> bool:
	if i<0 or i!=source(s): return false
	current(s).boost = true
	tune(s)
	return true
