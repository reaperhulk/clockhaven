extends Node3D

const Library = preload("res://wheel_library.gd")
const Batch = preload("res://batch.gd")
const GOLD = "d69b4d"
const BRONZE = "ac572e"
const DARK = "132333"
const CREAM = "ebc78a"
const ROOF = "125565"
const LIT = "ffdb73"
const RED = "cd4731"
const UP = Vector3.UP
var loose: Node3D
var loose_wheel: Array
var loose_castings: Array
var roof_mate: MeshInstance3D
var folded_mate: Mesh
var driver_castings: Array
const START_SPARE := Vector3(1.88,0.20,3.02)
const START_SOCKET := Vector3(-1.88,0.20,3.02)
var spare: Node3D
var handle: Node3D
var handwheel: Node3D
var spring := preload("res://mainspring.gd").new()
var crank_angle := 0.0
var pawl_contact := -INF
var kick := 0.0
const GRIP := Vector3(0.735,0.25,0)
var distribution: Node3D
const OUTPUT_SEAT := 0.865
var race_driver: Node3D
var race_phase: float
var belt := preload("res://race_belt.gd").new()
var feeds := []
var mounts := {}
var districts := preload("res://archipelago.gd").new()
var materials := {}
var gears := []
var central_gears := []
var dock_gears := [[],[],[],[],[]]
var last_shaft := PackedFloat64Array()
var clock_shaft := INF
var wheel_meshes := {}
var wheel_parts := []
var pixel_scale := -1.0
var force_fine := false

# Orthographic pitch radius in pixels at the selected detail density.
# Keep the full tooth root, pitch and tip positions at every scale.
# Clock faces can also simplify both layers as a single train.
const SMALL_RADIUS := 14.0

func register_wheel(part: MeshInstance3D, castings: Array, size: float, threshold := SMALL_RADIUS):
	var density := threshold/size
	wheel_parts.append([part,castings,density])
	part.mesh = castings[int(not force_fine and pixel_scale>=0 and pixel_scale<density)]

func wheel_detail(scale_px: float, fine := false):
	if scale_px==pixel_scale and force_fine==fine: return
	pixel_scale = scale_px
	force_fine = fine
	for row in wheel_parts:
		var part: MeshInstance3D = row[0]
		var mesh: Mesh = row[1][int(not fine and scale_px>=0 and scale_px<row[2])]
		if row.size()>3:
			# A zoom change can select the installed profile while the
			# cam still owns the intermediate blend shape.
			row[3][1] = mesh
			if part.mesh==row[3][2]: continue
		if part.mesh!=mesh: part.mesh = mesh
	for clock in clocks: clock.detail(scale_px,fine,SMALL_RADIUS)
	if districts:
		districts.update_sockets()
		if districts.group_repeated: districts.update_repeated()
		# Overview instances share the same profile as their individual joints.
		for batch in districts.bridge_batches:
			if batch.multimesh.mesh!=batch.parts[0].mesh:
				batch.multimesh.mesh = batch.parts[0].mesh

func castings(r: float, teeth: int, h: float, tint: Color, meshed: bool, horizontal: bool, bore := 0.0) -> Array:
	var key := [r,teeth,h,tint,meshed,horizontal,bore]
	if not wheel_meshes.has(key):
		var full := cast_wheel(r,teeth,h,tint,meshed,horizontal,false,false,bore)
		var small := cast_wheel(r,teeth,h,tint,meshed,horizontal,true,false,bore)
		wheel_meshes[key] = [full,small]
	return wheel_meshes[key]

# All four dials share the same castings. The open variant omits
# rear caps only when neither the camera nor a shadow pass sees them.
func dial_castings(r: float, teeth: int, h: float, tint: Color) -> Array:
	var key := ["dial",r,teeth,h,tint]
	if not wheel_meshes.has(key):
		wheel_meshes[key] = castings(r,teeth,h,tint,true,false) + [
			cast_wheel(r,teeth,h,tint,true,false,true,true),
			cast_wheel(r,teeth,h,tint,true,true,true,true)]
	return wheel_meshes[key]

const ClockFace = preload("res://clock_face.gd")
var clocks := []
var walkers := []
var walker_count := 0
var patrol := 0.0
var sites := [null,null,null,null]
var ship: Node3D
var time := 0.0
var motion := 0.0
var cranks := {}
# Only one order can await brass. Reuse its material on the real lift
# rim without duplicating a mesh or changing other active carriages.
var funding_finish := ShaderMaterial.new()
var funded_stroke := 0.0
var orrery_stroke := 0.0
var funding_setting := Vector2(-1,-1)

func update_funding(state):
	var id: int = state.planned_job()
	if id<1 or id==3: return
	var setting := Vector2(clampf(state.brass/state.order_price(),0.,1.),float(state.payment_shift))
	if setting==funding_setting: return
	funding_setting = setting
	funding_finish.set_shader_parameter("funding",setting)

var rng := RandomNumberGenerator.new()

func group(parent, pos) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = pos
	return node

func finish_for(color) -> Material:
	if not materials.has(color):
		if color in [LIT,"54ebed"]:
			var lamp := StandardMaterial3D.new()
			lamp.albedo_color = Color(color)
			lamp.emission_enabled = true
			lamp.emission = Color("ff9228") if color == LIT else Color("14bbcf")
			materials[color] = lamp
		else:
			var mat := ShaderMaterial.new()
			mat.shader = PATINA
			mat.set_shader_parameter("pigment",Color(color))
			mat.set_shader_parameter("polish",0.85 if color in [GOLD,BRONZE] else 0.24)
			materials[color] = mat
	return materials[color]

