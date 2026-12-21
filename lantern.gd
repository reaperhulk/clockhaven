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

# Depot reputation is earned on delivery. Fitting a cam never spends
# trade or changes the value of an earlier consignment.
const CAM_MARKS := [250,1500,3600,5700]
const STAMP := 25

static func fitted(s,car: int) -> bool:
	return s.fleet.has("lantern") and car in s.fleet.lantern.get("cams",[])

static func next_mark(s) -> int:
	var used: int = s.fleet.lantern.get("cams",[]).size() if s.fleet.has("lantern") else 0
	return CAM_MARKS[used] if used<CAM_MARKS.size() else 0

static func available(s) -> bool:
	var mark := next_mark(s)
	return mark>0 and reward(s)>=mark

static func can_fit(s) -> bool:
	if not active(s) or not available(s): return false
	var job: Dictionary = s.fleet.lantern.live
	return job.sealed and not fitted(s,job.car)

static func fit(s) -> bool:
	if not can_fit(s): return false
	var d: Dictionary = s.fleet.lantern
	if not d.has("cams"): d.cams = []
	d.cams.append(d.live.car)
	return true

static func automatic(s,job: Dictionary) -> bool:
	return not job.sealed and fitted(s,job.car)

static func payout(s,job: Dictionary) -> int:
	return job.bonus+(STAMP if automatic(s,job) else 0)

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

const EXPRESS := 2*B.LINKS
const RELAY := 90

# Only a seated delivery earns a card. Include the car on the belt when
# quoting a reservation, but never let a cancelled reservation count.
static func previous(s,n: int) -> Array[int]:
	var cars: Array[int] = []
	if n>=EXPRESS:
		for i in range(n-n%3,n):
			var d: Dictionary = s.fleet.lantern
			cars.append(d.records[i].car if i<d.records.size() else d.live.car)
	return cars

static func completes(s,n: int,k: int) -> bool:
	if n<EXPRESS or n%3!=2: return false
	var cars := previous(s,n)
	return cars[0]!=cars[1] and not cars.has(k)

static func cards(s) -> int:
	var total := 0
	for n in range(EXPRESS+2,count(s),3):
		if completes(s,n,s.fleet.lantern.records[n].car): total += 1
	return total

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
		if completes(s,n,k): bonus += RELAY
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
	if not aligned(s) or s.fleet.lantern.live.sealed or automatic(s,s.fleet.lantern.live): return false
	s.fleet.lantern.live.sealed = true
	s.fleet.lantern.live.bonus += STAMP
	return true

static func tension_load(job: Dictionary) -> float:
	return job.rate*([3.6+.7*job.car,3.1,4.2][job.n/B.LINKS])

# Forecast shaft radians per second separately for the empty approach
# and the loaded crossing. The previous parcel leaves before a transfer.
static func velocity(s,load: float) -> float:
	if not s.couplings[4]: return 0.
	var extra := load-load_at(s)
	var gear: int = s.Honey.best_gear(s,extra) if s.Honey.shifting(s) else s.Honey.gear(s)
	return s.Honey.forecast(s,gear,extra).z*TAU/60.

static func times(s,job: Dictionary,empty: float,loaded: float) -> Vector2:
	var start: float = s.fleet.lantern.live.drop if job.n>count(s) else s.Honey.travel(s)
	var gap: float = maxf(0.,job.pickup-start)
	var wait := gap/empty if empty>.0001 else 0. if gap<.000001 else INF
	var run: float = (job.drop-job.pickup)/loaded if loaded>.0001 else INF
	return Vector2(wait,wait+run)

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
	var target: float = job.drop if job.aboard else job.pickup
	if job.aboard and automatic(s,job): target = (job.pickup+job.drop)*.5
	return h.anchor+(target-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var d: Dictionary = s.fleet.lantern
	if not d.live.aboard:
		d.live.aboard = true
	elif automatic(s,d.live):
		d.live.sealed = true
		d.live.bonus += STAMP
		return
	else:
		d.trade += d.live.bonus
		d.records.append(d.live)
		d.live = d.queue
		d.queue = {}
	s.Honey.tune(s)
