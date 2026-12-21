extends RefCounted
var wire := preload("res://skywire_view.gd").new()
var duet := preload("res://duet_view.gd").new()
var score := preload("res://score_view.gd").new()
var canopy := preload("res://canopy_view.gd").new()
var falls := preload("res://twinfalls_view.gd").new()
var line := preload("res://crown_line_view.gd").new()
var east := preload("res://eastworks_view.gd").new()
var mosaic := preload("res://mosaic_view.gd").new()
const R = preload("res://sunline.gd")
const M = preload("res://metalwork.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const GOLD := Color("ffc45c")
const INK := Color("11283d")
const IVORY := Color("ffe0a0")
const TEAL := Color("16777c")
const LIT := Color("6affef")
const PAINT := [Color("9c372e"),TEAL,Color("365d9e"),Color("90416a"),Color("16745b"),Color("6750a1"),Color("ac4727"),Color("286b93")]
const GOODS := [Color("eaae57"),Color("f17456"),Color("abcaff")]
var inside := false
var close := -1
var held := -1
var note := ""
var root: Node3D
var feed := []
var wheels := []
var buildings := []
var crates := []
var markets := {}
var car: Node3D
var links: MultiMesh
var last_distance := -1.
var parked := -1
var heard := -1

var wheel_mesh: Mesh
var guides := []
var guide_meshes := {}
var fitted := -1

# The rope runs from y=1.84 to 2.16. Keep the rim below the trolley
# kingpin (bottom at 2.075) and the crown between the two car paths.
func guide_mesh(front: int,rear: int) -> Mesh:
	var key := front*7+rear
	if guide_meshes.has(key): return guide_meshes[key]
	var m := M.new()
	m.disk(.31,-1.15,1.94,GOLD,16,false)
	m.disk(.72,0.,.36,TEAL,32,false)
	m.disk(.48,.24,.12,GOLD,24,false)
	m.disk(.30,.36,.12,LIT,20,false)
	m.ring(2.95,R.GUIDE_RADIUS,0.,.18,TEAL,96)
	m.ring(2.85,3.11,.105,.03,GOLD,96)
	m.ring(1.7,1.83,.075,.08,GOLD,48)
	for j in 12:
		var angle := j*TAU/12.
		m.bar(angle,.67,2.99,.15,-.025,.13,INK)
		var built := j/2<(front if j%2==0 else rear)
		if built:
			m.bar(angle,.71,2.85,.30,.06,.07,GOLD if j%2==0 else IVORY)
			m.bar(angle,.78,1.65,.10,.10,.04,LIT if j%2 else TEAL)
		m.bar(angle,2.88,3.09,.11,.14,.04,LIT if built else INK)
	guide_meshes[key] = m.bake()
	return guide_meshes[key]

func guide(g,lane: int) -> Vector2:
	return g.screen_point(guides[lane].global_position+U*.36)

func sync_guides(s,travel: float):
	var parts := R.bearings(s)
	var total := R.fitted(s)
	for lane in 4:
		var wheel: MeshInstance3D = guides[lane]
		if total!=fitted: wheel.mesh = guide_mesh(parts[lane],parts[7-lane])
		wheel.rotation.y = fmod(travel/R.GUIDE_RADIUS,TAU)
	fitted = total


# +Z straight runs east. Positive yaw rotates the trolley around the
# right sheave onto the -Z return, then around the driven sheave.
static func route(dist: float) -> Transform3D:
	var d := fposmod(dist-PI*R.R*.5,R.LAP)
	var angle := 0.
	var pos := Vector3.ZERO
	if d>=R.LAP*.5:
		d -= R.LAP*.5
		angle = PI
		pos = X*R.L
	pos += X*minf(d,R.L)*cos(angle)
	angle += maxf(0.,d-R.L)/R.R
	var basis := Basis(U,angle)
	return Transform3D(basis,pos+basis.z*R.R+U*2.)

static func site(i: int) -> Vector3:
	return X*(6.8+13.6*(i if i<4 else 7-i))+Z*(9.2 if i<4 else -9.2)

func pulley():
	if wheel_mesh: return wheel_mesh
	var m := M.new()
	m.disk(.64,0.,.78,INK,32,false)
	m.disk(.48,.43,.12,GOLD,32,false)
	m.disk(.29,.56,.15,LIT,20,false)
	m.ring(2.61,R.R-.082,0.,.43,TEAL,72)
	for f in [-1,1]:
		m.ring(2.73,R.R+.09,.25*f,.11,GOLD,72)
	for j in 16:
		m.bar(j*TAU/16.,.57,2.73,.22,0.,.31,GOLD)
		m.bar(j*TAU/16.,.78,2.25,.079,.17,.045,INK)
		m.bar(j*TAU/16.,2.88,3.22,.104,.32,.046,LIT if j%4==0 else INK)
	wheel_mesh = m.bake()
	return wheel_mesh

func build(map):
	var c = map.city
	last_distance = -1.
	parked = -1
	root = c.group(map.weir.root,map.weir.rows[7][0][1].position-Z*20.4)
	var frame = c.group(root,Vector3.ZERO)
	for j in 6:
		var p := Z*(5-j)*3.4
		feed.append(map.wheel(root,p,34,c.BRASS if j%2 else c.COPPER))
		c.drum(frame,p-U*.64,.37,1.09,GOLD)
		c.box(frame,p-U*1.28+Z*1.7,Vector3(1.48,.53,3.4),INK)
	for j in 2:
		var p := X*j*R.L
		var part = map.highlift.part(c,root,pulley())
		part.position = p+U*2.
		wheels.append(part)
		c.drum(frame,p+U*.93,.22,1.86,GOLD)
		c.drum(frame,p-U*2.95,2.77,3.42,INK,2.24,32)
		for k in 3: c.drum(frame,p-U*(4.73-k*.28),3.26-k*.16,.21,GOLD,-1,32)
		c.drum(frame,p-U*1.03,3.61,.43,TEAL,-1,40)
		c.drum(frame,p-U*.77,3.65,.12,Color("624135"),-1,40)
		if j: c.drum(frame,p-U*.35,.58,.76,GOLD)
	for j in 32:
		var p := X*(j+.5)*1.7
		c.box(frame,p-U*.97,Vector3(1.63,.24,6.46),Color("5a3e38") if j%2 else Color("68483b"))
		for f in [-1,1]:
			c.box(frame,p+Z*f*2.29-U*.78,Vector3(1.54,.13,.17),GOLD)
			c.drum(frame,p+Z*f*1.86-U*.79,.084,.15,IVORY,-1,8)
	for lane in 4:
		var p := X*(6.8+13.6*lane)
		var guide_wheel = map.highlift.part(c,root,guide_mesh(0,0))
		guide_wheel.position = p+U*1.90
		guides.append(guide_wheel)
		for f in [-1,1]:
			c.box(frame,p+Z*f*4.67-U*1.15,Vector3(4.9,.31,3.4),PAINT[lane])
			for k in 7:
				c.box(frame,p+Z*f*(3.15+k*.46)-U*.94,Vector3(4.32,.12,.29),Color("975b39"))
			for side in [-1,1]:
				c.box(frame,p+X*side*2.29+Z*f*4.67-U*.77,Vector3(.12,.16,3.4),GOLD)
		c.drum(frame,p-U*.67,1.52,.36,TEAL,-1,20)
		c.drum(frame,p-U*.43,1.33,.14,GOLD,-1,20)
		c.drum(frame,p-U*.29,1.13,.14,INK,-1,20)
		for k in 8:
			c.drum(frame,p+Z.rotated(U,k*PI/4)*.84-U*.15,.13,.23,LIT,-1,8)
	c.box(frame,X*27.2-U*1.48,Vector3(R.L,.75,2.*R.R),INK)
	for side in [-1,1]:
		c.box(frame,X*27.2-U*1.12+Z*side*R.R,Vector3(R.L,.14,.21),GOLD)
		for j in 16:
			var p: Vector3 = X*(1.7+j*3.4)+Z*side*R.R
			c.drum(frame,p+U*.15,.096,2.55,GOLD)
			c.drum(frame,p+U*1.37,.24,.16,TEAL)
		c.box(frame,X*27.2+U*1.51+Z*side*R.R,Vector3(R.L,.12,.4),GOLD)
	links = MultiMesh.new()
	links.transform_format = MultiMesh.TRANSFORM_3D
	links.use_colors = true
	var link := BoxMesh.new()
	link.size = Vector3(R.LAP/224.-.002,.32,.16)
	links.mesh = link
	links.instance_count = 224
	for j in 224: links.set_instance_color(j,LIT if j%8==0 else INK)
	var belt := MultiMeshInstance3D.new()
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	belt.material_override = finish
	belt.multimesh = links
	root.add_child(belt)
	car = c.group(root,Vector3.ZERO)
	var flat = c.group(car,Vector3.ZERO)
	c.drum(flat,U*.41,.29,.67,GOLD)
	c.box(flat,U*.85,Vector3(4.88,.35,2.16),INK)
	c.box(flat,U*1.06,Vector3(4.92,.13,2.2),TEAL)
	for j in 4:
		c.box(flat,U*1.126+X*(j-1.5)*1.19,Vector3(1.05,.018,1.67),INK)
	var nose := X*3.25
	c.box(flat,nose+U*.94,Vector3(1.64,.49,2.11),PAINT[0])
	c.box(flat,nose+U*1.21,Vector3(1.68,.13,2.17),GOLD)
	c.box(flat,nose+U*1.79-X*.23,Vector3(1.04,1.08,1.65),INK)
	for f in [-1,1]:
		c.box(flat,nose+U*1.82-X*.23+Z*f*.84,Vector3(.67,.67,.05),IVORY)
	c.box(flat,nose+U*2.39-X*.23,Vector3(1.26,.17,1.94),TEAL)
	c.box(flat,nose+U*2.51-X*.23,Vector3(1.29,.093,1.97),GOLD)
	c.drum(flat,nose+U*1.9+X*.54,.18,1.33,INK)
	c.drum(flat,nose+U*2.58+X*.54,.24,.18,GOLD)
	c.drum(flat,nose+U*2.69+X*.54,.16,.06,INK)
	for side in [-1,1]:
		c.box(flat,U*1.37+Z*side,Vector3(4.83,.55,.12),PAINT[0])
		c.box(flat,U*1.69+Z*side,Vector3(4.87,.12,.17),GOLD)
		for k in 4: c.box(flat,U*1.4+Z*side*1.08+X*(k-1.5)*1.2,Vector3(.32,.33,.08),LIT)
	map.Batch.bake_upright(flat,c.metal)
	for j in 4:
		var box = c.group(root,Vector3.ZERO)
		c.box(box,Vector3.ZERO,Vector3(1.05,1.27,1.55),INK)
		for f in [-1,1]:
			c.box(box,X*f*.36,Vector3(.097,1.32,1.6),GOLD)
		map.Batch.bake_upright(box,c.metal)
		var lid = c.box(box,U*.681,Vector3(.54,.12,1.21),GOLD)
		crates.append([box,lid])
	for i in 8:
		var p := site(i)
		var tone: Color = PAINT[i]
		c.box(frame,p-Z*signf(p.z)*4.6-U*1.43,Vector3(4.9,.61,9.2),INK)
		c.drum(frame,p-U*3.24,3.12,3.26,INK,3.92,12)
		c.drum(frame,p-U*1.52,4.24,.63,tone,-1,12)
		c.drum(frame,p-U*1.11,4.31,.21,GOLD,-1,12)
		c.drum(frame,p-U*.92,4.12,.19,Color("32546b"),-1,12)
		for lot in 3:
			var at := p+plot(i,lot)
			var r := 2.01 if lot==0 else 1.28
			c.drum(frame,at-U*.799,r,.065,GOLD,-1,16)
			c.drum(frame,at-U*.744,r-.14,.062,INK,-1,16)
			for k in 8:
				var a := k*PI/4.
				var rail = c.box(frame,at+Z.rotated(U,a)*r*.49-U*.69,Vector3(.11,.045,r*.72),TEAL)
				rail.rotation.y = a
			c.drum(frame,at-U*.683,.4,.075,tone,-1,12)
			c.drum(frame,at-U*.635,.21,.051,GOLD,-1,12)
		for j in 12:
			var q := p+Z.rotated(U,j*TAU/12)*3.91
			c.drum(frame,q-U*.52,.085,.69,GOLD)
			c.drum(frame,q-U*.11,.118,.21,LIT)
		buildings.append({"floors":[],"frame":c.group(root,Vector3.ZERO)})
	map.Batch.bake_upright(frame,c.metal)

# Each linked pair raises one permanent covered market. The first
# half of the work lays the deck, the second raises the colonnade.
func market(map,i: int):
	var c = map.city
	var p := (site(i)+site(i+1))*.5-U*1.02
	var deck = c.group(root,p)
	var hall = c.group(root,p)
	var paint: Color = PAINT[(i+2)%8]
	c.box(deck,-U*.37,Vector3(5.88,.7,2.83),INK)
	for k in 14:
		c.box(deck,X*(k-6.5)*.409,Vector3(.38,.1,2.69),Color("a15930"))
	for side in [-1,1]:
		c.box(deck,Z*side*1.4-U*.08,Vector3(5.71,.14,.12),GOLD)
		c.box(deck,Z*side*1.4-U*.59,Vector3(5.72,.15,.12),paint)
		for k in 6:
			var q: Vector3 = Z*side*1.19+X*(k-2.5)*.926
			c.drum(hall,q+U*.98,.092,1.96,IVORY,-1,8)
			c.drum(hall,q+U*.16,.18,.31,paint,-1,8)
			c.drum(hall,q+U*1.87,.166,.24,GOLD,-1,8)
			if k<5:
				c.box(hall,q+X*.463+U*.43,Vector3(.89,.15,.09),GOLD)
		c.box(hall,Z*side*1.22+U*2.,Vector3(5.38,.17,.24),GOLD)
		var roof_part = c.box(hall,Z*side*.68+U*2.46,Vector3(5.42,.21,1.58),paint)
		roof_part.rotation.x = .47*side
		for j in 7:
			var rib = c.box(hall,X*(j-3)*.87+Z*side*.68+U*2.57,Vector3(.063,.05,1.58),GOLD)
			rib.rotation.x = .47*side
	c.box(hall,U*2.91,Vector3(5.52,.15,.16),GOLD)
	for j in [-1,0,1]:
		var q: Vector3 = X*j*2.25+U*2.98
		c.drum(hall,q+U*.2,.16,.4,LIT,-1,8)
		c.drum(hall,q+U*.6,.26,.43,GOLD,.015,8)
	map.Batch.bake_upright(deck,c.metal)
	map.Batch.bake_upright(hall,c.metal)
	return [deck,hall]

func plots(i: int) -> Array:
	var main: int = [6,5,7,4,6,7,5,6][i]
	var left: int = [2,4,3,5,3,2,4,4][i]
	return [main,left,12-main-left]

func plot(i: int,j: int) -> Vector3:
	var sign_x := -1. if i%3==1 else 1.
	var offset := Vector3(-1.27,0.,0.) if j==0 else Vector3(1.84,0.,1.52 if j==1 else -1.52)
	return offset.rotated(U,.25*sin(4.*i))*sign_x

func roof(c,body,y: float,r: float,tone: Color,style: int,sides: int):
	var p := U*y
	c.drum(body,p+U*.073,r*1.085,.146,GOLD,-1,sides)
	var top := r*.81
	if style==0:
		for j in 5:
			var a := j*PI/10.
			var b := (j+1)*PI/10.
			var rise := r*(sin(b)-sin(a))
			c.drum(body,p+U*(.146+r*sin(a)+rise*.5),r*cos(a),rise,tone,r*cos(b),sides)
		top = r+.146
	elif style==1:
		c.drum(body,p+U*(.146+r*.65),r*1.05,r*1.30,tone,r*.17,sides)
		top = r*1.30+.146
	else:
		c.drum(body,p+U*(.146+r*.20),r*1.04,r*.4,tone,r*.68,sides)
		c.drum(body,p+U*(.146+r*.45),r*.72,r*.1,GOLD,-1,sides)
		c.drum(body,p+U*(.146+r*.64),r*.52,r*.28,LIT,-1,sides)
		c.drum(body,p+U*(.146+r*.97),r*.72,r*.38,tone,r*.15,sides)
		top = .146+r*1.16
	c.drum(body,p+U*top,.17,.21,GOLD,-1,10)
	c.drum(body,p+U*(top+.37),.105,.68,GOLD,.016,8)

func floor_piece(map,i: int,j: int,bake: bool):
	var c = map.city
	var body = c.group(buildings[i].frame,Vector3.ZERO)
	var lot := 0
	var floors := plots(i)
	var local := j
	while local>=floors[lot]:
		local -= floors[lot]
		lot += 1
	var tone: Color = PAINT[(i+lot*3)%8]
	var sides: int = [8,6,12,5,8,10,6,12][(i+lot)%8]
	var r := 1.91 if not lot else 1.19
	var h := 1.31+.15*((i+lot)%3)
	var wall := Color("234960") if local%3 else tone.darkened(.38)
	c.drum(body,U*(h*.5),r*.94,h,wall,-1,sides)
	c.drum(body,U*.115,r,.23,tone,-1,sides)
	c.drum(body,U*.255,r,.05,GOLD,-1,sides)
	c.drum(body,U*(h-.085),r,.17,INK,-1,sides)
	c.drum(body,U*(h-.035),r*1.015,.066,GOLD,-1,sides)
	for k in sides:
		var a := k*TAU/sides
		var edge := Z.rotated(U,a)*r*.94
		c.drum(body,edge+U*h*.54,.054,h*.76,IVORY,-1,6)
		var width := 2.*r*sin(PI/sides)*.57
		var beta := a+PI/sides
		var pos := edge.rotated(U,PI/sides)*cos(PI/sides)+U*(h*.54)
		var jamb = c.box(body,pos,Vector3(width+.14,h*.61,.11),INK)
		jamb.rotation.y = beta
		var lit := IVORY if (i+local+k)%3 else LIT
		var pane = c.box(body,pos+Z.rotated(U,beta)*.074,Vector3(width,h*.43,.042),lit)
		pane.rotation.y = beta
		var sash = c.box(body,pos+Z.rotated(U,beta)*.108,Vector3(.057,h*.46,.046),wall)
		sash.rotation.y = beta
	if local==floors[lot]-1: roof(c,body,h,r,tone,(i+lot)%3,sides)
	if bake: map.Batch.bake_upright(body,c.metal)
	body.position = site(i)+plot(i,lot)+U*(local*h-.663)
	return body

func sync(map,s):
	if not R.open(s):
		falls.sync(self,map,s)
		canopy.sync(self,map,s)
		score.sync(self,map,s)
		wire.sync(self,map,s)
		line.sync(self,map,s,0.)
		east.sync(self,map,s,0.)
		mosaic.sync(self,map,s)
		if root:
			root.queue_free()
			root = null
			feed.clear()
			wheels.clear()
			guides.clear()
			fitted = -1
			buildings.clear()
			crates.clear()
			markets.clear()
		return
	if not root: build(map)
	mosaic.sync(self,map,s)
	var angle: float = map.weir.rows[7][0][1].rotation.y
	for gear in feed:
		angle = map.city.mesh_phase(PI,angle,34,34)
		gear.rotation.y = fmod(angle,TAU)
	east.sync(self,map,s,angle)
	# 16 Weir meshes, six feed meshes and even Eastworks exit parity
	# return the same phase. Preserve full turns for compound pinions.
	line.sync(self,map,s,map.road.bays[55].phase if s.Line.open(s) else 0.)
	falls.sync(self,map,s)
	canopy.sync(self,map,s)
	score.sync(self,map,s)
	wire.sync(self,map,s)
	# The feed turns with the weir even when the car is parked.
	if not R.active(s) and parked==R.count(s) and fitted==R.fitted(s): return
	parked = -1 if R.active(s) else R.count(s)
	var dist := R.distance(s)
	var laps: int = s.fleet.rail.laps if s.fleet.has("rail") else 0
	sync_guides(s,laps*R.LAP+dist)
	for wheel in wheels: wheel.rotation.y = fmod((laps*R.LAP+dist)/R.R,TAU)
	car.transform = route(dist)
	if dist!=last_distance:
		last_distance = dist
		for j in 224: links.set_instance_transform(j,route(dist+j*R.LAP/224.))
	var w: Dictionary = s.fleet.get("rail",{})
	var loads: Array = w.get("car",[])
	var lift := smoothstep(0.,2.*R.LEAD,dist-R.delivery(loads[0])+2.*R.LEAD) if loads else 0.
	for i in 8:
		var b: Dictionary = buildings[i]
		var level: int = w.levels[i] if w else 0
		var amount := level+(lift*loads.count(i) if lift and i==loads[0] else 0.)
		if amount==b.get("amount",-1.): continue
		b.amount = amount
		while b.floors.size()<ceili(amount):
			b.floors.append(floor_piece(map,i,b.floors.size(),amount<12.))
		for j in b.floors.size():
			var piece = b.floors[j]
			piece.scale.y = clampf(amount-j,.001,1.)
		if amount==12.:
			map.Batch.bake_upright(b.frame,map.city.metal)
			b.floors.clear()
	for i in [0,1,2,4,5,6]:
		var progress := minf(buildings[i].amount,buildings[i+1].amount)
		if progress<=0.: continue
		if not markets.has(i): markets[i] = market(map,i)
		var pair: Array = markets[i]
		var span := clampf(progress/6.,.001,1.)
		pair[0].scale.x = span
		pair[0].position.x = (site(i).x+site(i+1).x)*.5-2.94*(1.-span)
		pair[1].visible = progress>6.
		pair[1].scale.y = maxf(.001,(progress-6.)/6.)
	for j in 4:
		var slot: int = (j+w.get("loaded",0)-loads.size())%4
		var box = crates[slot][0]
		box.visible = j<loads.size()
		if not box.visible: continue
		var i: int = loads[j]
		var u := lift if i==loads[0] else 0.
		var p := car.transform*Vector3((slot-1.5)*1.19,1.80,0.)
		box.position = p.lerp(site(i)-Z*signf(site(i).z)*3.64+U*2.2+X*(j-.5)*1.3*signf(site(i).z),u)+U*4.1*sin(PI*u)
		box.rotation.y = car.rotation.y
		box.scale = Vector3.ONE*maxf(.001,1.-u)
		var good := R.material(i,w.levels[i]+j-loads.find(i))
		crates[slot][1].material_override = map.city.finish_for(GOODS[good])

func tray(k: int) -> Rect2:
	return Rect2(218+173*k,107,158,51)

const CHANGE := Rect2(747,107,167,51)
const UNDO := Rect2(929,107,130,51)

func tag(g,i: int) -> Vector2:
	return g.screen_point(root.to_global(site(i)+Z*(1.45 if i<4 else -1.45)+U*1.55))

func hub(g,k: int) -> Vector2:
	return g.screen_point(wheels[k].global_position+U*.6)

func stop(g,p: Vector2) -> int:
	for i in 8:
		if Rect2(tag(g,i)-Vector2(80,32),Vector2(160,64)).has_point(p): return i
	return -1

func press(g,p: Vector2) -> bool:
	if not inside: return false
	note = ""
	held = -1
	if close==-13: return line.press(self,g,p)
	if close==-10 and g.state.Duet.open(g.state): return wire.press(self,g,p)
	if close<=-11: return duet.press(self,g,p)
	if close==-9 and g.state.Duet.open(g.state) and duet.ENTRY.has_point(p):
		held = 65
		return true
	if close<=-9: return score.press(self,g,p)
	if close==-7 and g.state.Score.open(g.state) and score.ENTRY.has_point(p):
		held = 57
		return true
	if close<=-7: return canopy.press(self,g,p)
	if close==-5 and g.state.Canopy.open(g.state) and canopy.ENTRY.has_point(p):
		held = 46
		return true
	if close<=-5: return falls.press(self,g,p)
	if close==-3 and g.state.Falls.open(g.state) and falls.ENTRY.has_point(p):
		held = 36
		return true
	if close<=-3: return east.press(self,g,p)
	if close==-1 and g.state.East.open(g.state) and east.ENTRY.has_point(p):
		held = 23
		return true
	if close>=0:
		held = 7
		return true
	if g.state.Mosaic.ready(g.state): return mosaic.press(self,g,p)
	if R.count(g.state)==R.SIZE:
		if not R.active(g.state) and mosaic.VIEW.has_point(p):
			held = 11
			return true
		held = 6 if stop(g,p)>=0 else 8
		return true
	for k in 3:
		if tray(k).has_point(p): held = k
	if hub(g,0).distance_to(p)<54: held = 3
	if CHANGE.has_point(p): held = 4
	if UNDO.has_point(p): held = 5
	if stop(g,p)>=0: held = 6
	return true

func release(g,p: Vector2):
	var k := held
	held = -1
	if k==91: return line.release(self,g,p)
	if k>=80: return wire.release(self,g,k,p)
	if k>=60: return duet.release(self,g,k,p)
	if k>=49: return score.release(self,g,k,p)
	if k>=40: return canopy.release(self,g,k,p)
	if k>=29: return falls.release(self,g,k,p)
	if k>=20: return east.release(self,g,k,p)
	if k>=10: return mosaic.release(self,g,k,p)
	var s = g.state
	var i := stop(g,p)
	if k==8:
		for j in 8:
			if g.screen_point(root.to_global(site(j)+U*3.9)).distance_to(p)<84:
				g.north.view_rail(g,j)
				return
		return
	if k==7:
		g.north.view_rail(g)
		return
	if k==6:
		var source := stop(g,g.north.start)
		if R.available(s,source) and guide(g,R.lane(source)).distance_to(p)<43.:
			if R.fit(s,source,R.lane(source)):
				g.play_sound(g.SEAT,-9.,p.x)
				g.save()
			return
		if i>=0 and i==source: g.north.view_rail(g,i)
		elif i>=0 and source>=0:
			if R.book(s,source,i):
				g.play_sound(g.SEAT,-8.,p.x)
				g.save()
			elif R.section(s,source,i): note = "Need %dM brass for that row"%(195*(1+absi(i-source)))
			else: note = "Choose connected stops on one row with room in the car"
		return
	if k==5:
		if not UNDO.has_point(p) or not R.undo(s): return
	elif k==4:
		if not CHANGE.has_point(p): return
		if not R.change(s):
			note = "Deliver four floors to unlock chassis choices" if R.count(s)<4 else "Disarm to change chassis" if s.fleet.rail.armed else "Undo the last order first"
			return
	elif k==3:
		if hub(g,1).distance_to(p)>58: return
		if not R.dispatch(s):
			note = "Load a delivery first"
			if R.manifest(s): note = "Next trip already armed" if s.fleet.rail.armed else "Automatic dispatch unlocks at 24 floors" if R.active(s) else "Finish the current job first"
			return
	elif k>=0:
		if i<0: return
		if not R.pack(s,i,k):
			note = "Match the requested material"
			if not R.can_pack(s,i): note = "Choose another district or send this car"
			if s.brass<R.PRICE: note = "Need 195M brass per load"
			if s.fleet.has("rail") and s.fleet.rail.armed: note = "Disarm to edit the next load"
			return
	else: return
	g.play_sound(g.SEAT,-8.)
	g.save()

func tick(g):
	mosaic.listen(self,g)
	line.tick(self,g)
	duet.tick(self,g)
	wire.tick(self,g)
	score.tick(self,g)
	canopy.tick(self,g)
	falls.tick(self,g)
	east.tick(self,g)
	var s = g.state
	if not inside:
		heard = -1
		return
	var progress: int = R.count(s)+s.Mosaic.count(s)
	if heard>=0 and progress>heard: g.play_sound(g.LATCH,-8.)
	heard = progress

func overlay(h) -> Array:
	var g = h.game
	var s = g.state
	if close==-13: return line.overlay(self,h)
	if close==-10 and s.Duet.open(s): return wire.overlay(self,h)
	if close<=-11: return duet.overlay(self,h)
	if close==-9 and s.Duet.open(s):
		h.panel(492,621,304,55,h.INK,GOLD,13)
		h.label(492,656,"Duets   [ . ]",18,GOLD,true,304)
	if close<=-9: return score.overlay(self,h)
	if close==-7 and s.Score.open(s):
		h.panel(465,632,350,48,h.INK,GOLD,12)
		h.label(465,663,"Rain Choir   [3]",18,GOLD,true,350)
	if close<=-7: return canopy.overlay(self,h)
	if close==-5 and s.Canopy.open(s):
		h.panel(468,610,344,54,h.INK,GOLD,12)
		h.label(468,644,"Hanging Gardens   [4]",18,GOLD,true,344)
	if close<=-5: return falls.overlay(self,h)
	if close==-3 and s.Falls.open(s):
		h.panel(483,605,314,56,h.INK,GOLD,13)
		h.label(483,641,"Twinfalls   [Enter]",18,GOLD,true,314)
	if close<=-3: return east.overlay(self,h)
	if close==-1 and s.East.open(s):
		h.panel(920,625,200,49,h.INK,GOLD,12)
		h.label(920,656,"Eastworks   [G]",17,GOLD,true,200)
	if s.Mosaic.ready(s): return mosaic.overlay(self,h)
	var n := R.count(s)
	var w: Dictionary = s.fleet.get("rail",{})
	var title := "Sunline   •   %d / 96 floors   •   +%d trade"%[n,R.reward(s)]
	if close>=0:
		return [title,"%s   •   Tap anywhere or press V to return"%R.STOPS[close]]
	if n==R.SIZE and not R.active(s):
		var waiting := draw_guides(h)
		h.panel(218,625,148,49,h.INK,GOLD,12)
		h.label(218,656,"Sunburst   [V]",16,GOLD,true,148)
		return [title,"Fit the last bearings or press V to have Sunburst finish them" if waiting else "Eight stations restored   •   V to open Sunburst   •   Tap a station to inspect"]
	var active := R.active(s)
	var armed: bool = w and w.armed
	var plan := R.manifest(s)
	var cap := R.capacity(s)
	var point: Vector2 = g.north.pointer
	var help := "Drag materials to matching stations   •   195M brass per floor"
	if n==R.SIZE:
		help = "Last car returning   •   Sunburst opens when it docks"
	else:
		for k in 3:
			var p := tray(k).position
			h.panel(p.x,p.y,158,51,h.INK,GOODS[k] if k==held else h.EDGE,13)
			h.draw_rect(Rect2(p.x+16,p.y+15,21,21),GOODS[k])
			h.label(p.x+47,p.y+33,R.GOODS[k],18,h.WHITE,true)
		h.panel(747,107,167,51,h.INK,h.EDGE,13)
		h.label(747,140,["Starter   •   2","Light   •   3","Heavy   •   4"][cap-2],18,h.GOLD if n>=4 else h.FAINT,true,167)
		h.panel(929,107,130,51,h.INK,h.EDGE,13)
		h.label(929,140,"Disarm" if armed else "Undo",18,h.WHITE if plan else h.FAINT,false,130)
		if plan and not armed and (not active or n>=24):
			help = "Pull the left pulley to the right to "+("arm the next trip" if active else "dispatch")
			h.ring(hub(g,0),53,h.GOLD)
			h.ring(hub(g,1),53,h.MINT)
		if active and not armed and plan.size()<cap: help = "Load the next trip while the car travels"
		if armed: help = "Next trip armed   •   Disarm to change your order"
		if held>=0 and held<=3:
			var src := hub(g,0) if held==3 else tray(held).get_center()
			var drop := stop(g,point)
			var end := point
			if held<3 and drop>=0: end = tag(g,drop)-Vector2(0,34)
			if src.distance_to(end)>5.: g.north.arrow(h,src,end)
	var origin := stop(g,g.north.start) if held==6 else -1
	var dest := stop(g,point)
	var batch := R.section(s,origin,dest)
	if held in range(3) and dest>=0 and R.can_pack(s,dest) and not armed:
		if R.material(dest,R.next_level(s,dest))==held: batch = [dest]
		else: help = "%s needs %s"%[R.STOPS[dest],R.GOODS[R.material(dest,R.next_level(s,dest))]]
	var linked := false
	for i in [0,1,2,4,5,6]:
		if not R.connected(s,i): continue
		var live := not armed and R.section(s,i,i+1).size()==2
		linked = linked or live
		var ink: Color = GOLD if i in batch and i+1 in batch else h.MINT if live else h.EDGE
		var a := tag(g,i)
		var b := tag(g,i+1)
		var mid := a.lerp(b,.5)
		h.draw_line(a,b,h.INK,10,true)
		h.draw_line(a,b,ink,3,true)
		h.draw_circle(mid,11,h.INK)
		h.cog(mid,9,ink)
	for i in 8:
		var pos := tag(g,i)
		var level: int = w.levels[i] if w else 0
		var next := R.next_level(s,i)
		var good := R.material(i,next)
		var hot := R.can_pack(s,i) and not armed
		var tint: Color = GOODS[good] if hot else h.MINT if level==12 else h.FAINT
		h.panel(pos.x-78,pos.y-26,156,52,h.PANEL if i in batch else h.INK,GOLD if i in batch else tint if held<0 or held==good else h.EDGE,14)
		h.label(pos.x-78,pos.y-4,"%s   %d/12"%[R.STOPS[i],level],16,h.WHITE,true,156)
		var caption: String = R.GOODS[good] if hot else "Restored" if level==12 else "Full car"
		if hot and next>level: caption = "+ "+caption
		if not hot and next>level:
			var aboard: bool = i in w.car
			caption = "Aboard + next" if aboard and i in plan else "Aboard" if aboard else "Queued"
		if i in batch: caption = R.GOODS[good]+"   +1"
		h.label(pos.x-78,pos.y+17,caption,15,tint,false,156)
	var spares := draw_guides(h)
	if held==6 and R.available(s,stop(g,g.north.start)):
		var saved := 100.*R.SAVING*R.fitted(s)
		help = "Chassis drag   %.1f%% → %.1f%%   •   Release on the teal roller"%[100.-saved,100.-saved-100.*R.SAVING]
	elif held<0 and spares and (armed or (active and n<24 and plan.size()==cap) or not plan):
		help = "Drag a gold station gear to its teal roller   •   %d / 48 bearings"%R.fitted(s)
	var cargo := PackedStringArray()
	var car_plan := plan+batch
	for i in car_plan: cargo.append(R.STOPS[i])
	var order := "  ·  ".join(cargo) if cargo else "Empty"
	var status := "%d / %d    %s"%[car_plan.size(),cap,order]
	if active:
		var u := R.distance(s)/R.LAP
		status = "Trip %d    %d%%    •    Next    "%[w.laps+1,100.*u]+status
		h.draw_rect(Rect2(213,612,854,6),h.EDGE)
		h.draw_rect(Rect2(213,612,854*u,6),h.MINT)
	var forecast := not car_plan.is_empty() and (not active or not batch.is_empty() or held==3)
	var load := R.load_for(s,car_plan,cap==4,true) if forecast else R.load_at(s)
	var rpm: float = s.Rain.forecast(s,load-R.load_at(s)).z if forecast else s.Honey.rpm(s) if active else 0.
	h.panel(213,626,854,49,h.INK,h.EDGE,14)
	h.label(231,657,status,17,h.GOLD if batch else h.WHITE,true)
	var reading := "%.1f N·m   •   %.1f m/s"%[load,rpm*R.R*TAU*s.Rime.ratio(s)/60.]
	if forecast: reading = "Steady   •   "+reading
	elif not active: reading = "195M per load   •   F1 help"
	else: reading = "Now   •   "+reading
	h.label(775,657,reading,16,h.MINT)
	if held<0 and not active and not plan and not spares and n>=4 and n<R.SIZE:
		help = "Tap the chassis to switch   •   Light earns more per load   •   Heavy carries four"
	if held<0 and n<R.SIZE and linked and not plan and not spares:
		help = "Drag along a teal link to book a row   •   195M per stop"
	if batch:
		var trade := R.earnings(s,car_plan,cap==4)
		var cost := 195*batch.size()
		help = "Book %d for %dM   •   Car earns +%d trade"%[batch.size(),cost,trade]
		var markets_paid := trade-car_plan.size()*(8 if cap==4 else 12)
		if markets_paid: help = "Book for %dM   •   +%d trade including +%d for markets"%[cost,trade,markets_paid]
		if s.brass<batch.size()*R.PRICE: help = "Need %dM brass   •   Release outside the row to cancel"%cost
	elif origin>=0 and dest>=0 and origin!=dest:
		help = "Choose a shorter row" if absi(origin-dest)+1>cap-plan.size() else "Each stop needs a bearing and a free slot"
	elif not armed and CHANGE.has_point(point) and n>=4 and n<R.SIZE and held<0:
		help = "Light   3 × 12 trade   •   Heavy   4 × 8 trade   •   Tap to switch" if plan.size()<=3 else "Undo one load to switch to Light"
	elif held==3 and plan and not armed and (not active or n>=24):
		help = "Release on right pulley   •   %d floors   •   +%d trade"%[plan.size(),R.earnings(s,plan,cap==4)]
	if active and s.Honey.rpm(s)<.01: help = "Stalled   •   Select Reduction"
	return [title,note if note else help]

func draw_guides(h) -> bool:
	var g = h.game
	var any := false
	var source := stop(g,g.north.start) if held==6 else -1
	for i in 8:
		if not R.available(g.state,i): continue
		any = true
		var pos := tag(g,i)
		var src := pos+Vector2(-57,0)
		var dest := guide(g,R.lane(i))
		h.draw_circle(src,15,h.INK)
		h.cog(src,13,h.GOLD)
		if source<0 or source==i: h.ring(dest,27,h.MINT)
		if source==i and stop(g,g.north.pointer)<0:
			var p: Vector2 = g.north.pointer
			if p.distance_to(dest)<43.:
				p = dest
				h.ring(dest,34,h.GOLD)
			h.draw_line(src,p,h.GOLD,3.,true)
			h.draw_circle(p,20,h.INK)
			h.cog(p,16,h.GOLD)
	return any
