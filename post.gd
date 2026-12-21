extends RefCounted
## One dispatch follows the path between consecutive addresses, then
## returns empty. Deliveries and load changes occur exactly at the mast.
const Music = preload("res://skybells.gd")
const SIZE := 78
const RETURN_PAY := 6
const NAMES := ["Letters","Parcels","Instruments"]

static func open(s) -> bool:
	return s.Wire.tree(s).size()==26

static func active(s) -> bool:
	return s.fleet.has("post") and s.fleet.post.start>=0.

static func count(s) -> int:
	return s.fleet.post.done.size() if s.fleet.has("post") else 0

static func reward(s) -> int:
	return 12*count(s)+4*s.fleet.post.seals+RETURN_PAY*s.fleet.post.get("returns",0)+Music.reward(s) if count(s) else 0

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

# Visit each branch once, dropping loads on the way out. On a tree
# this traverses each required edge exactly twice, the minimum possible.
static func compact(net: Dictionary,stops: Array) -> Array:
	var branches := {}
	for n in stops:
		while net.has(n):
			var parent: int = net[n]
			if not branches.has(parent): branches[parent] = []
			if n in branches[parent]: break
			branches[parent].append(n)
			n = parent
	var order := []
	if stops: visit(branches,ancestors(net,stops[0]).back(),stops,order)
	return order

static func visit(branches: Dictionary,n: int,stops: Array,order: Array):
	if n in stops: order.append(n)
	for child in branches.get(n,[]): visit(branches,child,stops,order)

# An appended delivery replaces the empty return from the last stop.
# Only the edges outside that return path are travelled twice more.
static func additions(s,stops: Array) -> Dictionary:
	var result := {}
	if not stops or mass(s,stops)>=capacity(s): return result
	var net: Dictionary = s.Wire.tree(s)
	var home := ancestors(net,stops.back())
	for n in net:
		if problem(s,stops+[n]): continue
		var branch: int = n
		var extra := 0
		while branch not in home:
			branch = net[branch]
			extra += 2
		result[n] = extra
	return result

# An ancestor of the previous delivery lies on its way back to the
# winch. The train will enter that roof from a child, even on a trip
# that continues down a different branch afterwards.
static func returns(net: Dictionary,stops: Array) -> int:
	var total := 0
	for i in range(1,stops.size()):
		if stops[i] in ancestors(net,stops[i-1]): total += 1
	return total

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

# Water displaced per span at cruise. Each larger mail tray comes with a
# taller pinion. Express selects the second gear on the same spindle.
const CRUISE := [1.20, .90, .60]
const RAMP := .22
const DWELL := .44

# The station cam engages only at scheduled drops, direction changes
# and the depot. Merely passing a later address is not a delivery.
static func cams(path: Array,stops: Array) -> Array:
	var result := [true]
	var index := 0
	for i in range(1,path.size()-1):
		var drop: bool = index<stops.size() and path[i]==stops[index]
		if drop: index += 1
		result.append(drop or path[i]-path[i-1]!=path[i+1]-path[i])
	result.append(true)
	return result

static func duration(c: Array,i: int) -> float:
	return 1.+(RAMP if c[i] else 0.)+(RAMP+DWELL if c[i+1] else 0.)

static func legacy(s) -> bool:
	return active(s) and not s.fleet.post.has("cams")

static func turns_for(s,pump: int,fast: bool,classic := false) -> float:
	var water: float = 3.4 if classic else CRUISE[tier(s)]
	return water/((2. if fast else 1.)*s.Canopy.flow(s,pump))

static func demand(s,pump: int,cargo: int,fast: bool,classic := false) -> float:
	var pair: Array = s.fleet.falls.log[pump*5+4]
	return s.Duet.relief(s,pump)*s.Falls.load_for(s,pair,pump)+(.45+.24*cargo)*s.Rime.ratio(s)/turns_for(s,pump,fast,classic)

static func load_at(s) -> float:
	if not active(s): return 0.
	var w: Dictionary = s.fleet.post
	return demand(s,w.path[0],w.cargo,w.fast,legacy(s))

# Integrate an eased velocity ramp. In cruise units the first and last
# ramps each cover RAMP spans in twice that much input travel.
static func ramp(t: float) -> float:
	var x := clampf(t/(2.*RAMP),0.,1.)
	return RAMP*x*x*x*(2.-x)

