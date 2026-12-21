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
	return s.Falls.flow(pair)

const WATER := 1.65

static func twin(s,n: int) -> bool:
	return s.fleet.falls.primed.get(n,-1)==s.Falls.BOTH

# Linked stations can supply the downstream section independently.
# Prefer the split that finishes both sections in the fewest shaft
# turns. A slow secondary pump must never increase the turn count.
static func split(s,path: Array) -> int:
	var span := path.size()-1
	var rate := flow(s,path[0])
	var best := span/rate
	var selected := 0
	for j in range(1,span):
		if not twin(s,path[j]): continue
		var time := maxf(j/rate,(span-j)/flow(s,path[j]))
		if time<best:
			best = time
			selected = j
	return selected

static func sections(s,path: Array,j: int) -> Vector2:
	var span := path.size()-1
	if not j: return Vector2(WATER*span/flow(s,path[0]),0.)
	return Vector2(WATER*j/flow(s,path[0]),WATER*(span-j)/flow(s,path[j]))

static func turns(s,path: Array) -> float:
	var j: int = s.fleet.canopy.get("split",0) if active(s) and path==s.fleet.canopy.live else split(s,path)
	var water := sections(s,path,j)
	return 1.+maxf(water.x,water.y)

static func resistance(s,n: int,span: int) -> float:
	return s.Falls.load_for(s,s.fleet.falls.log[n*5+4],n)+.14*span*s.Rime.ratio(s)

static func load_at(s) -> float:
	if not active(s): return 0.
	var w: Dictionary = s.fleet.canopy
	var path: Array = w.live
	var j: int = w.get("split",0)
	if not j: return resistance(s,path[0],path.size()-1)
	var first := resistance(s,path[0],j)
	var last := resistance(s,path[j],path.size()-1-j)
	if not w.has("released"): return first+last
	var water := sections(s,path,j)
	return last if water.y>water.x else first

static func ready(p: Dictionary,path: Array) -> bool:
	if path.size()>p.budget or not adjacent(path.back(),p.goal): return false
	for j in p.dew:
		if j not in path: return false
	return true

static func lesson(s) -> Array:
	if count(s)==SIZE: return ["Open Rain Choir   [3]","Your garden routes power the music"]
	if active(s) and s.Honey.rpm(s)<.01: return ["Shift to Reduction","Water waits for the drive"]
	if not editable(s): return ["Watering the last garden" if index(s)==SIZE else "Next garden queued","V to watch the trees grow"]
	var p := plan(index(s))
	var path := draft(s)
	if ready(p,path):
		if s.brass<PRICE: return ["Save 1.25B brass","The route is ready"]
		return ["Connect Bloom","19 trade with Fruit" if p.gold in path else "7 trade or detour for Fruit"]
	if path.size()>p.budget: return ["Tap a previous stop to undo","Hint marks a way back"]
	return ["Trace Pump through Dew to Bloom" if p.dew else "Trace Pump to Bloom","Blue drops mark a second supply" if s.Falls.BOTH in s.fleet.falls.primed.values() else "Fruit earns 12 extra trade"]

static func reward(s) -> int:
	return s.fleet.canopy.reward if s.fleet.has("canopy") else 0

static func start(s,path: Array):
	var w: Dictionary = s.fleet.canopy
	w.start = s.Honey.travel(s)
	w.live = path
	w.queue = []
	var j := split(s,path)
	if j: w.split = j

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
	var target := turns(s,w.live)
	if w.has("split") and not w.has("released"):
		var water := sections(s,w.live,w.split)
		target = minf(water.x,water.y)
	return h.anchor+(w.start+TAU*target/s.Rime.ratio(s)-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var w: Dictionary = s.fleet.canopy
	# Split the same simulation step at the earlier clutch release
	# on screen and offline. The other pump keeps its accumulated turns.
	if w.has("split") and not w.has("released"):
		w.released = true
		s.Honey.tune(s)
		return
	w.erase("split")
	w.erase("released")
	w.reward += 19 if plan(count(s)).gold in w.live else 7
	w.log.append(w.live)
	w.live = []
	w.start = -1.
	if w.queue: start(s,w.queue)
	s.Honey.tune(s)
