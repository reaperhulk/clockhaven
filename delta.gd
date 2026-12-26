extends RefCounted
## The delta grows as a rooted tree. Each layshaft carries opposite sizes
## on its lower and upper decks. Their sum keeps every street 6.4 units long.
const SIZE := 36
const GATE := 36
const TEETH := [36,32,28]
const TERRAIN := ["Salt flat","Reed bed","Basalt reef"]
const WORKS := ["Sluice","Foundry","Windmill"]
const TILES := [
	Vector2i(0,1),Vector2i(-1,1),Vector2i(1,1),Vector2i(-2,1),Vector2i(2,1),
	Vector2i(-3,2),Vector2i(-2,2),Vector2i(-1,2),Vector2i(0,2),Vector2i(1,2),Vector2i(2,2),Vector2i(3,2),
	Vector2i(-3,3),Vector2i(-2,3),Vector2i(0,3),Vector2i(1,3),Vector2i(2,3),Vector2i(3,3),
	Vector2i(-3,4),Vector2i(-2,4),Vector2i(-1,4),Vector2i(0,4),Vector2i(1,4),Vector2i(3,4),
	Vector2i(-3,5),Vector2i(-2,5),Vector2i(-1,5),Vector2i(0,5),Vector2i(1,5),Vector2i(2,5),Vector2i(3,5),
	Vector2i(-2,6),Vector2i(-1,6),Vector2i(0,6),Vector2i(1,6),Vector2i(2,6),Vector2i.ZERO]
const SOIL := [0,2,1,1,0, 2,0,1,2,0,2,1, 1,2,1,2,0,1, 0,1,0,2,1,2, 2,0,1,0,2,1,0, 2,1,2,0,2]

static func open(s) -> bool:
	return s.Organ.count(s)==18

static func init(s):
	if open(s) and not s.fleet.has("delta"):
		s.fleet.delta = {"links":{},"order":[],"queue":[],"levels":[0,0,0],"loans":[],"drag":0.}

static func active(s) -> bool:
	return s.fleet.has("delta") and s.fleet.delta.queue.size()>0

static func count(s) -> int:
	return s.fleet.delta.links.size() if s.fleet.has("delta") else 0

static func adjacent(a: int,b: int) -> bool:
	return a in range(SIZE+1) and b in range(SIZE) and TILES[a].distance_squared_to(TILES[b])==1

static func rank_at(s,i: int) -> int:
	if i==GATE: return 1
	var d: Dictionary = s.fleet.delta
	if d.links.has(i): return d.links[i].rank
	for job in d.queue:
		if job.site==i: return job.rank
	return -1

static func possible(s,a: int,b: int) -> bool:
	return adjacent(a,b) and rank_at(s,a)>=0 and rank_at(s,b)<0

static func ratio(rank: int) -> float:
	return float(64-TEETH[rank])/TEETH[rank]

static func level(s,k: int) -> int:
	var d: Dictionary = s.fleet.delta
	return staffed(d,k,d.levels[k])

static func staffed(d: Dictionary,k: int,stations: int) -> int:
	var value := stations/3
	for pair in d.loans:
		if pair.x==k: value -= 1
		if pair.y==k: value += 1
	return mini(3,value)

# Reassign a trained crew without rebuilding a branch. Return its
# badge to the home guild to release the loan. Never strand a queue.
static func transfer(s,a: int,b: int) -> Dictionary:
	if not s.fleet.has("delta") or a not in range(3) or b not in range(3) or a==b: return {}
	var d: Dictionary = s.fleet.delta
	var loans: Array = d.loans.duplicate()
	var back := loans.find(Vector2i(b,a))
	if back>=0:
		loans.remove_at(back)
	else:
		if loans.size()>=mini(3,count(s)/9):
			return {"reason":"Return a crew first" if loans else "Finish nine stations to lend a crew"}
		if level(s,b)>=3: return {"reason":WORKS[b]+" is fully staffed"}
		var native: int = d.levels[a]/3
		for pair in loans:
			if pair.x==a: native -= 1
			if pair.x==b or pair.y==a: return {"reason":"Return the borrowed crew first"}
		if native<=0: return {"reason":"Train a "+WORKS[a]+" crew first"}
		loans.append(Vector2i(a,b))
	var team := {"loans":loans}
	var levels := []
	for k in 3: levels.append(staffed(team,k,d.levels[k]))
	if d.queue.size()>2+levels[2]:
		return {"reason":"Last queue slot in use   •   Finish a station or refund last"}
	return {"loans":loans,"levels":levels,"returning":back>=0}

static func lend(s,a: int,b: int) -> bool:
	var plan := transfer(s,a,b)
	if not plan.has("loans"): return false
	s.fleet.delta.loans = plan.loans
	s.Honey.tune(s)
	return true

