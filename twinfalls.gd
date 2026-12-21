extends RefCounted
## Each pump displaces one measure per output turn. The two pumps share
## an input turn counter but take power from opposing Eastworks streets.
const ROW := 7
const LOCKS := 28
const COURSES := 5
const SIZE := COURSES*LOCKS
const TEETH := [20,30,40,36]
const RATIOS := [.5,1.,2.,1.5]
const BYPASS_COST := 3
const LINK_COST := 15
const PRIME_COST := 6
const PRIME_FACTOR := .25
const HOIST_SHARE := .6
const BOTH := 2
const PRICE := 1650000000

static func open(s) -> bool:
	return s.East.count(s)==s.East.SIZE

static func count(s) -> int:
	return s.fleet.falls.log.size() if s.fleet.has("falls") else 0

static func active(s) -> bool:
	return s.fleet.has("falls") and s.fleet.falls.start>=0.

static func index(s) -> int:
	return count(s)+int(active(s))+int(active(s) and not s.fleet.falls.queue.is_empty())

static func site(s) -> int:
	return mini(count(s)/COURSES,LOCKS-1)

static func init(s):
	if not s.fleet.has("falls"):
		s.fleet.falls = {"log":[],"start":-1.,"live":[],"draft":[-1,-1],"queue":[],"reward":0,"primed":{}}

static func street(n: int,k: int) -> int:
	var row := n/ROW+k
	var x := n%ROW+1
	return row*8+(x if row%2==0 else 8-x)

static func available(i: int) -> int:
	return 3 if i<COURSES*7 else 4

static func volume(k: int,turns: int) -> int:
	return roundi(RATIOS[k]*turns)

static func target(s,i: int) -> Vector2i:
	if i<5: return [Vector2i(4,4),Vector2i(2,4),Vector2i(4,8),Vector2i(8,2),Vector2i(8,4)][i]
	var n := i/COURSES
	var serial: int = s.fleet.east.routes[street(n,0)].size()*7+s.fleet.east.routes[street(n,1)].size()
	# Each row introduces a new pattern. Using a legal pair to derive
	# the specification keeps every player-built street solvable.
	var a := (n*3+serial+i%COURSES)%available(i)
	var b := (i/2+n+serial/4)%available(i)
	var turns := 4+2*((serial+i+n/2)%3)
	if i%COURSES==4:
		# An efficient run or a longer, more profitable reduction.
		turns = 8
		a = n%2
		b = 1-a
	return Vector2i(volume(a,turns),volume(b,turns))

static func flow(pair: Array) -> float:
	return RATIOS[pair[0]]+RATIOS[pair[1]]

static func draft(s) -> Array:
	return s.fleet.falls.draft if s.fleet.has("falls") else [-1,-1]

static func editable(s) -> bool:
	return open(s) and index(s)<SIZE and (not s.fleet.has("falls") or not s.fleet.falls.queue)

static func fit(s,k: int,gear: int) -> bool:
	if not editable(s) or k not in [0,1] or gear not in range(available(index(s))): return false
	init(s)
	s.fleet.falls.draft[k] = gear
	return true

static func remove(s,k: int) -> bool:
	if k not in [0,1] or not editable(s) or draft(s)[k]<0: return false
	s.fleet.falls.draft[k] = -1
	return true

# A fitted gear fixes the turn count for its tank. Preview that stop
# while the other socket is empty so the player can compare ratios.
static func preview_turns(i: int,goal: Vector2i,pair: Array) -> int:
	if i<COURSES or pair==[-1,-1]: return 4
	for turns in [2,4,6,8]:
		if pair[0]>=0 and volume(pair[0],turns)!=goal.x: continue
		if pair[1]>=0 and volume(pair[1],turns)!=goal.y: continue
		return turns
	return 4

static func matches(s,i: int,pair: Array,turns: int) -> bool:
	if i>=SIZE or turns not in [2,4,6,8] or (i<COURSES and turns!=4): return false
	if pair[0] not in range(available(i)) or pair[1] not in range(available(i)): return false
	return Vector2i(volume(pair[0],turns),volume(pair[1],turns))==target(s,i)

