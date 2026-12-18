extends RefCounted
## The five full avenues and three shorter runs along the northern edge.
const B = preload("res://skybridge.gd")
const START := [0,5,10,15,20,25,28,31,33]
const ROWS := 8
const COST := 500000000

static func open(s) -> bool:
	return s.Song.count(s)==s.Song.SIZE

static func count(s) -> int:
	return s.fleet.procession.done if s.fleet.has("procession") else 0

static func reward(s) -> int:
	return s.fleet.procession.trade if s.fleet.has("procession") else 0

static func running(s) -> int:
	return s.fleet.procession.running if s.fleet.has("procession") else 0

static func active(s) -> bool:
	return running(s)>0

static func length_of(row: int) -> int:
	return START[row+1]-START[row]

static func track(s,row: int) -> Dictionary:
	if not s.fleet.has("procession"): return {}
	return s.fleet.procession.tracks[row]

static func street(row: int,n: int,back: bool) -> int:
	return START[row+1]-1-n if back else START[row]+n

static func next(s,row: int) -> int:
	var t := track(s,row)
	return t.get("done",0)+int(t.has("live"))

static func ready(s,row: int) -> bool:
	var t := track(s,row)
	return next(s,row)<length_of(row) and not t.has("queue") and (t.has("live") or running(s)<3)

static func job(s,i: int,queued: bool,back: bool) -> Dictionary:
	var belt: Dictionary = s.fleet.skybridge.journeys[i*2+1]
	var force := 3.25
	var bass := false
	for k in 3:
		if s.Song.low(s,i*3+k): bass = true
	if bass: force += 1.3
	var pitch: int = s.Song.part(s,i*3+2)[0 if back else 6]
	return {"id":i,"run":B.run(belt.drums),"rate":belt.rate,"load":force*belt.rate,
		"bonus":65+5*(3-pitch)+int(bass)*25+int(queued)*30}

static func send(s,row: int,back: bool) -> bool:
	if row not in range(ROWS) or not open(s) or not ready(s,row) or s.brass<COST: return false
	if not active(s) and s.Post.busy(s): return false
	if not s.fleet.has("procession"):
		s.fleet.procession = {"done":0,"trade":0,"running":0,"tracks":[]}
		for i in ROWS: s.fleet.procession.tracks.append({})
	var t := track(s,row)
	if t.has("back") and t.back!=back: return false
	t.back = back
	var j := job(s,street(row,next(s,row),back),t.has("live"),back)
	s.brass -= COST
	if t.has("live"):
		t.queue = j
	else:
		j.start = s.Honey.travel(s)
		t.live = j
		s.fleet.procession.running += 1
		s.Honey.tune(s)
	return true

static func cancel(s,row: int) -> bool:
	if row not in range(ROWS) or not track(s,row).erase("queue"): return false
	s.brass += COST
	return true

# A disconnected carriage keeps its place on the guide rail. Rebase
# its start against the current shaft travel when the clutch closes.
static func clutch(s,row: int) -> bool:
	if row not in range(ROWS): return false
	var t := track(s,row)
	if not t.has("live"): return false
	var j: Dictionary = t.live
	if j.has("park"):
		j.start = s.Honey.travel(s)-j.park/j.rate
		j.erase("park")
	else:
		j.park = distance(s,j)
	s.Honey.tune(s)
	return true

static func load_at(s) -> float:
	if not active(s): return 0.
	var total := 0.
	for t in s.fleet.procession.tracks:
		if t.has("live") and not t.live.has("park"): total += t.live.load
	return total

static func distance(s,j: Dictionary) -> float:
	if j.has("park"): return j.park
	return clampf((s.Honey.travel(s)-j.start)*j.rate,0.,j.run)

static func can_trim(s,j: Dictionary) -> bool:
	if j.has("park") or j.get("trim",false): return false
	var pct: float = distance(s,j)/j.run
	return pct>=.35 and pct<=.65 and s.Honey.rpm(s)>.001

static func trim(s,row: int) -> bool:
	if row not in range(ROWS): return false
	var t := track(s,row)
	if not t.has("live") or not can_trim(s,t.live): return false
	t.live.trim = true
	t.live.load *= .6
	s.Honey.tune(s)
	return true

