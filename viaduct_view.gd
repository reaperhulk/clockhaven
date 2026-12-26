extends RefCounted
const S = preload("res://skyway.gd")
const Metal = preload("res://metalwork.gd")
const UP := Vector3.UP
const X := Vector3.RIGHT
const SEA := "14465b"
const GILT := "f6bf65"
const COPPER := "a84b32"
const RETROFIT := Rect2(808,370,406,68)
const LINK := Rect2(810,595,399,50)
var root: Node3D
var inlet := []
var drive_phase := 0.
var decks := []
var inside := false
var wide := false
var held := -1
var toast := ""
var ships := []
var ropes := []
var block: Node3D
var cable: Node3D
var crossed := 0
var reverse := false
var braces := []
# The mast lantern runs from 0.15 to 0.39 above the beacon base.
const SOCKET := 4.15
const FORMATION := [Vector3(-2.48,0,-1.55),Vector3(0,0,-3.),Vector3(2.48,0,-1.55)]
var seated := false
var testing := false
var dispatch := false
var trial_pull := false
var gathered := 0
var tow_span := -1
var last_pull := Vector2.ZERO
var bed: Node3D
var deployed := false
var samples := []
var approach := [0.,0.,0.]
const RERIG := 15
var rig_quote := {}
var rig_refresh := 0.
const REFIT := 20
var berth := -1
var drift := 0.
var preview = null
var quoted_cash := -1.
var quotes := []
var alternate := []
var refit_span := -1
var refit_roles := []
var key := []
var task := -1
var refresh := 0.
var pending: Crossings

class Crossings:
	var key: Array
	var times := []
	var comparison := []
	func run(trial,other):
		for k in 3: times.append(trial.skyway_timing(k))
		if other:
			for k in 3: comparison.append(other.skyway_timing(k))

func finish_request():
	if task<0: return
	WorkerThreadPool.wait_for_task_completion(task)
	task = -1
	if pending.key==key and refresh>0.:
		quotes = pending.times
		alternate = pending.comparison
	pending = null

func compare(s,dt: float):
	if held in range(RERIG,RERIG+3):
		rig_refresh -= dt
		if rig_refresh<=0.:
			rig_refresh = .2
			rig_quote = S.rig_offer(s,held-RERIG,refit_span) if refit_roles==s.fleet.roles else {}
	if task>=0 and WorkerThreadPool.is_task_completed(task): finish_request()
	if not inside or wide or not (S.docked(s) or S.handover(s)):
		quotes = []
		alternate = []
		key = []
		preview = null
		return
	var ship := held-REFIT
	var current := [S.count(s),s.fleet.roles.duplicate(),ship if ship in range(3) else -1,s.drive,s.governor,s.couplings[4],s.reserve>0.,s.queued_winds,S.ballast(s),S.shops(s),S.handover(s)]
	# Crossing a price threshold can turn a refused drop into a launch.
	var traders: int = s.fleet.roles.count(1)
	var change := -1 if ship in range(3) and s.fleet.roles[ship]==1 else 1
	for k in 3:
		current.append(s.brass>=S.price(s,k))
		current.append(s.brass>=S.price(s,k,traders+change))
	# A chapter load can restore the same gears with a different purse.
	if key!=current or absf(quoted_cash-s.brass)>150000.:
		quoted_cash = s.brass
		key = current
		quotes = []
		alternate = []
		refresh = 0.
		preview = null
		if ship in range(3):
			var candidate = s.simulation_copy()
			if S.refit(candidate,ship,refit_span): preview = candidate
	if S.handover(s): return
	refresh -= dt
	if refresh>0. or task>=0: return
	quoted_cash = s.brass
	var trial = s.simulation_copy()
	# Compare from the same instant. At rest, only investigate a Trade
	# refit when the player still needs brass. On hold, keep the old bid.
	var other = null
	if ship in range(3):
		if not S.refit(trial,ship,refit_span): return
		other = s.simulation_copy()
	elif s.brass<S.price(s,2) and 0 in s.fleet.roles:
		other = s.simulation_copy()
		if not S.refit(other,s.fleet.roles.find(0),S.count(s)): other = null
	refresh = .35
	pending = Crossings.new()
	pending.key = key
	task = WorkerThreadPool.add_task(pending.run.bind(trial,other),false,"Skyway funding and lift")

func balloon(game,i: int) -> Vector2:
	return game.screen_point(ships[i].global_position+UP*2.65)

func at_ship(game,p: Vector2) -> int:
	for i in 3:
		if approach[i]>=.95 and ships[i].visible and balloon(game,i).distance_to(p)<44.: return i
	return -1

static func bearing(n: int) -> float:
	return PI/2-S.COURSE[n]

# Keep the working span horizontal and the fleet behind it on bends.
static func heading(n: int) -> float:
	return bearing(mini(n,S.LOAD.size()-1))-PI/2

static func length_of(k: int) -> float:
	return .1*(32+S.TEETH[k])

static func end(s,n: int) -> Vector3:
	var p := X*6.4
	for j in n:
		p += Vector3.BACK.rotated(UP,bearing(j))*length_of(S.spans(s)[j].gear)
	return p

func focus(yard,s) -> Vector3:
	var n := S.count(s)
	if wide: return yard.origin()+end(s,S.spans(s).size())*.5
	var j := mini(n,S.LOAD.size()-1)
	return yard.origin()+end(s,j)+X.rotated(UP,heading(j))*8.6+UP*1.3

func pier(c,parent,p: Vector3,high: float,shade: String):
	var h = c.group(parent,p)
	c.drum(h,-UP*.28,.48,.2,GILT)
	c.drum(h,-UP*.54,.62,.32,shade,.87,12)
	c.drum(h,-UP*.76,.68,.12,GILT)
	c.drum(h,-UP*(.82+high*.5),.37,high,SEA,.56,12)
	for i in 8:
		var r = c.group(h,Vector3.ZERO)
		r.rotation.y = i*PI/4
		c.box(r,Vector3(0,-.82-high*.5,.44),Vector3(.075,high,.11),GILT)
	c.drum(h,-UP*(.92+high),.57,.2,GILT)
	c.drum(h,-UP*(1.38+high),.05,.72,shade,.5,12)

func rail(c,parent,span: float,shade: String):
	c.box(parent,Vector3(0,-.51,span*.5),Vector3(1.06,.32,span),SEA)
	for side in [-1,1]:
		for height in [-.33,-.70]:
			c.box(parent,Vector3(side*.55,height,span*.5),Vector3(.08,.08,span),GILT)
		for j in range(1,ceili(span*2)):
			c.box(parent,Vector3(side*.55,-.51,j*.5),Vector3(.10,.28,.21),shade)
		for j in 16:
			var z := span*(j+.5)/16
			var height := 1.35*pow(2*z/span-1.,2.)
			c.box(parent,Vector3(side*.39,-.67-height*.5,z),Vector3(.15,height+.07,span/16),SEA)
			c.box(parent,Vector3(side*.39,-.73-height,z),Vector3(.21,.10,span/16),GILT)

