extends RefCounted
## Equal sheaves. The first shares its key with the hub, the second drives
## a remote dispatch tower. Travel is arc length, including both bends.
const N = preload("res://north.gd")
const UP = Vector3.UP
const R = 0.95
const GOLD = "dc9740"
const INK = "152b42"
const EDGE = "f8cd76"
const RED = "943725"
const SEA = "166478"
const ROUTES = {3:Vector2(-5.8,-12.6),4:Vector2(5.4,-12.3),
	7:Vector2(-20.8,0.6),8:Vector2(17.6,2.16)}
var root: Node3D
var fixed: Node3D
var driver: Node3D
var follower: Node3D
var loads := []
var span: float
var length: float
var angle: float
var town: int
var height: float
var cable_phase: float
var payload: MeshInstance3D
var finish: Material

func build(c,base,id: int):
	town = id
	finish = c.metal
	var p: Vector2 = ROUTES[id]
	var line := Vector3(p.x,N.SOURCE.y,p.y)-N.center(id)
	angle = atan2(line.x,line.z)
	span = line.length()
	length = span*2+TAU*R
	root = c.group(base,-UP*0.683)
	root.rotation.y = angle
	fixed = c.group(root,Vector3.ZERO)
	driver = c.group(root,Vector3.ZERO)
	follower = c.group(root,Vector3.BACK*span)
	var color := RED if id%2 else SEA
	height = 4.05 if id<7 else 2.18
	c.mount_structure(fixed,"tram_%d"%id,build_station.bind(c,color))
	c.mount_structure(driver,"tram_driver",sheave.bind(c))
	c.mount_structure(follower,"tram_return_%d"%id,return_tower.bind(c,color))
	for j in 8:
		var cart = c.group(root,Vector3.ZERO)
		c.mount_structure(cart,"tram_cart_"+color,carriage.bind(c,color))
		loads.append(cart)

func carriage(cart: Node3D, c, color: String):
	c.box(cart,UP*0.121,Vector3(0.31,0.08,0.57),color)
	c.box(cart,UP*0.215,Vector3(0.235,0.11,0.42),EDGE)

func sheave(rotor: Node3D, c):
	c.drum(rotor,UP*0.05,R-0.046,0.18,INK,-1,36)
	c.drum(rotor,-UP*0.055,R+0.075,0.03,GOLD,-1,36)
	for j in 8:
		var spoke = c.box(rotor,c.ring_point(j*PI/4,0.48,0.16),Vector3(0.067,0.04,0.67),GOLD)
		spoke.rotation.y = j*PI/4
	c.drum(rotor,UP*0.24,0.15,0.32,GOLD,-1,12)

func return_tower(follower: Node3D, c, color: String):
	sheave(follower,c)
	c.drum(follower,UP*height*0.5,0.127,height,EDGE,-1,12)
	for y in [0.77,height-0.64,height+0.36]:
		c.drum(follower,UP*y,0.40,0.13,GOLD,-1,12)
	c.drum(follower,UP*(height+0.52),1.15,0.20,INK,-1,24)
	c.drum(follower,UP*(height+0.67),1.14,0.10,GOLD,-1,24)
	c.drum(follower,UP*(height+0.82),1.09,0.20,color,0.40,12)
	for j in 6:
		c.drum(follower,c.ring_point(j*TAU/6,0.8,height+0.91),0.093,0.14,c.LIT,-1,8)
	c.drum(follower,UP*(height+1.39),0.33,1.03,EDGE,0.025,8)

