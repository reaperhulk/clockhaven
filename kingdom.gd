extends RefCounted

const NAMES = ["Gearmill", "Brassworks", "Skyport", "Great Bell"]
const COSTS = [12, 56, 300, 2000]
const YIELDS = [1, 5, 24, 80]
const PLOTS = [Vector3(-3.7,0,1.3), Vector3(3.6,0,1.6), Vector3(3.9,0,-2.6), Vector3(0,0,-1.4)]
const SAVE = "user://kingdom.cfg"
var brass := 0.0
var levels := [0, 0, 0, 0]
var rewinds := 0
var drive := false
var muted := false

const REGIONS = ["Clockhaven","Sunwheel","Starwatch","Tideforge","Cloudspire","Meridian"]
const PROJECTS = [
	["Terraces","Roof spires","Windmill"],["Lantern row","Observatory","Orrery"],
	["Floodgates","Lift towers","Tidal wheel","Power coupling"],
	["Sky docks","Mooring masts","Silk balloons","Trade fleet"],
	["Viaduct","Zodiac dial","Celestial rings","Eternal sun"]
]
const PROJECT_COSTS = [
	[210,430,800],[2300,3600,4800],
	[5200,7300,9400,12700],[5500,8100,11500,15500],
	[26000,44000,65000,92000]
]
var projects := [0,0,0,0,0]
var suns := 0

# A ratchet winds a finite spring. The governor releases it at a fixed
# rate, independent of the number or timing of mouse events.
const CAPACITY = 12.0
const BOOST = 0.14
var reserve := 0.0
var crank := 0.0
const LOCAL = [Vector2i(16,24),Vector2i(24,16)]
var couplings := [0,0,0,0,0]
var shafts := [0.0,0.0,0.0,0.0,0.0]

static func gearing(slot: int) -> float:
	if not slot: return 0.0
	var teeth: Vector2i = LOCAL[slot-1]
	return float(teeth.x)/teeth.y

func local_ratio(id: int) -> float:
	return gearing(couplings[id-4]) if id >= 4 else 1.0

func hoist_speed(region: int, slot: int) -> float:
	var id := region+3
	var g := gearing(slot)
	var load_factor: float = LIFTS[region-1][projects[region-1]][1]
	var load := drag()+load_factor*g*g
	if jobs.has(id): load -= jobs[id].drag*local_ratio(id)**2
	var r := ratio(drive)
	return g*r*motor_torque()/(stall_torque()/FREE_SPEED+load*r*r)

func uncouple(region: int) -> bool:
	if not jobs.has(region+3) or not couplings[region-1]: return false
	couplings[region-1] = 0
	return true

func fit(region: int, slot: int) -> bool:
	if region < 1 or not region_open(region) or slot not in [1,2] or complete(region):
		return false
	couplings[region-1] = slot
	return true

func starting() -> bool:
	return not levels[0] and not jobs.has(0)

func motor_torque() -> float:
	return stall_torque()*(1.0+BOOST if reserve > 0 else 1.0)


func complete(region: int) -> bool:
	return projects[region-1] == PROJECTS[region-1].size()

func permanent() -> float:
	return 1.0 + rewinds*0.5 + suns*1.5

func region_open(region: int) -> bool:
	match region:
		0: return true
		1: return (levels[0] >= 3 and levels[1] > 0) or levels[2] > 0 or projects[0]>0
		2: return levels[2] > 0 or projects[1]>0
		3,4: return levels[3] > 0
		5: return complete(3) and complete(4)
	return false

func requirement(i: int) -> String:
	if levels[i]:
		return ""
	match i:
		1:
			if levels[0] < 2: return "Gearmill Lv. 2"
		2:
			if projects[0] < 3: return "Sunwheel windmill"
			if levels[1] < 2: return "Brassworks Lv. 2"
		3:
			if projects[1] < 3: return "Starwatch orrery"
			if levels[2] < 3: return "Skyport Lv. 3"
	return ""

