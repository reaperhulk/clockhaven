extends RefCounted
## Each collet is clutched to one of six Crossdrive outputs. Strokes
## share an unwrapped input angle, including across transmission shifts.
const SIZE := 60
const COST := 48000000
const TASK := ["Grind","Bevel","Polish"]
const LOAD := [17.,9.,4.]
const TURNS := [1.,1.5,2.5]

static func open(s) -> bool:
	return s.Cross.count(s)==s.Cross.SIZE and s.Ballast.count(s)>=178

static func preparing(s) -> bool:
	return open(s) and s.Ballast.count(s)<180

static func can_stage_next(s) -> bool:
	if not s.fleet.has("optics") or row(s)>=4: return false
	return count(s)%12+s.fleet.optics.jobs.size()==12

# A blank waits in the next gallery until the previous load releases.
static func stage(s,source: int,dest: int) -> bool:
	if (not preparing(s) and not can_stage_next(s)) or dest not in range(6): return false
	init(s)
	var o: Dictionary = s.fleet.optics
	var path: Array = o.get("layout",[])
	if not path:
		if source!=6 or s.brass<COST or s.Honey.pending(s): return false
		s.brass -= COST
		o.layout = [dest]
	elif source==path.back() and source==dest:
		path.pop_back()
		if not path:
			o.erase("layout")
			s.brass += COST
	elif source==path.back() and path.size()<3:
		path.append(dest)
	else: return false
	return true

static func engage_first(s) -> bool:
	if not s.fleet.has("optics") or not open(s) or preparing(s): return false
	var o: Dictionary = s.fleet.optics
	if not o.has("layout") or o.jobs or o.done%12 or o.done>=SIZE: return false
	var route: Array = o.layout
	o.erase("layout")
	start(s,route[0],route)
	return true

static func init(s):
	if not open(s) or s.fleet.has("optics"): return
	var rotors := []
	rotors.resize(30)
	rotors.fill(0.)
	s.fleet.optics = {"done":0,"jobs":{},"paths":{},"rotors":rotors,"load":0.,
		"start":0.,"stop":0.,"auto":true,"routed":0}

static func count(s) -> int:
	return s.fleet.optics.done if s.fleet.has("optics") else 0

static func row(s) -> int:
	return mini(4,count(s)/12)

static func capacity(s) -> int:
	var n := count(s)
	return 1 if n<1 else (2 if n<12 else (3 if n<24 else 4))

static func active(s) -> bool:
	return s.fleet.has("optics") and s.fleet.optics.load>0.

static func load_at(s) -> float:
	return s.fleet.optics.load if active(s) else 0.

static func gain(s,i: int) -> float:
	return gain_at(s,row(s),i)

static func gain_at(s,r: int,i: int) -> float:
	return s.Rime.ratio(s)*s.Cross.factor(s.Cross.target(6+r*6+i))

static func travel(r: int,j: int) -> float:
	return TURNS[j]*(1.+.075*r)*TAU

static func torque(s,i: int,j: int) -> float:
	# Deeper, harder blanks change which tool is most expensive.
	return torque_at(s,row(s),i,j)

static func torque_at(s,r: int,i: int,j: int) -> float:
	return LOAD[j]*gain_at(s,r,i)*(1.32 if r>0 and (r-1)%3==j else 1.)

static func running(job: Dictionary) -> bool:
	return not job.ready and not job.brake

static func extra(s,i: int) -> float:
	var o: Dictionary = s.fleet.optics
	if not o.jobs.has(i) or not running(o.jobs[i]): return 0.
	return (s.Honey.travel(s)-o.start)*gain(s,i)

# The second face doubles work per radian and tool torque. Keep the
# physical spindle angle separate so a pad change never moves the glass.
static func faces(job: Dictionary) -> int:
	return 2 if job.get("pad",false) else 1

static func work(job: Dictionary) -> float:
	return job.get("work",job.angle)

static func pad_ready(s,i: int) -> bool:
	if not s.fleet.has("optics"): return false
	var job: Dictionary = s.fleet.optics.jobs.get(i,{})
	return not job.is_empty() and job.step==2 and fraction(s,i)>=.20-1e-7

static func pad_forecast(s,i: int) -> Vector3:
	var job: Dictionary = s.fleet.optics.jobs[i]
	var delta := torque(s,i,2)*(1. if faces(job)==1 else -1.)
	return s.Rain.forecast(s,delta if running(job) else 0.)

