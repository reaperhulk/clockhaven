extends Node3D

const GOLD = "f7b447"
const BRONZE = "ac572e"
const DARK = "382e39"
const CREAM = "ffdfa1"
const ROOF = "197780"
const LIT = "ffdb73"
const RED = "cd4731"
const UP = Vector3.UP
var materials := {}
var gears := []
var hands := []
var walkers := []
var sites := []
var ship: Node3D
var time := 0.0
var motion := 0.0
var kick := 0.0
var rng := RandomNumberGenerator.new()

func group(parent, pos) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = pos
	return node

func part(parent, mesh, pos, color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	if not materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.metallic_specular = 0.2
		mat.albedo_color = Color(color)
		if color == LIT:
			mat.emission_enabled = true
			mat.emission = Color("ff9228")
		materials[color] = mat
	node.mesh = mesh
	node.material_override = materials[color]
	parent.add_child(node)
	node.position = pos
	return node

func box(parent, pos, size, color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return part(parent,mesh,pos,color)

func drum(parent, pos, r, h, color, top = -1.0, sides = 24) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = sides
	mesh.bottom_radius = r
	mesh.top_radius = top if top >= 0 else r
	mesh.height = h
	return part(parent,mesh,pos,color)

func ring_point(angle, radius, y = 0.0) -> Vector3:
	return Vector3(sin(angle)*radius,y,cos(angle)*radius)

func gear(parent, pos, r, teeth, upright = false) -> Node3D:
	var axle := group(parent,pos)
	if upright:
		axle.rotation.x = PI/2
	var wheel := group(axle,Vector3.ZERO)
	gears.append(wheel)
	drum(wheel,Vector3.ZERO,r,0.18,GOLD)
	drum(wheel,UP*0.10,r*0.78,0.04,BRONZE)
	for i in teeth:
		var a = TAU*i/teeth
		box(wheel,ring_point(a,r),Vector3(2.8*r/teeth,0.18,4*r/teeth),GOLD).rotation.y = a
	for i in 6:
		box(wheel,UP*0.13,Vector3(r*0.14,0.04,r*1.63),GOLD).rotation.y = PI*i/6
	drum(wheel,UP*0.17,r*0.28,0.13,DARK)
	drum(wheel,UP*0.25,r*0.16,0.12,GOLD)
	return wheel

func tree(pos, height):
	var root := group(self,pos)
	root.scale = Vector3.ONE*height
	drum(root,UP*0.24,0.08,0.48,BRONZE,-1,6)
	for i in 3:
		drum(root,UP*(0.42+i*0.22),0.34-i*0.055,0.54,["145259","198072","4ca979"][i],0,7)

func path_point(a, y):
	return Vector3(2.16*sin(a),y,3.76*cos(a))

func terrain():
	for layer in [[-1.65,4.3,1.8,DARK,5.95],[-0.88,6.12,0.22,GOLD,6.12],[-0.57,6.02,0.53,"194453",6.02],[-0.29,6.21,0.12,BRONZE,6.21],[-0.19,6.23,0.10,GOLD,6.23],[-0.07,6.1,0.16,"70ad77",6.06]]:
		drum(self,UP*layer[0],layer[1],layer[2],layer[3],layer[4],64)
	for i in 48:
		var a := TAU*i/48
		box(self,ring_point(a,6.06,-0.56),Vector3(0.43,0.45,0.49),GOLD).rotation.y = a
	for i in 24:
		var a := TAU*i/24
		var p := ring_point(a,5.45)
		if absf(p.x) > 4.55 or p.z < -3.6 or (p.z > 3 and absf(p.x) > 1.7):
			tree(p,rng.randf_range(0.85,2.0))
			tree(p*0.87,rng.randf_range(0.46,1.1))
	for i in 76:
		var p := ring_point(rng.randf()*TAU,rng.randf_range(4.85,5.96))
		drum(self,p,0.15,0.28,["d8d59e","3e9971","a0c862"][i%3],0.07,6)
	for i in 48:
		var a := TAU*i/48
		box(self,path_point(a,0.025),Vector3(0.33,0.055,0.56),"e5b878").rotation.y = a
	for i in 10:
		box(self,Vector3(0,0.04,i*0.51),Vector3(1.25,0.06,0.45),"ffcf88")
	gear(self,Vector3(0,0.08,4.4),1.13,16)
	gear(self,Vector3(-1.83,0.08,4.05),0.62,10)
	gear(self,Vector3(1.83,0.08,4.05),0.62,10)
	gear(self,Vector3(-3.3,0.11,-2.45),1.23,18)
	for x in [-1,1]:
		for z in [0.5,2.45]:
			var p := Vector3(x*0.93,0,z)
			drum(self,p+UP*0.46,0.06,0.92,DARK)
			drum(self,p+UP*0.98,0.15,0.32,LIT,0.19,6)
			drum(self,p+UP*1.22,0.24,0.2,ROOF,0,6)

func tower(pos):
	var base := group(self,pos)
	for layer in [[0.16,1.92,0.3,BRONZE],[0.36,1.7,0.15,GOLD],[1.45,1.36,2.1,CREAM],[2.52,1.59,0.22,ROOF],[2.69,1.46,0.14,GOLD],[3.7,1.16,2.0,BRONZE],[4.75,1.43,0.18,GOLD]]:
		drum(base,UP*layer[0],layer[1],layer[2],layer[3],-1,8)
	for i in 8:
		var a := i*PI/4
		drum(base,ring_point(a,1.36,1.47),0.115,2.12,BRONZE)
		var door := group(base,Vector3.ZERO)
		door.rotation.y = a+PI/8
		box(door,Vector3(0,1.21,1.28),Vector3(0.65,1.48,0.14),DARK)
		box(door,Vector3(0,1.52,1.36),Vector3(0.42,0.61,0.05),LIT)
	for i in 4:
		var face := group(base,UP*3.72)
		face.rotation.y = i*PI/2
		var dial := group(face,Vector3(0,0,1.17))
		dial.rotation.x = PI/2
		drum(dial,Vector3.ZERO,1.04,0.24,DARK)
		drum(dial,UP*0.14,0.97,0.12,GOLD)
		drum(dial,UP*0.21,0.83,0.04,CREAM)
		for j in 12:
			var a := TAU*j/12
			box(dial,ring_point(a,0.69,0.25),Vector3(0.065,0.04,0.16),DARK).rotation.y = a
		for length in [0.62,0.46]:
			var hand := group(dial,UP*0.29)
			hands.append(hand)
			box(hand,Vector3(0,0,length/2),Vector3(0.084,0.07,length),DARK)
		drum(dial,UP*0.36,0.12,0.09,RED)
	drum(base,UP*5.53,1.68,1.45,ROOF,0.42,8)
	drum(base,UP*6.23,0.52,0.15,GOLD,-1,8)
	drum(base,UP*6.82,0.57,1.1,ROOF,0.03,8)
	drum(base,UP*7.42,0.09,0.57,GOLD)
	box(base,Vector3(0.42,7.56,0),Vector3(0.8,0.42,0.06),RED)

func workshop(i, level, pos):
	var root := group(self,pos)
	sites.append(root)
	if i == 3:
		if level:
			for j in 12:
				drum(root,ring_point(j*TAU/12,1.6,4.98),0.12,0.36,LIT,0,6)
			gear(root,UP*5.12,1.64,24)
		return
	drum(root,UP*0.11,1.43,0.22,BRONZE,-1,12)
	drum(root,UP*0.24,1.34,0.12,GOLD if level else "ccb38e",-1,12)
	if not level:
		drum(root,UP*0.31,1.13,0.04,"936947",-1,12)
		for j in 8:
			drum(root,ring_point(j*PI/4,1.19,0.37),0.076,0.14,GOLD)
		return
	root.rotation.y = 0.32 if i == 0 else -0.34
	var h = 1.18 + level*0.16
	box(root,UP*(0.3+h/2),Vector3(1.85,h,1.63),CREAM)
	for x in [-0.86,0.86]:
		for z in [-0.76,0.76]:
			box(root,Vector3(x,0.3+h/2,z),Vector3(0.19,h,0.19),BRONZE)
	for side in 4:
		var wall := group(root,UP*(0.3+h/2))
		wall.rotation.y = side*PI/2
		for x in [-0.38,0.38]:
			box(wall,Vector3(x,0,0.94),Vector3(0.53,0.75,0.09),DARK)
			box(wall,Vector3(x,0,1),Vector3(0.38,0.56,0.05),LIT)
	drum(root,UP*(0.83+h),1.75,1.14,[RED,ROOF,"45568e"][i],0.32,4).rotation.y = PI/4
	drum(root,UP*(1.43+h),0.26,0.21,GOLD)
	if i == 0:
		gear(root,Vector3(0,h,1.18),0.82,12,true)
	elif i == 1:
		for x in [-0.64,0.51]:
			drum(root,Vector3(x,h+0.9,-0.39),0.24,2.4+x,BRONZE,0.19,8)
			drum(root,Vector3(x,h+2.1+x/2,-0.39),0.29,0.25,DARK,-1,8)
	else:
		ship = group(root,UP*4.3)
		var balloon := SphereMesh.new()
		part(ship,balloon,Vector3.ZERO,RED).scale = Vector3(3.8,1.96,1.96)
		for x in [-0.75,0,0.75]:
			drum(ship,Vector3(x,0,0),0.99 if x == 0 else 0.92,0.15,CREAM).rotation.z = PI/2
		box(ship,UP*-1.19,Vector3(1.5,0.42,0.66),BRONZE)
		for x in [-0.56,0.56]:
			drum(ship,Vector3(x,-0.89,0),0.04,0.55,GOLD)

func populate(state):
	for site in sites + walkers:
		site.free()
	sites.clear()
	walkers.clear()
	gears.resize(4)
	for i in 4:
		workshop(i,state.levels[i],state.PLOTS[i])
	for i in range(1+state.levels[0]+state.levels[1]+state.levels[2]):
		var bot := group(self,Vector3.ZERO)
		walkers.append(bot)
		drum(bot,UP*0.23,0.15,0.34,ROOF,0.19,8)
		box(bot,UP*0.5,Vector3(0.38,0.29,0.32),GOLD)
		box(bot,Vector3(0,0.51,0.17),Vector3(0.29,0.13,0.03),DARK)
		for x in [-0.075,0.075]:
			box(bot,Vector3(x,0.51,0.2),Vector3.ONE*0.059,LIT)

func build(state):
	rng.seed = 57
	terrain()
	tower(state.PLOTS[3])
	populate(state)

func tick(delta, state):
	time += delta
	kick = move_toward(kick,0,absf(delta)*6)
	motion += delta*(0.22+kick+minf(1.6,state.rate()*0.08))
	for i in gears.size():
		gears[i].rotation.y = motion * (1.6 if i in [1,2] else -1.0)
	for i in hands.size():
		hands[i].rotation.y = 2.4+motion if i%2 == 0 else 3.96+motion/12
	for i in walkers.size():
		var a := time*0.29 + TAU*i/walkers.size()
		walkers[i].position = path_point(a,0.09+absf(sin(time*6+i))*0.08)
		walkers[i].rotation.y = a+PI/2
	if is_instance_valid(ship):
		ship.position.y = 4.3+0.26*sin(time*1.4)
