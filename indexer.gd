extends RefCounted
## The Crown's 56-tooth orrery drives the cutters through 32-tooth idlers.
## Each order stores unwrapped line angles so a clutch stop also stops the cut.
const TEETH := [20,32,44]
const MATERIAL := ["Brass","Bronze","Steel"]
const COST := [300000,400000,500000]
const FORCE := [4.,10.,15.]
const BATCH := [[0,0,1,1,2,2],[1,0,2,0,1,2],[2,1,0,2,0,1],[0,2,1,1,2,0]]
const SIZE := 24

static func done(s) -> int:
	if s.cam_orders: return SIZE # Already commissioned in pre-indexer saves.
	var n: int = s.index_cuts.size()
	while n>0 and s.index_cuts[n-1].finish>s.shafts[4]+1e-8: n -= 1
	return n

static func active(s) -> Dictionary:
	var n := done(s)
	return s.index_cuts[n] if n<s.index_cuts.size() else {}

static func material(n: int,pin: int) -> int:
	return BATCH[n/6][pin]

static func turns(n: int,pin: int) -> int:
	return [12,10,8][material(n,pin)]+n/6

static func load_at(n: int,pin: int,k: int) -> float:
	return FORCE[material(n,pin)]*32./TEETH[k]

static func used(s,pin: int) -> bool:
	for j in range(done(s)/6*6,s.index_cuts.size()):
		if s.index_cuts[j].pin==pin: return true
	return false

static func slots(s,k: int) -> int:
	var left := 2
	for j in range(done(s)/6*6,s.index_cuts.size()):
		if s.index_cuts[j].head==k: left -= 1
	return left

# Plate three adds a second waiting position. The next plate cannot
# enter the carriage until all six blanks on this one have cleared.
static func room(s) -> int:
	var n := done(s)
	if n>=SIZE: return 0
	return mini((n/6+1)*6,n+(3 if n>=18 else 2))-s.index_cuts.size()

static func fit(s,pin: int,k: int) -> bool:
	var n := done(s)
	var j: int = s.index_cuts.size()
	if n>=SIZE or not s.North.ring_complete(s) or not s.couplings[4]: return false
	if pin not in range(6) or k not in range(3) or used(s,pin) or not slots(s,k): return false
	if room(s)<=0: return false
	var price: int = COST[material(n,pin)]
	if s.brass<price: return false
	s.brass -= price
	var start: float = s.shafts[4] if n==j else s.index_cuts.back().finish
	s.index_cuts.append({"pin":pin,"head":k,"start":start,"finish":start+TAU*turns(n,pin)*TEETH[k]/32.,"load":load_at(n,pin,k)})
	if n==j: s.North.govern(s)
	else: prime_next(s)
	return true

# The first plate opens a return channel within a cutter. The second
# opens the shared reservoir for successive blanks of the same alloy.
static func reuse(n: int,current: Dictionary,pin: int,k: int) -> bool:
	if n<6 or not current.has("oiled"): return false
	return current.head==k or (n>=12 and material(n,current.pin)==material(n,pin))

static func prime_next(s):
	var n := done(s)
	if n<6: return
	for j in range(n+1,s.index_cuts.size()):
		var current: Dictionary = s.index_cuts[j-1]
		var next: Dictionary = s.index_cuts[j]
		if next.has("oiled"): continue
		if not reuse(n,current,next.pin,next.head): break
		next.oiled = current.oiled
		next.load *= .55

static func cancel(s) -> bool:
	if s.index_cuts.size()<=done(s)+1: return false
	var order: Dictionary = s.index_cuts.pop_back()
	s.brass += COST[material(done(s),order.pin)]
	return true

# The idle wheel's pump needs three revolutions to fill its oil cup.
static func pump(s,job: Dictionary,k: int) -> float:
	if not job or job.head==k or job.has("oiled"): return 0.
	return clampf((s.shafts[4]-job.start)*32./(TEETH[k]*TAU*3),0.,1.)

static func ready(s,k: int) -> bool:
	return pump(s,active(s),k)>=1.-1e-9

# The first finished plate trips an oil valve at half stroke. The
# second also lets the governor select feed, unless the player shifted.
# Split at the physical trip angle so offline play makes the same choice.
static func trip_angle(n: int,head: int,travel: float,oiled: bool) -> float:
	if n<6 or (n<12 and oiled): return INF
	var half := travel*.5
	if oiled: return half
	return maxf(half,TAU*3*TEETH[1 if head==0 else 0]/32.)

