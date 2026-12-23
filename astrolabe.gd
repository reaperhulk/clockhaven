extends RefCounted
## Each dial has a 24T sun and a 60T internal ring. The 68T outside
## race turns against the sun, so simultaneous input gives fine motion.
const SIZE := 72
const SUN := -32./24.
const RING := 32./68.
const TRIM := TAU/16.
const ORDER := [4,10,2,8,5,11,3,9,1,7,6,0]
const PRACTICE := 3
const LEARN := 12
const PRICE := 24000000

static func open(s) -> bool:
	return s.Weave.count(s)==36

static func init(s):
	if not open(s) or s.fleet.has("dials"): return
	var inputs := []
	for i in 6: inputs.append([0.,0.])
	s.fleet.dials = {"done":0,"inputs":inputs,"mode":-1,"trim":false,"armed":false,"lessons":0,"efficient":false}

static func count(s) -> int:
	return s.fleet.dials.done if s.fleet.has("dials") else 0

static func bay(s) -> int:
	return mini(5,count(s)/12)

static func active(s) -> bool:
	return s.fleet.has("dials") and s.fleet.dials.mode>=0

static func socket(n: int) -> int:
	return posmod(ORDER[((n%12+1)*[1,5,7][n/24]-1)%12]*(-1 if n/12%2 else 1),12)

static func carrier(a: float,b: float) -> float:
	return (24.*a+60.*b)/84.

static func input(mode: int,j: int) -> float:
	if mode!=2 and mode!=j: return 0.
	return SUN if not j else RING

static func gain(s,mode: int) -> float:
	return s.Rime.ratio(s)*carrier(input(mode,0),input(mode,1))

static func angles(s,i: int) -> Array:
	var d: Dictionary = s.fleet.dials
	var a: float = d.inputs[i][0]
	var b: float = d.inputs[i][1]
	if active(s) and i==bay(s):
		var delta: float = (s.Honey.travel(s)-s.fleet.hive.start)*s.Rime.ratio(s)
		a += delta*input(d.mode,0)
		b += delta*input(d.mode,1)
	return [a,b,carrier(a,b)]

static func fraction(s) -> float:
	if not active(s): return 0.
	var h: Dictionary = s.fleet.hive
	return clampf(inverse_lerp(h.start,h.stop,s.Honey.travel(s)),0.,1.)

static func distance(s,mode: int) -> float:
	if mode==2: return TRIM
	return approach(s,mode,count(s),angles(s,bay(s))[2])

static func approach(s,mode: int,n: int,start: float) -> float:
	var offset: float = socket(n)*TAU/12.+TRIM-start
	var arc := fposmod(offset*signf(gain(s,mode)),TAU)
	return TAU if arc<.000001 else arc

static func remaining(s,mode: int) -> float:
	if active(s): return (s.fleet.hive.stop-s.Honey.travel(s))*gain(s,mode)
	return distance(s,mode)*signf(gain(s,mode))

static func last_lift(s) -> bool:
	return active(s) and count(s)%12==11 and s.fleet.dials.trim

# A counterweight needs a seated star across the same diameter. Later
# dials permute the sockets, so the second star need not follow the first.
static func opposite(n: int) -> bool:
	if n<0 or n>=SIZE: return false
	var other := (socket(n)+6)%12
	for prior in range(n-n%12,n):
		if socket(prior)==other: return true
	return false

static func pair_lift(s) -> bool:
	return active(s) and s.fleet.dials.trim and opposite(count(s))

static func trained(s) -> bool:
	var n := count(s)
	return opposite(n) and s.fleet.dials.get("axes",{}).has(socket(n)%6)

static func balanced(s) -> bool:
	# Pre-training saves may already be partway through a twelfth lift.
	return pair_lift(s) and (trained(s) or s.fleet.dials.get("balanced",false))

static func balance(s) -> bool:
	if not pair_lift(s) or balanced(s): return false
	var d: Dictionary = s.fleet.dials
	if not d.has("axes"): d.axes = {}
	# Remember the first fitting so an older dial never gains a clasp
	# retroactively when a later dial teaches the same axis.
	d.axes[socket(d.done)%6] = d.done
	s.Honey.tune(s)
	return true

# Give players two whole stars to reach the inlet, including idle time.
static func inlet_ready(s) -> bool:
	return count(s)%12>=10

# Open a gravity-fed inlet. The water
# becomes available only when Rainworks reaches the matching terrace.
static func inlet_open(s,i: int) -> bool:
	return bool(s.fleet.get("dials",{}).get("inlets",0) & (1<<i))

static func divert(s) -> bool:
	if not inlet_ready(s) or inlet_open(s,bay(s)): return false
	var d: Dictionary = s.fleet.dials
	d.inlets = d.get("inlets",0) | (1<<bay(s))
	return true

static func lift_load(s) -> float:
	return 242.+16.*bay(s)

static func demand(s,mode: int) -> float:
	var load := 29.+3.*bay(s)
	if mode==2: load = lift_load(s)*(.4 if trained(s) or (last_lift(s) and s.fleet.dials.get("balanced",false)) else 1.)
	return absf(gain(s,mode))*load

