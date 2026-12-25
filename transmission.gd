extends Node3D
## The bridge carries two live shafts. Friction clutches at
## both ends isolate the idle pair, including during hand operation.
const Batch = preload("res://batch.gd")
const State = preload("res://kingdom.gd")
const Metal = preload("res://metalwork.gd")
const UP = Vector3.UP
const PAYMENT_CAP := 4
const PAD_TOP = -0.0795
const TOOTH_HEIGHT = 0.105
const INPUT_TOP := -0.05
const HUB_TOP := 0.0775
const SHOULDER := HUB_TOP-0.023
const UNIT := 0.019
var origin: Vector3
var ports: Array[Vector3] = []
const GAP := 0.16
const FACE := 0.39
var tie: Node3D
var arms: Array[Node3D] = []
var feet: Array[Vector3] = []
const RETRACT_SECONDS := 0.15
var preview := Vector2.ZERO
var hand_on_fork := false
var last_pull := Vector2.ZERO
var pull_time := 0.0
var shafts: Array[Node3D] = []
var sleeves: Array[Node3D] = []
var wheels := []
const RETURN_START := 0.59
const RETURN_STOP := 1.04
const RETURN_FACE := 0.835
const RETURN_GAP := 0.07
const CROWN_HEIGHT := 0.108
var plates := []
var returns := []
var drums := []
var bearings := []
var positioners: Array[MeshInstance3D] = []
var selector_castings: Array
var punch: MeshInstance3D
var stamp_castings: Array
var feed_castings: Array
const PUNCH_TRAVEL := .048
const PUNCH_SEAT := .114
const GUIDE_TOP := .170
const GUIDE_BORE := .051
const STEM := .045
const STEM_LENGTH := .066
var axis: Vector3
var base: Node3D
var housing: Node3D
var head: Node3D
var winder: Node3D
var fitted: MeshInstance3D
var stack_key := 0

const GRIP_RADIUS := 0.63
const GRIP_Y := 0.115
var phase := 0.0
var cradle: Vector3
var dock_anchor: Vector3

# The gear is keyed to the pickup above the bridge input clutch.
# Opening the drum must leave the pickup connected to the city race.
func seat_gears(city,s,site: int):
	var count := 0
	var fine := 0
	for index in s.bridge_gears.size():
		if s.bridge_gears[index]!=site: continue
		if s.precision_gear(index): fine |= 1<<count
		count += 1
	var key := (count<<3)|fine
	if key==stack_key: return
	stack_key = key
	if not count:
		if fitted: fitted.hide()
		return
	var profile := ["bridge_stack",key]
	if not city.wheel_meshes.has(profile):
		city.wheel_meshes[profile] = city.press.jig.bridge_stack(count,fine)
	var mesh: ArrayMesh = city.wheel_meshes[profile]
	if not fitted:
		fitted = city.mount_casting(head,mesh)
		fitted.position = UP*.18
	else:
		fitted.mesh = mesh
		fitted.show()