func build_station(platform: Node3D, c, color: String):
	for side in [-1,1]:
		c.box(platform,Vector3(side*R,0,span/2),Vector3(0.094,0.16,span),GOLD)
		c.box(platform,Vector3(side*R,-0.16,span/2),Vector3(0.32,0.15,span),INK)
		# A raised track crosses from the high courts down to the quay.
		# Seat piers below even the recessed gutters between blocks.
		var bays := floori(span/1.4)
		for j in range(1,bays-1):
			var d := span*j/bays
			c.box(platform,Vector3(side*R,-0.98,d),Vector3(0.195,1.5,0.27),INK)
			c.box(platform,Vector3(side*R,-0.35,d),Vector3(0.309,0.18,0.39),color)
			c.box(platform,Vector3(side*R,-0.46,d),Vector3(0.316,0.05,0.42),GOLD)
			c.box(platform,Vector3(side*(R+0.095),-0.82,d),Vector3(0.038,0.67,0.095),GOLD)
	for end in 2:
		for j in 24:
			var a := (j+0.5)*PI/24-PI/2+(1-end)*PI
			var seg = c.box(platform,c.ring_point(a,R,0)+Vector3.BACK*span*end,Vector3(0.129,0.16,0.094),GOLD)
			seg.rotation.y = a
	# The terminal arcade straddles the moving cable and carries its dial.
	var hall = c.group(platform,Vector3.BACK*span)
	c.drum(hall,-UP*1.11,1.58,1.21,INK,1.87,12)
	c.drum(hall,-UP*0.341,1.99,0.33,INK,-1,12)
	c.drum(hall,-UP*0.161,1.91,0.03,GOLD,-1,12)
	for j in 6:
		var a := (j-2.5)*PI/4.8
		var pier = c.group(hall,c.ring_point(a,1.59,-0.145))
		pier.rotation.y = a
		c.box(pier,UP*height/2,Vector3(0.34,height,0.33),color)
		for y in [0.16,height-0.25]:
			c.box(pier,UP*y,Vector3(0.46,0.19,0.45),GOLD)
		c.box(pier,UP*(height*0.53),Vector3(0.12,height*0.56,0.35),EDGE)
	var gallery := preload("res://metalwork.gd").new()
	gallery.ring(1.29,1.88,height-0.08,0.17,c.BRASS,32)
	gallery.ring(1.34,1.82,height+0.11,0.21,Color(color),32)
	gallery.ring(1.27,1.87,height+0.26,0.09,c.BRASS,32)
	gallery.attach(hall,c.metal)

# Every carrier passes the terminal once per loop.
func passes_per_minute(rpm: float) -> float:
	return absf(rpm)*TAU*R*loads.size()/length

func sample(d: float) -> Vector3:
	if d<span: return Vector3(-R,0,d)
	d -= span
	if d<PI*R: return Vector3(-R*cos(d/R),0,span+R*sin(d/R))
	d -= PI*R
	if d<span: return Vector3(R,0,span-d)
	d -= span
	return Vector3(R*cos(d/R),0,-R*sin(d/R))

const CARGO = {3:"Castings",4:"Coin dies",7:"Firebrick",8:"Bullion"}

func fare() -> int:
	return 2*N.rebate(town)

func distance_at(j: int) -> float:
	return fposmod((cable_phase-angle)*R+length*j/loads.size(),length)

# Reserve the next cart to round the near pulley. Opposite branches
# approach from opposite sides. The far bend is exactly half a loop away.
func reserve_cart(s, returning: bool) -> Dictionary:
	var station := length-PI*R*.5 if not returning else span+PI*R*.5
	var travel := length
	var cart := -1
	var direction := N.direction_at(town)
	for j in loads.size():
		var gap := fposmod(direction*(station-distance_at(j)),length)
		if gap<travel:
			travel = gap
			cart = j
	var departure: float = s.shafts[4]+travel/R
	return {"cart":cart,"departure":departure,"arrival":departure+length/(2*R)}

func dispatch(s) -> bool:
	if s.north[town]!=3 or s.freight.has(town) or s.brass<fare(): return false
	s.freight[town] = reserve_cart(s,false)
	s.brass -= fare()
	return true

# The centrifugal latch opens at the far station. Once hooked, the
# empty cart can coast back at any speed, even after a downshift.
const RETURN_RPM := 26

func rpm(s) -> float:
	return s.speed*s.ratio(s.drive)*s.gearing(s.couplings[4])*60/TAU

func recall(s) -> bool:
	if not s.delivered(town) or s.freight[town].has("back") or rpm(s)<RETURN_RPM: return false
	s.freight[town].back = reserve_cart(s,true)
	return true

# The cart deck is 0.27 above the cable. Keep the stack folded while it
# passes beneath the hub (underside at 0.313) and under the return arcade.
const DECK := .27
const CLEAR := 2.15
const RISE := .85