# Only Sluice staffing changes a running pump. Leave the current screw
# and gate positions alone and forecast the new steady pump speed.
static func pump_change(s,sluices: int) -> Dictionary:
	var job: Dictionary = s.fleet.delta.queue[0]
	var r := ratio(job.rank)
	var load := staffed_load(s,sluices)
	return {"load":load/r,"rpm":steady_rpm(s,load)*r}

static func steady_rpm(s,load: float) -> float:
	var extra := load-load_at(s)
	var k: int = s.Honey.gear(s)
	if s.Honey.shifting(s) and s.couplings[4]: k = s.Honey.best_gear(s,extra)
	return s.Honey.forecast(s,k,extra).z

static func idle_load(s) -> float:
	return s.fleet.delta.drag if s.fleet.has("delta") else 0.


static func capacity(s) -> int:
	return 2+level(s,2)

static func price(i: int) -> int:
	return (6+SOIL[i]*2+TILES[i].y)*1000000

static func effort(s,i: int,rank: int) -> float:
	return pump_load(i,rank,level(s,0))

static func pump_load(i: int,rank: int,sluices: int) -> float:
	return [7.,14.,22.][SOIL[i]]*ratio(rank)*(1.-.11*sluices)

static func turns(s,i: int) -> float:
	return cut(i,level(s,1))

static func cut(i: int,foundries: int) -> float:
	return (7.+TILES[i].y+SOIL[i])*(1.-.1*foundries)

static func friction(rank: int) -> float:
	return .04*ratio(rank)

# Jobs commit in order. A crew trained by an earlier site is available
# when we cut this screw. This site's own reward only applies afterward.
static func prospect(s,i: int,rank: int) -> Dictionary:
	var d: Dictionary = s.fleet.delta
	var counts: Array = d.levels.duplicate()
	var drag := 0.
	for job in d.queue:
		counts[job.rank] += 1
		drag += friction(job.rank)
	var load := pump_load(i,rank,staffed(d,0,counts[0]))
	var revolutions := cut(i,staffed(d,1,counts[1]))
	var rpm := output(s,load+drag).z*ratio(rank)
	var before := staffed(d,rank,counts[rank])
	var after := staffed(d,rank,counts[rank]+1)
	return {"load":load,"turns":revolutions,"rpm":rpm,"before":before,"after":after,
		"step":int(counts[rank])%3+1,"seconds":60.*revolutions/rpm if rpm>0. else INF}

static func output(s,load: float) -> Vector3:
	var best := Vector3.ZERO
	for k in 3:
		var r: float = s.Honey.ratio(k)
		var torque: float = (s.Honey.torque(s)-s.Honey.work(s)+load)*r+(s.Rounds.LOAD if s.round_stop>0 else 0.)
		for slot in [1,2]:
			var f: Vector2 = s.North.forecast(s,slot,torque)
			if f.y*r>best.z: best = Vector3(torque,f.x,f.y*r)
	return best

static func plan(s):
	var h: Dictionary = s.fleet.hive
	var job: Dictionary = s.fleet.delta.queue.front()
	h.travel = s.Honey.travel(s)
	h.anchor = s.shafts[4]
	h.start = h.travel
	# Capture the feed pitch at engagement. A later loan can reduce
	# torque immediately but cannot change an already cut lead screw.
	var length := turns(s,job.site)
	if job.has("cast"): length *= .8
	h.stop = h.start+TAU*length/ratio(job.rank)
	job.help = []
	s.Honey.tune(s)

static func submit(s,a: int,i: int,k: int) -> bool:
	if not open(s) or s.Honey.pending(s) or k not in range(3): return false
	init(s)
	var d: Dictionary = s.fleet.delta
	if not possible(s,a,i) or d.queue.size()>=capacity(s) or s.brass<price(i): return false
	var rank := rank_at(s,a)+k-1
	if rank not in range(3): return false
	s.brass -= price(i)
	d.queue.append({"parent":a,"site":i,"pair":k,"rank":rank})
	if d.queue.size()==1: plan(s)
	return true

static func refund(s) -> bool:
	if not active(s) or s.fleet.delta.queue.size()<2: return false
	var queue: Array = s.fleet.delta.queue
	var site: int = queue.pop_back().site
	for key in ["mould","recast"]:
		if queue[0].get(key,-1)==site: queue[0].erase(key)
	s.brass += price(site)
	return true

static func progress(s) -> float:
	if not active(s): return 0.
	var h: Dictionary = s.fleet.hive
	return clampf(inverse_lerp(h.start,h.stop,s.Honey.travel(s)),0.,1.)

static func load_at(s) -> float:
	return staffed_load(s,level(s,0))

static func staffed_load(s,sluices: int) -> float:
	var job: Dictionary = s.fleet.delta.queue.front()
	return pump_load(job.site,job.rank,sluices)*(1.-relief(job)*.01)*(2. if doubled(s) else 1.)

