extends RefCounted

const Dock = preload("res://dock_drive.gd")
const Train = preload("res://drive_train.gd")
const State = preload("res://kingdom.gd")
const Metal = preload("res://metalwork.gd")
const Batch = preload("res://batch.gd")
const UP = Vector3.UP
const GOLD = "d69b4d"
const NIGHT = "182a40"
const BLUE = "097884"
const PLUM = "7c304f"
const LIGHT = "ffdb73"
const ICE = "54ebed"

func build(map, dock, region):
	var c = map.city
	var paint: String = [BLUE,PLUM,"384782"][region-3]
	for tier in [[-1.72,0.24,1.3,paint,1.27],[-1.01,1.32,0.14,GOLD,1.32],
			[-0.61,1.32,0.75,NIGHT,2.58],[-0.19,2.62,0.11,GOLD,2.62],
			[-0.06,2.56,0.16,paint,2.56],[0.04,2.28,0.09,NIGHT,2.28]]:
		if region!=5 and tier[0]>-0.7: continue
		c.drum(dock,UP*tier[0],tier[1],tier[2],tier[3],tier[4],48)
	if region!=5: drive_well(map,dock,region,paint)
	if region!=4:
		var rim := Metal.new()
		# One flush annulus. The brass ticks and enamel share radial
		# edges instead of running separate bars through the deck.
		var half_tick := 0.027/2.48
		for i in 144:
			var a := TAU*(i/2)/72+(-half_tick if i%2==0 else half_tick)
			var b := TAU*((i+1)/2)/72+(half_tick if i%2==0 else -half_tick)
			var p := rim.radial(a,2.54)
			var q := rim.radial(b,2.54)
			rim.strip(p.normalized()*2.42,q.normalized()*2.42,2.34,
				0.0405,0.049,c.EDGE,Metal.OUTER_WALL)
			rim.strip(p,q,2.42,0.0405,0.049,c.EDGE if i%2==0 else Color(paint),Metal.SHAFT)
		# Keep the shared tick edges together in both rendering modes.
		rim.attach(dock,c.metal).set_meta("joint",true)
	for i in 24:
		var p = c.ring_point(i*TAU/24,2.09,-0.82)
		c.drum(dock,p,0.071,0.45,GOLD,-1,6)
		c.drum(dock,p-UP*0.455,0.011,0.46,ICE if region!=4 else LIGHT,0.074,6)
	match region:
		3: forge(map,dock)
		4: harbor(map,dock)
		5: meridian(map,dock)

# The drive descends into the open well before the floodgates close.
const BORE := 1.33
func drive_well(map,dock,region: int,paint: String):
	var c = map.city
	var seat := Metal.new(true)
	if region<=2:
		seat.ring(BORE,2.07,-0.505,0.15,Color(GOLD),32)
		seat.ring(BORE,1.89,-0.24,0.38,Color(NIGHT),32)
		seat.ring(BORE,2.10,0.0,0.10,Color(GOLD),32)
		seat.ring(BORE,1.95,map.TERRACE_Y-0.0225,0.045,Color(NIGHT),32)
	else:
		seat.ring(0,1.32,-0.78,0.32,Color(NIGHT),48)
		seat.ring(0,1.345,-0.6,0.04,Color(paint),48)
		var shell := 2.34 if region==4 else 2.58
		for j in 48:
			var a := TAU*j/48
			var b := TAU*(j+1)/48
			seat.quad(c.ring_point(a,shell,-0.245),c.ring_point(b,shell,-0.245),
				c.ring_point(b,1.32,-0.94),c.ring_point(a,1.32,-0.94),Color(NIGHT))
		seat.ring(BORE,1.395,-0.4125,0.335,Color(NIGHT),32)
		seat.ring(BORE,2.34 if region==4 else 2.62,-0.19,0.11,Color(GOLD),32)
		seat.ring(BORE,2.32 if region==4 else 2.56,-0.0575,0.155,Color(paint),32)
		seat.ring(BORE,2.28,0.0525,0.065,Color(NIGHT),32)
	if region==3: seat.ring(BORE,1.36,0.089,0.008,c.BRASS,32)
	var jack = map.joint(dock,-UP*0.58)
	jack.name = "Jack"
	for i in 4:
		var a := TAU*i/3
		var r := 0.062 if i==3 else 0.034
		var pos = c.ring_point(a,0.0 if i==3 else map.PIN_DISTANCE)
		c.drum(jack,pos+UP*0.5,r,1.0,GOLD)
		if i<3: seat.bar(a,0.12,1.325,0.08,-0.568,0.024,c.BRASS)
		c.drum(dock,pos-UP*0.563,r*1.8,0.034,NIGHT)
	Batch.bake_upright(jack)
	if region==3:
		for side in [-1,1]:
			c.box(dock,Vector3(side*1.1,0.095,-1.56),Vector3(0.105,0.02,0.62),GOLD)
	seat.attach(dock,c.metal)

const TIDE_AXIS := 0.55
const TIDE_TEETH := Train.TIDE_PAIR.y
const COUPLING_PITCH := 0.03
const GEAR_SEAT := 2.24
const PADDLE_BORE := 0.10
const BLADE_RADIUS := 1.45
const FOLDED_RADIUS := 0.18
const PINION_BORE := 0.052
const SLIDE_START := State.PINION_SLIDE
const MESH_START := State.PINION_CONTACT
const CRANK_FACE := TIDE_AXIS+0.33
const CRANK_ARM := 0.302
const CRANK_Z := 1.64
const TOWER_X := 1.64
const TOWER_Z := 1.12

func capstan(c, wheel):
	var crank := Metal.new(true)
	crank.ring(0.105,0.342,0.125,0.038,Color(BLUE),48)
	crank.ring(0.316,0.347,0.152,0.016,c.EDGE,48)
	crank.ring(0.05,0.113,0.133,0.054,c.BRASS,24)
	for tick in range(1,12):
		crank.bar(tick*TAU/12,0.185 if tick%3==0 else 0.242,0.307,0.022,0.151,0.014,c.BRASS)
	crank.bar(0,0.079,0.323,0.094,0.176,0.032,c.COPPER)
	var first := crank.vertices.size()
	crank.ring(0,0.061,0.244,0.104,Color(ICE),16)
	crank.ring(0,0.077,0.304,0.016,c.EDGE,16)
	crank.ring(0,0.049,0.321,0.018,Color(ICE),16)
	for i in range(first,crank.vertices.size()): crank.vertices[i].z += CRANK_ARM
	crank.attach(wheel,c.metal)

static func tower_start(side: int, row: int) -> float:
	var n := int(row>0)*2+int(side<0)
	return State.HAND_LIMIT+n*0.15

const TOWER_TRAVEL := State.FIRST_TOWER-State.HAND_LIMIT
const TOWER_BASE := TIDE_AXIS+0.154
# Tip of the gold cap on the spire, including half the cap height.
const TOWER_TIP := 2.09+0.43+0.33*(2.62+0.85/2)

static func tower_tip(progress: float, last := false) -> Vector3:
	var side := -1 if last else 1
	var start := tower_start(side,-side)
	var rise := smoothstep(start,start+TOWER_TRAVEL,progress)
	return Vector3(side*TOWER_X,TOWER_BASE+TOWER_TIP*rise,-side*TOWER_Z)