static func stop(j: Dictionary) -> float:
	return INF if j.has("park") else j.start+j.run/j.rate

static func limit(s) -> float:
	if not active(s): return INF
	var end := INF
	for t in s.fleet.procession.tracks:
		if t.has("live"): end = minf(end,stop(t.live))
	var h: Dictionary = s.fleet.hive
	return h.anchor+(end-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if not active(s): return
	var data: Dictionary = s.fleet.procession
	var travel: float = s.Honey.travel(s)
	var changed := false
	for t in data.tracks:
		if not t.has("live") or stop(t.live)>travel+1e-7: continue
		var end := stop(t.live)
		if data.has("trial"):
			arrive(data,t,end)
			changed = true
			continue
		data.trade += t.live.bonus
		t.done = t.get("done",0)+1
		data.done += 1
		if t.has("queue"):
			t.live = t.queue
			t.live.start = end
			t.erase("queue")
		else:
			t.erase("live")
			data.running -= 1
		changed = true
	if changed: s.Honey.tune(s)

# Each column selects three distinct rows. Across eleven trios every
# installed belt is used exactly once, with its actual drums and direction.
const TRIOS := 11

static func trial(s) -> bool:
	return count(s)==33 and s.fleet.procession.has("trial")

static func row_of(i: int) -> int:
	return START.bsearch(i,false)-1

static func remaining(s,j: Dictionary) -> float:
	return (j.run-distance(s,j))/(j.rate*TAU)

static func medal(gap: float) -> int:
	if gap<=.1: return 3
	if gap<=.25: return 2
	if gap<=.5: return 1
	return 0

# Canon intervals are in quarter turns. The guides and clutches are
# unchanged. Compare all three arrivals at the phase of the last beat.
const RHYTHMS := [[2,2],[3,3],[4,4],[2,3],[3,2],[2,4],[4,2],[3,4],[4,3],[2,5],[5,2]]

static func phase_left(s,j: Dictionary) -> float:
	return remaining(s,j)+j.get("tail",0.)

static func begin(s,n: int,canon := false) -> bool:
	if count(s)!=33 or n not in range(TRIOS) or active(s) or s.Post.busy(s): return false
	var data: Dictionary = s.fleet.procession
	var jobs := []
	for k in 3:
		var i := n+k*TRIOS
		jobs.append(job(s,i,false,track(s,row_of(i)).back))
	# Stage shorter journeys further along the guide. Even three identical
	# drum pairs must be phased by the player.
	jobs.sort_custom(func(a,b): return a.run/a.rate>b.run/b.rate)
	data.trial = {"index":n}
	if canon:
		var rhythm: Array = RHYTHMS[n]
		data.trial.canon = true
		data.trial.strikes = 0
		for k in 3:
			jobs[k].beat = k
			jobs[k].tail = [rhythm[0]+rhythm[1],rhythm[1],0][k]*.25
	for k in 3:
		var j: Dictionary = jobs[k]
		j.start = s.Honey.travel(s)-.2*k*j.run/j.rate
		track(s,row_of(j.id)).live = j
	data.running = 3
	s.Honey.tune(s)
	return true

static func abandon(s) -> bool:
	if not trial(s): return false
	var data: Dictionary = s.fleet.procession
	for t in data.tracks: t.erase("live")
	data.erase("trial")
	data.running = 0
	s.Honey.tune(s)
	return true

static func arrive(data: Dictionary,t: Dictionary,end: float):
	var d: Dictionary = data.trial
	var canon: bool = d.get("canon",false)
	if canon:
		d.strikes |= 1<<t.live.beat
		end += TAU*t.live.tail
	t.erase("live")
	data.running -= 1
	d.first = minf(d.get("first",end),end)
	d.latest = maxf(d.get("latest",end),end)
	if data.running: return
	var n: int = d.index
	var gap: float = (d.latest-d.first)/TAU
	var key := "canon_records" if canon else "records"
	if not data.has(key):
		data[key] = []
		for i in TRIOS: data[key].append(-1.)
	var best: float = data[key][n]
	if best<0. or gap<best: data[key][n] = gap
	data.last = {"index":n,"gap":gap,"canon":canon}
	data.erase("trial")