# Opening the bypass leaves the yoke coupled but recirculates its water.
# With the bypass closed both pumps work against the same head.
static func auxiliary(s) -> bool:
	if not active(s): return false
	var job: Dictionary = s.fleet.delta.queue.front()
	return not job.help.is_empty() and not job.has("recovered") and not job.has("reinvested")

static func doubled(s) -> bool:
	return auxiliary(s) and s.fleet.delta.queue.front().get("boost",false)

static func preview(s) -> Vector3:
	if not auxiliary(s): return Vector3.ZERO
	var extra := load_at(s)*(-.5 if doubled(s) else 1.)
	var best: Vector3 = s.Honey.forecast(s,s.Honey.gear(s),extra)
	if s.Honey.shifting(s) and s.couplings[4]:
		for k in 3:
			var candidate: Vector3 = s.Honey.forecast(s,k,extra)
			if candidate.z>best.z: best = candidate
	return best

static func engage(s,site: int,enabled: bool) -> bool:
	if not auxiliary(s) or doubled(s)==enabled: return false
	var job: Dictionary = s.fleet.delta.queue.front()
	if job.site!=site: return false
	var h: Dictionary = s.fleet.hive
	var at: float = s.Honey.travel(s)
	# Change the displacement per revolution about the current angle.
	# Both the reclaimed fraction and the physical shaft stay continuous.
	var scale := .5 if enabled else 2.
	h.start = at+(h.start-at)*scale
	h.stop = at+(h.stop-at)*scale
	job.boost = enabled
	if enabled and job.has("outlet"):
		job.erase("passed")
		job.screen_at = progress(s)
	elif not enabled:
		job.erase("grip")
		job.erase("reserve")
		job.erase("screen_at")
		job.erase("mould")
	s.Honey.tune(s)
	return true

static func relief(job: Dictionary) -> int:
	return 23*job.help.size()+(17 if job.has("outlet") else 0)

# The exposed terrace can drain under gravity through one of the
# fitted channels. The gate stays open until the station is complete.
static func draining(s) -> bool:
	if not active(s): return false
	var job: Dictionary = s.fleet.delta.queue.front()
	return not job.help.is_empty() and not job.has("outlet") and progress(s)+1e-8>=.55

static func drain(s,i: int,a: int) -> bool:
	if not draining(s): return false
	var job: Dictionary = s.fleet.delta.queue.front()
	if job.site!=i or a not in job.help: return false
	job.outlet = a
	# Twin flow through an open drain washes brass cuttings into a
	# screen. Opening the bypass early loses the collected material.
	if doubled(s): job.screen_at = progress(s)
	s.Honey.tune(s)
	return true

static func screen_ready(job: Dictionary) -> float:
	if job.has("spent"): return INF
	return maxf(.75,job.screen_at+.15) if job.has("screen_at") else INF

# Completed outlets teach the two positions of the automatic gate.
# Old saves already contain the outlet on each finished connection.
static func drains(s) -> int:
	var n := 0
	for link in s.fleet.delta.links.values():
		if link.has("outlet"):
			n += 1
			if n==3: break
	return n

static func gates(s) -> bool:
	return s.fleet.delta.get("gates",false)

# A return pipe is a local commitment. Its two stops follow terrace
# travel even if the player later switches off the network cam.
# A dry pipe can carry a valve setting. Compare both choices over the
# same remaining travel, including the drain at 55% and both governors.
static func pipe_quote(s,rpm := -1.) -> Vector2:
	if not active(s): return Vector2(INF,INF)
	var job: Dictionary = s.fleet.delta.queue[0]
	if not job.has("pipe") and (gates(s) or job.help or progress(s)>=.55): return Vector2(INF,INF)
	if job.has("primed") or job.has("boost"): return Vector2(INF,INF)
	if rpm<0.: rpm = s.Honey.forecast(s,s.Honey.gear(s)).z
	var curves := pump_curves(s)
	if job.help:
		# A return stroke after the inlet opens starts the second
		# pump immediately. Include any additional manual diversion.
		var twin := pump_rpm(curves,2.*load_at(s))
		var left := flow_time(s,rpm,false,0,curves)
		return Vector2(left,flow_time(s,twin,true,0,curves) if 2.*twin>rpm else INF)
	return Vector2(flow_time(s,rpm,false,1,curves),flow_time(s,rpm,false,2,curves))

static func return_stroke(s,inlet: int,site: int) -> bool:
	if not active(s) or inlet<0: return false
	var job: Dictionary = s.fleet.delta.queue[0]
	if job.site!=site or job.get("pipe",-1)!=inlet: return false
	var quote := pipe_quote(s)
	if quote.y>=quote.x: return false
	if job.help: return engage(s,site,true)
	job.primed = true
	return true