func cast_load():
	var metal := preload("res://metalwork.gd").new(true)
	var enamel := Color(RED if town%2 else SEA)
	for k in 3:
		var y := .14*k
		metal.ring(.048,.18,y+.05,.10,enamel,16)
		metal.ring(.048,.185,y+.12,.04,Color(EDGE),16)
	metal.ring(0.,.046,.235,.47,Color(GOLD),12)
	metal.ring(0.,.093,.50,.06,Color("62f4dd"),12)
	payload = metal.attach(root,finish)
	payload.visible = false

func sync_load(s):
	if payload: payload.visible = false
	if not root.visible or not s.freight.has(town): return
	var progress: float = s.freight_progress(town)
	if progress<=0. or progress>=1.: return
	var cart: Node3D = loads[s.freight[town].cart]
	var clearance := minf(cart.position.z,span-cart.position.z)
	if clearance<=CLEAR: return
	if not payload: cast_load()
	payload.position = cart.position+UP*DECK
	payload.scale.y = maxf(.001,smoothstep(CLEAR,CLEAR+RISE,clearance))
	payload.visible = true

func sync(phase: float, engaged: bool):
	root.visible = engaged
	if not root.visible: return
	cable_phase = phase
	driver.rotation.y = fmod(phase-angle,TAU)
	follower.rotation.y = driver.rotation.y
	for j in loads.size():
		var d := distance_at(j)
		loads[j].position = sample(d)
		var path: Vector3 = sample(fposmod(d+0.001,length))-loads[j].position
		loads[j].rotation.y = atan2(path.x,path.z)

const Relay = preload("res://relay.gd")
var crates := {}
var crown: MeshInstance3D
var sections := 0
var pawls := 0
var dial: MeshInstance3D

# The same clearances apply on both tracks. Only the assigned carriage
# carries the counterweight home. No meshes are needed under the decks.
func sync_relay(s):
	if dial: dial.visible = false
	if crown: crown.visible = false
	for crate in crates.values(): crate.visible = false
	if not root.visible or not s.relays.has(town): return
	var order: Dictionary = s.relays[town]
	var arrived := Relay.delivered(s,order)
	var count: int = 6*order.stage+floori(6.*arrived/order.count)
	var installed: int = order.stage*3+Relay.seats(s,town)
	if count!=sections or installed!=pawls:
		pawls = installed
		sections = count
		if crown: crown.queue_free()
		crown = build_relay(count) if count else null
	if crown: crown.visible = true
	if count>=6 and not dial:
		var face := preload("res://metalwork.gd").new()
		face.ring(1.34,1.82,.33,.05,Color(INK),48)
		for k in 60:
			face.bar(TAU*k/60,1.39 if k%5==0 else 1.57,1.78,.065 if k%5==0 else .033,.369,.028,Color(EDGE))
		dial = face.attach(fixed,finish)
		dial.position = Vector3(0,height,span)
	if dial: dial.visible = count>=6
	if arrived==order.count: return
	for n in range(arrived,order.count):
		if Relay.departure(order,n)>s.shafts[4]: break
		show_crate(Relay.cart(order,n))
	if order.has("back") and order.back-s.shafts[4]<=order.half and order.back>s.shafts[4]:
		show_crate(Relay.cart(order,order.ballast))

func show_crate(j: int):
	var cart: Node3D = loads[j]
	var clearance := minf(cart.position.z,span-cart.position.z)
	if clearance<=CLEAR: return
	if not crates.has(j):
		if not payload: cast_load()
		var crate := MeshInstance3D.new()
		crate.mesh = payload.mesh
		crate.material_override = finish
		crates[j] = crate
		cart.add_child(crate)
		crate.position = UP*DECK
	crates[j].visible = true
	crates[j].scale.y = maxf(.001,smoothstep(CLEAR,CLEAR+RISE,clearance))

# Six cap studs support the bearing. The cage clears the original .33
# spindle and the lantern sits above its tip at height + 1.905.
const PAWL_Y := [1.11,1.67,2.51]
const PAWL_RADIUS := [1.08,.94,.94]

static func pawl_angle(stage: int,i: int) -> float:
	return i*TAU/3.+(.19 if stage==0 else 0.)