func next_goal() -> String:
	if not levels[0]: return "Wind for your first Gearmill"
	if levels[0] < 2: return "Upgrade the Gearmill to Lv. 2"
	if not levels[1]: return "Build the Brassworks"
	if not region_open(1): return "Gearmill Lv. 3 opens Sunwheel"
	if projects[0] < 3: return "Sunwheel  •  "+PROJECTS[0][projects[0]]
	if levels[1] < 2: return "Upgrade the Brassworks to Lv. 2"
	if not levels[2]: return "Skyport opens Starwatch"
	if projects[1] < 3: return "Starwatch  •  "+PROJECTS[1][projects[1]]
	if levels[2] < 3: return "Skyport Lv. 3 opens sky lanes"
	if not levels[3]: return "Restore the Great Bell"
	if not complete(3) and not complete(4): return "Explore Tideforge or Cloudspire"
	for i in range(3,6):
		if not complete(i): return REGIONS[i]+"  •  "+PROJECTS[i-1][projects[i-1]]
	return "Eternal sun lit   •   Rewind for +2 permanent"

# Workshop IDs 0–3, then one independent hoist per district.
# Each hoist adds viscous load until its drum has turned the required angle.
var jobs := {}
const WORK = [[10,1.1],[13,3.2],[16,4.8],[24,7.2]]
const LIFTS = [
	[[12,2.0],[14,3.0],[17,4.5]],[[14,2.0],[17,4.0],[19,6.0]],
	[[14,4.0],[17,6.0],[20,7.0],[22,8.0]],[[17,1.0],[18,2.0],[20,2.0],[24,3.0]],
	[[22,5.0],[24,6.0],[28,7.0],[32,9.0]]
]

func engage(id: int, spec: Array):
	jobs[id] = {"left":float(spec[0]),"angle":float(spec[0]),"drag":float(spec[1])}

func progress(id: int) -> float:
	if not jobs.has(id): return 1.0
	return 1.0-jobs[id].left/jobs[id].angle

func job_name(id: int) -> String:
	return NAMES[id] if id < 4 else PROJECTS[id-4][projects[id-4]]

func invest(region: int, step: int, slot := 1) -> bool:
	if region < 1 or not region_open(region) or jobs.has(region+3) or complete(region):
		return false
	var index := region-1
	if step != projects[index]: return false
	var price: int = PROJECT_COSTS[index][step]
	if brass < price or not fit(region,slot): return false
	brass -= price
	engage(region+3,LIFTS[index][step])
	return true

func multiplier() -> float:
	var guilds: float = (1.0+projects[2]*0.12)*(1.0+projects[3]*0.35)*(1.0+projects[4]*0.5)
	return permanent()*(1.0 + 0.15*(projects[0]+projects[1]))*guilds

func wind_value() -> float:
	return 2.0*permanent() if starting() else 0.0

# The 28-tooth winding wheel turns a 14-tooth input pinion. The compound
# shaft carries one of two same-center-distance pairs to the output.
const PAIRS = [Vector2i(18,18), Vector2i(24,12)]
const FREE_SPEED = 2.4 # input rad/s
const FLYWHEEL = 2.8 # kg m²
const ROTOR = 0.27
var speed := 0.0
var input_angle := 0.0
var output_angle := 0.0

static func ratio(fast: bool) -> float:
	var pair: Vector2i = PAIRS[int(fast)]
	return float(pair.x)/pair.y

func stall_torque() -> float:
	# The first purchase engages a starter spring until the mill takes over.
	if not levels[0]: return 7.0 if jobs.has(0) else 0.0
	return 6.0 + levels[0]*2.0 + projects[2]*3.0

func yield_per_turn() -> float:
	var base := 0
	for i in levels.size():
		base += levels[i] * YIELDS[i]
	return base*multiplier()*TAU/FREE_SPEED

# Viscous workshop load in N m s/rad. More machines add bearings, while
# higher grades share some of the existing line shaft.
func drag() -> float:
	var extra := 0.0
	for id in jobs: extra += jobs[id].drag*local_ratio(id)**2
	return extra + (0.2 + 0.85*levels[1] + 1.48*levels[2] + 2.6*levels[3])/FREE_SPEED

func torque() -> float:
	return drag()*speed*ratio(drive)

func steady_speed(fast: bool) -> float:
	return motor_torque() / (stall_torque()/FREE_SPEED + drag()*ratio(fast)**2)

func forecast(fast: bool) -> float:
	return yield_per_turn()*steady_speed(fast)*ratio(fast)/TAU

func gain(i: int) -> float:
	var before := forecast(drive)
	levels[i] += 1
	var result := forecast(drive)-before
	levels[i] -= 1
	return result

func rate() -> float:
	return yield_per_turn()*speed*ratio(drive)/TAU