# Every valve position uses the same resistance and unloaded speed for
# a given drum. Sample that line once per available drum, then reflect
# each pump load through the allowed inlet gears. Never cache across
# frames because a shift or a crew loan can change the result.
static func pump_curves(s,compare := false) -> Array:
	var idle: float = s.Honey.torque(s)-load_at(s)
	var extra: float = s.Rounds.LOAD if s.round_stop>0 else 0.
	var drum: int = s.couplings[4]
	var auto_inlet: bool = s.Honey.shifting(s) and drum!=0
	var curves := [[],[],[]] if compare else []
	var slots := [1,2] if s.governor else [drum]
	# With both controls manual, include one upstream shift keeping
	# the current inlet gear. Only suggest a single change at a time.
	if compare and drum and not s.governor and not auto_inlet:
		slots.append(3-drum)
		curves.append([])
	for slot in slots:
		var line: Vector2 = s.North.forecast(s,slot,0.)
		if line.x<=0.: continue
		var upstream: bool = not s.governor and slot!=drum
		for k in ([0,1,2] if auto_inlet or compare and not upstream else [s.Honey.gear(s)]):
			var r: float = s.Honey.ratio(k)
			# Store pump-side stall torque and rpm per N·m of headroom.
			var group: Array = curves[3 if upstream else k] if compare else curves
			group.append(Vector2((line.x-extra)/r-idle,line.y*r*r/line.x))
	return curves

static func pump_rpm(curves: Array,load: float) -> float:
	var best := 0.
	for line: Vector2 in curves:
		best = maxf(best,(line.x-load)*line.y)
	return best

# Compare fixed inlet gears through all scheduled valves. Keep the
# upstream governor free to shift, even when the inlet is locked.
static func gear_times(s) -> Array[float]:
	var times: Array[float] = []
	if not active(s): return times
	var load := load_at(s)
	for curves in pump_curves(s,true):
		times.append(flow_time(s,pump_rpm(curves,load),false,0,curves))
	return times

static func faster_gear(s,times: Array[float]) -> int:
	if not times or s.Honey.shifting(s): return -1
	var best := times.find(times.min())
	return best if times[best]+3.<times[s.Honey.gear(s)] else -1

# Convert the selected drum's available torque back through the inlet
# and the station train, after the other connected loads are paid.
static func pump_budget(s,k: int) -> Vector3:
	var v: Vector3 = s.Honey.forecast(s,k)
	var r := ratio(s.fleet.delta.queue[0].rank)
	var demand := load_at(s)/r
	var available: float = demand+(v.y-v.x)/(r*s.Honey.ratio(k))
	return Vector3(demand,maxf(0.,available),v.z*r)

static func open_inlet(s,job: Dictionary,inlet: int):
	if not divert(s,inlet): return
	if not job.erase("primed"): return
	# Load or manual gearing can change between pickup and the gate.
	var single: float = s.Honey.forecast(s,s.Honey.gear(s)).z
	if preview(s).z*2.>single: engage(s,job.site,true)

static func lay_pipe(s,site: int,inlet: int,prime := false) -> bool:
	if not active(s) or gates(s) or progress(s)>=.55: return false
	var job: Dictionary = s.fleet.delta.queue.front()
	if site!=job.site or job.has("pipe") or job.has("outlet"): return false
	if job.help.is_empty():
		if not can_help(s,inlet): return false
		if prime:
			var quote := pipe_quote(s)
			if not is_finite(quote.y) or quote.y>=quote.x: return false
			job.primed = true
		if progress(s)>=.15: open_inlet(s,job,inlet)
	elif prime or inlet not in job.help: return false
	job.pipe = inlet
	return true

static func gate_stop(s) -> float:
	if not active(s): return INF
	var job: Dictionary = s.fleet.delta.queue.front()
	if job.has("outlet") or (not gates(s) and not job.has("pipe")): return INF
	var h: Dictionary = s.fleet.hive
	return lerpf(h.start,h.stop,.15 if job.help.is_empty() else .55)

static func trip(s):
	var job: Dictionary = s.fleet.delta.queue.front()
	if job.help.is_empty(): open_inlet(s,job,job.get("pipe",job.parent))
	else: drain(s,job.site,job.get("pipe",job.help[0]))

static func toggle_gates(s) -> bool:
	if not s.fleet.has("delta") or count(s)==SIZE or drains(s)<3: return false
	s.fleet.delta.gates = not gates(s)
	if not gates(s) and active(s) and not s.fleet.delta.queue[0].has("outlet"):
		s.fleet.delta.queue[0].erase("mould")
	# A late engagement can cross both cam positions at once.
	for step in 2:
		if gate_stop(s)>s.Honey.travel(s): break
		trip(s)
	return true

# Count completed stations only. Old saves already keep the amount
# recovered on each link, so no separate unlock counter is necessary.
static func trained(s) -> int:
	var screens := 0
	for job in s.fleet.delta.links.values():
		if job.has("recovered"):
			screens += 1
			if screens==3: break
	return screens

