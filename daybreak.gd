extends RefCounted
## Two shutters meet on one of the player's original Aurora runs.
## All times here are angles on the common input shaft, including the delay.
const Noon = preload("res://noon.gd")
const SIZE := 23
const BASE := 900
const BONUS := 250

static func inside(s) -> bool:
	return s.Beacons.High.Stars.Aurora.inside(s) and s.fleet.beacons.aurora.get("day",{}).get("inside",false)

static func count(s) -> int:
	return s.fleet.beacons.get("aurora",{}).get("day",{}).get("records",[]).size()

static func select_route(d: Dictionary,i: int):
	d.day.at = i
	d.path = d.routes[i+1].duplicate() if i<SIZE else []
	d.day.meet = 1 if i<2 or d.path.size()==3 else -1
	d.day.delay = 0.
	d.day.aligned = false

static func enter(s) -> bool:
	var a = s.Beacons.High.Stars.Aurora
	if not a.inside(s) or a.current(s)!=a.SIZE or inside(s) or s.Post.busy(s): return false
	var d: Dictionary = s.fleet.beacons.aurora
	if not d.has("day"):
		d.day = {"records":[]}
		select_route(d,0)
	elif d.day.at<SIZE: d.path = d.routes[d.day.at+1].duplicate()
	d.day.inside = true
	return true

static func back(s) -> bool:
	if not inside(s) or s.Post.busy(s): return false
	var d: Dictionary = s.fleet.beacons.aurora
	if d.day.at<count(s):
		d.day.erase("noon")
		select_route(d,SIZE)
	else:
		d.day.inside = false
		d.path = []
	return true

static func retry(s,i: int) -> bool:
	if not inside(s) or s.Post.busy(s) or i not in range(SIZE): return false
	var d: Dictionary = s.fleet.beacons.aurora
	if d.day.at!=SIZE or d.day.records[i].gold: return false
	select_route(d,i)
	return true

static func choose(s,j: int) -> bool:
	if not inside(s) or s.Post.busy(s): return false
	var d: Dictionary = s.fleet.beacons.aurora
	if d.day.has("noon") and not Noon.connected(d): return false
	if j<=0 or j>=d.path.size()-1: return false
	if d.day.meet!=j:
		d.day.meet = j
		d.day.aligned = false
		d.day.delay = 0.
	return true

static func double_gate(i: int,j: int,n: int) -> bool:
	return (i>=6 and j==1+i%(n-2)) or (i>=14 and j==0)

static func plan(s) -> Dictionary:
	var d: Dictionary = s.fleet.beacons.aurora
	var n: int = d.path.size()
	var costs := []
	for j in n:
		var beats := 2 if double_gate(d.day.at,j,n) else 1
		costs.append(beats*TAU*.25/s.Beacons.High.Stars.Aurora.ratio(s,d.path[j]))
	var left := [0.]
	var right := [0.]
	for j in n-1:
		left.append(left.back()+costs[j])
		right.append(right.back()+costs[n-1-j])
	var best := INF
	# Keep both cumulative distances for the planning view. Neither
	# journey pays the gate cost of the clock where it stops.
	var pairs := []
	for j in range(1,n-1):
		var a_turns: float = left[j]/TAU
		var b_turns: float = right[n-1-j]/TAU
		pairs.append(Vector2(a_turns,b_turns))
		best = minf(best,maxf(left[j],right[n-1-j]))
	var m: int = d.day.meet
	if m<0: return {"angle":best,"pairs":pairs}
	var a: float = left[m]
	var b: float = right[n-1-m]
	var angle := maxf(a,b)
	return {"angle":angle,"pairs":pairs,"gold":is_equal_approx(best,angle),"offset":b-a,
		"left":left.slice(0,m+1),"right":right.slice(0,n-m)}

static func adjust(s,fraction: float,snap: float) -> bool:
	if not inside(s) or s.Post.busy(s) or s.fleet.beacons.aurora.day.meet<0: return false
	var day: Dictionary = s.fleet.beacons.aurora.day
	var p := plan(s)
	day.aligned = absf(fraction-p.offset/p.angle)<=snap
	day.delay = p.offset if day.aligned else clampf(fraction,-1.,1.)*p.angle
	return true

