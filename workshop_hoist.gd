extends RefCounted
## Shared workshop casing and first-lift indicator.
const Batch = preload("res://batch.gd")
const UP := Vector3.UP
const BASE := 0.30
var skyport: bool

func _init(airship := false):
	skyport = airship

# The hoist shaft passes through a brass journal under the first eave.
# Its witness mark follows the carriage, including the hand ratchet.
const Metal = preload("res://metalwork.gd")
const LIP := .094
const DIAL_RADIUS := .493
const BEARING := .508
var housing: Node3D
var register: Node3D
var hand: MeshInstance3D
var scale_mesh: ArrayMesh
var hand_mesh: ArrayMesh

func build_housing(city,root: Node3D,h: float):
	housing = city.group(root,UP*(BASE+h/2))
	housing.set_meta("rise",h)
	var top := h/2
	city.box(housing,-UP*LIP/2,Vector3(1.85,h-LIP,1.63),"223954" if skyport else "573e34")
	# Enamel fascia and gilt string courses. Leave the central part
	# of the front wall clear for the press slide.
	for side in [-1,1]:
		city.box(housing,Vector3(0,top-LIP/2,.773*side),Vector3(1.53,LIP,.114),city.ROOF)
		city.box(housing,Vector3(.828*side,top-LIP/2,0),Vector3(.224,LIP,1.33),city.ROOF)
		# Short returns close the reveal between the post and the dial.
		for z in [-1,1]:
			city.box(housing,Vector3(.7405*side,top-LIP/2,.6905*z),Vector3(.049,LIP,.051),city.ROOF)
			var stud := Vector3(.58*side,top-LIP,.58*z)
			city.drum(housing,stud+UP*.012,.104,.024,city.BRONZE,-1,10)
			city.drum(housing,stud+UP*.041,.068,.034,city.GOLD,-1,6)
			city.box(housing,stud+UP*.06,Vector3(.076,.004,.016),city.DARK).rotation.y = side*z*PI/4
		for y in [-top+.056,top-.144]:
			city.box(housing,Vector3(.94*side,y,0),Vector3(.03,.055,1.33),city.GOLD)
			if skyport:
				city.box(housing,Vector3(0,y,.826*side),Vector3(1.53,.055,.022),city.GOLD)
				continue
			for x in [-.625,.625]:
				city.box(housing,Vector3(x,y,.826*side),Vector3(.27,.055,.022),city.GOLD)
		for z in [-.695,.695]:
			city.box(housing,Vector3(.974*side,0,z),Vector3(.038,h-.04,.066),city.GOLD)
		for z in [-1,1]:
			for y in [-top+.084,top-.084]:
				city.box(housing,Vector3(.86*side,y,.76*z),Vector3(.205,.07,.205),city.GOLD)
	Batch.bake_upright(housing)

func fit_register(city):
	if not scale_mesh:
		var m := Metal.new(true)
		# A fixed thrust pin supports the underside of the trim at
		# BASE + span + .003. The rotor spins clear of its shoulder.
		m.ring(0,.067,0,LIP+.0028,city.EDGE,16)
		m.ring(BEARING,.69,0,.022,city.INK,64)
		m.bushing(BEARING,.54,.022,.024,city.COPPER,64)
		m.ring(.669,.69,.022,.025,city.BRASS,64)
		for i in 36:
			m.bar(TAU*i/36,.556 if i%3==0 else .604,.655,.03 if i%3==0 else .016,.022,.014,city.EDGE)
		scale_mesh = m.bake()
		m = Metal.new(true)
		m.ring(.076,DIAL_RADIUS,0,.024,city.INK,64)
		m.ring(.455,DIAL_RADIUS,.024,.025,city.BRASS,64)
		m.ring(.108,.177,.024,.04,city.COPPER,32)
		m.ring(.076,.108,.024,.062,city.EDGE,16)
		if skyport:
			# Swept blades and one luminous stripe make direction legible.
			for i in 6:
				var a := TAU*i/6
				m.bar(a,.174,.421,.118,.024,.022,city.BRASS,.119)
				m.bar(a,.19,.412,.079,.046,.016,Color("58eee1") if i==0 else Color(city.ROOF),.107)
		else:
			for i in 8:
				var a := TAU*i/8
				m.bar(a,.174,.456,.056,.024,.021,city.BRASS,.055 if i else 0.)
			m.bar(0,.186,.448,.043,.045,.026,Color("58eee1"))
		hand_mesh = m.bake()
	register = city.group(housing,UP*(float(housing.get_meta("rise"))/2-LIP))
	city.mount_casting(register,scale_mesh)
	hand = city.mount_casting(register,hand_mesh)


func fit_ports(city,wall: Node3D):
	# Grow each bezel about its own centre on the wall plane.
	for x in [-.35,.35]:
		var port: Node3D = city.group(wall,Vector3(x,0,.925))
		var depth := 0.
		for band in [[.268,.031,city.DARK],[.23,.026,city.GOLD],[.188,.013,city.BRONZE],[.154,.008,city.LIT]]:
			var rim: MeshInstance3D = city.drum(port,Vector3.BACK*(depth+band[1]/2),band[0],band[1],band[2])
			rim.mesh.radial_segments = 24
			rim.rotation.x = PI/2
			depth += band[1]
		for i in 4:
			var a := PI/4+PI/2*i
			city.drum(port,Vector3(.208*cos(a),.208*sin(a),.062),.015,.01,city.DARK,-1,6).rotation.x = PI/2
		Batch.bake_upright(port)