func lift_towers(map,dock):
	var c = map.city
	var towers = map.tier(dock,3)
	# The two trains seat at the same elevation above the floodgate rails.
	# Their faces only emerge after all ten bearings are at full height.
	var journal := TIDE_AXIS-0.083
	var radius := Vector2(TOWER_X,CRANK_Z-TOWER_Z).length()*0.25
	var train = map.operation(towers,0,UP*journal,Vector3(1,0,1),0.12,State.HAND_LIMIT)
	for row in [-1,1]:
		var driver := Vector3(0,0,CRANK_Z*row)
		for i in range(-2,3):
			var bearing := driver.lerp(Vector3(signi(i)*TOWER_X,0,TOWER_Z*row),absf(i)*0.5)
			var foot := 0.085 if absi(i)==2 else (0.275 if i else 0.255)
			var stand = map.operation(towers,0,bearing+UP*foot,Vector3(1,0,1),0,0.12)
			var h := journal-foot
			c.drum(stand,UP*h/2,0.204,h,NIGHT,0.14,16)
			c.drum(stand,UP*0.032,0.209,0.064,GOLD,-1,16)
			c.drum(stand,UP*(h-0.028),0.156,0.056,GOLD,-1,16)
			Batch.bake_upright(stand)
			var idler := absi(i)==1
			var offset: Vector3 = bearing-driver
			var phase: float = c.mesh_phase(atan2(offset.x,offset.z),0,TIDE_TEETH,TIDE_TEETH) if idler else 0.0
			# Raise the axle from the top of its journal. Scaling about
			# the final wheel center would leave a gap on the first frame.
			var axis := bearing+UP*(TIDE_AXIS-journal)
			var ratio := State.drum_step(Train.TIDE_CRANK+absi(i))
			var wheel = c.gear(train,axis,radius,TIDE_TEETH,false,ratio,phase,c.COPPER if idler else c.BRASS,true)
			wheel.name = "Tide_%d_%d"%[row,i]
			c.gears.back().append(2)
			if i==0:
				capstan(c,wheel)
			map.register_parts(wheel)
			if absi(i)==2:
				c.drum(train,axis+UP*0.141,0.226,0.026,GOLD,-1,16)
	# Share the casting while each tower keeps its own cam and pivot.
	var prototype: Node3D
	for side in [-1,1]:
		for row in [-1,1]:
			var start := tower_start(side,row)
			var keep = map.operation(towers,0,Vector3(side*TOWER_X,TOWER_BASE,row*TOWER_Z),Vector3(1,0,1),start,start+TOWER_TRAVEL)
			if prototype:
				for part in prototype.get_children(): keep.add_child(part.duplicate())
				continue
			c.drum(keep,UP*0.26,0.302,0.52,NIGHT,0.375,8)
			c.drum(keep,UP*1.28,0.375,1.52,NIGHT,0.33,8)
			for flute in 8:
				c.drum(keep,c.ring_point(flute*PI/4,0.321,0.30),0.028,0.42,GOLD,-1,6)
			for h in [0.055,0.56,1.82,2.04]: c.drum(keep,UP*h,0.335 if h<0.1 else 0.411,0.1,GOLD,-1,8)
			for i in 8: c.drum(keep,c.ring_point(i*PI/4,0.371,1.18),0.047,0.85,ICE,-1,6)
			c.spire(keep,UP*2.09,0.43,0.33)
			Batch.bake_upright(keep)
			prototype = keep

# Five grates feed over the well. The shuttle returns to a parking
# stop behind the front bearings before the tower axles can rise.
const GATE_ORIGIN := Vector3(0,0.31,-1.25)
const GATE_GRIP := Vector3.UP*0.248
const PANEL_PITCH := 0.63
const PANEL_TIME := State.GATE_SPAN
const GATE_END := State.HAND_LIMIT+5*PANEL_TIME
const GATE_TRAVEL := Vector3.BACK*5*PANEL_PITCH
const GATE_PARK := Vector3.BACK*2.29

const SPINDLE_CAM := 0.28