func build(c, ends: PackedVector3Array, pin_top: float, region: int):
	var inner := region<=2
	origin = ends[0]+UP*0.76
	axis = (ends[1]-ends[0]).normalized()
	var tangent := axis.cross(UP).normalized()
	base = c.group(get_parent(),Vector3.ZERO)
	head = c.group(base,origin)
	# The landing and the two horizontal journals are cast into the
	# stationary case. The input spindle and the cap turn together.
	housing = c.group(base,origin)
	c.drum(housing,-UP*0.51,0.33,0.66,c.DARK,-1,16)
	for y in [-0.79,-0.67,-0.22]:
		c.drum(housing,UP*y,0.365,0.052,c.GOLD,-1,24)
	Batch.bake_upright(housing)
	var foot := pin_top-origin.y
	var end := -0.84
	c.drum(head,UP*((foot+end)/2),0.107,end-foot,c.BRONZE,-1,12)
	c.drum(head,-UP*0.1175,0.32,0.125,c.DARK,-1,16)
	c.drum(head,-UP*0.151,0.365,0.052,c.GOLD,-1,24)
	c.drum(head,Vector3.ZERO,0.41,0.11,c.GOLD,-1,20)
	# The index shares local +Z with the pickup's enamel spoke.
	# Keep it on the powered cap, clear of the independent hand key.
	c.drum(head,UP*0.0875,0.32,0.065,c.BRASS)
	c.drum(head,UP*0.13,0.295,0.02,c.INK)
	for i in range(1,6): c.drum(head,c.ring_point(i*TAU/6,0.241,0.155),0.033,0.03,c.BRASS,-1,6)
	c.drum(head,UP*0.16,0.058,0.04,c.GOLD,-1,10)
	c.box(head,Vector3(0,0.158,0.17),Vector3(0.076,0.036,0.216),"54ebed")
	Batch.bake_upright(head)
	# A concentric winding key sits on a separate sleeve from the
	# continuously driven head. Six grips match the spring ratchet.
	winder = c.group(base,origin)
	var key := Metal.new(true)
	key.ring(0.338,0.398,-0.091,0.045,c.BRONZE,24)
	for j in 6:
		key.bar(j*TAU/6,0.38,0.56,0.064,-0.091,0.038,c.BRASS)
	key.ring(0.51,0.72,-0.024,0.174,c.COPPER,36)
	key.ring(0.524,0.707,0.073,0.026,c.INK,36,Metal.SEATED)
	for j in 24:
		var index := j%4==0
		key.bar(PI/2+j*TAU/24,0.548 if index else 0.64,0.692,
			0.136 if index else 0.042,0.096,0.038 if index else 0.024,
			Color("61eee2") if index else c.BRASS)
	key.attach(winder,c.metal)
	# A sliding crossbeam meets the underside of the far landing.
	# Keep the beam beyond the last diagonal truss.
	tie = c.group(self,ends[1]+axis*0.12-UP*0.17)
	tie.basis = Basis.looking_at(tangent,UP,true)
	c.box(tie,Vector3.ZERO,Vector3(0.24,0.10,2.54),c.GOLD)
	Batch.bake_upright(tie)
	if not c.wheel_meshes.has("selector"):
		c.wheel_meshes["selector"] = [selector(c,false),selector(c,true),selector(c,true,true),selector(c,false,true),payment_cap(c)]
	selector_castings = c.wheel_meshes["selector"]
	for slot in [1,2]:
		var target := ends[1]+UP*0.76+tangent*(-1.05 if slot==1 else 1.05)
		ports.append(target)
		var arm = c.group(self,Vector3.ZERO)
		arms.append(arm)
		feet.append(target+axis*0.12-UP*0.88)
		var pad = c.group(arm,target)
		# The clutch is a rigid fork. The horizontal shaft lives below
		# both pitch circles, ending in the input bearing on each arm.
		var line := (target-origin).slide(UP).normalized()
		var frame = c.group(pad,-UP*0.65)
		frame.basis = Basis.looking_at(line,UP,true)
		c.box(frame,Vector3(0,0,-0.38),Vector3(0.31,0.14,0.90),c.DARK)
		for side in [-1,1]:
			c.box(frame,Vector3(side*0.12,0.08,-0.38),Vector3(0.052,0.06,0.82),c.GOLD)
		var offset := -line*0.76
		c.drum(pad,offset-UP*0.51,0.235,0.34,c.BRONZE,-1,16)
		c.drum(pad,offset+UP*((INPUT_TOP-0.34)/2),0.17,INPUT_TOP+0.34,c.DARK,-1,16)
		c.drum(pad,offset-UP*0.105,0.246,0.06,c.GOLD,-1,20)
		bearings.append(target+offset-UP*0.34)
		build_shaft(c,bearings.back(),slot,arm)
		# Both output axles enter the same drum under the district.
		var reach := axis*1.39-tangent*(-0.41 if slot==1 else 0.41)
		# A split cast saddle ties the output to the rim. Leave the
		# shaft visible between its two journal boxes.
		# The 52-tooth inner races run higher than the outer races.
		# Raise the entire return assembly, leaving the landing fixed.
		var drop := 0.28 if inner else 0.36
		var saddle = c.group(pad,-UP*drop)
		saddle.basis = Basis.looking_at(reach,UP,true)
		for side in [-1,1]:
			c.box(saddle,Vector3(side*0.21,-0.11,0.84),Vector3(0.072,0.11,1.11),c.BRONZE)
			c.box(saddle,Vector3(side*0.21,-0.04,0.84),Vector3(0.055,0.035,1.11),c.GOLD)
		var shoe := Vector3(0,drop-0.324,1.34)
		# The first half of the casting carries the crossbar joining
		# the output journals. The district unfolds from its midpoint.
		if slot==1:
			var seat: Vector3 = target+saddle.transform*shoe
			var half := absf((seat-ends[1]).dot(tangent))
			cradle = seat+tangent*half
			var bar = c.group(pad,cradle-target)
			bar.basis = Basis.looking_at(tangent,UP,true)
			c.box(bar,Vector3.ZERO,Vector3(0.18,0.104,2*half),c.DARK)
			c.box(bar,UP*0.052,Vector3(0.11,0.032,2*half),c.GOLD)
			c.drum(bar,UP*0.022,0.188,0.126,c.BRONZE,-1,16)
			# Open the dock from an exposed edge, so even the smallest
			# growing race stays outside the stationary casting.
			if region==4:
				c.box(bar,UP*(CROWN_HEIGHT-0.013),Vector3(0.376,0.026,0.16),c.GOLD)
				dock_anchor = cradle+UP*CROWN_HEIGHT+axis*0.188
			else:
				c.drum(bar,UP*(CROWN_HEIGHT-0.013),0.118,0.026,c.GOLD,-1,12)
				var depth := 0.128 if inner else 0.226
				c.drum(bar,-UP*depth/2,0.115,depth,c.BRONZE,-1,16)
				dock_anchor = cradle-UP*depth+axis*0.11
		c.drum(saddle,shoe,0.253,0.24,c.DARK,-1,16)
		c.drum(saddle,shoe+UP*0.12,0.269,0.061,c.GOLD,-1,16)
		c.drum(saddle,shoe+UP*0.169,0.16,0.052,c.BRONZE,-1,8)
		c.drum(saddle,shoe+UP*0.21,0.09,0.051,"54ebed",-1,6)
		# Terminate the moving tube on flat journal faces. Running the
		# last collar through the round shoe let it poke through its lid.
		for z in [RETURN_START-0.09,RETURN_STOP+0.09]:
			c.drum(saddle,Vector3(0,0,z),0.17,0.18,c.DARK,-1,16).rotation.x = PI/2
		var coupling = c.group(pad,-UP*drop)
		coupling.set_meta("joint",true)
		var rod = c.group(coupling,Vector3.ZERO)
		rod.basis = Basis.looking_at(reach,UP,true)
		build_return(c,rod)
		c.drum(pad,axis*0.12-UP*0.677,0.19,0.29,c.DARK,-1,16)
		# Seat the shoe inside the 0.24-wide crossbeam. Flare toward
		# the housing above, keeping the entire contact face supported.
		c.drum(pad,axis*0.12-UP*0.851,0.118,0.058,c.BRONZE,0.21,16)
		# Stop inside the 24-sided trim's apothem, including at the
		# corners of the coarser 16-sided housing.
		c.drum(pad,-UP*0.342,0.47,0.38,c.DARK,0.54,16)
		c.drum(pad,-UP*0.14,0.55,0.058,c.GOLD,-1,24)
		c.drum(pad,UP*(PAD_TOP-0.0205),0.51,0.041,c.DARK,-1,24)
		var pin := MeshInstance3D.new()
		pin.mesh = selector_castings[0]
		pin.material_override = c.metal
		pad.add_child(pin)
		pin.set_meta("joint",true)
		positioners.append(pin)
		if slot==2 and region in [1,4,5]:
			if not c.wheel_meshes.has("punch"):
				c.wheel_meshes["punch"] = [stamp(c,Color("ffab29")),stamp(c,Color("54ebed"))]
			punch = MeshInstance3D.new()
			stamp_castings = c.wheel_meshes["punch"]
			if region==1:
				if not c.wheel_meshes.has("four_die"):
					c.wheel_meshes["four_die"] = [feed_head(c,Color("ffab29")),feed_head(c,Color("54ebed"))]
				feed_castings = c.wheel_meshes["four_die"]
			punch.mesh = stamp_castings[0]
			punch.material_override = c.metal
			punch.visible = false
			pin.add_child(punch)
		var teeth: Vector2i = State.LOCAL[slot-1]
		var pair := []
		for j in 2:
			var pos := target-line*(0.76 if j==0 else 0.0)
			var rotor = c.group(arm,pos)
			var profile_key := ["fork",slot,j]
			if not c.wheel_meshes.has(profile_key):
				var seat := INPUT_TOP if j==0 else PAD_TOP
				var paint: Color = c.COPPER if slot==1 else c.BRASS
				c.wheel_meshes[profile_key] = [fork_wheel(c,teeth[j],seat,paint,Metal.Detail.FULL),
					fork_wheel(c,teeth[j],seat,paint,Metal.Detail.DISTANT)]
			var wheel := MeshInstance3D.new()
			c.register_wheel(wheel,c.wheel_meshes[profile_key],UNIT*teeth[j])
			wheel.material_override = c.metal
			rotor.add_child(wheel)
			pair.append(rotor)
		pair.append(c.mesh_phase(atan2(line.x,line.z),0.0,teeth.x,teeth.y))
		wheels.append(pair)
		Batch.bake_upright(pad)

