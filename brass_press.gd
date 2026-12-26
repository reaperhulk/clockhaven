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
var jig = preload("res://press_jig.gd").new()
var riser: Node3D
var cross: Node3D
var stem: MeshInstance3D
var race: MeshInstance3D
var frame: Node3D
var crank: Node3D
var ram: Node3D
var auxiliary: Node3D
var plunger: Node3D
var extension := 0.
var selector: Node3D
var setting := 0.
const NOTCH := .176
const RECESS := .11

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
	city.box(housing,-UP*LIP/2,Vector3(1.85,h-LIP,1.63),"573e34")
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
		for i in 8:
			var a := TAU*i/8
			m.bar(a,.174,.456,.056,.024,.021,city.BRASS,.055 if i else 0.)
		m.bar(0,.186,.448,.043,.045,.026,Color("58eee1"))
		hand_mesh = m.bake()
	register = city.group(housing,UP*(float(housing.get_meta("rise"))/2-LIP))
	city.mount_casting(register,scale_mesh)
	hand = city.mount_casting(register,hand_mesh)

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
		var post := Vector3(side*.353,0,.325)
		# The ram reaches 1.49 at top dead center. Leave .006 at
		# the cap and .003 between each moving cheek and its guide.
		city.box(frame,post+UP*1.092,Vector3(.08,.808,.10),city.ROOF)
		city.box(frame,post+UP*1.092+BACK*.054,Vector3(.018,.808,.008),city.GOLD)
		for h in [.654,1.530]:
			city.box(frame,post+UP*h,Vector3(.116,.068,.13),city.GOLD)
			city.drum(frame,post+UP*h+BACK*.073,.024,.016,city.BRONZE,-1,8).rotation.x = PI/2
		city.box(frame,Vector3(side*.353,1.53,.13-offset/2),Vector3(.07,.06,.26+offset),city.BRONZE)
	# Four detents on the face of the press, below the anvil. The
	# leftmost is the manual stop. More ticks mean a larger reserve.
	city.box(frame,Vector3(0,.51,.345),Vector3(.72,.14,.03),city.BRONZE)
	city.box(frame,Vector3(0,.51,.365),Vector3(.68,.124,.01),city.DARK)
	city.box(frame,Vector3(0,.492,.376),Vector3(.628,.018,.012),city.GOLD)
	for i in 4:
		var center := (i-1.5)*NOTCH
		for j in maxi(i,1):
			var x := center+(j-(i-1)*.5)*.023 if i else center
			city.box(frame,Vector3(x,.549,.374),Vector3(.012 if i else .06,.028 if i else .012,.008),city.GOLD)
	for stop in [1,2,3,5]:
		var pos := preload("res://kingdom.gd").knob_position(stop)
		city.box(frame,Vector3((pos-1.5)*NOTCH,.545,.374),Vector3(.008,.014,.008),city.GOLD)
	selector = city.joint(frame,Vector3(-1.5*NOTCH,.492,.382))
	city.drum(selector,BACK*.010,.036,.020,city.GOLD,-1,16).rotation.x = PI/2
	city.drum(selector,BACK*.026,.024,.012,"279b99",-1,12).rotation.x = PI/2
	Batch.bake(selector)
	crank = city.joint(frame,UP*CENTER)
	for band in [[0.15,0.308,0.044,city.GOLD],[0.181,0.288,0.018,city.DARK],
			[0.205,0.088,0.03,city.GOLD]]:
		var disc: MeshInstance3D = city.drum(crank,BACK*band[0],band[1],band[2],band[3],-1,48)
		disc.mesh.radial_segments = 48
		disc.rotation.x = PI/2
	# A divided crank face makes speed legible between strokes. Leave
	# room for the eccentric pin, the eight rim bolts and the yoke.
	for j in 48:
		var angle := j*TAU/48.
		var radial := Vector3(sin(angle),-cos(angle),0)
		var major := j%6==0
		var tick_length := .126 if major else .024 if j%3 else .052
		var outer := .224 if major else .242
		if j in [0,1,47]: continue
		var tick: Node3D = city.box(crank,radial*(outer-tick_length*.5)+BACK*.194,Vector3(.014 if major else .007,tick_length,.008),city.GOLD if major else city.BRONZE)
		tick.rotation.z = angle
	for i in 8:
		var a := TAU*i/8
		city.drum(crank,Vector3(sin(a)*0.258,cos(a)*0.258,0.198),0.017,0.016,city.GOLD,-1,8).rotation.x = PI/2
	city.drum(crank,PIN+BACK*0.103,0.048,0.206,city.GOLD).rotation.x = PI/2
	city.drum(crank,PIN+BACK*0.211,0.034,0.01,"54ebed").rotation.x = PI/2
	ram = city.joint(frame,BACK*0.325)
	for side in [-1,1]:
		city.box(ram,UP*side*0.074,Vector3(0.62,0.052,0.084),city.GOLD)
		city.box(ram,Vector3(side*0.276,0,0),Vector3(0.068,0.096,0.084),city.BRONZE)
	city.box(ram,Vector3(-.063,-.1875,0),Vector3(0.095,0.175,0.084),city.BRONZE)
	# Both tools are carried by the same yoke. The second face has
	# 75% of the first face's area and retracts above the anvil.
	stamp(city,ram,-.063,.18,city.GOLD)
	auxiliary = city.joint(frame,Vector3(.103,0,.325))
	stamp(city,auxiliary,0.,.135,"279b99")
	plunger = city.joint(frame,Vector3(.103,0,.325))
	city.box(plunger,-UP*.0875,Vector3(.065,.175,.076),city.BRONZE)
	Batch.bake_upright(plunger)
	Batch.bake_upright(auxiliary)
	Batch.bake(crank)
	Batch.bake_upright(ram)
	Batch.bake_upright(frame)
	jig.build(city,self)
	# The removable race sits on the .067 pedestal above the press bed.
	# Leave the .031 riser free through the center, including on return.
	var band := preload("res://metalwork.gd").new(true)
	band.ring(.032,.065,.02,.04,Color("279b99"),32)
	for i in 12:
		band.bar(i*TAU/12,.065,.072,.012,.02,.04,Color(city.GOLD))
	race = band.attach(frame,city.metal)
	race.position = apex-UP*(CENTER-BED)
	race.hide()

