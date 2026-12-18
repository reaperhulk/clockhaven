extends RefCounted
## Grow four terraces per waterworks. Only the commissioned routes are saved.
const SIZE := 112
const PRICE := 1250000000
static var plans := {}

static func open(s) -> bool:
	return s.Falls.count(s)==s.Falls.SIZE

static func count(s) -> int:
	return s.fleet.canopy.log.size() if s.fleet.has("canopy") else 0

static func active(s) -> bool:
	return s.fleet.has("canopy") and s.fleet.canopy.start>=0.

static func index(s) -> int:
	return count(s)+int(active(s))

static func editable(s) -> bool:
	return open(s) and index(s)<SIZE and (not active(s) or not s.fleet.canopy.queue)

static func distance(a: int,b: int) -> int:
	return absi(a%7-b%7)+absi(a/7-b/7)

static func adjacent(a: int,b: int) -> bool:
	return b>=0 and b<28 and distance(a,b)==1

static func plan(i: int) -> Dictionary:
	if plans.has(i): return plans[i]
	var rng := RandomNumberGenerator.new()
	rng.seed = 120455+i
	var goal := (i*11+5+i/28*3)%28
	var length := 3+i/28+rng.randi_range(0,1)
	# Reserve a bypass around one edge before placing the shutters.
	var path := []
	var bypass := []
	while not bypass:
		path = [goal]
		for j in length:
			var options := []
			for d in [-7,-1,1,7]:
				var b: int = path.back()+d
				if adjacent(path.back(),b) and b not in path: options.append(b)
			if not options: break
			path.append(options[rng.randi_range(0,options.size()-1)])
		if path.size()!=length+1 or distance(path.back(),goal)<mini(3,length): continue
		for j in length:
			for d in [7,-7,1,-1]:
				var a: int = path[j]+d
				var b: int = path[j+1]+d
				if adjacent(path[j],a) and adjacent(path[j+1],b) and a not in path and b not in path:
					bypass = [a,b]
					break
			if bypass: break
	var dew := []
	var total := 0 if i<3 else 1+int(i>=28)+int(i>=84)
	for j in total: dew.append(path[(j+1)*length/(total+1)])
	var blocked := []
	while blocked.size()<mini(8,i/10):
		var cell := rng.randi_range(0,27)
		if cell not in path and cell not in bypass and cell not in blocked: blocked.append(cell)
	plans[i] = {"source":path.back(),"goal":goal,"dew":dew,"gold":bypass[0],"blocked":blocked,"budget":length+2}
	return plans[i]

static func search(p: Dictionary,path: Array,left: int,fruit: bool) -> Array:
	var n: int = path.back()
	if n==p.goal:
		if fruit and p.gold not in path: return []
		for j in p.dew:
			if j not in path: return []
		return path
	if distance(n,p.goal)>left: return []
	for d in [1,-1,7,-7]:
		var j: int = n+d
		if adjacent(n,j) and j not in path and j not in p.blocked:
			var result := search(p,path+[j],left-1,fruit)
			if result: return result
	return []

static func solve(p: Dictionary,path: Array,fruit := false) -> Array:
	for left in range(1,p.budget+2-path.size()):
		var result := search(p,path,left,fruit)
		if result: return result
	return []

static func draft(s) -> Array:
	if s.fleet.has("canopy") and s.fleet.canopy.draft: return s.fleet.canopy.draft
	return [plan(index(s)).source] if editable(s) else []

static func flow(s,n: int) -> float:
	var pair: Array = s.fleet.falls.log[n*5+4]
	return s.Falls.RATIOS[pair[0]]+s.Falls.RATIOS[pair[1]]

static func turns(s,path: Array) -> float:
	return 1.+1.65*(path.size()-1)/flow(s,path[0])

static func load_at(s) -> float:
	if not active(s): return 0.
	var path: Array = s.fleet.canopy.live
	return s.Falls.load_for(s,s.fleet.falls.log[path[0]*5+4],path[0])+.14*(path.size()-1)*s.Rime.ratio(s)

static func reward(s) -> int:
	return s.fleet.canopy.reward if s.fleet.has("canopy") else 0

static func start(s,path: Array):
	var w: Dictionary = s.fleet.canopy
	w.start = s.Honey.travel(s)
	w.live = path
	w.queue = []

static func connect_cell(s,n: int) -> bool:
	if not editable(s): return false
	var p := plan(index(s))
	var path := draft(s)
	if n==path.back(): return false
	if n in path: path = path.slice(0,path.find(n)+1)
	else:
		if not adjacent(path.back(),n) or n in p.blocked or path.size()>p.budget: return false
		if n==p.goal:
			for j in p.dew:
				if j not in path: return false
			if s.brass<PRICE or s.Honey.pending(s) or s.Peal.active(s) or s.Chorus.active(s): return false
		path = path+[n]
	if not s.fleet.has("canopy"):
		s.fleet.canopy = {"log":[],"start":-1.,"live":[],"draft":[],"queue":[],"reward":0}
	var w: Dictionary = s.fleet.canopy
	w.draft = path
	if n==p.goal:
		w.draft = []
		s.brass -= PRICE
		if active(s): w.queue = path
		else:
			start(s,path)
			s.Honey.tune(s)
	return true

static func progress(s) -> float:
	if not active(s): return 0.
	var w: Dictionary = s.fleet.canopy
	return clampf((s.Honey.travel(s)-w.start)*s.Rime.ratio(s)/(TAU*turns(s,w.live)),0.,1.)

static func limit(s) -> float:
	if not active(s): return INF
	var w: Dictionary = s.fleet.canopy
	var h: Dictionary = s.fleet.hive
	return h.anchor+(w.start+TAU*turns(s,w.live)/s.Rime.ratio(s)-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var w: Dictionary = s.fleet.canopy
	w.reward += 19 if plan(count(s)).gold in w.live else 7
	w.log.append(w.live)
	w.live = []
	w.start = -1.
	if w.queue: start(s,w.queue)
	s.Honey.tune(s)
