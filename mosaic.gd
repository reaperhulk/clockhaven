extends RefCounted
## Each reversible press turns over a fixed group of two-sided glass tiles.
## The program on board is immutable. Edit the next one during the return.
const R = preload("res://sunline.gd")
const DIES := [1,2,4,9,18,36,27,54]
const PANELS := [
	4,1,5,3,6,7,
	8,13,11,12,15,31,26,10,29,28,
	57,59,62,51,48,49,60,53,58,42,61,56,
	47,46,55,63,43,44,21,35,39,33,52,14,30,41,17,23,20,40,24,34]
const SIZE := 48
const PRICE := 1000000000

static func ready(s) -> bool:
	return s.fleet.has("mosaic")

static func begin(s) -> bool:
	if ready(s) or R.count(s)!=R.SIZE or R.active(s): return false
	s.fleet.mosaic = {"log":[],"draft":0,"queued":0,"aboard":0}
	return true

static func count(s) -> int:
	return s.fleet.mosaic.log.size() if ready(s) else 0

static func index(s) -> int:
	return count(s)+int(R.active(s))

static func stations(n: int) -> int:
	return 3 if n<6 else 5 if n<16 else 6 if n<28 else 8

static func tile(j: int) -> float:
	return (j-2.5)*.77

# The car's local +X is always the leading end, including on the return.
static func contact(i: int,j: int) -> float:
	return R.delivery(i)-R.LEAD-tile(j)

static func stamp(plan: int,distance := R.LAP) -> int:
	var result := 0
	for i in 8:
		if distance<contact(i,5): break
		if not plan&(1<<i): continue
		if distance>=contact(i,0): result ^= DIES[i]
		else:
			for j in 6:
				if DIES[i]&(1<<j) and distance>=contact(i,j): result ^= 1<<j
	return result

static func stroke(i: int,distance: float) -> float:
	var travel := 0.
	for j in 6:
		if DIES[i]&(1<<j):
			travel = maxf(travel,1.-smoothstep(.025,.36,absf(distance-contact(i,j))))
	return travel

static func toggle(s,i: int) -> bool:
	if not ready(s) or index(s)>=SIZE or i not in range(stations(index(s))) or s.fleet.mosaic.queued: return false
	s.fleet.mosaic.draft ^= 1<<i
	return true

static func weight(plan: int) -> float:
	var total := 1.25
	for i in 8:
		if plan&(1<<i): total += .48 if i<6 else 1.96
	return total

# Wait until the last affected tile clears the punch on the actual shaft.
# A freewheeling die no longer loads this lap, but its stamp stays aboard.
static func clear_at(i: int) -> float:
	var j := 0
	while not DIES[i]&(1<<j): j += 1
	return contact(i,j)+.36

# Press indices follow the haul rope in stamping order. The final
# press stays engaged until the player seals the crown or the lap ends.
static func cams_for(plan: int,trained: int) -> int:
	if not plan: return 0
	var last := 7
	while not plan&(1<<last): last -= 1
	return plan & trained & ~(1<<last)

static func automatic(w: Dictionary) -> int:
	return w.get("cams",0)

static func next_trip(s) -> int:
	if not ready(s): return -1
	var w: Dictionary = s.fleet.mosaic
	var pending := automatic(w) & ~int(w.get("released",0))
	for i in 8:
		if pending&(1<<i): return i
	return -1

static func releasable(s) -> int:
	if not ready(s): return 0
	if count(s)==SIZE:
		var m: Dictionary = s.fleet.mosaic
		if m.get("crowns",[]).size()==SIZE: return 0
		var spent := 0
		for plan in m.log: spent |= plan
		return spent & ~int(m.get("serviced",0))
	if not R.active(s): return 0
	var w: Dictionary = s.fleet.mosaic
	var remaining: int = w.aboard & ~int(w.get("released",0)) & ~automatic(w)
	var distance := R.distance(s)
	var available := 0
	for i in 8:
		if not remaining&(1<<i): continue
		if distance>=clear_at(i): available |= 1<<i
	return available

static func running_weight(s) -> float:
	var w: Dictionary = s.fleet.mosaic
	return weight(w.aboard & ~int(w.get("released",0)))