func part(parent, mesh, pos, color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = finish_for(color)
	parent.add_child(node)
	node.position = pos
	return node

func box(parent, pos, size, color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return part(parent,mesh,pos,color)

func drum(parent, pos, r, h, color, top = -1.0, sides = 24) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = mini(sides, 10) if r < 0.3 else sides
	mesh.rings = 0
	mesh.bottom_radius = r
	mesh.top_radius = top if top >= 0 else r
	mesh.height = h
	return part(parent,mesh,pos,color)

func ring_point(angle, radius, y = 0.0) -> Vector3:
	return Vector3(sin(angle)*radius,y,cos(angle)*radius)

const Metalwork = preload("res://metalwork.gd")
const VILLAGE_CENTER := Vector3(-3.04,0,-2.93)
const BEARING_RADIUS := 1.14
const FEED_INSET := 0.86
const PLINTH_HEIGHT := 0.22
const WELL_RADIUS := 1.20
const SEATED = Transmission.SEAT_LIMIT
const RECESSED = Transmission.BEARING_STOP
const LOCK_RADIUS := 0.86
const LOCK_FACE := 0.168
const SHUTTER_RADIUS := 1.29
const SHUTTER_FACE := PLINTH_HEIGHT+0.025
const COVERED := Transmission.CARRIAGE_START
const LID_BOTTOM := 0.18
const SEATED_Y := 0.28
const SOCKET_FACE := SEATED_Y+0.46*0.21*1.13
const BRASS = Color("e9ad57")
const EDGE = Color("ffe18c")
const COPPER = Color("cb693c")
const STEEL = Color("658393")
const INK = Color("112534")
const PATINA = preload("res://patina.gdshader")
var metal := ShaderMaterial.new()
var citadel: Node3D
var pendulum: Node3D
var rising := {}
var workshop_lifts := {}
const Finish = preload("res://section_finish.gd")
var finishes := [Finish.new(),Finish.new(),Finish.new()]
var dial_finish := Finish.new()
var roof_finish := Finish.new()

static func gear_height(r: float) -> float:
	return minf(0.15,r*0.21)

func gear(parent, pos, r: float, teeth: int, upright := false, speed := 0.0, phase := 0.0, tint := BRASS, meshed := false, input_driven := false, bore := 0.0, shaft := Vector2.ZERO, on_spindle := false) -> Node3D:
	var axle := group(parent,pos)
	if upright:
		axle.rotation.x = PI/2
	var wheel := group(axle,Vector3.ZERO)
	wheel.set_meta("joint",true)
	gears.append([wheel,speed,phase,input_driven])
	var h := gear_height(r)
	# Share the casting, never the joint. Repeated pinions and replacement
	# workshops can reuse the same buffers for the life of this island.
	var horizontal := axle.global_basis.y.normalized().is_equal_approx(UP)
	var part := MeshInstance3D.new()
	register_wheel(part,castings(r,teeth,h,tint,meshed,horizontal,bore),r)
	part.material_override = metal
	wheel.add_child(part)
	if bore>0:
		# A pinion with its own shaft slides independently of its frame.
		var carrier: Node3D = wheel if shaft.y>shaft.x else parent
		wheel_parts.back().append(Metalwork.fold_casting(part,carrier,bore*1.12,bore))
	if shaft.y>shaft.x:
		drum(axle,UP*(shaft.x+shaft.y)*0.5,r*0.089,shaft.y-shaft.x,BRONZE,-1,8)
	elif bore==0. and parent!=loose and not on_spindle:
		drum(axle,UP*(-0.05),r*0.089,0.14+h*3,BRONZE,-1,8)
	return wheel

# Turquoise inlay on the leading spoke, measured at the face.
static func wheel_index(r: float, teeth: int) -> Vector3:
	return Vector3(0,gear_height(r)*(0.97+0.32/2),r*(1.0-3.5/teeth)*(0.69+0.94)/2)

func cast_wheel(r: float, teeth: int, h: float, tint: Color, meshed: bool, horizontal: bool, small := false, compact := false, bore := 0.0) -> ArrayMesh:
	var key := "wheel_hub2_%d_%d_%d_%s_%d%d%d%d_%d"%[teeth,roundi(r*1e6),roundi(h*1e6),tint.to_html(),int(meshed),int(horizontal),int(small),int(compact),roundi(bore*1e6)]
	return Library.lookup(key,make_wheel.bind(r,teeth,h,tint,meshed,horizontal,small,compact,bore))

func make_wheel(r: float, teeth: int, h: float, tint: Color, meshed: bool, horizontal: bool, small := false, compact := false, bore := 0.0, mill := false, jack := false) -> ArrayMesh:
	var m := Metalwork.new(horizontal)
	var segments := 14 if compact else (mini(teeth*2,32) if small else teeth*2)
	var edge := r*(1.0-3.5/teeth)
	var detail := Metalwork.Detail.DISTANT if small else Metalwork.Detail.FULL
	# Carry the annular seat down to the sole of the tooth ring. A
	# spoke now terminates inside solid metal over its full thickness.
	m.rim(r,teeth,h,tint,meshed,Metalwork.Detail.DIAL if compact else detail,edge*cos(PI/segments))
	# A visible rear face needs a shallow lip to avoid a depth tie.
	# Compact dial variants must retain the same lip when the camera
	# turns away or shadow casting restores the rear caps.
	var lip := 0.02 if compact or not horizontal else 0.0
	m.ring(edge*0.9,edge,h*(0.115-lip*0.5),h*(1.23+lip),tint.darkened(0.15),segments)
	m.ring(edge*0.93,edge*0.98,h*0.8,h*0.2,EDGE,segments,Metalwork.SEATED)
	var spokes := 8 if teeth >= 24 else 5
	for i in spokes:
		var a := TAU*i/spokes
		for side in [-1,1]:
			m.bar(a,maxf(r*0.14,bore),edge*0.95,r*0.071,0,h*0.8,tint,side*r*0.115,true,true)
		m.bar(a,edge*0.85,edge,r*0.077,h*0.95,h*0.3,INK)
	burnish(m,r,teeth,h)
	if jack:
		# One rotor, from the thrust washer to the keyed arbor tip.
		# The shaft seats flush in the copper boss, with a running gap
		# only against the fixed guide below it.
		var height := .47-Skyport.SEAT
		m.ring(0,Skyport.JOURNAL,Skyport.SEAT-.33+height/2,height,Color(BRONZE),24)
		var bottom := Skyport.LID-.33
		m.bushing(Skyport.JOURNAL,.126,(bottom-h*.8)/2,-h*.8-bottom,EDGE,24,Metalwork.SHAFT)
		m.bushing(Skyport.JOURNAL,r*.28,0,h*1.6,tint,24,Metalwork.SHAFT)
		m.bushing(Skyport.JOURNAL,r*.236,h*.91,h*.22,INK,24,Metalwork.SHAFT)
		m.bushing(Skyport.JOURNAL,r*.165,h*1.145,h*.25,EDGE,24,Metalwork.SHAFT)
		m.bar(0,-.032,.032,.012,.143,.006,EDGE)
	elif bore>0:
		m.bushing(bore,r*0.28,0,h*1.6,tint,24)
		m.bushing(r*0.19,r*0.26,h*0.87,h*0.14,INK,24,Metalwork.SEATED)
		m.bushing(r*0.20,r*0.22,h*0.96,h*0.04,EDGE,24,Metalwork.SEATED)
	else:
		# Both bores sit entirely inside the eight-sided axle. The enamel
		# tier is inset into the hub, just like the gilt edge on the rim.
		m.bushing(r*0.07,r*0.28,0,h*1.6,tint,8 if compact else (12 if small else 24),Metalwork.SHAFT)
		m.bushing(r*0.11,r*0.23,h*0.89,h*0.36,INK,8 if compact else (12 if small else 24),Metalwork.SEATED)
		m.bushing(r*0.04,r*0.15,h*1.21,h*0.35,EDGE,8 if small else 12,Metalwork.SHAFT)
	# A single enamel index makes the true rotation readable even
	# when identical spokes advance by a full period between frames.
	m.bar(0,edge*0.69,edge*0.94,r*0.093,h*0.97,h*0.32,Color("58eee1"))
	if mill:
		# Machine the shaft with the wheel. Keep the enamel line keyed
		# to the face on both sides of the stationary bearing.
		var length := 1.45-MILL_SEAT
		m.ring(0,r*0.089,MILL_SEAT-MILL_Z+length/2,length,Color(BRONZE),8)
		m.bar(0,0,r*0.075,0.009,1.453-MILL_Z,0.006,EDGE)
	return m.bake()

# Model the rolled lip in the shading normals only. Preserve the involute,
# bearing and axial clearances exactly. Bake the dark root and recessed
# spoke ends into the existing pigments, including the distant profiles.
static func burnish(m: Metalwork, r: float, teeth: int, h: float):
	var unit := r/teeth
	for i in m.vertices.size():
		var p := m.vertices[i]
		var n := m.normals[i]
		var radial := Vector3(p.x,0,p.z)
		var d := radial.length()
		var ridge := smoothstep(r-2.5*unit,r+1.8*unit,d)
		var color := m.colors[i]
		if color.g>color.r: continue # Keep the enamel timing index distinct.
		var exposure := 1.0
		if absf(n.y)<0.01:
			var lip := clampf(p.y/h,-0.5,0.5)
			m.normals[i] = (n+UP*(lip*0.50)).normalized()
			exposure = (0.82+0.32*lip)*lerpf(0.82,1.08,ridge)
		elif n.y>0.99 and d>0.0:
			if d>r-3.6*unit and p.y<=0.51*h:
				m.normals[i] = (n+radial/d*lerpf(-0.065,0.17,ridge)).normalized()
				exposure = lerpf(0.73,1.09,ridge)
			else:
				m.normals[i] = (n+radial/d*0.085).normalized()
				if absf(p.y-0.4*h)<0.0001: exposure = lerpf(0.63,0.96,smoothstep(0.12,0.55,d/r))
		m.colors[i] = Color(color.r*exposure,color.g*exposure,color.b*exposure,color.a)

const Transmission = preload("res://kingdom.gd")
var pairs := []
var pair_phase := []
var engaged := -1
var mesh_offset := 0.0

static func mesh_phase(angle: float, phase: float, from: int, to: int) -> float:
	return Train.mesh_phase(angle,phase,from,to)

# Thin toothed races leave the building core and columns clear.
func cast_race(radius: float, teeth: int, tint: Color, detail := Metalwork.Detail.FULL) -> ArrayMesh:
	var rim := Metalwork.new(true)
	rim.rim(radius,teeth,0.12,tint,true,detail)
	var bore := radius*(1.0-3.65/teeth)
	rim.ring(bore,bore+0.04,0.06,0.036,EDGE,teeth*2)
	rim.bar(0,bore,radius,0.075,0.081,0.021,Color("58eee1"))
	return rim.bake()

# The output is suspended from a bridge until the lower arbor rises to
# its seat. Keep the middle of the mesh open to show the passing teeth.
const CLUTCH_Y := 0.496
const AXLE_SPAN := 1.44
var winding_idler: Node3D
var deck_pinion: Node3D

func shaft_bridge(parent,output: Vector3):
	for i in 2:
		var bearing := Metalwork.new(true)
		var bore := bore_radius(i==1)
		bearing.bushing(bore,0.165,BEARING_FLOOR+.011,0.022,Color(BRONZE),24)
		bearing.bushing(bore,0.130,0.858,0.006,EDGE,24,Metalwork.SEATED)
		bearing.bar(-PI/2,0.135,0.36,0.078,0.8445,0.019,BRASS)
		bearing.attach(parent,metal).position = output.slide(UP)+Vector3.BACK*AXLE_SPAN*i
	var bridge := Metalwork.new(true)
	bridge.bar(0,-0.044,AXLE_SPAN+0.044,0.092,0.839,0.04,Color(BRONZE))
	bridge.bar(0,0.04,AXLE_SPAN-0.04,0.043,0.861,0.004,EDGE)
	bridge.attach(parent,metal).position = output.slide(UP)+Vector3.LEFT*0.36

# The sliding pairs share two permanent arbors. Switching ratios can
# change the tooth phase of the new pair without moving either arbor.
var input_arbor: MeshInstance3D
var output_arbor: MeshInstance3D
var lower_bearing: MeshInstance3D
const INPUT_SEAT := .038
const BENCH_TOP := -.02
const DECK_TOP := .021
const BEARING_FLOOR := 0.833
const JOURNAL_GAP := 0.004

static func bore_radius(driver: bool) -> float:
	return .092 if driver else .074

func bridge_journal(parent: Node3D, position_on_deck: Vector3, driver: bool) -> MeshInstance3D:
	var m := Metalwork.new(true)
	# Allow for chord sag in the fixed 24-sided bore at every phase.
	var outer := bore_radius(driver)*cos(PI/24)-JOURNAL_GAP
	var shoulder := BEARING_FLOOR-.003
	var bronze := Color(BRONZE)
	var profile: Array
	if driver:
		# Pass through the silver idler, then widen in the gap below the driver.
		profile = [[.059,INPUT_SEAT,bronze],[.059,.357,bronze],[.095,.357,BRASS],
			[.095,.416,BRASS],[.077,.416,BRASS],[.077,shoulder,bronze]]
	else:
		profile = [[.055,CLUTCH_Y,bronze],[.055,shoulder,bronze]]
	profile.append([outer,shoulder,INK])
	profile.append([outer,OUTPUT_SEAT,BRASS])
	m.shell(profile,16)
	# One flush enamel sector makes the arbor's phase visible.
	var center := UP*OUTPUT_SEAT
	var inner := -1
	var rim := -1
	var face := -1
	for i in 16:
		var a := m.radial(TAU*i/16.,outer)
		var b := m.radial(TAU*(i+1)/16.,outer)
		inner = m.cap(center,center,center+b*.29,center+a*.29,UP,bronze,inner)
		face = m.cap(center+a*.29,center+b*.29,center+b*.87,center+a*.87,UP,INK if i==0 else EDGE,face)
		rim = m.cap(center+a*.87,center+b*.87,center+b,center+a,UP,bronze,rim)
	var part := m.attach(parent,metal)
	part.position = position_on_deck.slide(UP)
	part.set_meta("joint",true)
	return part

# A short thrust bearing between the idler and the rising support.
# The closed top carries the shaft. The stepped foot follows the plate.
func build_lower_bearing(parent: Node3D):
	var m := Metalwork.new(true)
	m.shell([[.153,0.,BRASS],[.153,.26,BRASS],[.129,.34,Color(BRONZE)],
		[.129,.73,INK],[.134,.80,BRASS],[.134,1.,BRASS]],24)
	m.bushing(.068,.134,.94,.12,EDGE,24,Metalwork.INLAY|Metalwork.SHAFT)
	for i in 24:
		var a := UP+m.radial(TAU*i/24.,.068)
		var b := UP+m.radial(TAU*(i+1)/24.,.068)
		m.prev_top = m.cap(UP,UP,b,a,UP,INK,m.prev_top)
	lower_bearing = m.attach(parent,metal)
	lower_bearing.set_meta("joint",true)
	lower_bearing.position = LIFT_AXIS

func gearbox(parent, origin):
	const WIND := Train.WINDING_TEETH
	var idler: Vector3 = origin + Vector3.FORWARD*(WIND.x+WIND.y)*0.047
	var fixed := mesh_phase(PI,0,WIND.x,WIND.y)
	var input := idler+UP*0.46
	var output := input+Vector3.FORWARD*AXLE_SPAN
	build_lower_bearing(parent)
	input_arbor = bridge_journal(parent,input,true)
	output_arbor = bridge_journal(parent,output,false)
	winding_idler = gear(parent,idler,WIND.y*0.047,WIND.y,false,Train.INPUT_RATIO,fixed,
		Color("bedce4"),true,true,0.,Vector2.ZERO,true)
	shaft_bridge(parent,output)
	for teeth in Transmission.PAIRS:
		var set_root := group(parent,Vector3.ZERO)
		set_root.set_meta("joint",true)
		var driver := gear(set_root,input,0.04*teeth.x,teeth.x,false,0,0,COPPER,true,
			false,0.,Vector2.ZERO,true)
		var driven := gear(set_root,output,0.04*teeth.y,teeth.y,false,0,0,BRASS,true,
			false,0.,Vector2.ZERO,true)
		# These two shafts are animated by the clutch, not the scenery clock.
		gears.resize(gears.size()-2)
		pairs.append([set_root,driver,driven])
		pair_phase.append(mesh_phase(PI,0,teeth.x,teeth.y))

func turn_shafts(input: float, output: float, fast: bool):
	var index := int(fast)
	if index != engaged:
		engaged = index
		pairs[0][0].visible = not fast
		pairs[1][0].visible = fast
		mesh_offset = output-input*Transmission.ratio(fast)
	input_arbor.rotation.y = fmod(input,TAU)
	output_arbor.rotation.y = fmod(-output,TAU)
	pairs[index][1].rotation.y = input_arbor.rotation.y
	pairs[index][2].rotation.y = fmod(pair_phase[index]-output+mesh_offset,TAU)

# Set each pinion half a tooth out of phase at the contact point.
func train(parent, pos, teeth: int, links: Array, pitch := 0.047):
	var phase := 0.0
	var speed := -1.0
	for link in links:
		var angle: float = link[0]
		var next: int = link[1]
		pos += ring_point(angle,pitch*(next+teeth))
		phase = mesh_phase(angle,phase,teeth,next)
		speed = -speed*teeth/next
		# Flanged bearing from the backing plate to just below the hub.
		var base: Vector3 = pos.slide(UP)
		drum(parent,base-UP*(JOURNAL_DEPTH/2),0.228,JOURNAL_DEPTH,BRONZE,0.175,16)
		drum(parent,base+UP*0.013,0.181,0.026,INK,-1,16)
		drum(parent,base+UP*0.029,0.142,0.006,GOLD,-1,16)
		# Slide over the standing axle. Only metal outside the bore
		# unfolds, so even the first visible collar clears the shaft.
		var wheel := gear(parent,pos,next*pitch,next,false,speed,phase,link[2],true,true,FLANK_BORE,Vector2(-JOURNAL_DEPTH-pos.y,.245))
		var contact: float = PICKUP[flank_wheels.size()%2]
		flank_slide.stroke(wheel,contact-.153,contact-.002,Vector3.ONE)
		flank_wheels.append(wheel)
		wheel.get_child(0).material_override = wheel_finish(next,pitch)
		flank_drives.append(gears.pop_back())
		teeth = next

func spire(parent, p, h, r) -> Node3D:
	var root := group(parent,p)
	drum(root,UP*h*0.5,r,h,"31495a",r*0.85,8).name = "Post"
	for f in [0.17,0.76,1.0]:
		drum(root,UP*h*f,r*1.1,r*0.3,GOLD,-1,8)
	drum(root,UP*(h+r*1.29),r*1.26,r*2.6,ROOF,0.012,8)
	drum(root,UP*(h+r*2.62),r*0.15,r*0.85,GOLD,-1,6)
	return root

func landscape():
	# Stacked, irregular contour plates, like layers of cut and patinated metal.
	for level in 4:
		var m := Metalwork.new(true)
		var points := []
		for i in 144:
			var a := TAU*i/144
			var radius := 5.05+0.47*sin(5*a)+0.24*sin(13*a)+0.11*cos(31*a)-level*0.27
			points.append(ring_point(a,minf(5.03,radius)))
		for i in 144:
			m.strip(points[i-1],points[i],0.16,-0.14+level*0.046,0.046,[Color("946539"),Color("376069"),Color("648378"),Color("395e59")][level])
		m.attach(deck,metal)
	for i in 34:
		var a := rng.randf_range(1.95,4.6)
		var p := ring_point(a,rng.randf_range(4.25,5.4))
		if absf(p.x)>1.9 or absf(p.x)<0.82 or p.length()>4.48:
			continue
		var h := rng.randf_range(0.45,1.65)
		if p.distance_to(Transmission.PLOTS[2]) < 1.61+0.56: continue
		drum(deck,p+UP*(h/2-0.1),0.56,h,"49616b",0.01,5)
		drum(deck,p+UP*(h*0.83-0.1),0.19,h*0.34,"c1bda3",0,5)

func path_point(a, y) -> Vector3:
	return ring_point(a,5.94,y-1.96)

var bench: Node3D
var deck: Node3D
const MILL_YAW := 0.32
const STARTER_DEPLOYED := 0.34
const LIFT_AXIS := Vector3(0,0,4.34-42*0.047)
var lift_column: Node3D
var winding_rail: Node3D
var village: Node3D
var wings: Node3D
var flank_wheels: Array[Node3D] = []
var flank_drives := []
var flank_finish := Finish.new()
var flank_slide := Assembly.new()
const FLANK_BORE := .072
const PICKUP := [0.36,0.46]
const TOOTH_HEIGHT := 0.15
const JOURNAL_DEPTH := 0.185
var upper: Node3D
var roof: Node3D

# Each feed turns with the central output. Bearing housings hide the
# bevel drive at the tower and the right-angle takeoff at the rim.
const FEED_Y := 0.12
func add_feed(source: Vector3, end: Vector3, site: int, delay: float):
	# Fit the shaft between the contour plate and the workshop floor.
	source.y = FEED_Y
	end.y = FEED_Y
	var axle := group(deck,source)
	axle.set_meta("joint",true)
	var frame := Basis.looking_at(end-source,UP,true)
	var length := source.distance_to(end)
	var m := Metalwork.new()
	for j in 8:
		var a := TAU*j/8
		m.bar(a,0.04,0.112,0.074,0.0,length,BRASS if j%2 else COPPER)
	for f in [-0.43,0,0.43]:
		m.ring(0,0.142,length*f,0.115,EDGE,16)
	# Permanent bearings sit on either side of the running shaft.
	for f in [-0.31,0.31]:
		m.ring(0.04,0.129,length*f,0.042,STEEL,12)
	var shell := m.attach(axle,metal)
	shell.scale = Vector3(0.60,1,0.60)
	shell.position.z = length/2
	shell.rotation.x = PI/2
	feeds.append([axle,frame,site,delay,end,source,length])

# Unbuilt workshops have an open bearing. The dropped copper gear
# seats there and spins up as the telescoping drive reaches the arbor.
func make_bearing(i: int, center: Vector3):
	var bed := group(deck,center)
	bed.set_meta("joint",true)
	# The center retracts inside the annulus. Leave the engraved ring
	# on its journal below the underside of the closing shutter.
	drum(bed,UP*0.065,0.646,0.13,BRONZE,-1,32)
	drum(bed,UP*0.15,0.63,0.04,DARK,-1,32)
	var lip := Metalwork.new(true)
	lip.ring(0.57,0.64,0.18,0.099,BRASS)
	lip.attach(bed,metal)
	var lock := joint(deck,center)
	var m := Metalwork.new(true)
	m.ring(0.66,1.08,0.073,0.104,Color(BRONZE))
	m.ring(0.67,1.05,0.14,0.03,Color(DARK))
	m.ring(0.96,1.02,0.161,0.012,EDGE)
	for j in 32:
		m.bar(j*TAU/32,0.7 if j%4==0 else 0.82,0.94,0.12 if j==0 else 0.04,0.1615,0.013,Color("54ebed") if j==0 else BRASS)
	m.attach(lock,metal)
	drum(bed,UP*0.21,0.057,0.12,GOLD,-1,12)
	Batch.bake_upright(bed)
	var insert := group(bed,UP*SEATED_Y)
	insert.set_meta("joint",true)
	gear(insert,Vector3.ZERO,0.46,16,false,0,0,COPPER)
	# This fixed journal spans the seam between the sinking socket
	# and the rising foundation. The shaft travels inside its bore.
	var aim: Vector3 = (Transmission.PLOTS[3]-center).normalized()
	var casting := Metalwork.new()
	for band in [[-0.09,0.04,0.151,EDGE],[0.055,0.25,0.138,Color(DARK)],
			[0.20,0.04,0.158,BRASS],[0.245,0.05,0.148,Color(BRONZE)]]:
		# The flat sole rests on the upper contour plate.
		for j in 20:
			var p := casting.radial(TAU*j/20,band[2])
			var q := casting.radial(TAU*(j+1)/20,band[2])
			p.z = minf(p.z,FEED_Y-0.021)
			q.z = minf(q.z,FEED_Y-0.021)
			casting.strip(p,q,0.094,band[0],band[1],band[3])
	# Side cheeks tie the housing to the socket below the shutter.
	for side in [-1,1]:
		casting.bar(side*PI/2,0.10,0.139,0.092,-0.165,0.134,BRASS)
	var journal := casting.attach(deck,metal)
	journal.set_meta("joint",true)
	journal.position = center+aim*1.33+UP*FEED_Y
	journal.basis = Basis.looking_at(aim,UP,true)*Basis(Vector3.RIGHT,PI/2)
	mounts[i] = [bed,insert,journal,lock]

func sample_collar(id: int, t: float, staged: bool, angle: float):
	var collar := sites[id].get_node_or_null("SocketCollar") as MeshInstance3D
	if t>SEATED and (t<COVERED or staged):
		if not collar:
			var rim := Metalwork.new(true)
			rim.ring(WELL_RADIUS,1.43,PLINTH_HEIGHT/2,PLINTH_HEIGHT,Color(BRONZE),12)
			collar = rim.attach(sites[id],metal)
			collar.name = "SocketCollar"
			var shutter := Metalwork.new()
			shutter.ring(0.001,WELL_RADIUS,(LID_BOTTOM+PLINTH_HEIGHT)/2,PLINTH_HEIGHT-LID_BOTTOM,Color(BRONZE),12)
			shutter.attach_folded(collar,metal,collar,WELL_RADIUS)
			# The lock sinks under the lid. Its outer index is keyed to
			# the same shaft and withdraws flush with the plinth.
			var indices := Metalwork.new(true)
			for j in 24:
				indices.bar(j*TAU/24,1.21,1.36,0.15 if j==0 else 0.038,0.0125,0.025,Color("54ebed") if j==0 else BRASS)
			var dial := indices.attach(collar,metal)
			dial.position.y = PLINTH_HEIGHT
		collar.scale.y = maxf(0.001,smoothstep(SEATED,RECESSED,t))
		var lid := collar.get_child(0) as MeshInstance3D
		var dial := collar.get_child(1) as MeshInstance3D
		dial.visible = t<COVERED
		dial.rotation.y = angle-sites[id].rotation.y
		dial.scale.y = maxf(0.001,1.0-smoothstep(0.245,COVERED,t))
		lid.visible = t>RECESSED
		if lid.visible: lid.set_blend_shape_value(0,1.0-smoothstep(RECESSED,COVERED,t))
	elif collar:
		collar.free()

func update_bearings(state):
	for i in mounts:
		var bed: Node3D = mounts[i][0]
		var insert: Node3D = mounts[i][1]
		var active: bool = state.jobs.has(i) and not state.levels[i]
		var t: float = state.progress(i) if active else state.seated[i]/state.seat_limit(i)*state.SEAT_LIMIT
		var lock: Node3D = mounts[i][3]
		bed.visible = not state.levels[i] and (state.available(i) or active) and t<COVERED
		lock.visible = bed.visible
		lock.rotation.y = -maxf(0.0,t-state.SEAT_LIMIT)*state.seat_limit(i)/state.SEAT_LIMIT
		sample_collar(i,t if not state.levels[i] else 0.0,not active,lock.rotation.y)
		mounts[i][2].visible = bed.visible or active or state.levels[i]>0 or state.seated[i]>0
		if not state.levels[i]:
			insert.rotation.y = -(t*state.jobs[i].angle if active else state.seated[i])
		if not bed.visible: continue
		# Telescope the bearing into the well. Keep the working face
		# above the contour plate while the cover closes overhead.
		bed.scale.y = lerpf(1.0,0.32,smoothstep(state.SEAT_LIMIT,RECESSED,t))
		bed.position.y = (1.0-bed.scale.y)*0.021
		var staged: bool = state.workshop_order==i or state.seated[i]>0
		insert.visible = active or staged
		var prefit: bool = staged or (active and state.jobs[i].get("prefit",false))
		insert.position.y = SEATED_Y if prefit else SEATED_Y+0.42*(1.0-smoothstep(0.0,0.055,t))

func drive_feeds(state):
	var input := deck_angle(state)
	for feed in feeds:
		var shaft: Node3D = feed[0]
		var site: int = feed[2]
		var extent := 1.0
		var turn: float = input+state.feed_phase[site]
		shaft.position = feed[5]
		if not state.levels[site]:
			var active: bool = state.jobs.has(site)
			var t: float = state.progress(site) if active else 0.0
			var start: float = feed[3]
			if start==0.0:
				# The shaft reaches the journal lip at the hand stop. Only
				# extend beneath the foundation once the bearing has sunk.
				var stop: float = 1.0-(BEARING_RADIUS-FEED_INSET)/feed[6]
				if not active:
					turn = state.seated[site]
					t = turn/state.seat_limit(site)*state.SEAT_LIMIT
				extent = stop*minf(1,t/state.SEAT_LIMIT)+(1-stop)*smoothstep(COVERED,0.31,t)
				# A hand-cranked section telescopes out of its own socket.
				# Keep that end fixed if the motor takes over mid-stroke.
				if extent<stop and (not active or state.jobs[site].get("prefit",false)):
					shaft.position += (feed[4]-feed[5])*(stop-extent)
			else:
				extent = smoothstep(start,start+0.09,t)
		shaft.visible = extent>0.001
		if shaft.visible:
			shaft.basis = feed[1]*Basis(Vector3.BACK,fmod(turn,TAU))*Basis.from_scale(Vector3(1,1,extent))

const LAMP_RADIUS := 0.09
const LAMP_ANGLES := [45,35,25,-25,-35,-45]
var lamps := MultiMesh.new()
var last_charge := -1.0

func lamp_center(i: int) -> Vector3:
	return ring_point(deg_to_rad(LAMP_ANGLES[i]),2.72,0.051)

func build_lamps():
	for i in LAMP_ANGLES.size():
		var p := lamp_center(i)
		drum(bench,p-UP*0.046,LAMP_RADIUS,0.054,GOLD,-1,10)
		drum(bench,p-UP*0.014,0.074,0.012,DARK,-1,10)
	var lens := drum(bench,Vector3.ZERO,0.063,0.021,LIT,-1,10)
	lamps.mesh = lens.mesh
	lamps.transform_format = MultiMesh.TRANSFORM_3D
	lamps.instance_count = LAMP_ANGLES.size()
	lamps.visible_instance_count = 0
	var bank := MultiMeshInstance3D.new()
	bank.multimesh = lamps
	bank.set_meta("joint",true)
	bank.material_override = lens.material_override
	bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bench.add_child(bank)
	lens.free()

# Tap commands commit immediately for saves. Play the remaining motion at
# a bounded rate, braking to rest over the last half click. Integrate the
# constant-speed and constant-deceleration legs across frame boundaries.
const TAP_SPEED := Transmission.TAP_SPEED

var tap_target := -INF

func taps_pending() -> bool:
	return tap_target>crank_angle

# Spend only the time needed to reach the last tap. The motor can take
# the rest of this frame if the player has already fitted the mill.
func sample_taps(dt: float) -> float:
	var left := tap_target-crank_angle
	var brake := Transmission.CLICK*0.5
	var cruise := maxf(0,left-brake)/TAP_SPEED
	if dt<cruise:
		crank_angle += TAP_SPEED*dt
		return 0
	var duration := cruise+sqrt(minf(left/brake,1.0))*2*brake/TAP_SPEED
	var remaining := maxf(0,duration-dt)*TAP_SPEED/(2*brake)
	crank_angle = tap_target-brake*remaining*remaining
	return maxf(0,dt-duration)

# A drag takes physical control of already booked travel. Backing up
# passes free ratchet teeth without losing or gaining any shaft travel.
func take_taps(state, travel: float) -> float:
	var held := maxf(crank_angle,pawl_contact)
	var next := crank_angle+travel
	if next<held:
		var skipped: float = floorf((held-next+0.00001)/state.PAWL_PITCH)*state.PAWL_PITCH
		pawl_contact = held-skipped
		tap_target -= skipped
		state.crank -= skipped
	crank_angle = minf(next,tap_target)
	return maxf(0,next-tap_target)

# Starter taps are credited on input. The rendered pawl can still be
# taking up slack, which never counts as shaft rotation.
func pending_input() -> float:
	return Train.INPUT_RATIO*maxf(0,tap_target-maxf(crank_angle,pawl_contact))

func starter_slack(state) -> float:
	return maxf(0,pawl_contact-crank_angle) if taps_pending() else state.crank_slack

func starter_clicks(state) -> int:
	return floori(starter_credit(state)+0.00001)

func starter_credit(state) -> float:
	var owed := pending_input()/Train.INPUT_RATIO
	var clicks: float = state.brass/state.starter_value()+state.stroke/state.CLICK
	if not state.starting() or not state.accepts_wind(): clicks = ceilf(state.cost(0)/state.starter_value())
	return maxf(0,clicks-owed/state.CLICK)

# The pawl holds forward travel when the handle reverses. Scale the
# area of the next lens with partial credit, including later-era bonuses.
func light_lamps(state):
	var charge := 1.0
	if state.starting() or taps_pending():
		var clicks := starter_credit(state)
		var value: float = state.starter_value()
		var price: float = state.cost(0)
		var paid := minf(price,floorf(clicks)*value)
		charge = (paid+minf(price-paid,value)*fmod(clicks,1.0))/price
	if charge==last_charge: return
	last_charge = charge
	var fill := charge*lamps.instance_count
	# Projecting the pointer can leave a subpixel remainder at a click.
	if absf(fill-roundf(fill))<0.00001: fill = roundf(fill)
	lamps.visible_instance_count = ceili(fill)
	for i in lamps.visible_instance_count:
		var r := sqrt(minf(1,fill-i))
		lamps.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(r,1,r)),lamp_center(i)))