func forge(map,dock):
	var c = map.city
	var floor_node = map.tier(dock,3)
	# The first gate seats on the back lip. Twin runners telescope out
	# across the well once the pinions are clear, ahead of the other gates.
	var rails = map.operation(floor_node,0,Vector3(0,0.085,-1.25),Vector3(1,1,0),0.12,0.25)
	for side in [-1,1]:
		c.box(rails,Vector3(side*1.1,0.01,1.57),Vector3(0.2,0.02,3.14),GOLD)
		c.box(rails,Vector3(side*1.11,0.18,1.57),Vector3(0.13,0.32,3.14),GOLD)
		c.box(rails,Vector3(side*1.11,0.345,1.57),Vector3(0.102,0.01,3.14),NIGHT)
		# The ice marks line up with the shuttle shoes at each grate seam.
		for k in range(1,30):
			var seam := k%6==0
			var size := Vector3(.10,.014,.105) if seam else Vector3(.077,.014,.039)
			c.box(rails,Vector3(side*1.11,.357,k*PANEL_PITCH/6),size,ICE if seam else GOLD)
	Batch.bake_upright(rails)
	var shuttle = map.operation(floor_node,0,GATE_ORIGIN,Vector3(1,0,1),0.22,State.HAND_LIMIT)
	shuttle.name = "Sluice"
	shuttle.set_meta("slide",[State.HAND_LIMIT,GATE_END,GATE_TRAVEL,GATE_PARK])
	c.box(shuttle,UP*0.046,Vector3(2.09,0.092,0.156),NIGHT)
	for side in [-1,1]:
		c.box(shuttle,Vector3(0,0.095,0.06*side),Vector3(2.09,0.015,0.034),GOLD)
		c.box(shuttle,Vector3(0.97*side,0.054,0),Vector3(0.13,0.127,0.20),GOLD)
		c.box(shuttle,Vector3(0.97*side,0.128,0),Vector3(0.085,0.026,0.12),ICE)
	# The grip retracts independently. Bake the carriage before mounting it.
	Batch.bake_upright(shuttle)
	var pull = map.operation(shuttle,0,UP*0.092,Vector3(1,0,1),0.22,0.25)
	pull.set_meta("retract",[GATE_END,1.0])
	c.drum(pull,UP*0.033,0.174,0.066,GOLD,-1,24)
	c.drum(pull,UP*0.098,0.115,0.076,BLUE,-1,24)
	c.drum(pull,UP*0.145,0.083,0.022,ICE,-1,24)
	for j in 6:
		var start := 0.0 if j==0 else State.HAND_LIMIT+PANEL_TIME*(j-1)
		var end := State.HAND_LIMIT if j==0 else start+PANEL_TIME
		var gate = map.operation(floor_node,0,Vector3(0,0.105,j*PANEL_PITCH-1.56-0.305),Vector3(1,0,1) if j==0 else Vector3(1,1,0),start,end)
		if j: gate.set_meta("linear",true)
		gate = c.group(gate,Vector3.BACK*0.305)
		if j in [0,5]:
			c.box(gate,UP*0.075,Vector3(2.31 if j==0 else 2.08,0.15,0.61),BLUE)
		else:
			for side in [-1,1]:
				c.box(gate,Vector3(side*0.84,0.075,0),Vector3(0.4,0.15,0.61),BLUE)
				c.box(gate,Vector3(0,0.075,side*0.27),Vector3(1.28,0.15,0.07),NIGHT)
				c.box(gate,Vector3(0,0.159,side*0.27),Vector3(1.28,0.018,0.04),GOLD)
			for bar in 7:
				c.box(gate,Vector3((bar-3)*0.18,0.118,0),Vector3(0.036,0.064,0.47),GOLD)
		for side in [-1,1]:
			if not j: c.box(gate,Vector3(side*1.11,0.235,0),Vector3(0.13,0.17,0.6),GOLD)
			c.box(gate,Vector3(side*0.79,0.16,0),Vector3(0.052,0.02,0.6),ICE)
		Batch.bake_upright(gate)
	lift_towers(map,dock)
	var stage = map.tier(dock,3)
	var drive := State.drum_step(Train.PADDLES)
	for side in [-1,1]:
		var fork = map.operation(stage,0,Vector3(side*1.51,0.08,0),Vector3(1,0,1),0.0,0.20)
		c.drum(fork,UP*0.835,0.23,1.67,NIGHT,0.14,10)
		for h in [0.14,0.62,1.68]:
			c.drum(fork,UP*h,0.245-0.047*h,0.08,GOLD,-1,12)
		var bearing = map.operation(stage,0,Vector3(side*1.51,1.70,0),Vector3(1,0,1),0.20,SPINDLE_CAM)
		var bush := Metal.new()
		bush.ring(0.18,0.29,0,0.32,c.BRASS,24)
		for end in [-1,1]:
			bush.ring(0.18,0.248,end*0.175,0.03,c.INK,24)
		var race := bush.attach(bearing,c.metal)
		race.position.y = 0.29
		race.rotation.z = PI/2
		# The two spindle halves extend from the bearings and meet in the hub.
		var axle = map.operation(stage,0,Vector3(side*1.51,1.99,0),Vector3(1,0,1),SPINDLE_CAM,1.0)
		axle.rotation.z = PI/2
		var spindle = map.spin(axle,Vector3.ZERO,UP,drive)
		spindle.name = "Spindle"
		var core = c.drum(spindle,UP*side*0.635,0.17,1.27,GOLD)
		var tip = c.drum(spindle,UP*side*1.39,0.17,0.24,ICE)
		tip.mesh.radial_segments = 32
		core.mesh.cap_top = side<0
		core.mesh.cap_bottom = side>0
		tip.mesh.cap_top = side>0
		tip.mesh.cap_bottom = side<0
		core.mesh.radial_segments = 32
		var neck = c.drum(spindle,-UP*side*0.425,PADDLE_BORE,0.85,GOLD)
		neck.mesh.radial_segments = 24
		c.drum(spindle,-UP*side*0.39,0.158,0.14,NIGHT)
		# The enamel index clears the bushing and both keyed hubs.
		c.box(spindle,Vector3(0,side*1.18,0.171),Vector3(0.045,0.63,0.008),BLUE)
		c.box(spindle,Vector3(0,-side*0.39,0.16),Vector3(0.05,0.12,0.018),ICE)
		Batch.bake(spindle)
	var drum = map.operation(stage,1,UP*1.99,Vector3.ONE)
	drum.rotation.z = PI/2
	var rotor = map.spin(drum,Vector3.ZERO,UP,drive)
	rotor.name = "Paddles"
	for side in [-1,1]:
		var rim := Metal.new()
		rim.ring(1.34,1.51,side*0.73,0.105,c.BRASS)
		rim.ring(0.17,0.38,side*0.73,0.14,c.COPPER,32,Metal.SHAFT)
		for i in 16: rim.bar(TAU*i/16,0.2,1.45,0.1,side*0.73,0.1,c.BRASS)
		rim.attach(rotor,c.metal)
	for i in 16:
		var blade = c.group(rotor,c.ring_point(TAU*i/16,BLADE_RADIUS))
		blade.rotation.y = TAU*i/16+0.24
		c.box(blade,Vector3.ZERO,Vector3(0.34,1.4,0.17),BLUE)
		c.box(blade,Vector3(0.14,0,0.09),Vector3(0.062,1.48,0.053),GOLD)
		# Alternating seals let the eye follow a particular paddle. Seat
		# the studs on the enamel face within the existing brass lip.
		for side in [-1,1]:
			c.box(blade,Vector3(-0.028,side*0.60,0.094),Vector3(0.19,0.062,0.018),GOLD)
		if i%2==0:
			c.box(blade,Vector3(-0.028,0,0.094),Vector3(0.14,0.14,0.018),GOLD).rotation.z = PI/4
			c.box(blade,Vector3(-0.028,0,0.109),Vector3(0.083,0.083,0.012),ICE if i==0 else NIGHT).rotation.z = PI/4
	Batch.bake(rotor)
	# Extend from the spindle surface. Scaling about the origin would
	# bury the blades inside the axle for the first part of the stroke.
	for part in rotor.get_children():
		Metal.fold_casting(part,drum,FOLDED_RADIUS,0.17)
	var coupling = map.tier(dock,3)
	# The outboard gear faces sit in the shadow of the towers.
	var finish: ShaderMaterial = c.metal.duplicate()
	finish.set_shader_parameter("bounce",0.65)
	for side in [-1,1]:
		# Grow the input journal out of the fork before seating either gear.
		# A single expanding carrier would drag the lower pivot through air.
		var journal = map.operation(coupling,0,Vector3(side*1.51,0.91,0),Vector3(1,0,1),0.0,State.JOURNAL_STOP)
		journal.rotation.z = PI/2
		# The pinion runs freely and slides on this stationary journal.
		var length: float = GEAR_SEAT-1.51+0.8*c.gear_height(COUPLING_PITCH*Train.TIDE_PAIR.x)
		c.drum(journal,-UP*side*length/2,0.049,length,GOLD)
		c.drum(journal,-UP*side*0.19,0.155,0.23,NIGHT)
		c.drum(journal,-UP*side*0.31,0.162,0.06,GOLD)
		c.drum(journal,-UP*side*0.371,0.11,0.055,BLUE)
		# Build the follower inboard, parked clear of the running gear.
		# Halfway through the slide the two tooth faces first overlap.
		var pair := Train.TIDE_PAIR
		var travel: float = c.gear_height(pair.x*COUPLING_PITCH)+c.gear_height(pair.y*COUPLING_PITCH)
		for lower in [false,true]:
			var origin := Vector3(side*GEAR_SEAT,0.91 if lower else 1.99,0)
			var shift: Vector3 = Vector3.RIGHT*side*travel if lower else Vector3.ZERO
			var carrier = map.operation(coupling,0,origin-shift,Vector3.ONE,State.JOURNAL_STOP,SLIDE_START)
			carrier.rotation.z = PI/2
			if lower: carrier.set_meta("slide",[0.0,SLIDE_START,Vector3.ZERO,shift])
			var teeth := pair.x if lower else pair.y
			var phase: float = c.mesh_phase(-PI/2,0,pair.y,pair.x) if lower else 0.0
			var speed := State.drum_step(Train.TIDE_PIN if lower else Train.PADDLES)
			var bore := PINION_BORE if lower else PADDLE_BORE
			var wheel = c.gear(carrier,Vector3.ZERO,COUPLING_PITCH*teeth,teeth,false,speed,phase,
				c.COPPER if lower else c.BRASS,true,false,bore)
			c.gears.back().append(2)
			if lower: c.gears.back().append([3,MESH_START])
			# Face the enamel out on both banks without reversing the
			# shaft. Local Z is the symmetry line of the index tooth.
			wheel.get_child(0).material_override = finish
			if side>0: wheel.get_child(0).rotation.z = PI