# The return clutch can stay closed for hand work with the input
# disconnected. Both positions bear on the same rotating hub lip.
func selector(c, powered: bool, rolling := false) -> ArrayMesh:
	var cap := Metal.new(true)
	cap.ring(0,0.108,(HUB_TOP+0.112)/2,0.112-HUB_TOP,c.BRASS,16,Metal.SEATED)
	if rolling:
		# The keyed die stays in its guide when the input clutch opens.
		var band := Color("54ebed") if powered else Color("ffab29")
		cap.ring(GUIDE_BORE,.102,.123,.022,c.BRONZE,24,Metal.SEATED)
		cap.ring(GUIDE_BORE,.099,.143,.018,band,24,Metal.SEATED)
		cap.ring(GUIDE_BORE,.108,.161,.018,Color("ffe27c"),24,Metal.SEATED)
		for j in 12:
			cap.bar(j*TAU/12,.073 if j==0 else .088,.103,.024 if j==0 else .009,GUIDE_TOP+.003,.006,c.INK,0,false,false,true)
	elif powered:
		var enamel := Color("54ebed")
		cap.ring(0,0.097,0.152,0.08,enamel,16,Metal.SEATED)
		cap.ring(0,0.076,0.1965,0.009,c.INK,16,Metal.SEATED)
		cap.ring(0,0.028,0.2055,0.009,enamel,12,Metal.SEATED)
		for j in 3:
			cap.bar(j*TAU/3,0.032,0.07 if j==0 else 0.055,0.022,0.2055,0.009,enamel,0,false,false,true)
	else:
		cap.ring(0,0.097,0.118,0.012,c.INK,16,Metal.SEATED)
		cap.ring(0,0.073,0.132,0.016,Color("ffab29"),16,Metal.SEATED)
	return cap.bake()

