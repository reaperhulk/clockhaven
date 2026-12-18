extends RefCounted
const M = preload("res://banner.gd")
const B = preload("res://skybridge.gd")
const Loom = preload("res://banner_loom.gd")
const SIZE := B.LINKS*3
const ACCENTS := [1,3,5]
const COST := 400000000
const VOICES := ["Melody","Answer","Chorus"]

static func open(s) -> bool:
	return M.count(s)==M.SIZE

static func count(s) -> int:
	return s.fleet.songlines.parts.size() if s.fleet.has("songlines") else 0

static func active(s) -> bool:
	return s.fleet.has("songlines") and not s.fleet.songlines.live.is_empty()

# A repeat uses the original street's drive without reopening progression.
static func current(s) -> int:
	return s.fleet.songlines.live.get("repeat",count(s)) if active(s) else count(s)

static func record(s,n: int) -> Dictionary:
	return s.fleet.songlines.live if n==current(s) else s.fleet.songlines.parts[n]

static func reward(s) -> int:
	return s.fleet.songlines.trade if s.fleet.has("songlines") else 0

static func reverse(n: int) -> bool:
	return n%3==1

static func column(n: int,beat: int) -> int:
	return 6-beat if reverse(n) else beat

static func can_queue(s) -> bool:
	return active(s) and current(s)%3<2 and s.fleet.songlines.queue.is_empty()

static func editing(s) -> int:
	return count(s)+int(active(s))

static func gold(s,i: int,k: int,row: int) -> bool:
	return (s.fleet.banner.rows[i*4+row]&(1<<k))!=0

static func wanted(n: int,k: int) -> bool:
	return n%3==0 or (n%3==2 and k%2==0)

# Notes are stored in physical left-to-right order, even on a return pass.
static func part(s,n: int) -> Array:
	return record(s,n).notes

static func value(s,n: int,k: int,row: int) -> int:
	var score := 5+int(gold(s,n/3,k,row)==wanted(n,k))*6
	for prior in range(n-n%3,n):
		if part(s,prior)[k]!=row: score += 4
	return score

static func valid(notes: Array) -> bool:
	if notes.size()!=7: return false
	for k in 7:
		if typeof(notes[k])!=TYPE_INT or notes[k] not in range(4): return false
		if k and absi(notes[k]-notes[k-1])>1: return false
	return true

static func step_bonus(row: int,previous: int) -> int:
	return 2 if previous>=0 and row!=previous else 0

static func score(s,n: int,notes: Array) -> int:
	var total := 0
	for k in 7:
		total += value(s,n,k,notes[k])
		if k: total += step_bonus(notes[k],notes[k-1])
	return total

# Each street has one low bell bank. A heavier hammer rewards sustained
# bass notes and reflects its extra force back through the fitted drum.
static func low(s,n: int) -> bool:
	return record(s,n).get("bass",false)

static func bass_free(s,n: int) -> bool:
	for prior in range(n-n%3,n):
		if low(s,prior): return false
	return true

# The cloth and the first two voices are fixed. Keep only the best
# prefix ending on each pitch. Bass dominates treble for score whenever
# that register is still free. All three hand strikes are attainable.
static func ceiling(s,n: int) -> int:
	var deep := bass_free(s,n)
	var last := PackedInt32Array()
	for k in 7:
		var next := PackedInt32Array()
		for row in 4:
			var best := 18 if deep and k==0 else 0
			for prev in last.size():
				if absi(row-prev)>1: continue
				var bonus := 6 if deep and row==prev else step_bonus(row,prev)
				best = maxi(best,last[prev]+bonus)
			next.append(best+value(s,n,k,row))
		last = next
	var total := 0
	for result in last: total = maxi(total,result)
	return total+12*ACCENTS.size()

static func program(s,n: int,notes: Array,bass: bool) -> Dictionary:
	var belt: Dictionary = s.fleet.skybridge.journeys[n/3*2+1]
	var rises := 0
	for k in range(1,7): rises += absi(notes[k]-notes[k-1])
	var extra := 18+6*(6-rises) if bass else 0
	return {"notes":notes.duplicate(),"bonus":score(s,n,notes)+extra,"bass":bass,
		"rate":belt.rate,"run":B.run(belt.drums),"accents":0,
		"force":3.1+.27*rises+.38*(n%3)+(5. if bass else 0.)}

