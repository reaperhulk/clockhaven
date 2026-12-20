extends RefCounted
## Ideal rigid transmission. The motor is the only root. Each connection
## stores signed output radians per input radian. Positive tooth counts
## describe external meshes and worm starts describe screw travel.
const WINDING_TEETH := Vector2i(28,14)
const INPUT_RATIO := float(WINDING_TEETH.x)/WINDING_TEETH.y
const PAIRS = [Vector2i(18,18), Vector2i(24,12)]
const LOCAL = [Vector2i(16,24),Vector2i(24,16)]
const RACE_TEETH := 144
const PINION_TEETH := 18
const MOTOR := 0
const OUTPUT := 1
const BELT := 2
const RACE := 3
const CENTER := 4
const BRANCH := 5
const DRUM := 6
const IDLER := 7
const COLLAR := 8
const COLLAR_TEETH := 38
const SITES := 3
const ARBOR := COLLAR+2*SITES-1
const JACK := ARBOR+SITES
const MILL_PINION := JACK+1
const MILL_WHEEL := MILL_PINION+1
const PRESS := MILL_WHEEL+1
const ROOF := PRESS+1
const TOWER := ROOF+1
# A single splined extension of the Gearmill idler drives three races.
const TOWER_PAIRS := [Vector2i(15,44),Vector2i(15,44),Vector2i(12,60)]
const SOCKET := TOWER+3
const SOCKET_PIN := SOCKET+1
const CAPSTAN := SOCKET_PIN+1
const SOCKET_TEETH := Vector2i(32,12)
const WINCH_TEETH := 64
const DOCK_RADIAL := CAPSTAN+1
const DOCK_DRIVER := DOCK_RADIAL+1
const ZODIAC := DOCK_DRIVER+1
const INNER_DOCK := ZODIAC+1
const OUTER_DOCK := INNER_DOCK+1
const DOCK_PIN := 12
const DOCK_TEETH := Vector2i(52,72)
const DIAL_PAIR := Vector2i(DOCK_PIN,60)
const TIDE_CRANK := OUTER_DOCK+1
const TIDE_IDLER := TIDE_CRANK+1
const TIDE_END := TIDE_IDLER+1
const PADDLES := TIDE_END+1
const TIDE_PIN := PADDLES+1
const SOLAR_SPINDLE := TIDE_PIN+1
const SOLAR_PAIR := Vector2i(12,24)
const TIDE_PAIR := Vector2i(12,24)
const ROOF_TEETH := Vector2i(12,36)
const ROOF_RATIO := float(ROOF_TEETH.x)/ROOF_TEETH.y
const MITER_TEETH := 16
const MILL_TEETH := Vector2i(12,24)
const JACK_TEETH := Vector2i(16,24)

# Parents precede children. Opening a clutch cuts its whole subtree.
var parents := PackedInt32Array([-1])
var steps := PackedFloat64Array([1.0])
var speeds := PackedFloat64Array([1.0])
var engaged := [true]

# Keep angles unwrapped through compound meshes. One whole turn at
# the input need not produce a whole turn at the output.
static func mesh_phase(angle: float, phase: float, from: int, to: int) -> float:
	return angle+PI-(PI-(angle-phase)*from)/to

func connect_shaft(parent: int, step := 1.0) -> int:
	assert(parent>=0 and parent<steps.size() and step!=0 and is_finite(step))
	parents.append(parent)
	steps.append(step)
	speeds.append(speeds[parent]*step)
	engaged.append(true)
	return steps.size()-1

func mesh(parent: int, driver: int, driven: int) -> int:
	assert(driver>0 and driven>0)
	return connect_shaft(parent,-float(driver)/driven)

# External friction wheels share tangential speed at the running radii.
func roller(parent: int, driver: float, driven: float) -> int:
	assert(driver>0 and driven>0)
	return connect_shaft(parent,-driver/driven)

# At an internal contact the two radii point in the same direction.
func inner_roller(parent: int, tire: float, track: float) -> int:
	assert(tire>0 and track>tire)
	return connect_shaft(parent,tire/track)

