extends RefCounted
# A common 12:48 reduction feeds three stacked gear pairs. One stroke
# unit is one turn of the 12-tooth driver before that reduction.
const TEETH := [24,20,12]
const PERIOD := [6,8,16]
const LOAD := [34.,62.,132.]
const STEPS := [1,2,4,8]
# Relative sector advances. Every chart begins at the last alignment.
const SKY := [[1,0,0],[0,2,0],[2,2,0],[1,3,0],[0,0,4],[2,4,6],
	[3,1,5],[2,6,8],[5,4,10],[3,7,9],[4,2,12],[1,6,7],
	[5,7,15],[2,5,11],[4,3,14],[1,7,13],[3,5,6],[4,1,11],
	[5,3,12],[2,7,14],[4,6,13],[5,2,9],[3,6,15],[5,7,11]]

static func open(s) -> bool:
	return s.Honey.lit(s)==12

static func init(s):
	if not s.fleet.has("atlas"):
		s.fleet.atlas = {"chart":0,"phase":[0,0,0],"goal":SKY[0].duplicate(),
			"mask":0,"brakes":0,"remaining":0,"stroke":0,"strokes":0,"turns":0}

static func count(s) -> int:
	return s.fleet.atlas.chart if s.fleet.has("atlas") else 0

static func active(s) -> bool:
	return s.fleet.has("atlas") and s.fleet.atlas.mask!=0

static func keys(s) -> int:
	return int(count(s)>=3)+int(count(s)>=12)+int(count(s)==24)

static func spares(s) -> int:
	var k := keys(s)
	for j in 3: k -= (s.fleet.atlas.brakes>>j)&1
	return k

static func brake(s,j: int) -> bool:
	if not open(s) or active(s) or j not in range(3) or keys(s)==0: return false
	var a: Dictionary = s.fleet.atlas
	if not (a.brakes & (1<<j)) and spares(s)==0: return false
	a.brakes ^= 1<<j
	return true

static func gap(s,j: int) -> int:
	var a: Dictionary = s.fleet.atlas
	return posmod(a.goal[j]-a.phase[j],PERIOD[j])

static func effort(s,mask: int) -> float:
	if not mask: return 0.
	var load := 1.5
	for j in 3:
		if mask&(1<<j): load += LOAD[j]/PERIOD[j]
	return load*(1.-.22*spares(s))

static func motion(s) -> float:
	if not active(s): return 0.
	return (s.Honey.travel(s)-s.fleet.hive.start)/TAU

static func angle(s,j: int) -> float:
	var a: Dictionary = s.fleet.atlas
	var ticks: float = a.phase[j]+(motion(s) if a.mask&(1<<j) else 0.)
	return ticks*TAU/PERIOD[j]

static func distance(s,j: int,stroke: int) -> int:
	return mini(gap(s,j),stroke) if s.fleet.atlas.brakes&(1<<j) else stroke

static func window(s,j: int) -> bool:
	if not active(s) or j not in range(3): return false
	var a: Dictionary = s.fleet.atlas
	if not (a.mask&(1<<j)) or (a.brakes|a.manual)&(1<<j): return false
	var left := gap(s,j)
	var ahead := left-motion(s)
	return left<a.remaining and ahead>1e-6 and ahead<=1.35

static func catch_moon(s,j: int) -> bool:
	if not window(s,j): return false
	var a: Dictionary = s.fleet.atlas
	a.manual |= 1<<j
	a.step = mini(a.step,gap(s,j))
	s.fleet.hive.stop = s.fleet.hive.start+TAU*a.step
	return true

# An idle arm can join the tail of a stroke when another arm is
# committed to the entire stroke. Its clutch closes on a shaft turn.
static func can_join(s,j: int,mask: int,remaining: int) -> bool:
	if count(s)<5 or j not in range(3) or mask&(1<<j): return false
	var left := gap(s,j)
	if not left or left>=remaining: return false
	for k in 3:
		if mask&(1<<k) and gap(s,k)>=remaining: return true
	return false

static func join_in(s,j: int) -> float:
	if not active(s): return -1.
	var a: Dictionary = s.fleet.atlas
	if not can_join(s,j,a.mask,a.remaining): return -1.
	return a.remaining-gap(s,j)-motion(s)

static func queue(s,j: int) -> bool:
	if join_in(s,j)<=1e-6: return false
	var a: Dictionary = s.fleet.atlas
	a.waiting = a.get("waiting",0)^(1<<j)
	# Preserve the current reference angle when adding or cancelling
	# a future stop. Re-anchoring here would rewind the moving arms.
	next_stop(s)
	return true

static func next_stop(s):
	var a: Dictionary = s.fleet.atlas
	var h: Dictionary = s.fleet.hive
	a.step = a.remaining
	for j in 3:
		if a.mask&(1<<j) and (a.brakes|a.manual)&(1<<j): a.step = mini(gap(s,j),a.step)
		if a.get("waiting",0)&(1<<j): a.step = mini(a.remaining-gap(s,j),a.step)
	h.stop = h.start+TAU*a.step

static func plan(s):
	var h: Dictionary = s.fleet.hive
	h.anchor = s.shafts[4]
	h.start = h.travel
	next_stop(s)
	s.Honey.tune(s)

