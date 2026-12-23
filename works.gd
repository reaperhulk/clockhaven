extends RefCounted
## Each production hall is laid out in its own arbor coordinates.
## Positive Z is away from its power source. X is cross-feed travel.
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
var banks: Array[Node3D] = []
var heads := 0
const VALVE_TRAVEL := .32
const VALVE_TOP := .735
var frame: Node3D
var wheel: MeshInstance3D
var meshes: Array

func build(map, site: Node3D, i: int):
	var c = map.city
	radial = i in [1,3]
	angle = deg_to_rad(PLAN[i][0])
	teeth = PLAN[i][1]
	role = PLAN[i][2]
	radius = N.table_radius(i)
	root = c.group(site,N.table_offset(i))
	root.rotation.y = angle
	frame = c.group(root,Vector3.ZERO)
	rotor = c.group(root,Vector3.ZERO)
	meshes = c.castings(radius,teeth,N.FACE,c.COPPER,true,true)
	wheel = MeshInstance3D.new()
	wheel.mesh = meshes[1]
	wheel.material_override = c.metal
	rotor.add_child(wheel)
	var load_node = c.group(rotor,Vector3.ZERO)
	if role=="mint":
		mint(c,load_node,PLAN[i][3])
		return
	if role=="press":
		press(c,load_node,i)
	else:
		c.mount_structure(frame,"orrery_reader",reader.bind(c))
		c.mount_structure(load_node,"orrery_axle",orrery.bind(c))

func footing(stand: Node3D, c):
	c.drum(stand,-UP*0.73,radius+0.06,0.86,SHADE,radius-0.12,16)
	c.drum(stand,-UP*0.245,radius-0.16,0.11,STEEL,-1,32)
	c.drum(stand,-UP*0.155,0.21,0.11,BRASS,-1,12)
	# Keep the parked wheel supported through its bore. Only the
	# toothed casting slides, so dies and yoke stay on their guides.
	c.drum(stand,UP*0.015,radius*0.06,0.25,STEEL,-1,12)

func press(c, gear, i: int):
	# The crank pin rides in the Scotch yoke. Keep both joints live
	# even when the arm and cylinder banks load from the cache.
	throw_radius = radius*0.42
	c.mount_structure(gear,"press_arm_%d"%teeth,crank_arm.bind(c))
	pin = c.group(rotor,Vector3(0,0,throw_radius))
	c.drum(pin,UP*0.63,0.117,0.42,BRASS,-1,12)
	c.drum(pin,UP*0.89,0.196,0.1,"ffe291",-1,12)
	var axis = c.group(root,Vector3.ZERO)
	if radial:
		axis.rotation.y = -PI/2
	slide = c.group(axis,UP*0.62)
	c.mount_structure(slide,"press_slide_%d_%d"%[teeth,int(radial)],yoke.bind(c))
	heads = PLAN[i][3]
	c.mount_structure(frame,"press_block_%d"%i,cylinders.bind(c,heads))
	for side in [-1,1]:
		if radial and side<0: continue
		var bank: Node3D = c.group(axis,Vector3(side*2.98,-.78,0))
		c.mount_structure(bank,"valves_%d"%heads,cast_valves.bind(c,heads))
		banks.append(bank)

static func cylinder(count: int, j: int) -> Vector3:
	return Vector3(0,2.66+.65*(count-j),(j-(count-1)*.5)*.87)

func cast_valves(bank: Node3D, c, count: int):
	for j in count:
		var p := cylinder(count,j)
		c.box(bank,p+UP*.305,Vector3(.214,.50,.214),BRASS)
		c.drum(bank,p+UP*.61,.29,.11,BRASS,-1,12)
		c.drum(bank,p+UP*.70,.224,.07,"1c8f91",-1,12)

func compression(index: int) -> float:
	return .5+.5*signf(banks[index].position.x)*slide.position.x/throw_radius

func valve_tip(j: int) -> Vector3:
	return banks[j/heads].to_global(cylinder(heads,j%heads)+UP*VALVE_TOP)

func crank_arm(gear: Node3D, c):
	c.drum(gear,UP*0.18,0.22,0.20,BRASS,-1,16)
	c.box(gear,Vector3(0,0.35,throw_radius/2),Vector3(0.29,0.14,throw_radius+0.32),BRASS)

func yoke(slide_body: Node3D, c):
	for side in [-1,1]:
		c.box(slide_body,Vector3(side*0.205,0,0),Vector3(0.15,0.15,2*throw_radius+0.56),STEEL)
		c.box(slide_body,Vector3(0,0,side*(throw_radius+0.20)),Vector3(0.26,0.15,0.16),BRASS)
		if radial and side<0: continue
		c.box(slide_body,Vector3(side*1.95,0,0),Vector3(3.34,0.13,0.17),BRASS)

