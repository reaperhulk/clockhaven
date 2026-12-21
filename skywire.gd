extends RefCounted
## Two hydraulic winches feed trees of roof lamps. Each non-root tower
## has one parent. Moving its inlet transfers the entire downstream load.
const WEIGHTS := [2,1,3,3,1,2,1,3,2,1,2,3,1,3]
const SIZE := 26
const RATIOS := [1.,5.,9.]

static func gear(s,pump: int) -> int:
	return s.fleet.wire.get("gears",[0,0])[pump/27] if s.fleet.has("wire") else 0

static func change(s,pump: int,k: int) -> bool:
	if tree(s).size()<6 or pump not in [0,27] or k not in range(3) or k==gear(s,pump): return false
	var w: Dictionary = s.fleet.wire
	var live: bool = active(s) and w.pump==pump
	if live:
		w.base = progress(s)
		w.start = s.Honey.travel(s)
	if not w.has("gears"): w.gears = [0,0]
	w.gears[pump/27] = k
	if live: s.Honey.tune(s)
	return true

static func weight(n: int) -> int:
	return WEIGHTS[mini(n,27-n)]

static func active(s) -> bool:
	return s.fleet.has("wire") and s.fleet.wire.start>=0.

static func tree(s) -> Dictionary:
	return s.fleet.wire.tree if s.fleet.has("wire") else {}

static func planned(s) -> Dictionary:
	var result := tree(s).duplicate()
	if active(s):
		var job: Array = s.fleet.wire.live
		result[job[1]] = job[0]
	return result

static func source(net: Dictionary,n: int) -> int:
	while net.has(n): n = net[n]
	return n if n==0 or n==27 else -1

static func loads(net: Dictionary) -> Array:
	var out := [weight(0),weight(27)]
	for n in net: out[source(net,n)/27] += weight(n)
	return out

static func balanced(net: Dictionary) -> bool:
	return net.size()==SIZE and loads(net)[0]==28

static func reward(s) -> int:
	if not s.fleet.has("wire"): return 0
	return 14*tree(s).size()+180*int(s.fleet.wire.star)

static func valid(net: Dictionary,a: int,b: int) -> bool:
	if a not in range(28) or b in [0,27] or absi(a%7-b%7)+absi(a/7-b/7)!=1 or b not in range(28): return false
	if source(net,a)<0 or net.get(b,-1)==a: return false
	while net.has(a):
		a = net[a]
		if a==b: return false
	return true

# Each winch's two nearest rows total 28. A roof is anchored when
# its entire path stays in those rows. Growing either anchored tree
# cannot uproot any of the other tree's anchored roofs.
static func anchored(net: Dictionary,n: int) -> bool:
	var half := n/14
	while net.has(n):
		n = net[n]
		if n/14!=half: return false
	return n in [0,27]

# In a single transfer only the destination and its descendants
# change sides. Accumulate their weights once per candidate layout.
static func exact_transfer(net: Dictionary,west: int) -> Array:
	var heavy := 0 if west>28 else 27
	var excess := absi(west-28)
	var mass := PackedInt32Array()
	mass.resize(28)
	for n in net:
		var node: int = n
		var load := weight(n)
		while net.has(node):
			mass[node] += load
			node = net[node]
	for b in range(1,27):
		if mass[b]!=excess or source(net,b)!=heavy: continue
		for a in [b-7,b-1,b+1,b+7]:
			if valid(net,a,b) and source(net,a)!=heavy: return [a,b]
	return []

static func balance_hint(net: Dictionary) -> Array:
	if net.size()!=SIZE or balanced(net): return []
	var exact := exact_transfer(net,loads(net)[0])
	if exact: return exact
	var trial := net.duplicate()
	var best := []
	var gap := 29
	for a in 28:
		for b in [a-7,a-1,a+1,a+7]:
			if not valid(net,a,b): continue
			trial[b] = a
			var west: int = loads(trial)[0]
			if exact_transfer(trial,west): return [a,b]
			var remaining := absi(west-28)
			trial[b] = net[b]
			if remaining>=gap or a/14!=b/14: continue
			if anchored(net,a) and not anchored(net,b):
				gap = remaining
				best = [a,b]
	return best

static func queued(s) -> Array:
	return s.fleet.wire.queue if active(s) else []

static func send(s,a: int,b: int) -> bool:
	if s.Post.active(s) or (s.Line.active(s) or s.Skybridge.busy(s)) or not s.Duet.open(s) or s.Duet.active(s) or s.Honey.pending(s) or s.Peal.active(s) or s.Chorus.active(s): return false
	if queued(s) or not valid(planned(s),a,b): return false
	if active(s):
		s.fleet.wire.queue = [a,b]
		return true
	if not s.fleet.has("wire"): s.fleet.wire = {"tree":{},"star":false,"queue":[]}
	start(s,[a,b])
	return true

static func start(s,job: Array):
	var w: Dictionary = s.fleet.wire
	w.live = job
	w.base = 0.
	w.start = s.Honey.travel(s)
	w.pump = source(w.tree,job[0])
	var net := planned(s)
	w.mass = loads(net)[w.pump/27]
	s.Honey.tune(s)

# The input pair drives the whole hydraulic winch, including its pump.
# Reflect both resistance terms through it exactly once.
static func direct_turns(s) -> float:
	var w: Dictionary = s.fleet.wire
	return (8.+weight(w.live[1])*2.)/s.Canopy.flow(s,w.pump)

static func turns(s) -> float:
	return direct_turns(s)/RATIOS[gear(s,s.fleet.wire.pump)]

static func forecast(s,k: int) -> Vector3:
	var w: Dictionary = s.fleet.wire
	var ratio: float = RATIOS[k]
	var extra: float = load_at(s)*(ratio/RATIOS[gear(s,w.pump)]-1.)
	var f: Vector3 = s.Rain.forecast(s,extra)
	var rate: float = f.z*s.Rime.ratio(s)*ratio/direct_turns(s)
	return Vector3(f.x,f.y,60.*(1.-progress(s))/rate if rate>0 else INF)

static func load_at(s) -> float:
	if not active(s): return 0.
	var w: Dictionary = s.fleet.wire
	var pump: Array = s.fleet.falls.log[5*w.pump+4]
	var base: float = s.Duet.relief(s,w.pump)*s.Falls.load_for(s,pump,w.pump)+(1.+w.mass*.18)*s.Rime.ratio(s)/direct_turns(s)
	return base*RATIOS[gear(s,w.pump)]

static func progress(s) -> float:
	if not active(s): return 0.
	return clampf(s.fleet.wire.get("base",0.)+(s.Honey.travel(s)-s.fleet.wire.start)*s.Rime.ratio(s)/(TAU*turns(s)),0.,1.)

static func lanterns(steps: float) -> int:
	return floori((steps+1.)*.5)

static func limit(s) -> float:
	if not active(s): return INF
	var h: Dictionary = s.fleet.hive
	return h.anchor+(s.fleet.wire.start+(1.-s.fleet.wire.get("base",0.))*TAU*turns(s)/s.Rime.ratio(s)-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var w: Dictionary = s.fleet.wire
	w.tree[w.live[1]] = w.live[0]
	w.star = w.star or balanced(w.tree)
	var next: Array = w.queue
	w.queue = []
	w.start = -1.
	w.live = []
	if next: start(s,next)
	else: s.Honey.tune(s)