static func unfunded(s) -> float:
	var total := 0
	for i in SIZE:
		if rank_at(s,i)<0: total += price(i)
	return maxf(0.,total-s.brass)

static func automatic(s) -> bool:
	return s.fleet.delta.get("crew",false)

static func toggle(s) -> bool:
	if not s.fleet.has("delta") or count(s)==SIZE or trained(s)<3: return false
	s.fleet.delta.crew = not automatic(s)
	if automatic(s) and salvage(s)>0: collect(s)
	return true

# A trained screen crew can sort the cuttings into one waiting mould.
# The choice stays reversible until the screen actually fills.
static func casting(s) -> bool:
	if not doubled(s): return false
	var d: Dictionary = s.fleet.delta
	var j: Dictionary = d.queue[0]
	return (screen_ready(j)<1. or (gates(s) and not j.has("outlet"))) and trained(s)==3

static func mould(s,i: int) -> Dictionary:
	var q: Array = s.fleet.delta.queue
	for k in range(1,q.size()):
		if q[k].site==i and not q[k].has("cast"): return q[k]
	return {}

# A queued mould can outlast the crew's collection by a few turns.
# Reinvest only its own refund, without reopening the bypass.
static func recast_site(s) -> int:
	if not active(s): return -1
	var j: Dictionary = s.fleet.delta.queue.front()
	if not j.has("recast") or not j.has("recovered") or j.recovered>s.brass: return -1
	return j.recast if mould(s,j.recast) else -1

static func route_screen(s,source: int,site: int) -> bool:
	if site>=0 and site==recast_site(s):
		var owner: Dictionary = s.fleet.delta.queue.front()
		if owner.site!=source: return false
		s.brass -= owner.recovered
		owner.reinvested = owner.recovered
		owner.erase("recovered")
		owner.erase("recast")
		owner.spent = site
		mould(s,site).cast = source
		return true
	if not casting(s): return false
	var job: Dictionary = s.fleet.delta.queue[0]
	if source!=job.site or not mould(s,site): return false
	if job.get("mould",-1)==site: job.erase("mould")
	else:
		job.mould = site
		if salvage(s)>0: collect(s)
	return true

# Include shafts already paid for. Stop as soon as any affordable
# station can be reached from this network.
static func can_book(s) -> bool:
	for i in SIZE:
		if price(i)>s.brass or rank_at(s,i)>=0: continue
		for a in SIZE+1:
			if adjacent(a,i) and rank_at(s,a)>=0: return true
	return false

# A station can change its parent's speed by only one step. Prefer
# training the chosen crew, then short cuts with two diversion inlets.
# Build the frontier once per layout. Income only changes affordability.
static func branch(s,preferred: int,cache: Dictionary) -> Dictionary:
	if not s.fleet.has("delta") or count(s)==SIZE or s.Honey.pending(s): return {}
	var d: Dictionary = s.fleet.delta
	if d.queue.size()>=capacity(s): return {}
	var ranks := PackedInt32Array()
	ranks.resize(SIZE+1)
	ranks.fill(-1)
	ranks[GATE] = 1
	for i in d.order: ranks[i] = d.links[i].rank
	var counts: Array = d.levels.duplicate()
	for job in d.queue:
		ranks[job.site] = job.rank
		counts[job.rank] += 1
	var key := [ranks,preferred,d.loans.duplicate()]
	if cache.get("layout",[])!=key:
		cache.layout = key
		cache.options = []
		for i in SIZE:
			if ranks[i]>=0: continue
			var parents := []
			for offset in [Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN]:
				var a := TILES.find(TILES[i]+offset)
				if a>=0 and ranks[a]>=0: parents.append(a)
			for a in parents:
				for k in 3:
					var rank := ranks[a]+k-1
					if rank not in range(3): continue
					var level_now := staffed(d,rank,counts[rank])
					var step := int(counts[rank])%3+1
					# Guild preference outweighs staffing. Aim for a first
					# crew in each guild before training second crews.
					var score := 1000 if preferred==rank else 0
					if level_now<3:
						score += 100*(3-level_now)+20*step+[2,4,0][rank]
					score += 4*mini(2,parents.size())-price(i)/1000000
					if rank==2-SOIL[i]: score += 2
					if k==1: score += 1
					cache.options.append({"kind":"Link","src":a,"dst":i,"pair":k,"rank":rank,
						"score":score,"step":step,"level":level_now})
		cache.options.sort_custom(func(a,b):return a.score>b.score)
	for option in cache.options:
		if price(option.dst)<=s.brass: return option
	return {}