func shift(fast: bool):
	if fast == drive:
		return
	# Inelastic clutch engagement conserves generalized angular momentum.
	var old := ratio(drive)
	var next := ratio(fast)
	speed *= (FLYWHEEL + ROTOR*old*next)/(FLYWHEEL + ROTOR*next*next)
	drive = fast

func wind() -> bool:
	if starting():
		if brass >= cost(0): return false
		brass = minf(cost(0),brass+wind_value())
		input_angle += TAU/3
		output_angle += TAU/3*ratio(drive)
	else:
		if reserve > CAPACITY-2.0: return false
		reserve = minf(CAPACITY,reserve+2.0)
	crank += TAU/6
	return true

static func integrated_angle(t: float, initial: float, steady: float, tau: float) -> float:
	return steady*t + (initial-steady)*tau*(1.0-exp(-t/tau))

func advance(seconds: float) -> float:
	# Solve J dw/dt = T_stall - (T_stall/w_free + b*r²) w between
	# completions. Split at the exact shaft angle even for offline earnings.
	var made := 0.0
	var r := ratio(drive)
	while seconds > 0:
		var steady := steady_speed(drive)
		var tau := (FLYWHEEL + ROTOR*r*r)/(stall_torque()/FREE_SPEED + drag()*r*r)
		var limit := INF
		for id in jobs:
			var g := local_ratio(id)
			if g>0: limit = minf(limit,jobs[id].left/g)
		var dt := minf(seconds,reserve) if reserve>0 else seconds
		var angle := integrated_angle(dt,speed,steady,tau)*r
		if angle >= limit:
			var lo := 0.0
			for i in 48:
				var mid := (dt+lo)*0.5
				if integrated_angle(mid,speed,steady,tau)*r < limit: lo = mid
				else: dt = mid
			angle = limit
		made += yield_per_turn()*angle/TAU
		speed = steady + (speed-steady)*exp(-dt/tau)
		input_angle += angle/r
		output_angle += angle
		for i in couplings.size():
			if couplings[i]: shafts[i] += angle*gearing(couplings[i])
		seconds -= dt
		reserve = maxf(0.0,reserve-dt)
		for id in jobs.keys():
			jobs[id].left -= angle*local_ratio(id)
			if jobs[id].left <= 0.00000001:
				if id < 4: levels[id] += 1
				else: projects[id-4] += 1
				jobs.erase(id)
	brass += made
	return made

func cost(i: int) -> int:
	return roundi(COSTS[i] * pow(1.85, levels[i]))

func available(i: int) -> bool:
	return not jobs.has(i) and requirement(i).is_empty() and levels[i] < (1 if i == 3 else 5)

func buy(i: int) -> bool:
	if not available(i) or brass < cost(i):
		return false
	brass -= cost(i)
	engage(i,WORK[i])
	return true

func rewind() -> void:
	if levels[3]:
		rewinds += 1
		if complete(5): suns += 1
		jobs.clear()
		couplings.fill(0)
		shafts.fill(0.0)
		crank = 0
		reserve = 0
		brass = 0
		levels.fill(0)
		projects.fill(0)
		drive = false
		speed = 0.0
		input_angle = 0.0
		output_angle = 0.0

func save_game() -> Error:
	var cfg := ConfigFile.new()
	for key in ["brass","levels","rewinds","drive","muted","speed","projects","jobs","suns","reserve","couplings","shafts","crank","input_angle","output_angle"]:
		cfg.set_value("town",key,get(key))
	cfg.set_value("town","time",Time.get_unix_time_from_system())
	var err := cfg.save(SAVE + ".tmp")
	if err != OK:
		return err
	return DirAccess.rename_absolute(SAVE + ".tmp", SAVE)

func restore() -> float:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) != OK:
		return 0
	for key in ["brass","levels","rewinds","drive","muted","speed","projects","jobs","suns","reserve","couplings","shafts","crank","input_angle","output_angle"]:
		set(key,cfg.get_value("town",key,get(key)))
	if not cfg.has_section_key("town","projects"):
		# Preserve districts already restored by pre-0.4 saves.
		projects = [3 if levels[0]>=3 or levels[2] else 0,3 if levels[1]>=3 or levels[3] else 0]
	while projects.size() < 5: projects.append(0)
	if not cfg.has_section_key("town","couplings"):
		for i in projects.size():
			if projects[i] or jobs.has(i+4): couplings[i] = 1
	var now := Time.get_unix_time_from_system()
	return advance(clampf(now - cfg.get_value("town","time",now),0,28800))
