extends RefCounted
const B = preload("res://skybridge.gd")
const SIZE := B.LINKS*3
const COST := 200000000
const SERVICES := ["Eastbound freight","Westbound mail","Express relay"]

static func open(s) -> bool:
	return B.count(s)==B.LINKS*2

static func count(s) -> int:
	return s.fleet.lantern.records.size() if s.fleet.has("lantern") else 0

static func active(s) -> bool:
	return s.fleet.has("lantern") and not s.fleet.lantern.live.is_empty()

static func reward(s) -> int:
	return s.fleet.lantern.trade if s.fleet.has("lantern") else 0

static func west(n: int) -> bool:
	return n/B.LINKS==1

static func link(n: int) -> int:
	return B.LINKS-1-n%B.LINKS if west(n) else n%B.LINKS

static func can_book(s) -> bool:
	return active(s) and (count(s)+1)%B.LINKS!=0 and s.fleet.lantern.queue.is_empty()

# Distances along the actual installed loop, including the return drum wrap.
static func loop_for(drums: Vector2i) -> Dictionary:
	var a := acos((B.RADII[drums.x]-B.RADII[drums.y])/B.SPAN)
	var run := B.run(drums)
	var back: float = run+2.*a*B.RADII[drums.y]
	return {"angle":a,"run":run,"back":back,"loop":back+run+2.*(PI-a)*B.RADII[drums.x]}

static func phase(b: Dictionary,trip: Dictionary,k: int,h: float) -> float:
	return b.back+(h-trip.start)*trip.rate+k*.25*b.loop

static func requested(n: int) -> int:
	return (B.ends(link(n)).y+n)%4

# Reservations use the shaft angle at release of the preceding consignment.
# A gear change affects time estimates but never changes the reserved car.
static func offer(s,n: int,k: int) -> Dictionary:
	var trip: Dictionary = s.fleet.skybridge.journeys[link(n)*2+1]
	var b := loop_for(trip.drums)
	var booked := n>count(s)
	var h: float = s.fleet.lantern.live.drop if booked else s.Honey.travel(s)
	var gap := fposmod((b.back if west(n) else 0.)-phase(b,trip,k,h),b.loop)
	var pickup: float = h+gap/trip.rate
	var preferred := requested(n)
	var bonus := 45
	if n<B.LINKS:
		bonus += 12*k
	elif west(n):
		if k==preferred: bonus += 45
	else:
		if gap<b.loop*.25: bonus += 24
		if booked: bonus += 32
	return {"n":n,"car":k,"pickup":pickup,"drop":pickup+b.run/trip.rate,
		"rate":trip.rate,"aboard":gap<.000001,"bonus":bonus,"booked":booked,"sealed":false}

static func send(s,k: int) -> bool:
	var n := count(s)
	if not open(s) or n>=SIZE or k not in range(4) or s.brass<COST: return false
	var booked := can_book(s)
	if not booked and s.Post.busy(s): return false
	if not s.fleet.has("lantern"): s.fleet.lantern = {"records":[],"live":{},"queue":{},"trade":0}
	var d: Dictionary = s.fleet.lantern
	var job := offer(s,n+int(booked),k)
	s.brass -= COST
	if booked: d.queue = job
	else:
		d.live = job
		s.Honey.tune(s)
	return true

static func cancel(s) -> bool:
	if not active(s) or s.fleet.lantern.queue.is_empty(): return false
	s.brass += COST
	s.fleet.lantern.queue = {}
	return true

static func progress(s) -> float:
	if not active(s): return 0.
	var job: Dictionary = s.fleet.lantern.live
	return clampf((s.Honey.travel(s)-job.pickup)/(job.drop-job.pickup),0.,1.)

static func aligned(s) -> bool:
	var x := progress(s)
	return x>=.35 and x<=.65

static func stamp(s) -> bool:
	if not aligned(s) or s.fleet.lantern.live.sealed: return false
	s.fleet.lantern.live.sealed = true
	s.fleet.lantern.live.bonus += 25
	return true

static func tension_load(job: Dictionary) -> float:
	return job.rate*([3.6+.7*job.car,3.1,4.2][job.n/B.LINKS])

# Reflect the new load to the same line as the top speed and torque readout.
# A queued parcel replaces the current payload rather than stacking with it.
static func line_load(s,job: Dictionary) -> float:
	var extra := tension_load(job)-load_at(s)
	var gear: int = s.Honey.gear(s)
	if s.Honey.shifting(s) and s.couplings[4]: gear = s.Honey.best_gear(s,extra)
	var other: float = s.North.cam_load(s)-s.Honey.load_at(s)
	return other+(s.Honey.torque(s)+extra)*s.Honey.ratio(gear)

static func load_at(s) -> float:
	if not active(s): return 0.
	var job: Dictionary = s.fleet.lantern.live
	return tension_load(job) if job.aboard else 0.

static func limit(s) -> float:
	if not active(s): return INF
	var job: Dictionary = s.fleet.lantern.live
	var h: Dictionary = s.fleet.hive
	return h.anchor+((job.drop if job.aboard else job.pickup)-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var d: Dictionary = s.fleet.lantern
	if not d.live.aboard:
		d.live.aboard = true
	else:
		d.trade += d.live.bonus
		d.records.append(d.live)
		d.live = d.queue
		d.queue = {}
	s.Honey.tune(s)
