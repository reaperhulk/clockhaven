extends RefCounted
## Three double-acting pumps on the same line, staggered by a third turn.
## Each valve connects one cylinder. Check valves deliver both strokes.
const RADIUS := .86
const ROD := 2.68
const NAMES := ["Poppy","Lily","Iris"]
const HEAD := [
	[2.,5.,3.,7.,4.,9.],
	[3.,2.,6.,4.,8.,6.],
	[4.,3.,4.,6.,5.,6.]]
const NEED := [
	[12,22,27,34,37,42],
	[16,24,26,33,41,44],
	[18,19,31,30,36,50]]

static func open(s) -> bool:
	return s.Rose.mounts(s).size()==6

static func init(s):
	if s.fleet.has("water"): return
	s.fleet.water = {"beds":[0,0,0],"flow":[0.,0.,0.],"dest":[-1,-1,-1],"bores":[1,1,1],"vented":0,"reserve":0,"base":s.shafts[4],"stop":-1.}

static func total(s) -> int:
	if not s.fleet.has("water"): return 0
	var a: Array = s.fleet.water.beds
	return a[0]+a[1]+a[2]

static func height(t: float) -> float:
	var x := RADIUS*sin(t)
	return sqrt(ROD*ROD-x*x)+RADIUS*cos(t)

# Normalized cumulative travel, in full revolutions of one cylinder.
static func volume(t: float) -> float:
	var laps := floorf(t/TAU)
	var a := t-laps*TAU
	var down := (ROD+RADIUS-height(a))/(4.*RADIUS)
	return laps+(down if a<PI else 1.-down)

static func phase(at: float,i: int) -> float:
	return at+i*TAU/3

static func level(w: Dictionary,j: int,at: float) -> float:
	var wet: float = w.flow[j]
	for i in 3:
		if w.dest[i]==j:
			wet += w.bores[i]*(volume(phase(at,i))-volume(phase(w.base,i)))
	return wet

static func cost(s,i: int) -> float:
	if not s.fleet.has("water"): return 0.
	var w: Dictionary = s.fleet.water
	var j: int = w.dest[i]
	return line_cost(s,w,i,j,w.bores[i])

static func line_cost(s,w: Dictionary,i: int,j: int,n: int) -> float:
	if j<0: return 0.
	var pressure: float = HEAD[j][w.beds[j]]
	if w.vented & (1<<j): pressure *= .46
	return pressure*n*(.75 if s.fleet.mounts[3+i] else 1.)

static func load_at(s) -> float:
	if not s.fleet.has("water"): return 0.
	return cost(s,0)+cost(s,1)+cost(s,2)

static func limit(s) -> float:
	if not s.fleet.has("water") or s.fleet.water.stop<0.: return INF
	return s.fleet.water.stop

static func settle(s):
	var w: Dictionary = s.fleet.water
	for j in 3: w.flow[j] = level(w,j,s.shafts[4])
	w.base = s.shafts[4]

# Recompute only when a hose, valve or bed changes. Limit the shared
# integrator at the first opening flower, including simultaneous events.
static func plan(w: Dictionary):
	w.stop = -1.
	for j in 3:
		if j not in w.dest: continue
		var need: float = NEED[j][w.beds[j]]
		var lo: float = w.base
		var hi: float = lo+(need-w.flow[j]+1.)*TAU
		for k in 48:
			var mid := (lo+hi)*.5
			if level(w,j,mid)<need: lo = mid
			else: hi = mid
		if w.stop<0 or hi<w.stop: w.stop = hi

static func finish(s):
	if s.shafts[4]<limit(s)-1e-8: return
	settle(s)
	unfurl(s)

static func unfurl(s):
	var w: Dictionary = s.fleet.water
	for j in 3:
		if w.beds[j]==6 or w.flow[j]<NEED[j][w.beds[j]]-1e-7: continue
		w.vented &= ~(1<<j)
		w.reserve |= 1<<(j*6+w.beds[j])
		w.beds[j] += 1
		w.flow[j] = 0.
		for i in 3:
			if w.dest[i]!=j: continue
			restore_bore(w,i)
			if w.beds[j]==6 or not s.fleet.mounts[i]: w.dest[i] = -1
	plan(w)

