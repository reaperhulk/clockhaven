extends RefCounted
## Reopen twelve Daybreak crossings on the union of actually built pipes.
## The two records are independent. A new pipe may improve a future target
## but never takes a medal away from a completed run.
const RUNS := [0,2,6,8,10,13,14,17,18,19,20,21]
const LIMIT := 10
const PRIZE := 300

static func earned(day: Dictionary,i: int) -> int:
	return day.get("medals",{}).get(i,0)

static func total(day: Dictionary) -> int:
	var count := 0
	for i in RUNS.size():
		var mask := earned(day,i)
		count += (mask&1)+(mask>>1)
	return count

static func next(day: Dictionary) -> int:
	for i in RUNS.size():
		if not earned(day,i): return i
	for i in RUNS.size():
		if earned(day,i)!=3: return i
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
static func search(s,trial: Dictionary,path: Array,rates: Array):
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
		trial.load = minf(trial.load,cost)
		var left: float = gates[0]
		for j in range(1,path.size()-1):
			trial.turns = minf(trial.turns,maxf(left,turns-left-gates[j]))
			left += gates[j]
		return
	if path.size()>LIMIT: return
	for k in trial.links[path.back()]:
		if k in path: continue
		path.append(k)
		search(s,trial,path,rates)
		path.pop_back()

static func select(s,i: int) -> bool:
	var a = s.Beacons.High.Stars.Aurora
	if i not in range(RUNS.size()) or not a.Day.inside(s) or s.Post.busy(s): return false
	var d: Dictionary = s.fleet.beacons.aurora
	if a.Day.count(s)!=a.Day.SIZE: return false
	if d.day.at!=a.Day.SIZE and not d.day.has("noon"): return false
	var run: Array = d.routes[RUNS[i]+1]
	var trial := {"index":i,"end":run.back(),"links":network(d),"load":INF,"turns":INF}
	var rates := []
	for k in 25: rates.append(a.ratio(s,k))
	var path := [run.front()]
	search(s,trial,path,rates)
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

static func extend(s,k: int) -> bool:
	if k not in range(25) or not s.Beacons.High.Stars.Aurora.Day.inside(s) or s.Post.busy(s): return false
	var d: Dictionary = s.fleet.beacons.aurora
	if not d.day.has("noon") or k==d.path.back(): return false
	var path: Array = d.path
	if k in path:
		path.resize(path.find(k)+1)
	elif connected(d) or path.size()>LIMIT or k not in d.day.noon.links[path.back()]: return false
	elif k==d.day.noon.end and path.size()==1: return false
	else: path.append(k)
	d.day.meet = 1 if connected(d) and path.size()==3 else -1
	d.day.delay = 0.
	d.day.aligned = false
	return true

static func medals(s,angle: float) -> int:
	var d: Dictionary = s.fleet.beacons.aurora
	var load: float = s.Beacons.High.Stars.Aurora.load_for(s,d.path)
	return int(is_equal_approx(load,d.day.noon.load))+2*int(is_equal_approx(angle/TAU,d.day.noon.turns))

static func award(s,mask: int):
	var b: Dictionary = s.fleet.beacons
	var day: Dictionary = b.aurora.day
	var i: int = day.noon.index
	var before := total(day)
	var gained := mask&~earned(day,i)
	if not day.has("medals"): day.medals = {}
	day.medals[i] = mask|earned(day,i)
	day.last_noon = [i,total(day)-before,gained]
	b.trade += PRIZE*day.last_noon[1]
	day.erase("noon")