# The waterworks remember ratios, not the number of turns. Each stop
# fixes both required ratios uniquely. A partial manual fit takes priority.
static func presets(s) -> Dictionary:
	var results := {}
	if count(s)<COURSES or not editable(s) or draft(s)!=[-1,-1]: return results
	var goal := target(s,index(s))
	for job in s.fleet.falls.log:
		var turns := int(goal.x/RATIOS[job[0]])
		if turns not in [2,4,6,8] or results.has(turns): continue
		if volume(job[0],turns)==goal.x and volume(job[1],turns)==goal.y:
			results[turns] = [job[0],job[1]]
	return results

static func lesson(s) -> Array:
	if count(s)==SIZE: return ["Open the Hanging Gardens   [4]","The final gear pairs feed the gardens"]
	if active(s) and s.Honey.rpm(s)<.01: return ["Shift to Reduction","Stalled pumps keep their fill"]
	if can_prime(s):
		if s.East.surplus(s)>=LINK_COST: return ["Drag Prime across both cranks","6 trade and 15 Eastworks bonus"]
		return ["Drag Prime to either crank","6 trade cuts pump load by 75%"]
	if link_source(s)>=0: return ["Drag gold to the other crank","Spend 15 Eastworks trade for both"]
	if can_bypass(s): return ["Drag a crate to its crank","Bypass the hoist for 3 less trade"]
	if not editable(s): return ["Watch the pumps fill the basin","The next pair is already queued" if index(s)<SIZE else "The last basin opens the gardens"]
	if presets(s): return ["Pull gold to a teal stop","Recall a pair or fit your own"]
	if -1 in draft(s):
		var side := "west" if draft(s)[0]<0 else "east"
		return ["Drag a gear pair to the %s shaft"%side,"Use four turns here" if index(s)<5 else "Output = ratio × input turns"]
	for t in [2,4,6,8]:
		if matches(s,index(s),draft(s),t): return ["Pull gold to %d turns"%t,"Earn %d trade on completion"%(5+2*t)]
	return ["Change one or both gear pairs","Match both tanks at the same turn count"]

static func can_prime(s) -> bool:
	return active(s) and site(s)%ROW!=0 and not s.fleet.falls.primed.has(site(s))

static func prime(s,k: int,both := false) -> bool:
	if not can_prime(s) or k not in [0,1]: return false
	# A single sweep buys both lines or neither, even when the
	# Eastworks balance changes between preview and release.
	if both:
		if s.East.surplus(s)<LINK_COST: return false
		s.fleet.east.reward -= LINK_COST
		k = BOTH
	s.fleet.falls.primed[site(s)] = k
	s.fleet.falls.reward -= PRIME_COST
	s.Honey.tune(s)
	return true

# The first valve draws from the previous station. Eastworks can
# supply a second line without a second diversion from that neighbour.
static func link_source(s) -> int:
	if not active(s) or s.East.surplus(s)<LINK_COST: return -1
	var k: int = s.fleet.falls.primed.get(site(s),-1)
	return k if k in [0,1] else -1

static func link(s,n: int,k: int) -> bool:
	if k not in [0,1] or n!=site(s) or link_source(s)!=k: return false
	s.fleet.falls.primed[n] = BOTH
	s.fleet.east.reward -= LINK_COST
	s.Honey.tune(s)
	return true

# Only the unassisted side changes. A bypassed freight hoist already
# removed part of its load, so apply the relief to what remains.
static func relief(s,k: int) -> float:
	return prime_relief(s,1-k)

static func prime_relief(s,k: int) -> float:
	var w: Dictionary = s.fleet.falls
	var saving: float = resistance(w.live,k,-1)*(1.-PRIME_FACTOR)*s.Rime.ratio(s)
	return saving*(1.-HOIST_SHARE if w.get("bypass",-1)==k else 1.)

