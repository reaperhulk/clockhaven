extends RefCounted
## A 24-tooth sun drives either the three-arm carrier (ring brake)
## or the 60-tooth internal wheel (carrier brake). The boom has its
## own clutch, so its position survives a reversal or a paused lift.
const STOPS := [0,3,5,8,11,13,16,18,21,26,28,30]
const RADII := [8.1,9.3,7.15,7.74,9.6,7.35,8.57,9.82,7.51,9.47,7.23,9.18]
const RATIO := [24./84.,-24./60.]
const LEVELS := ["Pier","Workshop","Gallery","Roof","Lantern"]
const TOTAL := 60
const HOME := 24
const TRAINING := 5
const RELAY := 3
const WARM := .4
const MAST := 12
const TENSION := .12
const STEP := TAU/32.

static func open(s) -> bool:
	return s.Helio.count(s)==24

static func init(s):
	if open(s) and not s.fleet.has("rime"):
		s.fleet.rime = {"anchor":s.Honey.travel(s),"ring":0.,"sun":0.,"mode":0,
			"order":[],"tiers":[0,0,0,0,0,0,0,0,0,0,0,0],"jobs":[],"pins":[0,0,0]}

static func count(s) -> int:
	return s.fleet.rime.order.size() if s.fleet.has("rime") else 0

static func active(s) -> bool:
	return s.fleet.has("rime") and not s.fleet.rime.jobs.is_empty()

static func ratio(s) -> float:
	return s.Helio.ratio(s)*112./32.

static func angles(s) -> Array:
	var r: Dictionary = s.fleet.rime
	var delta: float = (s.Honey.travel(s)-r.anchor)*ratio(s)
	var sun: float = r.sun+delta
	var ring: float = r.ring+delta*RATIO[r.mode] if r.mode else r.ring
	return [sun,ring,(24.*sun+60.*ring)/84.]

static func shift(s,mode: int):
	var r: Dictionary = s.fleet.rime
	if r.mode==mode: return
	var phase := angles(s)
	r.sun = phase[0]
	r.ring = phase[1]
	r.anchor = s.Honey.travel(s)
	r.mode = mode

static func projected(s,i: int) -> int:
	var r: Dictionary = s.fleet.rime
	var level: int = r.tiers[i]
	for job in r.jobs:
		if job.site==i: level += 1
	return level

static func ready(s,i: int) -> bool:
	if i not in range(12): return false
	var level := projected(s,i)
	if level>=5: return false
	# The first footholds are beside the inlet. Routes can extend in
	# either direction. Every upper storey needs a neighbouring brace.
	var beside := maxi(projected(s,(i+11)%12),projected(s,(i+1)%12))
	return (level==0 and i in [8,9]) or beside>=maxi(1,level)

# Reach a dark site from either end of the ridge. After the first
# landing, one neighbour of height four suffices for a lantern.
# Include the paid queue in the skyline without modifying it.
static func lantern_path(s,target: int) -> Array:
	if target not in range(12) or projected(s,target)>=5: return []
	var best := []
	var cheapest := INF
	for direction in [-1,1]:
		var approach := []
		var i := target
		while not ready(s,i) and projected(s,i)==0:
			i = posmod(i+direction,12)
			approach.push_front(i)
		for side in [-1,1]:
			var partner := posmod(target+side,12)
			var heights := [projected(s,target),projected(s,partner)]
			var path := approach.duplicate()
			var price := 0
			for pier in approach:
				price += cost(pier,0)
				if pier==partner: heights[1] = 1
			while heights[0]<5:
				var k := 0 if heights[0]<=heights[1] else 1
				var pier := target if k==0 else partner
				price += cost(pier,heights[k])
				path.append(pier)
				heights[k] += 1
			if not best or path.size()<best.size() or (path.size()==best.size() and price<cheapest):
				best = path
				cheapest = price
	return best

static func dispatch_ready(s) -> bool:
	return open(s) and s.fleet.has("rime") and s.fleet.rime.tiers.count(5)>=2

