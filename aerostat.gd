extends RefCounted
## Three docks ride the carrier of a simple planetary transmission.
## Keep both input angles at each shift. No output is time-driven.
const SUN := 24
const PLANET := 18
const RING := SUN+2*PLANET
const LOW := float(SUN)/(SUN+RING)
const HIGH := float(RING)/(SUN+RING)
const STAGES := ["Gondola","Rigging","Envelope","Beacon"]
const TURNS := [2.,3.,4.,5.]
const WEIGHT := [9.,16.,23.,30.]
const SUPPORT := [0.,0.,.5,.6]
const TIED := .70
const PRICE := [350000,550000,800000,1100000]
const LIFT := .8
const TRADE := .12

static func open(s) -> bool:
	return s.silk.size()==12 and s.Silk.count(s)==12

static func high(s) -> bool:
	return s.fleet.get("high",false)

static func ratio(s) -> float:
	return HIGH if high(s) else LOW

static func angles(s) -> Array:
	var sun: float = s.fleet.get("sun",0.)
	var ring: float = s.fleet.get("ring",0.)
	if open(s):
		var delta: float = s.shafts[4]-s.fleet.get("anchor",s.silk.back().finish)
		if high(s): ring += delta
		else: sun += delta
	return [sun,ring,sun*LOW+ring*HIGH]

# Use double precision for work thresholds even after hours offline.
static func travel(s) -> float:
	var f: Dictionary = s.fleet
	return f.get("sun",0.)*LOW+f.get("ring",0.)*HIGH+(s.shafts[4]-f.anchor)*ratio(s)

static func init(s):
	if not s.fleet:
		s.fleet = {"sun":0.,"ring":0.,"high":false,"anchor":s.silk.back().finish,
			"stays":[-1,-1,-1],"docks":[[],[],[]],"roles":[-1,-1,-1]}

static func automatic(s) -> bool:
	return s.fleet.get("auto",false)

# A stay keeps the last successfully tied stage after landing. That
# gives each dock a persistent lesson without migrating existing saves.
static func trained(s,i: int) -> bool:
	return i in range(3) and s.fleet.get("stays",[]).size()==3 and s.fleet.stays[i]>=0

static func crew(s,i: int) -> bool:
	return automatic(s) and trained(s,i)

static func set_input(s,fast: bool):
	if high(s)==fast: return
	var f: Dictionary = s.fleet
	f["ring" if high(s) else "sun"] += s.shafts[4]-f.anchor
	f.anchor = s.shafts[4]
	f.high = fast

static func auto_unlocked(s) -> bool:
	return total(s)>=3 or trained(s,0) or trained(s,1) or trained(s,2)

static func shift(s,mode: int) -> bool:
	if not open(s) or mode not in range(3) or (mode==2 and not auto_unlocked(s)): return false
	if mode==(2 if automatic(s) else int(high(s))): return false
	init(s)
	s.fleet.auto = mode==2
	if mode!=2: set_input(s,mode==1)
	else:
		# Attach at the current extension before reassessing the drive.
		for i in 3:
			if trained(s,i) and can_tie(s,i): seat(s,i,count(s,i))
	s.North.govern(s)
	return true

static func forecast(s,fast: bool,relief := 0.) -> Vector3:
	var speed := HIGH if fast else LOW
	var load: float = (weight(s)-relief)*speed+s.Skyway.load_at(s)+s.Rose.load_at(s)+s.Water.load_at(s)+s.Honey.load_at(s)+(s.Rounds.LOAD if s.round_stop>0 else 0.)
	var best: Vector2 = s.North.forecast(s,s.couplings[4],load)
	if s.governor:
		for gear in [1,2]:
			var other: Vector2 = s.North.forecast(s,gear,load)
			if other.y>best.y: best = other
	return Vector3(load,best.x,best.y*speed)

static func govern(s):
	if not automatic(s) or not s.couplings[4]: return
	var slow := forecast(s,false)
	var fast := forecast(s,true)
	set_input(s,fast.z>slow.z)

static func count(s, i: int) -> int:
	if not s.fleet: return 0
	var line: Array = s.fleet.docks[i]
	return line.size()-int(not line.is_empty() and line.back()>travel(s)+1e-8)

static func total(s,role := -1) -> int:
	if not s.fleet: return 0
	var done := 0
	for i in 3:
		if role<0 or s.fleet.roles[i]==role: done += count(s,i)
	return done

static func active(s,i: int) -> bool:
	return s.fleet and count(s,i)<s.fleet.docks[i].size()

static func fraction(s,i: int) -> float:
	if not active(s,i): return 0.
	return 1.-(s.fleet.docks[i].back()-travel(s))/(TAU*TURNS[count(s,i)])

static func limit(s) -> float:
	var stop := INF
	for i in 3:
		if active(s,i): stop = minf(stop,s.fleet.docks[i].back())
	if not is_finite(stop): return INF
	return s.shafts[4]+(stop-travel(s))/ratio(s)

# The rigging and inflated envelope each take part of the load.
# A spring tie increases total support to 70% and trains the crew.
static func tension(stage: int,tied: bool) -> float:
	return WEIGHT[stage]*(1.-(TIED if tied else SUPPORT[stage]))

static func weight(s) -> float:
	var sum := 0.
	if s.fleet:
		for i in 3:
			if active(s,i): sum += tension(count(s,i),not can_tie(s,i))
	return sum

static func load_at(s) -> float:
	return weight(s)*ratio(s)

# One paid reservation per working Auto dock. Threading a loose
# spring trains this crew now. Only the queued role waits for landing.
static func queued(s,i: int) -> int:
	return s.fleet.get("next_parts",{}).get(i,-1)

