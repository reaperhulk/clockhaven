extends RefCounted
const SPILL = preload("res://audio/spill.wav")
const B = preload("res://ballast.gd")
const M = preload("res://metalwork.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const DARK := Color("122843")
const JADE := Color("087472")
const GOLD := Color("ecaa48")
const LAMP := Color("ffec9a")
const BLUE := Color("52ede4")
const RED := Color("c84931")
# A 40T pump pinion upstream reaches 2.10 units from its shaft.
const RAIL := .94
const HALF_FOOT := .105
const SILL := .735
const LINK := Rect2(812,500,396,58)
var inside := false
var wide := false
var focus := -1
var held := -1
var stage := -1
var heard := -1
var root: Node3D
var bays := []
var feeds := []
var screws := {}
var cages := []
var loads := {}
var cargo: MeshInstance3D
var waiting := []
var floors := []
var batches := []
var cistern: Node3D
var column: MeshInstance3D
var water: MeshInstance3D
var stream: MeshInstance3D
var trip := -1
const SPOUT := Vector3(1.6,0.,1.12)

func center(map,n: int) -> Vector3:
	return map.rain.anchor(map,n/6)+X*(33.6+6.4*(n%6))

static func height(n: int) -> float:
	return B.LEAD*B.travel(n,5)

# Each hand is cast into the lead screw. Sixteen fixed divisions show
# the spacing of the ballast ports and one quarter turn spans four.
const DIAL := 1.06
const TIP := .627
const BEZEL := .68

func crown(c,fixed,local: Vector3,high: float):
	var m := M.new(true)
	# Spin a single hollow case. Only the top faces of the inlaid
	# divisions are exposed, so each mark costs two triangles.
	m.shell([[.71,.186,DARK],[.78,.29,GOLD],[.7,.39,DARK],[.65,.80,JADE],
		[.8,.92,GOLD],[.79,1.045,DARK],[.76,1.076,GOLD],[BEZEL,1.076,GOLD],
		[.665,1.026,JADE],[.122,1.026,DARK]],24)
	for k in 16:
		var big := k%4==0
		var a := k*TAU/16.
		var offset := m.radial(a+PI/2,.035 if big else .0215)
		var inner := m.radial(a,.435 if big else .54)+U*1.035
		var outer := m.radial(a,.652)+U*1.035
		m.quad(inner-offset,inner+offset,outer+offset,outer-offset,LAMP if big else GOLD)
	m.attach(fixed,c.metal).position = local+U*high

func screw(n: int) -> Mesh:
	if screws.has(n/6): return screws[n/6]
	var m := M.new()
	var length := height(n)+1.66
	m.disk(.21,.25+length*.5,length,DARK,18,false)
	m.disk(.42,.33,.25,GOLD,24,false)
	m.disk(.34,.516,.126,JADE,24,false)
	for k in 8: m.bar(k*TAU/8,.212,.31,.06,.59,.03,LAMP if not k else GOLD)
	# A fixed nut sees y = lead*(azimuth - shaft angle)/TAU.
	var steps := floori((length-.44)/B.LEAD*20)
	for k in steps:
		var a := m.radial(k*TAU/20.,1.)
		var b := m.radial((k+1)*TAU/20.,1.)
		var lo := U*(.664+B.LEAD*k/20.)
		var hi := lo+U*B.LEAD/20.
		var lip := U*.079
		m.quad(lo+a*.3,lo+a*.3+lip,hi+b*.3+lip,hi+b*.3,GOLD)
		m.quad(lo+a*.205+lip,hi+b*.205+lip,hi+b*.3+lip,lo+a*.3+lip,LAMP)
		m.quad(lo+a*.3,hi+b*.3,hi+b*.205,lo+a*.205,RED)
	var face := height(n)+2.03+DIAL
	m.disk(.101,face-.54,1.3,JADE,12,true)
	m.disk(.179,face+.08,.12,GOLD,16,true)
	m.bar(0.,.15,TIP,.116,face+.055,.056,LAMP)
	m.bar(PI,.15,.32,.095,face+.055,.056,GOLD)
	m.disk(.123,face+.164,.058,BLUE,12,true)
	screws[n/6] = m.bake()
	return screws[n/6]

func cage(side: int) -> Mesh:
	if cages.size()>side: return cages[side]
	var m := M.new()
	var tint := JADE if side==0 else RED
	m.ring(.312,.58,0.,.45,tint,24)
	for flip in [-1,1]:
		m.ring(.31,.64,.251*flip,.075,GOLD,24)
		m.bar(flip*PI/2,.49,RAIL-.115,.22,0.,.18,GOLD)
		var first := m.vertices.size()
		m.ring(.094,.19,0.,.47,tint,16)
		for i in range(first,m.vertices.size()): m.vertices[i] += X*(RAIL*flip)
	# Front load tray and its engraved lid.
	m.bar(0.,.46,1.52,.96,-.16,.117,GOLD)
	m.bar(0.,.56,1.434,.85,.04,.29,DARK)
	for j in 3:
		m.bar(0.,.564+.3*j,.835+.3*j,.76,.224,.12,BLUE if side==0 else LAMP)
	if side:
		# Brass lips and rails keep the water inside the descending pan.
		for z in [.75,1.44]:
			m.bar(0.,z,z+.05,.87,.405,.35,GOLD)
		for sign in [-1,1]:
			var first := m.vertices.size()
			m.bar(0.,.8,1.44,.046,.405,.35,GOLD)
			for i in range(first,m.vertices.size()): m.vertices[i] += X*(sign*.411)
	cages.append(m.bake())
	return cages[side]

# One carrier is in motion at a time. The counterweights clip onto the
# front lip, outside the pan so they can travel with a full water charge.
func counterweight(k: int) -> Mesh:
	if loads.has(k): return loads[k]
	var m := M.new()
	m.bar(0.,1.52,1.92,1.14,-.16,.105,DARK)
	m.bar(0.,1.52,1.93,1.16,-.095,.025,GOLD)
	for i in k:
		var start := m.vertices.size()
		var w := .225
		m.bar(0.,1.55,1.89,w,-.005,.155,RED)
		m.bar(0.,1.55,1.89,w,.0925,.04,GOLD)
		m.bar(0.,1.55,1.89,w,.19,.155,RED)
		m.bar(0.,1.58,1.86,w-.05,.28,.025,LAMP)
		for j in range(start,m.vertices.size()):
			m.vertices[j] += X*((i-.5*(k-1))*.274)
	loads[k] = m.bake()
	return loads[k]

# A rack stands between the moving pans. Its posts straddle the
# gap between the lift gears and the takeoff into Crossdrive.
const DOCK := 1.60
const DECK := .68
const SLOT := 1.20
const POST := .72
const WIDTH := .09

func shelf(i: int) -> float:
	return DECK+(3-i)*SLOT

func rack(c,fixed):
	var base := -.404
	var top := shelf(0)+.12
	for side in [-1,1]:
		c.box(fixed,Vector3(side*POST,(base+top)*.5,DOCK),Vector3(WIDTH,top-base,WIDTH),GOLD)
		c.drum(fixed,Vector3(side*POST,top+.055,DOCK),.084,.11,LAMP,.042,8)
	for i in 4:
		c.box(fixed,Vector3(0.,shelf(i)-.067,DOCK),Vector3(2*POST-WIDTH,.134,.52),JADE)
		c.box(fixed,Vector3(0.,shelf(i)-.042,DOCK+.28),Vector3(2*POST-WIDTH,.084,.04),GOLD)

func sync_waiting(map,s):
	var queue: Array = s.fleet.ballast.queue
	var n := B.bay(s)
	for i in maxi(waiting.size(),queue.size()-1):
		var k: int = queue[i+1] if i+1<queue.size() else -1
		if i==waiting.size(): waiting.append(part(map.city,root,counterweight(k)))
		var item: MeshInstance3D = waiting[i]
		item.visible = k>=0
		if k<0: continue
		item.mesh = counterweight(k)
		item.position = center(map,n)+Vector3(0.,shelf(i)+.2125,DOCK-1.725)

func sync_cargo(map,s):
	var k: int = s.fleet.ballast.queue[0] if B.active(s) else 0
	if not k:
		if cargo: cargo.visible = false
		return
	if not cargo: cargo = part(map.city,root,counterweight(k))
	cargo.visible = true
	if cargo.mesh!=loads.get(k): cargo.mesh = counterweight(k)
	cargo.position = bays[B.bay(s)].trays[1].position

func part(c,parent,mesh):
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = c.metal
	parent.add_child(node)
	return node

# Each storey is a single reusable casting. Its front edge is behind
# the guide rods, leaving a clear corridor for both moving trays.
func storey(map,k: int) -> Mesh:
	if floors.size()>k: return floors[k][0]
	var c = map.city
	var node = c.group(root,Vector3.ZERO)
	var color: Color = [JADE,RED,DARK,JADE,RED][k]
	c.box(node,U*.48,Vector3(5.71,.94,.7),color)
	c.box(node,U*.935,Vector3(5.96,.122,.89),GOLD)
	c.box(node,U*.83,Vector3(5.85,.07,.77),DARK)
	for j in 10:
		var x := X*(j-4.5)*.555
		c.box(node,x+U*.45+Z*.366,Vector3(.346,.55,.068),DARK)
		c.box(node,x+U*.46+Z*.408,Vector3(.232,.389,.039),LAMP if j%3 else BLUE)
		c.box(node,x+U*.446+Z*.44,Vector3(.26,.055,.038),GOLD)
		c.box(node,x+U*.167+Z*.42,Vector3(.414,.054,.132),GOLD)
	map.Batch.bake_upright(node,c.metal)
	var mesh = node.get_child(0).mesh
	floors.append([mesh,node.get_child(0).material_override])
	node.free()
	return mesh

# Ore trestles run between neighbouring tower foundations. Keep the
# walkways below the rotating teeth and vary the crossing positions.
func trestle(map,a: Vector3,n: int):
	var c = map.city
	var delta := center(map,n-6)-a
	var length := delta.z-4.22
	var mid := a+Z*(delta.z*.5)-U*.595
	var node = c.group(root,mid)
	c.box(node,Vector3.ZERO,Vector3(1.91,.32,length),DARK)
	for j in 14:
		c.box(node,U*.197+Z*((j-6.5)*length/14.),Vector3(1.79,.097,length/14.-.024),GOLD if j%3==1 else RED)
	for side in [-1,1]:
		var rail: Vector3 = X*(side*.88)
		c.box(node,rail+U*.386,Vector3(.13,.104,length),GOLD)
		c.box(node,rail-U*.356,Vector3(.176,.43,length),JADE)
		for i in 7:
			var post: Vector3 = rail+Z*((i-3)*length/7.)
			c.drum(node,post+U*.235,.061,.34,LAMP,-1,8)
			c.drum(node,post-U*.796,.11,.51,GOLD,.182,8)
	map.Batch.bake_upright(node,c.metal)

# The tank sits between the two roof caps. A short brass elbow
# carries the stream out beyond the rotating screw and its guide rods.
func header(c,fixed,high: float):
	var base := U*high
	c.drum(fixed,base+U*.26,.658,.15,DARK)
	c.drum(fixed,base+U*.35,.696,.06,GOLD)
	c.drum(fixed,base+U*.405,.61,.053,JADE)
	for j in 8:
		var foot := base+Z.rotated(U,j*PI/4)*.61
		c.drum(fixed,foot+U*.85,.042,.93,GOLD,-1,8)
		c.drum(fixed,foot+U*1.34,.062,.089,LAMP,-1,8)
	var rings := M.new()
	for y in [.86,1.27]:
		rings.ring(.552,.66,high+y,.063,GOLD,24)
	rings.attach(fixed,c.metal)
	c.box(fixed,base+U*.36+Z*.83,Vector3(.18,.18,.74),JADE)
	c.box(fixed,base+U*.36+Z*1.12+X*.80,Vector3(1.64,.18,.18),GOLD)
	for x in [0.,.42,1.18,1.6]:
		c.drum(fixed,base+U*.36+Z*1.12+X*x,.154,.24,JADE,-1,12)
	c.drum(fixed,base+U*.20+SPOUT,.174,.132,GOLD,-1,12)

func sync_water(map,s):
	var n := B.bay(s)
	if B.count(s)==180 or not B.capacity(s,n):
		if cistern: cistern.visible = false
		return
	if not cistern:
		var c = map.city
		cistern = c.group(root,Vector3.ZERO)
		column = c.drum(cistern,Vector3.ZERO,.536,1.,BLUE,-1,24)
		var jet := M.new()
		jet.shell([[.145,-.5,BLUE],[.069,-.48,LAMP],[.058,-.42,BLUE],[.077,.16,BLUE],[.093,.5,Color("a1fff4")]],12)
		stream = jet.attach(cistern,c.metal)
		water = c.box(cistern,Vector3.ZERO,Vector3(.75,1.,.61),BLUE)
	cistern.visible = true
	cistern.position = center(map,n)
	var high := height(n)+2.03
	var fraction := B.fraction(s)
	var amount := float(B.reserves(s))
	if s.fleet.ballast.has("water"): amount += 1.-fraction
	column.visible = amount>.001
	column.scale.y = maxf(.001,.798*amount/maxi(2,B.capacity(s,n)))
	column.position.y = high+.432+column.scale.y*.5
	var base: float = bays[n].trays[1].position.y-cistern.position.y+.284
	water.visible = fraction>.001
	water.scale.y = maxf(.001,.28*fraction)
	water.position = SPOUT+U*(base+water.scale.y*.5)
	var surface := base+water.scale.y
	stream.visible = fraction>0. and fraction<1.
	stream.scale.y = high+.134-surface
	stream.position = SPOUT+U*(surface+stream.scale.y*.5)

func valve(g) -> Vector2:
	return g.screen_point(cistern.global_position+U*(height(B.bay(g.state))+2.94))

func build(map,n: int,s):
	var c = map.city
	var a := center(map,n)
	var fixed = c.group(root,a)
	if n>=6 and (n+n/6)%2==0: trestle(map,a,n)
	var high := height(n)+2.03
	if B.capacity(s,n): header(c,fixed,high)
	var levels := []
	for j in 5:
		var level = part(c,root,storey(map,j))
		level.material_override = floors[j][1]
		level.position = a+U*(SILL+.19+B.LEAD*B.travel(n,j))-Z*1.49
		levels.append(level)
	c.box(fixed,U*(SILL+.078)-Z*1.49,Vector3(6.1,.156,1.19),DARK)
	c.box(fixed,U*(SILL+.164)-Z*1.49,Vector3(6.21,.059,1.24),GOLD)
	for f in [-1,1]:
		var base: Vector3 = X*2.992*f-Z*1.49
		c.box(fixed,base+U*(high+SILL)*.5,Vector3(.14,high-SILL,.6),JADE)
		c.box(fixed,base+U*(high+SILL)*.5+Z*.309,Vector3(.064,high-SILL,.048),GOLD)
		c.box(fixed,base+U*high+Z*.62,Vector3(.263,.168,1.93),GOLD)
	c.box(fixed,-Z*1.49+U*high,Vector3(6.2,.235,.94),JADE)
	var gears := []
	var shafts := []
	var trays := []
	c.box(fixed,-U*.72,Vector3(6.4,.71,4.22),DARK)
	c.box(fixed,-U*.451,Vector3(6.4,.094,4.28),GOLD)
	if n>0: rack(c,fixed)
	c.drum(fixed,-U*1.62,1.49,1.12,JADE,2.39,8)
	c.drum(fixed,-U*2.26,1.53,.19,GOLD,-1,8)
	c.box(fixed,U*high,Vector3(6.18,.26,1.09),JADE)
	c.box(fixed,U*(high+.149),Vector3(6.28,.073,1.21),GOLD)
	for side in 2:
		var local := X*(side*3.2-1.6)
		var p := a+local
		gears.append(map.wheel(root,p,32,c.COPPER if not side else c.BRASS))
		shafts.append(part(c,root,screw(n)))
		shafts.back().position = p
		trays.append(part(c,root,cage(side)))
		c.drum(fixed,local-U*.086,.185,.69,GOLD)
		crown(c,fixed,local,high)
		for f in [-1,1]:
			var rail: Vector3 = local+X*(RAIL*f)
			c.drum(fixed,rail+U*((high+.399)*.5),.082,high-.399,GOLD,-1,10)
			c.box(fixed,rail+U*.434-Z*.96,Vector3(2*HALF_FOOT,.17,2.12),JADE)
			c.box(fixed,rail+U*.628-Z*1.49,Vector3(.19,.242,.22),GOLD)
			c.box(fixed,rail-U*.095-Z*1.924,Vector3(.21,1.04,.21),GOLD)
	map.Batch.bake_upright(fixed,c.metal)
	feeds.append(0.)
	bays.append({"levels":levels,"gears":gears,"shafts":shafts,"trays":trays,"angle":-1.})

func ungroup():
	for batch in batches:
		batch.enable(false)
		batch.free()
	batches.clear()

func sync(map,s):
	if not B.open(s):
		if root:
			ungroup()
			root.queue_free()
			root = null
			cistern = null
			cargo = null
			waiting.clear()
			bays.clear()
			feeds.clear()
		return
	B.init(s)
	if not root: root = map.city.group(map,Vector3.ZERO)
	root.position = map.rain.root.position
	var need := mini(36,6*(1+B.bay(s)/6))
	if bays.size()<need: ungroup()
	while bays.size()<need: build(map,bays.size(),s)
	for row in need/6:
		var phase: float = map.rain.outputs[row]
		for i in 6:
			var n := row*6+i
			var unit: Dictionary = bays[n]
			for gear in unit.gears:
				phase = map.city.mesh_phase(PI/2,phase,32,32)
				gear.rotation.y = fmod(phase,TAU)
			feeds[n] = phase
			if unit.angle>=0 and n!=B.bay(s) and unit.angle==TAU*B.travel(n,5): continue
			var angle := B.position(s,n)
			if unit.angle==angle: continue
			unit.angle = angle
			for j in 5:
				var length := clampf(angle/TAU-B.travel(n,j),0.,B.turns(n,j))*B.LEAD
				var level = unit.levels[j]
				level.visible = length>.001
				level.scale.y = maxf(.001,length)
			for side in 2:
				unit.shafts[side].rotation.y = fmod(angle*(2*side-1),TAU)
				var rise := B.LEAD*angle/TAU
				unit.trays[side].position = unit.shafts[side].position+U*(1.19+(rise if not side else height(n)-rise))
	sync_waiting(map,s)
	sync_cargo(map,s)
	sync_water(map,s)
	if ((inside and wide) or (map.gallery.inside and map.gallery.wide) or (map.span.inside and map.span.wide) or (map.choir.inside and map.choir.wide)) and B.count(s)==B.SIZE*5:
		if not batches: batches = map.Instances.districts(map,[root])
		for batch in batches: batch.sync_group(true)
	elif batches: ungroup()

func target(game) -> Vector2:
	var b: Dictionary = bays[B.bay(game.state)]
	return game.screen_point(b.trays[1].global_position+Z*1.01+U*.22)

func dispatch(game) -> Vector2:
	var n := B.bay(game.state)
	var roof: Vector3 = bays[n].shafts[1].global_position+U*(height(n)+2.03+DIAL+.164)
	return game.screen_point(roof)

func card(k: int) -> Rect2:
	return Rect2(813,280+56*k,396,49)

func freight(j: int) -> Rect2:
	return Rect2(813+80*j,192,75,76)

func slot_at(p: Vector2,start: int,end: int) -> int:
	for j in range(start,end):
		if freight(j).has_point(p): return j
	return -1

func pallet(g,i: int) -> Vector2:
	var p: Vector3 = root.global_position+center(g.north,B.bay(g.state))
	return g.screen_point(p+Vector3(0.,shelf(i)+.24,DOCK))

func rack_slot(g,p: Vector2) -> int:
	var queue: Array = g.state.fleet.ballast.queue
	for i in queue.size()-1:
		var d := (p-pallet(g,i)).abs()
		if d.x<=38. and d.y<=18.: return i+1
	return -1

func can_reserve(s) -> bool:
	if B.free_water(s)<=0: return false
	for k in s.fleet.ballast.queue:
		if B.eligible(s,k) and not B.booked(s,k): return true
	return false

func press(game,p: Vector2) -> bool:
	held = -1
	var s = game.state
	if not inside:
		if game.north.rain.inside and not game.north.rain.wide and B.open(s) and LINK.has_point(p):
			held = 10
			return true
		return false
	if wide:
		held = 11
		return true
	stage = B.bay(s)
	var queue: Array = s.fleet.ballast.queue
	var shelf_slot := rack_slot(game,p)
	if shelf_slot>0:
		held = 50+B.count(s)%5+shelf_slot
		trip = B.count(s)
		return true
	if queue.size()>=3:
		var first := B.count(s)%5
		var j := slot_at(p,first+1,first+queue.size())
		if j>=0:
			held = 40+j
			trip = B.count(s)
			return true
	if (B.can_fill(s) or can_reserve(s)) and valve(game).distance_to(p)<44:
		held = 7
		trip = B.count(s)
		return true
	for k in 5:
		if not card(k).has_point(p): continue
		if B.available(s,k):
			held = k
			trip = B.count(s)
		elif B.can_send(s,k): held = 30+k
		elif B.eligible(s,k):
			held = 20+k
			trip = B.count(s)
	if card(6).has_point(p): held = 6
	if card(5).has_point(p) and B.stalled(s): held = 5
	return true

func release(game,p: Vector2):
	var k := held
	held = -1
	var s = game.state
	if k in [10,11]:
		if k==11 or LINK.has_point(p): game.north.view_lift(game)
		return
	if not inside or stage!=B.bay(s): return
	if k>=50:
		if trip!=B.count(s): return
		var dest := rack_slot(game,p)
		if dest<1: return
		var first := trip%5
		if first+dest==k-50:
			if not B.toggle_charge(s,s.fleet.ballast.queue[dest]): return
			k = 7
		elif not B.swap(s,k-50,first+dest): return
	elif k>=40:
		if trip!=B.count(s): return
		var other := slot_at(p,0,5)
		if not B.swap(s,k-40,other): return
	elif k>=30:
		var carrier := k-30
		if not card(carrier).has_point(p):
			if dispatch(game).distance_to(p)>45 or s.fleet.ballast.get("ahead",-1)==carrier: return
		if not B.send_ahead(s,carrier): return
	elif k>=20:
		if trip!=B.count(s) or not card(k-20).has_point(p) or not B.toggle_charge(s,k-20): return
	elif k==7:
		if trip!=B.count(s): return
		if target(game).distance_to(p)<=53:
			if not B.fill(s): return
		else:
			var slot := rack_slot(game,p)
			var carrier: int = s.fleet.ballast.queue[slot] if slot>0 else -1
			for i in 5:
				if card(i).has_point(p): carrier = i
			if carrier<0 or B.booked(s,carrier) or not B.toggle_charge(s,carrier): return
			k = 20+carrier
	elif k==6:
		if not card(6).has_point(p) or not B.undo(s): return
	elif k==5:
		if not card(5).has_point(p) or not B.stalled(s): return
		if s.Honey.shifting(s): s.Honey.allocate(s,0)
		s.Honey.shift(s,0)
		game.north.action(game,"reduction")
	elif k<0: return
	elif B.direct_loading(s) and valve(game).distance_to(p)<=35:
		if trip!=B.count(s) or not B.assign(s,k,true): return
		k = 7
	elif target(game).distance_to(p)>59 or not B.assign(s,k): return
	game.play_sound(SPILL if k==7 else game.LATCH,-7.)
	game.save()

var plans := {}
var lessons := {}
var exchanges := {}
var forward_times := {}
var savings := {}
var rates := []
var key := []
var balance := Vector2.ZERO
func overlay(h) -> Array:
	var g = h.game
	var s = g.state
	var b: Dictionary = s.fleet.ballast
	var n := B.bay(s)
	var done := B.count(s)
	var title := "Highlift   •   Tower %d / 36   •   %d / 180 deliveries"%[n+1,done]
	if wide:
		if s.Optics.open(s): return [title,"S for the Luminarium   •   V or tap to return to the screws"]
		return [title,"V or tap to return to the screws"]
	if done!=180: h.panel(791,110,440,563,h.INK,h.EDGE,20)
	var offer_pair: bool = s.Cross.ready(s) and not s.Cross.active(s)
	if s.Optics.open(s):
		if done==180:
			g.north.gallery.lift_panel(h)
			return [title,"All 90 pairs connected   •   V to see the six ridges"]
		var lens: Rect2 = g.north.gallery.lift_link(g)
		h.panel(lens.position.x,lens.position.y,lens.size.x,lens.size.y,h.INK,h.GOLD,12)
		var steps: int = s.fleet.optics.get("layout",[]).size()
		h.label(lens.position.x,145,"First lens [S]   •   %d/3 cuts"%steps,17,h.GOLD,true,lens.size.x)
	elif s.Cross.open(s):
		var link: Rect2 = g.north.junction.LINK
		var shade = h.MINT if s.Cross.active(s) else h.GOLD if s.Cross.ready(s) else h.FAINT
		h.panel(link.position.x,link.position.y,link.size.x,link.size.y,h.PANEL,shade,9)
		h.label(link.position.x,145,g.north.junction.link_label(s),16,shade,true,link.size.x)
	if done==180: return [title,"All six ridges supplied   •   F for Crossdrive   •   V for the skyline"]
	var j := done%5
	var next: int = j+b.queue.size()
	var hint := "Drag an ore carrier to the gold tray   •   Save heavy ore for longer trips"
	var live := B.active(s)
	var drive: Vector3 = g.north.junction.drive_now(s) if live else Vector3.ZERO
	var can: bool = next<5 and b.queue.size()<B.depth(s)
	var p := target(g)
	var maximum := B.limit(s,n)
	var current := [done,next,B.free_water(s),maximum,s.Honey.gear(s),s.Honey.shifting(s),s.couplings[4],s.governor,s.drive,b.load,b.picks.duplicate(),b.queue.duplicate(),b.get("bookings",0),s.Rime.ratio(s),s.Honey.torque(s)]
	var trial: bool = n<5 and not b.get("rack",false)
	if key!=current:
		key = current
		plans.clear()
		if n<5:
			if trial: balance = B.balance(s)
			if can: plans = B.orders(s,false,not trial)
		lessons.clear()
		exchanges.clear()
		rates.clear()
		savings.clear()
		forward_times.clear()
		for k in b.picks:
			if not B.can_send(s,k): continue
			var est := B.starting_drive(s,n+1,0,k)
			forward_times[k] = 60.*B.turns(n+1,0)/(est.z*s.Rime.ratio(s)) if est.z>0. else INF
		for k in b.queue:
			if B.eligible(s,k): savings[k] = B.saving(s,k)
		for k in 5:
			var v := B.starting_drive(s,n,mini(4,next),k)
			rates.append(v.z*s.Rime.ratio(s))
	if can: h.ring(p,42,h.GOLD)
	if held in range(5): g.north.arrow(h,card(held).get_center(),g.north.pointer,h.MINT)
	var drop := -1
	var over := rack_slot(g,g.north.pointer) if held==7 else -1
	if held==7 and trip==done and B.free_water(s)>0:
		for k in savings:
			if not B.booked(s,k) and card(k).has_point(g.north.pointer): drop = k
	h.label(813,147,"Ore carriers" if s.Cross.open(s) else "Highlift   •   Ore carriers",24,h.WHITE,true)
	var ahead: int = b.get("ahead",-1)
	var sorting: bool = b.queue.size()>=3
	var on_rack := held>=50
	var source := held-50 if on_rack else held-40
	var dest_slot := slot_at(g.north.pointer,j+1,next) if source>=0 and trip==done else -1
	if on_rack and trip==done:
		var slot := rack_slot(g,g.north.pointer)
		dest_slot = j+slot if slot>0 else -1
	var exchange_hint := ""
	var prompt := "Drag between staged loads to swap" if sorting else "Freight load and travel   •   18M per trip"
	if live:
		var dry := B.weight(n,j)-int(B.ORE[b.queue[0]])
		var water_load: float = B.current_relief(s)*b.get("ports",0)/B.PORTS
		prompt = "Screw   %d − %d ore"%[B.weight(n,j),B.ORE[b.queue[0]]]
		if water_load>0.: prompt += " − %.2f water"%water_load
		prompt += " = %.2f N·m"%(dry-water_load)
	if source>=0:
		prompt = "Release over another staged load"
		if trip!=done: prompt = "Delivery changed   •   Drag again"
		elif dest_slot>=0 and dest_slot!=source:
			if not B.can_swap(s,source,dest_slot):
				prompt = "Cancel water first   •   Load too light"
			else:
				var pair := source*5+dest_slot
				if not exchanges.has(pair):
					exchanges[pair] = [B.swap_times(s,source,dest_slot),B.unlocked_fill(s,source,dest_slot)]
				var times: Vector2 = exchanges[pair][0]
				var unlock: Vector2 = exchanges[pair][1]
				var before := "~%.1f s"%times.x if is_finite(times.x) else "Stall"
				var after := "~%.1f s"%times.y if is_finite(times.y) else "Stall"
				if is_finite(times.x) and is_finite(times.y):
					var gain := times.x-times.y
					var result := "Same time" if absf(gain)<.05 else ("Save %.1f s"%gain if gain>0. else "Add %.1f s"%-gain)
					exchange_hint = "Release to swap   •   "+result+"   •   Water follows the ore"
					if unlock.y>=.05:
						var carrier := "Empty" if not unlock.x else "%d N·m"%B.ORE[int(unlock.x)]
						exchange_hint = "After swap   •   Tap %s for water   •   Both trips ~%.1fs"%[carrier,times.y-unlock.y]
				prompt = "Both trips   •   %s  →  %s"%[before,after]
	# Only uncommitted charges are offered. The player still opens each valve.
	var preview := held if held in range(5) else -1
	if held in range(30,35): preview = held-30
	if held<0:
		for k in 5:
			if card(k).has_point(h.mouse): preview = k
	var future := forward_times.has(preview)
	if preview>=0 and not future and not B.available(s,preview): preview = -1
	var begin := 0 if future else next
	var tower := n+int(future)
	var training := B.training(s)
	var full := training==5
	var learning := n>=12 and not full
	var direct: bool = full and preview>=0 and not future and B.can_prime(s,preview)
	var at_tank := direct and held==preview and valve(g).distance_to(g.north.pointer)<=35
	var at_tray := direct and held==preview and p.distance_to(g.north.pointer)<=59
	var route := {}
	if preview>=0 and begin<5:
		if plans.is_empty(): plans = B.orders(s,future)
		var trips := "Trip 5" if begin==4 else "Trips %d–5"%(begin+1)
		route = plans[preview]
		var note := "H₂O suggested" if route.water else "Dry"
		prompt = "Tower %d   •   %s   •   %s"%[tower+1,trips,note]
		if direct:
			prompt = "%s   •   Tray %.1fs   •   Tank %.1fs"%[trips,route.tray.seconds,route.tank.seconds]
			if at_tank: route = route.tank
			elif at_tray: route = route.tray
	else: preview = -1
	h.label(813,178,prompt,17,h.MINT if sorting or preview>=0 else h.FAINT)
	if forward_times:
		var cap := dispatch(g)
		var shade: Color = h.MINT if ahead>=0 or held in range(30,35) else h.GOLD
		h.ring(cap,30,shade)
		var x := cap.x+39
		h.panel(x,cap.y-27,190,56,h.INK,shade,10)
		var flag := "Tower %d   •   18M"%(n+2) if ahead<0 else "Tower %d   •   −%d N·m"%[n+2,B.ORE[ahead]]
		h.label(x,cap.y-4,flag,16,shade,true,190)
		h.label(x,cap.y+18,"%d N·m   •   %.2f rev"%[B.weight(n+1,0),B.turns(n+1,0)],15,h.WHITE,false,190)
	for i in 5:
		var ink: Color = h.MINT if i<j or i<next else (h.GOLD if i==next else h.FAINT)
		var x := freight(i).position.x
		if sorting and i>j and i<next and (source==i or dest_slot==i or source<0 and freight(i).has_point(h.mouse)):
			ink = h.GOLD
		if preview>=0 and i>=begin:
			ink = h.GOLD if i==begin else h.MINT
		h.panel(x,192,75,76,h.PANEL,ink,8)
		h.label(x,214,"%d N·m"%B.weight(tower,i),15,ink,true,75)
		h.label(x,237,"%.2f rev"%B.turns(tower,i),14,h.WHITE,false,75)
		var mark := "Done" if i<j else ("Next" if i==next else "")
		if i>=j and i<next:
			var carrier: int = b.queue[i-j]
			mark = "−%d"%B.ORE[carrier] if carrier else "Empty"
			if B.booked(s,carrier) and not carrier: mark = "0"
			if B.booked(s,carrier): mark += " H₂O"
			if i==j: mark = "Live "+mark
		if preview>=0 and i>=begin:
			var pick: int = route.order[i-begin]
			mark = "−%d"%B.ORE[pick] if pick else "Empty"
			if route.water & (1<<pick): mark = "−%d H₂O"%B.ORE[pick] if pick else "0 H₂O"
			if not is_finite(route.seconds): mark = "Stall"
		h.label(x,257,mark,14,ink,false,75)
	var achievable := false
	for k in 5:
		var y := card(k).position.y
		var ok := B.available(s,k)
		var ink: Color = h.MINT if k==held else (h.WHITE if ok else h.FAINT)
		var saved := B.booked(s,k)
		var offer := savings.has(k) and B.free_water(s)>0
		var forward := forward_times.has(k)
		if saved or drop==k or ahead==k: ink = h.MINT
		elif forward: ink = h.WHITE
		elif offer: ink = h.GOLD
		if preview==k: ink = h.GOLD
		h.panel(813,y,396,49,h.PANEL,ink if preview==k or k==held or saved or offer or ahead==k else h.EDGE,10)
		var label := "Empty" if k==0 else "Ore   −%d N·m"%B.ORE[k]
		h.label(828,y+31,label,18,ink,true)
		if learning:
			var dot := Vector2(961,y+25)
			if b.get("trained",0)&(1<<k): h.draw_circle(dot,5,h.MINT)
			else: h.ring(dot,5,h.GOLD)
		var status := "Used" if b.picks.has(k) else "Waiting"
		if b.queue.has(k):
			status = "Staged"
			if b.queue[0]==k: status = "Lifting" if drive.z>0. else "Stalled"
		if forward:
			status = "Tower %d   •   ~%.0f s"%[n+2,forward_times[k]]
			if is_inf(forward_times[k]): status = "Would stall"
			if ahead==k: status = "Sent ahead   ×"
		if saved: status = "Water reserved  ×"
		elif offer:
			var action := "Release" if drop==k else ("Water" if held==7 else "Tap for water")
			status = "%s  •  −%.0f s"%[action,savings[k]]
		if ok:
			var rpm: float = rates[k]
			status = "%.1f rpm   •   ~%.0f s"%[rpm,60.*B.turns(n,next)/rpm] if rpm>0 else "Would stall"
		if trial and ok:
			var total: float = balance.x+plans[k].seconds
			status = "Next %.0fs   •   Tower %.1fs"%[plans[k].first,total] if is_finite(total) else "Would stall"
			if B.qualifies(Vector2(total,balance.y)):
				achievable = true
				ink = h.MINT
		elif (preview>=0 and (ok or forward)) or (n<5 and ok):
			var choice: Dictionary = route if preview==k else plans[k]
			var total: float = choice.seconds
			var first: float = choice.first
			status = "Next %.0fs   •   Total %.1fs"%[first,total] if is_finite(total) else "Would stall"
			if ahead==k: status = "Sent   •   Total %.1fs   ×"%total if is_finite(total) else "Sent   •   Stall   ×"
		h.label(982,y+31,status,17,ink,false,220)
	if live:
		var fraction := B.arc(s)/(TAU*B.turns(n,j))
		h.panel(815,567,392,12,h.PANEL,h.EDGE,6)
		h.panel(815,567,maxf(10,392*fraction),12,h.MINT,h.MINT,6)
		hint = "Stage the next carrier on the descending tray" if can else "The freight climbs one screw lead per revolution"
		if can and full and B.free_water(s)>0: hint = "Drag ore to the roof for water or the tray for ore alone"
		if not can and offer_pair:
			hint = "F   •   Fit gears on tower %d while freight climbs"%(s.Cross.tower(s)+1)
		if not done: hint = "Each carrier works once   •   Save heavier ore for long climbs"
		if sorting and n<5: hint = "Drag between the rack shelves to compare and swap loads"
	if live:
		var rpm: float = B.rpm(s)
		if drive.z>0: h.label(813,606,"Drive %.1f / %.1f N·m   •   Screws %.1f rpm"%[drive.x,drive.y,rpm],16,h.MINT)
		if trial and b.queue.size()==1 and is_finite(balance.y):
			var goal := "Extra shelf   •   Dry plan ≤ %.1fs"%balance.y
			if next==5:
				goal = "Extra shelf on arrival   •   %.1fs"%balance.x if B.qualifies(balance) else "Dry plan   •   %.1fs / %.1fs"%[balance.x,balance.y]
			h.label(813,643,goal,16,h.GOLD)
		elif b.queue.size()==1 and can:
			var where := "Tray or cistern" if full and B.free_water(s)>0 else "Drag to the tray"
			h.label(813,643,"Stage up to %d more   •   %s"%[mini(5-next,B.depth(s)-1),where],16,h.FAINT)
	if b.queue.size()>1:
		h.panel(813,616,396,42,h.PANEL,h.EDGE,9)
		var refund := "Recall both   •   Refund 36M" if ahead>=0 else "Recall last carrier   •   Refund 18M"
		h.label(813,644,refund,17,h.WHITE,true,396)
	if not live:
		if trial and is_finite(balance.y):
			h.label(813,584,"Extra shelf   •   Dry plan ≤ %.1fs"%balance.y,17,h.GOLD,true)
			if achievable: hint = "Drag a carrier to gold   •   Teal times can earn an extra shelf"
			else: hint = "Finish this tower   •   Full staging opens on tower 7" if n==4 else "Finish this tower   •   Try for the extra shelf on the next one"
		elif n<6 and b.get("rack",false):
			h.label(813,584,"Extra shelf earned   •   Stage two loads",17,h.GOLD,true)
		else: h.label(813,584,"Each carrier can be used once per tower",16,h.FAINT)
		if preview>=0:
			var input := B.starting_drive(s,tower,begin,preview)
			h.label(813,624,"Start   %d N·m at screw   •   %.1f / %.1f at drive"%[B.weight(tower,begin)-B.ORE[preview],input.x,input.y],16,h.MINT)
		elif not done and s.Rain.extra_fills(s)>0:
			h.label(813,624,"Rainworks   •   +%d fills   •   First on tower %d"%[s.Rain.extra_fills(s),s.Rain.first_fill(s)],16,h.GOLD)
		elif offer_pair: h.label(813,624,"Queue freight   •   Fit gears while it climbs",16,h.MINT)
		else: h.label(813,624,"Each delivery   •   +%s brass / turn"%h.amount(s.North.trade_gain(s,.4)),16,h.MINT)
	var hover_rack := rack_slot(g,h.mouse)
	for i in b.queue.size()-1:
		var center := pallet(g,i)
		var k: int = b.queue[i+1]
		var filled := B.booked(s,k)
		var offer := savings.has(k) and B.free_water(s)>0
		var selected: bool = on_rack and (source==j+i+1 or dest_slot==j+i+1)
		if n<5 and sorting and not selected:
			h.draw_rect(Rect2(center-Vector2(34,16),Vector2(68,32)),h.MINT,false,2.,true)
		if filled or offer or selected:
			var shade: Color = h.MINT if filled else h.GOLD
			h.draw_rect(Rect2(center-Vector2(34,16),Vector2(68,32)),shade,false,2.,true)
			var dot := center+Vector2(-34.,0.)
			h.draw_circle(dot,8,h.INK)
			h.ring(dot,5,shade)
			if filled: h.draw_circle(dot,5,h.MINT)
		if held==7 and trip==done and offer and over==i+1: drop = k
	if on_rack and trip==done:
		var start := pallet(g,source-j-1)
		if start.distance_to(g.north.pointer)>5: g.north.arrow(h,start,g.north.pointer,h.MINT)
	var pour := B.can_fill(s)
	var reserve := can_reserve(s)
	var primed: bool = not live and B.free_water(s)>0 and (n<5 or full)
	if pour or reserve or primed or direct or learning:
		var v := valve(g)
		if direct: h.ring(v,35,h.MINT)
		elif primed:
			if full: hint = "Drag ore to the roof for water or the tray for ore alone"
			elif preview<0: hint = "Load ore first   •   Then drag water from the roof to the tray"
		elif pour or reserve: h.ring(v,35,h.MINT)
		if pour: h.ring(p,34,h.MINT)
		var y := maxf(106.,v.y-87)
		var bonus: bool = s.Rain.supplies(s,n)
		var tint = h.GOLD if bonus else h.MINT
		var label := "Water   %d   •   −9 N·m"%B.free_water(s)
		if maximum>B.RELIEF: label = "Water %d   •   up to %d N·m"%[B.free_water(s),maximum]
		if bonus and n<5: label += "   •   Terrace %d"%(n+2)
		elif bonus: label += "   •   " + ("Full terrace" if maximum>B.RELIEF else "Gold pair")
		if direct: label = "Water   •   −%d N·m   •   Load 18M"%B.relief(s,n,next,preview)
		if full and not direct and maximum<=B.RELIEF: label = "Water %d   •   −9 N·m   •   Crew ready"%B.free_water(s)
		var width := 332 if learning or full else 308 if bonus else 176
		if future and learning:
			label = "Tower %d   •   %d fills   •   up to %d N·m"%[tower+1,B.capacity(s,tower),B.limit(s,tower)]
		elif learning and not B.free_water(s):
			label = "All water reserved" if B.reserves(s)>0 else "Cistern empty"
		if learning: y = maxf(105.,y-25)
		h.panel(v.x-width/2,y,width,61 if learning else 36,h.INK,tint,10)
		h.label(v.x-width/2,y+24,label,16,tint,true,width)
		if learning:
			var score: int = training if tower/6==n/6 else s.Rain.ridge_gold(s,tower/6)
			h.label(v.x-width/2,y+48,"Ridge %d   •   Cistern loading %d/5"%[tower/6+1,score],16,h.GOLD,true,width)
			if held<0 and preview<0 and not forward_times and not b.has("water") and (can or reserve or pour):
				hint = "Train the crew   •   Add water to carriers marked with a gold ring"
		if held==7:
			var dest: Vector2 = g.north.pointer
			if drop>=0 and over<0: dest = Vector2(811,card(drop).get_center().y)
			else: dest.x = minf(789.,dest.x)
			if v.distance_to(dest)>4: g.north.arrow(h,v,dest,h.MINT)
		if held==7 and reserve:
			hint = "Drag to the gold tray now or a gold carrier for later" if pour else "Drag to a gold carrier to reserve water"
		elif pour and (held==7 or (held<0 and n<5) or (not can and not offer_pair)):
			hint = "Cistern → tray   •   Steady ~%.1f → %.1f rpm"%[B.dry_rpm(s),B.filled_rpm(s)]
		if drop>=0: hint = "Release to reserve water   •   Tap the carrier to cancel"
		elif held==7 and trip!=done: hint = "Delivery changed   •   Drag again for this trip"
	if b.has("water"):
		var relief := "Valve open" if not b.ports else "−%.2f N·m"%(B.current_relief(s)*b.ports/B.PORTS)
		title = "Tower %d   •   Water   %d / %d ports   •   %s"%[n+1,b.ports,B.PORTS,relief]
		if b.ports<B.PORTS and held!=7: hint = "Each 1/16 turn opens a port   •   %.2f N·m less per port"%(B.current_relief(s)/B.PORTS)
	if forward_times and held==-1 and not card(6).has_point(h.mouse):
		if ahead>=0:
			hint = "Tap a different carrier to switch   •   Tap the sent carrier for a full refund"
		elif s.brass<B.COST: hint = "Need 18M brass to send a carrier ahead"
		else: hint = "Drag an unloaded carrier to the roof to start Tower %d on delivery"%(n+2)
	if held>=30 and forward_times.has(held-30):
		var cap := dispatch(g)
		var point: Vector2 = g.north.pointer
		var dest := cap if cap.distance_to(point)<=45 else point
		g.north.arrow(h,Vector2(812,card(held-30).get_center().y),dest,h.MINT)
		hint = "Tap the sent carrier to recall it" if ahead==held-30 else "Release on the roof ring to send this carrier to Tower %d"%(n+2)
	if held==-1 and not savings.is_empty():
		for k in savings:
			if not card(k).has_point(h.mouse): continue
			if B.booked(s,k): hint = "Tap to cancel water   •   Estimated saving %.1f s"%savings[k]
			elif B.free_water(s)>0: hint = "Tap to reserve water for this carrier   •   Opens when its lift starts"
			else: hint = "All charges reserved   •   Tap a teal carrier to release one"
	if s.Optics.preparing(s) and held<0 and live:
		hint = "S   •   "+s.Optics.lesson(s)[0]
	if held<0 and hover_rack>=1:
		var k: int = b.queue[hover_rack]
		if sorting: hint = "Drag to another shelf to swap the two waiting loads"
		if B.booked(s,k): hint = "Tap to release the water reserved for this load"
		elif savings.has(k) and B.free_water(s)>0:
			hint = "Tap this shelf to reserve water   •   Save about %.1f seconds"%savings[k]
	if source>=0:
		hint = exchange_hint if exchange_hint else "The live carrier stays locked   •   Drop outside to cancel"
	if on_rack and trip==done and dest_slot==source:
		hint = "Drag to another shelf to swap" if sorting else "Release on this shelf to change its water reservation"
		if savings.has(b.queue[source-j]): hint = "Release here to toggle water   •   Gold suggests a fill, teal confirms one"
	if preview>=0 and held<0:
		hint = "Gold goes first   •   Teal shows the remaining carriers in order"
		if plans[preview].water: hint = "H₂O marks suggested fills   •   Tap a staged carrier or pour on the live tray"
		if ahead==preview: hint = "Tap to recall   •   The next tower starts after this delivery run"
	if learning and preview>=0 and not future:
		if b.get("trained",0)&(1<<preview): hint = "Already counted   •   Water a carrier with a gold ring to train the crew"
		elif B.weight(n,next)-B.ORE[preview]<=B.RELIEF: hint = "Too light for water   •   Leave more than 9 N·m on the screw"
		elif B.free_water(s)>0: hint = "Load on the tray, then add water   •   +1 crew training on arrival"
	if learning and preview>=0 and ahead!=preview:
		if not lessons.has(preview): lessons[preview] = B.training_swap(s,route,future)
		var lesson: Dictionary = lessons[preview]
		if lesson:
			var to := "Empty" if not lesson.train else "%d N·m"%B.ORE[lesson.train]
			var skip := "Empty" if not lesson.skip else "%d N·m"%B.ORE[lesson.skip]
			hint = "Train +1   •   Water %s instead of %s   •   +%.1fs"%[to,skip,lesson.seconds]
			if future and held>=30: hint = "Send ahead   •   "+hint
	if direct:
		hint = "Ore to cistern for water   •   Ore to tray for a dry load"
		if at_tank:
			hint = "Release to load ore and water   •   18M" if trip==done else "Delivery changed   •   Drag again"
	if live and drive.z<=0:
		h.panel(813,card(5).position.y,396,49,h.PANEL,h.GOLD,9)
		h.label(813,590,"%.1f / %.1f N·m   •   Engage reduction"%[drive.x,drive.y],17,h.GOLD,true,396)
		hint = "Stalled   •   Tap the gold panel to shift both drives into reduction"
	elif can and s.brass<B.COST: hint = "Need 18M brass to dispatch another carrier"
	return [title,hint]