# A stationed crew can fit its guild's ratio in one gesture. Use the
# planner's parent ordering, including its preference for equal gears.
static func crew_sites(s,rank: int,cache: Dictionary) -> Dictionary:
	var sites := {}
	if rank not in range(3) or not s.fleet.has("delta") or level(s,rank)<=0: return sites
	if not branch(s,rank,cache): return sites
	for option in cache.options:
		if option.rank==rank and not sites.has(option.dst) and price(option.dst)<=s.brass:
			sites[option.dst] = option
	return sites

static func preferred_slot(q: Array) -> int:
	var slot := -1
	for k in range(1,q.size()):
		if q[k].has("cast"): continue
		if q[0].get("mould",-1)==q[k].site: return k
		if slot<0 or SOIL[q[k].site]>SOIL[q[slot].site]: slot = k
	return slot

static func prefer_brass(s,site: int) -> bool:
	return automatic(s) and unfunded(s)>0. and (SOIL[site]!=2 or not can_book(s))

# Leave time to read both prompts and route a station before the
# screen fills. On a slow cut, space this out from opening the valve.
static func ready_to_queue(s) -> bool:
	if not casting(s) or s.fleet.delta.queue.size()!=1 or count(s)+1==SIZE: return false
	if progress(s)>=.4: return true
	var h: Dictionary = s.fleet.hive
	var rpm: float = s.Honey.forecast(s,s.Honey.gear(s)).z
	return rpm>0. and (.75-progress(s))*(h.stop-h.start)*60./TAU<=rpm*13.

static func cast_guide(s) -> Array:
	if not doubled(s): return []
	var q: Array = s.fleet.delta.queue
	var job: Dictionary = q[0]
	if job.has("spent"):
		for i in range(1,q.size()):
			if q[i].site==job.spent: return ["Parts cast for slot %d"%i,"20% fewer turns when it starts"]
		return []
	if not casting(s): return []
	if q.size()==1:
		if not ready_to_queue(s) or not can_book(s): return []
		return ["Queue a station while both pumps run","Cast parts for 20% fewer turns"]
	var slot := preferred_slot(q)
	if slot<0: return []
	if job.has("mould"):
		var ready := screen_ready(job) if job.has("outlet") else .75
		return ["Casting for slot %d at %d%%"%[slot,ceili(ready*100.)],"Repeat the drag to cancel"]
	if prefer_brass(s,q[slot].site):
		return ["Crew collecting brass","Drag gold to a teal slot to cast instead"]
	var effect := "Cast parts for 20% fewer turns"
	# If brass is still needed the crew can empty the screen first.
	# Estimate at this load, just as for the pump shift preview.
	if automatic(s) and unfunded(s)>0.:
		var fill := screen_ready(job) if job.has("outlet") else .75
		var left := time_left(s)
		if is_finite(left) and progress(s)<fill:
			var seconds := ceili(left*(fill-progress(s))/(1.-progress(s)))
			effect = "−20%% turns   •   Crew in ~%d s"%seconds
	return ["Drag gold to teal slot %d"%slot,effect]

# Allow a drag that started before the screen filled to finish. Store
# a bounded shaft position so even a lost release or offline save cannot
# block the crew. No part of the drive pauses while the player aims.
static func grip_screen(s,site: int):
	if not active(s) or not automatic(s) or s.fleet.delta.queue.size()<2: return
	var j: Dictionary = s.fleet.delta.queue[0]
	if site!=j.site or j.has("mould") or j.has("passed") or not casting(s): return
	var at := screen_ready(j)
	if at>=.95 or progress(s)>=at: return
	var h: Dictionary = s.fleet.hive
	var rpm: float = s.Honey.forecast(s,s.Honey.gear(s)).z
	j.grip = minf(.95,at+rpm*TAU/(60.*(h.stop-h.start)))

static func release_screen(s,site: int,dest: int) -> bool:
	if not active(s): return false
	var j: Dictionary = s.fleet.delta.queue[0]
	if j.site!=site or not j.erase("grip"): return false
	if not automatic(s) or salvage(s)==0 or mould(s,dest): return false
	collect(s)
	return true

# Split a continuous motor step at the same physical angle online or
# offline. Decide affordability after minting up to that exact point.
static func screen_stop(s) -> float:
	if not active(s): return INF
	var job: Dictionary = s.fleet.delta.queue.front()
	if not automatic(s) and not job.has("mould") and not job.has("reserve"): return INF
	if job.has("passed"): return INF
	var at := screen_ready(job)
	if at>=1.: return INF
	var h: Dictionary = s.fleet.hive
	return lerpf(h.start,h.stop,maxf(at,job.get("grip",0.)))