static func release_die(s,lane: int,i: int,ray: int) -> bool:
	if i not in range(8) or lane!=R.lane(i) or ray!=count(s) or not releasable(s)&(1<<i): return false
	var w: Dictionary = s.fleet.mosaic
	if ray==SIZE:
		# A single service at each used station recovers missed trim,
		# including rays stamped before clutches were available.
		w.serviced = int(w.get("serviced",0)) | (1<<i)
		if not releasable(s):
			s.fleet.rail.reward += 6*(SIZE-w.get("crowns",[]).size())
			w.crowns = range(SIZE)
		return true
	w.trained = int(w.get("trained",0)) | (1<<i)
	w.released = int(w.get("released",0)) | (1<<i)
	s.Honey.tune(s)
	return true

static func bonus(plan: int) -> int:
	return 18+6*int(bool(plan&64))+6*int(bool(plan&128))

# The economic ledger includes freight. Derive the chapter tally from
# installed rays and crowns so pre-existing stations start at zero too.
static func earned(s) -> int:
	if not ready(s): return 0
	var total: int = 6*s.fleet.mosaic.get("crowns",[]).size()
	for plan in s.fleet.mosaic.log: total += bonus(plan)
	return total

static func leave(s,plan: int):
	s.fleet.rail.start = s.Honey.travel(s)
	s.fleet.mosaic.aboard = plan
	s.fleet.mosaic.cams = cams_for(plan,s.fleet.mosaic.get("trained",0))
	s.fleet.mosaic.released = 0
	s.fleet.mosaic.queued = 0

static func send(s) -> bool:
	if not matched(s) or s.brass<PRICE: return false
	if s.Honey.pending(s) or s.Peal.active(s) or s.Chorus.active(s): return false
	var w: Dictionary = s.fleet.mosaic
	s.brass -= PRICE
	if R.active(s): w.queued = w.draft
	else:
		leave(s,w.draft)
		s.Honey.tune(s)
	w.draft = 0
	return true

# Holly flips exactly Elm + Fir, Ivy exactly Fir + Grove. Toggle the
# whole group together so overlapping tiles keep their previous state.
static func alternate(plan: int,i: int) -> int:
	if i not in [6,7]: return plan
	return plan^(1<<i)^(3<<(i-3))

static func matched(s) -> bool:
	if not ready(s): return false
	var n := index(s)
	return n<SIZE and not s.fleet.mosaic.queued and stamp(s.fleet.mosaic.draft)==PANELS[n]

static func exchange(s,i: int) -> bool:
	if i not in [6,7] or not matched(s) or stations(index(s))<8: return false
	s.fleet.mosaic.draft = alternate(s.fleet.mosaic.draft,i)
	return true

static func refund(s,ray: int) -> bool:
	if not ready(s) or not R.active(s) or index(s)!=ray: return false
	var w: Dictionary = s.fleet.mosaic
	if not w.queued or w.draft: return false
	w.draft = w.queued
	w.queued = 0
	s.brass += PRICE
	return true

static func lesson(s) -> Array:
	if not ready(s): return ["Open the Sunburst","Turn the workshops into glass presses"]
	var n := index(s)
	if count(s)==SIZE:
		return ["Continue to Eastworks   [G]","Service gold hubs for missed crowns" if releasable(s) else "All 48 crowns fitted"]
	if R.active(s) and s.Honey.rpm(s)<.01: return ["Select Reduction","Give the presses enough torque"]
	var free := releasable(s)
	for i in 8:
		if free&(1<<i): return ["Pull gold hub to %s"%R.STOPS[i],"Release every press for +6 trade"]
	if n==SIZE: return ["Last ray on the way","Inspect the Sun   [V]"]
	if s.fleet.mosaic.queued: return ["Ray %d queued"%(n+1),"Refund to edit before departure"]
	if matched(s): return ["Pull left pulley to right","Or drag the design to Holly or Ivy" if n>=28 else "1B brass   •   +18 trade"]
	if not n and not s.fleet.mosaic.draft: return ["Tap Cedar","Its press flips the third tile"]
	return ["Match the two rows","Two flips cancel   •   Hint suggests a press"]

static func finish(s):
	var w: Dictionary = s.fleet.mosaic
	if w.get("released",0)==w.aboard:
		if not w.has("crowns"): w.crowns = []
		w.crowns.append(count(s))
		s.fleet.rail.reward += 6
	w.released = 0
	w.log.append(w.aboard)
	s.fleet.rail.reward += bonus(w.aboard)
	w.aboard = 0
	w.cams = 0
	if w.queued: leave(s,w.queued)
