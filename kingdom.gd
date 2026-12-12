extends RefCounted

const NAMES = ["Gearmill", "Brassworks", "Skyport", "Great Bell"]
const COSTS = [12, 85, 440, 2200]
const YIELDS = [1, 5, 24, 80]
const PLOTS = [Vector3(-3.7,0,1.3), Vector3(3.6,0,1.6), Vector3(3.9,0,-2.6), Vector3(0,0,-1.4)]
const SAVE = "user://kingdom.cfg"
var brass := 0.0
var levels := [0, 0, 0, 0]
var rewinds := 0
var drive := false
var muted := false

func multiplier() -> float:
	return 1.0 + rewinds * 0.5

func wind_value() -> float:
	return (2 + levels[0] + levels[1]*2 + levels[2]*4) * multiplier() * (0.5 if drive else 1.0)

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
	return 6.0 + levels[0]*2.0 if levels[0] else 0.0

func yield_per_turn() -> float:
	var base := 0
	for i in levels.size():
		base += levels[i] * YIELDS[i]
	return base*multiplier()*TAU/FREE_SPEED

# Viscous workshop load in N m s/rad. More machines add bearings, while
# higher grades share some of the existing line shaft.
func drag() -> float:
	return (0.2 + 0.85*levels[1] + 1.48*levels[2] + 2.6*levels[3])/FREE_SPEED

func torque() -> float:
	return drag()*speed*ratio(drive)

func steady_speed(fast: bool) -> float:
	return stall_torque() / (stall_torque()/FREE_SPEED + drag()*ratio(fast)**2)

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

func wind():
	brass += wind_value()
	speed = minf(speed+2.9/(FLYWHEEL + ROTOR*ratio(drive)**2),FREE_SPEED*1.65)

func advance(seconds: float) -> float:
	# Solve J dw/dt = T_stall - (T_stall/w_free + b*r²) w analytically.
	# Integrating angle rather than sampling end speed also works offline.
	var r := ratio(drive)
	var steady := steady_speed(drive)
	var tau := (FLYWHEEL + ROTOR*r*r)/(stall_torque()/FREE_SPEED + drag()*r*r)
	var decay := exp(-seconds/tau)
	var turns := steady*seconds + (speed-steady)*tau*(1.0-decay)
	speed = steady + (speed-steady)*decay
	input_angle += turns
	output_angle += r*turns
	var made := yield_per_turn()*r*turns/TAU
	brass += made
	return made

func cost(i: int) -> int:
	return roundi(COSTS[i] * pow(1.85, levels[i]))

func available(i: int) -> bool:
	return (i == 0 or levels[i-1] > 0) and levels[i] < (1 if i == 3 else 5)

func buy(i: int) -> bool:
	if not available(i) or brass < cost(i):
		return false
	brass -= cost(i)
	levels[i] += 1
	return true

func rewind() -> void:
	if levels[3]:
		rewinds += 1
		brass = 0
		levels.fill(0)
		drive = false
		speed = 0.0
		input_angle = 0.0
		output_angle = 0.0

func save_game() -> Error:
	var cfg := ConfigFile.new()
	for key in ["brass","levels","rewinds","drive","muted","speed"]:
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
	for key in ["brass","levels","rewinds","drive","muted","speed"]:
		set(key,cfg.get_value("town",key,get(key)))
	var now := Time.get_unix_time_from_system()
	return advance(clampf(now - cfg.get_value("town","time",now),0,28800))
