extends RefCounted
## The three planet axes follow the carrier. Both input angles are
## measured at the last wheel of the train from Harbor.
const A = preload("res://aerostat.gd")
const Metal = preload("res://metalwork.gd")
const UP := Vector3.UP
const Z := Vector3.BACK
const ARM := 4.56
const BEARING := .41
const LEVEL := 1.32
const GOLD := Color("f1b75a")
const SEA := Color("10505d")
const DARK := Color("11243c")
const MARK := Color("74faff")
const TINT := [Color("c14429"),Color("087f93")]
var base: Node3D
var fixed := []
var drive_phase := 0.
var sun: Node3D
var ring: Node3D
var carrier: Node3D
var planets := []
var docks := []
var stays := []
var coils := []
var rig := {}
var reached := false
var pulling := false
var inward := false
var pull_start := Vector2.ZERO
var pickup := {}
var hub_drop := false
var pin_drop := false
var fittings := []
var weights := []
var stock := {}
var inside := false
var overlook := false
var held := -1
const COMPARE := 11
var choice := -1
var booking := false
var grip := -1
var threaded := -1
var stage_at_pickup := -1
var loaded := [-1,-1,-1]
var through_row := false
var previous := Vector2.ZERO

static func origin() -> Vector3:
	return preload("res://mill.gd").origin()+Z.rotated(UP,BEARING)*9.6

# Reverse the two involute flanks for an internal tooth. The material
# occupies what would be the gap in a positive spur wheel. Allow the
# same pitch backlash on both sets of teeth.
static func profile() -> PackedVector3Array:
	var m := Metal.new()
	var points := PackedVector3Array()
	for j in A.RING:
		for side in [-1,1]:
			for k in 10:
				var r := 2.90+.025*(k if side==1 else 9-k)
				var width := (PI-.07)/A.RING-Metal.half_width(A.RING,3.,r)
				points.append(m.radial(TAU*j/A.RING+side*width,r))
	return points

static func annulus() -> ArrayMesh:
	var m := Metal.new(true)
	var points := profile()
	for j in points.size():
		var a := points[j-1]
		var b := points[j]
		var outer := 3.29
		var c := a.normalized()*outer
		var d := b.normalized()*outer
		var lift := UP*.075
		m.quad(a-lift,b-lift,b+lift,a+lift,GOLD.darkened(.28))
		m.quad(a+lift,b+lift,d+lift,c+lift,GOLD)
		m.quad(c+lift,d+lift,d-lift,c-lift,SEA)
	m.ring(3.15,3.27,.103,.056,SEA,120)
	for k in 60:
		m.bar(k*TAU/60,3.16,3.26,.053,.147,.032,MARK if k%5==0 else GOLD)
	m.bar(0,3.10,3.28,.13,.182,.038,MARK)
	return m.bake()

# Local +Z runs along the guide rod. The wire ends inside both collars.
# One shared casting keeps the radius constant as the pitch changes.
const SEAT := 2.40
const TRAVEL := 1.27
const AXIS := .59
const WINDINGS := 9

func coil_mesh() -> Metal:
	var wire := Metal.new()
	var prev := PackedVector3Array()
	for j in WINDINGS*12+1:
		var a := TAU*j/12.
		var radial := Vector3(cos(a),sin(a),0.)
		var center := Z*(float(j)/(WINDINGS*12))+radial*.114
		var ring := PackedVector3Array()
		for k in 6:
			var b := k*TAU/6
			ring.append(center+(radial*cos(b)+Z*sin(b))*.026)
		if j:
			for k in 6:
				wire.quad(prev[k],prev[(k+1)%6],ring[(k+1)%6],ring[k],MARK)
		prev = ring
	return wire

func build(map):
	var c = map.city
	base = c.group(map,origin())
	var line = c.group(base,Vector3.ZERO)
	line.rotation.y = BEARING
	c.box(line,Vector3(0,-.49,-4.24),Vector3(1.17,.28,6.2),"143b52")
	for side in [-1,1]:
		c.box(line,Vector3(.57*side,-.32,-4.24),Vector3(.092,.06,6.2),"ebaf5f")
	for j in 3:
		var p := Z*(j-2)*3.2
		fixed.append(map.wheel(base,p.rotated(UP,BEARING),32,c.COPPER if j%2==0 else c.BRASS))
		c.drum(line,p-UP*.22,.25,.26,"cb8239")
		if j<2:
			c.drum(line,p-UP*.97,.41,.68,"164966")
			c.drum(line,p-UP*1.31,.50,.10,"d58e38")
	c.drum(line,UP*.37,.18,.7,"f3b864")
	map.Batch.bake_upright(line,c.metal)
	var bed := Metal.new(true)
	bed.shell([[1.6,.30,DARK],[2.65,.53,SEA],[2.73,.61,GOLD],[3.26,.77,DARK],
		[3.37,.84,GOLD],[3.37,1.04,SEA],[3.36,1.10,GOLD]],72)
	bed.disk(3.36,1.115,.03,DARK,72,true)
	bed.ring(3.18,3.22,1.1875,.115,GOLD,72)
	bed.ring(0.,.26,1.17,.08,GOLD,16)
	for j in 72:
		bed.bar(TAU*j/72,3.35,3.405,.07,.94,.21,GOLD if j%3==0 else MARK)
	for k in 24:
		var t := k*TAU/24
		bed.bar(t,1.49,2.69,.04,1.14,.02,SEA,.28)
		bed.bar(t,1.28,1.44,.08,1.14,.02,GOLD)
		bed.bar(t,2.70,2.83,.06,1.14,.02,GOLD)
	bed.ring(1.44,1.49,1.14,.02,SEA,72)
	bed.ring(2.67,2.70,1.14,.02,SEA,72)
	bed.attach(base,c.metal)
	sun = map.wheel(base,UP*LEVEL,A.SUN,c.BRASS)
	ring = c.group(base,UP*LEVEL)
	var rim := MeshInstance3D.new()
	rim.mesh = annulus()
	rim.material_override = c.metal
	ring.add_child(rim)
	carrier = c.group(base,UP*LEVEL)
	var frame := Metal.new(true)
	frame.disk(.34,.34,.15,GOLD,24,true)
	frame.disk(.25,.45,.07,SEA,24,true)
	frame.disk(.14,.51,.05,MARK,16,true)
	var wire := coil_mesh().bake()
	# The annular weight rides the rigging guide between the deck and
	# cap. Share one casting across the three moving ships.
	var casting := Metal.new()
	casting.bushing(.17,.36,0.,.18,GOLD,16)
	var weight := casting.bake()
	for i in 3:
		var theta := i*TAU/3
		var p := Z.rotated(UP,theta)
		planets.append(map.wheel(carrier,p*2.1,A.PLANET,c.COPPER))
		frame.bar(theta,.34,ARM,.165,.32,.11,GOLD)
		frame.bar(theta,.35,ARM-.7,.09,.39,.03,SEA)
		var stand = c.group(carrier,p*ARM)
		docks.append(stand)
		var deck := Metal.new(true)
		deck.shell([[.5,-.08,DARK],[.78,.07,GOLD],[.78,.22,SEA],[.83,.28,GOLD]],24)
		deck.disk(.83,.33,.1,DARK,24,true)
		deck.ring(.72,.82,.402,.044,GOLD,32)
		for k in 12:
			if k!=(6+4*i)%12: deck.bar(k*PI/6,.54,.69,.048,.406,.052,MARK)
		deck.attach(stand,c.metal)
		var post := Metal.new(true)
		post.disk(.106,.30,.52,GOLD,12,true)
		post.disk(.17,.59,.06,SEA,12,true)
		post.disk(.11,.65,.06,GOLD,12,true)
		post.attach(carrier,c.metal).position = p*2.1
		# The planet post takes the inboard saddle. The outer shoe
		# straddles the deck marks and stops short of the gondola.
		frame.bar(theta,2.17,SEAT,.16,.515,.22,GOLD)
		frame.bar(theta,SEAT-.07,SEAT,.29,AXIS,.29,SEA)
		frame.bar(theta,SEAT,3.89,.07,AXIS,.07,GOLD)
		frame.bar(theta,3.86,3.96,.29,.505,.25,SEA)
		frame.bar(theta,3.84,3.98,.32,.655,.05,GOLD)
		var guide = c.group(carrier,p*SEAT+UP*AXIS)
		guide.rotation.y = theta
		var coil := MeshInstance3D.new()
		coil.mesh = wire
		coil.material_override = c.metal
		guide.add_child(coil)
		coils.append(coil)
		var stay := Metal.new(true)
		stay.bar(0.,0.,.12,.3,0.,.30,GOLD)
		stay.bar(0.,.04,.08,.32,0.,.32,SEA)
		stays.append(stay.attach(guide,c.metal))
		var parts := []
		for j in 4:
			var item := MeshInstance3D.new()
			item.material_override = c.metal
			stand.add_child(item)
			item.position.y = [.38,1.,1.80,4.26][j]
			parts.append(item)
		fittings.append(parts)
		var slider := MeshInstance3D.new()
		slider.mesh = weight
		slider.material_override = c.metal
		parts[1].add_child(slider)
		weights.append(slider)
	frame.attach(carrier,c.metal)

