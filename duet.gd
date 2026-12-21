extends RefCounted
## A split stream delivers equal volumes to the paired cylinders. Only
## channels that the player actually laid can carry a duet.
const Charter = preload("res://charter.gd")
const BALANCE := 0
const CHORD := 1

static func open(s) -> bool:
	return s.Score.count(s)==s.Score.SIZE

static func active(s) -> bool:
	return s.fleet.has("duet") and s.fleet.duet.start>=0.

static func key(a: int,b: int) -> int:
	return mini(a,b)*28+maxi(a,b)

static func links(s) -> Array:
	var paths := []
	if open(s):
		for route in s.fleet.canopy.log:
			for j in range(1,route.size()):
				var id := key(route[j-1],route[j])
				if id not in paths: paths.append(id)
	paths.sort()
	return paths

static func count(s) -> int:
	return s.fleet.duet.settings.size() if s.fleet.has("duet") else 0

static func badges(s) -> int:
	return s.fleet.duet.medals.size() if s.fleet.has("duet") else 0

static func earned(s,id: int,kind: int) -> bool:
	return s.fleet.has("duet") and s.fleet.duet.medals.has(2*id+kind)

# Seek unplayed channels first, then revisit channels missing a setting.
static func next_channel(s,paths: Array) -> int:
	var revisit := -1
	for id in paths:
		if mode(s,id)<0: return id
		if revisit<0 and not earned(s,id,1-mode(s,id)): revisit = id
	return revisit

static func reward(s) -> int:
	return s.fleet.duet.trade if s.fleet.has("duet") else 0

static func mode(s,id: int) -> int:
	return s.fleet.duet.settings.get(id,-1) if s.fleet.has("duet") else -1

static func relief(s,n: int) -> float:
	if not s.fleet.has("duet"): return 1.
	return 1.-.12*s.fleet.duet.assists[n]

static func song(s,n: int) -> int:
	for i in range(s.Score.SIZE-28,s.Score.SIZE):
		if s.Score.site(s,i)==n: return i
	return -1

static func rhythm(s,n: int) -> Array:
	var i := song(s,n)
	var beats: Array = s.Score.sheet(s,i).goal.duplicate()
	var log: Array = s.fleet.score.log[i]
	if log.size()==5: beats[log[4]] += 1
	return beats

# Every overlapping pair of pins contributes one simultaneous strike.
static func profile(s,a: int,b: int) -> Array:
	var x := rhythm(s,a)
	var y := rhythm(s,b)
	var totals := []
	for offset in 8:
		var hits := 0
		for j in 8: hits += x[j]*y[posmod(j-offset,8)]
		totals.append(hits)
	return totals

static func turns(s,n: int) -> float:
	return 2.*s.Score.WATER/s.Canopy.flow(s,n)

static func demand(s,n: int) -> float:
	var pump: Array = s.fleet.falls.log[5*n+4]
	return relief(s,n)*s.Falls.load_for(s,pump,n)+2.8*s.Rime.ratio(s)/turns(s,n)

static func load_at(s) -> float:
	if not active(s): return 0.
	var w: Dictionary = s.fleet.duet
	return demand(s,w.live[0])+(demand(s,w.live[1]) if w.paired else 0.)

static func period(s) -> float:
	return period_for(s,s.fleet.duet.paired)

static func period_for(s,paired: bool) -> float:
	var w: Dictionary = s.fleet.duet
	var flow: float = s.Canopy.flow(s,w.live[0])
	if paired: flow += s.Canopy.flow(s,w.live[1])
	return 2.*s.Score.WATER/flow

# Compare steady speeds at the same delivered volume, including any
# automatic gear change triggered by the second pump's load.
static func seconds_left(s,paired: bool) -> float:
	if not active(s): return INF
	var w: Dictionary = s.fleet.duet
	var extra := (int(paired)-int(w.paired))*demand(s,w.live[1])
	var rpm: float = s.Rain.forecast(s,extra).z*s.Rime.ratio(s)/period_for(s,paired)
	return (1.-progress(s))*60./rpm if rpm>0. else INF

