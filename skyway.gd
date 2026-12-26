extends RefCounted
## The driven wheel winds a hoist on its own axle. Each finished span
## hands rotation on through a 32-tooth wheel, restoring the line ratio.
const SUPPORT := .20
const RISE := 4.
const SHOP_TRADE := .01
const SHOP_PRICE := 120000

const TRIAL_OPEN := .35
const LINKED := .42
const TEETH := [16,32,48]
const LOAD := [6.,11.,18.,26.,12.,30.,37.,19.,33.,41.,28.,46.]
const NAMES := ["Landing","Quay","Parapet","Watch","Chimes","Gate","Causeway","Market","Belfry","Locks","Citadel","Crown"]
const TURNS := [5,7,7,7,9,7,7,9,8,7,10,7]
const COURSE := [.12,.44,.75,.95,.58,.22,-.15,-.56,-.25,.14,.46,.8]

# Older bridges have the plain output. Their shutters can be opened
# from the terminus for the same price as during construction.
static func shops(s,opened := true) -> int:
	var total := 0
	if not s.fleet.has("spans"): return 0
	for span in s.fleet.spans:
		if span.latched and span.get("market",false)==opened: total += frontage(span.gear)
	return total

static func frontage(k: int) -> int:
	return TEETH[k]/16

static func ready(s) -> bool:
	return s.Air.total(s)==12

# A pre-tied beacon can drive the trial inlet on its own. Otherwise
# the last beacon sets the pace. The paid hoist still needs all three.
static func beacon_progress(s) -> float:
	if s.fleet.has("spans"): return 1.
	if not s.fleet.has("docks"): return 0.
	var lead: int = s.fleet.get("lead_beacon",-1)
	if lead>=0: return s.Air.fraction(s,lead) if s.Air.active(s,lead) else 1.
	var progress := 1.
	for i in 3:
		if s.fleet.docks[i].size()!=4: return 0.
		if s.Air.active(s,i): progress = minf(progress,s.Air.fraction(s,i))
	return progress

static func accessible(s) -> bool:
	return beacon_progress(s)>=TRIAL_OPEN

static func trial(s) -> int:
	return s.fleet.get("landing_wheel",-1)

static func trial_tow(s) -> bool:
	return trial(s)>=0 and s.fleet.get("landing_tow",false)

static func fit(s,k: int,tow := false) -> bool:
	if not accessible(s) or k not in range(3) or spans(s): return false
	s.fleet.landing_wheel = k
	if tow: s.fleet.landing_tow = true
	else: s.fleet.erase("landing_tow")
	return true

static func spans(s) -> Array:
	return s.fleet.get("spans",[])

static func count(s) -> int:
	var a := spans(s)
	return a.size()-int(not a.is_empty() and not a.back().latched)

static func working(s) -> bool:
	if not s.fleet: return false
	var a := spans(s)
	return not a.is_empty() and a.back().stop>s.shafts[4]+1e-8

static func fraction(s) -> float:
	if not working(s): return 1.
	var a: Dictionary = spans(s).back()
	return inverse_lerp(a.start,a.stop,s.shafts[4])

static func hoist_rpm(s) -> float:
	if not working(s): return 0.
	return s.speed*s.ratio(s.drive)*s.gearing(s.couplings[4])*ratio(spans(s).back().gear)*60./TAU

static func price(s,k: int,traders := -1) -> int:
	if traders<0: traders = s.fleet.get("roles",[]).count(1)
	return (3+k*2)*(4+count(s))*50000*(10-traders*2)/10

static func ratio(k: int) -> float:
	return 32./TEETH[k]

# Closed shop bays lend their weights to the next lift. Keep its rig
# intact after retrofit, and preserve the load of older lifts in flight.
static func ballast(s) -> int:
	var n := count(s)
	if not n or n>=LOAD.size(): return 0
	var line := spans(s)
	if line.size()>n: return line[n].get("weights",0)
	var source: Dictionary = line[n-1]
	return 0 if source.get("market",false) else frontage(source.gear)

static func effort(s,k: int,mask: int) -> float:
	var weight: float = LOAD[count(s)]*(1.-SUPPORT*ballast(s))
	for i in 3:
		if mask & (1<<i): weight *= .70 if s.fleet.roles[i]==0 else .88
	return weight*ratio(k)

static func load_at(s) -> float:
	if not working(s): return 0.
	var a: Dictionary = spans(s).back()
	return effort(s,a.gear,a.mask)*(LINKED if a.harness else 1.)

static func limit(s) -> float:
	return spans(s).back().stop if working(s) else INF

static func forecast(s,k: int,mask: int) -> Vector3:
	return project(s,k,load_at(s) if working(s) else effort(s,k,mask))

static func project(s,k: int,load: float) -> Vector3:
	if s.round_stop>0: load += s.Rounds.LOAD
	var best: Vector2 = s.North.forecast(s,s.couplings[4],load)
	if s.governor:
		for slot in [1,2]:
			var f: Vector2 = s.North.forecast(s,slot,load)
			if f.y>best.y or (best.y==0 and f.x>best.x): best = f
	return Vector3(load,best.x,best.y*ratio(k))

# The first manually secured harness is a permanent pattern until
# rewind. Refit roles and motor settings are evaluated at each lift.
static func trained(s) -> bool:
	for span in spans(s):
		if span.latched and span.harness: return true
	return false