func make_part(stage: int,role: int) -> ArrayMesh:
	var m := Metal.new()
	var tint: Color = TINT[role]
	if stage==0:
		m.disk(.36,.035,.07,GOLD,12,false)
		m.shell([[.36,.07,DARK],[.49,.32,tint],[.54,.38,GOLD],[.54,.56,SEA],[.57,.62,GOLD]],12)
		m.disk(.57,.613,.014,GOLD,12,true)
		for j in 12:
			m.bar(j*PI/6,.525,.55,.14,.47,.12,MARK)
	elif stage==1:
		for k in 8:
			m.bar(PI*k/4,.4,.45,.055,.366,.732,GOLD)
		m.ring(.26,.5,.766,.068,GOLD,24)
		m.disk(.26,.766,.068,DARK,24,true)
		m.disk(.15,.366,.732,MARK,12,true)
	elif stage==2:
		# Each silk gore shares edges with the binding beside it.
		var contour := [.42,.44,.59,.77,.94,1.04,1.09,1.08,1.,.86,.66,.39,.21]
		for j in 12:
			var a := TAU*j/12
			var edge := [a,a+.034,a+PI/12,a+PI/6]
			for k in 3:
				var u := m.radial(edge[k],1.)
				var v := m.radial(edge[k+1],1.)
				for l in 12:
					var paint := tint if j%2==0 else tint.lightened(.23)
					if k==0 or l in [0,10]: paint = GOLD
					elif l==5: paint = DARK if j%2==0 else GOLD
					elif l==6: paint = GOLD if j%2==0 else DARK
					var lo := UP*l*.205
					var hi := UP*(l+1)*.205
					m.quad(u*contour[l]+lo,u*contour[l+1]+hi,v*contour[l+1]+hi,v*contour[l]+lo,paint)
		m.disk(.21,2.45,.02,GOLD,24,true)
	else:
		m.shell([[.20,0.,GOLD],[.31,.10,GOLD],[.22,.15,tint],[.2,.39,MARK],[.32,.44,GOLD],[.05,.7,tint]],12)
		m.disk(.055,.76,.14,GOLD,8,false)
		m.disk(.096,.86,.08,MARK,12,false)
	return m.bake()

func sync(map,s):
	if not inside or overlook:
		if request>=0:
			if WorkerThreadPool.is_task_completed(request): finish_request()
			else: pending.key.clear()
		times = null
	if not A.open(s):
		if base: base.visible = false
		return
	if not base: build(map)
	base.visible = true
	var angle: float = map.mill.drive_phase
	for g in fixed:
		angle = map.city.mesh_phase(BEARING,angle,32,32)
		g.rotation.y = fmod(angle,TAU)
	drive_phase = angle
	var phase := A.angles(s)
	sun.rotation.y = fmod(phase[0],TAU)
	ring.rotation.y = fmod(phase[1],TAU)
	carrier.rotation.y = fmod(phase[2],TAU)
	for i in 3:
		var theta := i*TAU/3
		planets[i].rotation.y = fmod(map.city.mesh_phase(theta,phase[0]-phase[2],A.SUN,A.PLANET),TAU)
		var lift := A.fraction(s,i)
		var tied := A.active(s,i) and not A.can_tie(s,i)
		var start: float = s.fleet.tie_start[i] if tied and s.fleet.has("tie_start") else 0.
		var compression := .49*smoothstep(0.,.12,lift-start)*(1.-smoothstep(.12,1.,lift)) if tied else 0.
		coils[i].scale.z = TRAVEL-compression
		stays[i].position.z = coils[i].scale.z
		var progress := A.count(s,i)+lift
		weights[i].position.y = .62-.50*clampf(progress-2.,0.,1.)
		for j in 4:
			var part: MeshInstance3D = fittings[i][j]
			part.visible = progress>j
			if not part.visible: continue
			var role: int = s.fleet.roles[i]
			var key := j+4*role
			if not stock.has(key): stock[key] = make_part(j,role)
			if part.mesh!=stock[key]: part.mesh = stock[key]
			# The envelope fills by volume from the rigging seat.
			# Keep the gore profile intact while the gas expands.
			var fill := smoothstep(0.,1.,progress-j)
			if j==2:
				part.scale = Vector3.ONE*(1. if fill>=1. else maxf(.001,pow(fill,1./3.)))
			else:
				part.scale.y = maxf(.001,fill)

func mark(game) -> Rect2:
	var p: Vector2 = game.screen_point(origin()+UP*LEVEL)
	return Rect2(p+Vector2(-88,70),Vector2(146,43))

func socket(game,i: int) -> Vector2:
	# Keep the number beyond the balloon silhouette, even when the
	# near dock projects across its own moving planet.
	return game.screen_point(carrier.to_global(Z.rotated(UP,i*TAU/3)*5.96+UP*.44))

