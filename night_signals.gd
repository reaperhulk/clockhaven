extends RefCounted
## Each span carries a proof flash and a short two-colour message. The
## outgoing spindle advances the shutter two turns per crossing.
const SIZE := 25
const EARLY := 10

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

static func message(s,row: int,i: int,side: int,record := -1) -> Dictionary:
	# Completion order fixes the original quota even in older two-field saves.
	var n := 3+mini(3,(count(s) if record<0 else record)/6)
	return {"id":i,"side":side,"step":0,"total":n+1,"amber":1+(i+row)%(n-1),"sent":0,"gain":0}

# With free ordering, each available match can be made independently.
# The proof uses the selected spindle but awards no trade.
static func ceiling(s,d: Dictionary) -> int:
	var slots := [0,0,0]
	for k in range(1,d.total): slots[lens(s,sender(d,k))] += 1
	var matched := mini(d.amber,slots[2])+mini(d.total-1-d.amber,slots[1])
	return (30+EARLY)*(d.total-1)+10*slots[2]+25*matched

static func forecast(s,d: Dictionary,k: int,color: int) -> Vector2:
	var extra: float = load_for(s,d,k,color)-s.Beacons.load_at(s)
	if not s.couplings[4]:
		var line_load: float = (s.Honey.torque(s)+extra)*s.Honey.ratio(s.Honey.gear(s))
		return Vector2(line_load,0.)
	var plan: Vector3 = s.Rain.forecast(s,extra)
	var rpm: float = plan.z*s.Beacons.ratio(s,sender(d,k))
	return Vector2(plan.x,rpm)

static func offer(s,d: Dictionary,k: int,color: int) -> int:
	return points(s,d,k,color)+(EARLY if d.color>=0 else 0)

static func begin(s,row: int,side: int) -> bool:
	var i := next(s,row)
	if i<0 or side not in [0,1] or s.Post.busy(s): return false
	var data: Dictionary = s.fleet.beacons
	if not data.has("rays"): data.rays = []
	var d := message(s,row,i,side)
	data.relay = d
	launch(s,d,0,s.Honey.travel(s))
	s.Honey.tune(s)
	return true

static func best(pair: Array) -> int:
	return pair[2] if pair.size()>2 else 0

static func archived(pair: Array) -> bool:
	return pair.size()==2 or pair.size()>3

static func target(s,record: int) -> int:
	var i: int = s.fleet.beacons.rays[record][0]
	var d := message(s,s.Parade.row_of(i),i,0,record)
	var first := ceiling(s,d)
	d.side = 1
	return maxi(first,ceiling(s,d))

static func replay(s,record: int,side: int) -> bool:
	if count(s)!=SIZE or record not in range(SIZE) or side not in [0,1] or s.Post.busy(s): return false
	var data: Dictionary = s.fleet.beacons
	var i: int = data.rays[record][0]
	var d := message(s,s.Parade.row_of(i),i,side,record)
	d.record = record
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
		if d.has("record"):
			var pair: Array = data.rays[d.record]
			var previous := best(pair)
			data.result = {"index":d.record,"score":d.gain,"previous":previous}
			# Old links have no individual payout. Preserve the original credit.
			if pair.size()==2: pair.append_array([0,true])
			if d.gain>previous:
				if not archived(pair): data.trade += d.gain-previous
				pair[1] = d.color
				pair[2] = d.gain
		else:
			var t: Dictionary = s.Parade.track(s,s.Parade.row_of(d.id))
			t.rays = t.get("rays",0)+1
			data.rays.append([d.id,d.color,d.gain])
			data.trade += d.gain
		data.erase("relay")
	elif d.queued:
		d.gain += EARLY
		launch(s,d,d.queued,d.start+d.run)
	else:
		d.color = -1
		d.load = 0.
	s.Honey.tune(s)
