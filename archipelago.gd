extends Node3D
## Sky districts share the island's materials, with a separate rigid batch for
## each suspended platform. Only the rotors, orbit rings and bridges move.
const Batch = preload("res://batch.gd")
const Metal = preload("res://metalwork.gd")
const UP = Vector3.UP
const GOLD = "d69b4d"
const SLATE = "26374c"
const TEAL = "126474"
const RED = "a34427"
const LIGHT = "ffdb73"
const AZURE = "54ebed"
const ANCHOR = Vector3(7.7,1.36,-3.62)
const WEST = 1
const EAST = 2
const CROWN = 4
var stage := -1
var progress := []
var hinges := []
var fleet := []
var travel := 0.0
var spinners := []
var city: Node3D
var opening: Tween

static func unlocked(state) -> int:
	var result := 0
	if state.region_open(1):
		result |= WEST
	if state.region_open(2):
		result |= EAST
	if state.levels[2] >= 3:
		result |= CROWN
	return result

func joint(parent, pos):
	var node := Node3D.new()
	parent.add_child(node)
	node.position = pos
	node.set_meta("joint",true)
	return node

func spin(parent, pos, axis, speed):
	var node = joint(parent,pos)
	spinners.append([node,axis,speed])
	return node

func tick(motion, delta):
	travel += delta*0.22
	for i in fleet.size():
		var a := travel*(1.0+i*0.22) + (0.96 if i == 0 else -1.16)
		fleet[i].position = Vector3(sin(a)*9.59,-1.31+0.07*sin(a*16),cos(a)*7.68)
		fleet[i].rotation.y = atan2(sin(a),1.25*cos(a))
	for item in spinners:
		item[0].quaternion = Quaternion(item[1],motion*item[2])