func top(game,i: int) -> Vector2:
	var point: Vector3 = docks[i].global_position+UP*.42
	for item in fittings[i]:
		if item.visible: point = item.to_global(UP*item.get_aabb().end.y)
	return game.screen_point(point)

func handle(game,mode: int) -> Vector2:
	return game.screen_point(base.global_position+UP*(LEVEL+.48)+Vector3.RIGHT*[0.,3.22,-3.22][mode])

func row(i: int) -> Rect2:
	return Rect2(810,291+i*55,399,48)

# A stationary grip for the same spring as the orbiting pin.
func pull_grip(i: int) -> Rect2:
	return Rect2(row(i).position+Vector2(320,3),Vector2(76,42))

func pull_stop(i: int) -> Rect2:
	return Rect2(row(i).position,Vector2(160,48))

func spool(role: int) -> Rect2:
	return Rect2(816+role*198,474,185,106)

func spool_at(p: Vector2) -> int:
	for role in 2:
		if spool(role).has_point(p): return role
	return -1

func spring(game,i: int) -> Vector2:
	return game.screen_point(planets[i].global_position+UP*.68)

func hit(game,p: Vector2) -> int:
	for i in 3:
		if row(i).has_point(p) or p.distance_to(socket(game,i))<40: return i
		var low: Vector2 = game.screen_point(docks[i].global_position+UP*.42)
		if Geometry2D.get_closest_point_to_segment(p,low,top(game,i)).distance_to(p)<=43: return i
	return -1

func pin_at(game,p: Vector2) -> int:
	for i in 3:
		if spring(game,i).distance_to(p)<32: return i
	return -1

# After the horizontal pull, keep the thread in the left column.
# A fast vertical sweep can cross a whole row between input samples.
func sweep_stays(s,p: Vector2):
	var lane := pull_stop(0).merge(pull_stop(2))
	if not lane.has_point(p):
		reached = false
	elif not reached:
		reached = pull_stop(held-3).has_point(p)
	else:
		var direction := 1 if p.y>=previous.y else -1
		for j in 3:
			var i := j if direction==1 else 2-j
			var stop := pull_stop(i)
			if maxf(previous.y,p.y)<stop.position.y or minf(previous.y,p.y)>=stop.end.y: continue
			if A.can_tie(s,i):
				rig[i] = A.count(s,i)
				held = 3+i
	previous = p

# Snapshot the loose ends on pickup. A part that lands during an
# inward pull must never train a different part or spend more silk.
func follow_ship(game,p: Vector2):
	var i := held-3
	var hub := handle(game,0)
	var pin := spring(game,i)
	var center := hub.distance_to(p)
	var offset := pin.distance_to(p)
	var moved := p.distance_to(pull_start)>=12.
	hub_drop = moved and center<=30. and center<=offset
	pin_drop = moved and offset<=27. and not hub_drop
	if hub_drop and rig.size()!=pickup.size(): rig = pickup.duplicate()
	elif not hub_drop and rig.size()>1: rig = {i:pickup[i]}

func trace(game,p: Vector2):
	if held in [0,1]:
		var dock := hit(game,p)
		# A diagonal return from a row can cross an adjacent row.
		# Follow vertical selection, then keep the route on the way out.
		var motion := p-previous
		previous = p
		if through_row and -motion.x>absf(motion.y): return
		if dock>=0 and (row(dock).has_point(p) or (not through_row and socket(game,dock).distance_to(p)<40)):
			through_row = row(dock).has_point(p)
			threaded = -1
			if not A.active(game.state,dock) and A.count(game.state,dock)<4:
				threaded = dock
				stage_at_pickup = A.count(game.state,dock)
		return
	if held not in [3,4,5]: return
	if inward:
		follow_ship(game,p)
		return
	var s = game.state
	if not A.valid_run(s,rig): return
	if pulling:
		sweep_stays(s,p)
		return
	if hit(game,p)==held-3:
		reached = true
		return
	if not reached: return
	for i in 3:
		if not rig.has(i) and A.can_tie(s,i) and p.distance_to(spring(game,i))<19:
			held = 3+i
			rig[i] = A.count(s,i)
			reached = false
			return

func press(game,p: Vector2) -> bool:
	if not inside: return false
	threaded = -1
	inward = false
	through_row = false
	previous = p
	pulling = false
	if overlook:
		held = 6
		return true
	if game.state.Skyway.accessible(game.state) and game.north.bridge.LINK.has_point(p):
		held = 7
		return true
	var id := hit(game,p)
	if id>=0 and A.count(game.state,id)==4: held = 6
	for role in 2:
		if spool(role).has_point(p):
			held = role
			for i in 3: loaded[i] = A.count(game.state,i) if A.active(game.state,i) else -1
	for i in 3:
		if A.queued(game.state,i)>=0 and pull_grip(i).has_point(p):
			held = 8+i
			return true
	grip = 2 if A.automatic(game.state) else int(A.high(game.state))
	for i in 3:
		if not A.can_tie(game.state,i): continue
		if pull_grip(i).has_point(p) or spring(game,i).distance_to(p)<26:
			pulling = pull_grip(i).has_point(p)
			held = 3+i
			rig = {i:A.count(game.state,i)}
			reached = false
	if held in [-1,6] and handle(game,grip).distance_to(p)<32: held = 2
	# A moving ship keeps its inward spring gesture. Its stationary
	# row can still start a booking without stealing the tie grip.
	if held in [-1,6] and id>=0 and (not A.active(game.state,id) or (row(id).has_point(p) and A.can_stage(game.state,id))):
		choice = id
		booking = A.active(game.state,id)
		stage_at_pickup = A.count(game.state,id)
		held = COMPARE
	if held==-1 and id>=0 and p.x<784 and A.can_tie(game.state,id):
		held = 3+id
		inward = true
		pull_start = p
		pickup.clear()
		for i in 3:
			if A.can_tie(game.state,i): pickup[i] = A.count(game.state,i)
		rig = {id:pickup[id]}
		follow_ship(game,p)
	return true