func create(map):
	var c = map.city
	root = c.group(map.yard.base,Vector3.ZERO)
	var body = c.group(root,Vector3.ZERO)
	bed = body
	body.rotation.y = PI/2
	rail(c,body,6.4,COPPER)
	for j in [1,2]:
		pier(c,body,Vector3.BACK*3.2*j,1.6,COPPER)
		c.drum(body,Vector3.BACK*3.2*j-UP*.073,.15,.29,GILT)
		inlet.append(map.wheel(root,X*3.2*j,32,c.COPPER if j==1 else c.BRASS))
	map.Batch.bake_upright(body,c.metal)
	block = c.group(root,Vector3.ZERO)
	c.drum(block,Vector3.ZERO,.22,.16,GILT)
	c.drum(block,UP*.14,.13,.12,"74ffee")
	cable = c.drum(root,Vector3.ZERO,.063,1.,GILT)
	for i in 3:
		var ship = c.group(root,Vector3.ZERO)
		for j in 4:
			var part := MeshInstance3D.new()
			part.material_override = c.metal
			part.position.y = map.yard.fittings[i][j].position.y-.38
			ship.add_child(part)
		var slider := MeshInstance3D.new()
		slider.material_override = c.metal
		slider.mesh = map.yard.weights[i].mesh
		slider.position.y = .12
		ship.get_child(1).add_child(slider)
		ships.append(ship)
		ropes.append(c.drum(root,Vector3.ZERO,.036,1.,GILT))

	# One turned brass tie per gap. The narrow ends seat inside the
	# lantern collars. Neither the barrel nor the ferrules touch the silk.
	var m := Metal.new()
	var gold := Color(GILT)
	var blue := Color(SEA)
	var mint := Color("74ffee")
	var half := FORMATION[0].distance_to(FORMATION[1])*.5
	m.shell([[.056,-half+.18,gold],[.056,-half+.31,gold],[.112,-half+.31,gold],
		[.112,-half+.43,blue],[.056,-half+.47,gold],[.056,-.39,gold],
		[.13,-.32,gold],[.13,-.24,gold],[.105,-.24,blue],[.105,-.075,blue],
		[.105,.075,mint],[.105,.24,blue],[.13,.24,gold],[.13,.32,gold],
		[.056,.39,gold],[.056,half-.47,gold],[.112,half-.43,gold],
		[.112,half-.31,blue],[.056,half-.31,gold],[.056,half-.18,gold]],12)
	var mesh := m.bake()
	for i in 2:
		var tie := MeshInstance3D.new()
		tie.mesh = mesh
		tie.material_override = c.metal
		tie.hide()
		root.add_child(tie)
		braces.append(tie)

func stretch(rope: Node3D,bolt: Vector3,tip: Vector3):
	var span := tip-bolt
	rope.position = bolt+span*.5
	rope.basis = Basis(Quaternion(UP,span.normalized())).scaled_local(Vector3(1.,span.length(),1.))

# Only the approach and departure are eased. The pier itself follows
# the shaft, including deceleration and complete stops.
func flight(s,delta: float):
	var dock := inside and not wide and (S.docked(s) or S.handover(s))
	if dock: berth = S.count(s)
	drift = move_toward(drift,1. if dock else 0.,delta/.45)
	var mask := 0
	if dock: mask = 7
	elif S.working(s) or S.moored(s): mask = S.spans(s).back().mask
	for i in 3:
		approach[i] = move_toward(approach[i],1. if mask & (1<<i) else 0.,delta/.55)

static func station(n: int,i: int) -> Vector3:
	return (FORMATION[i]-Vector3.BACK*.85).rotated(UP,heading(n))+UP*1.35

func rig(map,s):
	var line := S.spans(s)
	var active := S.working(s) or S.moored(s)
	block.visible = active and line.back().mask!=0
	cable.visible = block.visible
	if block.visible:
		var seat: Vector3 = decks.back().out.position
		block.position = seat+UP*.96
		stretch(cable,seat+UP*(decks.back().beam.position.y-.2),block.position)
	for i in 3:
		var tied: bool = active and (line.back().mask & (1<<i))!=0
		var ship: Node3D = ships[i]
		var rope: Node3D = ropes[i]
		ship.visible = tied or (approach[i]>0. and not decks.is_empty())
		rope.visible = tied
		for j in 4:
			var part: MeshInstance3D = map.yard.fittings[i][j]
			part.visible = not ship.visible
			if ship.visible:
				var mesh = part.mesh
				if held==REFIT+i and preview:
					var role: int = preview.fleet.roles[i]
					var part_id := j+4*role
					if not map.yard.stock.has(part_id): map.yard.stock[part_id] = map.yard.make_part(j,role)
					mesh = map.yard.stock[part_id]
				ship.get_child(j).mesh = mesh
		if not ship.visible: continue
		var deck: Vector3 = decks.back().out.position
		var offset := station(decks.size()-1,i)
		var rise := 11.*(1.-smoothstep(0.,1.,approach[i]))
		ship.position = deck+offset+UP*(S.fraction(s)+rise)
		if drift>0. and berth>=0 and berth<=line.size():
			var berth_at := deck if S.handover(s) else end(s,berth)+Vector3.BACK.rotated(UP,bearing(berth))*6.4
			var mooring := berth_at+station(berth,i)+UP*(.5+rise)
			ship.position = ship.position.lerp(mooring,smoothstep(0.,1.,drift))
		if tied: stretch(rope,block.position,ship.position)

	# A half-traced harness is a preview. Only release applies its load.
	for i in 2:
		var tie: MeshInstance3D = braces[i]
		var preview := held==7 and S.can_link(s) and crossed>(2-i if reverse else i+1)
		tie.visible = active and (line.back().harness or preview) and approach[i]==approach[i+1]
		if tie.visible:
			var direction: Vector3 = ships[i+1].position-ships[i].position
			tie.basis = Basis(Quaternion(UP,direction.normalized()))
			tie.position = ships[i].position+direction*.5+UP*SOCKET

func eye(game,i: int) -> Vector2:
	return game.screen_point(ships[i].global_position+UP*SOCKET)

func catches(game,i: int,p: Vector2) -> bool:
	# Both the mast and the envelope accept touch input.
	var body: Vector2 = game.screen_point(ships[i].global_position+UP*2.6)
	return Geometry2D.get_closest_point_to_segment(p,eye(game,i),body).distance_to(p)<42.

func ship_at(step: int) -> int:
	return 2-step if reverse else step

const HAND := 14
var pawl := preload("res://hand_pawl.gd").new()
var hand_span := -1
var hand_shaft := 0.

func hand_ready(game) -> bool:
	var s = game.state
	return inside and not wide and not game.controls_open and not game.display.opened and s.couplings[4]!=0 and S.working(s) and decks.size()==S.spans(s).size() and not (game.flight and game.flight.is_running())

func hand_center(game) -> Vector2:
	return game.screen_point(decks.back().drum.global_position+UP*.09)

func hand_radius(game) -> float:
	return S.TEETH[decks.back().k]*.05*800./game.zoom

func hand_local(game,p: Vector2) -> Vector2:
	return (p-hand_center(game))/Vector2(1,game.view_sine)/hand_radius(game)

func hand_hit(game,p: Vector2) -> bool:
	if not hand_ready(game): return false
	var r := hand_local(game,p).length()
	return r>=.52 and r<=1.12

func consume_hand(game,delta: float) -> float:
	if held!=HAND: return 0.
	if not hand_ready(game) or hand_span!=S.count(game.state):
		held = -1
		return 0.
	hand_shaft = game.state.shafts[4]
	# Equal force at the rim. A 16T wheel needs twice the angular
	# travel of a 32T wheel for the same work at the line shaft.
	return pawl.take_turn(delta,1./S.ratio(decks.back().k),game.state.HAND_HUB_SPEED)

func hand_guide(h):
	var game = h.game
	var s = game.state
	var p := hand_center(game)
	var r := hand_radius(game)
	var clock = game.north.assist.timing
	var tip := "Turn the copper wheel clockwise to help the hoist"
	var showing: bool = clock.sample_age>0. and clock.saved>=.05 and clock.same_stage(s)
	if showing and held in [-1,HAND]:
		var x := clampf(p.x-112.,36.,532.)
		var y := maxf(120.,p.y-r*game.view_sine-88.)
		h.panel(x,y,224,36,h.INK,h.MINT,14)
		h.label(x,y+24,"Hand drive   •   "+h.duration_text(clock.saved)+" saved",16,h.MINT,false,224)
	if held==HAND:
		var grip := p+pawl.previous.normalized()*Vector2(1,game.view_sine)*r*.92
		h.draw_circle(grip,9,h.INK,false,6,true)
		h.draw_circle(grip,9,h.GOLD,false,3,true)
		var travel: float = s.shafts[4]-hand_shaft
		var torque: float = s.hand_work/travel if travel>1e-8 else 0.
		tip = "Hand   +%.1f N·m at shaft   •   Keep turning clockwise"%torque
		if pawl.slack>.08: tip = "Turn clockwise to catch the pawl again"
	elif held<0:
		game.north.assist.draw_turn(h,p,r*.92,true,false)
		if showing: tip = "Turn clockwise again or let the motor finish"
	h.label(798,572,tip,15,h.MINT,false,424)