# Sum fractions of cuts per drive radian. This is an instantaneous
# comparison for the current set of jobs, not a completion schedule.
static func throughput(s,change := -1,held := -1) -> float:
	var o: Dictionary = s.fleet.optics
	var progress := 0.
	for i in o.jobs:
		var job: Dictionary = o.jobs[i]
		if i==held or not running(job): continue
		var tools := 3-faces(job) if change==i else faces(job)
		progress += gain(s,i)*tools/travel(row(s),job.step)
	var forecast: Vector3 = pad_forecast(s,change) if change>=0 else s.Rain.forecast(s,-torque(s,held,0) if held>=0 else 0.)
	return progress*forecast.z*TAU/60.

static func pad(s,i: int) -> bool:
	if not pad_ready(s,i): return false
	collect(s)
	var job: Dictionary = s.fleet.optics.jobs[i]
	job.pad = faces(job)==1
	job.pad_checked = true
	job.erase("auto_pad")
	plan(s)
	return true

static func fraction(s,i: int) -> float:
	var job: Dictionary = s.fleet.optics.jobs[i]
	return clampf((work(job)+extra(s,i)*faces(job))/travel(row(s),job.step),0.,1.)

static func phase(s,n: int) -> float:
	var saved: float = s.fleet.optics.rotors[n]
	return saved+s.Sync.rotation(s,n)+(extra(s,n%6) if n/6==row(s) else 0.)

# Take one sample of the input shaft for the whole gallery. The saved
# offsets and the in-progress cuts still belong to individual rotors.
static func phases(s,n: int) -> PackedFloat64Array:
	var result := PackedFloat64Array()
	result.resize(n)
	var travel: float = s.Honey.travel(s)
	var ratio: float = s.Rime.ratio(s)
	var r := row(s)
	var saved: Array = s.fleet.optics.rotors
	for i in n:
		result[i] = saved[i]+s.Sync.rotation_at(s,i,travel,ratio)+(extra(s,i%6) if i/6==r else 0.)
	return result

static func collect(s):
	var o: Dictionary = s.fleet.optics
	for i in o.jobs:
		var delta := extra(s,i)
		o.rotors[row(s)*6+i] += delta
		var job: Dictionary = o.jobs[i]
		if job.step==2: job.work = work(job)+delta*faces(job)
		job.angle += delta
	o.start = s.Honey.travel(s)

static func advance_job(o: Dictionary,i: int,dest: int):
	var job: Dictionary = o.jobs[i]
	o.jobs.erase(i)
	place(o,job,dest)

static func place(o: Dictionary,job: Dictionary,dest: int):
	job.step += 1
	job.angle = 0.
	job.ready = false
	job.path.append(dest)
	o.jobs[dest] = job

# Each gallery has one exchange carriage. Keep the two finished cuts
# on their old spindles until the cam reaches its angular stop.
static func waiting(o: Dictionary,i: int) -> bool:
	if not o.jobs.has(i) or not o.jobs[i].ready: return false
	return not o.has("carriage") or (i!=o.carriage.a and i!=o.carriage.b)

static func pair_key(i: int,j: int) -> int:
	return 6*mini(i,j)+maxi(i,j)

static func exchangeable(o: Dictionary,i: int,j: int) -> bool:
	return not o.has("carriage") and i!=j and waiting(o,i) and waiting(o,j)

static func partner(o: Dictionary,i: int) -> int:
	if o.has("carriage") or not waiting(o,i): return -1
	var other := -1
	for j in 6:
		if i==j or not waiting(o,j): continue
		if o.auto and planned(o.jobs[i],j): return j
		if other<0 or (o.auto and planned(o.jobs[j],i)): other = j
	return other

static func exchange_hint(o: Dictionary,i: int,j: int) -> Array:
	var keep: bool = (planned(o.jobs[i],j) or o.jobs[i].route.size()<=o.jobs[i].step+1) and (planned(o.jobs[j],i) or o.jobs[j].route.size()<=o.jobs[j].step+1)
	return ["Drag %d to %d to swap lenses"%[i+1,j+1],"Teach a two-way transfer" if keep else "This replaces a queued cut"]

static func begin_exchange(s,i: int,j: int,automatic: bool):
	var o: Dictionary = s.fleet.optics
	var turns := .22+.06*absi(i-j)
	o.carriage = {"a":i,"b":j,"start":o.start,"stop":o.start+turns*TAU/s.Rime.ratio(s),"auto":automatic}