static func couple(s) -> bool:
	if not active(s): return false
	var w: Dictionary = s.fleet.duet
	# Measure the water already delivered before changing the flow.
	w.filled = progress(s)
	w.start = s.Honey.travel(s)
	w.paired = not w.paired
	s.Honey.tune(s)
	return true

static func queued(s) -> Array:
	return s.fleet.duet.get("queue",[]) if active(s) else []

static func cancel(s) -> bool:
	if not queued(s): return false
	s.fleet.duet.erase("queue")
	return true

static func reserve(s,a: int,b: int,offset: int,kind: int) -> bool:
	if not active(s) or queued(s) or Charter.crowned(s): return false
	var plan := Charter.signed_plan(s)
	var live: Array = s.fleet.duet.live
	var id := key(a,b)
	if not plan or id==key(live[0],live[1]) or mode(s,id)==kind: return false
	if kind!=int(id not in plan) or not valid(s,a,b,offset,kind): return false
	s.fleet.duet.queue = [a,b,offset,kind]
	return true

static func valid(s,a: int,b: int,offset: int,kind: int) -> bool:
	if not open(s) or offset not in range(8) or kind not in [BALANCE,CHORD]: return false
	if a not in range(28) or not s.Canopy.adjacent(a,b) or key(a,b) not in links(s): return false
	if s.Wire.active(s) or s.Post.active(s) or (s.Line.active(s) or s.Skybridge.busy(s)) or s.Honey.pending(s) or s.Peal.active(s) or s.Chorus.active(s): return false
	var hits := profile(s,a,b)
	return hits[offset]==(hits.min() if kind==BALANCE else hits.max())

static func send(s,a: int,b: int,offset: int,kind: int) -> bool:
	if active(s) or not valid(s,a,b,offset,kind): return false
	if not s.fleet.has("duet"):
		var assists := []
		assists.resize(28)
		assists.fill(0)
		s.fleet.duet = {"start":-1.,"live":[],"settings":{},"medals":{},"assists":assists,"trade":0}
	var w: Dictionary = s.fleet.duet
	w.live = [a,b,offset,kind]
	w.paired = false
	w.filled = 0.
	w.start = s.Honey.travel(s)
	s.Honey.tune(s)
	return true

static func progress(s) -> float:
	if not active(s): return 0.
	var w: Dictionary = s.fleet.duet
	return clampf(w.filled+(s.Honey.travel(s)-w.start)*s.Rime.ratio(s)/(TAU*period(s)),0.,1.)

static func limit(s) -> float:
	if not active(s): return INF
	var w: Dictionary = s.fleet.duet
	var h: Dictionary = s.fleet.hive
	return h.anchor+(w.start+TAU*(1.-w.filled)*period(s)/s.Rime.ratio(s)-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var w: Dictionary = s.fleet.duet
	var job: Array = w.live
	var id := key(job[0],job[1])
	var kind: int = job[3]
	install(s,id,kind)
	w.medals[id*2+kind] = true
	if Charter.signed_plan(s): Charter.check(s,links(s))
	# Transfer at the shaft boundary, after the first fitting has changed
	# pump demand. No free turn, shared clutch or idle governor step.
	w.live = queued(s)
	w.erase("queue")
	w.start = s.Honey.travel(s) if w.live else -1.
	w.paired = false
	w.filled = 0.
	s.Honey.tune(s)


static func install(s,id: int,kind: int):
	var w: Dictionary = s.fleet.duet
	var old := mode(s,id)
	var change := int(kind==BALANCE)-int(old==BALANCE)
	for n in [id/28,id%28]: w.assists[n] += change
	w.trade += 32*(int(kind==CHORD)-int(old==CHORD))
	w.settings[id] = kind
