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

# After the first terrace a second clutch can pick up the waiting
# tower. Record travel in hive radians so a stop or gear change never
# advances either cable by itself.
static func second(s) -> int:
	if count(s)<8 or not active(s): return -1
	var q: Array = s.fleet.east.queue
	return q[1] if q.size()>=2 and q[1]!=EXIT else -1

static func paired(s) -> bool:
	return second(s)>=0 and s.fleet.east.has("clutch")

static func credit(s) -> float:
	if second(s)<0: return 0.
	var w: Dictionary = s.fleet.east
	return w.get("credit",0.)+(s.Honey.travel(s)-w.clutch if paired(s) else 0.)

static func second_height(s) -> float:
	return clampf(credit(s)*s.Rime.ratio(s)/(turns(s)*TAU),0.,1.) if second(s)>=0 else 0.

static func toggle(s) -> bool:
	if second(s)<0: return false
	var w: Dictionary = s.fleet.east
	if paired(s):
		w.credit = credit(s)
		w.erase("clutch")
	else:
		w.clutch = s.Honey.travel(s)
	s.Honey.tune(s)
	return true

static func floors(n: int,j: int) -> int:
	return 1+((n/8+j)%3)

static func extra_load(s) -> float:
	if second(s)<0: return 0.
	# The two drums share their idlers. Only the second cable and
	# its tower add resistance. Taller spires need more torque.
	var n := count(s)
	var j := targets(n).find(second(s))
	return (1.8+.12*(n/8)+1.2*(floors(n,j)-1))*s.Rime.ratio(s)

# With both drums coupled, a turn replaces two sequential turns.
# Compare only the overlap. The final stretch costs the same either way.
static func savings(s,single: float,dual: float) -> float:
	if single<=0. or dual<=0. or second(s)<0: return 0.
	return 60.*turns(s)*(1.-progress(s))*(2./single-1./dual)

static func full_load(s,gears: int) -> float:
	return (1.8+.19*gears+.12*(count(s)/8))*s.Rime.ratio(s)+(extra_load(s) if paired(s) else 0.)

static func load_at(s) -> float:
	if not active(s): return 0.
	var factor := .25 if balanced(s) and s.fleet.east.queue[0]==EXIT else 1.
	return full_load(s,path(s).size())*factor

static func balanced(s) -> bool:
	return s.fleet.has("east") and count(s) in s.fleet.east.weights and not caught(s,count(s))

static func can_balance(s) -> bool:
	return active(s) and second(s)<0 and count(s) not in s.fleet.east.weights and EXIT in path(s) and cache(count(s)) in path(s)

static func balance(s) -> bool:
	if not can_balance(s): return false
	s.fleet.east.weights.append(count(s))
	set_stop(s)
	s.Honey.tune(s)
	return true

static func caught(s,n: int) -> bool:
	return s.fleet.has("east") and s.fleet.east.get("catches",{}).has(n)

static func remaining_trade(fraction: float) -> int:
	return clampi(floori(BONUS*(1.-fraction)+1e-8),0,BONUS)

static func recoverable(s) -> int:
	if not active(s) or not balanced(s) or s.fleet.east.queue[0]!=EXIT: return 0
	return remaining_trade(progress(s))

# The stop acts on the bridge drum. A whole pair takes two half
# weights (8 then 7), leaving some assistance on both bridges.
const BRAKE_AT := 16

static func reserve(s) -> int:
	var cost: int = s.Falls.LINK_COST
	var earned := banked(s)
	if earned>=cost*(s.Falls.LOCKS-s.Falls.LOCKS/s.Falls.ROW): return 0
	var needed := cost-earned%cost
	return needed if needed<cost else ceili(cost/2.)

static func armed(s) -> bool:
	return s.fleet.has("east") and s.fleet.east.get("brake",false)

static func stop_trade(s) -> int:
	return s.fleet.east.get("stop_trade",0) if active(s) else 0

static func can_arm(s) -> bool:
	if count(s)<BRAKE_AT or not active(s) or not balanced(s): return false
	var keep := reserve(s)
	if not keep: return false
	# Do not rewind a weight dropped after the catch point.
	return s.fleet.east.queue[0]!=EXIT or progress(s)<1.-float(keep)/BONUS-1e-7

static func set_stop(s):
	var w: Dictionary = s.fleet.east
	if armed(s) and can_arm(s): w.stop_trade = reserve(s)
	else: w.erase("stop_trade")

static func toggle_brake(s) -> bool:
	if not can_arm(s): return false
	s.fleet.east.brake = not armed(s)
	set_stop(s)
	return true