static func resistance(pair: Array,k: int,primed: int) -> float:
	return 1.48*RATIOS[pair[k]]*(PRIME_FACTOR if primed==k or primed==BOTH else 1.)

static func load_for(s,pair: Array,n := -1) -> float:
	# Reflect the resisting torque at each pump back to its driver.
	var relief: int = s.fleet.falls.primed.get(site(s) if n<0 else n,-1)
	return (1.+resistance(pair,0,relief)+resistance(pair,1,relief))*s.Rime.ratio(s)

# On long strokes the freight hoist can disengage once the tank is
# half full. Only this stroke loses the hoist's trade and resistance.
static func can_bypass(s) -> bool:
	if not active(s): return false
	var w: Dictionary = s.fleet.falls
	return w.live[2]>=6 and not w.has("bypass") and progress(s)>=.5

static func saving(s,k: int) -> float:
	var w: Dictionary = s.fleet.falls
	return HOIST_SHARE*resistance(w.live,k,w.primed.get(site(s),-1))*s.Rime.ratio(s)

static func bypass(s,basin: int,k: int) -> bool:
	if k not in [0,1] or count(s)!=basin or not can_bypass(s): return false
	s.fleet.falls.bypass_at = progress(s)
	s.fleet.falls.bypass = k
	s.Honey.tune(s)
	return true

static func load_at(s) -> float:
	if not active(s): return 0.
	var w: Dictionary = s.fleet.falls
	return load_for(s,w.live)-(saving(s,w.bypass) if w.has("bypass") else 0.)

# Predict a separate stroke. The current pair comes off the drive
# before the queued pair takes its place, including at a site boundary.
static func seconds(s,pair: Array,turns: int) -> float:
	var extra := load_for(s,pair,index(s)/COURSES)-load_at(s)
	return duration(s,turns,extra)

static func duration(s,turns: float,extra: float) -> float:
	if not s.couplings[4]: return INF
	var gear: int = s.Honey.best_gear(s,extra) if s.Honey.shifting(s) else s.Honey.gear(s)
	var rpm: float = s.Honey.forecast(s,gear,extra).z*s.Rime.ratio(s)
	return 60.*turns/rpm if rpm>0. else INF

static func reward(s) -> int:
	return s.fleet.falls.reward if s.fleet.has("falls") else 0

static func start(s,job: Array):
	var w: Dictionary = s.fleet.falls
	w.start = s.Honey.travel(s)
	w.live = job
	w.queue = []

static func send(s,turns: int,recall := false) -> bool:
	if not editable(s): return false
	var pair: Array = presets(s).get(turns,[]) if recall else draft(s)
	if not pair or not matches(s,index(s),pair,turns): return false
	if s.brass<PRICE or s.Honey.pending(s) or s.Peal.active(s) or s.Chorus.active(s): return false
	var w: Dictionary = s.fleet.falls
	var job: Array = pair+[turns]
	w.draft = [-1,-1]
	s.brass -= PRICE
	if active(s): w.queue = job
	else:
		start(s,job)
		s.Honey.tune(s)
	return true

static func progress(s) -> float:
	if not active(s): return 0.
	var w: Dictionary = s.fleet.falls
	return clampf((s.Honey.travel(s)-w.start)*s.Rime.ratio(s)/(TAU*w.live[2]),0.,1.)

static func limit(s) -> float:
	if not active(s): return INF
	var w: Dictionary = s.fleet.falls
	var h: Dictionary = s.fleet.hive
	return h.anchor+(w.start+TAU*w.live[2]/s.Rime.ratio(s)-h.travel)/s.Honey.ratio(h.gear)

static func finish(s):
	if not active(s) or s.shafts[4]<limit(s)-1e-8: return
	var w: Dictionary = s.fleet.falls
	w.reward += 5+2*w.live[2]
	if w.erase("bypass"):
		w.erase("bypass_at")
		w.reward -= BYPASS_COST
	w.log.append(w.live)
	w.live = []
	w.start = -1.
	if w.queue: start(s,w.queue)
	s.Honey.tune(s)
