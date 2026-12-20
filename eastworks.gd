extends RefCounted
## A square lattice of 34-tooth idlers. Any closed loop has even parity.
## The main shaft takes the two local hoists in either order, then the bridge.
const SIZE := 40
const LIFT_TRADE := 9
const BONUS := 15
const COST := 65000000
const SOURCE := 14
const EXIT := 20
const DIR := [-7,7,-1,1]

static func open(s) -> bool:
	return s.Mosaic.count(s)==48

static func count(s) -> int:
	return s.fleet.east.routes.size() if s.fleet.has("east") else 0

static func index(s) -> int:
	return mini(count(s),SIZE-1)

static func path(s) -> Array:
	if not s.fleet.has("east"): return [SOURCE]
	return s.fleet.east.routes.back() if count(s)==SIZE else s.fleet.east.gears

static func targets(n: int) -> Array:
	return [1+(3*n+n/5)%5+7*(n%2),29+(2*n+n/3+3)%5-7*(n/2%2),EXIT]

static func cache(n: int) -> int:
	return 16+(n*7+n/4)%3

static func adjacent(a: int,b: int) -> bool:
	return absi(a/7-b/7)+absi(a%7-b%7)==1

static func blocked(n: int,i: int) -> bool:
	if i==SOURCE or i==EXIT: return false
	if i%7 in [0,6]: return true
	if n<2 or i/7==2 or i in targets(n): return false
	# Leave the centre free and alternate between the two outer lanes.
	# The two intermediate lanes have at most one blocked socket apiece.
	var x := i%7
	var y := i/7
	if y==0 or y==4: return x==1+(n*3+y+n/3)%5
	if n<8: return false
	var hole := 2+(n*5+y+n/4)%3
	return x==hole and not blocked(n,i+(-7 if y==1 else 7))

static func active(s) -> bool:
	return s.fleet.has("east") and s.fleet.east.start>=0.

static func turns(s) -> float:
	var w: Dictionary = s.fleet.east
	return (5.5 if w.queue[0]==EXIT else 4.5)+.25*(count(s)/8)

static func progress(s) -> float:
	if not active(s): return 0.
	return clampf((s.Honey.travel(s)-s.fleet.east.start)*s.Rime.ratio(s)/(turns(s)*TAU),0.,1.)

static func load_at(s) -> float:
	if not active(s): return 0.
	var factor := .25 if balanced(s) and s.fleet.east.queue[0]==EXIT else 1.
	return (1.8+.19*path(s).size()+.12*(count(s)/8))*s.Rime.ratio(s)*factor

static func balanced(s) -> bool:
	return s.fleet.has("east") and count(s) in s.fleet.east.weights and not caught(s,count(s))

static func can_balance(s) -> bool:
	return active(s) and count(s) not in s.fleet.east.weights and EXIT in path(s) and cache(count(s)) in path(s)

static func balance(s) -> bool:
	if not can_balance(s): return false
	s.fleet.east.weights.append(count(s))
	s.Honey.tune(s)
	return true

static func caught(s,n: int) -> bool:
	return s.fleet.has("east") and s.fleet.east.get("catches",{}).has(n)

static func remaining_trade(fraction: float) -> int:
	return clampi(floori(BONUS*(1.-fraction)+1e-8),0,BONUS)

static func recoverable(s) -> int:
	if not active(s) or not balanced(s) or s.fleet.east.queue[0]!=EXIT: return 0
	return remaining_trade(progress(s))

static func catch_rpm(s) -> float:
	if not recoverable(s) or not s.couplings[4]: return 0.
	var extra := load_at(s)*3.
	var gear: int = s.Honey.best_gear(s,extra) if s.Honey.shifting(s) else s.Honey.gear(s)
	return s.Honey.forecast(s,gear,extra).z*s.Rime.ratio(s)

static func catch_weight(s) -> bool:
	if not recoverable(s): return false
	var w: Dictionary = s.fleet.east
	if not w.has("catches"): w.catches = {}
	w.catches[count(s)] = progress(s)
	s.Honey.tune(s)
	return true

static func limit(s) -> float:
	if not active(s): return INF
	var w: Dictionary = s.fleet.east
	var h: Dictionary = s.fleet.hive
	return h.anchor+(w.start+TAU*turns(s)/s.Rime.ratio(s)-h.travel)/s.Honey.ratio(h.gear)

static func allowed(s,i: int) -> bool:
	if not open(s) or count(s)>=SIZE or i<0 or i>=35 or blocked(count(s),i): return false
	var gears := path(s)
	if i in gears or EXIT in gears: return false
	if i==EXIT:
		for target in targets(count(s)).slice(0,2):
			if target not in gears: return false
		if active(s) and s.fleet.east.queue.size()>1: return false
	for j in gears:
		if adjacent(j,i): return true
	return false

static func fit(s,i: int) -> bool:
	if not allowed(s,i) or s.brass<COST or s.Honey.pending(s) or s.Peal.active(s) or s.Chorus.active(s): return false
	if not s.fleet.has("east"):
		s.fleet.east = {"gears":[SOURCE],"routes":[],"start":-1.,"queue":[],"weights":[],"reward":0}
	var w: Dictionary = s.fleet.east
	w.gears.append(i)
	s.brass -= COST
	if i in targets(count(s)):
		w.queue.append(i)
		if not active(s): w.start = s.Honey.travel(s)
	if active(s): s.Honey.tune(s)
	return true

static func undo(s) -> bool:
	var gears := path(s)
	if count(s)==SIZE or gears.size()<2 or gears.back() in targets(count(s)): return false
	gears.pop_back()
	s.brass += COST
	if active(s): s.Honey.tune(s)
	return true

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var w: Dictionary = s.fleet.east
	var i: int = w.queue.pop_front()
	w.start = s.Honey.travel(s) if w.queue else -1.
	var gain := LIFT_TRADE
	if i==EXIT:
		if caught(s,count(s)): gain += remaining_trade(w.catches[count(s)])
		elif cache(count(s)) in w.gears and not balanced(s): gain += BONUS
		w.routes.append(w.gears)
		w.gears = [SOURCE]
	w.reward += gain
	s.Honey.tune(s)

static func reward(s) -> int:
	return s.fleet.east.reward if s.fleet.has("east") else 0

# Only detours and recovered weights can fund the second pump line.
# Keep the nine trade from every ordinary lift permanently in service.
static func surplus(s) -> int:
	return maxi(0,reward(s)-SIZE*3*LIFT_TRADE) if count(s)==SIZE else 0