static func collect(s):
	var job: Dictionary = s.fleet.delta.queue.front()
	job.erase("grip")
	if job.erase("reserve"):
		recover(s,job.site,job.outlet)
		return
	if job.has("mould"):
		var target := mould(s,job.mould)
		job.erase("mould")
		if target:
			target.cast = job.site
			job.spent = target.site
			return
	var queue: Array = s.fleet.delta.queue
	var slot := preferred_slot(queue)
	var offer := slot>0 and not prefer_brass(s,queue[slot].site)
	if unfunded(s)>0. and recover(s,job.site,job.outlet):
		job.automatic = true
		if offer: job.recast = queue[slot].site
	else:
		job.passed = true

static func salvage(s) -> int:
	if not doubled(s): return 0
	var job: Dictionary = s.fleet.delta.queue.front()
	if progress(s)+1e-8<screen_ready(job): return 0
	return price(job.site)/5

# Before the screen crew is trained, let players set the outlet latch
# during filling. The same shaft angle pays out online and offline.
static func latch(s,site: int,outlet: int) -> bool:
	if not doubled(s) or trained(s)>=3: return false
	var j: Dictionary = s.fleet.delta.queue.front()
	if j.site!=site or outlet<0 or salvage(s): return false
	if j.has("outlet"):
		if j.outlet!=outlet or screen_ready(j)>=1.: return false
	elif j.get("pipe",-1)!=outlet: return false
	if not j.erase("reserve"): j.reserve = true
	return true

static func recover(s,site: int,outlet: int) -> bool:
	var brass := salvage(s)
	if not brass: return false
	var job: Dictionary = s.fleet.delta.queue.front()
	if site!=job.site or outlet!=job.outlet: return false
	# Reuse the normal valve transition to preserve both shaft phase
	# and work already done. The screen occupies the bypass until dry.
	if not engage(s,site,false): return false
	job.recovered = brass
	s.brass += brass
	return true

static func can_help(s,a: int) -> bool:
	if not active(s): return false
	var job: Dictionary = s.fleet.delta.queue.front()
	return adjacent(a,job.site) and (a==GATE or s.fleet.delta.links.has(a)) and a not in job.help and job.help.size()<2

static func divert(s,a: int) -> bool:
	if not can_help(s,a) or progress(s)+1e-8<.15: return false
	s.fleet.delta.queue[0].help.append(a)
	s.Honey.tune(s)
	return true

# Integrate the remaining stroke between known valve positions. Future
# player inputs and unreserved brass collections stay out of the quote.
static func flow_time(s,rpm: float,change := false,pipe_pumps := 0,curves: Array = []) -> float:
	if rpm<=0. and not pipe_pumps: return INF
	var job: Dictionary = s.fleet.delta.queue[0]
	var h: Dictionary = s.fleet.hive
	var twin := doubled(s)
	var length: float = (h.stop-h.start)/TAU*(2. if twin else 1.)
	if change: twin = not twin
	var at := progress(s)
	var elapsed := 0.
	var discount := relief(job)
	var gated := (pipe_pumps>0 or job.has("pipe") or gates(s)) and not job.has("outlet")
	var payout := maxf(.75,job.get("screen_at",.55)+.15) if twin and job.has("reserve") else INF
	while at<1.:
		var stop := minf(payout,1.)
		if gated: stop = maxf(at,.15) if not discount else .55
		if stop>at:
			if rpm<=0.: return INF
			elapsed += (stop-at)*length*60./rpm/(2. if twin else 1.)
		if stop>=1.: break
		at = stop
		if not curves: curves = pump_curves(s)
		if gated and not discount:
			discount = 23
			if pipe_pumps==2 or job.has("primed"):
				var single := effort(s,job.site,job.rank)*.77
				twin = pump_rpm(curves,2.*single)*2.>pump_rpm(curves,single)
				if not twin and pipe_pumps==2: return INF
		elif gated:
			discount += 17
			gated = false
		else:
			twin = false
			payout = INF
		var load := effort(s,job.site,job.rank)*(1.-discount*.01)*(2. if twin else 1.)
		rpm = pump_rpm(curves,load)
		if rpm<=0.: return INF
	return elapsed

static func time_left(s) -> float:
	var rpm: float = s.Honey.forecast(s,s.Honey.gear(s)).z
	if rpm<=0.: return INF
	return (s.fleet.hive.stop-s.Honey.travel(s))*60./(TAU*rpm)