# Freeze the order on pickup. A lift may land before release, but that
# must never expand the purchase to fill the newly vacant slot.
static func dispatch(s,target: int,limit: int) -> Dictionary:
	if not dispatch_ready(s) or s.Honey.pending(s): return {}
	if limit<=0 or target not in range(12) or s.fleet.rime.jobs.size()>=capacity(s): return {}
	var trial = s.simulation_copy()
	var r: Dictionary = trial.fleet.rime
	var plan := lantern_path(trial,target).slice(0,mini(limit,capacity(s)-r.jobs.size()))
	if not plan: return {}
	var price := 0
	var turns := [0.,0.]
	var peak := [0.,0.]
	var orders := [[],[]]
	for i in plan:
		var slow := route(trial,i,0)
		var fast := route(trial,i,1)
		price += cost(i,slow.tier)
		for k in 2:
			var job := fast if k and cycles(fast)/absf(RATIO[1])<cycles(slow)/RATIO[0] else slow
			orders[k].append(job.mode)
			turns[k] += cycles(job)/absf(RATIO[job.mode])
			peak[k] = maxf(peak[k],effort(trial,job))
		r.jobs.append(slow)
	return {"sites":plan,"price":price,"orders":orders,"peak":peak,"turns":turns}

static func book_dispatch(s,target: int,k: int,offer: Dictionary) -> bool:
	if not offer or k not in [0,1] or s.brass<offer.price: return false
	if dispatch(s,target,offer.sites.size())!=offer: return false
	for j in offer.sites.size():
		if not submit(s,offer.sites[j],offer.orders[k][j]): return false
	return true

static func capacity(s) -> int:
	return 2+s.fleet.rime.pins[0]

static func spare(s) -> int:
	var r: Dictionary = s.fleet.rime
	return mini(9,count(s)/6)-r.pins[0]-r.pins[1]-r.pins[2]

static func pin(s,k: int) -> bool:
	if not s.fleet.has("rime") or k not in range(3) or not spare(s) or s.fleet.rime.pins[k]>=3: return false
	s.fleet.rime.pins[k] += 1
	refit(s)
	return true

static func can_move(s,src: int,dst: int) -> bool:
	if not s.fleet.has("rime") or count(s)>=TOTAL or src not in range(3) or dst not in range(3) or src==dst: return false
	var r: Dictionary = s.fleet.rime
	return r.pins[src]>0 and r.pins[dst]<3 and (src!=0 or r.jobs.size()<capacity(s))

static func move_pin(s,src: int,dst: int) -> bool:
	if not can_move(s,src,dst): return false
	var pins: Array = s.fleet.rime.pins
	pins[src] -= 1
	pins[dst] += 1
	refit(s)
	return true

# The moving hook is already rigged. Rebuild the waiting jobs from
# their original wind exposure so repeated changes never compound.
static func refit(s):
	var r: Dictionary = s.fleet.rime
	for j in range(1,r.jobs.size()): size_job(r.jobs[j],r.pins)

static func size_job(job: Dictionary,pins: Array):
	job.weight = (62.+job.tier*11.+job.wind*12.)*RADII[job.site]/8.*(1.-.11*pins[1])
	job.hoist = (.34+job.tier*.037+job.wind*.021)*(1.-.11*pins[2])

static func cost(i: int,level: int) -> int:
	return (4+level+(2 if RADII[i]>9. else 0))*300000

static func head(s) -> int:
	var r: Dictionary = s.fleet.rime
	return STOPS[r.order.back()] if r.order else HOME

static func route(s,i: int,mode: int) -> Dictionary:
	var r: Dictionary = s.fleet.rime
	var start: int = STOPS[r.jobs.back().site] if r.jobs else head(s)
	var stop: int = STOPS[i]
	var steps := posmod(stop-start,32) if mode==0 else -posmod(start-stop,32)
	var tier := projected(s,i)
	# A westerly crosswind loads exposed spans. Shelter grows as the
	# neighbouring piers are rebuilt, including earlier booked work.
	var shelter := mini(projected(s,(i+11)%12),projected(s,(i+1)%12))
	var wind := maxi(0,tier+1-shelter)
	var job := {"site":i,"tier":tier,"start":start,"steps":steps,"mode":mode,"wind":wind,"brace":-1}
	size_job(job,r.pins)
	return job