func trace(game,p: Vector2):
	if held==HAND:
		if hand_ready(game) and hand_span==S.count(game.state):
			pawl.trace_turn(hand_local(game,p),1.)
		return
	if inside and held in range(3,6) and gathered and S.working(game.state) and tow_span==S.count(game.state):
		var taken: int = S.spans(game.state).back().mask | gathered
		for i in 3:
			if taken & (1<<i): continue
			var ring := tow_ring(i)
			if ring.distance_to(Geometry2D.get_closest_point_to_segment(ring,last_pull,p))<=31.:
				gathered |= 1<<i
				game.play_sound(game.SEAT,-13.)
		last_pull = p
		return
	if inside and held in range(3) and not seated and not dispatch and S.trained(game.state):
		if point(game,held).distance_to(p)<45:
			seated = true
			game.play_sound(game.SEAT,-13.)
		return
	if held!=7 or crossed>=3 or not S.can_link(game.state): return
	if catches(game,ship_at(crossed),p):
		crossed += 1
		game.play_sound(game.SEAT,-13.)

# The engaged screw follows the drum, then the clutch opens at the
# upper stop. Looking down the axis, a negative turn lifts one pitch.
func lead_screw(c,parent,n: int):
	var m := Metal.new()
	var pitch: float = S.RISE/S.TURNS[n]
	m.disk(.158,-2.85,5.15,Color(SEA),20,false)
	var prev := PackedVector3Array()
	var steps := ceili(4.9/pitch*18.)
	for j in steps+1:
		var a := TAU*j/18.
		var r := Vector3.BACK.rotated(UP,a)
		var p := UP*(-5.31+j*pitch/18.)
		var thread := PackedVector3Array([p+.155*r-UP*.073,p+.239*r-UP*.034,p+.239*r+UP*.034,p+.155*r+UP*.073])
		if j:
			for k in 3:
				m.quad(prev[k],prev[k+1],thread[k+1],thread[k],Color(GILT) if k else Color(COPPER))
		prev = thread
	m.disk(.276,-5.43,.14,Color(GILT),18,false)
	m.disk(.244,-.28,.17,Color(GILT),18,false)
	return m.attach(parent,c.metal)

# Bolt the arcades to the lifting rail, below the moving teeth.
# Bake the cases with the pier and switch a single bank of windows
# when the output wheel seats.
func arcade(c,beam,span: float,k: int,lit: bool):
	var count := S.frontage(k)
	for i in count:
		var z := 1.5*span+.14+(i-(count-1)*.5)*.93
		var p := Vector3(-1.26,-.92,z)
		if lit:
			for j in [-1,0,1]:
				c.box(beam,p+Vector3(-.39,-.21,j*.212),Vector3(.024,.79,.16),c.LIT)
			continue
		c.box(beam,p+Vector3(.146,-.87,0),Vector3(1.2,.12,.88),GILT)
		c.box(beam,p-UP*.21,Vector3(.76,1.22,.82),"16324a")
		for side in [-1,1]:
			c.box(beam,p+Vector3(-.388,-.21,side*.366),Vector3(.07,1.19,.07),GILT)
			c.box(beam,p+Vector3(.51,.32,side*.32),Vector3(.38,.11,.11),GILT)
		c.box(beam,p+UP*.406,Vector3(.88,.078,.88),GILT)
		for stripe in 5:
			var awning = c.box(beam,p+Vector3(-.446,.315,(stripe-2)*.168),Vector3(.32,.078,.168),COPPER if stripe%2==0 else "f1ce83")
			awning.rotation.z = .34
		c.drum(beam,p+UP*.53,.33,.17,SEA,.18,8)
		c.drum(beam,p+UP*.63,.14,.03,GILT,-1.,8)

const PULLEY := .29
const HANGER := Vector3(-1.,-.55,-PULLEY)

func counterweight(c,foot,axle,span: float,units: int) -> Dictionary:
	if not units: return {}
	var center := Vector3.BACK*span+HANGER
	c.box(axle,HANGER+Vector3(.39,.11,PULLEY*.5),Vector3(.16,.16,PULLEY+.12),SEA)
	c.box(axle,HANGER+Vector3(.39,0,0),Vector3(.16,.19,.13),GILT)
	var pin = c.drum(axle,HANGER+X*.135,.061,.63,GILT)
	pin.rotation.z = PI/2
	assert((axle.transform*pin.position).is_equal_approx(center+X*.135))
	var wheel = c.group(foot,center)
	var m := Metal.new()
	m.ring(.061,.107,0.,.24,Color(GILT),16)
	m.ring(.226,PULLEY,0.,.124,Color(COPPER),28)
	for side in [-1,1]: m.ring(.225,.31,side*.075,.026,Color(GILT),28)
	for i in 6: m.bar(i*TAU/6,.10,.232,.047,0.,.085,Color("83f4ef" if not i else GILT))
	m.attach(wheel,c.metal).rotation.z = PI/2
	var ballast := Metal.new()
	for i in units:
		ballast.disk(.178,-.15*i-.064,.128,Color(GILT),16,false)
		ballast.disk(.135,-.15*i-.139,.022,Color(SEA),16,false)
	var bob := ballast.attach(foot,c.metal)
	bob.position = center-Vector3.BACK*PULLEY
	var strands := []
	for side in [-1,1]:
		strands.append(c.drum(foot,center+Vector3.BACK*(side*PULLEY),.023,1.,GILT))
	return {"wheel":wheel,"bob":bob,"strands":strands,"travel":-1.}

func reeve(parts: Dictionary,travel: float):
	if parts.is_empty() or parts.travel==travel: return
	parts.travel = travel
	parts.wheel.rotation.x = -travel/PULLEY
	parts.bob.position.y = -.95-travel
	for i in 2:
		var rope: Node3D = parts.strands[i]
		var drop := .40+(travel if not i else S.RISE-travel)
		rope.scale.y = drop
		rope.position.y = HANGER.y-drop*.5