static func distance_at(c: Array,i: int,f: float) -> float:
	var t := f*duration(c,i)
	if c[i] and t<2.*RAMP: return ramp(t)
	if c[i]: t -= RAMP
	if c[i+1] and t>1.-RAMP: return 1.-ramp(1.+RAMP-t)
	return t

static func distance_fraction(s) -> float:
	if not active(s): return 0.
	if legacy(s): return smoothstep(0.,.8,phase(s))
	var w: Dictionary = s.fleet.post
	return distance_at(w.cams,w.leg,phase(s))

static func dwell(s) -> float:
	if not active(s): return 0.
	if legacy(s): return clampf((phase(s)-.8)*5.,0.,1.)
	var w: Dictionary = s.fleet.post
	if not w.cams[w.leg+1]: return 0.
	return clampf(1.-(1.-phase(s))*duration(w.cams,w.leg)/DWELL,0.,1.)

# Estimate a planned trip at steady speed. Replace any current car
# load and reselect the governor gear after each delivery.
static func estimate(s,path: Array,stops: Array,fast: bool) -> float:
	if not path or not s.couplings[4]: return INF
	var c := cams(path,stops)
	var cargo := mass(s,stops)
	var index := 0
	var seconds := 0.
	var period := 0.
	var current := load_at(s)
	for i in path.size()-1:
		if not period:
			var extra := demand(s,path[0],cargo,fast)-current
			var rpm := 0.
			for k in 3:
				if s.Honey.shifting(s) or k==s.Honey.gear(s):
					rpm = maxf(rpm,s.Honey.forecast(s,k,extra).z)
			if rpm<=0.: return INF
			period = 60.*turns_for(s,path[0],fast)/(rpm*s.Rime.ratio(s))
		seconds += period*duration(c,i)
		if index<stops.size() and path[i+1]==stops[index]:
			cargo -= weight(s,stops[index])
			index += 1
			period = 0.
	return seconds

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

static func busy(s) -> bool:
	return active(s) or (s.Line.active(s) or s.Skybridge.busy(s)) or s.Wire.active(s) or s.Duet.active(s) or s.Honey.pending(s) or s.Peal.active(s) or s.Chorus.active(s)

static func send(s,stops: Array,fast: bool) -> bool:
	if busy(s): return false
	if problem(s,stops) or (fast and not tier(s)): return false
	if not s.fleet.has("post"):
		s.fleet.post = {"done":{},"seals":0,"start":-1.,"runs":0,"distance":0,"mileage":[0,0],"queue":[]}
	launch(s,stops,fast,mass(s,stops))
	return true

static func launch(s,stops: Array,fast: bool,cargo: int):
	var w: Dictionary = s.fleet.post
	w.round = tier(s)
	w.path = route(s.Wire.tree(s),stops)
	w.cams = cams(w.path,stops)
	w.stops = stops.duplicate()
	w.fast = fast
	w.cargo = cargo
	w.leg = 0
	w.mark = false
	w.start = s.Honey.travel(s)
	s.Honey.tune(s)

static func turns(s) -> float:
	var w: Dictionary = s.fleet.post
	return turns_for(s,w.path[0],w.fast,legacy(s))*(1. if legacy(s) else duration(w.cams,w.leg))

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
	if Music.playing(s) or n<0 or incoming(s)!=n or s.fleet.post.mark: return false
	s.fleet.post.mark = true
	return true

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var w: Dictionary = s.fleet.post
	var n := incoming(s)
	if Music.playing(s): Music.finish_span(s,n)
	elif n>=0:
		w.stops.pop_front()
		w.cargo -= weight(s,n)
		w.done[28*w.round+n] = w.mark
		w.seals += int(w.mark)
		if s.Wire.tree(s).get(w.path[w.leg],-1)==n:
			w.returns = w.get("returns",0)+1
	w.mark = false
	w.leg += 1
	w.distance += 1
	w.mileage[w.path[0]/27] += 1
	w.start = s.Honey.travel(s)
	if w.leg==w.path.size()-1:
		w.start = -1.
		if w.has("music"):
			Music.Score.finish(w)
			if w.has("next_phrase"):
				var phrase: Array = w.next_phrase
				w.erase("next_phrase")
				if Music.send(s,phrase[0],phrase[1],w.fast): return
		else: w.runs += 1
		if w.queue:
			var next: Array = w.queue
			w.queue = []
			if send(s,next,w.fast): return
	s.Honey.tune(s)