# The platform expands about the input pinion. The lower column meets
# the underside of the retracting plate, then the rail above it.
func build_winding_lift():
	lift_column = group(self,LIFT_AXIS)
	lift_column.set_meta("joint",true)
	drum(lift_column,UP*0.06,0.41,0.12,BRONZE,-1,24)
	drum(lift_column,UP*0.15,0.36,0.06,GOLD,-1,24)
	drum(lift_column,UP*0.36,0.30,0.36,DARK,-1,24)
	for i in 12:
		var a := TAU*i/12
		box(lift_column,ring_point(a,0.31,0.36),Vector3(0.06,0.36,0.03),GOLD).rotation.y = a
	drum(lift_column,UP*0.57,0.36,0.06,GOLD,-1,24)
	drum(lift_column,UP*0.76,0.22,0.32,BRONZE,-1,24)
	drum(lift_column,UP*0.96,0.32,0.08,GOLD,-1,24)
	Batch.bake_upright(lift_column)
	winding_rail = group(self,LIFT_AXIS)
	winding_rail.set_meta("joint",true)
	# Leave the underside of the suspended output free for the rising arbor.
	var length := 42*0.047
	for z in [0.0,length]:
		drum(winding_rail,Vector3(0,0.5,z),0.32,1.0,DARK,-1,24)
		for h in [0.12,0.88]:
			drum(winding_rail,Vector3(0,h,z),0.34,0.12,GOLD,-1,24)
	for x in [-0.12,0.12]:
		box(winding_rail,Vector3(x,0.5,length/2),Vector3(0.11,0.56,length-0.54),BRONZE)
	Batch.bake_upright(winding_rail)

const KEEL_Y := -2.14

# The pitch radius of a large race can fill the screen while its
# individual tooth flanks are still too small to resolve. Switch all
# races with a given pitch together. The module is twice this unit.
const RACE_UNIT_PX := 1.4

func mount_race(parent: Node3D, style: StringName, unit: float, build: Callable):
	var key := [style,unit]
	if not wheel_meshes.has(key):
		var id := "race_%s_%d_"%[style,roundi(unit*1e6)]
		wheel_meshes[key] = [Library.lookup(id+"near",build.bind(Metalwork.Detail.FULL)),Library.lookup(id+"far",build.bind(Metalwork.Detail.DISTANT))]
	var part := MeshInstance3D.new()
	part.material_override = metal
	parent.add_child(part)
	register_wheel(part,wheel_meshes[key],unit,RACE_UNIT_PX)

func cast_distribution(detail: int) -> ArrayMesh:
	var race := Metalwork.new(true)
	var radius: float = districts.RACE_TEETH*districts.PITCH
	race.rim(radius,districts.RACE_TEETH,districts.FACE,BRASS,true,detail)
	# The 144-sided lining spans the 288-sided bore at its midpoints.
	var lining: float = (radius-3.65*districts.PITCH)/cos(PI/144)
	race.ring(5.08,lining,0,0.076,INK,144)
	for i in 72:
		race.bar(i*TAU/72,5.09,5.23,0.067,0.043,0.016,EDGE if i%6==0 else COPPER)
	return race.bake()

func build_handwheel(movement: Node3D, origin: Vector3):
	const TEETH := Train.WINDING_TEETH.x
	const UNIT := .047
	const PITCH := TEETH*UNIT
	handwheel = gear(movement,origin,PITCH,TEETH,false,-1,0,BRASS,true,true)
	handwheel.get_child(0).material_override = wheel_finish(TEETH,UNIT)

# One material per cutter. Both winding trains share their 16-tooth finish.
var wheel_finishes := {}

func wheel_finish(teeth: int, unit: float) -> ShaderMaterial:
	var key := Vector2(teeth,unit)
	if not wheel_finishes.has(key):
		var pitch := teeth*unit
		var enamel := ShaderMaterial.new()
		enamel.shader = preload("res://handwheel.gdshader")
		enamel.set_shader_parameter("use_mesh_color",true)
		enamel.set_shader_parameter("polish",.79)
		enamel.set_shader_parameter("pitch",pitch)
		enamel.set_shader_parameter("thickness",gear_height(pitch))
		enamel.set_shader_parameter("teeth",float(teeth))
		enamel.set_shader_parameter("flank_widths",Vector3(
			Metalwork.half_width(teeth,pitch,pitch-2.5*unit),
			Metalwork.half_width(teeth,pitch,pitch),
			Metalwork.half_width(teeth,pitch,pitch+2.*unit)))
		wheel_finishes[key] = enamel
	return wheel_finishes[key]

func terrain():
	bench = group(self,Vector3(0,0,3.02))
	for l in [[-0.64,2.69,0.62,DARK],[-0.35,2.91,0.12,GOLD],[-0.21,2.87,0.23,BRONZE],[-0.07,2.85,0.1,"294551"]]:
		drum(bench,UP*l[0],l[1],l[2],l[3],-1,128)
	for i in 36:
		var a := TAU*i/36
		box(bench,ring_point(a,2.76,-0.03),Vector3(0.055,0.05,0.15),GOLD).rotation.y = a
	# The starter plate carries two sockets and an engraved scale.
	var etching := Metalwork.new(true)
	etching.ring(2.58,2.62,-0.009,0.025,BRASS,128)
	etching.ring(2.82,2.88,-0.009,0.025,BRASS,128)
	for i in 120:
		var a := i*TAU/120
		var mark := ring_point(a,2.69)
		var clear := true
		for j in LAMP_ANGLES.size():
			if mark.distance_to(lamp_center(j).slide(UP))<LAMP_RADIUS+0.02:
				clear = false
				break
		if clear: etching.bar(a,2.63,2.69,0.027,-0.01,0.03,EDGE)
	# Matched compass roses flank the input gears.
	for side in [-1,1]:
		var rose := Metalwork.new(true)
		var brass := Color("ad874c")
		rose.ring(0,0.51,0.003,0.006,INK,64)
		rose.ring(0.49,0.51,0.011,0.01,brass,64)
		rose.ring(0.365,0.378,0.011,0.01,brass,64)
		for j in 32:
			var a := TAU*j/32
			rose.bar(a,0.405 if j%4==0 else 0.442,0.475,0.018,0.011,0.01,brass)
		for j in 8:
			var a := TAU*j/8
			var center := UP*0.015
			var tip := center+rose.radial(a,0.34 if j%2==0 else 0.233)
			var left := center+rose.radial(a-PI/8,0.102)
			var right := center+rose.radial(a+PI/8,0.102)
			var fold := center+rose.radial(a,0.093)+UP*0.038
			rose.quad(center,fold,tip,left,brass)
			rose.quad(center,right,tip,fold,COPPER.darkened(0.12))
		rose.attach(bench,metal).position=Vector3(1.34*side,-0.019,-1.32)
	etching.attach(bench,metal)
	for side in [-1,1]:
		var p := Vector3(1.88*side,0.01,0)
		drum(bench,p,0.74,0.1,GOLD,-1,64)
		drum(bench,p+UP*0.06,0.67,0.07,DARK,-1,64)
		for j in 10:
			drum(bench,p+ring_point(j*TAU/10,0.62,0.12),0.035,0.045,GOLD,-1,6)
		if side == 1:
			spare = gear(bench,p+UP*0.19,0.46,16,false,0.0,0,COPPER,false,false,ROOF_BORE)
			drum(bench,p+UP*0.23,0.041,0.27,BRONZE,-1,8)
		else:
			# Outline the actual loose gear with a narrow clearance at
			# the tips. The arbor remains in place when the part seats.
			var die := Metalwork.new(true)
			var shoulder := Color("b68d59")
			for j in 16:
				var a := TAU*j/16
				var pitch := TAU/16
				var edges := [Vector2(-0.5,0.423),Vector2(-0.365,0.423),
					Vector2(-0.188,0.54),Vector2(0.188,0.54),Vector2(0.365,0.423),Vector2(0.5,0.423)]
				for k in 5:
					var u: Vector2 = edges[k]
					var v: Vector2 = edges[k+1]
					var b := die.radial(a+pitch*u.x,u.y)
					var c := die.radial(a+pitch*v.x,v.y)
					var lift := UP*0.026
					die.quad(b+lift,c+lift,c.normalized()*0.566+lift,b.normalized()*0.566+lift,shoulder)
					die.quad(b,b+lift,c+lift,c,INK)
					die.quad(b.normalized()*0.566+lift,c.normalized()*0.566+lift,c.normalized()*0.566,b.normalized()*0.566,INK)
			die.ring(0.15,0.18,0.005,0.01,EDGE,32)
			die.ring(0.282,0.296,0.005,0.01,BRASS,48)
			die.attach(bench,metal).position=p+UP*0.095
			drum(bench,p+UP*0.23,0.041,0.27,BRONZE,-1,8)
	# The boss and the rail share their top plane at deployment.
	drum(bench,LIFT_AXIS-bench.position+UP*BENCH_TOP*.5,.18,-BENCH_TOP,BRONZE)
	drum(bench,Vector3(0,0.026,-2.1),0.74,0.1,BRONZE,-1,64)
	build_winding_lift()
	build_lamps()
	bench.set_meta("joint",true)
	Batch.bake_upright(bench)
	for part in bench.get_children():
		if part is MeshInstance3D and part.material_override==Batch.painted:
			part.material_override = ShaderMaterial.new()
			part.material_override.shader = preload("res://bench_plate.gdshader")
			part.material_override.set_shader_parameter("painted_batch",true)
			part.material_override.set_shader_parameter("boss_z",LIFT_AXIS.z-bench.position.z)
	deck = group(self,Vector3.ZERO)
	deck.set_meta("joint",true)
	village = group(self,Vector3.ZERO)
	village.set_meta("joint",true)
	wings = group(self,Vector3.ZERO)
	wings.set_meta("joint",true)
	drum(deck,UP*(KEEL_Y+1.58/2),4.85,1.58,DARK,5.94,80)
	drum(deck,UP*-0.42,6.14,0.48,"183843",-1,96)
	var plate := Metalwork.new(true)
	for layer in [[5.83,6.24,-0.88,0.16,COPPER],[5.9,6.21,-0.63,0.09,BRASS],[5.9,6.25,-0.21,0.08,EDGE],[5.54,6.18,-0.166,0.026,INK],[5.61,5.7,-0.149,0.012,BRASS],[6.14,6.22,-0.149,0.012,BRASS]]:
		plate.ring(layer[0],layer[1],layer[2],layer[3],layer[4],120)
	# In the opening view the two spans run between the enamel marks
	# on the crank and its first flank gear. See tests/starter_motion.gd.
	var azimuth := 0.270
	var seats := [azimuth]
	for region in range(1,6):
		var center := districts.location(region)
		seats.append(atan2(center.x,center.z))
	for i in 180:
		var angle := TAU*i/180
		var clear := true
		for seat in seats:
			if absf(angle_difference(angle,seat))<0.13:
				clear = false
				break
		if clear: plate.bar(angle,5.78 if i%5 == 0 else 5.96,6.12,0.064 if i%5 == 0 else 0.025,-0.148,0.01,EDGE)
	for i in 72:
		plate.bar(TAU*i/72,5.87,6.3,0.28,-0.45,0.27,BRASS)
		plate.bar(TAU*i/72,5.32,5.97,0.16,-1.08,0.32,STEEL)
	plate.attach(deck,metal)
	landscape()
	quarter(village,2)
	var movement := group(self,Vector3.ZERO)
	var origin := Vector3(0,0.16,4.34)
	handle = group(movement,origin+UP*0.22)
	handle.set_meta("joint",true)
	# A stepped boss sits on the input arbor. Keep the entire throw
	# inside the clearance circle of the larger 24-tooth speed gear.
	drum(handle,UP*0.04,0.176,0.086,BRONZE,-1,16)
	box(handle,Vector3(GRIP.x*0.5,0.08,0),Vector3(GRIP.x,0.085,0.146),BRONZE)
	box(handle,Vector3(GRIP.x*0.5,0.124,0),Vector3(0.49,0.012,0.057),GOLD)
	drum(handle,UP*0.118,0.135,0.057,GOLD,-1,12)
	drum(handle,UP*0.152,0.088,0.032,DARK,-1,8)
	box(handle,UP*0.169,Vector3(0.12,0.01,0.024),CREAM)
	drum(handle,GRIP-UP*0.132,0.141,0.132,BRONZE,-1,16)
	drum(handle,GRIP-UP*0.043,0.115,0.084,DARK,-1,16)
	drum(handle,GRIP,0.145,0.052,GOLD,-1,16)
	drum(handle,GRIP+UP*0.03,0.111,0.026,LIT,-1,16)
	Batch.bake_upright(handle)
	distribution = group(deck,UP*districts.RACE_Y)
	distribution.set_meta("joint",true)
	mount_race(distribution,"main",districts.PITCH,cast_distribution)
	# The belt drives the front pinion above the plate.
	race_driver = districts.pinion(self,deck,ring_point(azimuth,1))
	race_phase = mesh_phase(azimuth,0,districts.RACE_TEETH,districts.PINION_TEETH)
	# Seats are cast into the deck. Only the front input is fitted at
	# first, leaving the five outboard journals ready for their pinions.
	for i in 6:
		var p: Vector3 = race_driver.position.slide(UP) if i==0 else districts.location(i).slide(UP).normalized()*districts.HUB_DISTANCE
		drum(deck,p-UP*0.29,0.57,0.24,DARK,0.745,32)
		drum(deck,p-UP*0.192,0.77,0.06,BRONZE,-1,32)
		drum(deck,p-UP*0.153,0.73,0.016,DARK,-1,32)
		drum(deck,p+UP*((districts.PIN_SEAT-0.145)/2),0.194,districts.PIN_SEAT+0.145,GOLD,-1,12)
	var core: Vector3 = Transmission.PLOTS[3]+UP*0.19
	var socket := group(deck,core)
	drum(socket,-UP*0.12,1.79,0.24,DARK,-1,48)
	drum(socket,UP*0.022,1.59,0.04,BRONZE,-1,48)
	drum(socket,UP*0.07,1.41,0.075,DARK,-1,48)
	# A second pinion, keyed below the change gears, drives the
	# central wheel without changing center distance on a shift.
	var output := LIFT_AXIS+UP*TAKEOFF_Y+Vector3.FORWARD*AXLE_SPAN
	deck.add_child(belt)
	belt.build(self,output.slide(UP)+UP*OUTPUT_SEAT,race_driver.position.slide(UP)+UP*districts.PIN_TOP)
	var pitch := (output.z-core.z)/58.0
	# The raised timing mark must pass below the 24T driver. Shallow
	# faces retain the same pitch and enamel profile in both LODs.
	deck_pinion = gear(deck,output,18*pitch,18,false,0,0,STEEL,true,false,0.,
		Vector2(-TAKEOFF_Y,CLUTCH_Y-TAKEOFF_Y))
	gears.pop_back()
	core_wheel = gear(socket,UP*0.20,40*pitch,40,false,0,0,COPPER,true)
	gears.pop_back()
	for i in 3: build_takeoff(i,pitch)
	for i in 4:
		var terminal: Vector3 = (Transmission.PLOTS[i] if i<3 else VILLAGE_CENTER)+UP*0.19
		var bearing := (terminal-core).normalized()
		add_feed(core+bearing*1.64,terminal-bearing*FEED_INSET,i if i<3 else 1,[0.28,0.0,0.0,0.36][i])
		if i in [1,2]: make_bearing(i,terminal.slide(UP))
	build_handwheel(movement,origin)
	for sign_x in [-1,1]:
		train(wings,origin,Train.WINDING_TEETH.x,[[1.88*sign_x,16,COPPER],[1.94*sign_x,16,BRASS]])
	# A loaded city can start with the first lift already complete.
	flank_slide.sample(1.)
	gearbox(movement,origin)
	for x in [-1,1]:
		for j in 2:
			spire(village,Vector3(x*4.65,-0.1,-1.28+j*0.69),0.73+j*0.32,0.18)
		for z in [0.5,2.25]:
			var lamp := Vector3(x*1.18,0,z)
			drum(deck,lamp+UP*0.48,0.06,0.96,DARK)
			drum(deck,lamp+UP*0.98,0.12,0.29,LIT,0.15,6)
			drum(deck,lamp+UP*1.22,0.2,0.2,ROOF,0,6)
	# Raised bridges clear the running wheels beneath the automatons.
	for i in 76:
		var a := TAU*i/76
		var p := path_point(a,0.21)
		var tangent := path_point(a+0.01,0.21)-p
		box(deck,p,Vector3(tangent.length()*8.3,0.068,0.245),"9d623b" if i%4 else GOLD).rotation.y = atan2(-tangent.z,tangent.x)
		if i%4 == 0:
			var brace := p.slide(UP).normalized()*0.32
			drum(deck,p+UP*0.4-brace,0.06,0.87,BRONZE,-1,8)
			box(deck,p-brace*0.5-UP*0.06,Vector3(0.084,0.072,0.42),GOLD).rotation.y=a

	Batch.bake_upright(deck)
	for part in deck.get_children():
		if part is MeshInstance3D and part.material_override==metal:
			part.material_override = metal.duplicate()
			part.material_override.set_shader_parameter("deck_light",true)
	Batch.bake_upright(village)
	Batch.bake_upright(wings)

# All tower heights are measured from the upper face of the drive
# housing. Its output gear stays below the first platform.
var footings: Node3D
var platform: Node3D
var columns: Node3D
var galleries: Node3D
var drum_wall: Node3D
var cover: Node3D
var bell_insert: Node3D
var bell_ring: Node3D
const BELL_RING_RADIUS := 1.43
const BELL_RING_FACE := 0.085
const CROWN_HEIGHT := 5.73
const BELL_SEAT := CROWN_HEIGHT+0.16
var faces := []
var cornice: Node3D
const BELL_TIERS := [0.34,1.80,0.48]
const LID_FACE := 1.774

func yoke_center(height: float) -> Vector3:
	return roof.to_global(UP*(BELL_TIERS[0]+height*LID_FACE))

var tiers := []
var finial: Node3D
const LOWER_SPAN := 1.92
const DIAL_SPAN := 2.32

