extends RefCounted
## Each production hall is laid out in its own arbor coordinates.
## Positive Z is away from its power source. X is cross-feed travel.
const B = preload("res://batch.gd")
const N = preload("res://north.gd")
const UP = Vector3.UP
const BRASS = "d99644"
const STEEL = "294557"
const SHADE = "122335"
const PLAN = N.PLAN
var angle: float
var teeth: int
var role: String
var root: Node3D
var rotor: Node3D
var slide: Node3D
var pin: Node3D
var radius: float
var throw_radius: float
var radial := false
var frame: Node3D
var wheel: MeshInstance3D
var meshes: Array

func build(map, site: Node3D, i: int):
	var c = map.city
	radial = i in [1,3]
	angle = deg_to_rad(PLAN[i][0])
	teeth = PLAN[i][1]
	role = PLAN[i][2]
	radius = teeth*0.05
	root = c.group(site,c.ring_point(angle,1.6+radius))
	root.rotation.y = angle
	frame = c.group(root,Vector3.ZERO)
	c.drum(frame,-UP*0.73,radius+0.06,0.86,SHADE,radius-0.12,16)
	c.drum(frame,-UP*0.245,radius-0.16,0.11,STEEL,-1,32)
	c.drum(frame,-UP*0.155,0.21,0.11,BRASS,-1,12)
	rotor = c.group(root,Vector3.ZERO)
	meshes = c.castings(radius,teeth,0.15,c.COPPER,true,true)
	wheel = MeshInstance3D.new()
	wheel.mesh = meshes[1]
	wheel.material_override = c.metal
	rotor.add_child(wheel)
	var load_node = c.group(rotor,Vector3.ZERO)
	c.drum(load_node,UP*0.18,0.22,0.20,BRASS,-1,16)
	if role=="press":
		press(c,load_node,PLAN[i][3])
	elif role=="orrery":
		orrery(c,load_node)
	else:
		mint(c,load_node,PLAN[i][3])
	B.bake_upright(frame)
	B.bake_upright(load_node,c.metal)

func press(c, gear, count: int):
	# A Scotch yoke. The pin rides along the open slot, driving a ram
	# between two opposed banks of cylinders. The frame is stationary.
	throw_radius = radius*0.42
	c.box(gear,Vector3(0,0.35,throw_radius/2),Vector3(0.29,0.14,throw_radius+0.32),BRASS)
	pin = c.group(rotor,Vector3(0,0,throw_radius))
	c.drum(pin,UP*0.63,0.117,0.42,BRASS,-1,12)
	c.drum(pin,UP*0.89,0.196,0.1,"ffe291",-1,12)
	var guides = c.group(frame,Vector3.ZERO)
	var axis = c.group(root,Vector3.ZERO)
	if radial:
		guides.rotation.y = -PI/2
		axis.rotation.y = -PI/2
	slide = c.group(axis,UP*0.62)
	for side in [-1,1]:
		c.box(slide,Vector3(side*0.205,0,0),Vector3(0.15,0.15,2*throw_radius+0.56),STEEL)
		c.box(slide,Vector3(0,0,side*(throw_radius+0.20)),Vector3(0.26,0.15,0.16),BRASS)
		if radial and side<0: continue
		c.box(slide,Vector3(side*1.95,0,0),Vector3(3.34,0.13,0.17),BRASS)
		var bank = c.group(guides,Vector3(side*2.98,-1.2,0))
		c.box(bank,UP*0.18,Vector3(1.17,0.36,count*0.87+0.2),SHADE)
		c.box(bank,UP*0.39,Vector3(1.22,0.06,count*0.87+0.28),BRASS)
		for j in count:
			var p := Vector3(0,0.42,(j-(count-1)*0.5)*0.87)
			var height := 2.66+0.65*(count-j)
			for direction in [-1,1]:
				c.box(bank,p+Vector3(0,1.405,direction*0.265),Vector3(0.4,0.29,0.124),STEEL)
			# Leave an open guide at the height of the sliding bar.
			c.drum(bank,p+UP*0.6,0.382,1.2,"863e26",-1,8)
			c.drum(bank,p+UP*1.23,0.41,0.06,BRASS,-1,8)
			c.drum(bank,p+UP*(height+1.55)/2,0.385,height-1.55,"6f3324",-1,8)
			for y in [1.62,height-0.47,height-0.16]:
				c.drum(bank,p+UP*y,0.417,0.096,BRASS,-1,8)
			c.drum(bank,p+UP*(height-0.31),0.402,0.13,c.LIT,-1,8)
			c.drum(bank,p+UP*(height+0.17),0.36,0.34,SHADE,0.23,8)
		for z in [-0.305,0.305]:
			c.box(bank,Vector3(0,1.83,z),Vector3(0.9,0.34,0.18),BRASS)
	B.bake_upright(slide)