# The board and Goals share one actionable suggestion. Never offer an
# automatic control again after the player has turned it off.
static func cue(s,rpm := -1.) -> Dictionary:
	if not s.fleet.has("delta") or count(s)==SIZE: return {}
	var d: Dictionary = s.fleet.delta
	if active(s):
		var j: Dictionary = d.queue[0]
		if j.help.is_empty() and not j.has("pipe") and not d.has("gates") and drains(s)<3 and progress(s)<.55:
			var quote := pipe_quote(s,rpm)
			var effect := "Release on teal for one pump"
			if quote.y<quote.x:
				var saved := ceili(quote.x)-ceili(quote.y)
				effect = "Loop back for twin pumps"
				if saved>0: effect += "   •   Save ~%d s"%saved
			return {"kind":"Pipe","src":j.site,"dst":j.parent,"action":"Drag gold to teal","effect":effect,"quote":quote}
		if j.has("pipe") and not j.has("primed") and not j.has("boost") and progress(s)<.55:
			var quote := pipe_quote(s,rpm)
			if quote.y<quote.x and quote.x-quote.y>=1.:
				return {"kind":"Pump","src":j.pipe,"dst":j.site,"action":"Drag teal back to gold","effect":"Second pump   •   Save ~%d s"%(ceili(quote.x)-ceili(quote.y)),"quote":quote}
		if draining(s):
			var benefit := "Drain • 17% less base load"
			if doubled(s) and progress(s)<.85: benefit = "Drain to fill the brass screen"
			return {"kind":"Drain","src":j.site,"dst":j.help[0],"action":"Drag gold back to the inlet","effect":benefit}
		if j.has("pipe") and not j.has("outlet") and doubled(s) and trained(s)<3 and not j.has("reserve"):
			return {"kind":"Recover","src":j.site,"dst":j.pipe,"action":"Drag back along the pipe","effect":"Reserve 20% brass when the ring fills"}
		# Allow a four-second decision and the drag before the handoff.
		# The outlet itself stays usable until the station finishes.
		if doubled(s) and screen_ready(j)<1. and not j.has("reserve") and not j.has("passed") and time_left(s)>5.:
			if not salvage(s) and trained(s)<3:
				return {"kind":"Recover","src":j.site,"dst":j.outlet,"action":"Drag gold to the outlet","effect":"Reserve 20% brass when the ring fills"}
			if salvage(s)>0 and (trained(s)<3 or unfunded(s)>0.):
				return {"kind":"Recover","src":j.site,"dst":j.outlet,"action":"Drag gold to the full ring","effect":"Recover %.1fM brass • Finish at 1×"%(salvage(s)/1000000.)}
		if progress(s)>=.15 and j.help.size()<2:
			for a in [j.parent]+d.order+[GATE]:
				if can_help(s,a):
					return {"kind":"Divert","src":a,"dst":j.site,"action":"Drag teal to gold","effect":"Divert water • %d%% less base load"%(relief(j)+23)}
		# Do not fight a deliberate bypass or suggest a slower ratio.
		if auxiliary(s) and not j.has("boost"):
			var now: float = s.Honey.forecast(s,s.Honey.gear(s)).z
			var twin := preview(s).z*2.
			if twin>now and now>0.:
				var saved := ceili(flow_time(s,now))-ceili(flow_time(s,twin*.5,true))
				if saved>0:
					return {"kind":"Pump","action":"Tap 2× on the connecting shaft","effect":"Save about %d s at this load"%saved}
		var late := recast_site(s)
		if late>=0:
			return {"kind":"Cast","src":j.site,"dst":late,"action":"Drag gold to teal to cast",
				"effect":"Use %.1fM refund for −20%% turns"%(j.recovered/1000000.)}
		if d.queue.size()>1 and not j.has("mould") and casting(s):
			var slot := preferred_slot(d.queue)
			if slot>0 and not prefer_brass(s,d.queue[slot].site):
				var hint := cast_guide(s)
				return {"kind":"Cast","src":j.site,"dst":d.queue[slot].site,"action":hint[0],"effect":hint[1]}
		# An idle guild bonus is capped at three crews. Offer to move
		# only surplus crews while the player's own pipe handles its gates.
		if j.has("pipe") and progress(s)<.85 and level(s,0)<3 and d.loans.size()<mini(3,count(s)/9):
			for donor in [1,2]:
				if d.levels[donor]<12: continue
				var plan := transfer(s,donor,0)
				if not plan.has("levels") or plan.levels[donor]!=level(s,donor): continue
				var before := load_at(s)/ratio(j.rank)
				var after := staffed_load(s,plan.levels[0])/ratio(j.rank)
				if after<before:
					return {"kind":"Lend","donor":donor,"dst":j.site,
						"action":"Drag spare "+WORKS[donor]+" crew to gold",
						"effect":"Pump %.1f → %.1f N·m"%[before,after]}
	if not d.has("gates") and drains(s)==3:
		return {"kind":"Gate","action":"Tap Auto gate","effect":"Divert at 15% and drain at 55%"}
	if not d.has("crew") and trained(s)==3:
		return {"kind":"Crew","action":"Tap Screen crew","effect":"Collect brass until the Delta is funded"}
	return {}

static func finish(s):
	var d: Dictionary = s.fleet.delta
	var job: Dictionary = d.queue.pop_front()
	job.erase("recast")
	d.links[job.site] = job
	d.order.append(job.site)
	d.levels[job.rank] += 1
	d.drag += friction(job.rank)
	if d.queue: plan(s)
	else: s.Honey.tune(s)