func release(game,p: Vector2):
	var s = game.state
	if inward and held in [3,4,5]: follow_ship(game,p)
	if pulling and held in [3,4,5] and A.valid_run(s,rig): sweep_stays(s,p)
	var from := held
	held = -1
	var ok := false
	if from==7:
		if game.north.bridge.LINK.has_point(p): game.north.view_bridge(game,false)
		return
	if from==6:
		if p.distance_to(game.north.start)<10: game.north.view_yard(game,not overlook)
		return
	if from==COMPARE:
		if A.count(s,choice)!=stage_at_pickup or A.active(s,choice)!=booking: return
		var role := spool_at(p)
		if role<0:
			if stage_at_pickup==4 and p.distance_to(game.north.start)<10: game.north.view_yard(game,true)
			return
		ok = A.stage_next(s,choice,role,stage_at_pickup) if booking else A.fit(s,choice,role)
	elif from>=8:
		if pull_grip(from-8).has_point(p): ok = A.unstage(s,from-8)
	elif from>=3:
		var i := from-3
		var landed := pull_stop(i).has_point(p) if pulling else hit(game,p)==i
		if inward: landed = hub_drop or pin_drop
		if landed: ok = A.tie_all(s,rig)
		inward = false
		pulling = false
		rig.clear()
	elif from==2:
		for mode in 3:
			if p.distance_to(handle(game,mode))<47: ok = A.shift(s,mode)
	elif threaded>=0 and pin_at(game,p)>=0:
		if pin_at(game,p)==threaded:
			ok = A.fit(s,threaded,from,stage_at_pickup)
	else:
		var dock := hit(game,p)
		if dock>=0 and from in [0,1] and loaded[dock]>=0:
			ok = A.stage_next(s,dock,from,loaded[dock])
		else: ok = A.fit(s,dock,from)
	threaded = -1
	if ok:
		game.play_sound(game.SHIFT if from==2 else game.SEAT,-6.)
		game.save()

# The worker only sees a private simulation and a copy of the proposed
# stays. Keep one request in flight even when the pointer crosses all rows.
class DockTimes:
	var key: Array
	var arrivals := Vector3.ZERO
	var assisted := Vector3.ZERO
	var direct := Vector3.ZERO
	var outlook := []

	func calculate(trial,active: bool,rigging: Dictionary,dock: int,role: int,compare: int,tied: bool):
		if compare>=0: outlook = A.role_outlook(trial,compare,tied)
		if active: arrivals = A.arrivals(trial)
		direct = arrivals
		assisted = arrivals
		if dock>=0:
			direct = A.arrivals(trial,{},dock,role)
			if A.active(trial,dock):
				# The paid part starts at the stop. Forecast the first
				# landing with just its new spring, before the handoff.
				assisted = A.arrivals(trial,{dock:A.count(trial,dock)}) if A.can_tie(trial,dock) else arrivals
			else:
				assisted = direct if A.crew(trial,dock) else A.arrivals(trial,{},dock,role,true)
		elif A.valid_run(trial,rigging):
			assisted = A.arrivals(trial,rigging)

var request := -1
var pending: DockTimes
var times: DockTimes
var refresh_at := 0

func finish_request():
	if request<0: return
	WorkerThreadPool.wait_for_task_completion(request)
	request = -1
	times = pending
	pending = null

func update_times(s,game=null):
	var loose := {}
	var active := 0
	for i in 3:
		if A.active(s,i): active |= 1<<i
		if A.can_tie(s,i): loose[i] = A.count(s,i)
	var dock := threaded if held in [0,1] else -1
	if game and held in [0,1] and dock<0:
		var target := hit(game,game.north.pointer)
		if A.can_stage(s,target) and loaded[target]==A.count(s,target) and s.brass>=A.PRICE[loaded[target]+1]: dock = target
	var compare := dock
	if held==COMPARE and stage_at_pickup==A.count(s,choice) and booking==A.active(s,choice):
		compare = choice
	elif game and held in [0,1] and compare<0:
		var i := hit(game,game.north.pointer)
		if i>=0 and loaded[i]<0 and A.count(s,i)==4: compare = i
	var tied: bool = game!=null and dock>=0 and threaded==dock and pin_at(game,game.north.pointer)==dock
	var rigging: Dictionary = rig if held in [3,4,5] else loose
	if compare>=0:
		var stage := A.count(s,compare)+int(A.active(s,compare))
		if stage<4 and s.brass<A.PRICE[stage]:
			dock = -1
			compare = -1
	var now := Time.get_ticks_msec()
	var key := [s.get_instance_id(),active,A.total(s),A.weight(s),A.high(s),A.automatic(s),s.drive,s.governor,
		s.couplings[4],s.stall_torque(),s.speed==0.,s.reserve>0.,s.queued_winds,held,dock,rigging,
		s.fleet.get("next_parts",{}),compare,tied,s.fleet.get("roles",[]),s.fleet.get("stays",[])]
	if request>=0 and WorkerThreadPool.is_task_completed(request): finish_request()
	if times and times.key!=key: times = null
	if request>=0 or (times and now<refresh_at) or (not active and dock<0 and compare<0): return
	pending = DockTimes.new()
	pending.key = key.duplicate(true)
	refresh_at = now+250
	var work := pending.calculate.bind(s.simulation_copy(),active!=0,rigging.duplicate(),dock,held,compare,tied)
	request = WorkerThreadPool.add_task(work,false,"Silk fleet arrivals")

func eta(seconds: float) -> String:
	return "~%.0fs"%ceilf(seconds) if is_finite(seconds) else "Stalled"

func fleet_eta(times: Vector3) -> String:
	return eta(times[times.max_axis_index()])