func add_span(map,s,n: int):
	var c = map.city
	var k: int = S.spans(s)[n].gear
	var p := end(s,n)
	var q := end(s,n+1)
	var shade: String = [COPPER,"21877d","544485"][k]
	var foot = c.group(root,p)
	foot.rotation.y = bearing(n)
	var beam = c.group(foot,Vector3.ZERO)
	var span := length_of(k)*.5
	var first = c.group(foot,Vector3.ZERO)
	rail(c,first,span-.47,shade)
	c.box(first,Vector3(0,-.385,span-.425),Vector3(.44,.12,.265),GILT)
	map.Batch.bake_upright(first,c.metal)
	var second = c.group(beam,Vector3.BACK*(span+.48))
	rail(c,second,span-.48,shade)
	pier(c,beam,Vector3.BACK*length_of(k),2.+.35*(n%3),shade)
	var nut = c.group(beam,Vector3.BACK*span-UP*.78)
	c.box(nut,Vector3(0,.155,.47),Vector3(.38,.3,.36),GILT)
	for side in [-1,1]:
		var post: Vector3 = X*(.61*side)
		c.box(nut,post*.77,Vector3(.23,.17,.15),shade)
		c.drum(nut,post,.108,.37,SEA)
		c.drum(nut,post,.117,.132,"80fff6")
	var units: int = S.spans(s)[n].get("weights",0)
	if units:
		c.box(nut,Vector3(-.84,-.17,0),Vector3(.42,.094,.10),GILT)
	arcade(c,beam,span,k,false)
	map.Batch.bake_upright(beam,c.metal)
	var lamps = c.group(beam,Vector3.ZERO)
	arcade(c,lamps,span,k,true)
	map.Batch.bake_upright(lamps,c.metal)
	var collar := Metal.new()
	collar.ring(.243,.39,0.,.35,Color(shade),20)
	for y in [-.19,.19]: collar.ring(.243,.406,y,.065,Color(GILT),20)
	collar.attach(beam,c.metal).position = Vector3.BACK*span-UP*.78
	var axle = c.group(foot,Vector3.BACK*length_of(k)*.5)
	var screw = lead_screw(c,foot,n)
	screw.position = Vector3.BACK*span
	# The travelling collar rides two guides so it cannot turn with
	# the lead screw. Both shafts terminate at the lower crosshead.
	c.box(axle,-UP*5.61,Vector3(1.46,.23,.28),shade)
	c.drum(axle,-UP*5.79,.191,.17,GILT,.29,12)
	c.drum(axle,-UP*5.97,.031,.22,"80fff6",.18,8)
	for side in [-1,1]:
		var post: Vector3 = X*(.61*side)
		c.box(axle,post*.80-UP*.33,Vector3(.46,.18,.26),SEA)
		c.drum(axle,post-UP*2.95,.049,5.2,GILT)
		c.drum(axle,post-UP*5.6,.122,.28,GILT)
		c.box(axle,post*.80-UP*.45,Vector3(.46,.06,.26),GILT)
	var bearing_ring := Metal.new()
	bearing_ring.ring(.247,.34,-.33,.16,Color(GILT),20)
	bearing_ring.attach(foot,c.metal).position = Vector3.BACK*span
	var tackle := counterweight(c,foot,axle,span,units)
	map.Batch.bake_upright(axle,c.metal)
	var drum = map.wheel(root,p.lerp(q,.5),S.TEETH[k],c.COPPER)
	# The wheel remains keyed to its shaft and witness after the
	# lower screw disengages at the upper stop.
	var spindle = c.group(drum,Vector3.ZERO)
	c.drum(spindle,UP*.02,S.TEETH[k]*.0045,.45,GILT)
	c.drum(spindle,UP*.29,.28,.16,GILT)
	c.drum(spindle,UP*.56,.18,.38,shade)
	c.drum(spindle,UP*.78,.25,.08,GILT)
	c.box(spindle,Vector3(0,.84,.14),Vector3(.082,.04,.21),"87fff0")
	map.Batch.bake_upright(spindle,c.metal)
	var out = map.wheel(root,q,32,c.BRASS)
	var cap = c.group(out,Vector3.ZERO)
	var rise := .32+.18*(n%3)
	c.drum(cap,Vector3.ZERO,.15,.41,GILT)
	c.drum(cap,UP*.25,.36,.16,GILT)
	c.drum(cap,UP*(.33+rise*.5),.27,rise,shade,.27,8)
	for j in 8:
		var vane = c.group(cap,Vector3.ZERO)
		vane.rotation.y = j*PI/4.
		c.box(vane,Vector3(0,.33+rise*.5,.272),Vector3(.083,rise*.75,.032),"83f4ef")
	c.drum(cap,UP*(.38+rise),.33,.10,GILT)
	c.drum(cap,UP*(.65+rise),.34,.44,shade,.05,8)
	c.drum(cap,UP*(.91+rise),.058,.08,GILT)
	map.Batch.bake_upright(cap,c.metal)
	decks.append({"rig":tackle,"units":units,"lamps":lamps,"drum":drum,"out":out,"foot":foot,"beam":beam,"screw":screw,"k":k})

func sync(map,s):
	var progress := S.beacon_progress(s)
	if progress<=0.:
		approach.fill(0.)
		if root: root.hide()
		return
	if not root: create(map)
	root.show()
	if progress<S.TRIAL_OPEN or not deployed:
		# Raise the support first. Each casting keeps its pitch radius.
		bed.scale.y = maxf(.001,smoothstep(0.,.15,progress))
		for i in 2:
			var rise := smoothstep(.15+.10*i,.25+.10*i,progress)
			inlet[i].visible = rise>0.
			inlet[i].get_child(0).scale.y = maxf(.001,rise)
		deployed = progress>=S.TRIAL_OPEN
	var last: float = map.yard.drive_phase
	for g in inlet:
		last = map.city.mesh_phase(PI/2,last,32,32)
		g.rotation.y = fmod(last,TAU)
	var line := S.spans(s)
	var mismatch := decks.size()>line.size()
	for j in mini(decks.size(),line.size()):
		if decks[j].k!=line[j].gear or decks[j].units!=line[j].get("weights",0): mismatch = true
	if mismatch:
		for d in decks:
			for obj in [d.foot,d.out,d.drum]: obj.queue_free()
		decks.clear()
	while decks.size()<line.size(): add_span(map,s,decks.size())
	for n in decks.size():
		var d: Dictionary = decks[n]
		var teeth: int = S.TEETH[d.k]
		# Keep the full idler phase. Dropping a turn on a 16- or 48-tooth
		# wheel would jump the 32-tooth output by half a turn.
		last = map.city.mesh_phase(bearing(n),last,32,teeth)
		d.drum.rotation.y = fmod(last,TAU)
		last = map.city.mesh_phase(bearing(n),last,teeth,32)
		d.out.visible = line[n].latched
		d.lamps.visible = d.out.visible and line[n].get("market",false)
		if d.out.visible: d.out.rotation.y = fmod(last,TAU)
		var lift := 1. if d.out.visible else S.fraction(s)
		reeve(d.rig,S.RISE*lift)
		d.beam.position.y = -S.RISE*(1.-lift)
		d.screw.rotation.y = fmod(-TAU*S.TURNS[n]*lift,TAU)
	drive_phase = last
	var choice := held if inside and held in range(3) else S.trial(s)
	if inside and held>=REFIT and preview and S.docked(s): choice = grip_at(map.pointer)
	if choice>=0 and line.size()==S.count(s) and line.size()<S.LOAD.size():
		if not samples:
			for teeth in S.TEETH: samples.append(map.wheel(root,Vector3.ZERO,teeth,map.city.COPPER))
		var angle := bearing(line.size())
		var wheel = samples[choice]
		wheel.position = end(s,line.size())+Vector3.BACK.rotated(UP,angle)*length_of(choice)*.5
		wheel.rotation.y = fmod(map.city.mesh_phase(angle,last,32,S.TEETH[choice]),TAU)
		for k in 3: samples[k].visible = k==choice
	else:
		for wheel in samples: wheel.hide()
	if progress>=1.:
		rig(map,s)
	else:
		# The fleet still owns the beacon meshes until all are seated.
		block.hide()
		cable.hide()
		for tie in braces: tie.hide()
		for i in 3:
			ships[i].hide()
			ropes[i].hide()

func card(i: int) -> Rect2:
	return Rect2(808,195+i*83,406,74)

func tow_ring(i: int) -> Vector2:
	return card(i).position+Vector2(364,37)

func fleet_grip(k: int) -> Rect2:
	return Rect2(card(k).position+Vector2(308,6),Vector2(91,62))

func grip_at(p: Vector2) -> int:
	for k in 3:
		if fleet_grip(k).has_point(p): return k
	return -1

# Include both the wait for brass and the slower tow. Never recommend
# a cheaper wheel based on its purchase price alone.
func trade_hint(s) -> int:
	if quotes.size()!=3 or alternate.size()!=3: return -1
	var best := -1
	var gain := 4.
	for k in 3:
		if s.brass>=S.price(s,k) or not is_finite(alternate[k].y): continue
		var saved: float = quotes[k].y-alternate[k].y
		if saved>gain and is_finite(saved):
			gain = saved
			best = k
	return best

func point(game,k: int,tip := false) -> Vector2:
	var s = game.state
	var n := S.count(s)
	var distance := length_of(k)*(1. if tip else .5)
	var p := root.global_position+end(s,n)+Vector3.BACK.rotated(UP,bearing(n))*distance
	if tip and S.working(s): p.y -= S.RISE*(1.-S.fraction(s))
	return game.screen_point(p)

func lift_button(hub: Vector2) -> Rect2:
	return Rect2(hub+Vector2(122,-21),Vector2(84,42))

func lift_hit(game,k: int,p: Vector2) -> bool:
	var hub := point(game,k)
	return hub.distance_to(p)<45 or lift_button(hub).has_point(p)