static func catch_rpm(s) -> float:
	if not recoverable(s) or not s.couplings[4]: return 0.
	var extra := load_at(s)*3.
	var gear: int = s.Honey.best_gear(s,extra) if s.Honey.shifting(s) else s.Honey.gear(s)
	return s.Honey.forecast(s,gear,extra).z*s.Rime.ratio(s)

static func catch_weight(s) -> bool:
	if not recoverable(s): return false
	catch_at(s,progress(s))
	return true

static func catch_at(s,fraction: float):
	var w: Dictionary = s.fleet.east
	w.erase("stop_trade")
	if not w.has("catches"): w.catches = {}
	w.catches[count(s)] = fraction
	s.Honey.tune(s)

static func limit(s) -> float:
	if not active(s): return INF
	var w: Dictionary = s.fleet.east
	var h: Dictionary = s.fleet.hive
	var fraction := 1.-float(stop_trade(s))/BONUS if w.queue[0]==EXIT else 1.
	return h.anchor+(w.start+fraction*TAU*turns(s)/s.Rime.ratio(s)-h.travel)/s.Honey.ratio(h.gear)

# The linked towers expose both bridge supports at half height.
# The bridge gears draw torque immediately, but the bridge cable waits.
static func bridge_ready(s) -> bool:
	return not active(s) or s.fleet.east.queue.size()<2 or (paired(s) and second_height(s)>=.5)

static func allowed(s,i: int) -> bool:
	if not open(s) or count(s)>=SIZE or i<0 or i>=35 or blocked(count(s),i): return false
	var gears := path(s)
	if i in gears or EXIT in gears: return false
	if i==EXIT:
		for target in targets(count(s)).slice(0,2):
			if target not in gears: return false
		if not bridge_ready(s): return false
	for j in gears:
		if adjacent(j,i): return true
	return false

# Trace backwards from an empty landmark to the nearest powered tooth.
# Never route through another lift: it would lock a second purchase.
static func branch(s,goal: int) -> Array:
	var n := count(s)
	if not open(s) or n>=SIZE: return []
	return trace(n,path(s),goal)

static func trace(n: int,gears: Array,goal: int) -> Array:
	var lifts := targets(n)
	if goal in gears or EXIT in gears or (goal not in lifts and goal!=cache(n)): return []
	if goal==EXIT and (lifts[0] not in gears or lifts[1] not in gears): return []
	var pending := [goal]
	var parent := {}
	parent[goal] = -1
	while pending:
		var i: int = pending.pop_front()
		for d in DIR:
			var j: int = i+d
			if j not in range(35) or not adjacent(i,j) or j in parent: continue
			if j in gears:
				var route := [j]
				while i>=0:
					route.append(i)
					i = parent[i]
				return route
			if j in lifts or blocked(n,j): continue
			parent[j] = i
			pending.append(j)
	return []

static func quote(s,route: Array) -> float:
	return full_load(s,path(s).size()+route.size()-1)

static func build(s,route: Array) -> bool:
	if route.size()<2 or s.brass<COST*(route.size()-1) or s.Honey.pending(s) or s.Peal.active(s) or s.Chorus.active(s): return false
	if route!=branch(s,route.back()): return false
	if route.back()==EXIT and not bridge_ready(s): return false
	# The checked branch has only free idlers before its single landmark.
	# Use the same seating path as a manual stroke, including shaft tuning.
	for i in range(1,route.size()):
		if not fit(s,route[i]): return false
	return true

# After the new bed unfolds, prepay a tower on the next street.
# No gears engage across an unfinished bridge.
static func planning(s) -> bool:
	return count(s)>=BRAKE_AT and active(s) and s.fleet.east.queue[0]==EXIT and progress(s)>=.48

static func booked(s) -> Array:
	return s.fleet.east.get("plan",[]) if s.fleet.has("east") else []

static func planned(s) -> int:
	var route := booked(s)
	return route.back() if route else -1

# The last span leads to Twinfalls. Fit the west pump's four-turn
# tutorial ratio here and leave the east socket to the player.
static func west_ready(s) -> bool:
	return s.fleet.has("east") and s.fleet.east.has("west")

static func stage_west(s,gear: int) -> bool:
	if count(s)!=SIZE-1 or not planning(s) or west_ready(s): return false
	if not s.Falls.matches(s,0,[gear,gear],4): return false
	s.fleet.east.west = gear
	return true

static func blueprint(s,goal: int) -> Array:
	var n := count(s)+1
	if n>=SIZE or not planning(s) or goal not in targets(n).slice(0,2): return []
	return trace(n,[SOURCE],goal)

static func book(s,goal: int) -> bool:
	var route := blueprint(s,goal)
	if not route or planned(s)>=0: return false
	var price := (route.size()-1)*COST
	if s.brass<price: return false
	s.brass -= price
	s.fleet.east.plan = route
	return true