func stamp(city, head: Node3D, x: float, width: float, pigment):
	city.box(head,Vector3(x,-DIE+.009,0),Vector3(width,.018,.122),city.BRONZE)
	city.box(head,Vector3(x,-DIE+.039,0),Vector3(width,.042,.122),pigment)
	city.box(head,Vector3(x,-DIE+.0675,0),Vector3(width-.02,.015,.104),city.GOLD)
	for side in [-1,1]:
		city.drum(head,Vector3(x+side*width*.23,-DIE+.039,.065),.012,.008,city.DARK,-1,8).rotation.x = PI/2

func clutch(twin: bool, delta: float, cam := 0.):
	set_knob(move_toward(setting,cam,absf(delta)*12.))
	extension = move_toward(extension,1. if twin else 0.,absf(delta)*6.)

func set_knob(index: float):
	setting = clampf(index,0.,3.)
	if is_instance_valid(selector): selector.position.x = (setting-1.5)*NOTCH

func sample(angle: float, input: float):
	riser.rotation.y = fmod(input,TAU)
	cross.rotation.y = fmod(angle,TAU)
	crank.rotation.z = fmod(angle,TAU)
	ram.position.y = (crank.transform*PIN).y
	set_depth(extension)

func set_depth(depth: float):
	extension = clampf(depth,0.,1.)
	# Keep the upper end of the plunger flush with the bottom rail.
	var lift := RECESS*(1.-smoothstep(0.,1.,extension))
	plunger.scale.y = 1.-lift/.175
	plunger.position.y = ram.position.y-.1
	auxiliary.position.y = ram.position.y+lift

# Only the downstroke ends on the bed. A hold, rewind, camera change or
# offline catch-up must never replay an impact.
static func strikes(before: float, after: float, delta: float) -> bool:
	return delta>0 and delta<=0.25 and floori(after/TAU)>floori(before/TAU)