# Offer only stops that keep every selected moon short of or on its
# target. After chart five, an unbraked shorter arm can engage late.
static func reachable(s,mask: int,stroke: int) -> bool:
	if count(s)>=5: return true
	for j in 3:
		if mask & (1<<j) and not (s.fleet.atlas.brakes & (1<<j)) and gap(s,j)<stroke: return false
	return true

# On an orbit pull the lead moon must run for the entire stroke.
# A tapped shorter arm can coast first, then engage on a whole turn.
static func late_mask(s,mask: int,stroke: int) -> int:
	var late := 0
	for j in 3:
		var bit := 1<<j
		if mask & bit and not (s.fleet.atlas.brakes & bit) and can_join(s,j,mask ^ bit,stroke):
			late |= bit
	return late

# Only arms that will still be travelling toward this chart's target
# after the current stroke can carry on. A late join ends on its target.
const FOLLOW_AT := 8

static func carry(s) -> Array:
	var left := [0,0,0]
	if not active(s) or count(s)<FOLLOW_AT: return left
	var a: Dictionary = s.fleet.atlas
	for j in 3:
		if a.mask & (1<<j): left[j] = maxi(0,gap(s,j)-a.remaining)
	return left

static func schedule(s,stroke: int) -> bool:
	if not active(s): return false
	var a: Dictionary = s.fleet.atlas
	if stroke==0: return a.erase("follow")
	var left := carry(s)
	if stroke not in STEPS or stroke>left.max(): return false
	var mask := 0
	for j in 3:
		if left[j]>0: mask |= 1<<j
	a.follow = [mask,stroke,left.find(left.max())]
	return true

# Estimate steady-state travel across each clutch change. Return the
# tightest load / capacity pair and total seconds, or INF on a stall.
static func preview(s,engaged: int,late: int,stroke: int,left := []) -> Vector3:
	if not s.couplings[4]: return Vector3(0.,0.,INF)
	# Honey.forecast adds its current load. Replace it for the next stroke.
	var current: float = s.Honey.torque(s) if active(s) else 0.
	var last := -1
	var seconds := 0.
	var result := Vector3(0.,INF,0.)
	for turn in stroke:
		for j in 3:
			var bit := 1<<j
			var distance_left: int = left[j] if left else gap(s,j)
			if late & bit and turn==stroke-distance_left: engaged |= bit
			if s.fleet.atlas.brakes & bit and turn==distance_left: engaged &= ~bit
		if not engaged: break
		if engaged!=last:
			last = engaged
			var load := effort(s,engaged)-current
			var k: int = s.Honey.best_gear(s,load) if s.Honey.shifting(s) else s.Honey.gear(s)
			var f: Vector3 = s.Honey.forecast(s,k,load)
			if f.z<=0.: return Vector3(f.x,f.y,INF)
			if f.y-f.x<result.y-result.x:
				result.x = f.x
				result.y = f.y
			seconds = 60./f.z
		result.z += seconds
	return result

static func next_preview(s,left: Array,stroke: int) -> Vector3:
	var engaged := 0
	var late := 0
	for j in 3:
		if not left[j]: continue
		if left[j]<stroke and not (s.fleet.atlas.brakes & (1<<j)): late |= 1<<j
		else: engaged |= 1<<j
	return preview(s,engaged,late,stroke,left)

static func start(s,mask: int,stroke: int,lead := -1) -> bool:
	if not open(s) or active(s) or s.Honey.pending(s) or count(s)>=SKY.size(): return false
	if mask not in range(1,8) or stroke not in STEPS: return false
	init(s)
	for j in 3:
		if mask&(1<<j) and not gap(s,j): return false
	var a: Dictionary = s.fleet.atlas
	var late := 0
	if lead!=-1:
		if lead not in range(3) or not (mask & (1<<lead)) or gap(s,lead)<stroke: return false
		if not reachable(s,mask,stroke): return false
		late = late_mask(s,mask,stroke)
	a.mask = mask ^ late
	a.manual = 0
	a.waiting = late
	a.stroke = stroke
	a.remaining = stroke
	a.strokes += 1
	plan(s)
	return true

static func finish(s):
	var a: Dictionary = s.fleet.atlas
	a.remaining -= a.step
	a.turns += a.step
	for j in 3:
		if not (a.mask&(1<<j)): continue
		a.phase[j] = (a.phase[j]+a.step)%PERIOD[j]
		if (a.brakes|a.manual)&(1<<j) and not gap(s,j): a.mask &= ~(1<<j)
	for j in 3:
		if a.get("waiting",0)&(1<<j) and gap(s,j)==a.remaining:
			a.mask |= 1<<j
			a.waiting &= ~(1<<j)
	if a.remaining and a.mask:
		plan(s)
		return
	a.mask = 0
	a.remaining = 0
	var follow: Array = a.get("follow",[])
	a.erase("follow")
	if a.phase==a.goal:
		a.chart += 1
		if a.chart<SKY.size():
			for j in 3: a.goal[j] = (a.phase[j]+SKY[a.chart][j])%PERIOD[j]
	elif follow:
		start(s,follow[0],follow[1],follow[2])