static func linked(s,k: int) -> Vector3:
	return project(s,k,effort(s,k,7)*LINKED)

# A crew that already knows all three springs can secure the harness
# on departure. Otherwise the player teaches the formation in flight.
static func prepared(s) -> bool:
	return trained(s) or (s.Air.trained(s,0) and s.Air.trained(s,1) and s.Air.trained(s,2))

static func fleet_forecast(s,k: int) -> Vector3:
	return linked(s,k) if prepared(s) else project(s,k,effort(s,k,7))

enum Launch { SOLO, RECALL, FLEET }

static func place(s,k: int,launch := Launch.SOLO) -> bool:
	if launch==Launch.RECALL and not trained(s): return false
	var fleet := launch!=Launch.SOLO
	var harness := fleet and prepared(s)
	if not ready(s) or k not in range(3): return false
	var n := count(s)
	if n>=LOAD.size() or spans(s).size()!=n or s.brass<price(s,k): return false
	s.brass -= price(s,k)
	s.fleet.erase("landing_wheel")
	s.fleet.erase("landing_tow")
	if not s.fleet.has("spans"): s.fleet.spans = []
	s.fleet.spans.append({"weights":ballast(s),"gear":k,"start":s.shafts[4],"stop":s.shafts[4]+TAU*TURNS[n]/ratio(k),"latched":false,"mask":7 if fleet else 0,"harness":harness})
	s.North.govern(s)
	return true

# Once the crew has completed three spans it can change silk at
# the bridge. The wheel and its paid price are fixed once launched.
static func docked(s) -> bool:
	var n := count(s)
	return n>=3 and n<LOAD.size() and spans(s).size()==n and ready(s)

static func handover(s) -> bool:
	return count(s)==LOAD.size()-1 and spans(s).size()==LOAD.size() and not working(s) and not moored(s)

static func refit(s,i: int,n: int) -> bool:
	return i in range(3) and n==count(s) and (docked(s) or handover(s)) and s.Air.fit(s,i,1-s.fleet.roles[i])

# Swap the silk on a ship that is already pulling. The rope, screw,
# harness and paid gear stay in place. Only the role and load change.
static func can_rerig(s,i: int,n: int) -> bool:
	return i in range(3) and n>=3 and n==count(s) and working(s) and bool(spans(s).back().mask & (1<<i))

static func rig_offer(s,i: int,n: int) -> Dictionary:
	if not can_rerig(s,i,n): return {}
	var trial = s.simulation_copy()
	var role: int = 1-s.fleet.roles[i]
	if not trial.Air.fit(trial,i,role): return {}
	var drive: Vector2 = trial.North.forecast(trial,trial.couplings[4])
	var result := {"role":role,"load":trial.North.cam_load(trial),"motor":trial.stall_torque()-s.stall_torque(),
		"income":trial.yield_per_turn()-s.yield_per_turn(),"capacity":drive.x,"safe":role==0 or drive.y>0.,
		"before":s.simulation_copy().hoist_seconds()}
	result.after = trial.hoist_seconds()
	return result

static func rerig(s,i: int,n: int,roles: Array) -> bool:
	if not can_rerig(s,i,n) or roles!=s.fleet.roles: return false
	var offer := rig_offer(s,i,n)
	return offer and offer.safe and s.Air.fit(s,i,offer.role)

# Recheck the new price and load against the live fleet before changing
# any silk. A rejected drop leaves the old ship and its governor intact.
static func refit_launch(s,i: int,n: int,k: int) -> bool:
	if not docked(s) or k not in range(3): return false
	var trial = s.simulation_copy()
	if not refit(trial,i,n) or trial.brass<price(trial,k) or fleet_forecast(trial,k).z<=0: return false
	return refit(s,i,n) and place(s,k,Launch.FLEET)

static func tow(s,i: int) -> bool:
	return i in range(3) and attach(s,1<<i,false)

# A group ordered from the tow rings can use a learned harness just
# like the launch grip. Apply all lines together before shifting.
static func attach(s,lines: int,formation: bool) -> bool:
	if lines<1 or lines>7 or not working(s): return false
	var a: Dictionary = spans(s).back()
	if a.mask & lines: return false
	a.mask |= lines
	if formation and a.mask==7 and prepared(s): a.harness = true
	s.North.govern(s)
	return true

# Keep a first full formation at the upper stop until the player seats
# the output wheel. Training there cannot change the completed stroke.
static func moored(s) -> bool:
	var line := spans(s)
	return not line.is_empty() and not line.back().latched and line.back().mask==7 and not working(s) and not prepared(s)

static func can_link(s) -> bool:
	if not working(s) and not moored(s): return false
	var a: Dictionary = spans(s).back()
	return a.mask==7 and not a.harness

static func link(s) -> bool:
	if not can_link(s): return false
	spans(s).back().harness = true
	if working(s): s.North.govern(s)
	return true

static func retrofit(s) -> bool:
	if count(s)!=LOAD.size(): return false
	var cost := shops(s,false)*SHOP_PRICE
	if cost==0 or s.brass<cost: return false
	s.brass -= cost
	for span in spans(s): span.market = true
	return true

static func latch(s,market := false) -> bool:
	if working(s) or spans(s).size()==count(s): return false
	var span: Dictionary = spans(s).back()
	if market:
		var cost := frontage(span.gear)*SHOP_PRICE
		if s.brass<cost: return false
		s.brass -= cost
		span.market = true
	span.latched = true
	return true