func press(game,p: Vector2) -> bool:
	if not inside: return false
	var s = game.state
	toast = ""
	seated = false
	dispatch = false
	trial_pull = false
	gathered = 0
	# A free drag stays free even if the last beacon seats mid-gesture.
	testing = not S.ready(s) or S.trial(s)>=0
	held = -1
	if wide: held = 9
	elif LINK.has_point(p): held = 8
	elif s.Rose.open(s) and game.north.lathe.LINK.has_point(p): held = 10
	elif S.count(s)==S.LOAD.size() and S.shops(s,false) and RETROFIT.has_point(p): held = 13
	elif S.count(s)<S.LOAD.size():
		if (S.docked(s) or S.handover(s)) and at_ship(game,p)>=0:
			held = REFIT+at_ship(game,p)
			refit_span = S.count(s)
			refit_roles = s.fleet.roles.duplicate()
			compare(s,0.)
			return true
		if S.spans(s).size()==S.count(s):
			if S.trial(s)>=0 and S.ready(s) and lift_hit(game,S.trial(s),p): held = 11
			for k in 3:
				if card(k).has_point(p):
					held = k
					trial_pull = not S.ready(s) and fleet_grip(k).has_point(p)
					dispatch = S.ready(s) and S.trial(s) in [-1,k] and fleet_grip(k).has_point(p)
					if dispatch: testing = false
		elif S.can_link(s) and (catches(game,0,p) or catches(game,2,p)):
			reverse = catches(game,2,p)
			held = 7
			crossed = 1
		elif hand_hit(game,p):
			held = HAND
			hand_span = S.count(s)
			pawl.reset_samples()
			pawl.slack = 0.
			pawl.sweep = 0.
			pawl.previous = hand_local(game,p)
			hand_shaft = s.shafts[4]
		elif S.working(s):
			for i in 3:
				if not card(i).has_point(p): continue
				if S.can_rerig(s,i,S.count(s)) and approach[i]>=.95:
					held = RERIG+i
					refit_span = S.count(s)
					refit_roles = s.fleet.roles.duplicate()
					rig_refresh = 0.
					compare(s,0.)
					break
				if S.spans(s).back().mask & (1<<i): continue
				held = i+3
				tow_span = S.count(s)
				if tow_ring(i).distance_to(p)<=31.:
					gathered = 1<<i
					last_pull = p
		elif card(0).has_point(p): held = 6
		elif card(1).has_point(p): held = 12
	return true

func release(game,p: Vector2):
	var s = game.state
	trace(game,p)
	var from := held
	held = -1
	if from==HAND:
		game.north.assist.timing.close_stroke()
		return
	var ok := false
	if from==10:
		if game.north.lathe.LINK.has_point(p): game.north.view_lathe(game,false)
		return
	if from==9:
		game.north.view_bridge(game,false)
		return
	if from==8:
		if LINK.has_point(p): game.north.view_yard(game,false)
		return
	if from==13:
		if RETROFIT.has_point(p):
			if S.retrofit(s):
				game.play_sound(game.SEAT,-6.)
				game.save()
			else: toast = "Save more brass to open the shops"
		return
	if from<0 or S.count(s)>=S.LOAD.size(): return
	if from in range(RERIG,RERIG+3):
		var ship := from-RERIG
		if catches(game,ship,p) and S.can_rerig(s,ship,refit_span):
			ok = S.rerig(s,ship,refit_span,refit_roles)
			if not ok: toast = "Trade would stall the hoist   •   Lift kept" if refit_roles==s.fleet.roles else "Fleet changed   •   Choose a ship again"
		rig_quote = {}
	elif from>=REFIT:
		preview = null
		var ship := from-REFIT
		if refit_span==S.count(s) and refit_roles==s.fleet.roles:
			if at_ship(game,p)==ship: ok = S.refit(s,ship,refit_span)
			elif S.docked(s):
				var k := grip_at(p)
				if k>=0:
					ok = S.refit_launch(s,ship,refit_span,k)
					if not ok: toast = "No refit   •   Check the gear price and tow load"
		compare(s,0.)
	elif from==11:
		var k := S.trial(s)
		if k>=0 and lift_hit(game,k,p):
			ok = S.place(s,k,S.Launch.FLEET if S.trial_tow(s) else S.Launch.SOLO)
			if not ok: toast = "Save more brass or refit a ship for Trade"
	elif from==7:
		if crossed==3 and catches(game,ship_at(2),p): ok = S.link(s)
	elif from<3:
		for wheel in samples: wheel.hide()
		var distance := p.distance_to(point(game,from))
		var outer := p.distance_to(point(game,from,true))
		var recall := seated and outer<42 and outer<distance
		if recall or distance<60:
			var launch := S.Launch.FLEET if dispatch else (S.Launch.RECALL if recall else S.Launch.SOLO)
			ok = S.fit(s,from,trial_pull) if testing else S.place(s,from,launch)
			if not ok: toast = "Save more brass or refit a ship for Trade"
	elif S.spans(s).size()>S.count(s):
		var k: int = S.spans(s).back().gear
		if p.distance_to(point(game,k,true))<65:
			if from in [6,12]:
				ok = S.latch(s,from==12)
				if not ok: toast = "Save more brass or fit the free output"
				if ok: game.north.view_bridge(game,S.count(s)==S.LOAD.size())
			elif tow_span==S.count(s):
				ok = S.attach(s,gathered,true) if gathered else S.tow(s,from-3)
	if ok:
		game.play_sound(game.SEAT,-6.)
		game.save()

func target(h,p: Vector2,label: String):
	h.draw_circle(p,25,h.INK)
	h.ring(p,27,h.GOLD)
	h.label(p.x-34,p.y+6,label,17,h.WHITE,true,68)

func estimate(n: int,rpm: float,remaining := 1.) -> String:
	return "~%ds"%maxi(1,ceili(60.*S.TURNS[n]*remaining/rpm)) if rpm>.01 else "stall"

func link_guide(h,help: String) -> String:
	var game = h.game
	for j in 3:
		var i := ship_at(j)
		var eyelet := eye(game,i)
		var done := held==7 and j<crossed
		h.ring(eyelet,15 if done else 19,h.MINT if done else h.GOLD)
	if held==7:
		var start := eye(game,ship_at(crossed-1))
		if crossed<3:
			var end := eye(game,ship_at(crossed))
			game.north.arrow(h,start.move_toward(end,19),end.move_toward(start,25),h.MINT,false)
			help = "Pass through the middle beacon" if crossed==1 else "Drag to the last beacon"
		else:
			help = "Release to link all three ships" if catches(game,ship_at(2),game.north.pointer) else "Return to the last beacon or release to cancel"
	if held!=7:
		for side in [0,1]:
			var start := eye(game,side)
			var end := eye(game,side+1)
			if start.distance_to(end)>65:
				game.north.arrow(h,start.move_toward(end,23),end.move_toward(start,27),h.MINT,false)
	return help

# The far bearing has no drive until the pier rises and its output
# is fitted. Show a stationary pitch circle at its eventual seat.
func span_guide(h,k: int,show_seat: bool):
	var game = h.game
	var s = game.state
	var n := S.count(s)
	var start := root.global_position+end(s,n)
	var finish := start+Vector3.BACK.rotated(UP,bearing(n))*length_of(k)
	var a: Vector2 = game.screen_point(start)
	var b: Vector2 = game.screen_point(finish)
	var clear := Rect2(20,108,745,581)
	if not clear.has_point(a) or not clear.has_point(b) or a.distance_to(b)<90: return
	var x: Vector2 = (game.screen_point(finish+X)-b)*1.6
	var z: Vector2 = (game.screen_point(finish+Vector3.BACK)-b)*1.6
	var radius := maxf(x.length(),z.length())
	if show_seat and clear.grow(-radius).has_point(b):
		var outline := PackedVector2Array()
		for j in 65:
			var angle := TAU*j/64
			outline.append(b+x*cos(angle)+z*sin(angle))
		h.draw_colored_polygon(outline,Color(h.INK,.55))
		for i in 32:
			h.draw_line(outline[i*2],outline[i*2+1],h.MINT,2,true)
		if radius>=45:
			h.label(b.x-40,b.y-3,"Output",15,h.MINT,true,80)
			h.label(b.x-40,b.y+15,"32 teeth",13,h.WHITE,false,80)
		elif radius>=20: h.label(b.x-18,b.y+5,"32",15,h.MINT,true,36)
	var y := maxf(a.y,b.y)+radius*maxf(1.,S.TEETH[k]/32.)+36.
	if y>665: return
	var middle := (a.x+b.x)*.5
	if absf(a.x-b.x)<120 or middle<95 or middle>695: return
	for p in [a,b]:
		var anchor := Vector2(p.x,y)
		h.draw_dashed_line(p+Vector2.DOWN*(radius+4),anchor,h.FAINT,1.,5.,true,true)
		h.draw_line(anchor+Vector2.UP*6,anchor+Vector2.DOWN*6,h.MINT,2,true)
	h.draw_line(Vector2(a.x,y),Vector2(b.x,y),h.MINT,1.,true)
	h.panel(middle-57,y-16,114,32,h.INK,h.MINT,10)
	h.label(middle-57,y+5,"Span  %.1f"%length_of(k),16,h.MINT,true,114)

