extends RefCounted
## One closed haul rope. The car takes the front straight to the east
## terminal, then returns along the rear row. Distances are in world units.
const R := 3.35
const L := 54.4
const LAP := 2.*L+TAU*R
const SIZE := 96
const PRICE := 195000000
const GOODS := ["Timber","Copper","Stone"]
const STOPS := ["Ash","Beech","Cedar","Elm","Fir","Grove","Holly","Ivy"]
const LEAD := 2.8

static func open(s) -> bool:
	return s.Chorus.count(s)==s.Chorus.SIZE

static func count(s) -> int:
	return s.fleet.rail.done if s.fleet.has("rail") else 0

static func reward(s) -> int:
	return s.fleet.rail.reward if s.fleet.has("rail") else 0

static func active(s) -> bool:
	return s.fleet.has("rail") and s.fleet.rail.start>=0.

static func init(s):
	if not s.fleet.has("rail"):
		s.fleet.rail = {"done":0,"reward":0,"laps":0,"start":-1.,"levels":[0,0,0,0,0,0,0,0],
			"car":[],"next":[],"heavy":false,"rig":false,"armed":false}

static func capacity(s) -> int:
	if count(s)<4: return 2
	return 4 if s.fleet.rail.heavy else 3

static func delivery(i: int) -> float:
	return PI*.5*R+L*(.125+.25*(i%4))+LAP*.5*(i/4)+LEAD

static func distance(s) -> float:
	if not active(s): return 0.
	return clampf((s.Honey.travel(s)-s.fleet.rail.start)*s.Rime.ratio(s)*R,0.,LAP)

static func next_level(s,i: int) -> int:
	if not s.fleet.has("rail"): return 0
	var w: Dictionary = s.fleet.rail
	return w.levels[i]+w.car.count(i)+w.next.count(i)

static func material(i: int,level: int) -> int:
	return (i+level*(1+i%2)+level/3+i/3)%3

static func manifest(s) -> Array:
	return s.fleet.rail.next if s.fleet.has("rail") else []

static func can_pack(s,i: int) -> bool:
	if not open(s) or i not in range(8) or next_level(s,i)>=12: return false
	var plan := manifest(s)
	return plan.size()<capacity(s) and plan.count(i)<(2 if count(s)>=48 else 1)

static func pack(s,i: int,good: int) -> bool:
	if not can_pack(s,i) or material(i,next_level(s,i))!=good: return false
	if s.brass<PRICE or s.fleet.has("rail") and s.fleet.rail.armed: return false
	init(s)
	s.fleet.rail.next.append(i)
	s.brass -= PRICE
	return true

# A market can requisition the next material from both workshops once
# their first bearings are on the guide rollers. The car still visits
# stops in cable order, even when the player pulls in reverse.
static func connected(s,i: int) -> bool:
	if i not in range(7) or i%4==3: return false
	var parts := bearings(s)
	return parts[i]>0 and parts[i+1]>0

static func section(s,a: int,b: int) -> Array:
	if a not in range(8) or b not in range(8) or a==b or a/4!=b/4: return []
	if not s.fleet.has("rail") or s.fleet.rail.armed: return []
	var step := 1 if b>a else -1
	var stops := range(a,b+step,step)
	if stops.size()+manifest(s).size()>capacity(s): return []
	var parts := bearings(s)
	for i in stops:
		if not parts[i] or not can_pack(s,i): return []
	return stops

static func book(s,a: int,b: int) -> bool:
	var stops := section(s,a,b)
	var price := stops.size()*PRICE
	if not stops or s.brass<price: return false
	s.brass -= price
	s.fleet.rail.next.append_array(stops)
	return true

# Quote only the upcoming car. Floors already in transit count towards
# the market threshold but their rewards belong to the current trip.
static func earnings(s,car: Array,heavy: bool) -> int:
	var amount := car.size()*(8 if heavy else 12)
	for i in [0,1,2,4,5,6]:
		var left := next_level(s,i)-manifest(s).count(i)
		var right := next_level(s,i+1)-manifest(s).count(i+1)
		if mini(left,right)<12 and left+car.count(i)==12 and right+car.count(i+1)==12:
			amount += 12
	return amount

static func lesson(s) -> Array:
	var n := count(s)
	if n==SIZE:
		if active(s): return ["Last car returning","Sunburst opens when it docks"]
		return ["Open Sunburst   [V]","All eight stations restored"]
	if active(s) and s.Honey.rpm(s)<.01: return ["Engage Reduction","Restore cable motion"]
	var armed: bool = active(s) and s.fleet.rail.armed
	var plan := manifest(s)
	if not armed and plan and (not active(s) or n>=24) and plan.size()==capacity(s):
		return ["Pull left pulley to right","Queue departure" if active(s) else "Dispatch the car"]
	for i in 8:
		if available(s,i):
			return ["Pull the gold gear at %s"%STOPS[i],"Fit its teal roller to reduce drag"]
	if armed: return ["Next departure armed","Undo to edit the waiting car"]
	for i in 7:
		if section(s,i,i+1):
			return ["Drag %s to %s"%[STOPS[i],STOPS[i+1]],"Book both floors for 390M brass"]
	for i in 8:
		if can_pack(s,i):
			return ["Drag %s to %s"%[GOODS[material(i,next_level(s,i))],STOPS[i]],"195M per floor   •   %d slots free"%(capacity(s)-plan.size())]
	if active(s) and n<24: return ["Car in transit","At 24 floors, queue departures"]
	if plan: return ["Pull left pulley to right","Queue departure" if active(s) else "Dispatch the car"]
	return ["Finishing deliveries","Wait for the car to dock"]