static func exchange(s,i: int,j: int) -> bool:
	if not s.fleet.has("optics") or not exchangeable(s.fleet.optics,i,j): return false
	collect(s)
	begin_exchange(s,i,j,false)
	plan(s)
	return true

static func exchange_fraction(s) -> float:
	var c: Dictionary = s.fleet.optics.carriage
	return clampf(inverse_lerp(c.start,c.stop,s.Honey.travel(s)),0.,1.)

static func land(o: Dictionary):
	var c: Dictionary = o.carriage
	var a: Dictionary = o.jobs[c.a]
	var b: Dictionary = o.jobs[c.b]
	# A manual detour only rewrites the path of the redirected lens.
	if not planned(a,c.b): a.route = []
	if not planned(b,c.a): b.route = []
	place(o,a,c.b)
	place(o,b,c.a)
	o.exchanges = o.get("exchanges",0) | (1<<pair_key(c.a,c.b))
	if c.auto: o.routed += 2
	o.erase("carriage")

static func cycle_pads(s) -> bool:
	if not pads_learned(s): return false
	collect(s)
	var o: Dictionary = s.fleet.optics
	o.policy = (o.get("policy",0)+1)%3
	plan(s)
	return true

static func pads_learned(s) -> bool:
	return count(s)<SIZE and s.fleet.has("optics") and s.fleet.optics.get("trained",false)

# A cam trips once per lens at 20% polish. Resolve simultaneous trips in
# spindle order so the next decision sees the load of the previous one.
static func set_pads(s) -> float:
	var o: Dictionary = s.fleet.optics
	var policy: int = o.get("policy",0)
	if not policy: return INF
	var stop := INF
	for i in 6:
		if not o.jobs.has(i): continue
		var job: Dictionary = o.jobs[i]
		if job.step!=2 or not running(job) or job.get("pad_checked",false) or faces(job)==2: continue
		var left := .2*travel(row(s),2)-work(job)
		if left>.000001:
			stop = minf(stop,o.start+left/gain(s,i))
			continue
		job.pad_checked = true
		if throughput(s,i)<=throughput(s)*(1.2 if policy==2 else 1.): continue
		job.pad = true
		job.auto_pad = true
		o.load += torque(s,i,2)
		o.trips = o.get("trips",0)+1
	return stop

static func plan(s):
	var o: Dictionary = s.fleet.optics
	# A free spindle may unblock another route. Scan in station order
	# so restoring a dictionary cannot change who gets a shared tool.
	if o.auto:
		for pass_no in 6:
			var moved := false
			for i in 6:
				if not o.jobs.has(i): continue
				var job: Dictionary = o.jobs[i]
				if not waiting(o,i) or job.route.size()<=job.step+1: continue
				var dest: int = job.route[job.step+1]
				if o.jobs.has(dest):
					if exchangeable(o,i,dest) and planned(o.jobs[dest],i) and o.get("exchanges",0)&(1<<pair_key(i,dest)):
						begin_exchange(s,i,dest,true)
					continue
				advance_job(o,i,dest)
				o.routed += 1
				moved = true
			if not moved: break
	o.load = 3.*s.Rime.ratio(s) if o.has("carriage") else 0.
	for i in o.jobs:
		var job: Dictionary = o.jobs[i]
		if running(job): o.load += torque(s,i,job.step)*faces(job)
	o.stop = set_pads(s)
	if o.has("carriage"): o.stop = minf(o.stop,o.carriage.stop)
	for i in o.jobs:
		var job: Dictionary = o.jobs[i]
		if not running(job): continue
		var left: float = (travel(row(s),job.step)-work(job))/faces(job)
		o.stop = minf(o.stop,o.start+left/gain(s,i))
	if not o.load: o.stop = o.start
	s.Honey.tune(s)

static func can_feed(s) -> bool:
	if not open(s) or preparing(s) or count(s)>=SIZE: return false
	init(s)
	var size: int = s.fleet.optics.jobs.size()
	return size<capacity(s) and count(s)%12+size<12

static func feed(s,i: int) -> bool:
	if i not in range(6) or not can_feed(s) or s.brass<COST or s.Honey.pending(s): return false
	var o: Dictionary = s.fleet.optics
	if o.jobs.has(i): return false
	s.brass -= COST
	start(s,i,o.paths.get(i,[]).duplicate() if o.auto else [])
	return true