# The automatic clutch sits on the same output journal as the hand
# selector. A double gold index distinguishes it from the motor cap.
func payment_cap(c) -> ArrayMesh:
	var cap := Metal.new(true)
	cap.ring(0,.108,(HUB_TOP+.112)/2,.112-HUB_TOP,c.BRASS,16,Metal.SEATED)
	cap.ring(0,.097,.128,.032,Color("54ebed"),16,Metal.SEATED)
	cap.ring(0,.082,.149,.01,c.INK,16,Metal.SEATED)
	for angle in [0.,PI]:
		cap.bar(angle,.012,.066,.036,.159,.01,c.EDGE,0,false,false,true)
	return cap.bake()

# The punch's shoulder clears the index marks even at bottom dead
# centre. At full lift the shank still overlaps the guide by 8 mm.
func feed_head(c, enamel: Color) -> ArrayMesh:
	var die := Metal.new()
	die.ring(0,STEM,STEM_LENGTH/2,STEM_LENGTH,c.INK,16)
	# The lowest shoulder is at .180 above the spindle, clearing the
	# .176 graduation tips. Keep the rim inside the output wheel root.
	var y := STEM_LENGTH
	die.ring(0,.171,y+.009,.018,c.BRONZE,32)
	die.ring(0,.181,y+.022,.008,c.GOLD,32,Metal.SEATED)
	die.ring(0,.171,y+.031,.010,c.INK,32,Metal.SEATED)
	die.ring(.157,.165,y+.038,.004,enamel,32,Metal.SEATED)
	die.ring(0,.038,y+.044,.016,c.BRASS,8,Metal.SEATED)
	die.ring(0,.024,y+.055,.006,enamel,8,Metal.SEATED)
	for i in State.DIE_FEEDS:
		var offset := die.radial(i*TAU/State.DIE_FEEDS,.1)
		var first := die.vertices.size()
		die.ring(0,.049,y+.042,.012,c.GOLD,16,Metal.SEATED)
		die.ring(0,.039,y+.050,.004,c.BRONZE,16,Metal.SEATED)
		die.ring(0,.032,y+.054,.004,enamel,12,Metal.SEATED)
		die.bar(0,-.019,.019,.014,y+.058,.004,c.INK,0,false,false,true)
		for j in range(first,die.vertices.size()): die.vertices[j] += offset
	return die.bake()