func cylinders(stand: Node3D, c, count: int):
	footing(stand,c)
	var guides = c.group(stand,Vector3.ZERO)
	if radial: guides.rotation.y = -PI/2
	for side in [-1,1]:
		if radial and side<0: continue
		var bank = c.group(guides,Vector3(side*2.98,-1.2,0))
		c.box(bank,UP*0.18,Vector3(1.17,0.36,count*0.87+0.2),SHADE)
		c.box(bank,UP*0.39,Vector3(1.22,0.06,count*0.87+0.28),BRASS)
		for j in count:
			var top := cylinder(count,j)
			var p := Vector3(0,.42,top.z)
			var height := top.y
			for direction in [-1,1]:
				c.box(bank,p+Vector3(0,1.405,direction*0.265),Vector3(0.4,0.29,0.124),STEEL)
			# Leave an open guide at the height of the sliding bar.
			c.drum(bank,p+UP*0.6,0.382,1.2,"863e26",-1,8)
			c.drum(bank,p+UP*1.23,0.41,0.06,BRASS,-1,8)
			c.drum(bank,p+UP*(height+1.55)/2,0.385,height-1.55,"6f3324",-1,8)
			for y in [1.62,height-0.47,height-0.16]:
				c.drum(bank,p+UP*y,0.417,0.096,BRASS,-1,8)
			c.drum(bank,p+UP*(height-0.31),0.402,0.13,c.LIT,-1,8)
			# Leave a square bore around the .214 stem. The stem stays
			# inside this guide even at full extension.
			for face in [-1,1]:
				var center := p+UP*(height+.26)
				c.box(bank,center+Vector3(.21*face,0,0),Vector3(.16,.52,.58),SHADE)
				c.box(bank,center+Vector3(0,0,.21*face),Vector3(.26,.52,.16),SHADE)
		for z in [-0.305,0.305]:
			c.box(bank,Vector3(0,1.83,z),Vector3(0.9,0.34,0.18),BRASS)

# Both dies strike each blank in turn. A single face cam keyed to the
# table lifts both dies. Odd station counts alternate the strokes.
const BLANK_TOP := 0.9985
const STROKE := 0.32
const SECTIONS := 20
const TRACK := 2.27
const LAMP_HEIGHT := 3.18
var dies: Array[Node3D] = []
var stations := 0
var profile := PackedFloat64Array()
var track_scale := Vector2.ONE

# Contact sampling needs the cam dimensions even if the mesh is loaded.
func mint(c, gear, count: int):
	stations = count
	var r := radius*0.72
	var pitch := r*0.63
	var inner := pitch-0.115
	var outer := pitch+0.115
	for j in SECTIONS+1:
		profile.append(STROKE*(0.5-0.5*cos(TAU*j/SECTIONS)))
	var n := stations*SECTIONS
	track_scale = Vector2(pitch/outer,pitch/inner)/sin(TAU/n)
	# Halls with the same wheel size share their fixed supports. The
	# table mesh also depends on the station count and the cam profile.
	c.mount_structure(frame,"mint_frame_%d"%teeth,mint_frame.bind(c,r))
	c.mount_structure(gear,"mint_table_%d_%d"%[teeth,count],coin_table.bind(c,r,inner,outer))
	var lamp = c.drum(gear,UP*LAMP_HEIGHT,0.29,0.4,"54ebed",0.055,8)
	lamp.mesh.cap_bottom = c.Metalwork.full_castings
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in [-1,1]: striker(c,side,r)

func face_cam(c, gear, inner: float, outer: float):
	var cam := preload("res://metalwork.gd").new()
	var base := TRACK-0.13
	var n := stations*SECTIONS
	for j in n:
		var a: Vector3 = c.ring_point(j*TAU/n,1)
		var b: Vector3 = c.ring_point((j+1)*TAU/n,1)
		var u := UP*(TRACK+profile[j%SECTIONS])
		var v := UP*(TRACK+profile[j%SECTIONS+1])
		cam.quad(a*inner+u,b*inner+v,b*outer+v,a*outer+u,c.BRASS)
		cam.quad(a*outer+u,b*outer+v,b*outer+UP*base,a*outer+UP*base,c.COPPER)
		cam.quad(a*inner+UP*base,b*inner+UP*base,b*inner+v,a*inner+u,c.COPPER)
	cam.attach(gear,c.metal)
	c.drum(gear,UP*(base-0.06),outer+0.04,0.12,"1d6679",-1,36)
	c.drum(gear,UP*1.51,0.22,1.24,BRASS,-1,12)
	c.drum(gear,UP*2.49,0.265,0.7,STEEL,-1,12)
	c.drum(gear,UP*2.91,0.32,0.14,BRASS,-1,12)