func joint(parent: Node3D, pos: Vector3) -> Node3D:
	var node := group(parent,pos)
	node.set_meta("joint",true)
	return node

# An enamel register covers the bearing until the next stage is fitted.
# Its 36 divisions share the winding gear's six-click cadence.
func register(parent: Node3D, height: float) -> Node3D:
	var plate := joint(parent,UP*height)
	var m := Metalwork.new(true)
	m.ring(0,1.40,0.008,0.018,INK,48)
	for r in [0.38,0.94,1.34]:
		m.ring(r-0.022,r,0.027,0.02,BRASS,48)
	for j in 36:
		var a := j*TAU/36
		m.bar(a,1.01 if j%3==0 else 1.16,1.28,0.043,0.031,0.026,EDGE)
		if j%3==0:
			m.bar(a,0.41,0.88,0.046,0.034,0.03,COPPER,0.18)
	m.ring(0.11,0.28,0.032,0.034,EDGE,24)
	m.ring(0,0.10,0.037,0.044,Color("58eee1"),12)
	m.attach(plate,metal)
	return plate

var tower_axle: Node3D
var tower_pins: Array[Node3D] = []
var tower_rings: Array[Node3D] = []
var tower_offsets := PackedFloat64Array()

# Keep the pitch distance fixed as the galleries telescope. Each pinion
# slides on the same keyed shaft. The crown uses a finer tooth pitch.
func tower_mesh(parent: Node3D, height: float, tint: Color):
	var pair: Vector2i = Train.TOWER_PAIRS[tower_pins.size()]
	var axis := tower_axle.position
	var unit := axis.length()/(pair.x+pair.y)
	var pin := joint(parent,axis+UP*height)
	var radius := unit*pair.x
	var part := MeshInstance3D.new()
	var variants := [cast_race(unit*pair.y,pair.y,tint),
		cast_race(unit*pair.y,pair.y,tint,Metalwork.Detail.DISTANT)]
	# Switch the flanks at the same screen density as the matching pinion.
	register_wheel(part,variants,radius)
	part.material_override = metal
	var ring := joint(parent,UP*height)
	ring.add_child(part)
	var wheel := MeshInstance3D.new()
	register_wheel(wheel,[cast_wheel(radius,pair.x,0.10,STEEL,true,true,false,false,0.045),
		cast_wheel(radius,pair.x,0.10,STEEL,true,true,true,false,0.045)],radius)
	wheel.material_override = metal
	pin.add_child(wheel)
	tower_pins.append(pin)
	tower_rings.append(ring)
	tower_offsets.append(mesh_phase(atan2(-axis.x,-axis.z),takeoffs[0].idler_phase,pair.x,pair.y))

func drive_tower(train: Train):
	var angle: float = takeoffs[0].idler_phase+motion*train.speeds[Train.IDLER]
	tower_axle.rotation.y = fmod(angle,TAU)
	for i in tower_pins.size():
		tower_pins[i].rotation.y = tower_axle.rotation.y
		tower_rings[i].rotation.y = fmod(tower_offsets[i]+motion*train.speeds[Train.TOWER+i],TAU)

func tower(pos):
	citadel = joint(self,pos)
	footings = joint(citadel,UP*0.21)
	drum(citadel,UP*0.57,0.14,0.16,GOLD,-1,16)
	# Gap the footings around the output pinion and the three idlers.
	for degrees in [-159,-125,-94,-40,36,126,152,180]:
		var foot := ring_point(deg_to_rad(degrees),1.83)
		drum(footings,foot+UP*0.215,0.083,0.43,BRONZE,-1,8)
		drum(footings,foot+UP*0.37,0.116,0.055,GOLD,-1,8)
	platform = joint(citadel,UP*0.64)
	drum(platform,UP*0.17,1.87,0.34,DARK,-1,24)
	drum(platform,UP*0.36,1.72,0.09,GOLD,-1,24)
	drum(platform,UP*0.48,1.58,0.18,BRONZE,-1,24)
	var idler: Node3D = takeoffs[0].idler
	var axis := (idler.global_position-citadel.global_position).slide(UP)
	tower_axle = joint(platform,axis)
	var shaft := Metalwork.new(true)
	shaft.ring(0,0.045,0.495,0.99,BRONZE,12)
	shaft.ring(0,0.069,0.995,0.01,GOLD,12)
	shaft.attach(tower_axle,metal)
	tower_mesh(platform,0.72,COPPER)
	columns = joint(platform,UP*0.57)
	drum(columns,UP*LOWER_SPAN/2,0.85,LOWER_SPAN,DARK,-1,12)
	for i in 12:
		var a := (i+0.5)*TAU/12
		var col := group(columns,ring_point(a,1.32))
		drum(col,UP*LOWER_SPAN/2,0.08,LOWER_SPAN,BRONZE,-1,8)
		for y in [0.07,0.31,1.61,1.85]:
			drum(col,UP*y,0.116,0.10,GOLD,-1,8)
		drum(columns,ring_point(a+PI/12,0.86,LOWER_SPAN/2),0.065,1.6,LIT,-1,6)
	galleries = joint(platform,Vector3.ZERO)
	drum(galleries,UP*0.06,1.62,0.12,ROOF,-1,24)
	tower_mesh(galleries,-0.11,BRASS)
	drum(galleries,Vector3(0,0.06,1.86),0.048,0.59,GOLD,-1,12).rotation.x = PI/2
	pendulum = joint(galleries,Vector3(0,0.06,2.12))
	drum(pendulum,-UP*0.55,0.042,1.17,GOLD)
	gear(pendulum,-UP*1.1,0.38,16,true)
	cornice = joint(galleries,UP*0.12)
	cover = register(cornice,0.16)
	bell_insert = joint(cover,UP*0.16)
	gear(bell_insert,Vector3.ZERO,0.46,16,false,0,0,COPPER)
	Batch.bake_upright(bell_insert)
	# Inside the corner turrets (1.58 - 0.106 * 1.1), outside the
	# 1.40 register. The blue index sits on the same rotating carrier.
	bell_ring = joint(cornice,UP*0.16)
	var band := Metalwork.new(true)
	band.ring(1.408,1.455,0.025,0.05,BRASS,96)
	for i in range(1,48):
		band.bar(i*TAU/48,1.412,1.45,0.038 if i%4 else 0.075,0.055,0.01,EDGE if i%4 else Color("56ebee"))
	band.bar(0,1.41,1.452,0.22,0.0675,0.035,Color("56ebee"))
	band.attach(bell_ring,metal)
	upper = joint(galleries,UP*0.12)
	drum_wall = joint(upper,Vector3.ZERO)
	drum(drum_wall,UP*DIAL_SPAN/2,1.26,DIAL_SPAN,DARK,-1,12)
	drum(cornice,UP*0.098,1.55,0.124,BRONZE,-1,24)
	var bell_race := joint(cornice,Vector3.ZERO)
	drum(bell_race,UP*0.018,1.79,0.036,GOLD,-1,48)
	tower_mesh(bell_race,0.111,BRASS)
	for j in 12:
		if j%3==1: continue
		drum(bell_race,ring_point((j+0.5)*TAU/12,1.62,0.13),0.056,0.19,LIT,0,6)
	Batch.bake_upright(bell_race)
	for i in 4:
		var face := joint(upper,Vector3.ZERO)
		faces.append(face)
		face.rotation.y = i*PI/2
		var dial := group(face,Vector3.ZERO)
		dial.rotation.x = PI/2
		drum(dial,Vector3.ZERO,1.15,0.18,DARK,-1,48)
		var bezel := Metalwork.new()
		# The plate extends out to 1.15 and up to 0.09. It covers
		# the backs of the outer band and the inner lip. The two
		# bands seal the ivory chapter ring and its ticks from behind.
		var seated := 0 if Metalwork.full_castings else Metalwork.SEATED
		bezel.ring(1.03,1.14,0.1,0.11,BRASS,64,seated)
		bezel.ring(0.98,1.04,0.16,0.05,COPPER,64,seated)
		var ivory := 0 if Metalwork.full_castings else Metalwork.INLAY
		bezel.ring(0.68,0.98,0.13,0.06,Color("ffe2a5"),64,ivory)
		bezel.ring(0.64,0.7,(ClockFace.LIP_BASE+ClockFace.LIP_TOP)/2,ClockFace.LIP_TOP-ClockFace.LIP_BASE,EDGE,64,seated)
		for j in 60:
			var a := TAU*j/60
			bezel.bar(a,0.74 if j%5==0 else 0.88,0.96,0.071 if j%5==0 else 0.025,0.18,0.04,INK,0,false,false,true)
			if j%2 == 0:
				bezel.bar(a,1.07,1.18,0.088,0.19,0.07,EDGE)
		bezel.attach(dial,metal)
		var clock := ClockFace.new()
		# Clock gears and hands follow Starwatch even when the rest of
		# the kingdom keeps running behind its open clutch.
		clock.build(self,dial)
		clocks.append(clock)
		var p := ring_point(i*PI/2+PI/4,1.46)
		drum(drum_wall,p+UP*DIAL_SPAN/2,0.16,DIAL_SPAN,ROOF,-1,10)
		for y in [0.08,0.38,1.78,2.08]:
			drum(drum_wall,p+UP*y,0.186,0.065,GOLD,-1,10)
		spire(cornice,p.normalized()*1.58+UP*0.036,0.26,0.106)
		Batch.bake_upright(face)
	roof = joint(cornice,UP*0.16)
	var base := joint(roof,Vector3.ZERO)
	tiers.append(base)
	drum(base,UP*0.166,1.39,0.332,ROOF,1.08,24)
	drum(base,UP*0.028,1.40,0.056,GOLD,-1,24)
	# The enamel and the brass share one level face, so the four
	# feet can rotate onto the rim without passing through a relief.
	var dial_base := Metalwork.new(true)
	dial_base.ring(0,0.40,0.30,0.08,INK,48)
	dial_base.ring(0.40,0.45,0.30,0.08,BRASS,48,Metalwork.INLAY)
	for i in 48:
		var a := TAU*i/48
		var b := TAU*(i+1)/48
		var color := BRASS if i%4==0 else (COPPER if i%2==0 else Color("075567"))
		dial_base.strip(ring_point(a,0.83),ring_point(b,0.83),0.45,0.30,0.08,color,Metalwork.INLAY)
	dial_base.ring(0.83,0.88,0.30,0.08,EDGE,48,Metalwork.INLAY)
	dial_base.ring(0.88,1.10,0.30,0.08,INK,48,Metalwork.INLAY)
	dial_base.ring(1.10,1.15,0.30,0.08,BRASS,48,Metalwork.SHAFT)
	dial_base.attach(base,metal)
	Batch.bake_upright(base,metal)
	yoke = joint(roof,UP*BELL_TIERS[0])
	drum(yoke,UP*0.044,0.39,0.088,COPPER,-1,24)
	drum(yoke,UP*0.096,0.28,0.063,"54e3e2",-1,24)
	drum(yoke,UP*0.132,0.145,0.028,BRASS,-1,12)
	Batch.bake_upright(yoke)
	var frame := joint(roof,UP*BELL_TIERS[0])
	tiers.append(frame)
	belfry(frame)
	var cap := joint(roof,UP*(BELL_TIERS[0]+BELL_TIERS[1]))
	tiers.append(cap)
	drum(cap,UP*0.045,1.21,0.09,GOLD,-1,24)
	drum(cap,UP*0.279,1.19,0.378,ROOF,0.48,24)
	drum(cap,UP*0.45,0.56,0.06,COPPER,-1,24)
	for i in 12:
		var ridge := group(cap,Vector3.ZERO)
		ridge.rotation.y = i*TAU/12
		box(ridge,Vector3(0,0.28,0.835),Vector3(0.028,0.031,0.79),BRASS).rotation.x = 0.489
		drum(ridge,Vector3(0,0.106,1.159),0.044,0.07,GOLD,0.018,8)
	Batch.bake_upright(cap)
	finial = joint(roof,UP*(BELL_TIERS[0]+BELL_TIERS[1]+BELL_TIERS[2]))
	spire(finial,Vector3.ZERO,0.28,0.22)
	drum(finial,UP*0.96,0.033,0.62,GOLD)
	box(finial,Vector3(0.4,1.14,0),Vector3(0.78,0.26,0.04),RED)
	for section in [footings,platform,columns,galleries,pendulum,drum_wall,cornice,finial]:
		Batch.bake_upright(section)

const BELL_ARC := 0.22
const CLAPPER_ARC := 0.44229
const STRIKE := 0.36
const DECAY := 3.6
var toll_age := DECAY
signal strike

func toll(delta: float):
	if toll_age>=DECAY: return
	var previous := toll_age
	toll_age = minf(DECAY,toll_age+maxf(0,delta))
	var t := toll_age-STRIKE
	var fade := 1.0-smoothstep(2.6,DECAY,toll_age)
	var amplitude := exp(-0.86*maxf(t,0))*fade
	var arc := sin(PI*0.5*toll_age/STRIKE)
	great_bell.rotation.x = BELL_ARC*arc*amplitude*smoothstep(0,0.2,toll_age)
	# The clapper trails the yoke until it strikes the inner lip.
	var offset := pow(toll_age/STRIKE,2) if t<0 else cos(6.6*t)*amplitude
	clapper.rotation.x = -CLAPPER_ARC*offset
	if previous<STRIKE and toll_age>=STRIKE: strike.emit()

var yoke: Node3D
var great_bell: Node3D
var clapper: Node3D

func belfry(frame: Node3D):
	for j in 4:
		var post := group(frame,ring_point((j+0.5)*PI/2,1.00))
		drum(post,UP*0.90,0.083,1.80,ROOF,-1,10)
		for y in [0.06,0.21,1.59,1.74]:
			drum(post,UP*y,0.118,0.107,BRASS,-1,12)
		for i in 4:
			drum(post,ring_point(i*PI/2,0.084,0.9),0.015,1.27,BRASS,-1,6)
	drum(frame,UP*1.737,1.13,0.074,INK,-1,24)
	var lid := Metalwork.new(true)
	lid.ring(1.04,1.13,1.787,0.026,BRASS,24)
	lid.ring(0.45,0.49,1.784,0.020,EDGE,48)
	for j in 24:
		var a := j*TAU/24
		lid.bar(a,0.53 if j%3==0 else 0.77,0.98,0.053,1.784,0.02,BRASS)
	lid.attach(frame,metal)
	drum(frame,UP*1.691,1.14,0.018,BRASS,-1,24)
	for side in [-1,1]:
		var p := Vector3(side*0.71,1.56,0)
		box(frame,p,Vector3(0.125,0.22,1.41),ROOF)
		drum(frame,p,0.119,0.19,COPPER,-1,16).rotation.z = PI/2
	# The pin spans both bearings even while the casting is growing.
	drum(frame,UP*1.56,0.068,1.23,BRONZE,-1,12).rotation.z = PI/2
	Batch.bake_upright(frame)
	great_bell = joint(frame,UP*1.56)
	drum(great_bell,Vector3.DOWN*0.078,0.13,0.19,GOLD,-1,20)
	var shell := Metalwork.new()
	var profile := [Vector2(0.1,0.15),Vector2(0.27,0.15),Vector2(0.37,0.22),
		Vector2(0.396,0.29),Vector2(0.406,0.38),Vector2(0.44,0.63),
		Vector2(0.498,0.82),Vector2(0.56,0.93),Vector2(0.67,1.025),
		Vector2(0.675,1.095),Vector2(0.591,1.11),Vector2(0.49,0.98),
		Vector2(0.40,0.76),Vector2(0.33,0.38),Vector2(0.29,0.24),Vector2(0.10,0.24)]
	for j in 32:
		var a := j*TAU/32
		var b := (j+1)*TAU/32
		for i in profile.size():
			var p: Vector2 = profile[i]
			var q: Vector2 = profile[(i+1)%profile.size()]
			var tint := [BRASS,EDGE,BRASS,COPPER,BRASS,BRASS,BRASS,EDGE,BRASS,COPPER][i] as Color if i<10 else Color(BRONZE)
			shell.quad(ring_point(a,p.x,-p.y),ring_point(b,p.x,-p.y),ring_point(b,q.x,-q.y),ring_point(a,q.x,-q.y),tint)
	shell.ring(0.404,0.428,-0.395,0.027,EDGE,32)
	shell.ring(0.53,0.58,-0.913,0.03,COPPER,32)
	shell.attach(great_bell,metal)
	for i in 8:
		var boss := group(great_bell,Vector3.ZERO)
		boss.rotation.y = i*PI/4
		var mount := group(boss,Vector3(0,-0.646,0.441))
		mount.rotation.x = PI/2-0.235
		drum(mount,Vector3.ZERO,0.128,0.044,COPPER,-1,12)
		drum(mount,UP*0.022,0.097,0.018,ROOF,-1,12)
		for k in 2:
			box(mount,UP*(0.032+k*0.003),Vector3(0.032,0.01,0.158),GOLD).rotation.y = k*PI/2
		drum(mount,UP*0.04,0.04,0.02,EDGE,0.018,8)
	Batch.bake(great_bell)
	clapper = joint(great_bell,Vector3.DOWN*0.24)
	drum(clapper,Vector3.DOWN*0.51,0.042,1.02,BRONZE,-1,12)
	drum(clapper,Vector3.DOWN*0.96,0.127,0.155,BRASS,-1,16)
	drum(clapper,Vector3.DOWN*1.129,0.036,0.184,BRONZE,-1,10)
	drum(clapper,Vector3.DOWN*1.21,0.081,0.064,GOLD,0.05,10)
	Batch.bake(clapper)

# Each cam samples actual work. Detached lifts stay in place, and the
# tour can run the same joints without spending brass or changing time.
# The tower is built once. Its three lifts can stay parked while the
# hands, pendulum, bell swing and socket continue to turn independently.
var last_base := -1.0
var last_clock := -1.0
var last_bell := -1.0

