extends RefCounted
## Reopen twelve Daybreak crossings on the union of actually built pipes.
## The two records are independent. A new pipe may improve a future target
## but never takes a medal away from a completed run.
const RUNS := [0,2,6,8,10,13,14,17,18,19,20,21]
const LIMIT := 10
const PRIZE := 300

static func earned(day: Dictionary,i: int,paired := false) -> int:
	return day.get("watch" if paired else "medals",{}).get(i,0)

static func total(day: Dictionary,paired := false) -> int:
	var count := 0
	for i in RUNS.size():
		var mask := earned(day,i,paired)
		count += (mask&1)+(mask>>1)
	return count

static func next(day: Dictionary,paired := false) -> int:
	for i in RUNS.size():
		if not earned(day,i,paired): return i
	for i in RUNS.size():
		if earned(day,i,paired)!=3: return i
	return 0

static func network(d: Dictionary) -> Array:
	var links := []
	for i in 25: links.append([])
	for run in d.routes+d.get("extras",{}).values():
		for j in run.size()-1:
			var a: int = run[j]
			var b: int = run[j+1]
			if not b in links[a]:
				links[a].append(b)
				links[b].append(a)
	return links

# Search once on selecting a crossing. Both objectives use the same
# installed shaft ratios as the live proof, not the player's gear setting.
# Each of the 38 physical pipe segments gets one bit, independent
# of direction. The second watch can visit a clock via different pipes.
static func pipes(edges: Array,path: Array) -> int:
	var mask := 0
	for i in path.size()-1:
		var a: int = path[i]
		var b: int = path[i+1]
		mask |= 1<<edges.find([mini(a,b),maxi(a,b)])
	return mask

static func first(t: Dictionary) -> bool:
	return t.has("viable") and not t.has("first_path")

static func paired(t: Dictionary) -> bool:
	return first(t) or t.has("first_path")

# Keep just the medal-winning routes as the existing search finds them.
# For a pair, either route can be played first. A legal prefix starting
# at A identifies the direction of every pipe in a simple route.
static func consider(t: Dictionary,a: Dictionary,b: Dictionary = {}):
	var load := maxf(a.load,b.get("load",0.))
	var turns: float = a.turns+b.get("turns",0.)
	if load<t.load and not is_equal_approx(load,t.load): t.light.clear()
	if turns<t.turns and not is_equal_approx(turns,t.turns): t.fast.clear()
	t.load = minf(t.load,load)
	t.turns = minf(t.turns,turns)
	var low := is_equal_approx(load,t.load)
	var quick := is_equal_approx(turns,t.turns)
	if not low and not quick: return
	var routes := [[a.mask,b.get("mask",0),a.turns,b.get("turns",0.)]]
	if b: routes.append([b.mask,a.mask,b.turns,a.turns])
	if low: t.light.append_array(routes)
	if quick: t.fast.append_array(routes)

# Bits 1 and 2 are independently reachable medals. Bit 4 means that
# one launch (or pair of launches) can still win both at once.
static func prospects(edges: Array,t: Dictionary,path: Array,turns := -1.) -> int:
	if not t.has("light"): return -1 # A crossing saved before the gauge.
	var used := pipes(edges,path)
	var prior := pipes(edges,t.first_path) if t.has("first_path") else 0
	var result := 0
	for j in 2:
		for route in (t.light if not j else t.fast):
			if prior and route[0]!=prior: continue
			var mask: int = route[1] if prior else route[0]
			if mask&used!=used: continue
			if j:
				if prior and not is_equal_approx(t.first_turns,route[2]): continue
				if turns>=0 and not is_equal_approx(turns,route[3] if prior else route[2]): continue
				if route in t.light: return 7
			result |= 1<<j
	return result

static func lost(edges: Array,d: Dictionary) -> bool:
	var t: Dictionary = d.day.noon
	var wanted := 3^earned(d.day,t.index,paired(t))
	return wanted!=0 and (prospects(edges,t,d.path)&wanted)==0

# Backtrack to the last fork that can still pay. Never draw the next pipe.
static func recover(s) -> bool:
	var a = s.Beacons.High.Stars.Aurora
	if not a.Day.inside(s) or s.Post.busy(s): return false
	var d: Dictionary = s.fleet.beacons.aurora
	if not d.day.has("noon") or not lost(a.EDGES,d): return false
	var t: Dictionary = d.day.noon
	var wanted := 3^earned(d.day,t.index,paired(t))
	for n in range(d.path.size()-1,0,-1):
		if prospects(a.EDGES,t,d.path.slice(0,n))&wanted:
			return extend(s,d.path[n-1])
	return t.has("first_path") and select(s,t.index,true)

static func combine(t: Dictionary,options: Array):
	for i in options.size():
		var a: Dictionary = options[i]
		for j in i:
			var b: Dictionary = options[j]
			if a.mask&b.mask: continue
			t.viable[a.mask] = true
			t.viable[b.mask] = true
			consider(t,a,b)

static func search(s,trial: Dictionary,path: Array,rates: Array,options: Array):
	if path.back()==trial.end:
		if path.size()<3: return
		var cost := 0.
		var turns := 0.
		var gates := []
		for j in path.size():
			var rate: float = rates[path[j]]
			cost += .55*rate
			var gate := .5 if s.Beacons.High.Stars.Aurora.Day.double_gate(RUNS[trial.index],j,path.size()) else .25
			gates.append(gate/rate)
			turns += gate/rate
		var best := INF
		var left: float = gates[0]
		for j in range(1,path.size()-1):
			best = minf(best,maxf(left,turns-left-gates[j]))
			left += gates[j]
		var route := {"mask":pipes(s.Beacons.High.Stars.Aurora.EDGES,path),"load":cost,"turns":best}
		if first(trial): options.append(route)
		else: consider(trial,route)
		return
	if path.size()>LIMIT: return
	for k in trial.links[path.back()]:
		if k in path: continue
		path.append(k)
		search(s,trial,path,rates,options)
		path.pop_back()