static func beacons_ordered(s) -> bool:
	if not s.fleet.has("docks"): return false
	for i in 3:
		if s.fleet.docks[i].size()+int(queued(s,i)>=0)<4: return false
	return true

static func can_stage(s,i: int) -> bool:
	return i in range(3) and automatic(s) and active(s,i) and count(s,i)<3 and queued(s,i)<0

static func stage_next(s,i: int,role: int,stage: int) -> bool:
	if role not in [0,1] or not can_stage(s,i) or stage!=count(s,i): return false
	if s.brass<PRICE[stage+1]: return false
	if can_tie(s,i) and not tie(s,i,stage): return false
	if not s.fleet.has("next_parts"): s.fleet.next_parts = {}
	s.fleet.next_parts[i] = role
	s.brass -= PRICE[stage+1]
	return true

static func unstage(s,i: int) -> bool:
	if queued(s,i)<0 or not active(s,i): return false
	s.brass += PRICE[count(s,i)+1]
	s.fleet.next_parts.erase(i)
	if not s.fleet.next_parts: s.fleet.erase("next_parts")
	return true

static func handoff(s):
	if not s.fleet.has("next_parts"): return
	for i in s.fleet.next_parts.keys():
		if active(s,i): continue
		var stage := count(s,i)
		if stage==3 and -1 not in s.fleet.roles and not s.fleet.has("lead_beacon"): s.fleet.lead_beacon = i
		s.fleet.roles[i] = s.fleet.next_parts[i]
		s.fleet.next_parts.erase(i)
		s.fleet.docks[i].append(travel(s)+TAU*TURNS[stage])
		seat(s,i,stage)
	if not s.fleet.next_parts: s.fleet.erase("next_parts")

# A thread routed through the dock and back to its planet attaches
# before the governor evaluates the new load. Reject stale drags.
static func fit(s,i: int,role: int,tied_stage := -1) -> bool:
	if i not in range(3) or role not in [0,1] or not open(s) or active(s,i): return false
	var stage := count(s,i)
	if tied_stage != -1 and (stage==4 or stage!=tied_stage): return false
	if stage==4:
		if s.fleet.roles[i]==role: return false
	else:
		if s.brass<PRICE[stage]: return false
		init(s)
		s.fleet.docks[i].append(travel(s)+TAU*TURNS[stage])
		s.brass -= PRICE[stage]
		if tied_stage>=0 or crew(s,i): seat(s,i,stage)
	s.fleet.roles[i] = role
	s.North.govern(s)
	return true

# A silk stay ties the lift to its sprung counterweight. Once seated
# the remaining load is 30% of the original until the docking stop.
# Compare equal amounts of motor time, including the effect of each
# landing on speed and subsequent production. Gross brass excludes
# the shared fitting price. Re-selecting a finished role is the baseline.
static func role_outlook(s,i: int,tied := false) -> Array:
	var results := []
	for role in 2:
		var trial = s.simulation_copy()
		var stage := count(trial,i)
		if active(trial,i):
			if not stage_next(trial,i,role,stage): return []
		elif stage<4 or trial.fleet.roles[i]!=role:
			if not fit(trial,i,role,stage if tied else -1): return []
		var made: float = trial.advance(60.)
		results.append({"brass":made,"motor":trial.stall_torque(),"parts":count(trial,i)})
	return results

static func can_tie(s,i: int) -> bool:
	return i in range(3) and active(s,i) and s.fleet.stays[i]!=count(s,i)

static func tie(s,i: int,stage: int) -> bool:
	return tie_all(s,{i:stage})

static func valid_run(s,run: Dictionary) -> bool:
	if not run: return false
	for i in run:
		if not can_tie(s,i) or count(s,i)!=run[i]: return false
	return true

# Preview both drives with the proposed springs. Keep the running
# transmission untouched until every loose end is on the right dock.
static func preview(s,run: Dictionary) -> Vector3:
	if not valid_run(s,run): return Vector3.ZERO
	var relief := 0.
	for i in run: relief += (TIED-SUPPORT[run[i]])*WEIGHT[run[i]]
	var next := forecast(s,high(s),relief)
	if automatic(s):
		var other := forecast(s,not high(s),relief)
		if other.z>next.z or (other.z==next.z and high(s)): return other
	return next

# Seconds until each currently ordered part lands, including changes in
# torque and clutch selection as the other ships finish. Idle docks use 0.
static func arrivals(s,run: Dictionary = {},dock := -1,role := -1,tied := false) -> Vector3:
	var trial = s.simulation_copy()
	if dock>=0:
		if active(trial,dock):
			if not stage_next(trial,dock,role,count(trial,dock)): return Vector3.INF
		elif not fit(trial,dock,role,count(trial,dock) if tied else -1): return Vector3.INF
	if run and not tie_all(trial,run): return Vector3.INF
	var times := Vector3.ZERO
	for i in 3:
		if active(trial,i): times[i] = INF
	var elapsed := 0.
	for event in 6:
		if times.is_finite(): break
		var dt: float = trial.advance_to_dock()
		if not is_finite(dt): break
		elapsed += dt
		for i in 3:
			if is_inf(times[i]) and not active(trial,i): times[i] = elapsed
	return times

static func tie_all(s,run: Dictionary) -> bool:
	if not valid_run(s,run): return false
	for i in run: seat(s,i,run[i])
	s.North.govern(s)
	return true

static func seat(s,i: int,stage: int):
	if not s.fleet.has("tie_start"): s.fleet.tie_start = [0.,0.,0.]
	s.fleet.stays[i] = stage
	s.fleet.tie_start[i] = fraction(s,i)