func raise_tower(base: float, clock: float, bell: float):
	if base==last_base and clock==last_clock and bell==last_bell: return
	last_base = base
	last_clock = clock
	last_bell = bell
	var feet := smoothstep(0.0,0.15,base)
	footings.visible = feet>0.001
	footings.scale.y = maxf(0.001,feet)
	var seat := smoothstep(0.15,0.40,base)
	platform.visible = seat>0.001
	platform.scale.y = maxf(0.001,seat)
	var lift := smoothstep(0.38,1.0,base)
	var span := lerpf(0.54,LOWER_SPAN,lift)
	columns.scale.y = span/LOWER_SPAN
	galleries.position.y = 0.57+span
	pendulum.scale = Vector3.ONE*lerpf(0.27,1.0,lift)

	var rise := smoothstep(0,0.97,clock)
	upper.visible = rise>0.001
	drum_wall.scale.y = maxf(rise,0.001)
	cornice.position.y = upper.position.y+DIAL_SPAN*rise
	tower_axle.scale.y = galleries.position.y+cornice.position.y+0.27
	for i in 4:
		var angle := i*PI/2
		var size := 0.94*rise*smoothstep(0.08+i*0.045,1.0,clock)
		var face: Node3D = faces[i]
		face.visible = size>0.001
		face.position = ring_point(angle,1.26+0.09*size,DIAL_SPAN*rise/2)
		face.scale = Vector3.ONE*maxf(0.001,size)

	# The register rides up with the cornice. The fitted gear
	# turns in its socket until the first roof tier takes over.
	cover.visible = bell<0.22
	cover.scale = Vector3.ONE*maxf(0.001,1.0-smoothstep(0.16,0.22,bell))
	roof.visible = bell>0.22
	for i in 3:
		var start := 0.22+i*0.18
		var amount := smoothstep(start,start+0.18,bell)
		tiers[i].visible = amount>0.001
		# Spread each plate from the arbor before its final rise. The
		# four cage feet stay on the bearing circle throughout the pull.
		var spread := 1.0 if i==1 else maxf(0.001,smoothstep(start,start+0.12,bell))
		tiers[i].scale = Vector3(spread,maxf(0.001,amount),spread)
		tiers[i].rotation.y = (PI/2 if i==1 else 0.0)+(1.0-amount)*PI/6
	# The cage telescopes vertically. Build the casting uniformly so
	# even a paused half-lift shows the full curve of the sound bow.
	var extension := Transmission.frame_extension(bell)
	var casting := maxf(0.001,extension)
	great_bell.scale = Vector3(casting,1,casting)
	yoke.visible = bell>0.38 and bell<Transmission.FRAME_END
	yoke.position.y = BELL_TIERS[0]*tiers[0].scale.y+LID_FACE*extension
	yoke.scale.y = maxf(0.001,smoothstep(0.38,0.4,bell)*(1-smoothstep(0.56,0.58,bell)))
	var tip := smoothstep(0.76,1.0,bell)
	finial.visible = tip>0.001
	finial.scale = Vector3.ONE*maxf(0.001,tip)

func update_bell(state):
	var active: bool = state.jobs.has(3)
	bell_insert.visible = active or state.workshop_order==3 or state.seated[3]>0
	var angle: float = state.bell_angle()
	var work: float = angle if state.levels[3] else state.bell_work()
	bell_insert.rotation.y = -work
	var base := clampf(work-angle*state.SEAT_LIMIT,0,angle*(state.FRAME_START-state.SEAT_LIMIT))
	var cap := clampf(work-angle*state.FRAME_END,0,angle*(state.CAP_END-state.FRAME_END))
	bell_ring.rotation.y = -fmod(base+cap,TAU)

func tower_progress(state):
	var base: float = 1.0 if state.levels[2] else (state.progress(2) if state.jobs.has(2) else 0.0)
	var clock: float = 1.0 if state.complete(2) else (state.progress(5) if state.projects[1]==2 and state.assembling(5) else 0.0)
	var bell: float = 1.0 if state.levels[3] else state.bell_work()/state.bell_angle()
	# The dial and roof can start under hand power before funding.
	if clock>0 and clock<1:
		if dial_finish.travel<0: dial_finish.attach([upper])
		dial_finish.sample(clock)
	elif dial_finish.travel>=0: dial_finish.clear()
	if bell>0 and bell<1:
		if roof_finish.travel<0: roof_finish.attach([roof],[yoke])
		roof_finish.sample(bell)
	elif roof_finish.travel>=0: roof_finish.clear()
	raise_tower(base,clock,bell)
	update_bell(state)

func quarter(parent, seed_id: int):
	var district := group(parent,VILLAGE_CENTER)
	for i in 14:
		var a := i*TAU/14
		var p := ring_point(a,1.21)
		box(district,p+UP*0.32,Vector3(0.58,0.59,0.19),"817467").rotation.y = a
		for j in [-1,1]:
			box(district,ring_point(a+j*0.11,1.21,0.68),Vector3(0.14,0.17,0.19),"bb9960").rotation.y = a
		if i%2 == 0:
			spire(district,p,0.79,0.171)
	for i in 10:
		var p := ring_point(i*2.4,sqrt(i)*0.31)
		var h := 0.63+0.21*((i+seed_id)%4)
		if i < 3:
			spire(district,p,h+0.88,0.226)
		else:
			box(district,p+UP*h/2,Vector3(0.41,h,0.45),"aa885e")
			drum(district,p+UP*(h+0.24),0.41,0.51,BRONZE,0.02,4).rotation.y = PI/4
			box(district,p+Vector3(0,h-0.16,0.23),Vector3(0.09,0.17,0.025),LIT)

const MILL_STEP := 0.30
const ROOF_SHAFT := 0.046
# The 24-sided bore must clear the axle at every relative phase.
const ROOF_BORE := 0.04648
var spindle: Node3D
var spindle_axle: Node3D
var mill_wheels := []

# Brassworks has two parallel shafts with pitch radii in a 16:20 ratio.
const WORKS_TEETH = Transmission.WORKS_TEETH
const WORKS_PITCH := 0.46/WORKS_TEETH.x
const WORKS_DISTANCE := WORKS_PITCH*(WORKS_TEETH.x+WORKS_TEETH.y)
var skyport := preload("res://workshop_hoist.gd").new(true)
var press := preload("res://brass_press.gd").new()
var works_carrier: Node3D
var works_axles := []
var works_pairs := []
var works_castings := []

func roof_socket(id: int, level: int) -> Vector3:
	if id==0: return mill_socket(level)
	if id==2: return jack_driver.global_position
	return works_pairs[level-1][0].global_position

const Train = preload("res://drive_train.gd")
var core_wheel: Node3D
class Takeoff:
	var assembly: Node3D
	var wheels: Node3D
	var post: MeshInstance3D
	var support: MeshInstance3D
	var idler: Node3D
	var ring: Node3D
	var idler_phase: float
	var ring_phase: float
	var travel := -1.0

var takeoffs: Array[Takeoff] = []

# Both supports rise from fixed seats. Once the gears unfold about
# their shared pitch plane, their undersides push the sleeves down.
const TAKEOFF_Y := 0.39
const POST_SOLE := 0.0195
const POST_TOP := 0.27
const RACE_TOP := 0.323

func takeoff_post(base: Node3D, middle: Vector3, pitch_radius: float) -> MeshInstance3D:
	var post := Metalwork.new(true)
	# Leave radial clearance for the octagonal journal inside the sleeve.
	var bore := (pitch_radius*0.089+0.002)/cos(PI/12)
	post.shell([
		[0.154,0.0,BRASS],[0.154,0.025,BRASS],[0.132,0.035,COPPER],
		[0.132,0.058,INK],[0.118,0.064,BRASS],[0.106,0.191,COPPER],
		[0.113,0.201,BRASS],[0.113,0.221,INK],[0.122,0.225,BRASS],
		[0.122,POST_TOP-POST_SOLE,BRASS],[bore,POST_TOP-POST_SOLE,EDGE],
		[bore,0.0,INK]],12)
	var part := post.attach(base,metal)
	part.position = middle.slide(UP)+UP*POST_SOLE
	return part

# A fixed register inside the moving copper race. One division per
# tooth, with the enamel index on the line of centres to the idler.
# Split the cap into adjoining strips so the inlay stays flush at
# every height of the extending sleeve.
func workshop_register(seat: Metalwork, index: float, mill: bool):
	# The full-size workshops rise through this seat. Keep the
	# register clear of their corner shoes even on the first stroke.
	var bore := .94 if mill else 1.306
	var band := 1.194 if mill else 1.311
	var edge := 1.218 if mill else 1.316
	var ticks := 1.354 if mill else 1.370
	var step := TAU/Train.COLLAR_TEETH
	var blue := Color("136071")
	for j in Train.COLLAR_TEETH:
		var a := index+j*step
		var width := 0.18 if j==0 else (0.11 if j%2==0 else 0.065)
		var edges := [a-step*0.5,a-step*width,a+step*width,a+step*0.5]
		for k in 3:
			var u := seat.radial(edges[k],1)
			var v := seat.radial(edges[k+1],1)
			var mark := k==1
			var tint := Color("58eee1") if j==0 else (EDGE if j%2==0 else BRASS)
			seat.strip(u*band,v*band,bore,0.297,0.052,
				BRASS if mark and j%2==0 else blue,Metalwork.OUTER_WALL)
			seat.strip(u*edge,v*edge,band,0.297,0.052,BRASS,Metalwork.INLAY)
			seat.strip(u*ticks,v*ticks,edge,0.297,0.052,tint if mark else INK,Metalwork.INLAY)
			seat.strip(u*1.42,v*1.42,ticks,0.297,0.052,INK,Metalwork.INLAY)
			seat.strip(u*1.435,v*1.435,1.42,0.297,0.052,BRASS,Metalwork.SHAFT)

# Solve the intersection of two pitch circles. Both center distances
# are constrained, so one idler can mesh directly with both neighbours.
func build_takeoff(site: int, pitch: float):
	var center: Vector3 = Transmission.PLOTS[3]+UP*TAKEOFF_Y
	var end: Vector3 = Transmission.PLOTS[site]+UP*TAKEOFF_Y
	var n := Train.idler_teeth(site)
	var axis := (end-center).normalized()
	var distance := center.distance_to(end)
	var a := (40+n)*pitch
	var b := (Train.COLLAR_TEETH+n)*pitch
	var along := (distance*distance+a*a-b*b)/(2*distance)
	var side := sqrt(a*a-along*along)
	var middle := center+axis*along+axis.cross(UP)*side*(-1 if site==1 else 1)
	var assembly := joint(deck,Vector3.ZERO)
	var post := takeoff_post(assembly,middle,n*pitch)
	var base := group(assembly,Vector3.ZERO)
	var bearing := group(base,middle)
	var idler := gear(bearing,Vector3.ZERO,n*pitch,n,false,0,0,BRASS,true)
	if site==0:
		# Continue the idler journal to the underside of the tower.
		var tip := 0.02+1.5*minf(0.15,n*pitch*0.21)
		drum(bearing,UP*((tip+0.25)/2),0.053,0.25-tip,GOLD,-1,12)
	gears.pop_back()
	var ring := joint(base,end)
	mount_race(ring,"workshop",pitch,func(detail): return cast_race(Train.COLLAR_TEETH*pitch,Train.COLLAR_TEETH,COPPER,detail))
	var seat := Metalwork.new(true)
	workshop_register(seat,atan2(middle.x-end.x,middle.z-end.z),site==0)
	if site==0: seat.ring(0.94,1.26,0.217,0.108,Color(BRONZE),48)
	var support := seat.attach(assembly,metal)
	support.position = end.slide(UP)
	var primary := atan2(middle.x-center.x,middle.z-center.z)
	var secondary := atan2(end.x-middle.x,end.z-middle.z)
	var phase := mesh_phase(primary,mesh_phase(PI,0,18,40),40,n)
	var branch := Takeoff.new()
	branch.assembly = assembly
	branch.wheels = base
	branch.post = post
	branch.support = support
	branch.idler = idler
	branch.ring = ring
	branch.idler_phase = phase
	branch.ring_phase = mesh_phase(secondary,phase,n,Train.COLLAR_TEETH)
	takeoffs.append(branch)

func fit_takeoff(branch: Takeoff, site: int, travel: float):
	if travel==branch.travel: return
	branch.travel = travel
	# The two covered sockets open later than the first Gearmill.
	var start := 0.31 if site==0 else 0.385
	var raised := smoothstep(start,start+0.035,travel)
	branch.assembly.visible = raised>0.0001
	if not branch.assembly.visible: return
	var fitted := smoothstep(start+0.035,0.53,travel)
	var wheels: Node3D = branch.wheels
	wheels.visible = fitted>0.0001
	wheels.scale.y = maxf(fitted,0.0001)
	wheels.position.y = TAKEOFF_Y*(1.0-fitted)
	var post: MeshInstance3D = branch.post
	var support: MeshInstance3D = branch.support
	var sole := 0.163 if site==0 else 0.271
	post.scale.y = raised*(1+(TAKEOFF_Y-POST_TOP)*(1-fitted)/(POST_TOP-POST_SOLE))
	support.scale.y = raised*(1+(TAKEOFF_Y-RACE_TOP)*(1-fitted)/(RACE_TOP-sole))
	support.position.y = sole*(1-support.scale.y)

func deck_engaged(state) -> bool:
	return state.levels[0]>0 or (state.jobs.has(0) and state.progress(0)>=STARTER_DEPLOYED)

func deck_angle(state) -> float:
	# While the deck is yawed away from the upper shaft the lower pair
	# waits at its engagement angle. Derive that angle from remaining
	# shaft travel so a shift or reload cannot move an unseated pinion.
	var engaged_angle := motion
	if not state.levels[0] and state.jobs.has(0):
		engaged_angle += maxf(0.,STARTER_DEPLOYED-state.progress(0))*state.jobs[0].angle/state.local_ratio(0)
	return engaged_angle

func drive_takeoffs(state):
	var engaged_angle := deck_angle(state)
	deck_pinion.rotation.y = fmod(-engaged_angle,TAU)
	var train: Train = Transmission.trains[0][0]
	core_wheel.rotation.y = fmod(mesh_phase(PI,0,18,40)+engaged_angle*train.speeds[Train.CENTER],TAU)
	for i in takeoffs.size():
		var branch := takeoffs[i]
		var travel: float = 1.0 if state.levels[i] else (state.progress(i) if state.jobs.has(i) else 0.0)
		fit_takeoff(branch,i,travel)
		if not branch.wheels.visible or not branch.assembly.visible: continue
		var index := Train.IDLER+i*2
		branch.idler.rotation.y = fmod(branch.idler_phase+motion*train.speeds[index],TAU)
		branch.ring.rotation.y = fmod(branch.ring_phase+motion*train.speeds[index+1],TAU)
		if i==0: drive_tower(train)

func build_works(root: Node3D, h: float):
	# Keep the yoke on the moving crown. Both pinions clear the chimneys
	# behind them, including the addenda at the widest part of the teeth.
	press.build(self,root)
	var yoke := group(root,UP*(h+1.49))
	yoke.set_meta("cap",true)
	box(yoke,Vector3(0,0.045,0.245),Vector3(0.36,0.09,0.47),BRONZE)
	box(yoke,Vector3(0,0.045,0.56),Vector3(WORKS_DISTANCE,0.09,0.16),GOLD)
	works_carrier = joint(yoke,Vector3(0,0.14,0.56))
	roof_mate = MeshInstance3D.new()
	roof_mate.material_override = metal
	roof_mate.hide()
	works_carrier.add_child(roof_mate)
	if not folded_mate:
		roof_mate.mesh = works_castings[1][0]
		folded_mate = Metalwork.fold_casting(roof_mate,roof_mate,0.056,ROOF_BORE)[2]
		roof_mate.remove_meta("casting")
	works_axles.clear()
	works_pairs.clear()
	for j in 2:
		var x := WORKS_DISTANCE*(j-0.5)
		drum(yoke,Vector3(x,0.07,0.56),0.17,0.14,BRONZE)
		works_axles.append(drum(works_carrier,Vector3(x,0,0),ROOF_SHAFT,1.0,GOLD,-1,12))
	for i in 4:
		var pair := []
		for j in 2:
			var wheel := MeshInstance3D.new()
			register_wheel(wheel,works_castings[j],WORKS_PITCH*WORKS_TEETH[j])
			wheel.material_override = metal
			wheel.position = Vector3(WORKS_DISTANCE*(j-0.5),0.17+i*MILL_STEP,0)
			works_carrier.add_child(wheel)
			pair.append(wheel)
		works_pairs.append(pair)

# Preview the exact shaft phase of a newly fitted, unturned pair.
# Only the empty socket unfolds. No saved wheel or joint is moved.
func preview_roof(level: int, travel: float, mill := false):
	var shapes: Array = works_castings[0] if travel>0 else (driver_castings if mill else loose_castings)
	if not is_same(loose_wheel[1],shapes):
		loose_wheel[1] = shapes
		loose_wheel[0].mesh = shapes[int(not force_fine and pixel_scale>=0 and pixel_scale<loose_wheel[2])]
	if not is_instance_valid(roof_mate): return
	roof_mate.visible = travel>0.001
	if not roof_mate.visible: return
	var mate: MeshInstance3D = works_pairs[level-1][1]
	if travel>=1:
		if roof_mate.mesh!=mate.mesh: roof_mate.mesh = mate.mesh
	else:
		if roof_mate.mesh!=folded_mate: roof_mate.mesh = folded_mate
		roof_mate.set_blend_shape_value(0,1-travel)
	roof_mate.rotation.y = works_phase(-sites[1].rotation.y)
	roof_mate.position = mate.position+Vector3.UP*mate.mesh.get_aabb().position.y*(1-travel)
	roof_mate.scale.y = travel

func works_phase(driver: float) -> float:
	return fmod(mesh_phase(PI/2,driver,WORKS_TEETH.x,WORKS_TEETH.y),TAU)

# A quarter-turn can leave a partly raised spindle. The same stroke
# continues under power, including after restoring a workshop job.
func roof_height(state, id: int) -> float:
	var level: int = state.levels[id]
	if not level: return 0.12
	var turn := 0.0
	if state.jobs.has(id): turn = state.progress(id)/state.SEAT_LIMIT
	elif state.seated[id]>0: turn = state.seated[id]/state.seat_limit(id)
	return 0.12+(level-1+smoothstep(0,1,turn))*MILL_STEP

func drive_works(state):
	if not is_instance_valid(works_carrier): return
	var speeds = Transmission.trains[0][0].speeds
	press.sample(motion*speeds[Train.PRESS],motion*speeds[Train.ARBOR+1])
	press.jig.sample(state)
	press.race.visible = state.levels[0]>=3 and state.levels[1]==1 and not state.sun_rollers and not state.complete(1)
	var level: int = state.levels[1]
	var pending: bool = state.workshop_order==1 or state.seated[1]>0
	var count := maxi(0,level-1)+int(level>0 and (state.jobs.has(1) or pending))
	var height := roof_height(state,1)
	for axle in works_axles:
		axle.position.y = height/2
		axle.scale.y = height
	for i in 4:
		var pair: Array = works_pairs[i]
		for wheel in pair: wheel.visible = i<count
		if i>=count: continue
		var turn: float = state.seated[1] if pending and i==level-1 else motion*state.local_ratio(1)+state.works_offsets[i]
		# Preserve the world orientation of the dragged wheel. Evaluate the
		# follower before wrapping so a driver revolution advances 4/5 turn.
		var driver: float = -turn-sites[1].rotation.y
		pair[0].rotation.y = fmod(driver,TAU)
		pair[1].rotation.y = works_phase(driver)

# A 16-tooth handwheel drives a 24-tooth lifting nut. The clutch
# opens between upgrades and the screw holds the last finished height.
const Skyport = preload("res://skyport.gd")
var jack_lead: float
const JACK_STEP := Transmission.JACK_STEP
const JACK_AXIS := 1.04
const JACK_BASE := 0.48
var jack_bearing: MeshInstance3D
var jack_bushing: MeshInstance3D
var jack_driver: MeshInstance3D
var jack_nut: MeshInstance3D
var jack_tubes := []
var jack_castings := []
var jack_inputs := []
var jack_cage_mesh: ArrayMesh
var jack_cage: MeshInstance3D
var mast_meshes: Array[Mesh] = []
var envelope_mesh: Mesh