const BASKET_DROP := 1.37
const GRIP_DROP := 0.235
const BERTH := 1.81

static func mast_height(i: int) -> float:
	return 3.81+i*0.52-BASKET_DROP*0.55
const PIER := 2.26
const QUAY_RADIUS := 1.75
const RAIL_FACE := Dock.QUAY_FACE+0.076
const RAIL_ARM := 2.43
const RAIL_OFFSET := 0.25

# A single skin shares the edges of each fabric panel and brass rib.
# Stop at the necks so every quad has area and all four lines meet silk.
func silk_point(angle: float, latitude: float) -> Vector3:
	var r := 0.705*cos(latitude)
	return Vector3(sin(angle)*r,0.91*sin(latitude),cos(angle)*r)

func balloon(map,parent,pos,paint,size):
	var c = map.city
	var ship = c.group(parent,pos)
	ship.scale = Vector3.ONE*size
	var skin := Metal.new()
	var color := Color(paint)
	var latitudes := [-1.23,-1.08,-0.88,-0.66,-0.44,-0.22,-0.16,0.0,0.16,0.22,0.44,0.66,0.88,1.08,1.23]
	for i in 12:
		var a := TAU*i/12
		var b := TAU*(i+1)/12
		var angles := [a-0.023,a+0.023,lerpf(a,b,0.34),lerpf(a,b,0.66),b-0.023]
		for j in 4:
			for k in latitudes.size()-1:
				var tone := color if i%2==0 else color.lightened(0.08)
				if j==0 or k in [5,8]: tone = c.BRASS
				elif k in [6,7]: tone = color.darkened(0.35) if j!=2 else c.EDGE
				var p := silk_point(angles[j],latitudes[k+1])
				var q := silk_point(angles[j+1],latitudes[k+1])
				var r := silk_point(angles[j+1],latitudes[k])
				var t := silk_point(angles[j],latitudes[k])
				skin.quad(p,q,r,t,tone)
	skin.attach(ship,c.metal)
	var neck := silk_point(0,1.23)
	for side in [-1,1]:
		c.drum(ship,UP*side*(neck.y+0.024),neck.z+0.01,0.048,GOLD,-1,24)
	c.drum(ship,UP*(neck.y+0.083),0.16,0.07,PLUM,0.1,12)
	var gap := 1.062-neck.y-0.048
	for i in 4:
		c.drum(ship,c.ring_point(i*PI/2,0.19,-1.062+gap/2),0.022,gap,GOLD)
	c.drum(ship,-UP*1.24,0.23,0.26,PLUM,0.32,8)
	c.drum(ship,-UP*1.086,0.32,0.048,LIGHT,-1,8)
	Batch.bake_upright(ship)
	ship.set_meta("joint",true)
	map.register_parts(ship)

func moored(map,berth,paint,size):
	balloon(map,berth,UP*BASKET_DROP*size,paint,size)

# Taper the blocks towards the centre so each quay stays inside its
# own 30-degree sector through the full height of its lift.
func quay_block(m,back: float,front: float,low: float,high: float,margin: float,color: Color):
	var corners := []
	for r in [back,front]:
		var edge: float = r*tan(PI/12)-margin
		corners.append(Vector3(-edge,low,r-QUAY_RADIUS))
		corners.append(Vector3(edge,low,r-QUAY_RADIUS))
	var loop := [corners[0],corners[1],corners[3],corners[2]]
	var up := UP*(high-low)
	m.quad(loop[0]+up,loop[1]+up,loop[2]+up,loop[3]+up,color)
	for i in 4:
		var p: Vector3 = loop[i]
		var q: Vector3 = loop[(i+1)%4]
		m.quad(q+up,p+up,p,q,color.darkened(0.16))

func harbor(map,dock):
	var c = map.city
	var ports = map.tier(dock,4)
	for i in 12:
		var a := i*TAU/12
		var quay = map.row(ports,c.ring_point(a,QUAY_RADIUS,0.085),i,12)
		quay.rotation.y = a
		var block := Metal.new()
		quay_block(block,1.31,2.215,0.0,0.435,0.058,Color(PLUM))
		quay_block(block,1.29,2.24,0.435,0.515,0.029,c.BRASS)
		block.attach(quay,c.metal)
		for x in [-0.2,0.2]: c.box(quay,Vector3(x,0.235,0.485),Vector3(0.15,0.21,0.04),LIGHT)
	var masts = map.tier(dock,4)
	for i in 6:
		var mast = map.row(masts,c.ring_point(TAU*i/6,1.74,0.60),i,6)
		c.drum(mast,UP*0.545,0.19,1.09,"31495a",0.16,8)
		for h in [0.15,0.89]: c.drum(mast,UP*h,0.21,0.056,GOLD,-1,8)
		c.drum(mast,UP*1.15,0.38,0.12,GOLD)
		if i%2==0: c.drum(mast,UP*1.39,0.22,0.36,c.ROOF,0.01,8)
	var footing = map.operation(masts,0,UP*0.085,Vector3(0,1,0),0.16,0.30)
	footing.name = "Footing"
	var pier = map.operation(footing,0,Vector3.ZERO,Vector3(1,0,1),0.16,1)
	pier = c.group(pier,-UP*0.085)
	c.drum(pier,UP*1.1725,0.94,2.175,NIGHT,0.47,12)
	for h in [0.42,1.04,1.69,2.18]: c.drum(pier,UP*h,1.2-h*0.2,0.12,GOLD)
	var silk = map.tier(dock,4)
	var envelope = map.operation(silk,0,UP*PIER,Vector3.ZERO,0,0.84)
	moored(map,envelope,PLUM,1.42)
	for i in 3:
		var berth = map.operation(silk,0,c.ring_point(PI/3+TAU*i/3,1.74,BERTH),Vector3.ZERO,0.15+i*0.15,0.7+i*0.15)
		moored(map,berth,"c35a31",0.61)
	# Key the rail to the dock gear. The rail and all three tow rods
	# inherit one transform even when the hand back-drives the drum.
	var gear: Node3D = map.drives[4].rim
	var fleet = map.tier(gear,4)
	fleet.position.y = -gear.position.y
	# A rotating rail carries three telescoping rods. Each basket
	# inflates from the top of its own rod after the heavy stroke.
	var track = map.operation(fleet,0,UP*Dock.QUAY_FACE,Vector3(1,0,1),0,0.2)
	var rail := Metal.new(true)
	rail.ring(2.36,2.50,0.032,0.064,c.BRASS,72)
	# The lower inlays are now covered. Carry the grips to the exposed
	# face and offset them a quarter sector to clear the three mast feet.
	var stride := 72/Dock.QUAY_KEYS
	var first := roundi(stride*RAIL_OFFSET)-1
	for j in 72:
		var pigment: Color = Color("62fafa") if posmod(j-first,stride)<2 else c.INK
		rail.strip(rail.radial(TAU*j/72,2.46),rail.radial(TAU*(j+1)/72,2.46),
			2.40,RAIL_FACE-Dock.QUAY_FACE-0.006,0.012,pigment)
	rail.attach(track,c.metal)
	for i in 3:
		var pos = c.ring_point(TAU*i/3,RAIL_ARM,RAIL_FACE)
		var span := mast_height(i)-RAIL_FACE
		var rod = map.operation(fleet,0,pos,Vector3(1,0,1),0.2+i*0.08,0.84+i*0.08)
		# Bake the rigid rod and collars around the center of the handle.
		var grip = c.group(rod,UP*(span-GRIP_DROP))
		grip.name = "TowGrip"
		var top := UP*GRIP_DROP
		c.drum(grip,top-UP*(span+0.44)/2,0.026,span-0.44,GOLD,-1,8)
		c.drum(grip,top-UP*0.03,0.15,0.06,GOLD,-1,12)
		c.drum(grip,Vector3.ZERO,0.122,0.25,ICE,-1,12)
		c.drum(grip,top-UP*0.085,0.15,0.05,PLUM,-1,12)
		c.drum(grip,top-UP*0.385,0.11,0.05,PLUM,0.15,12)
		c.drum(grip,top-UP*0.425,0.062,0.03,GOLD,0.11,12)
		Batch.bake_upright(grip)
		var berth = map.operation(fleet,1,pos+UP*span,Vector3.ZERO,i*State.INFLATE_STEP,State.INFLATE_SPAN+i*State.INFLATE_STEP)
		moored(map,berth,PLUM if i%2 else BLUE,0.55)