func worm(parent: int, starts: int, teeth: int, handedness := 1) -> int:
	assert(starts>0 and teeth>0 and absi(handedness)==1)
	return connect_shaft(parent,handedness*float(starts)/teeth)

func clutch(node: int, closed: bool):
	assert(node>0)
	engaged[node] = closed
	for i in range(node,steps.size()):
		speeds[i] = speeds[parents[i]]*steps[i] if engaged[i] else 0.0

func reflected_load(node: int, load: float) -> float:
	return absf(speeds[node])*load

func reflected_drag(node: int, damping: float) -> float:
	return speeds[node]*speeds[node]*damping

func available(node: int, torque: float) -> float:
	return torque/absf(speeds[node]) if speeds[node]!=0 else 0.0

# Cache the small number of possible trains. Clutch offsets live on the
# game state so a shift or restoration never jumps an installed wheel.
static func build(fast: bool, slot: int):
	var chain = load("res://drive_train.gd").new()
	var primary: Vector2i = PAIRS[int(fast)]
	chain.mesh(MOTOR,primary.x,primary.y)
	chain.connect_shaft(OUTPUT) # Open belt with equal pulley radii.
	chain.mesh(BELT,PINION_TEETH,RACE_TEETH)
	chain.mesh(OUTPUT,18,40)
	chain.mesh(RACE,RACE_TEETH,PINION_TEETH)
	var secondary: Vector2i = LOCAL[maxi(0,slot-1)]
	chain.mesh(BRANCH,secondary.x,secondary.y)
	if not slot: chain.clutch(DRUM,false)
	for site in SITES:
		var teeth := idler_teeth(site)
		var bearing: int = chain.mesh(CENTER,40,teeth)
		chain.mesh(bearing,teeth,COLLAR_TEETH)
	# Inside each plinth the rim turns an 18-tooth takeoff. The hoist
	# and roof arbor share this shaft through independent clutches.
	for site in SITES: chain.mesh(COLLAR+2*site,COLLAR_TEETH,18)
	chain.mesh(ARBOR+2,JACK_TEETH.x,JACK_TEETH.y)
	chain.mesh(ARBOR,MITER_TEETH,MITER_TEETH) # 1:1 miter gears
	chain.mesh(MILL_PINION,MILL_TEETH.x,MILL_TEETH.y)
	chain.mesh(ARBOR+1,MITER_TEETH,MITER_TEETH) # cross shaft behind the press
	chain.mesh(DRUM,ROOF_TEETH.x,ROOF_TEETH.y)
	for pair in TOWER_PAIRS: chain.mesh(IDLER,pair.x,pair.y)
	assert(chain.steps.size()==SOCKET)
	chain.connect_shaft(DRUM,-1.0)
	chain.mesh(SOCKET,SOCKET_TEETH.x,SOCKET_TEETH.y)
	chain.mesh(SOCKET_PIN,SOCKET_TEETH.y,WINCH_TEETH)
	chain.mesh(DRUM,16,16)
	chain.mesh(DOCK_RADIAL,16,16)
	chain.mesh(DOCK_DRIVER,DIAL_PAIR.x,DIAL_PAIR.y)
	chain.mesh(DOCK_DRIVER,DOCK_PIN,DOCK_TEETH.x)
	chain.mesh(DOCK_DRIVER,DOCK_PIN,DOCK_TEETH.y)
	# Both banks have the same 24-tooth idlers and end wheels.
	# The paddle axle continues the tower reduction through the fork.
	chain.mesh(DRUM,TIDE_PAIR.x,TIDE_PAIR.y)
	chain.mesh(TIDE_CRANK,TIDE_PAIR.y,TIDE_PAIR.y)
	chain.mesh(TIDE_IDLER,TIDE_PAIR.y,TIDE_PAIR.y)
	chain.connect_shaft(TIDE_END)
	chain.mesh(PADDLES,TIDE_PAIR.y,TIDE_PAIR.x)
	chain.mesh(DRUM,SOLAR_PAIR.x,SOLAR_PAIR.y)
	return chain

static func idler_teeth(site: int) -> int:
	return 12 if site==2 else 15