static func start(s,i: int,route: Array):
	var o: Dictionary = s.fleet.optics
	collect(s)
	o.jobs[i] = {"id":o.done+o.jobs.size(),"path":[i],"route":route,"step":0,"angle":0.,"ready":false,"brake":false}
	plan(s)

static func can_queue(s,i: int) -> bool:
	if not s.fleet.has("optics"): return false
	var o: Dictionary = s.fleet.optics
	return o.auto and o.jobs.has(i) and o.jobs[i].step<2 and running(o.jobs[i])

# A staged blank and a lens started after delivery teach the same route.
static func lesson(s) -> Array:
	var o: Dictionary = s.fleet.get("optics",{})
	if preparing(s):
		var path: Array = o.get("layout",[])
		if path.is_empty(): return ["Drag a blank onto a spindle","The last delivery starts the grinder"]
		if path.size()==3: return ["First lens ready to start","The final delivery engages the grinder"]
		return ["Drag from spindle %d"%(path.back()+1),"Plan the "+TASK[path.size()].to_lower()+" before the last delivery"]
	if count(s)==1 and not o.jobs and o.auto and o.paths:
		return ["Load spindle %d to replay the route"%(o.paths.keys()[0]+1),"Second lens slot unlocked"]
	if count(s):
		if o.has("carriage"):
			if not s.couplings[4] or s.Honey.forecast(s,s.Honey.gear(s)).z<=0.:
				return ["Engage reduction to restart","The exchange holds both lenses"]
			return ["Exchanging lenses   •   %d%%"%(100*exchange_fraction(s)),"Both tools restart when the arms land"]
		if o.auto and o.get("exchanges",0) and not o.jobs and o.done%12<=10:
			for a in 6:
				if not o.paths.has(a): continue
				var b: int = o.paths[a][1]
				if o.paths.has(b) and o.paths[b][1]==a and o.exchanges&(1<<pair_key(a,b)):
					return ["Load spindles %d and %d together"%[a+1,b+1],"The lenses will swap automatically"]
		for source in 6:
			if not waiting(o,source): continue
			var dest := partner(o,source)
			if dest>=0: return exchange_hint(o,source,dest)
			if o.auto and o.jobs[source].route.size()>o.jobs[source].step+1:
				var next: int = o.jobs[source].route[o.jobs[source].step+1]
				if o.jobs.has(next) and o.jobs[next].brake:
					return ["Tap spindle %d to resume"%(next+1),"Spindle %d is waiting for it"%(source+1)]
				if o.jobs.has(next) and o.jobs[next].step<2 and not o.has("carriage"):
					return ["Spindle %d needs %d"%[source+1,next+1],"Swap when both cuts finish or redirect now"]
			return ["Drag lens %d to a free spindle"%(source+1),"Start the "+TASK[o.jobs[source].step+1].to_lower()]
		return []
	if not o.get("jobs",{}):
		return ["Drag a blank onto a spindle","Finish one lens to unlock a second slot"]
	var i: int = o.jobs.keys()[0]
	var job: Dictionary = o.jobs[i]
	if running(job) and (not s.couplings[4] or s.Honey.forecast(s,s.Honey.gear(s)).z<=0.):
		return ["Engage reduction to restart","The lens keeps its progress"]
	if job.brake: return ["Tap spindle %d to resume"%(i+1),"The lens keeps its progress"]
	if job.step==2: return ["Polishing on spindle %d"%(i+1),"Spindle %d will remember all three cuts"%(job.path[0]+1)]
	var task: String = TASK[job.step+1].to_lower()
	if job.ready: return ["Drag from spindle %d to a free tool"%(i+1),"Start the "+task]
	if job.route.size()>job.step+1:
		return ["Spindle %d will %s next"%[job.route[job.step+1]+1,task],"Drag again to the same tool to cancel"]
	return ["Drag the moving lens to a free tool","Queue the "+task+" while it turns"]

static func planned(job: Dictionary,dest: int) -> bool:
	return job.route.size()>job.step+1 and job.route[job.step+1]==dest