func stamp(c, enamel: Color) -> ArrayMesh:
	var die := Metal.new(true)
	die.ring(0,STEM,STEM_LENGTH/2,STEM_LENGTH,c.INK,16)
	die.ring(0,.069,STEM_LENGTH+.009,.018,c.GOLD,20)
	die.ring(0,.056,STEM_LENGTH+.021,.006,c.INK,20,Metal.SEATED)
	die.bar(0,-.019,.047,.04,STEM_LENGTH+.028,.008,enamel,0,false,false,true)
	return die.bake()

# Each input pair has its own friction plate. The opposite plates
# are keyed to the common drum. Separate journals let one pair stand
# still while the other drives the district without a phase jump.
func build_return(c, rod: Node3D):
	var input = c.group(rod,Vector3.BACK*RETURN_START)
	returns.append(input)
	var stub := Metal.new()
	stub.ring(0,0.082,0.078,0.156,c.COPPER,12)
	stub.ring(0.081,0.132,0.023,0.042,c.BRASS,12)
	stub.attach(input,c.metal).rotation.x = PI/2

	# Retract the rigid plate on a hollow sleeve. Its bore still
	# overlaps the stub with the clutch fully extended.
	var slide = c.group(input,Vector3.ZERO)
	plates.append(slide)
	var sleeve := Metal.new()
	sleeve.ring(0.086,0.116,-0.0925,0.055,c.COPPER,12)
	friction_face(sleeve,c,1,c.COPPER)
	sleeve.attach(slide,c.metal).rotation.x = PI/2

	var output = c.group(rod,Vector3.BACK*RETURN_FACE)
	drums.append(output)
	var hub := Metal.new()
	var length := RETURN_STOP-RETURN_FACE
	hub.ring(0,0.103,(length+0.065)/2,length-0.065,c.BRASS,12)
	hub.ring(0.102,0.132,length-0.022,0.04,c.COPPER,12)
	friction_face(hub,c,-1,c.BRASS)
	hub.attach(output,c.metal).rotation.x = PI/2

func friction_face(m: Metal, c, direction: int, paint: Color):
	var bore := 0.086 if direction>0 else 0.0
	m.ring(bore,0.155,-direction*0.04,0.05,paint,16)
	m.ring(0,0.149,-direction*0.0075,0.015,c.INK,16)
	for k in 4:
		m.bar(k*PI/2,0.15,0.162,0.044,-direction*0.04,0.049,Color("54ebed") if not k else c.EDGE)