static func cycles(job: Dictionary) -> float:
	return absf(job.steps)/32.+job.hoist

static func crane_torque(job: Dictionary) -> float:
	return job.weight*(.68 if job.brace>=0 else 1.)*(.6 if job.has("light") else 1.)

static func effort(s,job: Dictionary) -> float:
	return crane_torque(job)*absf(RATIO[job.mode])*ratio(s)

static func load_at(s) -> float:
	return effort(s,s.fleet.rime.jobs.front())

static func forecast(s,job: Dictionary) -> Vector3:
	var v: Vector3 = s.Delta.output(s,effort(s,job))
	var rpm: float = v.z*ratio(s)*absf(RATIO[job.mode])
	return Vector3(v.x,v.y,60.*cycles(job)/maxf(.001,rpm))

static func plan(s):
	var job: Dictionary = s.fleet.rime.jobs.front()
	shift(s,job.mode)
	var h: Dictionary = s.fleet.hive
	h.travel = s.Honey.travel(s)
	h.anchor = s.shafts[4]
	h.start = h.travel
	h.stop = h.start+TAU*cycles(job)/(ratio(s)*absf(RATIO[job.mode]))
	s.Honey.tune(s)
	if automatic(s): rig(s)

static func submit(s,i: int,mode: int) -> bool:
	if not open(s) or s.Honey.pending(s) or mode not in range(2): return false
	init(s)
	var r: Dictionary = s.fleet.rime
	if r.jobs.size()>=capacity(s) or not ready(s,i): return false
	var job := route(s,i,mode)
	var price := cost(i,job.tier)
	if s.brass<price: return false
	s.brass -= price
	r.jobs.append(job)
	if r.jobs.size()==1: plan(s)
	elif automatic(s) and r.jobs.size()+count(s)==TOTAL: rig(s)
	return true

static func refund(s) -> bool:
	if not active(s) or s.fleet.rime.jobs.size()<2: return false
	var job: Dictionary = s.fleet.rime.jobs.pop_back()
	s.brass += cost(job.site,job.tier)
	return true

static func progress(s) -> float:
	if not active(s): return 0.
	var h: Dictionary = s.fleet.hive
	return clampf((s.Honey.travel(s)-h.start)/(h.stop-h.start),0.,1.)

static func support(s,i: int) -> bool:
	if not active(s) or i not in range(12): return false
	var r: Dictionary = s.fleet.rime
	var job: Dictionary = r.jobs.front()
	return job.brace<0 and r.tiers[i]>0 and posmod(job.site-i,12) in [1,11]

static func trained(s) -> int:
	return s.fleet.rime.get("training",0)

static func automatic(s) -> bool:
	return s.fleet.rime.get("automatic",false)

static func neighbour(s) -> int:
	if not active(s): return -1
	var site: int = s.fleet.rime.jobs[0].site
	for i in [(site+11)%12,(site+1)%12]:
		if support(s,i): return i
	return -1

static func toggle(s) -> bool:
	if not s.fleet.has("rime") or count(s)>=TOTAL or trained(s)<TRAINING: return false
	s.fleet.rime.automatic = not automatic(s)
	if automatic(s): rig(s)
	return true

# Stop at a shaft angle so a long offline step and a live lift tension
# the same line at the same position. A stalled lift can brace at once.
static func trip(s) -> float:
	if not automatic(s) or neighbour(s)<0: return INF
	var h: Dictionary = s.fleet.hive
	return lerpf(h.start,h.stop,TENSION)