func income(h,shops: int,unit: float) -> String:
	return "%d %s   •   +%s brass/turn"%[shops,"shop" if shops==1 else "shops",h.amount(roundf(unit*shops))]

func reduction_hint(s) -> String:
	if s.couplings[4]==1 or not S.working(s): return ""
	var current: Vector2 = s.North.forecast(s,s.couplings[4])
	var low: Vector2 = s.North.forecast(s,1)
	if low.y<=current.y*1.25: return ""
	return "Reduction [1]   •   %.1f N·m max   •   Keep all ship roles"%low.x

func rig_hint(h,n: int,load: float) -> Array:
	var g = h.game
	var i := held-RERIG
	if not rig_quote or refit_span!=n or refit_roles!=g.state.fleet.roles:
		return ["Tow changed","Release to cancel"]
	var q := rig_quote
	var dest := balloon(g,i)
	var p: Vector2 = g.north.pointer
	var on := catches(g,i,p)
	var tint: Color = (h.MINT if q.role else h.GOLD) if q.safe else h.CORAL
	h.ring(dest,47,tint)
	var start := Vector2(790,card(i).get_center().y)
	if p.x<780: g.north.arrow(h,start,dest.move_toward(start,49.) if on else p,tint,false)
	var before: String = h.duration_text(q.before) if is_finite(q.before) else "stall"
	var after: String = h.duration_text(q.after) if is_finite(q.after) else "stall"
	var title := "Ship %d   •   %.1f → %.1f N·m   •   %s → %s"%[i+1,load,q.load,before,after]
	var action := "Release for " if on else "Drag to balloon for "
	if not q.safe: return [title,"Trade would stall the hoist   •   Release to keep Lift"]
	var money: String = ("+" if q.income>=0. else "−")+h.amount(absf(q.income))
	return [title,action+("Trade" if q.role else "Lift")+"   •   Motor %+.1f N·m   •   %s / turn"%[q.motor,money]]