static func undo(s) -> bool:
	if not s.fleet.has("rail"): return false
	var w: Dictionary = s.fleet.rail
	if w.armed: w.armed = false
	elif w.next:
		w.next.pop_back()
		s.brass += PRICE
	else: return false
	return true

static func change(s) -> bool:
	if count(s)<4 or count(s)==SIZE or s.fleet.rail.armed or manifest(s).size()>3: return false
	s.fleet.rail.heavy = not s.fleet.rail.heavy
	return true

static func load_for(s,car: Array,heavy: bool,queued: bool) -> float:
	var base := (2.7 if heavy else 1.25)*(1.-SAVING*fitted(s))
	var seen := []
	for i in car:
		var level: int = seen.count(i)
		if s.fleet.has("rail"):
			level += s.fleet.rail.levels[i]
			if queued: level += s.fleet.rail.car.count(i)
		base += .66+.36*material(i,level)
		seen.append(i)
	return base*s.Rime.ratio(s)

static func load_at(s) -> float:
	if not active(s): return 0.
	var w: Dictionary = s.fleet.rail
	if s.Mosaic.ready(s): return s.Mosaic.running_weight(s)*s.Rime.ratio(s)
	return load_for(s,w.car,w.rig,false)

static func leave(s):
	var w: Dictionary = s.fleet.rail
	w.start = s.Honey.travel(s)
	w.rig = w.heavy
	w.car = w.next
	w.loaded = w.car.size()
	w.car.sort()
	w.next = []
	w.armed = false

static func dispatch(s) -> bool:
	if not open(s) or not manifest(s) or s.Honey.pending(s) or s.Peal.active(s) or s.Chorus.active(s): return false
	if active(s):
		if count(s)<24 or s.fleet.rail.armed: return false
		s.fleet.rail.armed = true
	else:
		leave(s)
		s.Honey.tune(s)
	return true

static func limit(s) -> float:
	if not active(s): return INF
	var w: Dictionary = s.fleet.rail
	var h: Dictionary = s.fleet.hive
	var meters := delivery(w.car[0]) if w.car else LAP
	var trip: int = s.Mosaic.next_trip(s)
	if trip>=0: meters = s.Mosaic.clear_at(trip)
	var stop: float = w.start+meters/(s.Rime.ratio(s)*R)
	return h.anchor+(stop-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var w: Dictionary = s.fleet.rail
	var trip: int = s.Mosaic.next_trip(s)
	if trip>=0:
		var m: Dictionary = s.fleet.mosaic
		m.released = int(m.get("released",0)) | (1<<trip)
	elif w.car:
		var i: int = w.car[0]
		while w.car and w.car[0]==i:
			w.car.pop_front()
			w.levels[i] += 1
			w.done += 1
			w.reward += 8 if w.rig else 12
			if w.levels[i]==12:
				for other in [i-1,i+1]:
					if other in range(8) and i/4==other/4 and w.levels[other]==12:
						w.reward += 12
	else:
		w.laps += 1
		w.start = -1.
		if w.armed: leave(s)
		elif s.Mosaic.ready(s): s.Mosaic.finish(s)
	s.Honey.tune(s)

# Both runs of the rope touch each guide at the inside face of the links.
const SAVING := .015
const GUIDE_RADIUS := R-.08
const EMPTY := [0,0,0,0,0,0,0,0]
const FULL := [6,6,6,6,6,6,6,6]

static func lane(i: int) -> int:
	return i if i<4 else 7-i

static func bearings(s) -> Array:
	if s.Mosaic.ready(s): return FULL
	return s.fleet.rail.get("bearings",EMPTY) if s.fleet.has("rail") else EMPTY

static func fitted(s) -> int:
	var total := 0
	for n in bearings(s): total += n
	return total

static func available(s,i: int) -> bool:
	if i not in range(8) or not s.fleet.has("rail") or s.Mosaic.ready(s): return false
	# Neighbouring workshops alternate so each shipment yields parts.
	return s.fleet.rail.levels[i]>=2*bearings(s)[i]+1+i%2

static func fit(s,i: int,target: int) -> bool:
	if not available(s,i) or lane(i)!=target: return false
	var w: Dictionary = s.fleet.rail
	if not w.has("bearings"): w.bearings = EMPTY.duplicate()
	w.bearings[i] += 1
	if active(s): s.Honey.tune(s)
	return true
