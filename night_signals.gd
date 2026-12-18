extends RefCounted
## Each span carries a proof flash and a short two-colour message. The
## outgoing spindle advances the shutter two turns per crossing.
const SIZE := 25

static func count(s) -> int:
	return s.fleet.beacons.get("rays",[]).size() if s.Beacons.count(s)==33 else 0

static func active(s) -> bool:
	return s.fleet.has("beacons") and s.fleet.beacons.has("relay")

static func next(s,row: int) -> int:
	if row not in range(8) or s.Beacons.count(s)!=33: return -1
	var i: int = s.Parade.START[row]+s.Parade.track(s,row).get("rays",0)
	return i if i+1<s.Parade.START[row+1] else -1

static func lens(s,i: int) -> int:
	for pair in s.fleet.beacons.built:
		if pair[0]==i: return pair[1]
	return 0

static func sender(d: Dictionary,k: int) -> int:
	return d.id+(d.side+k)%2

static func allowed(d: Dictionary,k: int,color: int) -> bool:
	if k>=d.total or color not in [1,2]: return false
	var need: int = d.amber-d.sent
	return need>0 if color==2 else need<d.total-k

static func load_for(s,d: Dictionary,k: int,color: int) -> float:
	var i := sender(d,k)
	var effort := 4. if color==0 else (3. if color==1 else 5.)
	if lens(s,i)==1: effort *= .7
	return effort*s.Beacons.ratio(s,i)

static func points(s,d: Dictionary,k: int,color: int) -> int:
	var glass := lens(s,sender(d,k))
	return 30+(25 if glass==color else 0)+(10 if glass==2 else 0)

static func launch(s,d: Dictionary,color: int,start: float):
	var i := sender(d,d.step)
	if color:
		d.gain += points(s,d,d.step,color)
		d.sent += int(color==2)
	d.color = color
	d.start = start
	d.run = 2.*TAU/s.Beacons.ratio(s,i)
	d.load = load_for(s,d,d.step,color)
	d.queued = 0

static func begin(s,row: int,side: int) -> bool:
	var i := next(s,row)
	if i<0 or side not in [0,1] or s.Post.busy(s): return false
	var data: Dictionary = s.fleet.beacons
	if not data.has("rays"): data.rays = []
	var n := 3+mini(3,count(s)/6)
	var d := {"id":i,"side":side,"step":0,"total":n+1,"amber":1+(i+row)%(n-1),"sent":0,"gain":0}
	data.relay = d
	launch(s,d,0,s.Honey.travel(s))
	s.Honey.tune(s)
	return true

static func pick(s,k: int,color: int) -> bool:
	if not active(s): return false
	var d: Dictionary = s.fleet.beacons.relay
	if k!=d.step+int(d.color>=0) or not allowed(d,k,color): return false
	if d.color>=0:
		d.queued = color
	else:
		launch(s,d,color,s.Honey.travel(s))
		s.Honey.tune(s)
	return true

static func progress(s) -> float:
	var d: Dictionary = s.fleet.beacons.relay
	if d.color<0: return 0.
	return clampf((s.Honey.travel(s)-d.start)/d.run,0.,1.)

static func limit(s) -> float:
	var d: Dictionary = s.fleet.beacons.relay
	if d.color<0: return INF
	var h: Dictionary = s.fleet.hive
	return h.anchor+(d.start+d.run-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if s.shafts[4]<limit(s)-1e-8: return
	var data: Dictionary = s.fleet.beacons
	var d: Dictionary = data.relay
	d.heard = d.color
	d.step += 1
	if d.step==d.total:
		var t: Dictionary = s.Parade.track(s,s.Parade.row_of(d.id))
		t.rays = t.get("rays",0)+1
		data.rays.append([d.id,d.color])
		data.trade += d.gain
		data.erase("relay")
	elif d.queued:
		d.gain += 10
		launch(s,d,d.queued,d.start+d.run)
	else:
		d.color = -1
		d.load = 0.
	s.Honey.tune(s)