func overlay(h) -> Array:
	var game = h.game
	var s = game.state
	var n := S.count(s)
	var line := S.spans(s)
	var title := "Skyway   •   %d / 12 spans"%n
	var help := "Press V to inspect the entire skyway"
	var unit: float = s.North.trade_gain(s,S.SHOP_TRADE)
	var earned := income(h,S.shops(s),unit)
	if wide: return [title+"   •   "+earned,"Click the skyway or press V to return"]
	h.panel(784,113,456,550,h.PANEL,h.EDGE,20)
	h.label(812,156,title,26,h.WHITE,true)
	h.panel(810,595,399,50,h.INK,h.MINT,12)
	if S.ready(s): h.label(810,627,"Silk fleet   •   Refit ships",18,h.MINT,true,399)
	var dock := S.docked(s) or S.handover(s)
	var choosing := dock and held>=REFIT
	var live = s
	if choosing and preview: s = preview
	var timed: bool = dock and quotes.size()==3 and not key.is_empty() and key[2]==(held-REFIT if choosing else -1)
	var offer := grip_at(game.north.pointer) if choosing and S.docked(live) and preview else -1
	var hint := trade_hint(live) if timed and held<0 and S.docked(live) else -1
	var lift: int = s.fleet.roles.count(0)
	var trade: int = s.fleet.roles.count(1)
	var summary := "%d Lift   •   %d Trade   •   %d%% off gears"%[lift,trade,trade*20]
	if held in range(RERIG,RERIG+3) and rig_quote and refit_span==n and refit_roles==s.fleet.roles:
		summary = "Gear discount   •   %d%% → %d%%"%[trade*20,(trade+(1 if rig_quote.role else -1))*20]
	h.label(798,546,summary,17,h.GOLD,false,424)
	var waiting := not S.ready(s)
	var test := S.trial(s)
	var note := "Refit ships for more torque or lower prices"
	if n==2: note = "Finish Parapet to refit ships here"
	if dock:
		note = "Fleet time includes the wait for brass"
		if S.handover(s): note = "Ship roles carry over to the Rose lathe"
		if choosing and preview:
			var torque: float = s.stall_torque()-live.stall_torque()
			var trade_gain: float = s.yield_per_turn()-live.yield_per_turn()
			note = "%+.1f N·m at motor   •   %+.0f brass / turn"%[torque,trade_gain]
		for i in 3:
			if approach[i]<.95: continue
			var pos := balloon(game,i)
			var tint: Color = h.MINT if s.fleet.roles[i] else h.GOLD
			var active := held==REFIT+i
			if active or (hint>=0 and i==live.fleet.roles.find(0)) or pos.distance_to(game.north.pointer)<44: h.ring(pos,43,tint)
			h.panel(pos.x-40,pos.y-75,80,27,h.INK,tint,11)
			h.label(pos.x-40,pos.y-55,"Trade" if s.fleet.roles[i] else "Lift",16,tint,true,80)
	if waiting:
		var source_name := "Beacon %d"%(s.fleet.lead_beacon+1) if s.fleet.has("lead_beacon") else "Last beacon"
		note = "%s   %d%%   •   Estimates use current motor"%[source_name,floori(S.beacon_progress(s)*100.)]
		h.label(810,627,"← Silk fleet   •   Check beacons",18,h.MINT,true,399)
	if hand_ready(game): hand_guide(h)
	else: h.label(798,572,note,15,h.FAINT,false,424)
	if n==S.LOAD.size():
		h.panel(808,452,406,61,h.INK,h.GOLD,13)
		h.label(808,490,"Rose lathe   →",21,h.GOLD,true,406)
		h.label(798,285,"The causeway is turning",24,h.GOLD,true,424)
		h.label(798,326,"All twelve spans share the Harbor drive",17,h.WHITE,false,424)
		h.label(798,354,earned,18,h.MINT,false,424)
		var closed := S.shops(s,false)
		if closed:
			h.panel(808,370,406,68,h.INK,h.GOLD,12)
			h.label(808,397,"Open remaining shops   •   %s brass"%h.amount(closed*S.SHOP_PRICE),17,h.GOLD,true,406)
			h.label(808,422,income(h,closed,unit),16,h.MINT,false,406)
		return [title,toast if toast else help]
	var span_name: String = S.NAMES[n]+"   •   "
	if line.size()==n:
		var trained := S.trained(s)
		title = span_name+"Drag a wheel onto the bearing"
		var prepared := S.prepared(s)
		var mode := "Linked" if prepared else "Tow 3"
		help = "Drag a gear for solo or its %s grip to bring the fleet"%mode
		for k in 3:
			var y := card(k).position.y
			var f := S.forecast(s,k,0)
			var fleet := S.fleet_forecast(s,k)
			var price := S.price(s,k)
			h.panel(808,y,406,74,h.INK,h.GOLD if held==k or test==k else h.EDGE,12)
			h.cog(Vector2(844,y+37),13+k*4,h.GOLD)
			h.label(874,y+18,"%d teeth   •   %s brass"%[S.TEETH[k],h.amount(price)],17,h.WHITE if live.brass>=price else h.CORAL,true)
			var reward := income(h,S.frontage(k),unit)
			if n+1<S.LOAD.size():
				reward = "Next −%d%% or +%s brass/turn"%[roundi(S.frontage(k)*S.SUPPORT*100),h.amount(roundf(S.frontage(k)*unit))]
			h.label(874,y+35,reward,14,h.MINT)
			h.label(874,y+52,"Solo   •   %.1f / %.1f N·m   •   %s"%[f.x,f.y,estimate(n,f.z)],15,h.WHITE if f.z else h.CORAL)
			var demand := "Fleet   •   %.1f / %.1f N·m"%[fleet.x,fleet.y]
			if timed and quotes[k].x>0. and live.brass<price:
				demand = ("Wait ~%ds"%ceili(quotes[k].x) if is_finite(quotes[k].x) else "No income")+"   •   %.1f N·m"%fleet.x
			h.label(874,y+68,demand,15,h.MINT if fleet.z else h.CORAL)
			var grip := fleet_grip(k)
			var enabled := waiting or test in [-1,k]
			var selected := test==k and S.trial_tow(s)
			var focus := enabled and (offer==k or (held==k and (dispatch or trial_pull)) or (held<0 and (grip.has_point(game.north.pointer) or selected)))
			var tint: Color = h.MINT if fleet.z and (offer!=k or live.brass>=price) else h.CORAL
			if enabled: h.panel(grip.position.x,grip.position.y,grip.size.x,grip.size.y,tint if focus else h.PANEL,tint,10)
			h.label(grip.position.x,y+31,mode,16,h.INK if focus else tint,true,grip.size.x)
			var total := estimate(n,fleet.z)
			if dock: total = ("~%ds"%ceili(quotes[k].y) if is_finite(quotes[k].y) else "stall") if timed else "…"
			h.label(grip.position.x,y+53,total,16,h.INK if focus else tint,false,grip.size.x)
		var choice := held if held in range(3) else (offer if offer>=0 else (test if test>=0 else 1))
		var hub := point(game,choice)
		var tip := point(game,choice,true)
		var guided := trained and held in range(3) and seated and not dispatch
		if held in range(3) or test>=0: span_guide(h,choice,not guided and (waiting or held in range(3)))
		var pulling := guided and tip.distance_to(game.north.pointer)<42 and tip.distance_to(game.north.pointer)<hub.distance_to(game.north.pointer)
		if held in range(3):
			var v := S.fleet_forecast(s,choice) if pulling or dispatch or trial_pull else S.forecast(s,choice,0)
			title = "%s   •   %.1f / %.1f N·m   •   %.1f rpm   •   %s"%[mode if pulling or dispatch or trial_pull else "Solo",v.x,v.y,v.z,estimate(n,v.z)]
			if dispatch:
				help = "Drop on the bearing with all three ships   •   Link the balloons in flight"
				if prepared: help = "Drop on the bearing   •   Trained crews will secure the harness"
			if guided:
				help = "Release on the gear for solo or on the teal hook for all three ships"
				h.draw_dashed_line(hub.move_toward(tip,28),tip,h.MINT,3,7,true,true)
				h.draw_circle(tip,26,h.INK)
				h.ring(tip,28,h.GOLD if pulling else h.MINT)
				h.label(tip.x-27,tip.y+6,"Tow",16,h.MINT,true,54)
			if not (pulling or dispatch or trial_pull or testing or waiting) and test<0:
				var assisted := S.fleet_forecast(s,choice)
				if assisted.z>0 and (not v.z or assisted.z>v.z*2):
					var grip := fleet_grip(choice)
					h.draw_rect(grip.grow(2),h.GOLD,false,2,true)
					help = "Start from %s   •   Load %.1f → %.1f N·m"%[mode,v.x,assisted.x]
					if trained: help = "Drag through the hub to Tow   •   Load %.1f → %.1f N·m"%[v.x,assisted.x]
		if testing and held in range(3):
			help = "Drop on the hub   •   Free solo trial"
			if trial_pull: help = "Drop on the hub   •   Free fleet trial   •   Hoist idle"
		elif waiting or (test>=0 and not (dispatch and held in range(3))):
			if held not in range(3):
				var rpm: float = s.speed*s.ratio(s.drive)*s.gearing(s.couplings[4])*S.ratio(choice)*60./TAU
				title = "Try a wheel on the bearing" if test<0 else "%d teeth   •   %.1f rpm   •   Hoist idle"%[S.TEETH[choice],rpm]
			help = "Try wheels for free   •   The hoist unlocks when all three beacons seat"
			if not waiting:
				help = "Tap Lift for solo or drag %s to the hub   •   %s brass"%[mode,h.amount(S.price(s,test))]
				if S.trial_tow(s): help = "Tap Tow for %s brass   •   Refit the wheel for solo"%h.amount(S.price(s,test))
		if test>=0 and held not in range(3):
			if not waiting:
				var button := lift_button(hub)
				h.draw_line(hub+Vector2(14,0),button.get_center(),h.GOLD,2,true)
				h.ring(hub,14,h.GOLD)
				h.panel(button.position.x,button.position.y,84,42,h.INK,h.GOLD,12)
				h.label(button.position.x,hub.y+6,"Tow" if S.trial_tow(s) else "Lift",18,h.GOLD,true,84)
		elif testing and held in range(3):
			h.ring(hub,16,h.MINT)
		else:
			target(h,hub,str(S.TEETH[choice]) if held in range(3) or offer>=0 else "+")
		var load_text := "%d turns   •   %.0f N·m at drum   •   Estimated time"%[S.TURNS[n],S.LOAD[n]]
		if S.ballast(s):
			load_text = "%d turns   •   Counterweight   %.1f → %.1f N·m"%[S.TURNS[n],S.LOAD[n],S.effort(s,1,0)]
		h.label(798,473,load_text,16,h.WHITE,false,424)
		if offer>=0 and timed and alternate.size()==3:
			var before: String = h.duration_text(alternate[offer].y) if is_finite(alternate[offer].y) else "stall"
			var after: String = h.duration_text(quotes[offer].y) if is_finite(quotes[offer].y) else "stall"
			var faster: bool = quotes[offer].y<alternate[offer].y
			h.label(798,501,"Wait + tow   •   "+before+" → "+after,16,h.MINT if faster else h.GOLD,false,424)
		elif waiting:
			var lesson := "Drag a wheel for solo or its %s grip for fleet"%mode
			if test>=0:
				lesson = "Solo planned   •   Drag %s to plan a tow"%mode
				if S.trial_tow(s): lesson = "Fleet planned   •   Drag a wheel for solo"
			h.label(798,501,lesson,15,h.MINT,false,424)
		elif test>=0:
			var stored := "Fleet tow" if S.trial_tow(s) else "Solo lift"
			h.label(798,501,"%s ready   •   Tap the hub to pay and start"%stored,15,h.MINT,false,424)
		else:
			var tip_text := "Link three ships in flight to teach the harness"
			if trained: tip_text = "Harness learned   •   Linked calls all three ships"
			elif prepared: tip_text = "Three trained docks   •   Harness ready on launch"
			if dock: tip_text = "Hold a ship to compare Lift and Trade"
			if choosing: tip_text = "Preview only   •   No brass spent"
			h.label(798,501,tip_text,16,h.MINT,false,424)
		if choosing:
			var ship := held-REFIT
			title = "Ship %d   •   "%(ship+1)+("Trade → Lift   •   Stronger tow" if live.fleet.roles[ship] else "Lift → Trade   •   Lower prices")
			help = "Release on ship for free or drag to "+mode+" to refit and launch"
			if not S.docked(live): help = "Release on ship to refit for free   •   Slide away to cancel"
			if offer>=0:
				var fee := S.price(s,offer)
				var pull := S.fleet_forecast(s,offer)
				title = "%d teeth   •   %s brass   •   %.1f needed   •   %.1f N·m max"%[S.TEETH[offer],h.amount(fee),pull.x,pull.y]
				help = "Release to refit and tow   •   Pull away to cancel"
				if pull.z<=0: help = "Stall   •   Try Torque [X] or a larger wheel"
				elif live.brass<fee: help = "Need %s more brass   •   Release on ship to refit only"%h.amount(fee-live.brass)
			elif game.north.pointer.x<740 and at_ship(game,game.north.pointer)!=ship:
				var pos := balloon(game,ship)
				var cursor: Vector2 = game.north.pointer
				if pos.distance_to(cursor)>60: game.north.arrow(h,pos.move_toward(cursor,44),cursor,h.MINT,false)
		elif hint>=0:
			var gain: float = quotes[hint].y-alternate[hint].y
			help = "Hold the ringed ship   •   Trade saves ~%ds on %d teeth"%[roundi(gain),S.TEETH[hint]]
		elif dock and held<0 and s.brass<S.price(s,2) and lift:
			help = "Hold a Lift ship to preview cheaper gears"
	elif S.working(s):
		var a: Dictionary = line.back()
		# Manual overrides last until the next cam. Compare this lift with
		# the actual engaged drum, even when the governor prefers another.
		var steady: Vector2 = s.North.forecast(s,s.couplings[4])
		var f := Vector3(s.North.cam_load(s),steady.x,steady.y*S.ratio(a.gear))
		var p := point(game,a.gear,true)
		target(h,p,"%d%%"%int(S.fraction(s)*100.))
		var left := 1.-S.fraction(s)
		if a.mask!=7:
			var ready := S.prepared(s)
			var fleet := S.fleet_forecast(s,a.gear)
			title = "%s%s   •   %s %s"%[span_name,estimate(n,f.z,left),"Linked" if ready else "Tow 3",estimate(n,fleet.z,left)]
			help = "Sweep the numbered rings, then drag to the pier to tow together"
			if a.mask in [3,5,6]: help = "Drag the last numbered ring to the pier to complete the tow"
			if held in range(3,6):
				var mask: int = a.mask | (gathered if gathered else 1<<(held-3))
				var secure: bool = gathered and mask==7 and ready
				var after := S.linked(s,a.gear) if secure else S.project(s,a.gear,S.effort(s,a.gear,mask))
				title = "%.1f → %.1f N·m   •   %s → %s"%[f.x,after.x,estimate(n,f.z,left),estimate(n,after.z,left)]
				help = "Release at the pier to tow   •   Pull away to cancel"
				if secure: help = "Release at the pier to tow with the learned harness"
				elif gathered and mask!=7: help = "Collect another ring or release at the pier to tow"
				elif not after.z: help = "Still stalled   •   Try Torque [X] and Reduction [1]"
		elif S.can_link(s):
			var linked := S.linked(s,a.gear)
			title = "Join the lines   •   %s   •   Linked %s"%[estimate(n,f.z,left),estimate(n,linked.z,left)]
			help = "Start at either end and drag through all three beacons to cut load by 58%"
			if held not in range(RERIG,RERIG+3): help = link_guide(h,help)
		elif a.harness:
			title = span_name+("Fleet linked   •   "+estimate(n,f.z,left)+" left" if f.z else "Fleet linked   •   Stalled")
			help = "Fit the output wheel when the pier reaches the top" if f.z else "Try Torque [X] and Reduction [1]"
		for i in 3:
			var tied: bool = a.mask & (1<<i) != 0
			var y := card(i).position.y
			var role: int = s.fleet.roles[i]
			var tint: Color = h.MINT if role else h.GOLD
			h.panel(808,y,406,74,h.INK,tint if not tied else h.EDGE,12)
			h.label(832,y+29,"Ship %d   •   %s"%[i+1,"Trade" if role else "Lift"],19,tint,true)
			var label := "Linked" if a.harness else "Towing"
			var selected := held in range(3,6) and bool(gathered & (1<<i))
			if selected:
				label = "Ready   •   −12% remaining load" if role else "Ready   •   −30% remaining load"
			elif not tied:
				var next := S.project(s,a.gear,S.effort(s,a.gear,a.mask | (1<<i)))
				label = "Tow   •   %.1f N·m   •   %.1f rpm   •   %s"%[next.x,next.z,estimate(n,next.z,left)]
			h.label(832,y+55,label,16,h.WHITE)
			if tied and n>=3 and approach[i]>=.95:
				var color: Color = h.GOLD if role else h.MINT
				h.panel(1058,y+11,142,52,h.PANEL,color,10)
				h.label(1058,y+32,"Drag for Lift" if role else "Drag for Trade",16,color,true,142)
				h.label(1058,y+52,"Motor +3.2 N·m" if role else "+20% discount",14,h.WHITE,false,142)
			if not tied:
				var ring := tow_ring(i)
				if i and selected and gathered & (1<<(i-1)):
					h.draw_line(ring+Vector2.UP*25,tow_ring(i-1)+Vector2.DOWN*25,h.GOLD,4,true)
				h.draw_circle(ring,24,h.GOLD if selected else h.PANEL)
				h.ring(ring,25,h.GOLD if selected else h.MINT)
				h.label(ring.x-20,ring.y+6,str(i+1),18,h.INK if selected else h.WHITE,true,40)
		if held in range(RERIG,RERIG+3):
			var q := rig_quote
			if q and refit_span==n and refit_roles==s.fleet.roles:
				h.label(798,473,"Now   •   %.1f needed   /   %.1f N·m max"%[f.x,f.y],17,h.MINT if f.z else h.CORAL,false,424)
				h.label(798,505,"After   •   %.1f needed   /   %.1f N·m max"%[q.load,q.capacity],17,h.MINT if q.capacity>q.load else h.CORAL,false,424)
			return rig_hint(h,n,f.x)
		var rpm := S.hoist_rpm(s)
		h.label(798,473,"%.1f needed   •   %.1f N·m max   •   %.1f rpm"%[f.x,f.y,rpm],17,h.MINT if f.z else h.CORAL,false,424)
		var detail := "%.1f turns left   •   %.1f rpm steady"%[S.TURNS[n]*left,f.z]
		if S.ballast(s): detail += "   •   Weight −%d%%"%roundi(100*S.SUPPORT*S.ballast(s))
		h.label(798,503,detail,15,h.FAINT,false,424)
		if held<0 and a.harness:
			var shift := reduction_hint(s)
			if shift: help = shift
			elif not f.z and n>=3 and s.couplings[4]:
				var i: int = s.fleet.roles.find(1)
				if i>=0: help = "Drag Lift from row %d onto its balloon   •   +3.2 N·m at motor"%(i+1)
	else:
		title = span_name+"Connect the next axle"
		help = "Drag either output onto the outer pier"
		target(h,point(game,line.back().gear,true),"32")
		h.panel(808,195,406,74,h.INK,h.GOLD,12)
		h.cog(Vector2(850,232),21,h.GOLD)
		var stalls := S.frontage(line.back().gear)
		if n+1<S.LOAD.size():
			h.label(891,226,"Counterweight   •   Free",19,h.WHITE,true)
			h.label(891,251,"%s   •   %d%% less load"%[S.NAMES[n+1],roundi(stalls*S.SUPPORT*100)],16,h.GOLD)
		else:
			h.label(891,239,"32 teeth   •   Free output",20,h.WHITE,true)
		var fee := stalls*S.SHOP_PRICE
		h.panel(808,278,406,74,h.INK,h.MINT,12)
		h.cog(Vector2(850,315),21,h.MINT)
		h.label(891,309,"Market output   •   %s brass"%h.amount(fee),17,h.WHITE if s.brass>=fee else h.CORAL,true)
		h.label(891,333,income(h,stalls,unit),16,h.MINT)
		h.label(798,382,"Both restore line speed with 32 teeth",17,h.WHITE,false,424)
		h.label(798,407,"Open skipped shops later at the terminus",16,h.FAINT,false,424)
		if S.handover(s):
			h.label(798,455,"Hold a ship to refit before the lathe",17,h.MINT,true,424)
			if choosing:
				title = "Refit ship %d for %s"%[held-REFIT+1,"Trade" if live.fleet.roles[held-REFIT]==0 else "Lift"]
				help = "Release on the ship to refit for free   •   Slide away to cancel"
		if S.moored(s):
			if S.can_link(s):
				title = "Link the ships or fit the output wheel to continue"
				help = link_guide(h,"Drag through the three beacons before fitting the wheel")
				h.label(798,448,"Link now for 58% less load on future tows",18,h.MINT,true,424)
			else:
				h.label(798,448,"Harness learned   •   Linked on the next span",17,h.MINT,true,424)
	if (held in range(7) or held==12) and game.north.pointer.x<775:
		var drag: Vector2 = game.north.pointer
		var origin := Vector2(788,card(1 if held==12 else held%3).get_center().y)
		if held<3:
			var hub := point(game,held)
			if drag.distance_to(hub)<60 or seated: return [title,help]
		else:
			var pier := point(game,line.back().gear,true)
			if drag.distance_to(pier)<65: drag = pier.move_toward(origin,32)
		if held in range(3,6) and gathered and S.working(s):
			for i in 3:
				if gathered & (1<<i): h.draw_line(Vector2(810,tow_ring(i).y),origin,h.GOLD,3,true)
		game.north.arrow(h,origin,drag)
	return [title,toast if toast else help]