static func load_at(s) -> float:
	return demand(s,s.fleet.dials.mode)

# Signed speeds in the same coordinates as angles(). The two clutch
# inputs continue to turn even when their outputs below are locked.
static func speeds(s) -> Vector3:
	if not active(s) or not s.couplings[4]: return Vector3.ZERO
	var mode: int = s.fleet.dials.mode
	var inlet: float = s.Honey.rpm(s)*s.Rime.ratio(s)
	var sun := inlet*input(mode,0)
	var ring := inlet*input(mode,1)
	return Vector3(sun,ring,carrier(sun,ring))

# Input torque, available torque, settled pointer rpm and gearbox index.
# Predict the gear that will actually engage, including a manual hold.
static func forecast(s,mode: int) -> Vector4:
	var extra: float = demand(s,mode)-s.Honey.work(s)
	var k: int = s.Honey.gear(s)
	if s.Honey.shifting(s) and s.couplings[4]: k = s.Honey.best_gear(s,extra)
	var v: Vector3 = s.Honey.forecast(s,k,extra)
	if not s.couplings[4]: return Vector4(v.x,0.,0.,k)
	return Vector4(v.x,v.y,v.z*gain(s,mode),k)

static func seconds(s,mode: int,rpm: float) -> float:
	return distance(s,mode)*60./(TAU*absf(rpm)) if rpm!=0. else INF

static func estimate(s,mode: int) -> float:
	return seconds(s,mode,forecast(s,mode).z)

# Only project within one dial. The next bay starts with different loads.
static func upcoming(s,mode: int) -> float:
	var n := count(s)
	if n>=SIZE or n%12==11: return INF
	var rpm := absf(forecast(s,mode).z)
	if not rpm: return INF
	return approach(s,mode,n+1,socket(n)*TAU/12.)*60./(TAU*rpm)

static func automatic(s) -> bool:
	return count(s)>=48 and s.fleet.dials.lessons>=LEARN

static func can_link(s) -> bool:
	return count(s)<SIZE and not automatic(s) and (count(s)>=12 or practice(s)>=PRACTICE)

static func practice(s) -> int:
	return s.fleet.get("dials",{}).get("practice",0)

static func engage(s,mode: int,linked := false) -> bool:
	if not open(s) or active(s) or count(s)>=SIZE or mode not in range(3) or s.Honey.pending(s): return false
	init(s)
	var d: Dictionary = s.fleet.dials
	if d.trim!=(mode==2): return false
	if linked and (d.trim or not can_link(s) or not is_finite(estimate(s,mode)) or not is_finite(estimate(s,2))): return false
	if not d.trim:
		if s.brass<PRICE: return false
		d.armed = linked or automatic(s)
		var eta := estimate(s,mode) if count(s)>=24 or count(s)<12 else INF
		d.efficient = is_finite(eta) and eta<=estimate(s,1-mode)
		s.brass -= PRICE
	var h: Dictionary = s.fleet.hive
	h.travel = s.Honey.travel(s)
	h.anchor = s.shafts[4]
	h.start = h.travel
	h.stop = h.start+distance(s,mode)/absf(gain(s,mode))
	d.mode = mode
	s.Honey.tune(s)
	return true

static func arm(s) -> bool:
	if not active(s) or count(s)<24 or s.fleet.dials.trim or s.fleet.dials.armed: return false
	s.fleet.dials.armed = true
	return true

# One selector per dial. It stores only a clutch choice, never power or money.
static func can_plan(s) -> bool:
	if not active(s) or count(s)<36 or count(s)>=SIZE or count(s)%12==11: return false
	return s.fleet.dials.trim or s.fleet.dials.armed

static func planned(s) -> int:
	return s.fleet.dials.get("next_drive",-1) if can_plan(s) else -1

static func plan(s,mode: int) -> bool:
	if not can_plan(s) or mode not in [-1,0,1] or mode==planned(s): return false
	if mode<0: s.fleet.dials.erase("next_drive")
	else: s.fleet.dials.next_drive = mode
	return true

static func finish(s):
	var h: Dictionary = s.fleet.hive
	var d: Dictionary = s.fleet.dials
	var queued := planned(s) if d.trim else -1
	var delta: float = (h.stop-h.start)*s.Rime.ratio(s)
	for j in 2: d.inputs[bay(s)][j] += delta*input(d.mode,j)
	h.travel = h.stop
	h.anchor = s.shafts[4]
	h.start = h.travel
	d.mode = -1
	d.trim = not d.trim
	if not d.trim:
		if d.efficient:
			if d.done<12: d.practice = mini(PRACTICE,practice(s)+1)
			elif d.done>=24: d.lessons = mini(LEARN,d.lessons+1)
		d.done += 1
		d.erase("next_drive")
		d.erase("balanced")
		# Ratios and funds can change between the gesture and the handoff.
		if queued in [0,1] and is_finite(estimate(s,queued)) and is_finite(estimate(s,2)):
			if engage(s,queued): return
	if d.armed:
		d.armed = false
		engage(s,2)
	else: s.Honey.tune(s)