# A sloping sector is two triangles with a diagonal from inner A to
# outer B. On one triangle the outer B vertex supplies the rise. On
# the other only inner A is low. Use perpendicular distances to the
# radial edges to get those barycentric weights at the follower tip.
func lift_at(angle_on_cam: float) -> float:
	var piece := TAU/(stations*SECTIONS)
	var t := fposmod(angle_on_cam/piece,SECTIONS)
	var j := mini(floori(t),SECTIONS-1)
	var a := sin(piece*(t-j))
	var b := sin(piece*(1.0-t+j))
	var fraction := maxf(a*track_scale.x,1.0-b*track_scale.y)
	return lerpf(profile[j],profile[j+1],clampf(fraction,0,1))

func striker(c,side: int,r: float):
	var head = c.group(root,Vector3(side*r,BLANK_TOP,0))
	dies.append(head)
	c.mount_structure(head,"mint_die_%d_%d"%[teeth,side],cast_die.bind(c,-side*r*0.37))

func cast_die(head: Node3D, c, tip: float):
	var h := TRACK-BLANK_TOP
	c.drum(head,UP*0.064,0.153,0.128,BRASS,-1,16)
	c.drum(head,UP*(h+0.39)*0.5,0.099,h+0.17,STEEL,-1,12)
	# Point contact with the cam, with a steep enough flank to clear
	# the track even at the fastest part of the nine-station lift.
	c.drum(head,Vector3(tip,h+0.137,0),0,0.274,BRASS,0.086,10)
	c.box(head,Vector3(tip/2,h+0.35,0),Vector3(absf(tip)+0.23,0.152,0.22),BRASS)
	c.drum(head,UP*(h+0.495),0.146,0.14,"ffcd73",-1,10)

func coin_table(gear: Node3D, c, r: float, inner: float, outer: float):
	var count := stations
	c.drum(gear,UP*0.18,0.22,0.20,BRASS,-1,16)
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
	face_cam(c,gear,inner,outer)

func mint_frame(stand: Node3D, c, r: float):
	footing(stand,c)
	for side in [-1,1]:
		var leg = c.group(stand,Vector3(side*(radius+0.56),-1.2,0))
		c.box(leg,UP*0.30,Vector3(1.02,0.60,1.35),SHADE)
		c.box(leg,UP*1.59,Vector3(0.69,1.98,1.12),"1c5968")
		for y in [0.71,2.47]:
			c.box(leg,UP*y,Vector3(0.78,0.1,1.17),BRASS)
		for face in [-1,1]:
			c.box(leg,Vector3(0,1.59,face*0.57),Vector3(0.37,1.43,0.05),SHADE)
			for rib in [-1,1]:
				c.box(leg,Vector3(rib*0.09,1.59,face*0.605),Vector3(0.048,1.19,0.039),BRASS)
		for z in [-0.46,0.46]:
			c.box(leg,Vector3(0,1.76,z),Vector3(0.76,2.32,0.115),BRASS)
		# Paired rails leave a clear bore through the crosshead.
		var span: float = radius+0.56-r
		for z in [-0.237,0.237]:
			c.box(leg,Vector3(-side*span/2,2.93,z),Vector3(span+0.4,0.24,0.185),STEEL)
		var guide := preload("res://metalwork.gd").new()
		guide.ring(0.119,0.245,1.73,0.34,c.BRASS,16)
		guide.attach(stand,c.metal).position.x = side*r
		c.box(leg,UP*2.654,Vector3(0.8,0.148,1.15),STEEL)
		c.box(leg,UP*2.785,Vector3(0.85,0.115,1.2),BRASS)
		c.drum(leg,UP*2.98,0.55,0.275,"207182",0.49,8)
		c.drum(leg,UP*3.155,0.58,0.075,BRASS,-1,8)
		c.drum(leg,UP*3.67,0.56,0.96,"214e6c",0.07,8)
		c.drum(leg,UP*4.23,0.092,0.25,BRASS,-1,8)

# The fixed reader sits six pin pitches from the rotor's zero. A fork
# carries the lens above both heights of post, clear of the lifted rim.
const POSTS := 24
const PITCH := TAU/POSTS
const PIN_RADIUS := 2.48
const READER := Vector3(PIN_RADIUS,.96,0)