static func route(s,i: int,j: int,bores: int) -> bool:
	if not open(s) or i not in range(3) or j not in range(-1,3) or bores not in range(1,4): return false
	init(s)
	var w: Dictionary = s.fleet.water
	if j>=0 and w.beds[j]>=6: return false
	if w.dest[i]==j and w.bores[i]==bores and not temporary(w,i): return false
	settle(s)
	restore_bore(w,i)
	w.dest[i] = j
	w.bores[i] = bores
	plan(w)
	s.North.govern(s)
	return true

# The return cup catches 45% of a bloom's water. A full receiver
# vents any excess, and a cup can never refill itself.
static func captured(s,id: int) -> float:
	if id not in range(18) or not s.fleet.has("water") or not (s.fleet.water.reserve & (1<<id)): return 0.
	return NEED[id/6][id%6]*.45

static func room(s,j: int) -> float:
	var w: Dictionary = s.fleet.water
	if w.beds[j]>=6: return 0.
	return maxf(0.,NEED[j][w.beds[j]]-level(w,j,s.shafts[4]))

# A branch on the return pipe can fill the current bud in each of
# the other two beds. Neither path feeds the source or the next bud.
static func overflow(s,id: int,j: int) -> float:
	var amount := captured(s,id)
	if not amount or j not in range(3) or j==id/6 or not room(s,j): return 0.
	return minf(maxf(0.,amount-room(s,j)),room(s,3-j-id/6))

static func transfer(s,id: int,j: int,split := false) -> bool:
	var amount := captured(s,id)
	if not amount or j not in range(3) or id/6==j or s.fleet.water.beds[j]==6: return false
	var rest := overflow(s,id,j) if split else 0.
	if split and rest<=0.: return false
	settle(s)
	s.fleet.water.flow[j] += minf(amount,room(s,j))
	if split: s.fleet.water.flow[3-j-id/6] += rest
	s.fleet.water.reserve &= ~(1<<id)
	unfurl(s)
	s.North.govern(s)
	return true

# Bleed the trapped air once the inlet is submerged. The next bud
# closes its own vent. Neither action creates water or advances the rod.
static func can_bleed(s,j: int) -> bool:
	if not s.fleet.has("water") or j not in range(3): return false
	var w: Dictionary = s.fleet.water
	if w.beds[j]>=6 or w.vented & (1<<j): return false
	return level(w,j,s.shafts[4])>=.25*NEED[j][w.beds[j]]

static func bleed(s,j: int,n: int) -> bool:
	if not can_bleed(s,j) or s.fleet.water.beds[j]!=n: return false
	s.fleet.water.vented |= 1<<j
	s.North.govern(s)
	return true

# A latch on the pump opens extra cylinders for this bud only.
static func temporary(w: Dictionary,i: int) -> int:
	return w.backup[i] if w.has("backup") else 0

static func normal_bore(w: Dictionary,i: int) -> int:
	var original := temporary(w,i)
	return original if original else w.bores[i]

static func restore_bore(w: Dictionary,i: int):
	if not temporary(w,i): return
	w.bores[i] = w.backup[i]
	w.backup[i] = 0
	if w.backup==[0,0,0]: w.erase("backup")

static func latch(s,i: int,n: int,bed: int,bud: int) -> bool:
	if not s.fleet.has("water") or i not in range(3) or bed not in range(3): return false
	var w: Dictionary = s.fleet.water
	if w.dest[i]!=bed or w.beds[bed]!=bud or not (w.vented & (1<<bed)): return false
	var prior := normal_bore(w,i)
	if n<prior or n>3 or n==w.bores[i]: return false
	if n>prior and not improves(s,i,n): return false
	if not route(s,i,bed,n): return false
	if n!=prior:
		if not w.has("backup"): w.backup = [0,0,0]
		w.backup[i] = prior
	return true

# Return projected drive load, capacity, and combined water per minute.
static func preview(s,i: int,n: int) -> Vector3:
	if not s.couplings[4] or not s.fleet.has("water"): return Vector3.ZERO
	var w: Dictionary = s.fleet.water
	if w.dest[i]<0: return Vector3.ZERO
	var extra: int = n-w.bores[i]
	var cylinders := extra
	for k in 3:
		if w.dest[k]>=0: cylinders += w.bores[k]
	var load: float = s.North.cam_load(s)+cost(s,i)*extra/w.bores[i]
	var slot: int = s.North.governor_slot(s,load) if s.governor else s.couplings[4]
	var f: Vector2 = s.North.forecast(s,slot,load)
	return Vector3(load,f.x,cylinders*f.y)