# A flush compass rose shares its vertices with the surrounding enamel.
# The ring supports can travel across it without snagging a raised trim.
func compass(c) -> ArrayMesh:
	var tile := Metal.new(true)
	var top := UP*1.241
	for i in 48:
		var a := tile.radial(TAU*i/48,1)
		var b := tile.radial(TAU*(i+1)/48,1)
		var tip_a := 0.87 if i%6==0 else (0.59 if i%3==0 else 0.25)
		var tip_b := 0.87 if (i+1)%6==0 else (0.59 if (i+1)%3==0 else 0.25)
		var tint: Color = [Color("a77547"),Color("174864"),Color("436883")][i%3]
		tile.cap(top,top,top+b*tip_b,top+a*tip_a,UP,tint,-1)
		tile.cap(top+a*tip_a,top+b*tip_b,top+b*0.952,top+a*0.952,UP,Color(NIGHT),-1)
		tile.cap(top+a*0.952,top+b*0.952,top+b*0.981,top+a*0.981,UP,c.BRASS,-1)
		tile.cap(top+a*0.981,top+b*0.981,top+b*1.166,top+a*1.166,UP,Color(NIGHT),-1)
		tile.quad(top+a*1.166,top+b*1.166,top+b*1.166-UP*0.08,top+a*1.166-UP*0.08,Color(NIGHT))
	return tile.bake()

const SOLAR_RADIUS := 0.949
const SOLAR_CENTER := 4.01
const SOLAR_INDEX := 1.18

static func spoke_radius(i: int) -> float:
	return SOLAR_INDEX if i%3==0 else 1.07

static func band_angles(i: int) -> Vector3:
	return Vector3([0.7,1.09,1.38][i],0,-0.65+i*0.73)

static func band_radius(i: int) -> float:
	return RING_RADIUS-0.31*(2-i)

var plasma: ShaderMaterial
var ignition := -1.0

# The final pawl is motor-only. Store no timer or extra save state.
func sample_sun(progress: float):
	var t := clampf(inverse_lerp(State.CAGE_STOP,1.0,progress),0,1)
	if ignition==t: return
	ignition = t
	plasma.set_shader_parameter("ignition",t)


# The pedestal houses a right-angle drive. Each wheel runs on the smooth
# lacquer track, clear of the projecting graduations and jewel settings.
func track_drive(map, rising, axis: Node3D, index: int, track: float, divisions: int) -> float:
	var c = map.city
	var n := axis.basis.y
	var down := (n*n.y-UP).normalized().rotated(n,[0.15,0.0,0.14][index])
	# Size the tires for twelve graduations per shaft revolution.
	# The middle pedestal reverses its input.
	var train := State.Train.new()
	var drive := train.connect_shaft(State.Train.MOTOR,[4.0,-6.0,9.0][index])
	var tire := State.MARKS_PER_TURN*track/(divisions*absf(train.speeds[drive]))
	var output := train.roller(drive,tire,track)
	var center := UP*2.325+down*(track+tire)
	var bearing := center-n*0.113
	var seat = c.group(rising,Vector3(bearing.x,0,bearing.z))
	c.drum(seat,UP*(bearing.y/2),0.036,bearing.y,NIGHT,-1,12)
	c.drum(seat,UP*0.021,0.055,0.042,GOLD,-1,12)
	if bearing.y>0.35: c.drum(seat,UP*(bearing.y-0.14),0.043,0.04,ICE,-1,12)
	var housing = c.group(rising,center)
	housing.basis = axis.basis
	c.drum(housing,-UP*0.113,0.047,0.072,GOLD,-1,16)
	var wheel = map.spin(housing,Vector3.ZERO,UP,train.speeds[drive])
	wheel.name = "TrackWheel%d"%index
	var m := Metal.new()
	m.ring(0,0.019,-0.016,0.122,c.BRASS,24)
	m.ring(0.019,0.064,0,0.069,c.COPPER,24,Metal.SHAFT)
	m.ring(0.064,tire,0,0.056,c.INK,24,Metal.SHAFT)
	for side in [-1,1]:
		m.ring(0.054,0.064,side*0.037,0.005,c.EDGE,24)
		for j in 3:
			m.bar(j*TAU/3,0.019,0.052,0.018 if j==0 else 0.008,side*0.037,0.005,Color(ICE) if j==0 else c.BRASS)
	m.attach(wheel,c.metal)
	return train.speeds[output]

const VIADUCT_ARM := 0.65
const VIADUCT_FACE := 1.414

func viaduct_drive(map, arches):
	var c = map.city
	var pair := State.Train.SOCKET_TEETH
	var teeth := State.Train.WINCH_TEETH
	var reach: Vector3 = Vector3.BACK*map.PIN_DISTANCE
	var unit: float = map.PIN_DISTANCE/(teeth+pair.y)
	# A hollow bearing leaves room for the later celestial spindle.
	# Seat both shafts before their common gear plane starts to rise.
	var seated := State.VIADUCT_START*0.6
	var rise = map.operation(arches,0,UP*0.299,Vector3(1,0,1),0.04,seated)
	var sleeve = map.spin(rise,Vector3.ZERO,UP,State.drum_step(Train.SOCKET))
	var tube := Metal.new(true)
	tube.ring(0.25,0.295,0.4455,0.891,c.INK,32)
	for y in [0.032,0.815,0.87]: tube.ring(0.294,0.32,y,0.04,c.BRASS,32)
	tube.attach(sleeve,c.metal)
	var post = map.operation(arches,0,reach+UP*0.34316,Vector3(1,0,1),0.04,seated)
	var speed := State.drum_step(Train.SOCKET_PIN)
	var spindle = map.spin(post,Vector3.ZERO,UP,speed)
	var shaft := Metal.new(true)
	shaft.ring(0,0.045,0.42342,0.84684,c.COPPER,12)
	for y in [0.023,0.784]: shaft.ring(0.044,0.069,y,0.044,c.BRASS,16)
	shaft.attach(spindle,c.metal)

	var head = map.operation(arches,0,UP*1.19,Vector3(1,0,1),seated,State.VIADUCT_START)
	var pin = map.joint(head,reach+UP*0.06)
	pin.name = "ViaductPinion"
	c.gears.append([pin,speed,c.mesh_phase(0,0,teeth,pair.y),false,4])
	var input := Metal.new(true)
	input.rim(unit*pair.y,pair.y,0.12,c.COPPER,true)
	input.ring(0,unit*(pair.y-3.5),0,0.118,c.BRASS,24)
	input.ring(0,0.054,0.072,0.026,c.INK,8)
	input.attach(pin,c.metal)

	var wheel = map.spin(head,UP*0.06,UP,State.drum_step(Train.CAPSTAN))
	wheel.name = "ViaductCapstan"
	c.mount_race(wheel,"viaduct",unit,cast_capstan.bind(c,unit,teeth))