func reader(stand: Node3D, c):
	footing(stand,c)
	var post = c.group(stand,Vector3(3.30,0,0))
	c.box(stand,Vector3(2.96,-.67,0),Vector3(.72,.32,.32),STEEL)
	c.drum(post,UP*-.80,.32,.68,SHADE,.23,12)
	c.drum(post,UP*.11,.16,1.14,STEEL,-1,12)
	for y in [-.46,-.34,.59]:
		c.drum(post,UP*y,.21,.07,BRASS,-1,12)
	c.drum(post,UP*.76,.24,.16,BRASS,-1,12)
	c.drum(post,UP*.87,.16,.06,SHADE,-1,12)
	c.drum(post,UP*.94,.10,.08,BRASS,.07,8)
	for side in [-1.,1.]:
		c.box(stand,Vector3(2.89,.76,side*.106),Vector3(.82,.105,.07),BRASS)
	var head = c.group(stand,Vector3(PIN_RADIUS,0,0))
	c.drum(head,UP*.755,.164,.13,SHADE,-1,16)
	c.drum(head,UP*.85,.175,.06,BRASS,-1,16)
	c.drum(head,UP*.92,.127,.08,"54ebed",.085,8)

func orrery(gear: Node3D, c):
	c.drum(gear,UP*0.18,0.22,0.20,BRASS,-1,16)
	# All three hoops seat on one transverse axle. Tilt the innermost
	# meridian away from the spindle even at its lowest point.
	for j in 3:
		var r := 1.55+0.24*j
		var band := preload("res://metalwork.gd").new()
		band.ring(r-0.08,r,0,0.085,c.BRASS if j!=1 else c.COPPER,56)
		var hoop = band.attach(gear,c.metal)
		hoop.position.y = 2.61
		hoop.rotation.x = [1.31,0.84,-1.02][j]
	c.drum(gear,UP*1.215,0.135,1.87,BRASS,-1,12)
	c.drum(gear,UP*2.07,0.31,0.16,BRASS,0.50,16)
	c.drum(gear,UP*2.35,0.51,0.4,"54ebed",0.92,24)
	c.drum(gear,UP*2.61,0.96,0.12,BRASS,-1,24)
	c.drum(gear,UP*2.87,0.92,0.4,"54ebed",0.51,24)
	c.drum(gear,UP*3.12,0.51,0.10,BRASS,0.31,16)
	for side in [-1,1]:
		var shaft = c.drum(gear,Vector3(1.50*side,2.61,0),0.052,1.10,BRASS,-1,12)
		shaft.rotation.z = PI/2
		var cap = c.drum(gear,Vector3(2.1*side,2.61,0),0.118,0.105,STEEL,-1,12)
		cap.rotation.z = PI/2
		c.drum(gear,Vector3(2.10*side,2.70,0),0.049,0.09,"54ebed",-1,8)
	for j in POSTS:
		var post = c.box(gear,c.ring_point(PITCH*j,PIN_RADIUS,0.25),Vector3(0.089,0.34 if j%3 else 0.66,0.13),BRASS)
		post.rotation.y = PITCH*j

# Preserve full turns for contact sampling. Node rotations alone wrap at
# the seam, and the neighboring mints can turn in opposite directions.
# One casting per moving bank or rotor. Its bore clears the existing
# cap or blank, so the strike and the crown of the valve remain visible.
var collars: Array[MeshInstance3D] = []

var race: MeshInstance3D

func sync_tooling(city, s, i: int, close: bool):
	if i in [1,2]:
		if s.bearing_site==i and not race:
			var band := preload("res://metalwork.gd").new(true)
			var top := .94 if i==1 else LAMP_HEIGHT+.2
			band.ring(.07,.19,top+.022,.044,Color("5be8da"),32)
			band.ring(.09,.17,top+.054,.02,Color("fff1aa"),32)
			race = band.attach(pin if i==1 else rotor,city.metal)
		if race: race.visible = s.bearing_site==i
	var show := close and i<9 and N.tooled(s,i)
	if show and collars.is_empty():
		var casting := preload("res://metalwork.gd").new(true)
		for j in (stations if stations else heads):
			var first := casting.vertices.size()
			var offset: Vector3
			if stations:
				offset = city.ring_point(TAU*j/stations,radius*.72,.934)
				casting.ring(.183,.234,.016,.032,Color("5be8da"),20)
				casting.ring(.201,.234,.039,.014,Color("fff1aa"),20)
			else:
				offset = cylinder(heads,j)+UP*.665
				casting.ring(.233,.318,.021,.042,Color("f8b44c"),20)
				casting.ring(.241,.308,.052,.020,Color("fff1aa"),20)
			for k in range(first,casting.vertices.size()): casting.vertices[k] += offset
		var part := casting.attach(rotor if stations else banks[0],city.metal)
		collars.append(part)
		if banks.size()==2:
			var second := MeshInstance3D.new()
			second.mesh = part.mesh
			second.material_override = city.metal
			banks[1].add_child(second)
			collars.append(second)
	for part in collars: part.visible = show