static func rig(s):
	var i := neighbour(s)
	if i>=0 and can_brace(s): brace(s,i)
	# A trained crew runs heat along the guy line as it tightens.
	if relay(s):
		var lamp := source(s)
		if lamp>=0: warm(s,lamp)

# A lantern warms the two closest piers on each side. When the
# entire ridge is booked the completed circuit reaches any pier.
static func reaches(s,i: int) -> bool:
	if not active(s): return false
	var r: Dictionary = s.fleet.rime
	if i==MAST: return r.jobs[0].tier>=3 and not r.tiers.has(5)
	if i not in range(12) or r.tiers[i]!=5: return false
	return count(s)+r.jobs.size()==TOTAL or posmod(r.jobs[0].site-i,12) in [1,2,10,11]

static func relay(s) -> bool:
	return automatic(s) and s.fleet.rime.get("warmups",0)>=RELAY and s.fleet.rime.tiers.has(5)

static func source(s) -> int:
	if not active(s): return -1
	var job: Dictionary = s.fleet.rime.jobs[0]
	if job.brace<0 or job.has("light"): return -1
	if reaches(s,MAST): return MAST
	for offset in [1,-1,2,-2,3,-3,4,-4,5,-5,6]:
		var i := posmod(job.site+offset,12)
		if reaches(s,i): return i
	return -1

static func can_light(s) -> bool:
	return source(s)>=0 and progress(s)>=WARM-1.e-8

static func light(s,i: int,order: int) -> bool:
	if order!=count(s) or not reaches(s,i) or not can_light(s): return false
	var r: Dictionary = s.fleet.rime
	if count(s)+r.jobs.size()<TOTAL:
		r.warmups = mini(RELAY,r.get("warmups",0)+1)
	warm(s,i)
	return true

static func warm(s,i: int):
	s.fleet.rime.jobs[0].light = i
	s.Honey.tune(s)

static func advice(s) -> Array:
	if not s.fleet.has("rime"): return ["Tap pier 9 or 10","Compare the two crane routes"]
	var r: Dictionary = s.fleet.rime
	if can_light(s) and reaches(s,MAST): return ["Drag the mast light to the gold pier","Warm the winch for 40% less torque"]
	if can_light(s): return ["Drag a lit lantern to the gold pier","Warm the winch for 40% less torque"]
	if trained(s)==TRAINING and not r.has("automatic"):
		return ["Tap Auto brace","Secure each lift at 12% travel"]
	var i := neighbour(s)
	if i>=0 and not automatic(s) and can_brace(s):
		return ["Drag pier %d to %d"%[i+1,r.jobs[0].site+1],"Brace the crane to save 32% torque"]
	if spare(s): return ["Spend a lift pin","Add a slot or cut load or winch turns"]
	if s.Ember.preparing(s): return ["Emberfall is ready for fitting","Press E to build while the crane works"]
	if not count(s) and not active(s): return ["Tap pier 9 or 10","Drag a gear handle to the pier"]
	if r.jobs.size()>=capacity(s): return ["Crane queue full","Tap a pier to plan the next lift"]
	if dispatch_ready(s): return ["Drag a dark pier to a handle","Book its lantern route in open slots"]
	return ["Tap a numbered pier","Compare routes, then drag a handle"]

static func can_brace(s) -> bool:
	return active(s) and (progress(s)>=TENSION-1.e-8 or s.Honey.forecast(s,s.Honey.gear(s)).z<=0.)

static func brace(s,i: int) -> bool:
	if not support(s,i) or not can_brace(s): return false
	s.fleet.rime.jobs[0].brace = i
	if not automatic(s): s.fleet.rime.training = mini(TRAINING,trained(s)+1)
	s.Honey.tune(s)
	return true

static func finish(s):
	var r: Dictionary = s.fleet.rime
	var job: Dictionary = r.jobs.pop_front()
	r.order.append(job.site)
	r.tiers[job.site] += 1
	if r.jobs: plan(s)
	elif s.Ember.active(s): s.Ember.plan(s)
	else: s.Honey.tune(s)