func cast_capstan(detail: int, c, unit: float, teeth: int) -> ArrayMesh:
	var m := Metal.new(true)
	m.rim(unit*teeth,teeth,0.12,c.BRASS,true,detail)
	m.ring(0.25,0.33,0,0.12,c.COPPER,32)
	m.ring(0.265,0.303,0.069,0.018,c.EDGE,32)
	for i in 8:
		m.bar(i*PI/4,0.32,0.61,0.07,0,0.095,c.BRASS)
		m.bar(i*PI/4,0.602,0.712,0.035,0.071,0.022,c.EDGE)
	m.ring(0.59,unit*(teeth-3.5),0,0.116,c.INK)
	m.ring(0.603,0.71,0.06,0.008,Color(BLUE))
	m.ring(0.72,0.742,0.064,0.012,c.EDGE)
	var first := m.vertices.size()
	m.ring(0,0.104,0.081,0.036,c.BRASS,24)
	m.ring(0,0.083,0.1315,0.065,Color(ICE),24)
	for v in range(first,m.vertices.size()): m.vertices[v].z += VIADUCT_ARM
	return m.bake()

# Each bay occupies the exact angular gap between two radial pier faces.
# The underside unfolds from the lintel after both piers have seated.
const PIER_HALF := 0.061
const ARCH_HALF := PI/16-PIER_HALF
const PIER_BASE := 0.085
const LINTEL := 1.29

func block(m: Metal, a: float, b: float, inner: float, outer: float,
		top: float, left: float, right: float, paint: Color, covered := false):
	var l := m.radial(a,1)
	var r := m.radial(b,1)
	var p := l*inner+UP*top
	var q := r*inner+UP*top
	var u := r*outer+UP*top
	var v := l*outer+UP*top
	var x := UP*(top-left)
	var y := UP*(top-right)
	m.quad(p,q,u,v,paint)
	m.quad(v-x,u-y,q-y,p-x,paint.darkened(0.34))
	m.quad(v,u,u-y,v-x,paint)
	m.quad(q,p,p-x,q-y,paint.darkened(0.15))
	if covered and not Metal.full_castings: return
	m.quad(p,v,v-x,p-x,paint.darkened(0.2))
	m.quad(u,q,q-y,u-y,paint.darkened(0.2))

func pier(map, arches, i: int, shape: ArrayMesh):
	var start := 0.52*i/15
	var post = map.operation(arches,0,UP*PIER_BASE,Vector3(1,0,1),start,start+0.24)
	post.name = "ViaductPier%d"%i
	post.rotation.y = i*PI/8
	map.city.mount_casting(post,shape)

func cast_pier(c) -> ArrayMesh:
	var m := Metal.new()
	var floor := 0.0
	for layer in [[0.215,0.096,0.19,GOLD],[0.265,0.081,0.156,BLUE],
			[LINTEL,PIER_HALF,0.115,NIGHT],[1.36,0.083,0.16,GOLD],
			[1.444,0.073,0.137,BLUE],[1.495,0.10,0.20,GOLD]]:
		var ceiling: float = layer[0]-PIER_BASE
		block(m,-layer[1],layer[1],1.93-layer[2],1.93+layer[2],ceiling,floor,floor,Color(layer[3]))
		floor = ceiling
	# The light sits on the flat front face of the pier.
	var front := 2.045*cos(PIER_HALF)
	block(m,-0.032,0.032,front/cos(0.032),2.07,1.23-PIER_BASE,0.325-PIER_BASE,0.325-PIER_BASE,c.BRASS)
	block(m,-0.02,0.02,2.07*cos(0.032)/cos(0.02),2.095,1.185-PIER_BASE,0.37-PIER_BASE,0.37-PIER_BASE,Color(ICE))
	# The thrust pad meets the underside of the Zodiac at 1.535.
	var first := m.vertices.size()
	m.ring(0,0.166,1.505-PIER_BASE,0.02,c.INK,16)
	m.ring(0.085,0.145,1.525-PIER_BASE,0.02,c.COPPER,16)
	m.ring(0,0.057,1.524-PIER_BASE,0.018,c.EDGE,6)
	for v in range(first,m.vertices.size()): m.vertices[v].z += 1.93
	return m.bake()

func span(map, arches, i: int, shape: ArrayMesh):
	var start := 0.24+0.52*mini(15,i+1)/15
	var bridge = map.operation(arches,0,UP*LINTEL,Vector3(1,0,1),start,start+0.24)
	bridge.name = "ViaductArch%d"%i
	bridge.rotation.y = (i+0.5)*PI/8
	map.city.mount_casting(bridge,shape)

func cast_span(c) -> ArrayMesh:
	var m := Metal.new()
	for j in 9:
		var l := (2.0*j-9)/9
		var r := (2.0*j-7)/9
		var paint: Color = c.COPPER if j%2 else Color(LIGHT if j==4 else GOLD)
		block(m,l*ARCH_HALF,r*ARCH_HALF,1.84,2.02,0,-0.093-0.365*l*l,-0.093-0.365*r*r,paint,true)
	return m.bake()

const DIAL_UNIT := Dock.OUTER_AXIS/(Train.DIAL_PAIR.x+Train.DIAL_PAIR.y)
const DIAL_PITCH := DIAL_UNIT*Train.DIAL_PAIR.y
const INLAY_INDEX := Vector3(0,0.14,0.333)