var rotor_angle := 0.0

func strike_since(previous: float) -> int:
	if not stations or previous==rotor_angle: return -1
	# Both tools share a contact time for even station counts. With
	# odd counts the opposite die falls halfway between successive hits.
	var faces := 1 if stations%2==0 else 2
	var scale := stations*faces/TAU
	var sign_turn := 1.0 if rotor_angle>previous else -1.0
	var from := floori((previous-PI/2)*scale*sign_turn+1e-9)
	var to := floori((rotor_angle-PI/2)*scale*sign_turn+1e-9)
	return posmod(to,faces) if to==from+1 else -1

func sync(city, shaft: float, engaged: bool):
	root.visible = engaged
	if not root.visible: return
	rotor_angle = city.mesh_phase(angle,shaft,32,teeth)-angle
	rotor.rotation.y = fmod(rotor_angle,TAU)
	if slide:
		slide.position.x = (cos(rotor.rotation.y) if radial else sin(rotor.rotation.y))*throw_radius
		for k in banks.size():
			banks[k].position.y = -.78+VALVE_TRAVEL*compression(k)
	for j in dies.size():
		var die := dies[j]
		var bearing := -PI/2 if j==0 else PI/2
		die.position.y = BLANK_TOP+lift_at(bearing-rotor.rotation.y)

# Inlaid leaves ride the Crown wheel, spanning from its raised hub
# to just inside the rim blocks. The reader scans a separate pin track.
var leaves := {}
func sync_quadrants(city, s):
	if leaves.is_empty() and s.quadrants.is_empty(): return
	for n in 4:
		var count := floori(6*N.quadrant_progress(s,N.PRESSES[n]))
		if not count and not leaves.has(n): continue
		if count and (not leaves.has(n) or leaves[n].get_meta("count")!=count):
			if leaves.has(n): leaves[n].queue_free()
			var casting := preload("res://metalwork.gd").new(true)
			for j in count:
				var a := n*PI/2+j*PITCH
				for band in [[.69,.80,.144,city.BRASS],[.80,2.04,.139,Color("174352")],[2.04,2.17,.144,city.BRASS]]:
					casting.strip(casting.radial(a+.012,band[1]),casting.radial(a+PITCH-.012,band[1]),band[0],band[2],2*(band[2]-.12),band[3])
				var mid := a+PITCH*.5
				var enamel := Color("56e7da") if j%3 else Color("ffcc68")
				casting.bar(mid,.86,1.34,.046,.181,.046,city.BRASS)
				casting.bar(mid,1.34,1.93,.081,.181,.046,enamel)
				for side in [-1.,1.]:
					casting.bar(mid+side*.075,1.18,1.98,.028,.174,.032,city.BRASS)
			leaves[n] = casting.attach(rotor,city.metal)
			leaves[n].set_meta("count",count)
		leaves[n].visible = count>0

# Four stacked cams key to the existing .135-radius spindle. The lowest
# rests on its .28-high foot. The outer hoop never descends below .83.
# The table station count sets the lobes. Each crest gets a timing mark.
var cams: Array[MeshInstance3D] = []

func sync_cams(city, s):
	var count: int = s.cam_orders.size()-N.pending_cams(s)
	while cams.size()>count: cams.pop_back().queue_free()
	while cams.size()<count:
		var level := cams.size()
		var job: Dictionary = s.cam_orders[level]
		var lobes: int = PLAN[job.table][3]
		var blank := preload("res://metalwork.gd").new()
		var r := 1.52-level*.28
		var y := .28+level*.12
		var tint := Color("226071") if level%2 else Color("9c4527")
		var steps := lobes*12
		for j in steps:
			var a := TAU*j/steps
			var b := TAU*(j+1)/steps
			var p := blank.radial(a,r+.085*cos(a*lobes))
			var q := blank.radial(b,r+.085*cos(b*lobes))
			blank.strip(p,q,.136,y+.05,.10,tint)
			blank.strip(p,q,r-.13,y+.11,.02,city.BRASS)
			if j%12==0:
				blank.bar(a,r-.235,r-.14,.065,y+.11,.02,Color("87faef"))
		blank.ring(.136,r-.25,y+.11,.02,city.BRASS,steps)
		cams.append(blank.attach(rotor,city.metal))