# Both journals support a solid rotating hub, even with the selector
# withdrawn. End the spokes inside the rim land, below the tooth roots.
func fork_wheel(c, teeth: int, seat: float, paint: Color, detail: int) -> ArrayMesh:
	var mesh := Metal.new(true)
	var pitch := UNIT*teeth
	var bore := pitch-3.65*UNIT
	mesh.rim(pitch,teeth,TOOTH_HEIGHT,paint,true,detail)
	mesh.ring(0,0.12,(seat+SHOULDER)/2,SHOULDER-seat,c.BRASS,16,Metal.SEATED)
	mesh.ring(0,0.094,SHOULDER+0.006,0.012,c.INK,16,Metal.SEATED)
	var bolt_height := 0.008 if seat==PAD_TOP else 0.011
	mesh.ring(0,0.064,SHOULDER+0.012+bolt_height*0.5,bolt_height,c.EDGE,6,Metal.SEATED)
	if seat==PAD_TOP:
		# The selector bears on this lip while the bolt turns inside.
		mesh.ring(0.098,0.12,SHOULDER+0.0115,0.023,c.BRASS,16,Metal.SEATED)
	# Retain the bright rim across zoom levels. Even its narrowest
	# chord stays outside the bore, with the edge below the roots.
	mesh.ring(bore+0.0025,pitch-2.64*UNIT,TOOTH_HEIGHT/2+0.005,0.01,c.EDGE,26 if teeth==16 else 32,Metal.SEATED)
	for i in 6:
		mesh.bar(i*TAU/6,0.10,bore+0.008,0.04,0,0.08,c.EDGE,0,true,true)
	mesh.bar(0,0.13,bore-0.014,0.036,0.053,0.026,Color("62fafa"))
	return mesh.bake()

# One continuous raised stripe winds between the two collars. Each
# edge sinks into the shaft, so no independent blocks float off it.
func spiral(m: Metal, start: float, stop: float, paint: Color, steps: int):
	var prev := PackedVector3Array()
	for i in steps+1:
		var t := float(i)/steps
		var angle := PI-TAU*t
		var row := PackedVector3Array()
		for side in [-1,1]:
			var ray := m.radial(angle+side*0.19,1.0)
			for radius in [0.086,0.102]:
				row.append(ray*radius+UP*lerpf(start,stop,t))
		if i:
			m.quad(prev[1],row[1],row[3],prev[3],paint)
			m.quad(prev[0],row[0],row[1],prev[1],paint.darkened(0.23))
			m.quad(prev[2],prev[3],row[3],row[2],paint.darkened(0.23))
		prev = row

# A splined tail slides inside the head bearing. The pressure plate
# seats on the same tick as the ideal clutch in the simulation.
func build_shaft(c, bearing: Vector3, slot: int, arm: Node3D):
	var socket := origin-UP*0.34
	var frame = c.group(self,socket)
	frame.basis = Basis.looking_at(bearing-socket,UP,true)
	var axle = c.group(frame,Vector3.ZERO)
	shafts.append(axle)
	var stop := snappedf(socket.distance_to(bearing)-FACE,0.00001)
	var start := 0.29
	var paint := Color("f49552" if slot==1 else "ffda72")
	var receiver = c.group(arm,bearing)
	receiver.basis = frame.basis
	var sleeve = c.group(receiver,Vector3.ZERO)
	sleeves.append(sleeve)
	# Resolve the continuous spiral at close range. Both profiles retain
	# the same lead, end planes and contact radius at every zoom.
	# Keep references shared when zoom switches profiles inside a
	# MultiMesh. Only the input depends on the span of this bridge.
	var input_key := ["spindle",slot,stop]
	var socket_key := ["sleeve",slot]
	if not c.wheel_meshes.has(input_key):
		var inputs := []
		for small in [false,true]:
			var sides := 12 if small else 16
			var spindle := Metal.new()
			# End the shaft inside the pressure plate. Only the dark liner
			# reaches the mating plane, even when the plate is retracted.
			var tip := stop-0.04
			spindle.ring(0,0.092,(tip+start)/2,tip-start,Color(c.BRONZE),12)
			spiral(spindle,0.59,stop-0.116,paint,16 if small else 24)
			for at in [0.59,stop-0.116]:
				spindle.ring(0,0.118,at,0.044,c.BRASS,12)
			spindle.ring(0,0.156,stop-0.048,0.068,Color("65eeeb"),sides)
			spindle.ring(0,0.148,stop-0.008,0.016,c.INK,sides,Metal.SEATED)
			inputs.append(spindle.bake())
		c.wheel_meshes[input_key] = inputs
	if not c.wheel_meshes.has(socket_key):
		var sockets := []
		for sides in [16,12]:
			var socket_mesh := Metal.new()
			socket_mesh.ring(0,0.115,-0.21,0.25,Color(c.BRONZE),12)
			socket_mesh.ring(0,0.156,0.043-FACE,0.058,c.BRASS,sides)
			socket_mesh.ring(0,0.148,0.008-FACE,0.016,c.INK,sides)
			socket_mesh.bar(0,0.11,0.125,0.035,-0.25,0.13,paint)
			sockets.append(socket_mesh.bake())
		c.wheel_meshes[socket_key] = sockets
	for joint in [axle,sleeve]:
		var mesh := MeshInstance3D.new()
		var key := input_key if joint==axle else socket_key
		c.register_wheel(mesh,c.wheel_meshes[key],0.156,8.0)
		mesh.rotation.x = PI/2
		mesh.material_override = c.metal
		joint.add_child(mesh)

