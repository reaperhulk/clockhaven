extends RefCounted
## The local Y axis points out of the clock. Positive Z is six o'clock.
const Train = preload("res://drive_train.gd")
const Metal = preload("res://metalwork.gd")
const GOLD := Color("ffda7b")
const BLUE := Color("0d283e")
# The inner bezel surrounds both gear planes. Its crest is just
# above the hour wheel hub and stays below the sweep of the hands.
const LIP_TOP := 0.244
const LIP_BASE := 0.08
const BACK_LIMIT := 0.05
const FRONT_LIMIT := 0.006
const EPOCH := TAU*(10.0+10.0/60.0)
var wheels := []
var parts: Array[MeshInstance3D] = []
var variants := []
var compact := false
var front_only := false
var radii := PackedFloat64Array()
var minute: Node3D
var hour: Node3D
var dial: Node3D

# The local input is the accumulated Starwatch drum angle, including
# hand work and clutch history. Two planes share one countershaft.
const DISTANCE := 0.34
const SPINDLE := 0.009
const SLEEVE := 0.011
const BACK := 0.132
const FRONT := 0.195
const THICKNESS := 0.024
const BACK_PAIR := Vector2i(12,36)
const FRONT_PAIR := Vector2i(12,48)
var train := Train.new()
var drivers := PackedInt32Array()
var offsets := PackedFloat64Array()

func wheel(city, axis: Vector3, teeth: int, mate: int, tint: Color, driver: int, phase: float):
	var radius := DISTANCE*teeth/(teeth+mate)
	var rotor: Node3D = city.joint(dial,axis)
	var part := MeshInstance3D.new()
	var meshes: Array = city.dial_castings(radius,teeth,THICKNESS,tint)
	variants.append(meshes)
	radii.append(radius)
	parts.append(part)
	part.mesh = meshes[0]
	part.material_override = city.metal
	rotor.add_child(part)
	wheels.append(rotor)
	drivers.append(driver)
	offsets.append(phase)

func build(city, face: Node3D):
	dial = face
	var minutes := train.mesh(Train.MOTOR,12,36)
	wheel(city,Vector3.UP*BACK,BACK_PAIR.x,BACK_PAIR.y,city.STEEL,minutes,0)
	for j in 3:
		var a := j*TAU/3
		var axis: Vector3 = city.ring_point(a,DISTANCE,BACK)
		var follower := train.mesh(minutes,BACK_PAIR.x,BACK_PAIR.y)
		var phase: float = city.mesh_phase(a,0.0,BACK_PAIR.x,BACK_PAIR.y)
		wheel(city,axis,BACK_PAIR.y,BACK_PAIR.x,city.STEEL if j==0 else city.COPPER,follower,phase)
		var height := FRONT if j==0 else BACK
		city.drum(dial,axis.slide(Vector3.UP)+Vector3.UP*(height+0.13)/2,0.019,height-0.05,city.BRONZE,-1,12)
		var boss := axis.slide(Vector3.UP)+Vector3.UP*(height+0.04)
		city.drum(dial,boss,0.017 if j==0 else 0.028,0.012,city.INK,-1,12)
	# Key the small pinion onto the six o'clock countershaft. Its
	# follower is the hollow hour wheel around the minute arbor.
	var compound := train.connect_shaft(drivers[1])
	wheel(city,Vector3(0,FRONT,DISTANCE),FRONT_PAIR.x,FRONT_PAIR.y,city.BRASS,compound,offsets[1])
	var hours := train.mesh(compound,FRONT_PAIR.x,FRONT_PAIR.y)
	wheel(city,Vector3.UP*FRONT,FRONT_PAIR.y,FRONT_PAIR.x,city.BRASS,hours,
		city.mesh_phase(PI,offsets[1],FRONT_PAIR.x,FRONT_PAIR.y))
	hour = pointer(city,0.30,0.63,0.082,BLUE,SLEEVE)
	minute = pointer(city,0.39,0.92,0.054,Color("116975"),SPINDLE)
	var arbor := Metal.new()
	arbor.ring(0,SPINDLE,0.268,0.356,city.BRASS,16)
	arbor.ring(SLEEVE,0.046,0.25,0.124,city.BRASS,16)
	arbor.ring(SPINDLE,0.046,0.39,0.05,city.BRASS,16)
	arbor.ring(0,0.115,0.46,0.036,GOLD,24)
	arbor.ring(0,0.087,0.483,0.018,BLUE,24)
	arbor.ring(0,0.064,0.504,0.032,Color("c13d23"),12)
	arbor.attach(dial,city.metal)
	detail(city.pixel_scale,city.force_fine,city.SMALL_RADIUS)