# Recheck the displayed setting on release. A different bed may have
# opened and changed the pressure while the player was holding the latch.
static func improves(s,i: int,n: int) -> bool:
	return preview(s,i,n).z>1.05*preview(s,i,s.fleet.water.bores[i]).z

# The steady speed curve for each clutch is linear until stall. Sample
# each available clutch once per draw, then compare all bore combinations.
static func rpm(free: Vector2,load: float) -> float:
	return free.y*(1.-load/free.x) if free.x>load else 0.

static func suggest(s) -> Vector3:
	if not s.couplings[4] or total(s)<3 or total(s)>=18: return Vector3.ZERO
	var w: Dictionary = s.fleet.water
	var choice := Vector3.ZERO
	var best := -1.
	var cylinders := 0
	var load := 0.
	var current := Vector2.ZERO
	var other := Vector2.ZERO
	for i in 3:
		var bed: int = w.dest[i]
		if bed<0 or not (w.vented & (1<<bed)) or w.bores[i]==3: continue
		if level(w,bed,s.shafts[4])<.5*NEED[bed][w.beds[bed]]: continue
		if best<0.:
			for k in 3:
				if w.dest[k]>=0: cylinders += w.bores[k]
			load = s.North.cam_load(s)
			var slot: int = s.couplings[4]
			current = s.North.forecast(s,slot,0.)
			if s.governor and s.north[5-slot]==3:
				other = s.North.forecast(s,3-slot,0.)
			best = cylinders*maxf(rpm(current,load),rpm(other,load))*1.05
		for n in range(w.bores[i]+1,4):
			var extra: int = n-w.bores[i]
			var next: float = load+cost(s,i)*extra/w.bores[i]
			var rate := (cylinders+extra)*maxf(rpm(current,next),rpm(other,next))
			if rate<=best: continue
			choice = Vector3(i,n,rate)
			best = rate
	return choice

# Auto keeps the hose attached for the next flower. A final bud needs
# no successor, so its dial can supply torque for the closing strokes.
static func power_dial(s) -> int:
	if not s.fleet.has("water") or total(s)>=18: return -1
	var w: Dictionary = s.fleet.water
	for i in 3:
		var j: int = w.dest[i]
		if s.fleet.mounts[i] and j>=0 and w.beds[j]==5: return i
	return -1

# Project a spare pump joining another line. The new load slows every
# cylinder on the shaft, so compare total delivery at the governed speed.
static func tandem(s,i: int,j: int) -> Vector3:
	if not s.couplings[4] or not s.fleet.has("water"): return Vector3.ZERO
	var w: Dictionary = s.fleet.water
	if i not in range(3) or j not in range(3) or w.dest[i]>=0 or j not in w.dest or w.beds[j]>=6: return Vector3.ZERO
	var load: float = s.North.cam_load(s)+line_cost(s,w,i,j,w.bores[i])
	var cylinders := 0
	for k in 3:
		if w.dest[k]>=0: cylinders += w.bores[k]
	var slot: int = s.North.governor_slot(s,load) if s.governor else s.couplings[4]
	var f: Vector2 = s.North.forecast(s,slot,load)
	return Vector3(load,f.x,(cylinders+w.bores[i])*f.y)

static func spare(s) -> Vector2i:
	if total(s) not in range(15,18) or not s.couplings[4]: return Vector2i(-1,-1)
	var w: Dictionary = s.fleet.water
	var choice := Vector2i(-1,-1)
	var best := 0.
	for i in 3:
		if w.dest[i]>=0 or w.beds[i]<6: continue
		for j in 3:
			if w.beds[j]>=6 or j not in w.dest or room(s,j)<5.: continue
			var k: int = w.dest.find(j)
			var now := preview(s,k,w.bores[k]).z
			var gain := tandem(s,i,j).z-now
			if gain>maxf(best,now*.05):
				choice = Vector2i(i,j)
				best = gain
	return choice

# A single unfinished bed cannot split its overflow. Keep the return
# in the cup until the next bud if the pumps can finish this one.
static func save_cup(s,id: int,j: int) -> bool:
	var amount := captured(s,id)
	if not amount or j not in range(3) or j==id/6: return false
	var w: Dictionary = s.fleet.water
	if w.beds[j]>=5 or w.beds.count(6)!=2 or j not in w.dest: return false
	return room(s,j)<amount*.75 and s.North.forecast(s,s.couplings[4]).y>0.