static func trip(s,job: Dictionary) -> float:
	if not s.governor or not job or job.has("coarse") or job.has("checked"): return INF
	return job.start+trip_angle(done(s),job.head,job.finish-job.start,job.has("oiled"))

static func service(s):
	if not s.couplings[4]: return
	var job := active(s)
	if s.shafts[4]+1e-8<trip(s,job): return
	job.checked = true
	if not job.has("oiled") and oil(s,fast_idle(job)): job.auto_oil = true
	if adjustable(s) and seconds(s,job,COARSE)<seconds(s,job,1.):
		if shift(s): job.auto_feed = true

static func oil(s,k: int) -> bool:
	if k not in range(3) or not ready(s,k): return false
	var job := active(s)
	job.oiled = k
	job.load *= .55
	prime_next(s)
	s.North.govern(s)
	return true

# The two unused spindles sort steel chips. The faster one clears
# the flutes under suction, the slower one presses the chips for sale.
const SALVAGE := 50000
const CLEARED := .65

static func swarf(s) -> bool:
	var job := active(s)
	return job.has("oiled") and not job.has("chips") and material(done(s),job.pin)==2 and progress(s,job)>=.5

static func fast_idle(job: Dictionary) -> int:
	return 1 if job.head==0 else 0

static func route(s,k: int) -> bool:
	if k not in range(3) or not swarf(s) or not s.couplings[4]: return false
	var job := active(s)
	if job.head==k: return false
	job.chips = k
	if k==fast_idle(job):
		job.load *= CLEARED
		s.North.govern(s)
	else:
		s.brass += SALVAGE
	return true

# A lubricated cutter can shift the feed screw into a coarser pitch
# after the pilot groove. The line must supply proportionally more torque.
const COARSE := 1.5

static func progress(s,job: Dictionary) -> float:
	var base: float = job.get("depth",0.)
	var anchor: float = job.get("anchor",job.start)
	return clampf(base+(1.-base)*(s.shafts[4]-anchor)/(job.finish-anchor),0.,1.)

static func adjustable(s) -> bool:
	var job := active(s)
	return done(s)>=12 and job.has("oiled") and progress(s,job)>=.25

static func factor(job: Dictionary) -> float:
	return 1./COARSE if job.get("coarse",false) else COARSE

# Feed pitch changes both load and travel. Clearing chips changes
# friction only, so the same number of shaft turns remains.
static func seconds(s,job: Dictionary,ratio: float,friction := 1.) -> float:
	return duration(s,job.finish-s.shafts[4],job.load*ratio*friction,ratio)

static func duration(s,travel: float,load: float,ratio := 1.) -> float:
	if not s.couplings[4]: return INF
	var slot: int = s.North.governor_slot(s,load) if s.governor else s.couplings[4]
	var rpm: float = s.North.forecast(s,slot,load).y
	return travel*60./(TAU*rpm*ratio) if rpm>0. else INF

static func estimate(s,n: int,pin: int,k: int,oiled: bool) -> float:
	var travel: float = TAU*turns(n,pin)*TEETH[k]/32.
	var load := load_at(n,pin,k)*(.55 if oiled else 1.)
	var split := trip_angle(n,k,travel,oiled) if s.governor else INF
	if split>=travel: return duration(s,travel,load)
	var first := duration(s,split,load)
	if not oiled: load *= .55
	var rest := duration(s,travel-split,load)
	if n>=12: rest = minf(rest,duration(s,travel-split,load*COARSE,COARSE))
	return first+rest

static func shift(s) -> bool:
	if not adjustable(s): return false
	var job := active(s)
	var ratio := factor(job)
	if ratio>1. and is_inf(seconds(s,job,ratio)): return false
	job.depth = progress(s,job)
	job.anchor = s.shafts[4]
	job.coarse = ratio>1.
	job.load *= ratio
	job.finish = job.anchor+(job.finish-job.anchor)/ratio
	# Move every waiting stroke by the same angle, preserving travel.
	var start: float = job.finish
	for j in range(done(s)+1,s.index_cuts.size()):
		var queued: Dictionary = s.index_cuts[j]
		queued.finish = start+(queued.finish-queued.start)
		queued.start = start
		start = queued.finish
	s.North.govern(s)
	return true