# Chamfered lance with a flush enamel centre and a short counterweight.
func pointer(city, height: float, length: float, width: float, enamel: Color, bore: float) -> Node3D:
	var hand: Node3D = city.group(dial,Vector3.UP*height)
	hand.set_meta("joint",true)
	var m := Metal.new()
	var base := [Vector3(0,0,-0.19),Vector3(width,0,length*0.37),
		Vector3(0,0,length),Vector3(-width,0,length*0.37)]
	var low := Vector3.DOWN*0.018
	var high := Vector3.UP*0.012
	var face := Vector3.UP*0.022
	# The minute shaft runs through the hollow hour hand. Stop the
	# blade and counterweight inside the boss, clear of the through bore.
	for half in 2:
		var tip: Vector3 = base[2 if half==0 else 0]
		var side: Vector3 = base[1 if half==0 else 3]
		var z := 0.035 if half==0 else -0.035
		var cut: Vector3 = side.lerp(base[0],(z-side.z)/(base[0].z-side.z))
		var outline := [cut,tip,Vector3(-cut.x,0,cut.z)]
		if half==0:
			outline.insert(1,side)
			outline.insert(3,Vector3(-side.x,0,side.z))
		var inset := PackedVector3Array()
		for j in outline.size():
			var a: Vector3 = outline[j]
			var b: Vector3 = outline[(j+1)%outline.size()]
			var ai := a*Vector3(0.62,1,0.85)+face
			var bi := b*Vector3(0.62,1,0.85)+face
			inset.append(ai-face)
			m.quad(a+low,b+low,b+high,a+high,BLUE)
			m.quad(a+high,b+high,bi,ai,GOLD)
		outline.reverse()
		inset.reverse()
		m.tooth_cap(PackedVector3Array(outline),low,BLUE)
		m.tooth_cap(inset,face,enamel)
	m.ring(bore,0.083,0.002,0.048,GOLD,16)
	m.attach(hand,city.metal)
	return hand

func turn(motion: float):
	for i in wheels.size():
		wheels[i].rotation.y = fmod(offsets[i]+motion*train.speeds[drivers[i]],TAU)
	minute.rotation.y = PI-fmod(EPOCH,TAU)+wheels[0].rotation.y
	hour.rotation.y = PI-EPOCH/12.0+wheels[-1].rotation.y-offsets[-1]

# Switch the two layers together. At this scale the largest gear
# has a pitch radius below 12 pixels and each flank is subpixel.
func detail(scale_px: float, fine: bool, small_radius: float):
	var lod := not fine and scale_px>=0
	compact = lod and scale_px*DISTANCE<15.0
	for i in parts.size():
		var index := (2+int(front_only)) if compact else int(lod and radii[i]*scale_px<small_radius)
		var mesh: Mesh = variants[i][index]
		if parts[i].mesh!=mesh: parts[i].mesh = mesh

func visibility(view: Vector3, shadows: bool):
	# At grazing angles each plane disappears behind the bezel before
	# the opaque dial would mask it. Keep all shadow casters and never
	# interrupt the train, including when only the front pair is visible.
	var facing := view.dot(dial.global_basis.y.normalized())
	var open := not shadows and facing>0.001
	if front_only!=open:
		front_only = open
		if compact:
			for i in parts.size(): parts[i].mesh = variants[i][2+int(front_only)]
	for i in wheels.size():
		var limit := BACK_LIMIT if is_equal_approx(wheels[i].position.y,BACK) else FRONT_LIMIT
		wheels[i].visible = shadows or facing>limit