func mount_casting(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = metal
	parent.add_child(part)
	return part

# Each rigid upright assembly has a painted batch and may carry a
# separate emissive batch. Keep the glass out of the shadow pass.
# The full-detail reference may use several materials, so keep that
# original construction path independent of the asset library.
func mount_structure(parent: Node3D, key: String, build_parts: Callable):
	if Metalwork.full_castings:
		build_parts.call(parent)
		Batch.bake_upright(parent,metal)
		return
	var mesh := Library.lookup("part_"+key,cast_structure.bind(build_parts))
	var body := mount_casting(parent,mesh)
	body.material_override = Batch.painted
	if mesh.has_meta("glass"):
		var glass := mount_casting(parent,mesh.get_meta("glass"))
		glass.material_override = finish_for(mesh.get_meta("glass_color"))
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mesh.get_meta("glass_first"): parent.move_child(glass,body.get_index())

func cast_structure(build_parts: Callable) -> ArrayMesh:
	var holder := Node3D.new()
	build_parts.call(holder)
	Batch.bake_upright(holder,metal)
	assert(holder.get_child_count() in [1,2])
	var glass_first: bool = holder.get_child(0).material_override!=Batch.painted
	var body := holder.get_child(1 if glass_first else 0) as MeshInstance3D
	assert(body.material_override==Batch.painted)
	var shape := body.mesh as ArrayMesh
	if holder.get_child_count()==2:
		var glass := holder.get_child(0 if glass_first else 1) as MeshInstance3D
		assert(glass.material_override is StandardMaterial3D and glass.material_override.emission_enabled)
		shape.set_meta("glass",glass.mesh)
		shape.set_meta("glass_color",materials.find_key(glass.material_override))
		shape.set_meta("glass_first",glass_first)
	holder.free()
	return shape

# Prepare immutable geometry during world setup, before the first drag.
# Rewinding changes screw travel per revolution, but keeps the same nut.
var mill_castings := {}
var mill_miters: Array[ArrayMesh] = []
var flue_meshes := {}
const FLUES := [-0.64,0.51]
const JACK_HUB_HALF := Train.JACK_TEETH.y*WORKS_PITCH*0.21*0.8

func prepare_workshops(lead: float):
	if mill_castings.is_empty():
		mill_miters.append(Library.lookup("mill_riser",miter_casting.bind(true,MILL_RISE/MILL_BEVEL_SCALE)))
		mill_miters.append(Library.lookup("mill_cross",miter_casting.bind(false,(MILL_SEAT-MILL_POST)/MILL_BEVEL_SCALE)))
		for n in [Train.MILL_TEETH.x,Train.MILL_TEETH.y]:
			var radius: float = n*MILL_UNIT
			var tint := COPPER if n==Train.MILL_TEETH.x else BRASS
			mill_castings[n] = []
			for small in [false,true]:
				var make := make_wheel.bind(radius,n,0.092,tint,true,false,small,false,0.0,true)
				mill_castings[n].append(Library.lookup("mill_hub2_%d_%d" % [n,int(small)],make))
	if works_castings.is_empty():
		for n in [WORKS_TEETH.x,WORKS_TEETH.y]:
			var radius: float = WORKS_PITCH*n
			works_castings.append(castings(radius,n,radius*0.21,COPPER if n==WORKS_TEETH.x else BRASS,true,true,ROOF_BORE))
		for x in FLUES: flue_meshes[x] = cast_flue(x)
	if jack_castings.is_empty():
		jack_cage_mesh = Library.lookup("jack_cage",Skyport.bearing_cage)
		var n := Train.JACK_TEETH.y
		var r := n*WORKS_PITCH
		for small in [false,true]:
			var input := Train.JACK_TEETH.x
			var pitch := input*WORKS_PITCH
			var make := make_wheel.bind(pitch,input,pitch*.21,COPPER,true,true,small,false,0.,false,true)
			jack_inputs.append(Library.lookup("jack_input_%d"%int(small),make))
			jack_castings.append(cast_wheel(r,n,r*0.21,BRASS,true,true,small,false,Skyport.BORE))
		envelope_mesh = Skyport.envelope()
	if lead!=jack_lead or mast_meshes.is_empty():
		jack_lead = lead
		mast_meshes.clear()
		for i in 5:
			mast_meshes.append(Skyport.sleeve(i,lead,JACK_BASE-JACK_HUB_HALF))

func build_jack(root: Node3D, h: float):
	var yoke := group(root,UP*(h+1.49))
	var base := joint(yoke,Vector3.ZERO)
	var offset := ring_point(JACK_AXIS,20*WORKS_PITCH)
	box(base,UP*.0325,Vector3(.40,.065,1.55),BRONZE).rotation.y = JACK_AXIS
	for side in [-1,1]:
		drum(base,offset*side+UP*.1175,.19,.105,GOLD)
	var journal := 0.33-JACK_HUB_HALF-0.17
	drum(base,-offset+UP*(0.17+journal/2),0.15,journal,BRONZE)
	Batch.bake_upright(base)
	# The imported race can travel to another lift. Both the original
	# local jack and a loaned race leave a plain journal in its place.
	var race := Metalwork.new()
	race.ring(.048,.144,(Skyport.TRACK+Skyport.SEAT)/2,Skyport.TRACK-Skyport.SEAT,EDGE,32,Metalwork.SEATED)
	race.ring(.048,.059,(Skyport.TRACK+Skyport.LID-.004)/2,Skyport.LID-Skyport.TRACK-.004,BRASS,32,Metalwork.SEATED)
	jack_bearing = mount_casting(base,race.bake())
	jack_cage = mount_casting(base,jack_cage_mesh)
	var bushing := Metalwork.new()
	bushing.ring(.048,.102,(Skyport.LID+Skyport.SEAT)/2,Skyport.LID-Skyport.SEAT,Color(BRONZE),32,Metalwork.SEATED)
	bushing.ring(.102,.117,.19,.016,BRASS,32,Metalwork.SHAFT)
	jack_bushing = mount_casting(base,bushing.bake())
	for part in [jack_bearing,jack_bushing,jack_cage]: part.position = offset
	jack_driver = MeshInstance3D.new()
	jack_nut = MeshInstance3D.new()
	for n in [Train.JACK_TEETH.x,Train.JACK_TEETH.y]:
		var wheel := jack_driver if n==16 else jack_nut
		var r: float = n*WORKS_PITCH
		if n==16:
			register_wheel(wheel,jack_inputs,r)
		else:
			register_wheel(wheel,jack_castings,r)
		wheel.material_override = metal
		wheel.position = (offset if n==16 else -offset)+UP*0.33
		base.add_child(wheel)
	# Five nested sleeves. Successive lips rest against the previous
	# collar when retracted. The top of the last one supports the keel.
	jack_tubes.clear()
	for i in 5:
		var sleeve := group(base,-offset)
		mount_casting(sleeve,mast_meshes[i])
		jack_tubes.append(sleeve)
	ship = group(base,-offset)
	ship.rotation.y = PI/2-JACK_AXIS
	for x in [-0.75,0.75]:
		for z in [-0.29,0.29]:
			box(ship,Vector3(x,-0.927,z),Vector3(0.042,0.186,0.042),GOLD)
	# Seat the railing above the cabin, with the keel on the screw.
	box(ship,UP*-1.38,Vector3(1.50,0.04,0.66),GOLD)
	box(ship,UP*-1.23,Vector3(1.50,0.26,0.66),BRONZE)
	box(ship,UP*-1.075,Vector3(1.52,0.05,0.68),DARK)
	box(ship,UP*-1.035,Vector3(1.56,0.03,0.71),GOLD)
	for side in [-1,1]:
		for x in [-0.44,0,0.44]:
			drum(ship,Vector3(x,-1.22,side*0.336),0.115,0.012,GOLD,-1,16).rotation.x = PI/2
			drum(ship,Vector3(x,-1.22,side*0.347),0.093,0.010,DARK,-1,16).rotation.x = PI/2
			drum(ship,Vector3(x,-1.22,side*0.3585),0.064,0.013,LIT,-1,12).rotation.x = PI/2
	Batch.bake(ship)
	# Expand vertically from the tips of the four suspension posts.
	var silk := group(ship,UP*-0.834)
	yoke.set_meta("jack",silk)
	mount_casting(group(silk,UP*0.834),envelope_mesh)

func drive_jack(state):
	if not is_instance_valid(ship): return
	jack_bearing.visible = (state.separate_bearing() and not (state.star_rollers or state.jack_loan)) or (state.imported_jack() and state.jobs.has(2))
	jack_bushing.visible = not jack_bearing.visible
	jack_cage.visible = jack_bearing.visible
	var level: int = state.levels[2]
	var stroke: float = state.WORK[2][0]*state.work_factor()
	# Keep unwrapped arbor displacement through handoff and rebuilds.
	# The job consumes actual shaft radians, including the hand advance.
	var input := maxi(0,level-1)*stroke
	if level:
		input += state.jobs[2].angle-state.jobs[2].left if state.jobs.has(2) else state.seated[2]
	var rest: float = -sites[2].rotation.y
	var phase := rest-input
	var turn: float = -input*state.trains[0][0].steps[Train.JACK]
	var nut := mesh_phase(JACK_AXIS+PI,rest,Train.JACK_TEETH.x,Train.JACK_TEETH.y)+turn
	# With the bottom track fixed, no slip at both contacts puts the
	# ball centres at half the upper race speed. Halve before wrapping.
	jack_cage.rotation.y = fmod(-input*.5,TAU)
	jack_driver.rotation.y = fmod(phase,TAU)
	jack_nut.rotation.y = fmod(nut,TAU)
	# Each collar locks to its screw at full extension, passing the
	# remaining rotation on. The keel keys the final screw against yaw.
	var top := 0.33+JACK_BASE
	var limit := TAU*JACK_STEP/jack_lead
	for i in 5:
		jack_tubes[i].rotation.y = fmod(turn,TAU)
		jack_tubes[i].position.y = top
		if i<4:
			var relative := minf(turn,limit)
			turn -= relative
			top += 0.04+relative*jack_lead/TAU
	ship.position.y = top+1.40

var coupling_mesh: ArrayMesh
var roof_coupling: MeshInstance3D
var star_coupling: MeshInstance3D
var windmill_coupling: MeshInstance3D

func coupling_point(state,id: int) -> Vector3:
	var root: Node3D = spindle if id==0 else works_carrier
	return root.to_global(coupling_seat(state,id)+UP*.064)

func coupling_seat(state,id: int) -> Vector3:
	var rank: int = state.levels[id]-2
	if rank<0: return Vector3.ZERO
	var wheel: Node3D = mill_wheels[rank] if id==0 else works_pairs[rank][0]
	# Inside the enamel rim, the hub face is 0.8 wheel heights up.
	return wheel.position+UP*(.46*.21*.8)

var cast_bearings: MeshInstance3D

# A transport sleeve locks both races to the last finished copper
# wheel. The neck seats inside its enamel lip and clears the .046 axle.
func present_bearings(s):
	if not s.cast_ready() or s.jobs.has(1) or s.workshop_order==1 or s.seated[1]>0:
		if is_instance_valid(cast_bearings): cast_bearings.hide()
		return
	if not is_instance_valid(works_carrier): return
	if not is_instance_valid(cast_bearings):
		var m := Metalwork.new(true)
		var blue := Color("27b6ba")
		m.ring(.048,.079,.010,.020,Color(BRASS),32)
		m.ring(.048,.260,.031,.022,Color(INK),48)
		m.ring(.048,.123,.063,.042,Color(BRASS),48,Metalwork.SEATED)
		m.ring(.203,.260,.063,.042,blue,48,Metalwork.SEATED)
		for j in 12:
			var a := j*TAU/12.
			m.bar(a,.128,.198,.050,.062,.040,Color(EDGE),0,false,false,true)
			m.bar(a,.207,.252,.019,.087,.006,Color(GOLD),0,false,false,true)
		m.bar(0,.056,.115,.025,.087,.006,blue,0,false,false,true)
		cast_bearings = mount_casting(works_carrier,m.bake())
	cast_bearings.position = coupling_seat(s,1)
	cast_bearings.rotation.y = works_pairs[s.levels[1]-2][0].rotation.y
	cast_bearings.show()

func drive_coupling(state):
	present_bearings(state)
	if state.clutch_fitted() and is_instance_valid(districts.sail_hub):
		if not is_instance_valid(windmill_coupling):
			var rotor: Node3D = districts.sail_hub.get_node("Sails")
			windmill_coupling = mount_casting(rotor,press.jig.coupling(true,false))
			windmill_coupling.position = UP*.216
		windmill_coupling.show()
	elif is_instance_valid(windmill_coupling): windmill_coupling.hide()
	if state.levels[3] and districts.lines.has(3):
		for site in [3,4]: districts.lines[site].seat_gears(self,state,site)
	# Attach to the pickup cap, not the independent hand key. The cap
	# ends at .18, above the enamel index (.176) and studs (.17).
	var pickup := 1 if state.sun_pair() else 2 if state.indexing_star() else 0
	if pickup and districts.lines.has(pickup):
		var head: Node3D = districts.lines[pickup].head
		if not is_instance_valid(star_coupling):
			star_coupling = mount_casting(head,press.jig.coupling(true))
		elif star_coupling.get_parent()!=head:
			star_coupling.reparent(head,false)
		star_coupling.position = UP*.18
		star_coupling.show()
	elif is_instance_valid(star_coupling): star_coupling.hide()
	var id: int = state.bridge_gears[0]-3 if state.early_press() and state.bridge_gears and not state.sun_pair() else -1
	if state.press_spring() or (state.removable_spare() and not state.seated[0]): id = 0
	if id not in [0,1]:
		if is_instance_valid(roof_coupling): roof_coupling.hide()
		return
	var root: Node3D = spindle if id==0 else works_carrier
	if not is_instance_valid(root): return
	if not is_instance_valid(roof_coupling):
		if not coupling_mesh: coupling_mesh = press.jig.coupling()
		roof_coupling = mount_casting(root,coupling_mesh)
	elif roof_coupling.get_parent()!=root:
		roof_coupling.reparent(root,false)
	roof_coupling.show()
	roof_coupling.position = coupling_seat(state,id)
	# Follow the last locked wheel, never an unpaid wheel on the ratchet.
	var rank: int = state.levels[id]-2
	if rank<0: roof_coupling.rotation.y = -fmod(motion*state.local_ratio(id),TAU)
	else:
		var wheel: Node3D = mill_wheels[rank] if id==0 else works_pairs[rank][0]
		roof_coupling.rotation.y = wheel.rotation.y

func drive_roofs(state):
	drive_mill(state)
	drive_works(state)
	drive_coupling(state)
	drive_jack(state)

func mill_socket(level: int) -> Vector3:
	return spindle.global_position+UP*(0.16+(level-1)*MILL_STEP)

func miter_casting(vertical: bool, reach: float) -> ArrayMesh:
	var wheel := Metalwork.new()
	wheel.miter(Train.MITER_TEETH,0.0 if vertical else PI/Train.MITER_TEETH,BRASS if vertical else COPPER)
	if vertical:
		wheel.ring(0,0.085,-0.172,0.016,INK,24)
		wheel.ring(0,0.042,-0.156,0.016,EDGE,6)
		wheel.bar(PI,0.047,0.079,0.026,-0.159,0.01,Color("54ebed"))
		var length := reach-0.30
		var mid := -0.30-length/2
		if length<0.22:
			wheel.ring(0,0.095,mid,length,BRASS,16)
		else:
			wheel.ring(0,0.061,mid,length,COPPER,16)
			wheel.bar(0,0.061,0.069,0.022,mid,length-0.22,EDGE)
			for h in [-0.35,-0.30-length+0.05]:
				wheel.ring(0.061,0.091,h,0.094,BRASS,16,Metalwork.SHAFT)
	else:
		wheel.ring(0,0.062,(reach-0.18)/2,reach+0.18,BRASS,16)
		wheel.ring(0.062,0.092,reach-0.036,0.072,COPPER,16)
		wheel.ring(0,0.084,-0.312,0.024,INK,24)
		wheel.ring(0,0.054,-0.338,0.028,EDGE,6)
		wheel.bar(0,0.057,0.08,0.024,-0.33,0.012,Color("54ebed"))
	return wheel.bake()

# Local +Z points out of the mill. The miter pair at the top of the
# vertical shaft drives a 12-tooth pinion under the 24-tooth flywheel.
const MILL_UNIT := 0.023
const MILL_DROP := 0.54
const MILL_X := 0.45
const MILL_Z := 1.32
const MILL_POST := 1.01
const MILL_RISE := 0.18
const MILL_SEAT := 1.15
const MILL_BEVEL_SCALE := 0.5
const MILL_FOOT := 0.472
var mill_face: Node3D
var mill_box: Node3D
var mill_shaft: Node3D

func build_mill_face(root: Node3D, h: float):
	var train: Train = Transmission.trains[0][0]
	var teeth := Train.MILL_TEETH
	var distance := (teeth.x+teeth.y)*MILL_UNIT
	var dx := sqrt(distance*distance-MILL_DROP*MILL_DROP)
	var bearing := atan2(dx,MILL_DROP)
	mill_face = joint(root,Vector3(MILL_X,h-0.38,0))
	mill_face.set_meta("mill",true)
	mill_shaft = joint(root,Vector3(MILL_X,MILL_FOOT,MILL_POST))
	mill_shaft.set_meta("mill",true)
	var foot := group(root,Vector3(MILL_X,0.30,MILL_POST))
	foot.set_meta("foot",true)
	drum(foot,UP*0.07,0.126,0.14,BRONZE,0.103,12)
	drum(foot,UP*0.156,0.114,0.032,GOLD)
	var stem := Metalwork.new(true)
	for i in 12:
		stem.strip(stem.radial(TAU*i/12,0.062),stem.radial(TAU*(i+1)/12,0.062),0,0.5,1.0,EDGE if i==0 else COPPER)
	stem.attach(mill_shaft,metal)
	gears.append([mill_shaft,train.speeds[Train.ARBOR],0.0,false])
	# Share the vertical arbor and pinion speeds. The bevel phase is
	# cut into the casting. The spur pair has its own keyed offset.
	mill_box = joint(root,Vector3(MILL_X,h-0.56,0))
	mill_box.set_meta("mill",true)
	var apex := Vector3(0,MILL_RISE,MILL_POST)
	for i in 2:
		var mount := group(mill_box,apex)
		if i: mount.rotation.x = PI/2
		var gear_node := joint(mount,Vector3.ZERO)
		gear_node.name = "MillCross" if i else "MillRiser"
		var part := MeshInstance3D.new()
		part.mesh = mill_miters[i]
		part.material_override = metal
		part.scale = Vector3.ONE*MILL_BEVEL_SCALE
		gear_node.add_child(part)
		gears.append([gear_node,train.speeds[Train.MILL_PINION if i else Train.ARBOR],0.0,false])
	# A fixed bridge holds the two bearings together beyond the housing.
	# Stop at the bearing rims so neither end cuts through the journals.
	var flat := PI/12
	var bridge := box(mill_face,Vector3(-dx/2,MILL_DROP/2,MILL_SEAT+0.02),
		Vector3(2*0.115*sin(flat),distance-2*0.115*cos(flat),0.04),ROOF)
	bridge.rotation.z = bearing
	for driver in [true,false]:
		var n := teeth.x if driver else teeth.y
		var r := n*MILL_UNIT
		var hub := Vector3.ZERO if driver else Vector3(-dx,MILL_DROP,0)
		var pivot := group(mill_face,hub+Vector3.BACK*MILL_Z)
		pivot.rotation.x = PI/2
		var rotor := joint(pivot,Vector3.ZERO)
		rotor.name = "MillPinion" if driver else "MillWheel"
		var phase := mesh_phase(bearing,0,teeth.y,teeth.x) if driver else 0.0
		var speed := train.speeds[Train.MILL_PINION if driver else Train.MILL_WHEEL]
		gears.append([rotor,speed,phase,false])
		var part := MeshInstance3D.new()
		register_wheel(part,mill_castings[n],r)
		part.material_override = metal
		rotor.add_child(part)
		var bearing_ring := Metalwork.new()
		var bore := r*0.089+0.007
		bearing_ring.ring(bore,0.115,(MILL_SEAT+1.19)/2-MILL_Z,1.19-MILL_SEAT,Color(BRONZE),12)
		bearing_ring.ring(bore,0.124,1.21-MILL_Z,0.04,Color(GOLD),24)
		bearing_ring.attach(pivot,metal).rotation.y = bearing+flat
	Batch.bake_upright(mill_face,metal)

func fit_mill_face(height: float, progress := 1.0):
	# Keep the two pitch cones circular as they unfold about the post.
	# Once both are seated the spur gears can extend from the output.
	var stem := smoothstep(0.66,0.74,progress)
	var housing := smoothstep(0.74,0.80,progress)
	mill_box.position.y = height-0.56
	mill_box.visible = housing>0
	mill_box.scale = Vector3.ONE*maxf(0.001,housing)
	mill_box.position.z = MILL_POST*(1-mill_box.scale.z)
	var face := smoothstep(0.80,0.96,progress)
	mill_face.position = Vector3(MILL_X,height-0.38,MILL_SEAT*(1-maxf(face,0.001)))
	mill_face.visible = face>0.0
	# Open both wheels in their common plane about the bearing. This
	# preserves the pitch ratio and never sweeps through the roof.
	mill_face.scale = Vector3.ONE*maxf(face,0.001)
	mill_shaft.visible = stem>0.0
	mill_shaft.scale.y = maxf(0.001,stem*(mill_box.position.y-MILL_FOOT))

# A keyed locking ring on each loose roof wheel. The four straps
# bridge the copper tooth tips and the collar in the clear space above
# the casting. One raised enamel tab marks the clockwise grip.
const LOCK_GRIP := Vector3(.65,.135,0)
var mill_locks: Array[MeshInstance3D] = []
var lock_mesh: ArrayMesh

func cast_mill_lock() -> ArrayMesh:
	var ring := Metalwork.new()
	ring.ring(.536,.644,.028,.088,BRASS,48)
	ring.ring(.556,.626,.079,.014,INK,48,Metalwork.SEATED)
	for j in 16:
		var a := TAU*j/16
		if j%4==0:
			ring.bar(a,.35,.588,.081,.082,.036,BRASS)
		else:
			ring.bar(a,.565,.619,.027,.091,.01,EDGE)
	ring.bar(PI/2,.56,.732,.116,.117,.036,Color("58eee1"))
	return ring.bake()

func build_spindle(root: Node3D, h: float):
	# The carrier follows both the construction cam and the tour eaves.
	var carrier := group(root,UP*(h+1.43))
	carrier.set_meta("cap",true)
	drum(carrier,Vector3.ZERO,0.26,0.21,GOLD)
	spindle = joint(carrier,UP*0.105)
	spindle.rotation.y = -root.rotation.y
	spindle_axle = drum(spindle,UP*0.08,ROOF_SHAFT,1.0,BRONZE,-1,12)
	mill_wheels.clear()
	mill_locks.clear()
	for j in 4:
		var wheel := MeshInstance3D.new()
		register_wheel(wheel,driver_castings,0.46)
		wheel.material_override = metal
		wheel.position = UP*(0.16+j*MILL_STEP)
		spindle.add_child(wheel)
		mill_wheels.append(wheel)
		mill_locks.append(mount_casting(wheel,lock_mesh))

func drive_mill(state):
	if not is_instance_valid(spindle): return
	var level: int = state.levels[0]
	spindle.visible = level>0 or state.jobs.has(0)
	spindle.scale = Vector3.ONE/sites[0].scale.x
	var pending: bool = state.workshop_order==0 or state.seated[0]>0
	var count := maxi(0,level-1)+int(level>0 and (state.jobs.has(0) or pending))
	var height := roof_height(state,0)
	spindle_axle.position.y = height/2
	spindle_axle.scale.y = height
	for i in 4:
		var wheel: Node3D = mill_wheels[i]
		wheel.visible = i<count
		if not wheel.visible: continue
		var angle: float = state.seated[0] if pending and i==level-1 else motion*state.local_ratio(0)+state.mill_offsets[i]
		wheel.rotation.y = -fmod(angle,TAU)

func workshop(i, level, pos):
	var root := group(self,pos)
	sites[i] = root
	# The Bell is carried by the moving clock housing. This site
	# remains the carriage datum on the central plate.
	if i == 3: return
	# Keep the staged shutter and the paid foundation on identical flats.
	root.rotation.y = MILL_YAW if i == 0 else -0.34
	if not level: return
	var plinth := drum(root,UP*PLINTH_HEIGHT/2,1.43,PLINTH_HEIGHT,BRONZE,-1,12)
	if i in [1,2]: plinth.name = "Plinth"
	drum(root,UP*0.24,1.34,0.12,GOLD if level else "936947",-1,12)
	if i == 0:
		root.scale = Vector3.ONE * minf(1.0,0.61+0.13*level)
	var h = 1.18 + level*0.16
	root.set_meta("span",h)
	if i==1: press.build_housing(self,root,h)
	elif i==2: skyport.build_housing(self,root,h)
	else: box(root,UP*(0.3+h/2),Vector3(1.85,h,1.63),"5a4540").set_meta("rise",h)
	for x in [-0.86,0.86]:
		for z in [-0.76,0.76]:
			box(root,Vector3(x,0.3+h/2,z),Vector3(0.19,h,0.19),BRONZE).set_meta("rise",h)
	for side in 4:
		var wall := group(root,UP*(0.3+h/2))
		wall.set_meta("window",true)
		wall.rotation.y = side*PI/2
		if side%2==0: wall.position.z = -cos(wall.rotation.y)*0.11
		if i==2:
			wall.set_meta("ports",true)
			skyport.fit_ports(self,wall)
			continue
		for x in [-0.38,0.38]:
			if i==0 and side==0:
				if x>0: continue
				# A low row of furnace lights leaves a dark backplate
				# behind the enamel index at every workshop height.
				wall.position.y -= 0.40
				box(wall,Vector3(x,0,0.94),Vector3(0.60,0.32,0.09),DARK)
				for pane in [-0.16,0.0,0.16]:
					box(wall,Vector3(x+pane,0,1),Vector3(0.097,0.19,0.05),LIT)
				box(wall,Vector3(x,-0.16,0.96),Vector3(0.64,0.04,0.13),GOLD)
				continue
			if i==1 and side==0:
				box(wall,Vector3(signf(x)*0.62,0,0.94),Vector3(0.25,0.77,0.09),DARK)
				box(wall,Vector3(signf(x)*0.62,0,1),Vector3(0.136,0.61,0.05),LIT)
				continue
			box(wall,Vector3(x,0,0.94),Vector3(0.53,0.75,0.09),DARK)
			box(wall,Vector3(x,0,1),Vector3(0.24,0.53,0.05),LIT)
			box(wall,Vector3(x,0,1.04),Vector3(0.29,0.06,0.04),DARK)
	for j in 3:
		var tier := drum(root,UP*(0.55+h+0.35*j),1.69-0.39*j,0.48,["943e29",ROOF,"39475e"][i],1.16-0.39*j,4)
		tier.rotation.y = PI/4
		tier.set_meta("tier",j)
		var trim := drum(root,UP*(0.335+h+0.35*j),1.7-0.39*j,0.064,GOLD,-1,4)
		trim.rotation.y = PI/4
		trim.set_meta("tier",j)
	for j in 4:
		# Bolt the finial to the second eave. Its foot enters the gilt
		# band, while the cap clears the pitched roof at the inner edge.
		var finial := group(root,ring_point(PI/4+j*PI/2,1.20,h+0.68))
		drum(finial,UP*0.116,0.12,0.232,BRONZE,0.099,8)
		drum(finial,UP*0.23,0.119,0.048,GOLD,-1,8)
		drum(finial,UP*0.37,0.104,0.232,ROOF,0.025,8)
		drum(finial,UP*0.50,0.032,0.06,GOLD,-1,6)
	if i==0: build_spindle(root,h)
	elif i==1: build_works(root,h)
	else: build_jack(root,h)
	if i == 0:
		build_mill_face(root,h)
		fit_mill_face(h)
	elif i == 1:
		for x in FLUES:
			build_flue(root,h,x)

# One hollow casting per stack. The shaft, bands and open lip extend
# together from a fixed roof flashing. Keep the rear wall behind the
# complete swept cylinder of the 20-tooth follower.
func build_flue(root: Node3D, h: float, x: float):
	var boot := group(root,Vector3(x,h+0.68,-0.39))
	boot.set_meta("chimney",true)
	mount_casting(boot,flue_meshes[x])

func cast_flue(x: float) -> Mesh:
	var length := 1.54+x/2
	var m := Metalwork.new(true)
	var top := 0.0
	for band in [[length-0.54,0.204,Color("6e3630")],
			[0.055,0.235,BRASS],[0.065,0.204,INK],[0.032,0.223,COPPER],
			[0.19,0.196,Color("73362e")],[0.034,0.224,BRASS],
			[0.11,0.258,INK],[0.054,0.258,BRASS]]:
		var height: float = band[0]
		m.ring(0.144,band[1],top+height/2,height,band[2],16)
		top += height
	m.ring(0,0.144,top-0.20,0.02,Color("1a0f15"),16)
	return m.bake()

# Leave the foundation and its revolving collar on the drive. Split
# finished workshops at the sill and eaves so the cinematic lift cannot
# drag the foundation off the shaft or deform a spinning gear.
func seal_site(id: int):
	var site: Node3D = sites[id]
	if id==1 and is_instance_valid(press.register): press.register.free()
	if id==2 and is_instance_valid(skyport.register): skyport.register.free()
	if not site.has_meta("span"):
		Batch.bake_upright(site)
		return
	var span: float = site.get_meta("span")
	var parts := site.get_children()
	var frame := group(site,UP*0.3)
	var crown := group(site,UP*(0.3+span))
	for part in parts:
		if part.has_meta("joint"): continue
		if part.has_meta("rise") or part.has_meta("window"):
			part.reparent(frame)
		elif part.position.y>0.5:
			part.reparent(crown)
	for section in [frame,crown]:
		section.set_meta("joint",true)
		Batch.bake_upright(section)
	Batch.bake_upright(site)
	workshop_lifts[id] = [frame,crown,span]

func lift_workshop(id: int, t: float):
	if not workshop_lifts.has(id): return
	var lift: Array = workshop_lifts[id]
	# The lower pinion must clear the collar even at rest.
	var height := lerpf(1.23 if id==0 else (1.29 if id==1 else 0.48),lift[2],t)
	lift[0].scale.y = height/lift[2]
	lift[1].position.y = 0.3+height
	if id==0: fit_mill_face(height)

const Assembly = preload("res://assembly.gd")

# A traveling carriage runs around each live foundation. Its angular
# position follows the crankshaft, while its telescoping uprights show work.
const RADII = [1.72,1.72,1.72,2.14,2.17,2.17,2.72,2.72,2.82]
const RIM_SEAT := 0.25

# Keep the bearing above the bridge. A shallow hoop leaves the
# Cloudspire rail visible from the lowest orbit.
static func rim_depth(id: int) -> float:
	return 0.0775 if id==7 else 0.31

static func rim_height(id: int) -> float:
	return RIM_SEAT+rim_depth(id)

static func post_height(id: int) -> float:
	# The Meridian carriage passes under the outboard dial pinion.
	if id==8: return 0.89
	return 1.54 if id<3 else 2.35

# Build all lift rims before the first wind. Only the mesh
# resources are shared. Simultaneous lifts need independent transforms.
var hoop_castings: Array[Mesh] = []
var post_castings := []

const HOOP_MARKS := 48

func cast_hoop(id: int) -> Mesh:
	var hoop := Metalwork.new(true)
	hoop.ring(0.975,1.0,0.0,2*HOOP_HALF,BRASS,72)
	for i in HOOP_MARKS:
		# Distinguish the moving race from the stationary shoe. Keep
		# all 48 physical graduations available to the hand guide.
		if id<4 and i%4==0:
			hoop.bar(i*TAU/HOOP_MARKS,0.964,1.031,0.062,0.021,0.032,Color("54ebed") if i%12==0 else GOLD)
		else: hoop.bar(i*TAU/HOOP_MARKS,0.964,1.031,0.028,0.021,0.032,EDGE)
	if id>=4:
		var depth := rim_depth(id)
		hoop.ring(0.975,1,0.021-depth,0.042,BRASS,72)
		for i in 12:
			hoop.bar(i*TAU/12,0.978,1,0.04,0.01-depth/2,depth-0.064,Color(BRONZE))
			hoop.bar(i*TAU/12,0.963,1.027,0.078,0.036,0.033,Color("54ebed"))
	return hoop.bake()

# Stationary shoe on the outer band of the feed journal. The
# thrust race supports the traveling hoop along its entire sweep.
const SHOE_Y := 0.238
const HOOP_HALF := 0.022
var thrust_race: ArrayMesh

func cast_thrust_race() -> ArrayMesh:
	var m := Metalwork.new()
	m.bar(0,1.46,1.57,0.128,0.374,2*(0.374-SHOE_Y),Color(BRONZE))
	m.bar(0,1.45,1.58,0.15,0.32,0.046,BRASS)
	m.bar(0,1.455,1.745,0.15,0.55,0.10,Color(DARK))
	m.bar(0,1.48,1.735,0.166,0.61,0.056,BRASS)
	m.ring(1.645,1.743,0.658,0.064,Color(BRONZE),72)
	m.ring(1.668,1.731,0.696,0.024,Color(DARK),72)
	for i in 24:
		m.bar(i*TAU/24,1.727,1.75,0.063,0.658,0.038,EDGE)
	return m.bake()

func prepare_carriages():
	thrust_race = cast_thrust_race()
	hoop_castings.assign([cast_hoop(0),cast_hoop(4),cast_hoop(7)])
	var posts := Node3D.new()
	for i in 4:
		var p := ring_point(PI/4+i*PI/2,1.0)
		drum(posts,p+UP*0.38,0.025,0.76,BRONZE,-1,6)
		for h in [0.09,0.6]:
			drum(posts,p+UP*h,0.04,0.054,GOLD,-1,6)
		drum(posts,p+UP*0.74,0.052,0.09,LIT,-1,8)
	Batch.bake_upright(posts)
	for piece in posts.get_children():
		post_castings.append([piece.mesh,piece.material_override,piece.cast_shadow])
	posts.free()

func carriage(id: int) -> Node3D:
	var root := group(self,Vector3.ZERO)
	var rim := MeshInstance3D.new()
	rim.mesh = hoop_castings[2 if id==7 else int(id>=4)]
	rim.material_override = metal
	root.add_child(rim)
	var posts := group(root,Vector3.ZERO)
	posts.name = "Posts"
	for casting in post_castings:
		var piece := MeshInstance3D.new()
		piece.mesh = casting[0]
		piece.material_override = casting[1]
		piece.cast_shadow = casting[2]
		posts.add_child(piece)
	if id in [1,2]:
		var race := MeshInstance3D.new()
		race.mesh = thrust_race
		race.name = "ThrustRace"
		race.material_override = metal
		root.add_child(race)
		race.top_level = true
		var aim: Vector3 = Transmission.PLOTS[3]-Transmission.PLOTS[id]
		race.rotation.y = atan2(aim.x,aim.z)
	cranks[id] = root
	return root

func sample_opening(state, first: bool):
	# The larger plate rises under the winding bench before the walls move.
	var lift := smoothstep(0.0,STARTER_DEPLOYED,state.progress(0)) if first else 1.0
	spare.position.x = START_SOCKET.x-START_SPARE.x if first else 0.0
	spare.visible = (state.starting() or first) and not loose.visible
	var fold := smoothstep(0.14,0.52,lift) if first else 0.0
	bench.visible = not state.levels[0] and fold<0.999
	bench.scale = Vector3.ONE*maxf(0.001,1-fold)
	bench.position.z = lerpf(3.02,LIFT_AXIS.z,fold)
	if bench.visible: light_lamps(state)
	deck.visible = first or state.levels[0] > 0
	# Form the teeth at full pitch only once the arbor has cleared the
	# lower winding idler. Keep the spindle visible throughout the lift.
	var face := smoothstep(0.31,STARTER_DEPLOYED,state.progress(0)) if first else 1.0
	deck_pinion.visible = face>0.001
	deck_pinion.scale.y = 0.48*maxf(0.001,face)
	var deploy := smoothstep(0.0,0.14,lift)
	deck.scale = Vector3.ONE*maxf(0.001,deploy*lerpf(0.42,1.0,lift))
	bench.position.y = -0.25*fold
	deck.rotation.y = -0.6*(1.0-lift)
	deck.position = LIFT_AXIS-deck.basis*LIFT_AXIS
	deck.position.y = lerpf(-1.0,-2.04,deploy)*(1-smoothstep(0.45,1,lift))
	var sole := -0.25*fold*(1-smoothstep(0.72,0.89,lift))
	winding_rail.visible = first and sole< -0.001
	winding_rail.position.y = sole
	winding_rail.scale.y = maxf(0.001,-sole)
	var foot := deck.position.y+deck.scale.y*DECK_TOP
	var span := sole-0.95*(1-fold)-foot
	lift_column.visible = first and span>0.001
	lift_column.position.y = foot
	lift_column.scale = Vector3(maxf(0.001,deploy),maxf(0.001,span),maxf(0.001,deploy))
	# Keep contact through the bench, rail and column handoffs. The
	# backed plate overtakes the column in the last part of the lift.
	var support := foot
	if winding_rail.visible:
		support = winding_rail.position.y+winding_rail.scale.y
	elif bench.visible:
		support = bench.position.y
	elif lift_column.visible:
		support = lift_column.position.y+lift_column.scale.y
	lower_bearing.position.y = support
	lower_bearing.scale.y = INPUT_SEAT-support
	# Lift the journals with the deck. The sliding pinions themselves
	# are keyed to input travel, independent of output gear changes.
	var journals := smoothstep(0.15,0.21,state.progress(0)) if first else 1.0
	wings.visible = deck.visible and journals>0.001
	# Follow the moving plate while retaining independent finish materials.
	# Extend each journal from its foot in the backing plate.
	var lift_scale := maxf(0.001,journals)
	wings.transform = deck.transform*Transform3D(Basis.from_scale(Vector3(1,lift_scale,1)),Vector3.DOWN*JOURNAL_DEPTH*(1-lift_scale))
	sites[0].position = state.PLOTS[0]
	if first:
		sites[0].position = deck.transform*state.PLOTS[0]
		sites[0].scale = Vector3.ONE*0.74*deck.scale.x
		sites[0].rotation.y = MILL_YAW+deck.rotation.y

# The incoming wheel waits above the rotating teeth at its meshing
# angle. After first face contact the input carries it down the shaft.
func turn_flanks(state, input: float, fitting: bool):
	var stroke := 1.0
	var span := 0.0
	var seating := fitting or not flank_finish.originals.is_empty()
	if fitting:
		var job: Dictionary = state.jobs[0]
		span = job.angle/state.local_ratio(0)
		stroke = (input-job.wing_origin)/span if job.has("wing_origin") else state.progress(0)
		if flank_finish.originals.is_empty():
			flank_finish.attach([wings])
		flank_finish.sample(clampf(inverse_lerp(PICKUP[0],0.50,stroke),0,1))
	elif seating:
		flank_finish.clear()
	if seating: flank_slide.sample(stroke)
	for j in flank_drives.size():
		var drive: Array = flank_drives[j]
		var wheel: Node3D = drive[0]
		var contact: float = PICKUP[j%2]
		var angle := input
		if seating:
			if stroke<contact:
				angle += span*(contact-stroke)
				wheel.position.y = TOOTH_HEIGHT+0.045*smoothstep(0,0.06,contact-stroke)
			else:
				wheel.position.y = TOOTH_HEIGHT*(1-smoothstep(contact,contact+0.04,stroke))
		wheel.rotation.y = fmod(angle*drive[1]*0.5+drive[2],TAU)

func drive_carriage(state, id: int):
	# Only the hoist advances when its one-way clutch overruns.
	var turn: float = state.output_angle-state.jobs[id].get("hoop_origin",0.)
	if id in [1,2] and not state.levels[id]:
		turn += state.jobs[id].get("roof_hand",0.0)
	cranks[id].rotation.y = fmod(turn,TAU)
	if id in [1,2]:
		var hoist = press if id==1 else skyport
		if is_instance_valid(hoist.register):
			hoist.hand.rotation.y = cranks[id].rotation.y-sites[id].rotation.y
			var closed := .66*(Assembly.LAUNCH_SCALE if id==2 else 1.)
			hoist.register.visible = state.progress(id)<COVERED+(1.-COVERED)*closed

func sample_builds(state, shafts = null):
	orrery_stroke = state.prepared[1]
	var sync: bool = shafts==null
	if sync: shafts = state.shafts
	for id in rising.keys():
		var t: float = state.progress(id)
		if id<3 and finishes[id].travel>=0:
			if t>=1: finishes[id].clear()
			else: finishes[id].sample(t)
		# The first part of a roof upgrade seats the new wheel. The
		# existing walls stay where they are until the ratchet stops.
		if id in [0,1,2] and state.levels[id]:
			var start: float = state.jobs[id].get("wall_start",state.SEAT_LIMIT) if state.jobs.has(id) else state.SEAT_LIMIT
			t = maxf(0,(t-start)/(1-start))
		if id==0 and not state.levels[0]:
			t = clampf((t-0.16)/0.84,0,1)
		var fitting: bool = id in [1,2] and not state.levels[id]
		rising[id].sample(clampf((t-COVERED)/(1.0-COVERED),0,1) if fitting else t)
		if id==0:
			var span: float = sites[0].get_meta("span")
			if state.levels[0]: fit_mill_face(span-0.16*(1-smoothstep(0,1,t)))
			else: fit_mill_face(span,t)
		if id in [1,2]:
			if fitting:
				# Replace the closed cover with the solid plinth once the
				# assembly underneath is completely out of sight.
				var base := sites[id].get_node("Plinth") as MeshInstance3D
				base.visible = t>=COVERED
				base.scale = Vector3.ONE
				base.position.y = PLINTH_HEIGHT/2
				base.rotation.y = 0
		if id == 0 and state.jobs.has(0) and state.levels[0] in [1,2]:
			sites[0].scale = Vector3.ONE*(0.61+0.13*(state.levels[0]+smoothstep(0,1,t)))
		if t >= 1.0:
			if id == 0:
				# A long frame can skip the last part of deck deployment.
				sites[id].rotation.y = MILL_YAW
				sites[id].scale = Vector3.ONE * minf(1.0,0.61+0.13*state.levels[0])
			seal_site(id)
			rising.erase(id)
	var first: bool = state.levels[0] == 0 and state.jobs.has(0)
	# A full sync also seats the plate after completion or save restore.
	# During play only the opening lift changes the foundation.
	if first or sync: sample_opening(state,first)
	if not state.levels[1] and state.jobs.has(1):
		village.position.y = -2.2*(1.0-smoothstep(0.33,0.94,state.progress(1)))
	tower_progress(state)
	drive_roofs(state)
	update_bearings(state)
	districts.sample_builds(state)
	var live: Array = state.jobs.keys()
	if state.workshop_order in [1,2]: live.append(state.workshop_order)
	update_funding(state)
	for k in 5:
		if state.prepared[k]>0 or state.parked_rim(k+1) or state.open_orrery(k+1): live.append(k+4)
	for id in cranks.keys():
		if id not in live:
			cranks[id].free()
			cranks.erase(id)
	for id in live:
		var ring: Node3D = cranks[id] if cranks.has(id) else carriage(id)
		var waiting: bool = state.planned_job()==id
		var rim := ring.get_child(0) as MeshInstance3D
		var finish := funding_finish if waiting else metal
		if rim.material_override!=finish: rim.material_override = finish
		var t: float = state.progress(id) if state.assembling(id) else 0.0
		if waiting and id in [1,2]:
			funded_stroke = state.seated[id]
			t = funded_stroke/(state.WORK[id][0]*state.work_factor())
		var radius: float = RADII[id]
		var height := smoothstep(0.18 if first and id==0 else 0.0,0.32 if first and id==0 else 0.19,t)*(1.0-smoothstep(0.75,1,t))
		# Clear the center before a hand stroke moves inside the rim.
		if id==7 or (id==6 and state.projects[2]!=2) or id==5 or (id==4 and state.projects[0]==1):
			height *= 1-smoothstep(0.14,0.25,t)
		var dock: Node3D = districts.docks[id-3] if id>=4 else null
		var size := dock.scale.x if dock else (deck.scale.x if first and id==0 else 1.0)
		ring.position = dock.position if dock else sites[id].position
		# A fixed plane keeps the rim under the pointer as the posts extend.
		var extension := 1.0-smoothstep(0.92,1,t) if id>=4 else 1.0
		if dock:
			ring.position.y += lerpf(RIM_SEAT,rim_height(id),extension)*size
		elif id<3:
			# Retract the posts above the turning shaft. Even at the
			# bottom of the stroke the rim must clear its brass collars.
			ring.position.y += 0.68+0.05*height
			# The thrust race supports the rim before the uprights extend.
			extension = (1.-smoothstep(.92,1.,t)) if id in [1,2] else minf(1,height*4)
		else:
			ring.position.y += 0.05+0.24*height
		ring.scale = Vector3(radius,maxf(0.001,extension),radius)*size
		var posts := ring.get_node("Posts") as Node3D
		posts.scale.y = maxf(0.001,height*post_height(id))
		posts.visible = height>0.005
		if id<4 and waiting: ring.rotation.y = 0.
		elif id<4: drive_carriage(state,id)
		else: ring.rotation.y = fmod(-shafts[id-4],TAU)
		ring.visible = (dock.visible and extension>0.005) if dock else (extension>0.005 if id in [1,2] else height>0.005)
		if id in [1,2]:
			var race := ring.get_node("ThrustRace") as MeshInstance3D
			var top: float = ring.position.y-sites[id].position.y-HOOP_HALF*ring.scale.y
			var span := (top-SHOE_Y)/(0.73-HOOP_HALF-SHOE_Y)
			race.scale.y = span
			race.position = sites[id].position+UP*SHOE_Y*(1-span)

func sync_sections(state):
	walker_count = 1+state.levels[0]+state.levels[1]+state.levels[2]
	village.visible = state.levels[1] > 0 or state.jobs.has(1)
	village.position.y = 0
	citadel.visible = state.levels[2] > 0 or state.jobs.has(2)
	refresh_plots(state)
	sample_builds(state)

func refresh_plots(state):
	for i in 4:
		sites[i].visible = state.jobs.has(i) or state.levels[i] > 0 or (i > 0 and state.available(i))

func start_finish(i: int, t: float):
	var roots := [sites[i]]
	var skip := []
	# The plate carries all three branches. Leave later shafts and
	# hand controls independent of the first mill lift.
	if i==0:
		roots.append(deck)
		for other in [1,2]:
			skip.append(takeoffs[other].assembly)
			skip.append_array(mounts[other])
	else:
		roots.append(takeoffs[i].assembly)
		if i==1: roots.append(village)
		if i==2:
			roots.append(citadel)
			skip = [upper,roof,bell_ring,bell_insert]
		# The closed shutter already has its bronze finish before funding.
		skip.append(sites[i].get_node("Plinth"))
	for feed in feeds:
		if i==0 and feed[2]!=0: skip.append(feed[0])
		elif i!=0 and feed[2]==i: roots.append(feed[0])
	finishes[i].attach(roots,skip)
	finishes[i].sample(t)

func populate(state, changed := -1):
	motion = state.output_angle
	if changed<0 or changed==2: prepare_workshops(state.jack_lead())
	districts.refresh(state, changed >= 0)
	# Upgrades replace only the altered site. Completed workshops and their
	# animation clocks stay alive while a neighbouring site is built.
	for i in 4:
		if changed >= 0 and i != changed:
			continue
		if sites[i]:
			if i<3: finishes[i].clear()
			rising.erase(i)
			workshop_lifts.erase(i)
			sites[i].free()
	wheel_parts = wheel_parts.filter(func(row): return is_instance_valid(row[0]))
	gears = gears.filter(func(g): return is_instance_valid(g[0]))
	for i in 4:
		if changed >= 0 and i != changed:
			continue
		workshop(i,state.levels[i]+int(state.jobs.has(i)),state.PLOTS[i])
		if state.jobs.has(i):
			if i==1 and not state.levels[1]: press.fit_register(self)
			if i==2 and not state.levels[2]: skyport.fit_register(self)
			if i<3 and not state.levels[i]:
				start_finish(i,state.progress(i))
			rising[i] = Assembly.new()
			rising[i].workshop(sites[i],state.levels[i] > 0)
		else:
			seal_site(i)
	sync_sections(state)
	# Regroup after replacements, even when the number of gears and
	# the restored shaft angles have not changed.
	central_gears.clear()
	for group in dock_gears: group.clear()
	for gear in gears:
		if gear.size()>4: dock_gears[gear[4]].append(gear)
		else: central_gears.append(gear)
	last_shaft.resize(dock_gears.size())
	last_shaft.fill(INF)
	clock_shaft = INF
	# Restored jobs must already be in phase before the first tick.
	turn_gears(state,state.input_angle,state.shafts)
	if walkers.is_empty():
		var bot := group(self,Vector3.ZERO)
		drum(bot,UP*0.23,0.15,0.34,ROOF,0.19,8)
		box(bot,UP*0.5,Vector3(0.38,0.29,0.32),GOLD)
		box(bot,Vector3(0,0.51,0.17),Vector3(0.29,0.13,0.03),DARK)
		for x in [-0.075,0.075]:
			box(bot,Vector3(x,0.51,0.2),Vector3.ONE*0.059,LIT)
		Batch.bake_upright(bot)
		# Share a single instanced draw per worker material across the whole track.
		for piece in bot.get_children():
			var group_mesh := MultiMeshInstance3D.new()
			group_mesh.multimesh = MultiMesh.new()
			group_mesh.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			group_mesh.multimesh.mesh = piece.mesh
			group_mesh.multimesh.instance_count = 16
			group_mesh.material_override = piece.material_override
			group_mesh.cast_shadow = piece.cast_shadow
			add_child(group_mesh)
			walkers.append(group_mesh)
		bot.free()

func build(state):
	crank_angle = state.crank
	rng.seed = 57
	funding_finish.shader = preload("res://funding.gdshader")
	funding_finish.set_shader_parameter("use_mesh_color",true)
	funding_finish.set_shader_parameter("polish",.79)
	metal.shader = PATINA
	metal.set_shader_parameter("use_mesh_color",true)
	metal.set_shader_parameter("polish",0.79)
	terrain()
	loose = group(self,Vector3.ZERO)
	loose.set_meta("joint",true)
	gear(loose,Vector3.ZERO,0.46,16,false,0.0,0.0,COPPER)
	loose_wheel = wheel_parts.back()
	loose_castings = loose_wheel[1]
	driver_castings = castings(0.46,16,0.46*0.21,COPPER,false,true,ROOF_BORE)
	lock_mesh = Library.lookup("part_mill_lock",cast_mill_lock)
	loose.hide()
	Batch.bake_upright(self)
	add_child(spring)
	spring.position = handwheel.get_parent().position.slide(UP)
	spring.build(metal)
	tower(state.PLOTS[3])
	Batch.bake_upright(citadel)
	prepare_carriages()
	add_child(districts)
	populate(state)

func turn_gears(state, input: float, shafts: Array):
	for g in central_gears:
		var angle: float = input/Train.INPUT_RATIO if g[3] else motion
		g[0].rotation.y = fmod(angle*g[1]+g[2],TAU)
	for i in dock_gears.size():
		var shaft: float = shafts[i]
		# The sliding follower has its own stop before tooth contact.
		# A held shaft can still have a job handoff or a new cam angle.
		var job = state.jobs.get(i+4)
		if not job and shaft==last_shaft[i]: continue
		last_shaft[i] = INF if job else shaft
		for g in dock_gears[i]:
			var angle := shaft
			if g.size()>5 and job and state.projects[i]==g[5][0]:
				var to_contact: float = job.left-job.angle*(1.0-g[5][1])
				if to_contact>0: angle = state.shafts[i]+to_contact
			g[0].rotation.y = fmod(angle*g[1]+g[2],TAU)

var die_collars: Array[MeshInstance3D] = []
var die_position := -1.

func drive_dies(s,delta: float):
	if not s.levels[0]:
		for collar in die_collars: collar.hide()
		die_position = -1.
		return
	if die_collars.is_empty():
		for i in 2:
			# The enamel lip starts at .19r. Seat on the hub, outside
			# the .072 bore, and stay inside the lip through the stroke.
			var m := Metalwork.new(true)
			m.ring(.076,.134,.055,.110,Color(BRONZE),24)
			m.ring(.076,.137,.119,.018,Color(GOLD),24,Metalwork.SEATED)
			m.ring(.077,.131,.137,.018,Color("3de4da"),24,Metalwork.SEATED)
			for k in i+1:
				m.bar(k*PI,.082,.126,.032,.149,.006,INK)
			var part := mount_casting(flank_wheels[i],m.bake())
			part.position.y = gear_height(.047*16)*.8
			die_collars.append(part)
	var goal := float(s.twin_press)
	if die_position==goal: return
	die_position = goal if die_position<0 else move_toward(die_position,goal,absf(delta)*6.)
	for i in 2:
		die_collars[i].show()
		die_collars[i].scale.y = .28+.72*(die_position if i else 1.-die_position)

func tick(delta, state, rewind_travel := 0.0):
	drive_dies(state,delta)
	press.clutch(state.twin_press,delta,state.knob_position(state.bank_stop()))
	time += delta
	RenderingServer.global_shader_parameter_set("world_time",time)
	kick = move_toward(kick,0,absf(delta)*6)
	if not taps_pending():
		tap_target = -INF
		crank_angle = state.crank
	if bench.visible: light_lamps(state)
	handle.rotation.y = -fmod(crank_angle,TAU)
	spring.sample(state)
	# After a reverse drag the handle travels freely to the next tooth.
	# Only the remaining part of a tap is still owed to the input shaft.
	if crank_angle>=pawl_contact or not taps_pending(): pawl_contact = -INF
	var correction := -pending_input()
	var ratio := Transmission.ratio(state.drive)
	var input: float = state.input_angle+correction+rewind_travel/ratio
	motion = state.output_angle+correction*ratio+rewind_travel
	pendulum.rotation.z = 0.36*sin(motion*1.7)
	if not state.levels[3] and toll_age<DECAY:
		toll_age = DECAY
		great_bell.rotation.x = 0
		clapper.rotation.x = 0
	toll(delta)
	turn_shafts(input,motion,state.drive)
	drive_takeoffs(state)
	# Drive every pickup through the ring. Wrap only the rendered
	# transforms, never the travel passed to a reduction or speedup.
	var fitting: bool = not state.levels[0] and state.jobs.has(0)
	var progress: float = state.progress(0) if fitting else 1.0
	belt.fit(progress,STARTER_DEPLOYED)
	var driver: float = state.race_input(correction*ratio+rewind_travel)
	belt.turn(driver)
	race_driver.rotation.y = fmod(race_phase+driver,TAU)
	var race_angle: float = driver*Transmission.trains[0][0].steps[Train.RACE]
	distribution.rotation.y = fmod(race_angle,TAU)
	drive_feeds(state)
	# Rewind is visual only. Propagate its extra input through each
	# engaged branch without turning saved work back or minting brass.
	var shafts: Array = state.shafts
	var turns: Array = state.turns
	if rewind_travel!=0:
		shafts = shafts.duplicate()
		turns = turns.duplicate(true)
		for k in shafts.size():
			var slot: int = state.couplings[k]
			if not slot or state.parked_rim(k+1): continue
			turns[k][slot-1] += rewind_travel
			shafts[k] += rewind_travel*Transmission.gearing(slot)
	var deploying := not districts.deploying.is_empty()
	districts.deploy(motion)
	var moved: bool = state.workshop_order in [1,2] and state.seated[state.workshop_order]!=funded_stroke
	if deploying or moved or state.windmill_next or not state.jobs.is_empty() or state.order: sample_builds(state,shafts)
	elif state.open_orrery(2):
		if not cranks.has(5) or orrery_stroke!=state.prepared[1]: sample_builds(state,shafts)
		else:
			drive_roofs(state)
			cranks[5].rotation.y = fmod(-shafts[1],TAU)
	else:
		drive_roofs(state)
		if state.workshop_order>=0: update_funding(state)
	districts.tick(race_angle,state,shafts,turns)
	turn_flanks(state,input,fitting)
	turn_gears(state,input,shafts)
	districts.update_sockets()
	if clock_shaft!=shafts[1]:
		clock_shaft = shafts[1]
		for clock in clocks: clock.turn(clock_shaft)
	if districts.group_repeated: districts.update_repeated()
	# Fill free track slots without teleporting workers already on patrol.
	patrol += delta*0.145
	for piece in walkers:
		piece.multimesh.visible_instance_count = walker_count if deck.visible and deck.position.y == 0 else 0
	if deck.visible:
		for i in walker_count:
			var a := patrol + TAU*float((i*7)%16)/16
			var p := path_point(a,0.21+absf(sin(time*6+i))*0.034)
			var pose := Transform3D(Basis(UP,a+PI/2),p)
			for piece in walkers: piece.multimesh.set_instance_transform(i,pose)
