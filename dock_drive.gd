extends RefCounted
## A radial takeoff beneath each dock. The bridge's drum is the local
## input, so a hand stroke and a motor stroke use the same shaft angles.
const State = preload("res://kingdom.gd")
const Train = State.Train
const Metal = preload("res://metalwork.gd")
const Batch = preload("res://batch.gd")
const UP = Vector3.UP
const PIN := Train.DOCK_PIN
const OUTER_PITCH := 2.63
const INNER := Train.DOCK_TEETH.x
const OUTER := Train.DOCK_TEETH.y
const OUTER_UNIT := OUTER_PITCH/OUTER
const OUTER_AXIS := OUTER_UNIT*(OUTER+PIN)
const QUAY_KEYS := 6
const QUAY_FACE := 0.335
const QUAY_ARM := 2.435
const OUTER_Y := -0.48
const FACE := 0.14
const DROP := 0.425
const DIRECTIONS := [-PI/8,PI/8,-PI/8,PI/8,3*PI/8]

var rim: Node3D
var pinion: Node3D
var rod: Node3D
var teeth: int
var pitch: float

func build(map, dock: Node3D, region: int):
	var c = map.city
	var inner := region<=2
	teeth = INNER if inner else OUTER
	pitch = 2.08 if inner else OUTER_PITCH
	var unit := pitch/teeth
	var distance := (teeth+PIN)*unit
	var angle: float = DIRECTIONS[region-1]
	var height := -0.29 if inner else OUTER_Y
	# Equal bevel pairs at the center and beneath the outboard journal.
	# Use the same tooth counts for shaft speeds and machined surfaces.
	var driven := Train.INNER_DOCK if inner else Train.OUTER_DOCK
	rim = map.spin(dock,UP*height,UP,State.drum_step(driven))
	c.mount_race(rim,"inner" if inner else "outer",unit,cast_rim.bind(c))
	# A thrust lip carries the narrow land below the roots. Its edge
	# stops short of the pinion tip even with polygonal bore facets.
	if region==4: tow_carrier(c)
	var seat := Metal.new(true)
	var bore := pitch-3.65*unit
	var base := 1.86 if inner else 1.78
	seat.ring(base,bore+0.01,height-FACE/2-0.0225,0.045,c.EDGE,teeth)
	seat.ring(base,bore-0.015,height,FACE,c.INK,teeth,Metal.SEATED)
	seat.attach(dock,c.metal)
	var axis: Vector3 = c.ring_point(angle,distance,height)
	var phase: float = c.mesh_phase(angle,0,teeth,PIN)
	pinion = c.gear(dock,axis,unit*PIN,PIN,false,State.drum_step(Train.DOCK_DRIVER),phase,c.COPPER,true)
	c.gears.back().append(region-1)

	# Turn the radial shaft inside a stationary pair of bearing housings.
	var root = c.group(dock,UP*(height-DROP))
	root.rotation.y = angle
	var reach := 1.91 if inner else 1.65
	var length := distance-reach
	var center := Vector3.BACK*distance
	c.drum(root,center,0.19,0.27,c.BRONZE,-1,12)
	c.drum(root,center+UP*0.1555,0.135,0.041,c.GOLD,-1,12)
	c.drum(root,center-UP*0.15,0.13,0.03,c.GOLD,-1,12)
	c.drum(root,Vector3.BACK*(reach-0.17),0.162,0.4,c.BRONZE,-1,12).rotation.x = PI/2
	rod = map.spin(root,Vector3.BACK*reach,Vector3.BACK,State.drum_step(Train.DOCK_RADIAL))
	c.drum(rod,Vector3.BACK*length/2,0.069,length,c.DARK,-1,10).rotation.x = PI/2
	for z in [0.095,length-0.255]:
		c.drum(rod,Vector3.BACK*z,0.102,0.064,c.GOLD,-1,10).rotation.x = PI/2
	c.box(rod,Vector3(0,0.07,(length-0.16)/2),Vector3(0.028,0.016,length-0.414),c.GOLD)
	Batch.bake(rod)

func cast_rim(detail: int, c) -> ArrayMesh:
	var unit := pitch/teeth
	var ring := Metal.new(true)
	ring.rim(pitch,teeth,FACE,c.BRASS,true,detail)
	ring.bar(0,pitch-3.5*unit,pitch-2.6*unit,0.14,FACE/2+0.004,0.008,Color("62fafa"))
	return ring.bake()

# The thrust race below the gear carries the whole assembly. Stand
# the lower keys on the narrow land between the bore and tooth roots.
# The outside of the rotating shoulder runs under the fixed handrail.
func tow_carrier(c):
	var m := Metal.new(true)
	var lift := -OUTER_Y
	var base := OUTER_Y+FACE/2
	for i in 24:
		var a := TAU*(i+0.5)/24
		m.bar(a,2.51,2.53,0.136,lift+(base-0.285)/2,-0.285-base,c.BRASS)
	m.ring(2.365,2.625,lift-0.265,0.04,c.EDGE,72)
	for i in 24:
		var a := TAU*(i+0.5)/24
		m.bar(a,2.39,2.49,0.102,lift+0.0175,0.525,c.COPPER)
		m.bar(a,2.49,2.504,0.046,lift+0.0175,0.435,Color("62fafa") if i%8==0 else c.EDGE)
	# Inlay the face itself. The fleet rail seats flush against this
	# surface later, so a raised handle would foul the rail.
	for i in 72:
		var tint: Color = Color("62fafa") if (i+1)%(72/QUAY_KEYS)<2 else c.BRASS
		m.strip(m.radial(TAU*i/72,2.5),m.radial(TAU*(i+1)/72,2.5),
			2.37,lift+QUAY_FACE-0.0275,0.055,tint)
	m.attach(rim,c.metal).name = "TowCarrier"