# Continue the dock's outboard shaft above the deck. Both pinions
# share an axis. The upper pair has a larger module than the lower.
func dial_shaft(map, arches, pivot):
	var c = map.city
	var a: float = Dock.DIRECTIONS[4]
	var axis: Vector3 = c.ring_point(a,Dock.OUTER_AXIS)
	var seat := Dock.OUTER_Y+0.02+1.5*Dock.OUTER_UNIT*Dock.PIN*0.21
	var rise = map.operation(arches,0,axis+UP*seat,Vector3(1,0,1),0.65,1.0)
	var speed := State.drum_step(Train.DOCK_DRIVER)
	var shaft = map.spin(rise,Vector3.ZERO,UP,speed)
	var h := 1.535-seat
	var stem := Metal.new(true)
	stem.ring(0,0.079,h/2,h,c.INK,16)
	for y in [0.04,0.17,h-0.19,h-0.04]: stem.ring(0.078,0.115,y,0.072,c.BRASS,16)
	stem.bar(0,0.076,0.085,0.04,h/2,h-0.38,c.COPPER)
	stem.attach(shaft,c.metal)
	var pair := Train.DIAL_PAIR
	var pin = map.joint(pivot,axis+UP*0.115)
	pin.name = "ZodiacPinion"
	map.roof_pins[5] = pin
	c.gears.append([pin,speed,c.mesh_phase(a,0,pair.y,pair.x),false,4])
	var gear := Metal.new(true)
	gear.rim(pair.x*DIAL_UNIT,pair.x,0.2,c.COPPER,true)
	gear.ring(0.306,0.362,0,0.18,c.BRASS,24)
	for i in 6: gear.bar(i*PI/3,0.12,0.32,0.052,0,0.116,c.COPPER)
	gear.ring(0,0.147,0,0.23,c.BRASS,24)
	gear.ring(0,0.08,0.128,0.026,c.INK,8)
	gear.bar(0,0.165,0.296,0.035,0.068,0.02,Color(ICE))
	# Raise the end of the stripe above the spokes and teeth. Its base
	# sits on the brass land, entirely inside the pinion root circle.
	gear.bar(0,INLAY_INDEX.z-0.022,INLAY_INDEX.z+0.022,0.092,INLAY_INDEX.y-0.025,0.05,Color(ICE))
	gear.attach(pin,c.metal)

func cast_flange(detail: int, c) -> ArrayMesh:
	var flange := Metal.new(true)
	flange.rim(DIAL_PITCH,Train.DIAL_PAIR.y,0.2,c.BRASS,true,detail)
	flange.ring(1.87,2.406,-0.062,0.106,c.COPPER,120)
	flange.ring(2.14,2.405,0.0,0.11,c.BRASS,120)
	flange.ring(2.21,2.32,0.061,0.012,c.INK)
	for i in 60: flange.bar(i*TAU/60,2.225,2.305,0.037,0.073,0.012,c.EDGE)
	return flange.bake()

const RING_CAM := 0.09
const RING_RADIUS := 2.07
const OUTER_STUDS := 12

# Cut a compass star into each of the twelve bays between the long
# hour marks. Tile each face edge to edge so the folded inlay shares
# one surface and the rays cannot fight the enamel at grazing angles.
func zodiac_hours(inlay, c):
	for hour in 12:
		var a := TAU*(hour+0.5)/12
		var field := Color("116675") if hour%3==0 else Color("23445e")
		var top := UP*0.025
		var center: Vector3 = top+inlay.radial(a,1.50)
		var edge := []
		var rays := []
		for j in 16:
			var phase := TAU*j/16
			var ray := 0.92 if j%4==0 else (0.50 if j%2==0 else 0.26)
			var da := 0.173*sin(phase)
			var dr := 0.19*cos(phase)
			edge.append(top+inlay.radial(a+da,1.50+dr))
			rays.append(top+inlay.radial(a+da*ray,1.50+dr*ray))
		for j in 16:
			var k := (j+1)%16
			var tint: Color = c.EDGE if j%2 else c.BRASS
			inlay.cap(center,center,rays[k],rays[j],UP,tint,-1)
			inlay.cap(rays[j],rays[k],edge[k],edge[j],UP,field,-1)
			inlay.quad(edge[j],edge[k],edge[k]-top,edge[j]-top,field.darkened(0.25))


func cast_dial_face(c) -> ArrayMesh:
	var zodiac := Metal.new(true)
	# Keep pitch circles tangent throughout deployment. Only the
	# interior enamel folds, the teeth rise at their final radius.
	zodiac.ring(1.75,2.06,-0.064,0.098,c.COPPER)
	zodiac.ring(1.22,2.05,0.04,0.12,c.INK)
	zodiac.ring(2.03,2.15,0.00,0.106,c.BRASS)
	zodiac.ring(2.07,2.135,0.064,0.018,c.EDGE)
	zodiac.ring(1.255,1.285,0.11,0.02,c.EDGE,72)
	# Seat the index on the growing face before the remaining inlay.
	zodiac.bar(0,1.36,2.0,0.062,0.135,0.07,c.EDGE)
	zodiac.bar(0,1.82,2.0,0.16,0.19,0.04,Color(ICE))
	return zodiac.bake()

func cast_index(c) -> ArrayMesh:
	var inlay := Metal.new(true)
	for i in range(1,72):
		inlay.bar(i*TAU/72,1.36 if i%6==0 else 1.74,2,0.062,0.035,0.07,c.EDGE)
	zodiac_hours(inlay,c)
	return inlay.bake()

func cast_band(c, i: int, radius: float, divisions: int) -> ArrayMesh:
	var trim := Metal.new()
	# Twelve graduations pass the bearing per shaft revolution.
	var lacquer: Color = [Color("922e35"),Color("027680"),Color("183e68")][i]
	# The edge strips meet the lacquer flush. Use the wall itself
	# for the inlay to keep only one surface at each depth.
	for k in 96:
		var p := trim.radial(k*TAU/96,radius+0.11)
		var q := trim.radial((k+1)*TAU/96,radius+0.11)
		var a := p.normalized()*radius
		var b := q.normalized()*radius
		var rim := UP*0.066
		var lip := UP*0.038
		trim.quad(p+rim,q+rim,q+lip,p+lip,c.EDGE)
		trim.quad(p+lip,q+lip,q-lip,p-lip,lacquer)
		trim.quad(p-lip,q-lip,q-rim,p-rim,c.EDGE)
		trim.quad(a-rim,b-rim,b+rim,a+rim,c.BRASS.darkened(0.28))
		trim.prev_top = trim.cap(a+rim,b+rim,q+rim,p+rim,UP,c.BRASS,trim.prev_top)
		trim.prev_bottom = trim.cap(p-rim,q-rim,b-rim,a-rim,-UP,c.BRASS.darkened(0.25),trim.prev_bottom)
	for j in divisions:
		var major := j%(divisions/12)==0
		var tip := radius-(0.102 if major else 0.047)
		var width := 0.066 if major else 0.032
		trim.bar(TAU*j/divisions,tip,radius+0.096,width,0,0.159,c.EDGE if major else c.BRASS)
	var studs := OUTER_STUDS if i==2 else 4
	for j in studs:
		var mount: Vector3 = c.ring_point(j*TAU/studs,radius)
		var first := trim.vertices.size()
		trim.ring(0.072,0.105,0,0.19,c.BRASS,8,Metal.SHAFT)
		for v in range(first,trim.vertices.size()): trim.vertices[v] += mount
	return trim.bake()