# This only edits the moving lens's route. The destination remains
# available until the clutch actually releases at the end of the cut.
static func queue_cut(s,i: int,dest: int) -> bool:
	if not can_queue(s,i) or dest not in range(6) or dest==i: return false
	var o: Dictionary = s.fleet.optics
	var job: Dictionary = o.jobs[i]
	if planned(job,dest):
		job.route = []
	elif not o.jobs.has(dest):
		job.route = job.path+[dest]
	else: return false
	return true

# Project the instant of handoff, holding the other jobs fixed.
static func handoff(s,i: int,dest: int) -> Vector3:
	var step: int = s.fleet.optics.jobs[i].step
	return s.Rain.forecast(s,torque(s,dest,step+1)-torque(s,i,step))

static func transfer(s,i: int,dest: int) -> bool:
	if not s.fleet.has("optics") or dest not in range(6): return false
	var o: Dictionary = s.fleet.optics
	if not waiting(o,i) or o.jobs.has(dest): return false
	collect(s)
	o.jobs[i].route = []
	advance_job(o,i,dest)
	plan(s)
	return true

# At steady rpm and the current pad settings, how long until a cut ends?
static func next_cut(s,held := -1) -> float:
	var jobs: Dictionary = s.fleet.optics.jobs
	var rpm: float = s.Rain.forecast(s,-torque(s,held,0) if held>=0 else 0.).z
	if rpm<=0.: return INF
	var left := INF
	for i in jobs:
		if i==held or not running(jobs[i]): continue
		var turns := travel(row(s),jobs[i].step)*(1.-fraction(s,i))/TAU
		left = minf(left,turns/(gain(s,i)*faces(jobs[i])))
	return left*60./rpm

# Prefer the earliest cut, provided the gallery as a whole also
# works faster. Ignore marginal gains and keep spindle order on ties.
static func suggested_pause(s) -> int:
	var best := -1
	var soonest := INF
	var rate := -1.
	for i in 6:
		if not can_rest(s,i): continue
		if rate<0.:
			rate = throughput(s)
			soonest = next_cut(s)-3.
			if soonest<=0. or not is_finite(soonest): return -1
		var eta := next_cut(s,i)
		if eta<soonest and throughput(s,-1,i)>rate:
			best = i
			soonest = eta
	return best

static func can_rest(s,i: int) -> bool:
	if count(s)<24: return false
	var o: Dictionary = s.fleet.optics
	if o.has("rest") or not o.jobs.has(i) or o.jobs[i].step!=0 or not running(o.jobs[i]): return false
	for k in o.jobs:
		if k!=i and running(o.jobs[k]): return true
	return false

# Free the grinder's torque until a real cut completes. A pad
# engagement also trips finish(), but does not end the pause.
static func rest(s,i: int) -> bool:
	if not can_rest(s,i): return false
	collect(s)
	var o: Dictionary = s.fleet.optics
	o.rest = i
	o.jobs[i].brake = true
	plan(s)
	return true

static func resume_rest(o: Dictionary):
	if o.has("rest"):
		o.jobs[o.rest].brake = false
		o.erase("rest")

static func brake(s,i: int) -> bool:
	if not s.fleet.has("optics"): return false
	var o: Dictionary = s.fleet.optics
	if not o.jobs.has(i) or o.jobs[i].ready: return false
	collect(s)
	o.jobs[i].brake = not o.jobs[i].brake
	if o.has("rest") and (i==o.rest or not o.jobs.values().any(running)): resume_rest(o)
	plan(s)
	return true

static func toggle(s) -> bool:
	if not count(s) or count(s)==SIZE: return false
	collect(s)
	s.fleet.optics.auto = not s.fleet.optics.auto
	plan(s)
	return true

static func limit(s) -> float:
	if not active(s): return INF
	var h: Dictionary = s.fleet.hive
	return h.anchor+(s.fleet.optics.stop-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	collect(s)
	var o: Dictionary = s.fleet.optics
	var r := row(s)
	for i in 6:
		if not o.jobs.has(i): continue
		var job: Dictionary = o.jobs[i]
		if not running(job) or work(job)<travel(r,job.step)-.000001: continue
		resume_rest(o)
		if job.step<2: job.ready = true
		else:
			if faces(job)==2: o.trained = true
			o.paths[job.path[0]] = job.path.duplicate()
			o.jobs.erase(i)
			o.done += 1
	if o.has("carriage") and o.start>=o.carriage.stop-.000001: land(o)
	if row(s)!=r:
		o.paths.clear()
		o.erase("exchanges")
		if engage_first(s): return
	plan(s)