static func lesson(s) -> Array:
	var n := count(s)
	if n==SIZE: return ["Open Twinfalls   [Enter]","Every 15 bonus trade links a pump pair"]
	if active(s) and s.Honey.rpm(s)<.01: return ["Shift to Reduction","The lift keeps its position"]
	if planning(s) and n==SIZE-1:
		if west_ready(s): return ["West pump ready","Fit the east pump in Twinfalls"]
		return ["Prepare the west pump","Drag 1× to teal for 4 measures"]
	if planning(s) and planned(s)<0: return ["Plan the next street","Drag a floor count to the teal gear"]
	if can_balance(s): return ["Drag weight to bridge for speed","Or keep +15 trade for Twinfalls"]
	if can_arm(s):
		if armed(s): return ["Brake set for +%d trade"%stop_trade(s),"Tap the weight to release the brake"]
		return ["Tap the weight for auto catch","Reserve +%d trade for Twinfalls"%reserve(s)]
	if recoverable(s): return ["Pull the bridge back to the weight","Save +%d trade at full load"%recoverable(s)]
	if EXIT in path(s) and second(s)>=0: return ["Bridge queued","Both towers must finish first"]
	if EXIT in path(s): return ["Bridge connected","The next street opens when it rises"]
	if second(s)>=0:
		if paired(s):
			if bridge_ready(s): return ["Fit the bridge while lifting","Both supports are halfway up"]
			return ["Both towers lifting","Fit the bridge at 50% on both"]
		return ["Tap Link to raise both","Extra load slows the shared shaft"]
	var goals := targets(n)
	if goals[0] not in path(s) or goals[1] not in path(s):
		if n>=8 and goals[0] not in path(s) and goals[1] not in path(s):
			return ["Start with the taller tower","A lighter second hoist draws less torque"]
		return ["Hold a tower to trace a branch","Release on the teal gear to build"]
	if active(s) and s.fleet.east.queue.size()>1:
		return ["First tower lifting","Plan the bridge while it rises" if cache(n) in path(s) else "Connect +15 while the bridge waits"]
	if cache(n) in path(s): return ["Hold the bridge to trace a route","Keep +15 or use it for speed"]
	return ["Hold the bridge to trace a route","Or connect +15 before the bridge"]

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
	if west_ready(s):
		s.fleet.east.erase("west")
		return true
	if planned(s)>=0:
		var route := booked(s)
		s.brass += (route.size()-1)*COST
		s.fleet.east.erase("plan")
		return true
	var gears := path(s)
	if count(s)==SIZE or gears.size()<2 or gears.back() in targets(count(s)): return false
	gears.pop_back()
	s.brass += COST
	if active(s): s.Honey.tune(s)
	return true

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var w: Dictionary = s.fleet.east
	if w.queue[0]==EXIT and stop_trade(s):
		catch_at(s,1.-float(stop_trade(s))/BONUS)
		return
	var advanced := credit(s)
	var together := second_height(s)>=1.-1e-10
	var i: int = w.queue.pop_front()
	w.erase("clutch")
	w.erase("credit")
	if together: w.queue.pop_front()
	# Simultaneous towers leave no credit on a queued bridge.
	w.start = s.Honey.travel(s)-(0. if together else advanced) if w.queue else -1.
	var gain := LIFT_TRADE*2 if together else LIFT_TRADE
	if i==EXIT:
		if caught(s,count(s)): gain += remaining_trade(w.catches[count(s)])
		elif cache(count(s)) in w.gears and not balanced(s): gain += BONUS
		w.routes.append(w.gears)
		w.gears = [SOURCE]
	w.reward += gain
	if i==EXIT and planned(s)>=0:
		var route := booked(s)
		w.erase("plan")
		# Return the deposit before the normal branch purchase. If another
		# job prevents seating, the funds stay available for hand fitting.
		s.brass += (route.size()-1)*COST
		build(s,route)
	if i==EXIT and west_ready(s):
		s.Falls.fit(s,0,w.west)
		w.erase("west")
	s.Honey.tune(s)

static func reward(s) -> int:
	return s.fleet.east.reward if s.fleet.has("east") else 0

# Only detours and recovered weights can fund the second pump line.
# Keep the nine trade from every ordinary lift permanently in service.
static func banked(s) -> int:
	var lifts := count(s)*3
	if count(s)<SIZE and s.fleet.has("east"):
		for i in targets(count(s)):
			if i in path(s) and i not in s.fleet.east.queue: lifts += 1
	return maxi(0,reward(s)-lifts*LIFT_TRADE)

static func surplus(s) -> int:
	return banked(s) if count(s)==SIZE else 0