func meridian(map,dock):
	var c = map.city
	var arches = map.tier(dock,5)
	# The masonry repeats around the dial. Only the cam and orientation
	# are per bay, even when running without exported resources.
	var post: ArrayMesh = c.Library.lookup("part_viaduct_pier",cast_pier.bind(c))
	var vault: ArrayMesh = c.Library.lookup("part_viaduct_span",cast_span.bind(c))
	for i in 16:
		pier(map,arches,i,post)
		span(map,arches,i,vault)
	viaduct_drive(map,arches)
	var dial = map.tier(dock,5)
	# Grow the race up from the column bearings. The shoulder joins
	# the enamel face to the bore of the rotating toothed rim.
	var pivot = map.operation(dial,0,UP*1.535,Vector3(1,0,1))
	dial_shaft(map,arches,pivot)
	var rate := State.drum_step(Train.ZODIAC)
	var face = map.spin(pivot,UP*0.115,UP,rate)
	face.name = "ZodiacFace"
	# Load the face before its index in both paths. Mixing a live face
	# with a preloaded index swaps the order of depth ties at the seam.
	var plate: MeshInstance3D = c.mount_casting(face,c.Library.lookup("part_zodiac_face",cast_dial_face.bind(c)))
	Metal.fold_casting(plate,pivot,1.93)
	c.mount_race(face,"zodiac",DIAL_UNIT,cast_flange.bind(c))
	var enamel = map.operation(dial,1,UP*1.75,Vector3(1,0,1))
	var markings = map.spin(enamel,Vector3.ZERO,UP,rate)
	markings.name = "ZodiacIndex"
	var index: MeshInstance3D = c.mount_casting(markings,c.Library.lookup("part_zodiac_index",cast_index.bind(c)))
	Metal.fold_casting(index,enamel,1.91)
	var rings = map.tier(dock,5)
	# Fixed bearing surrounds the output shaft inside the open dial.
	var pedestal = map.operation(rings,0,UP*0.444,Vector3(1,0,1),0.0,0.09)
	c.drum(pedestal,UP*0.54,0.108,1.08,NIGHT,0.19,16)
	for y in [0.04,0.24,0.83,0.99]: c.drum(pedestal,UP*y,0.14+y*0.08,0.075,GOLD,-1,16)
	c.drum(pedestal,UP*1.086,1.17,0.15,GOLD,-1,48)
	c.mount_casting(pedestal,c.Library.lookup("part_compass",compass.bind(c)))
	for i in 24:
		var marker = c.box(pedestal,c.ring_point(i*TAU/24,1.14,1.251),Vector3(0.035,0.02,0.048),GOLD)
		marker.rotation.y = i*TAU/24
	var rising = map.operation(rings,0,UP*1.685,Vector3.ZERO,RING_CAM,1.0)
	rising.set_meta("early_rise",true)
	var cradle = map.joint(rising,UP*2.325)
	cradle.name = "MeridianCradle"
	# The central shaft and the polar socket are keyed to the same
	# reduction. Tilt the outer band clear of the spindle at its nadir.
	var spindle = map.spin(rising,Vector3.ZERO,UP,State.drum_step(Train.SOLAR_SPINDLE))
	spindle.name = "SolarSpindle"
	var stem := Metal.new(true)
	var height := 2.325-SOLAR_RADIUS
	stem.ring(0,0.065,height/2,height,Color(NIGHT),16)
	stem.ring(0,0.132,0.046,0.092,c.BRASS,20)
	stem.ring(0,0.114,height-0.042,0.084,c.BRASS,20)
	stem.bar(0,0.052,0.072,0.035,height/2,height-0.18,c.EDGE)
	stem.attach(spindle,c.metal)
	for i in 3:
		var axis = c.group(cradle,Vector3.ZERO)
		axis.rotation = band_angles(i)
		if i==2: map.celestial_axis = axis
		var divisions: int = [60,48,State.RING_MARKS][i]
		var radius := band_radius(i)
		var ratio := track_drive(map,rising,axis,i,radius+0.11,divisions)
		var band = map.spin(axis,Vector3.ZERO,UP,ratio)
		var studs := OUTER_STUDS if i==2 else 4
		for j in studs:
			var mount: Vector3 = c.ring_point(j*TAU/studs,radius)
			c.drum(band,mount,0.072,0.21,ICE,-1,8)
		var make := cast_band.bind(c,i,radius,divisions)
		c.mount_casting(band,c.Library.lookup("part_celestial_%d"%i,make))
		Batch.bake(band)
	var sun = map.tier(dock,5)
	var core = map.operation(sun,1,UP*SOLAR_CENTER,Vector3.ZERO)
	var ball := SphereMesh.new()
	ball.radial_segments = 32
	ball.rings = 17
	var star = c.part(core,ball,Vector3.ZERO,LIGHT)
	star.scale = Vector3(1.79,0.895,1.79)
	ignition = -1.0
	plasma = ShaderMaterial.new()
	plasma.shader = preload("res://solar.gdshader")
	star.material_override = plasma
	map.glow(core,Vector3.ZERO,6.8,"ffb939",0.0)
	# The equatorial cage turns once per two output revolutions. The
	# turquoise index makes a full revolution distinct from one spoke.
	var frame = map.operation(sun,1,UP*SOLAR_CENTER,Vector3.ZERO,0.0,0.5)
	for part in [frame,core]: part.set_meta("anchor",[frame,UP*SOLAR_RADIUS])
	var cage = map.spin(frame,Vector3.ZERO,UP,State.drum_step(Train.SOLAR_SPINDLE))
	cage.name = "SolarCage"
	var corona := Metal.new()
	corona.ring(0,0.107,-SOLAR_RADIUS+0.021,0.042,c.BRASS,16)
	corona.ring(0.899,0.984,0,0.116,c.INK)
	corona.bar(0,0.19,0.31,0.092,0.959,0.046,Color(ICE))
	for side in [-1,1]:
		corona.ring(0.9,0.988,side*0.07,0.024,c.BRASS)
		corona.ring(0.19,0.31,side*0.908,0.056,c.COPPER,32)
	for i in 12:
		corona.bar(i*PI/6,0.984,spoke_radius(i)+0.05,0.085,0,0.09,Color(ICE) if i==0 else c.EDGE)
	corona.attach(cage,c.metal)
	for i in 3:
		var rib := Metal.new()
		rib.ring(0.905,SOLAR_RADIUS,0,0.048,c.COPPER,64)
		rib.attach(cage,c.metal).basis = Basis(UP,i*PI/3)*Basis(Vector3.RIGHT,PI/2)
	Batch.bake(cage)
	# Each lantern seats on one of the 72 brass ticks. Keep its peak
	# below the moving flange through every extension of the lift.
	var lantern: ArrayMesh = c.Library.lookup("part_solar_lantern",spire_casting.bind(c))
	for i in 8:
		var spire = map.operation(sun,0,c.ring_point(PI*i/4,2.37,0.072),Vector3(1,0,1),0.08*i,0.44+0.08*i)
		var casting := MeshInstance3D.new()
		casting.mesh = lantern
		casting.material_override = c.metal
		spire.add_child(casting)

# One shared shell. Glass and brass meet at the bezel instead of
# stacking a second cylinder over the wall.
func spire_casting(c) -> ArrayMesh:
	var m := Metal.new(true)
	var profile := [
		[0.155,0.0],[0.155,0.095,c.BRASS],[0.112,0.14,c.EDGE],
		[0.092,0.65,c.INK],[0.151,0.71,c.BRASS],[0.151,0.76,c.EDGE],
		[0.131,0.78,c.BRASS],[0.131,1.015,Color(LIGHT)],
		[0.172,1.04,c.BRASS],[0.172,1.075,c.EDGE],
		[0.035,1.315,Color(BLUE)],[0.035,1.34,c.EDGE]]
	m.shell(profile)
	m.ring(0,0.035,1.37,0.06,c.EDGE,8)
	return m.bake()
