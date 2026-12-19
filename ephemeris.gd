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

static func start(s,mask: int,stroke: int) -> bool:
	if not open(s) or active(s) or s.Honey.pending(s) or count(s)>=SKY.size(): return false
	if mask not in range(1,8) or stroke not in STEPS: return false
	init(s)
	for j in 3:
		if mask&(1<<j) and not gap(s,j): return false
	var a: Dictionary = s.fleet.atlas
	a.mask = mask
	a.manual = 0
	a.waiting = 0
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
	if a.phase==a.goal:
		a.chart += 1
		if a.chart<SKY.size():
			for j in 3: a.goal[j] = (a.phase[j]+SKY[a.chart][j])%PERIOD[j]