func overlay(h) -> Array:
	var game = h.game
	var map = game.north
	var s = game.state
	if overlook: return ["Silk fleet   •   %d / 12 parts"%A.total(s),"Click the fleet or press V to return to the gearbox"]
	if inward and held in [3,4,5]: follow_ship(game,map.pointer)
	update_times(s,game)
	var arrivals := times.arrivals if times else Vector3.ZERO
	var assisted := times.assisted if times else Vector3.ZERO
	var fast := A.high(s)
	var level := A.total(s)
	var want := hit(game,map.pointer) if held in [0,1] or held>=3 else -1
	if held==COMPARE: want = choice
	var selected := spool_at(map.pointer) if held==COMPARE else held
	var outlook: Array = times.outlook if times else []
	var routing := held in [0,1] and threaded>=0
	var target := pin_at(game,map.pointer) if routing else -1
	var ink: Color = h.INK
	var tying := held in [3,4,5]
	var sliding := tying and pulling
	var latched := sliding and pull_stop(held-3).has_point(map.pointer)
	var more := false
	var loose := 0
	var trained := 0
	for dock in 3:
		if A.trained(s,dock): trained += 1
	var per_part: float = s.North.trade_gain(s,A.TRADE)
	h.panel(784,113,456,550,h.PANEL,h.EDGE,20)
	h.label(812,154,"60 s forecast" if outlook else "Silk fleet",26,h.WHITE,true)
	h.label(1046,153,"%d / 12 parts"%level,18,h.MINT,false,166)
	for slot in 2:
		var active := fast==(slot==1)
		var x := 808+slot*204
		if outlook:
			var result: Dictionary = outlook[slot]
			var color: Color = h.GOLD if slot==0 else h.MINT
			h.panel(x,177,199,99,h.PANEL if selected==slot else ink,color,11)
			h.label(x,201,"Trade" if slot else "Lift",18,color,true,199)
			h.label(x,224,"Motor %.2f N·m"%result.motor,16,h.WHITE,false,199)
			h.label(x,247,"+"+h.amount(result.brass)+" brass",16,h.WHITE,true,199)
			h.label(x,267,"Dock %d   •   %d / 4 parts"%[threaded+1 if routing else want+1,result.parts],14,h.FAINT,false,199)
			continue
		var forecast := A.forecast(s,slot==1)
		var danger := forecast.y<=forecast.x
		var tint: Color = h.CORAL if danger else (h.MINT if active else h.FAINT)
		h.panel(x,177,199,99,ink,tint,11)
		h.label(x,205,"Ring   •   5/7" if slot else "Sun   •   2/7",18,tint,true,199)
		h.label(x,234,"%.1f / %.1f N·m"%[forecast.x,forecast.y],16,h.WHITE,false,199)
		h.label(x,259,"Stall" if danger else "%.1f steady rpm"%forecast.z,15,tint,false,199)
	for i in 3:
		var n := A.count(s,i)
		var active := A.active(s,i)
		var y := 291+i*55
		var p := socket(game,i)
		var foot: Vector2 = game.screen_point(docks[i].global_position+UP*.42)
		h.draw_line(foot.move_toward(p,33),p,h.INK,5,true)
		h.draw_line(foot.move_toward(p,33),p,h.GOLD,2,true)
		var tint: Color = h.MINT if active or n==4 else h.GOLD
		var type: String = "Ready" if n==4 else A.STAGES[n]
		var price := "Refit free" if n==4 else "%dk brass"%(A.PRICE[n]/1000)
		if active:
			var untied := A.can_tie(s,i)
			if untied: loose += 1
			var tension: float = A.tension(n,not untied or (tying and rig.has(i)))
			price = "%.1f N·m"%tension
		h.draw_circle(p,18,ink)
		h.ring(p,19,tint)
		h.label(p.x-16,p.y+6,str(i+1),17,tint,true,32)
		if tying and rig.has(i) and held!=3+i:
			var anchor := spring(game,i)
			h.draw_line(anchor,p.move_toward(anchor,26),ink,7,true)
			h.draw_line(anchor,p.move_toward(anchor,26),h.MINT,3,true)
			h.draw_circle(anchor,6,h.MINT)
			h.ring(p,28,h.MINT)
		elif A.can_tie(s,i) and (held<0 or held==3+i or (tying and reached)):
			if tying and held!=3+i: more = true
			var eye := spring(game,i)
			if held<0 and eye.distance_to(p)>65.:
				var start := p.move_toward(eye,28)
				var end := eye.move_toward(p,22)
				map.arrow(h,start,end,h.MINT,false)
				var dot := start.lerp(end,fmod(Time.get_ticks_msec()/1300.,1.))
				h.draw_circle(dot,4,h.MINT)
			h.draw_circle(eye,14,ink)
			h.ring(eye,15,h.MINT)
			h.label(eye.x-16,eye.y+6,str(i+1),16,h.MINT,true,32)
			if held==3+i and inward:
				h.ring(eye,23,h.GOLD if pin_drop else h.MINT)
				h.ring(p,30,h.MINT)
			elif held==3+i: h.ring(p,30,h.GOLD if (latched if sliding else want==i) else h.MINT)
			elif tying: h.ring(eye,20,h.GOLD)
		if active: h.draw_arc(p,24,-PI/2,TAU*A.fraction(s,i)-PI/2,48,h.MINT,4,true)
		if held in [0,1] and (not active or A.can_stage(s,i)): h.ring(p,29,h.MINT if i==want else h.GOLD)
		h.panel(810,y,399,48,ink,h.MINT if (tying and held==i+3) or (not tying and want==i) else h.EDGE,11)
		if sliding and reached and A.can_tie(s,i) and A.valid_run(s,rig):
			var chosen := rig.has(i)
			var marked: Color = h.GOLD if chosen else h.MINT
			h.panel(814,y+5,154,38,marked if chosen else h.PANEL,marked,8)
			var action := "Dock %d  •  Ready"%(i+1) if chosen else "Add dock %d"%(i+1)
			h.label(814,y+30,action,16,ink if chosen else marked,true,154)
			h.label(975,y+30,type,16,h.WHITE,true,104)
			if times: h.label(1080,y+30,eta(assisted[i]),15,h.MINT,false,100)
			continue
		if sliding and held==3+i and A.valid_run(s,rig):
			var stop := pull_stop(i)
			var grip_box := pull_grip(i)
			var center := grip_box.get_center()
			var tint_pull: Color = h.GOLD if latched else h.MINT
			h.panel(812,y+3,395,40,ink,tint_pull,9)
			h.panel(814,y+5,stop.size.x-6,36,tint_pull if latched else h.PANEL,tint_pull,8)
			h.label(814,y+30,"Release to tie" if latched else "Dock %d"%[i+1],16,ink if latched else tint_pull,true,stop.size.x-6)
			var grip_x := clampf(map.pointer.x,stop.end.x+20,center.x)
			h.draw_line(Vector2(stop.end.x,center.y),center,h.EDGE,4,true)
			h.draw_line(Vector2(grip_x,center.y),center,tint_pull,4,true)
			h.draw_circle(Vector2(grip_x,center.y),13,tint_pull)
			h.draw_circle(Vector2(grip_x,center.y),6,ink)
			if grip_x>stop.end.x+110: map.arrow(h,Vector2(grip_x-22,center.y),Vector2(stop.end.x+10,center.y),tint_pull,false)
			continue
		h.label(821,y+31,str(i+1),18,tint,true,25)
		var pending_role := A.queued(s,i)
		if pending_role>=0:
			var part: String = A.STAGES[n+1]
			var silk := "Trade" if pending_role else "Lift"
			h.label(854,y+31,"%s → %s %s"%[type,silk,part],15,h.WHITE,true)
			if times: h.label(1055,y+31,eta(arrivals[i]),15,h.MINT,false,74)
			h.draw_rect(Rect2(817,y+42,384*A.fraction(s,i),2),h.MINT)
			h.panel(1134,y+7,68,34,h.PANEL,h.GOLD,9)
			h.label(1134,y+30,"Undo ×",15,h.GOLD,true,68)
			continue
		h.label(854,y+31,type,17,h.WHITE,true)
		if A.trained(s,i) and n<4:
			h.draw_circle(Vector2(843,y+13),4,h.GOLD if A.automatic(s) else h.MINT)
		if active:
			var due := assisted[i] if tying and A.valid_run(s,rig) else arrivals[i]
			if times: h.label(986,y+31,eta(due),15,h.CORAL if is_inf(due) else h.MINT,false,68)
			h.draw_rect(Rect2(817,y+42,384*A.fraction(s,i),2),h.MINT)
			h.label(939,y+31,"%d%%"%int(A.fraction(s,i)*100.),14,h.FAINT,false,48)
		h.label(1054 if active else 1002,y+31,price,15 if active else 16,h.FAINT,false,80 if active else 134)
		if A.can_tie(s,i) and not tying:
			var grip_box := pull_grip(i)
			var hover := grip_box.has_point(map.pointer)
			h.panel(grip_box.position.x+5,y+7,66,34,h.MINT if hover else h.PANEL,h.MINT,9)
			h.label(grip_box.position.x+5,y+30,"← Tie",16,ink if hover else h.MINT,true,66)
		elif A.can_stage(s,i):
			var next_role: int = s.fleet.roles[i]
			h.label(1134,y+31,"Trade +" if next_role else "Lift +",15,h.MINT if next_role else h.GOLD,true,68)
		elif n or active:
			var role: int = s.fleet.roles[i]
			h.label(1135,y+31,"Lift" if not role else "Trade",15,h.GOLD if not role else h.MINT,false,70)
	for role in 2:
		var box := spool(role)
		var x := box.position.x
		var color: Color = h.MINT if role else h.GOLD
		h.panel(x,474,185,106,h.PANEL if selected==role else ink,color,13)
		for j in 7:
			h.draw_line(Vector2(x+18,510+j*5),Vector2(x+53,504+j*5),TINT[role].lightened(.16*j/7.),5,true)
		for k in [500,541]:
			h.draw_rect(Rect2(x+14,k,43,6),color)
		h.label(x+63,518,"Trade" if role else "Lift",20,color,true,116)
		h.label(x+63,544,"+"+h.amount(per_part)+"/turn" if role else "+0.8 N·m",16,h.WHITE,false,116)
	var current := 2 if A.automatic(s) else int(fast)
	var from := handle(game,current)
	var unlocked := A.auto_unlocked(s)
	var teach := trained>0 and level<3 and current!=2
	if teach and held<0 and loose==0:
		var auto := handle(game,2)
		map.arrow(h,from.move_toward(auto,27),auto.move_toward(from,27),h.GOLD,false)
	for mode in (3 if unlocked else 2):
		if tying or held in [0,1,COMPARE]: break
		var p := handle(game,mode)
		var label: String = ["Sun","Ring","Auto"][mode]
		var tint: Color = h.GOLD if current==mode else h.MINT
		if current==mode:
			h.draw_circle(p,18,ink)
			h.cog(p,15,h.GOLD)
		h.ring(p,21,tint)
		h.panel(p.x-27,p.y+24,54,23,ink,h.EDGE,9)
		h.label(p.x-27,p.y+41,label,13,tint,true,54)
	if held<0 and loose>1:
		var pulse := fmod(Time.get_ticks_msec()/1300.,1.)
		h.ring(handle(game,0),roundi(33-9*pulse),h.GOLD)
	if inward and tying:
		var hub := handle(game,0)
		var origin := socket(game,held-3)
		var dest: Vector2 = map.pointer
		if hub_drop: dest = hub
		elif pin_drop: dest = spring(game,held-3)
		if dest.distance_to(origin)>56.:
			map.arrow(h,origin.move_toward(dest,26),dest.move_toward(origin,27 if hub_drop or pin_drop else 12),h.GOLD if hub_drop else h.MINT,false)
		var valid := A.valid_run(s,pickup)
		var shade: Color = h.GOLD if valid else h.CORAL
		h.draw_circle(hub,26,shade if hub_drop else ink)
		h.ring(hub,27,shade)
		h.label(hub.x-24,hub.y+6,"×%d"%pickup.size() if valid else "×",19,ink if hub_drop else shade,true,48)
	elif held==COMPARE:
		var start := socket(game,choice)
		h.ring(start,29,h.MINT)
		var end: Vector2 = map.pointer
		var tint: Color = h.GOLD if selected==0 else h.MINT
		if selected>=0:
			var box := spool(selected)
			# Run in the gutter between rows and spools, clear of prices.
			end = Vector2(795,461)
			var tip := Vector2(box.position.x+34,461)
			map.arrow(h,end,tip,tint,false)
			h.panel(box.position.x-4,box.position.y-4,box.size.x+8,box.size.y+8,Color.TRANSPARENT,h.WHITE,16)
		elif end.x>=784:
			end.x = 792
		if start.distance_to(end)>40: map.arrow(h,start.move_toward(end,32),end,tint,false)
	elif held in range(6) and (not sliding or A.valid_run(s,rig)):
		var source: Vector2 = spring(game,held-3) if held>=3 else (from if held==2 else spool(held).get_center())
		var end: Vector2 = map.pointer
		if sliding or (tying and want==held-3):
			end = socket(game,held-3).move_toward(source,35)
			if sliding and not latched:
				var origin_x := pull_grip(held-3).get_center().x
				var extent := pull_stop(held-3).end.x
				end = source.lerp(end,clampf(inverse_lerp(origin_x,extent,map.pointer.x),.18,1.))
		if routing:
			var p := socket(game,threaded)
			var eye := spring(game,threaded)
			var edge := p.move_toward(eye,27)
			var silk: Color = h.GOLD if held==0 else h.MINT
			var start := Vector2(810,row(threaded).get_center().y) if through_row else Vector2(784,source.y)
			if through_row: h.ring(Vector2(834,start.y),18,silk)
			map.arrow(h,start,p.move_toward(start,30),silk)
			h.draw_line(edge,eye,ink,7,true)
			h.draw_dashed_line(edge,eye,h.MINT,3,7,true,true)
			if want!=threaded and target!=threaded and edge.distance_to(end)>12 and end.distance_to(p)>30:
				map.arrow(h,edge,end)
			h.draw_circle(eye,18,ink)
			h.ring(eye,20,h.MINT)
			h.ring(eye,29,h.GOLD if target==threaded else h.MINT)
			h.label(eye.x-16,eye.y+6,str(threaded+1),17,h.WHITE,true,32)
		elif held in [0,1] and want>=0 and (A.can_stage(s,want) or A.count(s,want)==4):
			var dock := socket(game,want)
			var silk: Color = h.GOLD if held==0 else h.MINT
			var start := Vector2(810,row(want).get_center().y) if row(want).has_point(end) else Vector2(784,source.y)
			map.arrow(h,start,dock.move_toward(start,34),silk)
		else: map.arrow(h,source,end)
	if outlook:
		var motor: float = outlook[0].motor-outlook[1].motor
		var money: float = outlook[1].brass-outlook[0].brass
		var torque := "Same torque" if absf(motor)<.005 else "%s +%.2f N·m"%["Lift" if motor>0 else "Trade",absf(motor)]
		var earned := "Same brass" if absf(money)<1. else "%s +%s brass"%["Trade" if money>0 else "Lift",h.amount(absf(money))]
		h.label(800,616,torque+"   •   "+earned,17,h.MINT,true,424)
		h.label(800,641,"Gross earnings over 60 s with no further orders",15,h.FAINT,false,424)
	elif s.Skyway.accessible(s):
		h.panel(810,595,399,50,h.INK,h.GOLD,12)
		var link := "Skyway   •   %d / 12 spans   →"%s.Skyway.count(s)
		if level<12:
			link = "Try Skyway gears free   →"
			if s.Skyway.trial(s)>=0: link = "Skyway   •   Review trial   →"
		elif s.Skyway.trial_tow(s): link = "Skyway   •   Launch with fleet   →"
		elif s.Skyway.trial(s)>=0: link = "Skyway   •   Engage the hoist   →"
		h.label(810,627,link,19,h.GOLD,true,399)
	else:
		var earnings := "Motor +%.1f N·m   •   +%s brass / turn"%[A.total(s,0)*A.LIFT,h.amount(per_part*A.total(s,1))]
		if routing and stage_at_pickup>0 and s.fleet.roles[threaded]!=held:
			var torque := A.LIFT*stage_at_pickup
			var lost: String = h.amount(per_part*stage_at_pickup)
			earnings = ("Switch now   +%s / turn   −%.1f N·m"%[lost,torque]) if held else ("Switch now   +%.1f N·m   −%s / turn"%[torque,lost])
		h.label(800,616,earnings,17,h.MINT,false,424)
		var tip := "Route silk through a dock to its pin to train it"
		if loose: tip = "Tied springs leave 30% of the original load"
		if current==2 and not trained: tip = "Auto shifts gears   •   Tie once per dock to train its crew"
		if sliding and reached: tip = "Gold rows train together   •   Pull away to cancel"
		if trained:
			var lesson := "Shift to Auto to rig for you"
			if current==2: lesson = "Auto ties trained docks"
			elif teach: lesson = "Auto shifts to the faster gear"
			for i in 3:
				if A.can_stage(s,i): lesson = "Drag silk onto a lift to queue its next part"
			tip = "%d / 3 trained   •   %s"%[trained,lesson]
		if routing and stage_at_pickup>=2:
			tip = "Rigging halves the envelope load" if stage_at_pickup==2 else "The balloon carries 60% of the beacon load"
		if held in [0,1] and A.can_stage(s,want):
			tip = "Keep this role until landing, then switch to %s"%("Trade" if held else "Lift") if s.fleet.roles[want]!=held else "Undo refunds the order and keeps the spring"
		if held<0 and loose:
			for i in 3:
				if A.can_stage(s,i) and A.can_tie(s,i):
					tip = "Drag silk to a moving dock to train and queue"
					break
		if (A.beacons_ordered(s) or s.fleet.has("lead_beacon")) and not loose:
			var progress: float = s.Skyway.beacon_progress(s)
			var source_name := "Beacon %d"%(s.fleet.lead_beacon+1) if s.fleet.has("lead_beacon") else "Last beacon"
			tip = "Skyway trial   •   %s   %d%% / %d%%"%[source_name,floori(100*progress),roundi(100*s.Skyway.TRIAL_OPEN)]
			h.draw_rect(Rect2(824,649,376,3),h.EDGE)
			h.draw_rect(Rect2(824,649,376*clampf(progress/s.Skyway.TRIAL_OPEN,0.,1.),3),h.GOLD)
		h.label(800,641,tip,15,h.FAINT,false,424)
	var title := "Drag silk onto a dock or its numbered row"
	var help := "Unlock Auto with one spring tie or three parts" if not unlocked else "Drag the gold clutch to Auto to follow the fastest drive"
	if current==2: help = "Lift adds motor torque   •   Trade earns more brass per turn"
	if held<0 and not A.weight(s):
		for dock in 3:
			var stage := A.count(s,dock)
			if stage not in [2,3]: continue
			title = "Rigging ready   •   Counterweights halve the envelope load" if stage==2 else "Balloon filled   •   It carries 60% of the beacon load"
			help = "Drag silk to dock %d   •   %.1f N·m direct or %.1f N·m tied"%[dock+1,A.tension(stage,false),A.tension(stage,true)]
			if A.crew(s,dock): help = "Drag silk to dock %d   •   Auto ties the spring for %.1f N·m"%[dock+1,A.tension(stage,true)]
			break
	if tying:
		var after := A.preview(s,rig)
		var before := A.forecast(s,fast)
		title = "Line %.1f → %.1f N·m   •   Carrier %.1f → %.1f rpm"%[before.x,after.x,before.z,after.z]
		if times: title = "All docks %s → %s   •   %.1f → %.1f rpm"%[fleet_eta(arrivals),fleet_eta(assisted),before.z,after.z]
		help = "Release on ship %d or row %d   •   Pull away to cancel"%[held-2,held-2]
		if not A.valid_run(s,rig):
			title = "Part finished   •   Release and start a new line"
			help = ""
		elif inward:
			help = "Pull to the matching pin for one spring or the gold hub for all"
			if pickup.size()==1 and (hub_drop or pin_drop): help = "Release to train this crew   •   70% total support"
			elif hub_drop: help = "Release to tie %d springs   •   70%% total support"%rig.size()
			elif pin_drop: help = "Release for dock %d   •   Keep pulling to the gold hub for all"%(held-2)
			elif pickup.size()==1: help = "Pull to the matching pin or the gold hub   •   Release to tie"
		elif sliding:
			help = "Pull left to Dock %d   •   Release outside it to cancel"%(held-2)
			if latched:
				help = "Release to tie dock %d   •   Pull away to cancel"%(held-2)
				if rig.size()>1: help = "Release to tie %d docks   •   Pull away to cancel"%rig.size()
				if more: help = "Slide to another row to add it   •   Release to tie %d"%rig.size()
				elif current==2 and trained+rig.size()==3:
					help = "Release to finish training   •   Auto ties all future lifts"
				elif not unlocked: help = "Release to train the crew and unlock Auto"
			elif reached: help = "Slide onto a highlighted dock to tie   •   Pull away to cancel"
		elif want==held-3:
			help = "Release to tie %d   •   Keep dragging to another teal pin" %rig.size() if more else "Release to secure the rigging"
		elif reached and more:
			help = "Catch another teal pin or return to dock %d to tie"%(held-2)
	elif held==2:
		title = "Sun for heavy lifts   •   Ring for speed"
		if unlocked: help = "Auto shifts gears and ties springs for trained docks"
	elif held in [0,1]:
		title = "Trade silk boosts northern earnings" if held else "Lift silk adds torque to the motor"
		help = "Drag through a numbered dock or row, then back to its teal pin"
		if current==2 and trained==3: help = "Drop on any open dock or row   •   Auto ties the spring"
		if routing:
			var load := A.tension(stage_at_pickup,false)
			var tied := A.tension(stage_at_pickup,true)
			title = "Dock %d   •   Direct %.1f N·m %s   •   Tied %.1f N·m %s"%[threaded+1,load,eta(times.direct[threaded]) if times else "",tied,eta(assisted[threaded]) if times else ""]
			help = "Release on the dock for a direct lift or on the teal pin to tie"
			if target==threaded: help = "Release to fit the part and tie its spring   •   70% total support"
			elif target>=0: help = "Wrong pin   •   Return to pin %d or release to cancel"%(threaded+1)
			if A.crew(s,threaded) and target in [-1,threaded]:
				title = "Auto ties dock %d   •   %.1f N·m   %s"%[threaded+1,tied,eta(assisted[threaded]) if times else ""]
				help = "Release on the dock   •   Your trained crew attaches the spring"
			if s.brass<A.PRICE[stage_at_pickup]: title = "Save more brass for this part"
		elif want>=0 and A.count(s,want)==4:
			if s.fleet.roles[want]==held:
				title = "Ship %d already has this role"%(want+1)
			else:
				var trade: String = h.amount(4.*per_part)
				title = ("+%s brass / turn   •   −3.2 N·m"%trade) if held else ("+3.2 N·m   •   −%s brass / turn"%trade)
			help = "Change all four parts for free   •   Pull away to cancel"
		elif want>=0 and A.active(s,want): title = "This dock is busy"
		elif want>=0 and A.count(s,want)<4 and s.brass<A.PRICE[A.count(s,want)]: title = "Save more brass for this part"
	elif level==12:
		title = "Open Skyway to build the bridge"
		help = "Drag silk to refit for free   •   V for a side view"
	elif A.weight(s)>0:
		var rpm: float = s.speed*s.ratio(s.drive)*s.gearing(s.couplings[4])*60/TAU
		title = "Carrier now %.1f rpm   •   %.1f N·m on the line"%[rpm*A.ratio(s),A.load_at(s)]
		help = "Fill another dock or move the clutch to change speed" if not unlocked else ("Auto selects the fastest drive at each load change" if current==2 else "Drag the gold clutch to Auto to follow the fastest drive")
		if trained and current!=2: help = "Drag the clutch to Auto to tie trained docks and shift gears"
		if s.Skyway.accessible(s):
			help = "Try a free Skyway wheel   •   Drag its fleet grip to plan a tow"
			if s.Skyway.trial(s)>=0:
				help = "Skyway trial fitted   •   Tap the wheel after the last beacon lands"
				if s.Skyway.trial_tow(s): help = "Fleet tow planned   •   Launch from Skyway after landing"
		if times and loose and assisted.is_finite():
			var current_eta := "All docks "+fleet_eta(arrivals) if arrivals.is_finite() else "Stalled"
			title = "%s   •   With springs %s   •   %.1f rpm"%[current_eta,fleet_eta(assisted),rpm*A.ratio(s)]
		if loose>1:
			if times and arrivals.is_finite() and assisted.is_finite():
				var saved := arrivals[arrivals.max_axis_index()]-assisted[assisted.max_axis_index()]
				if saved>=1.:
					title = "Tie %d docks   •   Save ~%d s   •   Last arrival %s → %s"%[loose,roundi(saved),fleet_eta(arrivals),fleet_eta(assisted)]
		if s.North.required_shift(s,s.North.cam_load(s))!=s.North.Shift.NONE:
			help = "Overloaded   •   Drag the gold clutch to Sun" if fast else "Press X for Torque and 1 for Reduction"
	if not unlocked and loose==1 and held<0 and arrivals.is_finite():
		for dock in 3:
			if A.can_tie(s,dock):
				title = "Train dock %d to unlock Auto"%(dock+1)
	elif teach and held<0 and loose==0 and arrivals.is_finite():
		title = "Auto unlocked   •   %d / 3 crews trained"%trained
		help = "Drag the gold clutch to Auto   •   Trained crews will tie their own springs"
	if held<0 and loose>0 and (arrivals.is_finite() or assisted.is_finite()):
		help = "Pull a ship inward to its matching pin to tie a spring"
		if loose>1: help = "Pull a ship to the gold center ring to tie all %d springs"%loose
		elif not unlocked: help = "Pull the ship to its matching pin   •   Train the crew to unlock Auto"
	if held in [0,1] and want>=0 and not routing and loaded[want]>=0:
		var n: int = loaded[want]
		if n!=A.count(s,want):
			title = "Part landed   •   Pick up silk again"
			help = "Release to cancel"
		elif A.queued(s,want)>=0: help = "One part already queued   •   Tap Undo to refund it"
		elif n==3: help = "Beacon rising   •   Change the ship’s role once it lands"
		elif not A.automatic(s): help = "Engage Auto to queue a part" if unlocked else "Tie a spring to unlock Auto and queue parts"
		elif A.can_stage(s,want):
			var price: int = A.PRICE[n+1]
			var due := eta(times.direct[want]) if times and s.brass>=price else ""
			title = "Queue %s   •   %dk brass   •   %.1f N·m   %s"%[A.STAGES[n+1],price/1000,A.tension(n+1,true),due]
			help = "Release to pre-tie   •   Switch to %s when %s lands"%["Trade" if held else "Lift",A.STAGES[n]]
			if s.fleet.roles[want]==held: help = "Release to pre-tie   •   %s follows %s"%[A.STAGES[n+1],A.STAGES[n]]
			if A.can_tie(s,want):
				title = "Queue %s %s   •   %dk brass"%["Trade" if held else "Lift",A.STAGES[n+1],price/1000]
				if s.brass>=price: title += "   •   Train dock %d now"%(want+1)
				help = "%.1f → %.1f N·m"%[A.tension(n,false),A.tension(n,true)]
				if due:
					help += "   •   %s %s → %s   •   %s %s"%[A.STAGES[n],eta(arrivals[want]),eta(assisted[want]),A.STAGES[n+1],due]
			if s.brass<price: help = "Need %dk brass to queue"%[price/1000]
	if held<0 and A.beacons_ordered(s) and not s.Skyway.accessible(s) and not loose and arrivals.is_finite():
		title = "All beacons ordered   •   Try Skyway gears during the lift"
		help = "At %d%% on the gold bar, open Skyway to plan a tow"%roundi(100*s.Skyway.TRIAL_OPEN)
	if held==COMPARE:
		if stage_at_pickup!=A.count(s,choice) or booking!=A.active(s,choice):
			return ["Part landed   •   Release to cancel","Pick up the new part to compare roles"]
		var stage := stage_at_pickup+int(booking)
		var cost := 0 if stage==4 else int(A.PRICE[stage])
		var order: String = "Free refit" if stage==4 else ("Queue " if booking else "")+A.STAGES[stage]+"   •   %dk brass"%(cost/1000)
		title = "Dock %d   •   "%(choice+1)+order
		help = "Drag to Lift or Trade   •   Compare motor torque and brass earned"
		if selected>=0:
			help = "Release for "+("Trade" if selected else "Lift")+"   •   Applies to the entire ship"+(" at handoff" if booking else "")
			if stage==4 and s.fleet.roles[choice]==selected: help = "Current role   •   Release to keep it"
		if s.brass<cost: help = "Need "+h.amount(cost-s.brass)+" more brass   •   Release to cancel"
		return [title,help]
	if held<0 and not A.weight(s) and level<12 and not teach:
		title = "Hold a dock to compare Lift and Trade"
		if not level: help = "Drag to a spool to fit the gondola   •   Or drag silk to a dock and back to its pin"
		elif level in [3,4,5]: help = "Drag a dock to either spool   •   Switch the whole ship’s role"
	if held in range(8,11):
		if A.queued(s,held-8)>=0:
			title = "Cancel queued part   •   Refund %dk brass"%(A.PRICE[A.count(s,held-8)+1]/1000)
			help = "Release over Undo   •   Keep the spring and trained crew"
		else: help = "Part already started   •   Release to continue"
	return [title,help]