static func start(s) -> bool:
	if not inside(s) or s.Post.busy(s): return false
	var d: Dictionary = s.fleet.beacons.aurora
	if d.day.has("noon") and not Noon.connected(d): return false
	if not d.day.aligned or d.day.meet<1: return false
	var p := plan(s)
	if not is_equal_approx(d.day.delay,p.offset) or (not d.day.has("noon") and d.day.at<count(s) and not p.gold): return false
	engage(s,p)
	return true

static func engage(s,p: Dictionary):
	var b: Dictionary = s.fleet.beacons
	var d: Dictionary = b.aurora
	for j in p.left.size(): p.left[j] += maxf(0.,p.offset)
	for j in p.right.size(): p.right[j] += maxf(0.,-p.offset)
	var ref_speed: float = s.Beacons.ratio(s,s.Beacons.High.SPANS[d.path.front()])
	b.proof = {"index":d.path.front(),"start":s.Honey.travel(s),
		"load":s.Beacons.High.Stars.Aurora.load_for(s,d.path),"stroke":p.angle*ref_speed/TAU,
		"stops":p.left,"return_stops":p.right,"gold":p.gold}
	if d.day.has("noon"): b.proof.noon = Noon.medals(s,p.angle)
	s.Honey.tune(s)

# Jubilee uses the recorded meeting clock on each installed route,
# including silver runs. It never changes the score or pays trade.
static func playing(s) -> bool:
	return inside(s) and s.fleet.beacons.aurora.day.has("jubilee")

static func celebrate(s) -> bool:
	if not inside(s) or count(s)!=SIZE or s.Post.busy(s): return false
	var d: Dictionary = s.fleet.beacons.aurora
	if d.day.at!=SIZE or playing(s): return false
	d.day.jubilee = {"order":d.day.get("program",range(SIZE)).duplicate(),"beat":0}
	conduct(s,d)
	return true

static func conduct(s,d: Dictionary):
	var song: Dictionary = d.day.jubilee
	select_route(d,song.order[song.beat])
	d.day.meet = d.day.records[d.day.at].meet
	var p := plan(s)
	d.day.aligned = true
	d.day.delay = p.offset
	engage(s,p)

static func request(s,i: int) -> bool:
	if not playing(s): return false
	var song: Dictionary = s.fleet.beacons.aurora.day.jubilee
	var j: int = song.order.find(i)
	if j<=song.beat: return false
	song.order.insert(song.beat+1,song.order.pop_at(j))
	return true

static func end_show(s) -> bool:
	if not playing(s): return false
	var b: Dictionary = s.fleet.beacons
	b.erase("proof")
	b.aurora.day.erase("jubilee")
	select_route(b.aurora,SIZE)
	s.Honey.tune(s)
	return true

static func finish(s):
	var b: Dictionary = s.fleet.beacons
	if not b.get("proof",{}).has("return_stops") or s.Beacons.High.progress(s)<.999999: return
	var d: Dictionary = b.aurora
	if playing(s):
		var song: Dictionary = d.day.jubilee
		song.beat += 1
		if song.beat==SIZE:
			d.day.program = song.order
			end_show(s)
		else:
			conduct(s,d)
		return
	var trial: int = d.day.noon.index if b.proof.has("noon") else -1
	var watch := trial>=0 and Noon.paired(d.day.noon)
	if watch:
		Noon.install(d)
		if Noon.first(d.day.noon):
			var turns: float = maxf(b.proof.stops.back(),b.proof.return_stops.back())/TAU
			Noon.reserve(s.Beacons.High.Stars.Aurora.EDGES,d,b.proof.load,turns)
			b.erase("proof")
			s.Honey.tune(s)
			return
	if trial>=0:
		Noon.award(s,b.proof.noon)
	else:
		var record := {"meet":d.day.meet,"gold":b.proof.gold}
		if d.day.at==count(s):
			d.day.records.append(record)
			b.trade += BASE
		else: d.day.records[d.day.at] = record
		if record.gold: b.trade += BONUS
	b.erase("proof")
	select_route(d,count(s))
	if trial>=0 and Noon.total(d.day,watch)<2*Noon.RUNS.size():
		Noon.select(s,Noon.next(d.day,watch) if Noon.earned(d.day,trial,watch)==3 else trial,watch)
	s.Honey.tune(s)