# All three strokes use the same output cam. Sample absolute positions
# so a restart or long frame cannot leave a joint between stages.
func extend(angle: float):
	var beam := smoothstep(1.35,1.51,angle)
	visible = beam>0
	tie.scale.z = maxf(0.001,beam)
	var rise := smoothstep(1.51,1.91,angle)
	var reach := smoothstep(1.91,2.12,angle)
	for j in 2:
		arms[j].visible = rise>0
		arms[j].scale = Vector3.ONE*maxf(0.001,rise)
		arms[j].position = feet[j]*(1-arms[j].scale.y)
		shafts[j].visible = reach>0
		shafts[j].scale.z = maxf(0.001,reach)

# The hand can take up the play in an open clutch. Only a committed
# coupling may bring the faces together or drive the output wheel.
func approach(slot: int, fraction: float):
	hand_on_fork = true
	if slot: preview[slot-1] = clampf(fraction,0,1)

func tick(angle: float, turns: Array, input: int, output: int, drum: float, rolling: bool, now: float, payment := false, four_die := false):
	# The hand owns the slide during a drag. Afterwards the spring
	# returns only the open faces. A coupled face always seats immediately.
	if hand_on_fork:
		last_pull = preview
		pull_time = now
		hand_on_fork = false
	elif last_pull!=Vector2.ZERO:
		if now-pull_time>=RETRACT_SECONDS: last_pull = Vector2.ZERO
		else: preview = last_pull*(1.0-smoothstep(0,RETRACT_SECONDS,now-pull_time))
	if input: last_pull[input-1] = 0.0
	for j in 2:
		var theta: float = turns[j]*State.gearing(j+1)
		wheels[j][0].rotation.y = fmod(turns[j],TAU)
		wheels[j][1].rotation.y = fmod(wheels[j][2]-theta,TAU)
		returns[j].rotation.z = fmod(-theta,TAU)
		drums[j].rotation.z = fmod(-drum,TAU)
		plates[j].position.z = RETURN_FACE-RETURN_START-(0.0 if output==j+1 else lerpf(RETURN_GAP,0.018,preview[j]))
		var pin := positioners[j]
		pin.visible = output==j+1
		if j==1 and punch:
			punch.visible = rolling and pin.visible
			if punch.visible:
				# One eccentric stroke per actual output turn. Pauses,
				# hand travel and re-engagement all share this phase.
				punch.position.y = PUNCH_SEAT+PUNCH_TRAVEL*.5*(1.-cos(wheels[j][1].rotation.y))
		if pin.visible:
			pin.rotation.y = wheels[j][1].rotation.y
			var index := int(input==output)
			if rolling and j==1:
				if punch:
					var heads := feed_castings if four_die else stamp_castings
					if punch.mesh!=heads[index]: punch.mesh = heads[index]
				index = 3-index
			elif payment: index = PAYMENT_CAP
			var casting: ArrayMesh = selector_castings[index]
			if pin.mesh!=casting: pin.mesh = casting
		sleeves[j].rotation.z = wheels[j][0].rotation.y
		shafts[j].rotation.z = fmod(angle,TAU)
		shafts[j].position.z = 0.0 if input==j+1 else -lerpf(GAP,0.035,preview[j])
	preview = Vector2.ZERO
