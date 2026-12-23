extends RefCounted
const H = preload("res://heliograph.gd")
const M = preload("res://metalwork.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const INK := Color("102539")
const JADE := Color("126878")
const GOLD := Color("e7a448")
const LIGHT := Color("81f0ee")
const LINK := Rect2(814,367,390,48)
const HINT := Rect2(814,279,391,45)
const STEP := 1.41
var root: Node3D
var face: Node3D
var courses := []
var sockets: Node3D
var trim: Node3D
var beams := []
var ports := []
var forks := []
var lenses := []
const SPLITTER := 7
const DRAG_LIGHT := 34
var exposure := -1
const FINS := [3,20]
var side := false
var gears := []
var output_phase := 0.
var bars := []
var gems := []
var lamps := []
var rays := []
var trace := {}
var origin: Node3D
var goal: Node3D
var pressed := -1
var n := -1
var mask := -1
var preview := -1
var shown := -1
var inside := false
var held := -1
var segments := -1
var chain := []
var layouts := []
var stops := {}
var rewind_to := -1
var looped := false
var hint := -1
var prior := -1
var feedback := ""
var until := 0

func offset(map) -> Vector3:
	return map.fjord.bed(map,2)+X*20.8

static func cell(i: int) -> Vector3:
	return Vector3((i%5-2)*STEP,.9,(i/5-2)*STEP)

# The optical table retracts into its sockets after the final exposure.
# The sun disc rises from the 112-tooth wheel's centre spindle, so its
# rotation and the engraved minute scale are the same mechanical joint.
func crown(c):
	face = c.group(gears.back(),U*.55)
	var gold := Color("ffc968")
	var dark := Color("111c37")
	# Concentric sleeves ride on the same spindle. The central jewel
	# clears its seat first, followed by the rays and outer calendar.
	for j in 4:
		courses.append(c.group(face,Vector3.ZERO))
	var m := M.new(true)
	m.ring(4.105,4.64,.18,.23,dark,96)
	m.ring(4.072,4.105,.173,.205,JADE,96)
	m.ring(4.46,4.68,.319,.103,GOLD,96)
	m.ring(4.15,4.42,.317,.081,JADE,96)
	for j in 96:
		m.bar(TAU*j/96,4.17,4.39,.067,.388,.066,gold if j%4 else LIGHT)
	m.attach(courses[3],c.metal)
	m = M.new(true)
	m.ring(3.01,4.072,.18,.23,dark,96)
	for r in [3.46,4.02]:
		m.ring(r,r+.05,.343,.084,gold,96)
	for j in 96:
		var a := TAU*j/96
		if j%4: continue
		m.bar(a,3.04,4.04,.054,.34,.062,JADE)
		m.bar(a,3.48,3.94,.15,.399,.081,LIGHT if j%8 else GOLD,.162)
	m.attach(courses[2],c.metal)
	m = M.new(true)
	m.ring(1.37,3.01,.18,.23,dark,96)
	for r in [1.48,2.45]:
		m.ring(r,r+.05,.343,.084,gold,96)
	for j in 24:
		m.bar(TAU*j/24,1.48,3.,.054,.34,.062,JADE)
	for j in 16:
		var a := TAU*j/16
		for side in [-1,1]:
			m.bar(a,1.35,2.18 if j%2 else 2.96,.206,.495,.133,gold,.27*side)
			m.bar(a,1.35,1.76,.082,.57,.107,GOLD,.31*side)
	m.attach(courses[1],c.metal)
	m = M.new(true)
	m.disk(1.37,.18,.23,dark,64,true)
	m.disk(1.31,.48,.39,GOLD,32,true)
	m.ring(1.04,1.19,.69,.19,INK,36)
	m.ring(.89,.974,.81,.098,LIGHT,36)
	m.attach(courses[0],c.metal)
	c.drum(courses[0],U*.91,.865,.38,c.LIT,.68,24)
	c.drum(courses[0],U*1.21,.68,.22,c.LIT,.18,24)
	for j in 8:
		var pivot = c.group(courses[2],Vector3.ZERO)
		pivot.rotation.y = TAU*(j+.5)/8
		var v := Z*3.19
		c.drum(pivot,v+U*.444,.31,.206,GOLD,.26,12)
		c.drum(pivot,v+U*.632,.238,.174,"54ebed" if j%2 else c.LIT,.123,10)

func build(map):
	var c = map.city
	root = c.group(map,Vector3.ZERO)
	var base = c.group(root,Vector3.ZERO)
	var x := -20.8
	for j in 5:
		var end := j==4
		x += 4. if j==0 else (7.2 if end else 3.2)
		var axle := X*x
		var wheel = map.wheel(root,axle,112 if end else 32,c.BRASS if j%2==0 else c.COPPER)
		gears.append(wheel)
		c.drum(base,axle-U*.66,.2,1.2,GOLD,.2,12)
		if not end:
			c.drum(base,axle-U*1.31,.68,.66,JADE,.74,12)
			c.drum(wheel,U*.15,.215,.16,GOLD,.15,10)
	c.box(base,-X*11.-U*1.41,Vector3(17.,.36,1.12),INK)
	c.drum(base,-U*2.51,.81,3.2,INK,5.88,24)
	c.drum(base,-U*.85,5.93,.23,GOLD,5.95,48)
	c.drum(base,-U*.528,5.88,.43,JADE,5.81,48)
	var dial := M.new(true)
	dial.disk(.57,.18,.24,GOLD,24,true)
	dial.ring(4.83,5.36,.175,.14,INK,96)
	dial.ring(5.31,5.42,.249,.06,GOLD,96)
	for j in 112:
		dial.bar(j*TAU/112,4.92 if j%4 else 4.84,5.27,.08,.269,.046,LIGHT if j%4==0 else GOLD)
	dial.attach(gears.back(),c.metal)
	c.drum(base,U*.392,4.99,.186,INK,4.95,48)
	c.drum(base,U*.507,4.97,.058,GOLD,4.97,48)
	c.drum(base,U*.555,4.89,.07,JADE,4.85,48)
	crown(c)
	for course in courses: map.Batch.bake_upright(course,c.metal)
	sockets = c.group(root,U*.59)
	var scroll := M.new(true)
	scroll.ring(4.55,4.65,.612,.054,INK,96)
	scroll.ring(4.69,4.735,.622,.075,GOLD,96)
	for j in 48:
		var angle := TAU*j/48
		scroll.bar(angle,4.36 if j%4 else 4.21,4.51,.064,.62,.066,LIGHT if j%4==0 else INK)
	# The engraved guide retracts with the sockets before the wider
	# calendar sleeve rises through its radius.
	trim = c.group(root,U*.59)
	scroll.attach(trim,c.metal).position.y = -.59
	for i in 25:
		var p := cell(i)
		c.drum(sockets,p-U*.84,.664,.15,INK,.648,8)
		c.drum(sockets,p-U*.738,.532,.061,JADE,.54,12)
		c.drum(sockets,p-U*.69,.23,.05,INK,.24,12)
		# A mirror turns around its own vertical journal.
		var bar = c.group(root,p)
		c.drum(bar,-U*.06,.48,.075,INK,.47,12)
		c.box(bar,U*.032,Vector3(.185,.225,1.21),INK)
		c.box(bar,U*.16,Vector3(.15,.052,1.22),"54ebed")
		for signum in [-1,1]:
			c.drum(bar,Z*.57*signum+U*.093,.095,.242,GOLD,.083,8)
		map.Batch.bake_upright(bar,c.metal)
		bars.append(bar)
		var star = c.group(root,p)
		c.drum(star,U*.046,.356,.204,INK,.33,12)
		for j in 4:
			c.box(star,U*.19,Vector3(.074,.078,.82 if j%2==0 else .57),c.LIT).rotation.y = PI*j/4
		c.drum(star,U*.269,.164,.128,c.LIT,.062,8)
		map.Batch.bake_upright(star,c.metal)
		gems.append(star)
	map.Batch.bake_upright(sockets,c.metal)
	for i in 24:
		var a := (i-11.5)*.103
		var p := -Z.rotated(U,a)*6.69
		var fin = c.group(base,p)
		fin.rotation.y = a
		c.drum(fin,-U*1.05,.15,2.35,INK,.398,6)
		c.drum(fin,U*.18,.392,.16,GOLD,.374,6)
		c.box(fin,U*.61-Z*.14,Vector3(.54,.76,.27),INK)
		c.box(fin,U*1.-Z*.14,Vector3(.57,.095,.29),JADE)
		var stone = c.group(root,p+U*.285)
		stone.rotation.y = a
		c.box(stone,U*.344,Vector3(.43,.66,.14),map.fjord.GLASS[i%3])
		c.drum(stone,U*.88,.287,.52,c.LIT,.01,6)
		map.Batch.bake_upright(stone,c.metal)
		lamps.append(stone)
		if i==SPLITTER:
			for angle in [-.21,.21]:
				var lens := p.normalized().rotated(U,angle)*4.78+U*.72
				lenses.append(lens)
				c.drum(base,lens-U*.08,.069,.10,GOLD,.069,16)
				c.drum(base,lens-U*.014,.060,.032,LIGHT,.060,16)
				var from := p+U*1.35
				var beam = c.box(root,(from+lens)*.5,Vector3(.054,.054,from.distance_to(lens)),c.LIT)
				beam.basis = Basis.looking_at(from-lens)
				forks.append(beam)
		if i in FINS:
			# Fixed receivers sit between the outer calendar (4.68)
			# and the lip of the stationary table (4.85).
			var port := p.normalized()*4.78+U*.72
			ports.append(port)
			c.drum(base,port-U*.08,.069,.10,GOLD,.069,16)
			c.drum(base,port-U*.014,.060,.032,LIGHT,.060,16)
			var source := p+U*1.35
			var ray = c.box(root,(source+port)*.5,Vector3(.054,.054,source.distance_to(port)),c.LIT)
			ray.basis = Basis.looking_at(source-port)
			beams.append(ray)
		if i:
			var rib = c.group(base,-Z.rotated(U,a-.0515)*6.63)
			rib.rotation.y = a-.0515
			c.box(rib,-U*.47+Z*.494,Vector3(.76,.49,1.28),JADE)
	map.Batch.bake_upright(base,c.metal)
	origin = c.group(root,Vector3.ZERO)
	goal = c.group(root,Vector3.ZERO)
	for node in [origin,goal]:
		c.drum(node,Vector3.ZERO,.39,.255,GOLD if node==origin else INK,.37,12)
		c.drum(node,U*.232,.298,.225,c.LIT if node==origin else "54ebed",.212,8)

# Only the rendered mask changes while a mirror is held. A release outside
# the original cell leaves both the saved layout and any hint untouched.
func show_turn(map):
	var layout := mask
	if held==H.ENTRY and pressed==n: layout = layouts.back()
	if preview>=0 and held==preview and pressed==n and n<H.TOTAL:
		var index: int = H.PLATES[n][2].find(preview)
		if index>=0: layout ^= 1<<index
	var limit := chain.size()-1 if held==H.ENTRY and pressed==n and chain.back()!=H.EYE else -1
	if shown==layout and limit==segments: return
	segments = limit
	shown = layout
	draw_path(map)

func move(game,p: Vector2):
	if held==H.ENTRY and pressed==n:
		var at := H.ENTRY if emitter(game).distance_to(p)<27 else hit(game,p)
		if rewind_to>=0 and at==chain[rewind_to]:
			retry_fork()
		elif chain.size()>1 and at==chain[-2]:
			chain.pop_back()
			layouts.pop_back()
		elif stops.has(at):
			chain.append(at)
			layouts.append(stops[at])
		else: return
		looped = false
		stops = H.stops(n,chain,layouts.back())
		show_turn(game.north)
		if stops.is_empty() and not trace.solved:
			rewind_to = H.recovery(n,chain,layouts)
			# Some failed paths end right on the fork they left.
			# The player is already there, so no return drag is needed.
			if rewind_to>=0 and at==chain[rewind_to]:
				retry_fork()
				looped = true
				stops = H.stops(n,chain,layouts.back())
				show_turn(game.north)
		else: rewind_to = -1
		return
	if held not in range(25): return
	preview = held if hit(game,p)==held else -1
	show_turn(game.north)

func retry_fork():
	chain.resize(rewind_to+1)
	layouts.resize(rewind_to+1)
	rewind_to = -1

func draw_path(map):
	var c = map.city
	for ray in rays: ray.hide()
	for i in 25:
		bars[i].hide()
		gems[i].hide()
	origin.visible = n<H.TOTAL
	goal.visible = n<H.TOTAL
	if n>=H.TOTAL: return
	trace = H.trace(n,shown)
	var plate: Array = H.PLATES[n]
	for j in plate[2].size():
		var bar = bars[plate[2][j]]
		bar.show()
		bar.rotation.y = PI/4 if shown&(1<<j) else -PI/4
	for i in plate[3]: gems[i].show()
	origin.position = cell(plate[0]*5)-X*.94
	goal.position = cell(plate[1]*5+4)+X*.94
	var p := origin.position
	var turns := []
	# During a stroke only the visited part of the ray has power.
	if segments>=0:
		trace.lit = 0
		trace.solved = false
	for i in trace.path:
		if turns.size()==segments: break
		if i in plate[3]: trace.lit |= 1<<i
		if i in plate[2]: turns.append(cell(i))
	if segments<0:
		var out: Vector2i = trace.exit
		var direction := out-out.clamp(Vector2i.ZERO,Vector2i(4,4))
		turns.append(cell(trace.path[-1])+Vector3(direction.x,0.,direction.y)*.94)
	for j in turns.size():
		var q: Vector3 = turns[j]
		if rays.size()<=j: rays.append(c.box(root,Vector3.ZERO,Vector3.ONE,c.LIT))
		var line = rays[j]
		line.show()
		line.position = (p+q)*.5+U*.048
		line.scale = Vector3(maxf(.071,absf(p.x-q.x)),.071,maxf(.071,absf(p.z-q.z)))
		p = q

func sync(map,s):
	if not H.open(s):
		if root: root.hide()
		return
	H.init(s)
	if not root: build(map)
	root.show()
	root.position = map.fjord.root.position+offset(map)
	var phi: float = map.fjord.output_phase
	for j in 5:
		phi = map.city.mesh_phase(PI/2,phi,48 if j==0 else 32,112 if j==4 else 32)
		gears[j].rotation.y = fmod(phi,TAU)
	output_phase = phi
	if n!=H.draft(s) or mask!=s.fleet.helio.mask:
		n = H.draft(s)
		mask = s.fleet.helio.mask
		hint = -1
		shown = -1
	show_turn(map)
	var u := H.progress(s)
	var reveal := 1. if H.count(s)==H.TOTAL else (u if H.count(s)==H.TOTAL-1 else 0.)
	sockets.visible = reveal<.3
	sockets.scale.y = maxf(.001,1.-smoothstep(0.,.3,reveal))
	trim.visible = sockets.visible
	trim.scale.y = sockets.scale.y
	for i in 2:
		# Lamp four is installed before the eighth plate unlocks preheating.
		beams[i].visible = H.heated(s) and (i==0 if H.reserved(s) else H.count(s)==H.TOTAL-2+i)
	for j in forks.size():
		forks[j].visible = s.fleet.helio.get("split")==j+1 or (j==1 and H.auto_next(s) and H.can_split(s))
	face.visible = reveal>.3
	if face.visible:
		for j in courses.size():
			var start := .3+.13*j
			var raise := smoothstep(start,start+.31,reveal)
			courses[j].visible = raise>.0
			courses[j].position.y = .045+.076*raise
			courses[j].scale.y = maxf(.001,raise)
	for i in H.TOTAL:
		lamps[i].visible = i<H.count(s) or (i==H.count(s) and u>0.)
		if lamps[i].visible: lamps[i].scale.y = 1. if i<H.count(s) else maxf(.002,u)

func point(game,i: int) -> Vector2:
	return game.screen_point(root.global_position+cell(i)+U*.16)

func emitter(game) -> Vector2:
	return game.screen_point(origin.global_position+U*.28)

func target(game,id: int) -> Vector2:
	if id==H.ENTRY: return emitter(game)
	if id==H.EYE: return eye(game)
	return point(game,id)

func eye(game) -> Vector2:
	return game.screen_point(goal.global_position+U*.28)

func slot(j: int) -> Rect2:
	return Rect2(814+j*202,355,191,84)

func source_point(game,i: int) -> Vector2:
	return game.screen_point(lamps[FINS[i]].global_position+U*1.065)

func splitter(game) -> Vector2:
	return game.screen_point(lamps[SPLITTER].global_position+U*1.065)

func lens_point(game,j: int) -> Vector2:
	return game.screen_point(root.global_position+lenses[j])

func receiver(game,i: int) -> Vector2:
	return game.screen_point(root.global_position+ports[i])

func hit(game,p: Vector2) -> int:
	if n<H.TOTAL:
		if p.distance_to(eye(game))<31: return 25
		for i in H.PLATES[n][2]:
			if point(game,i).distance_to(p)<29: return i
		if HINT.has_point(p): return 26
	for k in 4:
		if game.north.organ.button(4+k).has_point(p): return 30+k
	return -1

class PressTimes:
	var key: Array
	var times := PackedFloat64Array()
	func calculate(trial):
		times.append(trial.print_time(false))
		times.append(trial.print_time(true) if not H.reserved(trial) else times[0])

var pending: PressTimes
var request := -1
var key := []
var times := PackedFloat64Array()
var refresh := 0.

func finish_request():
	if request<0: return
	WorkerThreadPool.wait_for_task_completion(request)
	request = -1
	if pending.key==key: times = pending.times
	pending = null

func compare(s,dt: float):
	if request>=0 and WorkerThreadPool.is_task_completed(request): finish_request()
	if not s.fleet.has("helio"): return
	var f: Dictionary = s.fleet.helio
	var tracing: bool = held==H.ENTRY and pressed==n and chain.back()==H.EYE
	if n>=H.TOTAL or n<0 or not trace.solved or (shown!=mask and not tracing) or mask!=f.mask or n!=H.draft(s):
		key = []
		times.clear()
		return
	var current := [n,shown,f.printed,f.jobs.duplicate(),f.get("reserve"),s.brass>=H.FOIL,H.heated(s),
		s.drive,s.governor,s.couplings[4],s.Honey.gear(s),s.Honey.shifting(s),s.reserve>0.,s.queued_winds,f.get("split")]
	if key!=current:
		key = current
		times.clear()
		refresh = 0.
	refresh -= dt
	if request>=0 or refresh>0.: return
	refresh = .25
	pending = PressTimes.new()
	pending.key = key
	var trial = s.simulation_copy()
	trial.fleet.helio.mask = shown
	request = WorkerThreadPool.add_task(pending.calculate.bind(trial),false,"Press times")

func press(game,p: Vector2) -> bool:
	held = -1
	if not inside:
		var entrance: Rect2 = game.north.RIDGE_LINK if game.north.fjord.close else LINK
		if game.north.fjord.inside and H.open(game.state) and entrance.has_point(p):
			held = 50
			return true
		return false
	pressed = n
	if not side and H.can_split(game.state) and splitter(game).distance_to(p)<30:
		exposure = H.count(game.state)
		held = DRAG_LIGHT
		return true
	if not side and H.can_focus(game.state):
		exposure = H.count(game.state)
		if source_point(game,maxi(0,exposure-H.TOTAL+2)).distance_to(p)<31:
			held = 27
			return true
	if not side and H.reserved(game.state):
		held = 28 if HINT.has_point(p) else hit(game,p)
		if held<30 and held!=28: held = -1
		return true
	if not side and n<H.TOTAL and emitter(game).distance_to(p)<27:
		held = H.ENTRY
		rewind_to = -1
		looped = false
		chain = [H.ENTRY]
		layouts = [mask]
		stops = H.stops(n,chain,mask)
		show_turn(game.north)
		until = 0
		hint = -1
		return true
	held = 51 if side else hit(game,p)
	preview = -1
	if held in range(25):
		until = 0
		move(game,p)
	return true

func stock(p: Vector2) -> int:
	for k in 2:
		if slot(k).has_point(p): return k
	return -1

func warn(text: String):
	feedback = text
	until = Time.get_ticks_msec()+2400

func release(game,p: Vector2):
	var a := held
	if a==H.ENTRY: move(game,p)
	held = -1
	if a==H.ENTRY:
		if inside and pressed==n and chain.back()==H.EYE and stock(p)>=0:
			if H.expose(game.state,n,layouts.front(),layouts.back(),stock(p)==1):
				sync(game.north,game.state)
				until = 0
				game.play_sound(game.SEAT,-6.)
				game.save()
				return
			if not trace.solved: warn("Light every star before reaching the eye")
			elif stock(p)==1 and game.state.brass<H.FOIL: warn("Not enough brass   •   Try free copper")
			else: warn("Press unavailable   •   The original mirrors are unchanged")
		elif inside and pressed==n and chain.back()==H.EYE and eye(game).distance_to(p)<31:
			if H.align(game.state,n,layouts.front(),layouts.back()):
				sync(game.north,game.state)
				game.play_sound(game.LATCH,-6.)
				game.save()
				return
			warn("Light every star before reaching the eye")
		show_turn(game.north)
		return
	if a in range(25):
		preview = -1
		show_turn(game.north)
	if a==51:
		game.north.view_press(game)
		return
	if a==50:
		var entrance: Rect2 = game.north.RIDGE_LINK if game.north.fjord.close else LINK
		if entrance.has_point(p): game.north.view_press(game)
		return
	if not inside or a<0 or pressed!=n: return
	var s = game.state
	if a==DRAG_LIGHT:
		for j in lenses.size():
			if (lens_point(game,j).distance_to(p)<30 or split_label(game,j).has_point(p)) and H.split(s,exposure,j+1):
				sync(game.north,s)
				game.play_sound(game.SEAT,-6.)
				game.save()
				break
		return
	if a==28:
		if HINT.has_point(p) and H.cancel(s):
			sync(game.north,s)
			game.play_sound(game.LATCH,-8.)
			game.save()
		return
	if a==27:
		if receiver(game,maxi(0,exposure-H.TOTAL+2)).distance_to(p)<32 and H.focus(s,exposure):
			sync(game.north,s)
			game.play_sound(game.SEAT,-6.)
			game.save()
		return
	if a==25:
		var k := stock(p)
		if not trace.solved: warn("Send the beam through every star to the teal eye")
		elif k<0: warn("Drag from the eye to a plate on the right")
		elif not H.feed(s,k==1): warn("Use copper or wait for brass and a free shaft")
		else:
			sync(game.north,s)
			until = 0
			game.play_sound(game.SEAT,-6.)
			game.save()
		return
	if hit(game,p)!=a: return
	if a==26:
		if trace.solved: warn("Drag from the teal eye to copper or foil")
		else: hint = H.hint(n,mask)
		return
	if a<25:
		if not H.turn(s,a): return
		sync(game.north,s)
		game.play_sound(game.LATCH,-10.)
	else:
		if a==33: s.Honey.allocate(s,0)
		else:
			if s.Honey.shifting(s): s.Honey.allocate(s,0)
			s.Honey.shift(s,a-30)
		game.play_sound(game.SHIFT,-6.)
	until = 0
	game.save()

func split_label(game,j: int) -> Rect2:
	return Rect2(lens_point(game,j)+Vector2(24 if j==0 else -140,-16),Vector2(116,32))

func guide_split(h,g):
	var lamp := splitter(g)
	h.ring(lamp,25,h.GOLD)
	for j in 2:
		var p := lens_point(g,j)
		var ink = h.MINT if j==0 else h.GOLD
		h.draw_dashed_line(lamp,p,ink,2,6)
		h.ring(p,20,ink)
		var r := split_label(g,j)
		var text := ("Now" if j==0 else ("Auto" if H.auto_next(g.state) else "Next"))+"  −%.2f"%H.savings(g.state,j+1)
		h.panel(r.position.x,r.position.y,r.size.x,r.size.y,h.INK,ink,9)
		h.label(r.position.x,r.position.y+22,text,16,ink,true,r.size.x)
	if held==DRAG_LIGHT and lamp.distance_to(g.north.pointer)>4:
		g.north.arrow(h,lamp,g.north.pointer,h.GOLD)

func guide_heat(h,g,i: int):
	var a := source_point(g,i)
	var b := receiver(g,i)
	h.ring(a,24,h.GOLD)
	h.ring(b,20,h.MINT)
	var to: Vector2 = g.north.pointer if held==27 else b
	if to.distance_squared_to(a)>16.: g.north.arrow(h,a,to,h.GOLD)

func overlay(h) -> Array:
	var g = h.game
	var s = g.state
	var f: Dictionary = s.fleet.helio
	var title := "Heliograph   •   %d / 24 plates"%f.printed
	if side:
		if f.printed==H.TOTAL: g.north.ridge_link(h,"Rimeworks   [N]","Trace a route across the ice")
		return [title,"Tap or press V to return to the mirrors"]
	if f.printed<H.TOTAL:
		title = "%d / 24 printed   •   Next print +%s brass / turn"%[f.printed,h.amount(s.North.trade_gain(s,.26))]
	var tip := "Light every star and reach the teal eye   •   Tap mirrors or drag from gold"
	h.panel(791,116,440,550,h.INK,h.EDGE,20)
	h.label(814,158,"Heliograph",26,h.WHITE,true)
	if n<H.TOTAL:
		var reward := "Heat at 4 prints" if f.printed<4 else ("Auto heat at 8" if f.printed<8 else "Rimeworks at 24")
		if f.printed>=8 and f.printed<H.PREHEAT_AT: reward = "Preheat at 12"
		h.label(1013,158,reward,17,h.GOLD,false,190)
		var stars: Array = H.PLATES[n][3]
		var lit := 0
		for i in stars:
			var p := point(g,i)
			var on: bool = trace.lit&(1<<i)!=0
			if on: lit += 1
			h.ring(p,22,h.MINT if on else h.GOLD)
		if held in range(25): h.ring(point(g,held),30,h.GOLD)
		elif hint>=0: h.ring(point(g,hint),31,h.MINT)
		var eye_pos := eye(g)
		if held!=H.ENTRY: h.ring(eye_pos,25,h.MINT)
		h.label(814,202,"Plate %02d   •   %d / %d stars"%[n+1,lit,stars.size()],20,h.GOLD,true)
		var note := "Drag gold light through mirrors to the eye"
		var label := "Show a mirror to turn"
		var full: bool = f.jobs.size()==2
		var booked := H.reserved(s)
		var direct: bool = held==H.ENTRY and pressed==n and chain.back()==H.EYE and trace.solved
		var carrying := held==H.EYE or direct
		var ready: bool = trace.solved and (shown==mask or direct)
		var quoted: bool = ready and times.size()==2 and key and key[0]==n and key[1]==shown and key[2]==f.printed and key[4]==f.get("reserve") and key[5]==(s.brass>=H.FOIL) and key[6]==H.heated(s)
		if held==H.ENTRY and not direct:
			var head := target(g,chain.back())
			h.ring(head,24,h.CORAL if rewind_to>=0 else h.GOLD)
			for id in stops:
				var end := target(g,id)
				h.draw_dashed_line(head,end,h.MINT,3,7)
				h.draw_circle(head.lerp(end,.24+.52*(Time.get_ticks_msec()%900)/900.),4,h.MINT)
				h.ring(end,20 if id==H.EYE else 26,h.MINT)
			note = "Drag to a teal ring to turn the beam"
			label = "Slide back one mirror to undo"
			tip = "Release away from the eye to cancel"
			if looped:
				note = "Loop undone   •   Try the other turn"
			if stops.is_empty():
				note = "Missed a star" if chain.back()==H.EYE else "Dead end"
				if rewind_to>=0:
					var fork := target(g,chain[rewind_to])
					h.ring(fork,22,h.GOLD)
					h.draw_arc(fork,30,0,TAU,48,h.GOLD,3,true)
					label = "Return to the double gold ring"
					tip = "Keep the path up to this mirror   •   Release away to cancel"
		elif held in range(25):
			note = "Path complete" if trace.solved else "Preview   •   Follow the reflected beam"
			label = "Release to turn   •   Slide away to cancel" if preview>=0 else "Release to keep the original path"
			tip = "Release to keep the reflection" if trace.solved else "Turn mirrors to light every star and reach the teal eye"
		elif booked:
			var metal := "Foil" if f.reserve else "Copper"
			note = metal+" reserved   •   Feeds at the next opening"
			label = "Cancel and refund 4M brass" if f.reserve else "Cancel copper reservation"
			tip = "Four prints unlock the heat beam   •   Eight unlock automatic heat"
			if H.can_split(s):
				guide_split(h,g)
				note = "Drag the circled lamp to Now or Next"
				tip = "Numbers show turns saved   •   Choose one plate"
				if H.auto_next(s):
					note = "Next saves 20% of its turns automatically"
					tip = "Drag the lamp to Now to switch   •   Numbers show turns saved"
			elif f.has("split"):
				tip = "Finishing pass   •   45% fewer remaining turns" if f.split==H.NOW else "Next plate preheated   •   20% fewer turns"
			elif H.auto_next(s):
				tip = "Unused heat shortens the next print   •   At 40% drag to Now to switch"
			elif f.printed>=8:
				tip = "At 40% route the eighth lamp to save turns on either plate"
			elif H.can_focus(s):
				guide_heat(h,g,0)
				tip = "Drag gold light to the teal rim   •   Cut press torque by 40%"
			elif f.printed>=4: tip = "At 40% drag gold light to teal to soften this plate"
		elif ready:
			label = "Drag the teal eye to reserve a plate" if full else "Drag the teal eye to a plate"
			note = "Finish times include the queue" if f.jobs else "Choose a plate to start printing"
			tip = "Aim the next path while this plate prints"
			if full:
				note = "Reserve now to feed the next opening"
				tip = "Cancel any reservation for a full refund"
				if f.printed>=4:
					note = "Reserve to unlock the heat beam"
					tip = "At 40% drag gold light to teal   •   Reduce pressure by 40%"
				if f.printed>=8: note = "Reserve for automatic heat   •   −40% pressure"
			if full and f.printed>=8: tip = "Heat eases the current load as soon as you reserve"
			if direct:
				note = "All stars lit   •   Release on eye to keep"
				label = "Keep dragging to reserve a plate" if full else "Keep dragging to print"
				tip = "Compare both plates   •   Release away to cancel"
			if carrying and stock(g.north.pointer)>=0:
				var foil := stock(g.north.pointer)==1
				if direct: note = "All stars lit   •   Slide away to cancel"
				var action := "reserve" if full else ("queue" if f.jobs else "print")
				label = "Release to %s %s"%[action,"foil for 4M" if foil else "free copper"]
				if foil and s.brass<H.FOIL: label = "Need 4M brass   •   Slide to copper"
			if carrying and quoted:
				if s.brass<H.FOIL: tip = "Copper is free   •   Need "+h.amount(ceili(H.FOIL-s.brass))+" more brass for foil"
				elif is_inf(times[0]): tip = "Drive stalled   •   Try Reduction"
				elif is_inf(times[1]): tip = "Foil would stall   •   Use copper or change gear"
				elif times[0]>times[1]+.1: tip = "Foil saves ~"+h.duration_text(times[0]-times[1])+"   •   Costs 4M brass"
				else: tip = "Copper finishes as soon or sooner   •   Keep 4M brass"
		elif hint>=0:
			note = "Turn the mirror circled in teal"
		elif not ready:
			h.ring(emitter(g),26,h.GOLD)
		h.label(814,243,note,17,h.WHITE)
		h.panel(814,279,391,45,h.PANEL,h.MINT if ready else h.EDGE,11)
		h.label(814,308,label,17,h.MINT if ready else h.WHITE,false,391)
		if booked:
			h.panel(814,355,392,84,h.PANEL,h.GOLD,14)
			var status := "Press pressure   −40%" if H.heated(s) else "Next plate secured"
			if H.auto_next(s): status = "Auto preheat   •   Next plate −20% turns"
			if H.can_split(s):
				status = "%s now   •   %s next"%["Foil" if f.jobs[0] else "Copper","Foil" if f.jobs[1] else "Copper"]
			elif f.has("split"): status = "Finishing pass engaged" if f.split==H.NOW else "Next plate preheated"
			h.label(814,383,status,18,h.GOLD,true,392)
			var eta := "Calculating finish time"
			if quoted: eta = "Batch finishes in ~"+h.duration_text(times[0]) if is_finite(times[0]) else "Drive stalled"
			h.label(814,416,eta,17,h.WHITE,false,392)
		else:
			for k in 2:
				var r := slot(k)
				var ink: Color = h.GOLD if k else h.MINT
				var over := carrying and r.has_point(g.north.pointer)
				var line := "%.2f turns"%H.cycles(n,k==1)
				if quoted: line = "~"+h.duration_text(times[k]) if is_finite(times[k]) else "Stall"
				if k==1 and s.brass<H.FOIL: line = "Need "+h.amount(ceili(H.FOIL-s.brass))
				h.panel(r.position.x,355,191,84,h.PANEL,ink if ready else h.EDGE,14)
				if over: h.panel(r.position.x+4,359,183,76,h.INK.lerp(ink,.14),ink,10)
				h.label(r.position.x,382,"Foil   •   4M" if k else "Copper   •   free",18,ink,true,191)
				h.label(r.position.x,416,line,17,h.WHITE,false,191)
			if carrying:
				var to: Vector2 = g.north.pointer
				if to.x>780.: to = Vector2(780.,to.y)
				if eye_pos.distance_to(to)>14: g.north.arrow(h,eye_pos,to,h.MINT)
	else:
		h.label(814,255,"All twenty-four paths aligned",22,h.GOLD,true)
		h.label(814,311,"%d foil plates printed"%f.quick,18,h.WHITE)
		tip = "Printing the final plates" if H.active(s) else "The heliograph is complete   •   V to inspect the sun dial"
	if n==H.TOTAL and H.active(s):
		var i: int = f.printed-H.TOTAL+2
		var ready := H.can_focus(s)
		var hot := H.heated(s)
		var label := "Focus at 40%%   •   Plate %d"%(f.printed+1)
		if hot:
			label = "Focused   •   40% less press torque"
			tip = "Auto can trade the saved torque for more speed" if s.Honey.shifting(s) else "Less torque needed   •   Check a faster gear"
		elif ready:
			guide_heat(h,g,i)
			label = "Drag the gold light to the teal rim"
			tip = "Focus heat to soften the plate   •   Printing continues on its own"
		h.panel(814,352,391,86,h.PANEL,h.MINT if hot else h.GOLD,12)
		h.label(814,383,label,18,h.MINT if hot else h.GOLD,true,391)
		var load := H.pressure(s)
		var note := "Press   %.1f → %.1f N·m"%[load,load*H.HEAT_LOAD] if not hot else "Press   %.1f N·m"%load
		h.label(814,418,note,17,h.WHITE,false,391)
	if f.printed==H.TOTAL:
		h.panel(814,360,391,46,h.PANEL,h.GOLD,11)
		h.label(814,390,"Rimeworks   [N]",18,h.GOLD,true,391)
	var info := "Idle   •   Two plate slots"
	if f.jobs:
		info = "%s   •   %d%%   •   %d waiting"%["Foil" if f.jobs[0] else "Copper",100*H.progress(s),f.jobs.size()-1]
		h.panel(814,505,392,8,h.PANEL,h.EDGE,3)
		h.draw_line(Vector2(814,509),Vector2(814+392*H.progress(s),509),h.GOLD,5,true)
	elif f.printed==H.TOTAL: info = "All plates printed"
	var v: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
	if H.active(s) and v.z<=0.: tip = "Stalled   •   Choose 24 → 40 and press 1"
	if held<0 and Time.get_ticks_msec()<until: tip = feedback
	h.label(814,487,info,18,h.WHITE,true)
	if H.active(s):
		var share: float = H.load_at(s)*s.Honey.ratio(s.Honey.gear(s))
		var rpm: float = s.Honey.rpm(s)*H.ratio(s)
		h.label(814,543,"Press   %.2f rpm   •   Draws %.1f N·m at drive"%[rpm,share],16,h.WHITE)
	h.label(814,575,"Total drive load   %.1f / %.1f N·m"%[v.x,v.y],17,h.MINT)
	for k in 4:
		var r: Rect2 = g.north.organ.button(k+4)
		var on: bool = s.Honey.shifting(s) if k==3 else k==s.Honey.gear(s)
		var ink: Color = h.GOLD if on else h.WHITE
		h.panel(r.position.x,r.position.y,r.size.x,r.size.y,h.PANEL,ink if on else h.EDGE,11)
		h.label(r.position.x,r.position.y+29,["24 → 40","32 → 32","40 → 24","Auto"][k],16,ink,false,r.size.x)
	return [title,tip]