func refresh(state, animate: bool):
	var next := unlocked(state)
	if stage == next and progress == state.projects:
		return
	city = get_parent()
	if opening:
		opening.kill()
	for child in get_children():
		child.free()
	spinners.clear()
	hinges.clear()
	fleet.clear()
	for sign_x in [-1,1]:
		var flag := WEST if sign_x < 0 else EAST
		if not (next & flag):
			continue
		var center := ANCHOR * Vector3(sign_x,1,1)
		var dock = city.group(self,center)
		var index := 0 if sign_x < 0 else 1
		platform(dock,sign_x,state.projects[index])
		Batch.bake(dock)
		bridge(center)
		if animate and (not (stage & flag) or progress[index] != state.projects[index]):
			dock.position.y -= 0.7 if stage & flag else 5.0
			opening = create_tween().set_parallel()
			opening.tween_property(dock,"position:y",center.y,1.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			for leaf in hinges.slice(-2):
				var angle: float = leaf.rotation.x
				leaf.rotation.x -= 1.33
				opening.tween_property(leaf,"rotation:x",angle,0.86).set_delay(0.76).set_trans(Tween.TRANS_SINE)
	if next & CROWN:
		crown()
		lanes()
	progress = state.projects.duplicate()
	stage = next

func platform(dock, side, level):
	var paint := RED if side < 0 else TEAL
	for layer in [[-1.85,0.14,1.25,SLATE,0.96],[-1.2,1.04,0.14,GOLD,1.04],[-0.83,1.08,0.65,paint,1.93],[-0.48,2.07,0.1,GOLD,2.07],[-0.24,2.01,0.42,SLATE,2.01],[0.0,2.1,0.09,GOLD,2.1],[0.06,1.95,0.07,SLATE,1.95]]:
		city.drum(dock,UP*layer[0],layer[1],layer[2],layer[3],layer[4],32)
	var skirt = spin(dock,-UP*0.27,UP,side*0.23)
	var wheel := Metal.new()
	wheel.rim(2.08,52,0.16,city.BRASS)
	wheel.attach(skirt,city.metal)
	if level == 0:
		var hub = spin(dock,UP*0.22,UP,0.39)
		var rim := Metal.new()
		rim.rim(1.35,32,0.2,city.BRASS)
		for k in 6:
			rim.bar(k*TAU/6,0.0,1.3,0.12,0,0.12,city.BRASS)
		rim.attach(hub,city.metal)
		return
	for i in 16:
		var angle := TAU*i/16
		var p: Vector3 = city.ring_point(angle,1.62)
		var block = city.group(dock,p)
		block.rotation.y = angle
		var h := 0.44+0.15*(i%3)+maxf(0,-p.z)*0.56
		city.box(block,UP*h/2,Vector3(0.54,h,0.52),"6a4740")
		city.drum(block,UP*(h+0.23),0.47,0.47,paint,0.07,4).rotation.y = PI/4
		for x in [-0.124,0.124]:
			city.box(block,Vector3(x,h-0.23,0.269),Vector3(0.069,0.21,0.02),LIGHT)
		if level >= 2 and i%2 == 1:
			city.spire(block,Vector3(0,h,0),0.48+0.23*(i%3),0.22)
	for i in 8:
		var p: Vector3 = city.ring_point(i*PI/4,1.41,-0.68)
		city.drum(dock,p,0.09,0.75,GOLD,-1,6)
		city.drum(dock,p-UP*0.57,0.088,0.48,LIGHT if side<0 else AZURE,0.005,6)
	if level < 2: return
	city.drum(dock,UP*0.97,0.98,1.93,SLATE,0.68,10)
	for y in [1.25,1.83,2.0]:
		city.drum(dock,UP*y,0.95,0.1,GOLD,-1,10)
	for i in 10:
		var p: Vector3 = city.ring_point(i*TAU/10,0.77,1.54)
		city.drum(dock,p,0.054,0.46,LIGHT,-1,6)
	if level < 3: return
	if side < 0:
		windmill(dock)
	else:
		orrery(dock)

func windmill(dock):
	city.drum(dock,UP*2.7,0.68,1.5,"d4a86b",0.43,10)
	city.drum(dock,UP*3.92,0.74,1.25,RED,0.035,10)
	city.drum(dock,UP*4.58,0.06,0.56,GOLD)
	glow(dock,Vector3(0,2.98,0.99),2.6,"ffab36")
	var hub = city.group(dock,Vector3(0,2.98,0.79))
	hub.rotation.x = PI/2
	var rotor = spin(hub,Vector3.ZERO,UP,-0.68)
	var sails := Metal.new()
	sails.rim(0.49,18,0.12,city.BRASS)
	sails.ring(0.015,0.24,0.08,0.14,city.COPPER)
	for i in 6:
		var a := i*TAU/6
		sails.bar(a,0.1,1.96,0.085,0.03,0.08,city.BRASS)
		for j in 8:
			var r := 0.59+0.162*j
			sails.bar(a+0.13,r,r+0.145,0.25+r*0.12,0.0,0.052,city.EDGE if j%4 else city.COPPER)
	sails.attach(rotor,city.metal)

func orrery(dock):
	var pivot := UP*3.18
	glow(dock,pivot,4.2,AZURE)
	var core := SphereMesh.new()
	core.radial_segments = 24
	core.rings = 10
	city.part(dock,core,pivot,AZURE).scale = Vector3.ONE*1.09
	for i in 3:
		var axis = city.group(dock,pivot)
		axis.rotation.x = [0.21,1.15,-0.86][i]
		axis.rotation.z = i*0.7
		var rotor = spin(axis,Vector3.ZERO,UP,[0.93,-0.56,0.32][i])
		var m := Metal.new()
		var r := 0.88+0.27*i
		m.ring(r-0.058,r+0.058,0,0.087,city.BRASS)
		for j in 24:
			m.bar(TAU*j/24,r-0.14,r,0.05,0.03,0.04,city.EDGE)
		m.attach(rotor,city.metal)
		city.part(rotor,core,Vector3(r,0,0),LIGHT).scale = Vector3.ONE*0.31

static func bridge_ends(center: Vector3) -> PackedVector3Array:
	var direction := Vector3(center.x,0,center.z).normalized()
	var a := direction*5.84+UP*0.14
	var b := center-direction*1.92+UP*0.09
	return PackedVector3Array([a,b])

func bridge(center: Vector3):
	var ends := bridge_ends(center)
	var a := ends[0]
	var b := ends[1]
	var mid := (a+b)/2
	for foot in [a,b]:
		var leaf = joint(self,foot)
		hinges.append(leaf)
		leaf.look_at_from_position(foot,mid,UP,true)
		var span: float = foot.distance_to(mid)
		city.box(leaf,Vector3(0,0,span/2),Vector3(0.79,0.12,span),SLATE)
		for x in [-0.37,0.37]:
			city.box(leaf,Vector3(x,0.19,span/2),Vector3(0.06,0.06,span),GOLD)
			for z in [0.0,span/2,span]:
				city.box(leaf,Vector3(x,0.1,z),Vector3(0.055,0.2,0.055),GOLD)
		for j in 6:
			city.box(leaf,Vector3(0,0.076,(j+0.5)*span/6),Vector3(0.69,0.05,span/8),GOLD)
		Batch.bake(leaf)

func crown():
	var cage = spin(self,Vector3(0,-1.7,0),UP,0.16)
	for i in 16:
		var a := TAU*i/16
		var p: Vector3 = city.ring_point(a,3.7)
		var root = city.group(cage,p)
		root.rotation.y = a
		city.drum(root,-UP*0.77,0.06,1.82,GOLD,-1,6)
		city.drum(root,-UP*1.84,0.16,0.53,AZURE,0.004,6)
	city.drum(cage,-UP*0.62,2.83,1.54,SLATE,4.4,24)
	city.drum(cage,-UP*1.43,2.92,0.11,GOLD,-1,24)
	city.drum(cage,-UP*2.2,0.33,1.46,TEAL,2.84,24)
	city.drum(cage,-UP*2.9,0.38,0.14,GOLD,-1,16)
	city.drum(cage,-UP*3.26,0.01,0.64,AZURE,0.19,8)
	Batch.bake(cage)
	glow(cage,-UP*3.23,3.1,AZURE)

func glow(parent, p, size, color):
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE*size
	var light := MeshInstance3D.new()
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://halo.gdshader")
	shader.set_shader_parameter("tint",Color(color))
	light.material_override = shader
	light.mesh = mesh
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light.set_meta("joint",true)
	parent.add_child(light)
	light.position = p

# A pair of trading vessels run at different speeds in the equatorial lanes.
func lanes():
	var band := Metal.new()
	band.ring(7.55,7.592,-1.36,0.036,city.BRASS,160)
	band.ring(7.78,7.8,-1.36,0.036,city.EDGE,160)
	for i in 96:
		band.bar(TAU*i/96,7.38,7.55,0.04,-1.36,0.043,city.BRASS)
	var orbit = city.group(self,Vector3.ZERO)
	orbit.scale = Vector3(1.25,1,1)
	band.attach(orbit,city.metal)
	for i in 2:
		var vessel = joint(self,Vector3.ZERO)
		fleet.append(vessel)
		city.drum(vessel,UP*0.11,0.28,0.31,RED,0.42,8).scale.x = 1.9
		city.drum(vessel,UP*0.3,0.43,0.08,GOLD,-1,8).scale.x = 1.9
		city.box(vessel,UP*0.62,Vector3(0.24,0.57,0.28),LIGHT)
		city.drum(vessel,UP*0.86,0.3,0.27,TEAL,0,6)
		city.drum(vessel,Vector3(-0.48,0.68,0),0.057,0.86,GOLD,-1,6)
		city.box(vessel,Vector3(-0.72,0.99,0),Vector3(0.47,0.22,0.055),RED)
		Batch.bake(vessel)
		glow(vessel,UP*0.65,1.82,"ff9f33")