func pocket(stage: int,i: int) -> Vector3:
	var radial := Vector3.BACK.rotated(UP,pawl_angle(stage,i))
	return follower.to_global(UP*(height+PAWL_Y[stage])+radial*(PAWL_RADIUS[stage]+.18))

func build_relay(count: int) -> MeshInstance3D:
	var m := preload("res://metalwork.gd").new()
	var gold := Color(EDGE)
	var metal := Color(GOLD)
	var enamel := Color(RED if town%2 else SEA)
	var glass: Color = {3:Color("79ffe9"),4:Color("ffec83"),7:Color("ff9e69"),8:Color("b1cdff")}[town]
	var trim := Color("132c44")
	for j in count:
		var a := TAU*j/6
		var phase := j/6
		var p := m.radial(a-PI/6,1.)
		var q := m.radial(a+PI/6,1.)
		if phase==0:
			m.strip(p*1.06,q*1.06,.55,1.04,.12,metal)
			m.strip(p,q,.62,1.16,.12,enamel)
			m.strip(p*1.05,q*1.05,.59,1.25,.06,gold)
			for k in 4:
				m.bar(a+(k-1.5)*PI/12,.84,1.10,.052,1.16,.078,glass)
		elif phase==1:
			m.bar(a,.74,.90,.14,1.68,.56,metal)
			m.bar(a,.90,.94,.075,1.68,.56,glass)
			m.bar(a,.73,.93,.22,1.34,.12,trim)
			m.bar(a,.73,.93,.22,2.02,.12,trim)
			var edge := a+PI/6
			m.bar(edge,.81,.866,.047,1.68,.80,gold)
			m.strip(p*1.07,q*1.07,.44,2.13,.10,gold)
			m.strip(p,q,.38,2.24,.12,enamel)
		else:
			m.strip(p*1.06,q*1.06,.0,2.35,.10,metal)
			m.strip(p*.71,q*.71,.0,2.55,.30,glass)
			m.bar(a,.71,.75,.069,2.55,.30,trim)
			m.bar(a,.85,.94,.095,2.50,.20,enamel)
			m.bar(a,.86,.93,.074,2.65,.10,gold)
			m.strip(p*.76,q*.76,.0,2.74,.08,gold)
			m.strip(p*.51,q*.51,.0,2.87,.18,glass)
	for j in pawls:
		var angle_at := pawl_angle(j/3,j%3)
		var tier := j/3
		var y: float = PAWL_Y[tier]
		var r: float = PAWL_RADIUS[tier]
		m.bar(angle_at,r-.18,r+.05,.16,y,.108,trim)
		m.bar(angle_at,r+.05,r+.17,.146,y,.174,gold)
		m.bar(angle_at,r+.17,r+.197,.105,y,.112,Color("60f5dd"))
	if count>=6:
		m.bar(0,1.05,1.76,.08,1.25,.06,gold)
		m.bar(0,1.66,1.76,.10,.84,.76,glass)
	if count==18:
		m.shell([[.57,2.96,gold],[.57,3.01,gold],[.43,3.09,enamel],[.23,3.13,gold],
			[.17,3.20,trim],[.17,3.32,metal],[.06,3.38,gold],[.06,3.48,metal],
			[.15,3.55,glass],[.15,3.68,glass],[.055,3.76,glass],[.012,4.02,gold]],12)
		m.disk(.012,4.025,.01,gold,12,true)
	var node := m.attach(follower,finish)
	node.position.y = height
	return node

# The counterweight dial shares the absolute phase of the return sheave.
# Keep pin locations in the stationary frame while the index sweeps them.
var comb: MeshInstance3D
var fitted_mask := -1
var origin := 0.

func pin_angle(j: int) -> float:
	return origin+N.direction_at(town)*j*TAU/8.

func pin_center(j: int) -> Vector3:
	return fixed.to_global(Vector3.BACK*span+Vector3(0,height+.444,1.69).rotated(UP,pin_angle(j)))