static func forecast(s,job: Dictionary) -> Vector3:
	# Queued hammers replace the current load at the handoff.
	var extra: float = job.rate*job.force-load_at(s)
	var gear: int = s.Honey.best_gear(s,extra) if s.Honey.shifting(s) and s.couplings[4] else s.Honey.gear(s)
	var f: Vector3 = s.Honey.forecast(s,gear,extra)
	var speed: float = f.z*TAU/60.*job.rate
	return Vector3(f.x,f.y,job.run/speed if speed>.001 and s.couplings[4] else INF)

static func send(s,notes: Array,bass := false,revise := -1) -> bool:
	if revise!=-1 and (count(s)!=SIZE or active(s) or revise not in range(2,SIZE,3)): return false
	var n := editing(s) if revise==-1 else revise
	if not open(s) or n>=SIZE or not valid(notes) or s.brass<COST: return false
	if active(s):
		if not can_queue(s): return false
	elif s.Post.busy(s): return false
	if bass and not bass_free(s,n): return false
	var job := program(s,n,notes,bass)
	if revise!=-1: job.repeat = revise
	if not s.fleet.has("songlines"): s.fleet.songlines = {"live":{},"queue":{},"parts":[],"trade":0}
	var data: Dictionary = s.fleet.songlines
	s.brass -= COST
	if active(s): data.queue = job
	else:
		job.start = s.Honey.travel(s)
		data.live = job
		s.Honey.tune(s)
	return true

static func cancel(s) -> bool:
	if not active(s) or s.fleet.songlines.queue.is_empty(): return false
	s.fleet.songlines.queue = {}
	s.brass += COST
	return true

static func load_at(s) -> float:
	if not active(s): return 0.
	var j: Dictionary = s.fleet.songlines.live
	return j.rate*j.force

static func distance(s) -> float:
	if not active(s): return 0.
	var j: Dictionary = s.fleet.songlines.live
	return clampf((s.Honey.travel(s)-j.start)*j.rate,0.,j.run)

static func note_x(k: int) -> float:
	return Loom.EDGE+Loom.WIDTH*(k+.5)

# Read the shuttle's horizontal coordinate along the actual external tangent.
static func x(s) -> float:
	var n := current(s)
	var drums: Vector2i = s.fleet.skybridge.journeys[n/3*2+1].drums
	var offset: float = B.RADII[drums.x]*(B.RADII[drums.x]-B.RADII[drums.y])/B.SPAN
	var j: Dictionary = s.fleet.songlines.live
	return offset+(j.run-distance(s) if reverse(n) else distance(s))*j.run/B.SPAN

static func strikes(s) -> int:
	if not active(s): return count(s)*7
	var p := x(s)
	var n := current(s)
	var total := n*7
	var back := reverse(n)
	for k in 7: total += int(p<=note_x(k) if back else p>=note_x(k))
	return total

# The three bass bells are played by hand on the final pass. Their
# timing window is measured on the belt, so it follows the governor.
static func ready(s,k: int) -> bool:
	if not active(s) or current(s)%3!=2 or k not in ACCENTS: return false
	if s.fleet.songlines.live.accents&(1<<k): return false
	return s.Honey.rpm(s)>.001 and absf(x(s)-note_x(k))<=1.

static func accent(s,k: int) -> bool:
	if not ready(s,k): return false
	s.fleet.songlines.live.accents |= 1<<k
	s.fleet.songlines.live.bonus += 12
	return true

static func limit(s) -> float:
	if not active(s): return INF
	var j: Dictionary = s.fleet.songlines.live
	var h: Dictionary = s.fleet.hive
	return h.anchor+(j.start+j.run/j.rate-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var data: Dictionary = s.fleet.songlines
	var j: Dictionary = data.live
	if j.has("repeat"):
		var old: int = data.parts[j.repeat].bonus
		data.last_take = {"voice":j.repeat,"score":j.bonus,"gain":maxi(0,j.bonus-old)}
		if j.bonus>old:
			data.trade += j.bonus-old
			data.parts[j.repeat] = j
	else:
		data.trade += j.bonus
		data.parts.append(j)
	data.live = data.queue
	data.queue = {}
	if active(s): data.live.start = j.start+j.run/j.rate
	s.Honey.tune(s)
