extends RefCounted
## One dispatch follows the path between consecutive addresses, then
## returns empty. Deliveries and load changes occur exactly at the mast.
const SIZE := 78
const NAMES := ["Letters","Parcels","Instruments"]

static func open(s) -> bool:
	return s.Wire.tree(s).size()==26

static func active(s) -> bool:
	return s.fleet.has("post") and s.fleet.post.start>=0.

static func count(s) -> int:
	return s.fleet.post.done.size() if s.fleet.has("post") else 0

static func reward(s) -> int:
	return 12*count(s)+4*s.fleet.post.seals if count(s) else 0

static func tier(s) -> int:
	return s.fleet.post.round if active(s) else mini(2,count(s)/26)

static func capacity(s) -> int:
	return 4+2*tier(s)

static func delivered(s,n: int) -> bool:
	return s.fleet.has("post") and s.fleet.post.done.has(28*tier(s)+n)

static func weight(s,n: int) -> int:
	return 1+(s.Wire.weight(n)-1+tier(s)*(1+n%2))%3

static func mass(s,stops: Array) -> int:
	var result := 0
	for n in stops: result += weight(s,n)
	return result

static func ancestors(net: Dictionary,n: int) -> Array:
	var result := [n]
	while net.has(n):
		n = net[n]
		result.append(n)
	return result

static func route(net: Dictionary,stops: Array) -> Array:
	if not stops: return []
	var pump: int = ancestors(net,stops[0]).back()
	var path := [pump]
	for n in stops+[pump]:
		var left := ancestors(net,path.back())
		var right := ancestors(net,n)
		if right.back()!=pump: return []
		var common: int = left.back()
		while left and right and left.back()==right.back():
			common = left.pop_back()
			right.pop_back()
		for j in range(1,left.size()): path.append(left[j])
		if left: path.append(common)
		right.reverse()
		path.append_array(right)
	return path

static func pending(s,n: int) -> bool:
	return active(s) and n in s.fleet.post.stops

static func problem(s,stops: Array) -> String:
	if not open(s) or not stops: return "Choose a roof"
	var net: Dictionary = s.Wire.tree(s)
	var seen := {}
	for n in stops:
		if not net.has(n) or seen.has(n) or delivered(s,n) or pending(s,n): return "Choose an unserved roof"
		if s.Wire.source(net,n)!=s.Wire.source(net,stops[0]): return "Each run starts at one winch"
		seen[n] = true
	if mass(s,stops)>capacity(s): return "Too heavy   •   Tap a stop to unpack"
	return ""

static func turns_for(s,pump: int,fast: bool) -> float:
	return (1.7 if fast else 3.4)/s.Canopy.flow(s,pump)

static func demand(s,pump: int,cargo: int,fast: bool) -> float:
	var pair: Array = s.fleet.falls.log[pump*5+4]
	return s.Duet.relief(s,pump)*s.Falls.load_for(s,pair,pump)+(.45+.24*cargo)*s.Rime.ratio(s)/turns_for(s,pump,fast)

static func load_at(s) -> float:
	if not active(s): return 0.
	var w: Dictionary = s.fleet.post
	return demand(s,w.path[0],w.cargo,w.fast)

static func queued(s) -> Array:
	return s.fleet.post.queue if active(s) else []

static func cancel(s) -> bool:
	if not queued(s): return false
	s.fleet.post.queue = []
	return true

static func reserve(s,stops: Array) -> bool:
	if not active(s) or queued(s) or problem(s,stops): return false
	s.fleet.post.queue = stops.duplicate()
	return true

static func send(s,stops: Array,fast: bool) -> bool:
	if active(s) or s.Wire.active(s) or s.Duet.active(s) or s.Honey.pending(s) or s.Peal.active(s) or s.Chorus.active(s): return false
	if problem(s,stops) or (fast and not tier(s)): return false
	if not s.fleet.has("post"):
		s.fleet.post = {"done":{},"seals":0,"start":-1.,"runs":0,"distance":0,"mileage":[0,0],"queue":[]}
	var w: Dictionary = s.fleet.post
	w.round = tier(s)
	w.path = route(s.Wire.tree(s),stops)
	w.stops = stops.duplicate()
	w.fast = fast
	w.cargo = mass(s,stops)
	w.leg = 0
	w.mark = false
	w.start = s.Honey.travel(s)
	s.Honey.tune(s)
	return true

static func turns(s) -> float:
	var w: Dictionary = s.fleet.post
	return turns_for(s,w.path[0],w.fast)

static func phase(s) -> float:
	if not active(s): return 0.
	return clampf((s.Honey.travel(s)-s.fleet.post.start)*s.Rime.ratio(s)/(TAU*turns(s)),0.,1.)

static func limit(s) -> float:
	if not active(s): return INF
	var h: Dictionary = s.fleet.hive
	return h.anchor+(s.fleet.post.start+TAU*turns(s)/s.Rime.ratio(s)-h.travel)/s.Honey.ratio(h.gear)

# Shift only the remaining travel, including during a stall.
static func shift(s) -> bool:
	if not active(s) or not tier(s): return false
	var w: Dictionary = s.fleet.post
	var f := phase(s)
	w.fast = not w.fast
	w.start = s.Honey.travel(s)-f*TAU*turns(s)/s.Rime.ratio(s)
	s.Honey.tune(s)
	return true

static func incoming(s) -> int:
	if not active(s): return -1
	var w: Dictionary = s.fleet.post
	if not w.stops or w.stops[0]!=w.path[w.leg+1]: return -1
	return w.stops[0]

static func stamp(s,n: int) -> bool:
	if n<0 or incoming(s)!=n or s.fleet.post.mark: return false
	s.fleet.post.mark = true
	return true

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var w: Dictionary = s.fleet.post
	var n := incoming(s)
	if n>=0:
		w.stops.pop_front()
		w.cargo -= weight(s,n)
		w.done[28*w.round+n] = w.mark
		w.seals += int(w.mark)
	w.mark = false
	w.leg += 1
	w.distance += 1
	w.mileage[w.path[0]/27] += 1
	w.start = s.Honey.travel(s)
	if w.leg==w.path.size()-1:
		w.start = -1.
		w.runs += 1
		if w.queue:
			var next: Array = w.queue
			w.queue = []
			if send(s,next,w.fast): return
	s.Honey.tune(s)