func sync_comb(s):
	if not s.Rounds.available(s):
		if comb: comb.visible = false
		fitted_mask = -1
		return
	var mask: int = s.Rounds.mask(s,s.Rounds.TOWNS.find(town))
	if mask==fitted_mask: return
	origin = fposmod(cable_phase-angle-N.direction_at(town)*s.shafts[4],TAU)
	fitted_mask = mask
	if comb:
		comb.queue_free()
		comb = null
	if not mask: return
	# Dial top .355, graduations .383, shoe top .444, index bottom .46.
	var m := preload("res://metalwork.gd").new()
	for beat in 8:
		if mask&(1<<beat):
			m.bar(pin_angle(beat),1.40,1.78,.105,.414,.06,Color("60f9ec"))
			m.bar(pin_angle(beat),1.37,1.46,.16,.369,.028,Color(EDGE))
	comb = m.attach(fixed,finish)
	comb.position = Vector3(0,height,span)

const Glass = preload("res://glass.gd")
var rose: MeshInstance3D
var rose_count := 0

func trim_radius(facing: float, radius: float) -> float:
	if facing<.25: return radius
	var reach := 2.31 if town==3 else 1.94
	var cap := reach/facing
	var outer := Glass.INNER+4*Glass.WIDTH
	# Smooth minimum rounds the shoulders at the transition to the rim.
	var limit := (outer+cap-sqrt(pow(outer-cap,2)+.012))*.5
	return Glass.INNER+(radius-Glass.INNER)*(limit-Glass.INNER)/(outer-Glass.INNER)

func socket(j: int, radius: float) -> Vector3:
	if town in [3,4]:
		radius = trim_radius(sin(angle+pin_angle(j))*(1. if town==3 else -1.),radius)
	return fixed.to_global(Vector3.BACK*span+Vector3(0,height+.34,radius).rotated(UP,pin_angle(j)))

# Build a single stationary mesh only when a new pane locks. A brass
# flange seats against the 32-sided outer face of the existing gallery.
func sync_window(s):
	var line: Array = s.windows.get(town,[])
	var count := 0
	for job in line: count += Glass.panes(s,job)
	if count==rose_count: return
	rose_count = count
	if not count:
		if rose:
			rose.visible = false
			rose.queue_free()
			rose = null
		return
	var m := preload("res://metalwork.gd").new()
	var gold := Color(EDGE)
	m.ring(1.82,1.92,.090,.170,gold,32)
	var flange := m.vertices.size()
	for n in count:
		var layer := n/8
		var job: Dictionary = line[layer]
		var k: int = (job.offset+n)%8
		var center := pin_angle(k)
		var r := Glass.INNER+Glass.WIDTH*layer
		var tint: Color = Glass.COLORS[job.cells[k]]
		for i in 16:
			var a := center+(i-8)*TAU/128
			var u := m.radial(a,1.)
			var v := m.radial(a+TAU/128,1.)
			var edge := r+Glass.WIDTH
			m.strip(u*edge,v*edge,r,.217,.084,Color(GOLD))
			if i==0 or i==15: continue
			var f := minf(i,15-i)/7.
			var width := .043+.075*f
			var mid := r+.135
			m.strip(u*(mid+width),v*(mid+width),mid-width,.28,.042,tint.darkened(.42-.36*f))
			if i in [7,8]:
				m.strip(u*(mid+.065),v*(mid+.065),mid-.065,.312,.022,tint.lightened(.5))
			m.strip(u*edge,v*edge,edge-.023,.28,.042,gold)
		m.bar(center-PI/8,r+.015,r+.255,.044,.29,.062,gold)
	# Confine the two inner windows to the outside of the central
	# mechanism's swept cylinder. Only shorten radial spans, keeping
	# every pane centred on its own shaft crossing and its brass seat.
	if town in [3,4]:
		var inward := Vector3.RIGHT.rotated(UP,-angle)*(1. if town==3 else -1.)
		for i in range(flange,m.vertices.size()):
			var v := m.vertices[i]
			var r := Vector2(v.x,v.z).length()
			if r<=Glass.INNER: continue
			var facing := v.dot(inward)/r
			var radius := trim_radius(facing,r)
			m.vertices[i] = Vector3(v.x*radius/r,v.y,v.z*radius/r)
	if rose:
		rose.mesh = m.bake()
	else:
		rose = m.attach(fixed,finish)
		rose.position = Vector3(0,height,span)