static func select(s,i: int,watch := false) -> bool:
	var a = s.Beacons.High.Stars.Aurora
	if i not in range(RUNS.size()) or not a.Day.inside(s) or s.Post.busy(s): return false
	var d: Dictionary = s.fleet.beacons.aurora
	if a.Day.count(s)!=a.Day.SIZE: return false
	if d.day.at!=a.Day.SIZE and not d.day.has("noon"): return false
	var run: Array = d.routes[RUNS[i]+1]
	var trial := {"index":i,"end":run.back(),"links":network(d),"load":INF,"turns":INF,"light":[],"fast":[]}
	# The optional challenge can lay spare pipes on Aurora's existing
	# mounts. Even a sparse original build has two feasible routes.
	if watch:
		trial.viable = {}
		for edge in a.EDGES:
			if edge[1] not in trial.links[edge[0]]:
				trial.links[edge[0]].append(edge[1])
				trial.links[edge[1]].append(edge[0])
	var options := []
	var rates := []
	for k in 25: rates.append(a.ratio(s,k))
	var path := [run.front()]
	search(s,trial,path,rates,options)
	if watch: combine(trial,options)
	if not is_finite(trial.turns): return false
	d.day.noon = trial
	d.day.at = RUNS[i]
	d.day.meet = -1
	d.day.delay = 0.
	d.day.aligned = false
	d.path = path
	return true

static func connected(d: Dictionary) -> bool:
	return d.day.has("noon") and d.path.size()>=3 and d.path.back()==d.day.noon.end

# Flood back from B through unused clocks. A neighbor one pipe away
# must still be able to complete the crossing inside the remaining budget.
static func exits(edges: Array,t: Dictionary,path: Array) -> Array:
	var options := []
	if path.size()>LIMIT or path.back()==t.end: return options
	if paired(t):
		# Each viable mask is a simple route with a disjoint partner.
		# It can only contain this prefix in one order starting at A.
		var prefix := pipes(edges,path)
		for k in t.links[path.back()]:
			if k in path: continue
			var need := prefix|pipes(edges,[path.back(),k])
			for mask in t.viable:
				if mask&need==need:
					options.append(k)
					break
		return options
	var distance := PackedInt32Array()
	distance.resize(t.links.size())
	distance.fill(-1)
	var queue := [t.end]
	distance[t.end] = 0
	var index := 0
	while index<queue.size():
		var at: int = queue[index]
		index += 1
		if distance[at]>=LIMIT-path.size(): break
		for k in t.links[at]:
			if k in path or distance[k]>=0: continue
			distance[k] = distance[at]+1
			queue.append(k)
	for k in t.links[path.back()]:
		if distance[k]>=0 and (k!=t.end or path.size()>1): options.append(k)
	return options

static func extend(s,k: int) -> bool:
	if k not in range(25) or not s.Beacons.High.Stars.Aurora.Day.inside(s) or s.Post.busy(s): return false
	var d: Dictionary = s.fleet.beacons.aurora
	if not d.day.has("noon") or k==d.path.back(): return false
	var path: Array = d.path
	if k in path:
		path.resize(path.find(k)+1)
	elif k not in exits(s.Beacons.High.Stars.Aurora.EDGES,d.day.noon,path):
		return false
	else: path.append(k)
	d.day.meet = 1 if connected(d) and path.size()==3 else -1
	d.day.delay = 0.
	d.day.aligned = false
	return true

static func score(t: Dictionary,load: float,turns: float) -> Vector2:
	return Vector2(maxf(load,t.get("first_load",0.)),turns+t.get("first_turns",0.))

static func medals(s,angle: float) -> int:
	var d: Dictionary = s.fleet.beacons.aurora
	var t: Dictionary = d.day.noon
	if first(t): return 0
	var result := score(t,s.Beacons.High.Stars.Aurora.load_for(s,d.path),angle/TAU)
	return int(is_equal_approx(result.x,t.load))+2*int(is_equal_approx(result.y,t.turns))

# Only completed launches install a spare. Neither the original routes
# nor the High Noon targets change when a watch is attempted.
static func install(d: Dictionary):
	if not d.has("spares"): d.spares = []
	var built := network(d)
	for j in d.path.size()-1:
		var a: int = d.path[j]
		var b: int = d.path[j+1]
		var edge := [mini(a,b),maxi(a,b)]
		if b not in built[a] and edge not in d.spares: d.spares.append(edge)

static func reserve(edges: Array,d: Dictionary,load: float,turns: float):
	var t: Dictionary = d.day.noon
	var used := pipes(edges,d.path)
	for mask in t.viable.keys():
		if mask&used: t.viable.erase(mask)
	t.first_path = d.path
	t.first_load = load
	t.first_turns = turns
	for i in d.path.size()-1:
		var a: int = d.path[i]
		var b: int = d.path[i+1]
		t.links[a].erase(b)
		t.links[b].erase(a)
	d.path = [d.path.front()]
	d.day.meet = -1
	d.day.aligned = false
	d.day.delay = 0.

static func award(s,mask: int):
	var b: Dictionary = s.fleet.beacons
	var day: Dictionary = b.aurora.day
	var i: int = day.noon.index
	var watch := paired(day.noon)
	var key := "watch" if watch else "medals"
	var previous := earned(day,i,watch)
	var gained := mask&~previous
	if not day.has(key): day[key] = {}
	day[key][i] = mask|previous
	day.last_noon = [i,(gained&1)+(gained>>1),gained]
	b.trade += PRIZE*day.last_noon[1]
	day.erase("noon")
