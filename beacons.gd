extends RefCounted
## Beacon jacks sit on the receiving spindle of each Procession crossing.
const Signals = preload("res://night_signals.gd")
const High = preload("res://high_line.gd")
const Chimes = preload("res://dawn_carillon.gd")
const COST := 6000000000
const OPEN := .35
const LEAD := .40
const CLEAR := 0
const JADE := 1
const AMBER := 2

static func count(s) -> int:
	return s.fleet.beacons.built.size() if s.fleet.has("beacons") else 0

static func active(s) -> bool:
	return s.fleet.has("beacons") and s.fleet.beacons.has("jack")

static func next(s,row: int) -> int:
	if row<0 or row>=s.Parade.ROWS or s.Parade.count(s)!=33: return -1
	var t: Dictionary = s.Parade.track(s,row)
	var n: int = t.get("lights",0)
	if n>=s.Parade.length_of(row): return -1
	return s.Parade.street(row,n,t.back)

static func hub(s,i: int) -> int:
	var back: bool = s.Parade.track(s,s.Parade.row_of(i)).back
	return s.Skybridge.ends(i)[0 if back else 1]

static func ratio(s,i: int) -> float:
	return s.Rime.ratio(s)*s.Skybridge.factor(hub(s,i))

static func turns(s,i: int) -> int:
	return 5+absi(s.Line.target(hub(s,i)))

static func start(s,row: int) -> bool:
	var i := next(s,row)
	if i<0 or s.Post.busy(s) or s.brass<COST: return false
	if not s.fleet.has("beacons"):
		s.fleet.beacons = {"built":[],"jade":0,"trade":0}
	s.fleet.beacons.jack = {"id":i,"start":s.Honey.travel(s),"lens":CLEAR}
	s.brass -= COST
	s.Honey.tune(s)
	return true

static func progress(s) -> float:
	if not active(s): return 0.
	var j: Dictionary = s.fleet.beacons.jack
	return clampf((s.Honey.travel(s)-j.start)*ratio(s,j.id)/(TAU*turns(s,j.id)),0.,1.)

static func load_for(s,lens: int) -> float:
	var d: Dictionary = s.fleet.beacons
	# Each jade station takes one percent of the original effort off
	# later jacks. A light lens also eases its own lift immediately.
	return [5.,3.,7.][lens]*(1.-.01*d.jade)*ratio(s,d.jack.id)

static func load_at(s) -> float:
	if High.active(s): return s.fleet.beacons.proof.load
	if Chimes.active(s): return s.fleet.beacons.concert.load
	if Signals.active(s): return s.fleet.beacons.relay.load
	return load_for(s,s.fleet.beacons.jack.lens) if active(s) else 0.

static func ready(s) -> bool:
	return progress(s)>=OPEN and not s.fleet.beacons.jack.lens

static func fit(s,lens: int) -> bool:
	if lens not in [JADE,AMBER] or not ready(s): return false
	s.fleet.beacons.jack.lens = lens
	s.Honey.tune(s)
	return true

static func reward(s) -> int:
	return s.fleet.beacons.trade if s.fleet.has("beacons") else 0

static func bonus(s,lens: int) -> int:
	var i: int = s.fleet.beacons.jack.id
	var t: Dictionary = s.Parade.track(s,s.Parade.row_of(i))
	var match_pair: bool = lens!=CLEAR and t.get("last_lens",CLEAR)==3-lens
	return [80,110,150][lens]+(30 if match_pair else 0)

static func limit(s) -> float:
	if High.active(s): return High.limit(s)
	if Chimes.active(s): return Chimes.limit(s)
	if Signals.active(s): return Signals.limit(s)
	if not active(s): return INF
	var j: Dictionary = s.fleet.beacons.jack
	var h: Dictionary = s.fleet.hive
	var end: float = j.start+TAU*turns(s,j.id)/ratio(s,j.id)
	return h.anchor+(end-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if High.active(s): return High.finish(s)
	if Chimes.active(s): return Chimes.finish(s)
	if Signals.active(s): return Signals.finish(s)
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var d: Dictionary = s.fleet.beacons
	var j: Dictionary = d.jack
	var t: Dictionary = s.Parade.track(s,s.Parade.row_of(j.id))
	d.trade += bonus(s,j.lens)
	t.lights = t.get("lights",0)+1
	t.last_lens = j.lens
	d.built.append([j.id,j.lens])
	d.jade += int(j.lens==JADE)
	d.erase("jack")
	s.Honey.tune(s)
