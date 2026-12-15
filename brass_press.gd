extends RefCounted
## A Scotch yoke turns the Brassworks arbor's motion into a press stroke.
## All dimensions are in the frame of the front wall.
const Batch = preload("res://batch.gd")
const UP := Vector3.UP
const BACK := Vector3.BACK
const CENTER := 1.21
const THROW := 0.18
const PIN := Vector3(0,-THROW,0.19)
const BED := 0.68
const DIE := 0.35

# Reuse both Gearmill castings. The post clears the wall behind the
# copper gear, and the output shoulder meets the back of the crank.
const SCALE_FACTOR := 0.72
const POST := 0.139
const CRANK_BACK := 0.128
const WALL := 0.815
const BASE := 0.30
var riser: Node3D
var cross: Node3D
var stem: MeshInstance3D
var frame: Node3D
var crank: Node3D
var ram: Node3D

func build(city, root: Node3D):
	var reach: float = (city.MILL_SEAT-city.MILL_POST)*SCALE_FACTOR
	var offset := POST+reach-CRANK_BACK
	frame = city.joint(root,BACK*(WALL+offset))
	frame.set_meta("press",BACK*offset-UP*BASE)
	var apex := UP*CENTER+BACK*(POST-offset)
	for i in 2:
		var mount: Node3D = city.joint(frame,apex)
		if i: mount.rotation.x = PI/2
		var rotor: Node3D = city.joint(mount,Vector3.ZERO)
		if i: cross = rotor
		else: riser = rotor
		var part := MeshInstance3D.new()
		part.mesh = city.mill_miters[i]
		part.material_override = city.metal
		part.scale = Vector3.ONE*city.MILL_BEVEL_SCALE*SCALE_FACTOR
		rotor.add_child(part)
	var neck: float = city.MILL_RISE*SCALE_FACTOR
	var length := CENTER-neck-BED
	stem = city.drum(riser,-UP*(neck+length/2),0.031,length,city.COPPER)
	city.drum(frame,apex-UP*(CENTER-BED+0.03),0.067,0.06,city.BRONZE)
	# The frame rests on the plinth. Its guides straddle the slot and
	# the anvil stops exactly at bottom dead center.
	city.box(frame,Vector3(0,0.44,0.165-offset/2),Vector3(0.834,0.28,0.33+offset),city.ROOF)
	city.box(frame,Vector3(0,0.60,0.19-offset/2),Vector3(0.848,0.04,0.38+offset),city.GOLD)
	city.box(frame,Vector3(0,BED-0.03,0.325),Vector3(0.418,0.06,0.15),city.BRONZE)
	for side in [-1,1]:
		var post := Vector3(side*0.35,0,0.325)
		city.box(frame,post+UP*1.07,Vector3(0.08,0.90,0.10),city.ROOF)
		for h in [0.67,1.51]:
			city.box(frame,post+UP*h,Vector3(0.116,0.068,0.13),city.GOLD)
		city.box(frame,Vector3(side*0.35,1.51,0.13-offset/2),Vector3(0.07,0.06,0.26+offset),city.BRONZE)
	crank = city.joint(frame,UP*CENTER)
	for band in [[0.15,0.308,0.044,city.GOLD],[0.181,0.288,0.018,city.DARK],
			[0.205,0.088,0.03,city.GOLD]]:
		city.drum(crank,BACK*band[0],band[1],band[2],band[3],-1,32).rotation.x = PI/2
	for i in 8:
		var a := TAU*i/8
		city.drum(crank,Vector3(sin(a)*0.258,cos(a)*0.258,0.198),0.017,0.016,city.GOLD,-1,8).rotation.x = PI/2
	city.drum(crank,PIN+BACK*0.103,0.048,0.206,city.GOLD).rotation.x = PI/2
	city.drum(crank,PIN+BACK*0.211,0.034,0.01,"54ebed").rotation.x = PI/2
	ram = city.joint(frame,BACK*0.325)
	for side in [-1,1]:
		city.box(ram,UP*side*0.074,Vector3(0.62,0.052,0.084),city.GOLD)
		city.box(ram,Vector3(side*0.276,0,0),Vector3(0.068,0.096,0.084),city.BRONZE)
	city.box(ram,-UP*0.1875,Vector3(0.095,0.175,0.084),city.BRONZE)
	city.box(ram,-UP*(DIE-0.0375),Vector3(0.33,0.075,0.122),city.GOLD)
	Batch.bake(crank)
	Batch.bake_upright(ram)
	Batch.bake_upright(frame)

func sample(angle: float, input: float):
	riser.rotation.y = fmod(input,TAU)
	cross.rotation.y = fmod(angle,TAU)
	crank.rotation.z = fmod(angle,TAU)
	ram.position.y = (crank.transform*PIN).y

# Only the downstroke ends on the bed. A hold, rewind, camera change or
# offline catch-up must never replay an impact.
static func strikes(before: float, after: float, delta: float) -> bool:
	return delta>0 and delta<=0.25 and floori(after/TAU)>floori(before/TAU)