func mint(c, gear, count: int):
	# A revolving coin table passes the planchets between fixed dies.
	var r := radius*0.72
	c.drum(gear,UP*0.49,0.19,0.46,BRASS,-1,12)
	c.drum(gear,UP*0.78,r+0.27,0.14,"165362",-1,32)
	c.drum(gear,UP*0.883,r+0.28,0.022,"17405a",-1,32)
	for h in [0.76,0.872]:
		c.drum(gear,UP*h,r+0.29,0.036,BRASS,-1,32)
	for j in count:
		var rib = c.box(gear,c.ring_point(TAU*j/count,r/2,0.91),Vector3(0.087,0.032,r-0.38),BRASS)
		rib.rotation.y = TAU*j/count
	for j in count:
		var p: Vector3 = c.ring_point(TAU*j/count,r)
		c.drum(gear,p+UP*0.914,0.235,0.04,SHADE,-1,10)
		c.drum(gear,p+UP*0.966,0.174,0.065,"ffe6a2",-1,12)
	c.drum(gear,UP*1.27,0.22,0.75,BRASS,-1,12)
	c.drum(gear,UP*1.82,0.31,0.35,"54ebed",0.05,8)
	for side in [-1,1]:
		var leg = c.group(frame,Vector3(side*(radius+0.56),-1.2,0))
		c.box(leg,UP*0.30,Vector3(1.02,0.60,1.35),SHADE)
		c.box(leg,UP*1.41,Vector3(0.69,1.62,1.12),"1c5968")
		for z in [-0.46,0.46]:
			c.box(leg,Vector3(0,1.92,z),Vector3(0.76,2.74,0.115),BRASS)
		c.box(leg,Vector3(-side*0.59,2.73,0),Vector3(1.9,0.34,0.83),STEEL)
		c.drum(leg,Vector3(-side*(radius+0.56-r),2.43,0),0.23,0.26,BRASS,-1,12)
		c.drum(leg,UP*3.05,0.62,0.28,"207182",0.49,8)
		c.drum(leg,UP*3.67,0.56,0.96,"214e6c",0.07,8)
		c.drum(leg,UP*4.23,0.092,0.25,BRASS,-1,8)

func orrery(c,gear):
	for j in 3:
		var r := 1.55+0.24*j
		var band := preload("res://metalwork.gd").new()
		band.ring(r-0.08,r,0,0.085,c.BRASS if j!=1 else c.COPPER,56)
		var hoop = band.attach(gear,c.metal)
		hoop.position.y = 2.63
		hoop.rotation = Vector3(PI/2-0.27*j,PI*j/3,0)
	c.drum(gear,UP*1.39,0.135,2.22,BRASS,-1,12)
	c.drum(gear,UP*2.38,0.51,0.46,"54ebed",0.95,16)
	c.drum(gear,UP*2.845,0.95,0.47,"54ebed",0.51,16)
	for j in 24:
		var post = c.box(gear,c.ring_point(TAU*j/24,2.48,0.25),Vector3(0.089,0.34 if j%3 else 0.66,0.13),BRASS)
		post.rotation.y = TAU*j/24

func sync(city, shaft: float, fraction: float):
	root.visible = fraction>0
	if not root.visible: return
	root.scale.y = maxf(0.001,fraction)
	rotor.rotation.y = fmod(city.mesh_phase(angle,shaft,32,teeth)-angle,TAU)
	if slide: slide.position.x = (cos(rotor.rotation.y) if radial else sin(rotor.rotation.y))*throw_radius
