extends RefCounted
const R = preload("res://rime.gd")
const Yard = preload("res://planetary.gd")
const M = preload("res://metalwork.gd")
const U := Vector3.UP
const Z := Vector3.BACK
const X := Vector3.RIGHT
const OFFSET := X*20.
const GOLD := Color("eebb63")
const SEAM := Color("b96937")
const DARK := Color("142439")
const SEA := Color("13616a")
const ICE := Color("97e5ea")
const PAINT := [Color("18747c"),Color("a3442c"),Color("434780")]
const HEIGHT := [.28,.76,1.83,2.44,3.53,4.41]
const LINK := Rect2(814,360,391,46)
const RIG := Rect2(1003,128,202,43)
const PREPARE := Rect2(814,204,392,63)
const BRAKE := Rect2(814,522,392,46)
var root: Node3D
var line := []
var moving_bed: Node3D
var fixed_bed: Node3D
var bridge: MeshInstance3D
var posts := []
var works: Node3D
var deployed := false
var sun: Node3D
var ring: Node3D
var carrier: Node3D
var planets := []
var arm: Node3D
var trolley: Node3D
var rope: Node3D
var hook: Node3D
var towns := []
var meshes := {}
var inside := false
var side := false
var held := -1
var prior := -1
var site := -1
var destination := -1
var path := []
var offer := {}

var lifted := -1
var last_order: Array = [-1]
var status := ""
var until := 0

func plan_lantern(s,target: int):
	destination = target
	path = R.lantern_path(s,target)
	site = path.front() if path else -1

static func place(i: int) -> Vector3:
	return Z.rotated(U,R.STOPS[i]*R.STEP)*R.RADII[i]

func section(kind: int,tier: int):
	var m := M.new(true)
	var enamel: Color = PAINT[kind]
	var sides: int = [8,6,12][kind]
	if tier==0:
		m.shell([[1.27,0.,DARK],[1.53,.12,SEAM],[1.53,.24,GOLD],[1.36,.33,enamel],[1.39,.44,DARK],[1.35,.48,GOLD]],16)
		m.disk(1.35,.46,.04,GOLD,16,true)
		for j in 16: m.bar(j*PI/8,1.35,1.48,.09,.26,.24,enamel)
	elif tier==1 or tier==2:
		var h: float = HEIGHT[tier+1]-HEIGHT[tier]
		var r := 1.18 if tier==1 else 1.04
		m.disk(r,h*.5,h,enamel if tier==1 else DARK,sides,true)
		m.ring(r-.15,r+.09,h-.07,.14,GOLD,sides)
		var apothem := r*cos(PI/sides)
		for j in sides:
			var a := (j+.5)*TAU/sides
			m.bar(a,apothem-.012,apothem+.061,.42,h*.45,h*.74,DARK)
			m.bar(a,apothem+.061,apothem+.086,.265,h*.45,h*.54,ICE if tier==2 else Color("ffe586"))
			m.bar(a,apothem+.085,apothem+.104,.29,h*.49,.046,SEAM)
			m.bar(a-PI/sides,r-.06,r+.065,.085,h*.45,h*.9,GOLD)
	elif tier==3:
		var roofs := [
			[[1.28,0.,DARK],[1.28,.09,GOLD],[1.03,.24,enamel],[.98,.3,ICE],[.57,.72,enamel],[.46,.79,GOLD],[.31,1.09,enamel]],
			[[1.29,0.,DARK],[1.29,.09,GOLD],[.76,.43,enamel],[.91,.49,GOLD],[.47,.81,enamel],[.58,.88,SEAM],[.31,1.09,enamel]],
			[[1.25,0.,DARK],[1.25,.1,GOLD],[1.08,.34,enamel],[1.01,.55,enamel],[.83,.77,ICE],[.63,.89,enamel],[.31,1.09,GOLD]]]
		m.shell(roofs[kind],sides)
	else:
		m.disk(.35,.042,.084,GOLD,12,true)
		m.disk(.256,.275,.386,Color("fff595"),8,true)
		m.shell([[.395,.452,DARK],[.39,.536,GOLD],[.052,.881,enamel]],sides)
		for j in 4: m.bar(j*PI/2,.23,.287,.068,.276,.4,SEAM)
	return m.bake()

func terrain(map,base):
	var c = map.city
	var ice := M.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 325
	for i in 12:
		var p := place(i)
		var kind := i%3
		var levels := []
		for t in 5:
			var key := kind*5+t
			if not meshes.has(key): meshes[key] = section(kind,t)
			var part := MeshInstance3D.new()
			part.mesh = meshes[key]
			part.material_override = c.metal
			root.add_child(part)
			part.hide()
			levels.append(part)
		towns.append(levels)
		# Pile foundations and the shared shelf stay below the incoming
		# train. The western gap lets the press shaft reach the sun.
		c.drum(base,p-U*2.22,.34,4.38,DARK,1.74,9)
		c.drum(base,p+U*.027,1.75,.14,SEA,1.68,12)
		c.drum(base,p+U*.172,1.68,.155,GOLD,1.62,12)
		c.drum(base,p+U*.262,1.6,.036,DARK,1.55,12)
		for j in 17:
			var v := (p.normalized()).rotated(U,rng.randf_range(-1.41,1.41))
			var foot := p+v*rng.randf_range(1.23,2.54)-U*3.4
			if absf(foot.z)<2.86 and foot.x<0.: continue
			var h := rng.randf_range(2.61,4.41)
			var r := rng.randf_range(.29,.87)
			map.coast.shoal(ice,foot,r,h,[SEA,DARK,Color("397791")][j%3],v*.29,6)
			if j%2: map.coast.shoal(ice,foot+U*h*.71+v*.18,r*.75,h*.33,ICE,v*.112,6)
		var q := place((i+1)%12)
		var beam = c.group(base,(p+q)*.5-U*.93)
		beam.rotation.y = atan2(p.x-q.x,p.z-q.z)
		var distance := p.distance_to(q)
		c.box(beam,Vector3.ZERO,Vector3(1.51,.76,distance),SEA)
		for side in [-1,1]:
			c.box(beam,X*.63*side+U*.413,Vector3(.134,.127,distance),GOLD)
		for j in 9:
			var foot := p.lerp(q,j/9.)-U*4.5
			foot += foot.slide(U).normalized()*rng.randf_range(-1.46,1.07)
			map.coast.shoal(ice,foot,rng.randf_range(1.23,2.59),rng.randf_range(2.2,3.96),[DARK,SEA,Color("243b58")][j%3],Vector3.ZERO,7)
	ice.attach(works,c.metal)

func gearbox(map,base):
	var c = map.city
	moving_bed = c.group(root,Vector3.ZERO)
	for j in 5:
		var p := X*(j-4)*3.2
		line.append(map.wheel(root,p,32,c.COPPER if j%2==0 else c.BRASS))
		posts.append(c.drum(moving_bed,p-U*.54,.192,1.,GOLD,.192,10))
	bridge = c.box(moving_bed,-X*7.-U*1.33,Vector3(14.,.65,1.23),DARK)
	# Submit one rigid casting for the rest of the campaign. Keep the
	# individual parts for rewinds, replay and earlier save snapshots.
	fixed_bed = moving_bed.duplicate()
	root.add_child(fixed_bed)
	map.Batch.bake_upright(fixed_bed,c.metal)
	c.drum(base,U*.61,.215,1.23,GOLD,.21,16)
	c.drum(base,U*.71,.49,.71,SEA,3.43,48)
	c.drum(base,U*1.1,3.46,.13,GOLD,3.45,48)
	c.drum(base,U*1.2,3.4,.08,DARK,3.38,48)
	var deck := U*1.39
	sun = map.wheel(works,deck,24,c.BRASS)
	ring = c.group(works,deck)
	var rim := MeshInstance3D.new()
	rim.mesh = Yard.annulus()
	rim.material_override = c.metal
	ring.add_child(rim)
	carrier = c.group(works,deck)
	var frame := M.new(true)
	frame.disk(.41,.35,.17,SEA,24,true)
	for j in 3:
		var theta := j*TAU/3
		var p := Z.rotated(U,theta)*2.1
		planets.append(map.wheel(carrier,p,18,c.COPPER))
		frame.bar(theta,.18,2.23,.175,.29,.118,GOLD)
		frame.bar(theta,.42,2.06,.096,.37,.046,SEA)
		c.drum(carrier,p+U*.24,.118,.4,SEA,.117,12)
		c.drum(carrier,p+U*.467,.156,.074,GOLD,.143,12)
	frame.attach(carrier,c.metal)

func build(map):
	var c = map.city
	root = c.group(map,Vector3.ZERO)
	works = c.group(root,Vector3.ZERO)
	var base = c.group(works,Vector3.ZERO)
	terrain(map,base)
	gearbox(map,base)
	arm = c.group(works,Vector3.ZERO)
	var mast = c.group(arm,Vector3.ZERO)
	c.drum(mast,U*4.32,.24,5.08,GOLD,.19,16)
	for y in [2.,2.44,4.17,6.57,6.97]:
		c.drum(mast,U*y,.494,.186,SEA,.47,12)
		c.drum(mast,U*(y+.124),.492,.071,GOLD,.511,12)
	for j in 4:
		var spar = c.group(mast,Vector3.ZERO)
		spar.rotation.y = j*PI/2
		c.box(spar,U*4.38+Z*.356,Vector3(.093,4.48,.105),SEAM)
	c.drum(mast,U*7.286,.523,.427,SEA,.063,12)
	c.drum(mast,U*7.53,.101,.173,c.LIT,.026,8)
	for side in [-1,1]:
		for y in [6.38,6.83]:
			c.box(mast,X*.242*side+Z*3.76+U*y,Vector3(.079,.083,13.12),GOLD)
		for j in 24:
			var part = c.box(mast,X*.241*side+Z*(j*.546-2.525)+U*6.61,Vector3(.07,.073,.704),SEA)
			part.rotation.x = .7 if j%2 else -.7
	c.box(mast,-Z*2.14+U*6.314,Vector3(1.01,.79,1.27),DARK)
	for j in 4:
		c.box(mast,-Z*(1.64+j*.31)+U*6.32,Vector3(1.073,.826,.085),GOLD)
	trolley = c.group(arm,Z*3.)
	c.box(trolley,U*6.24,Vector3(.72,.232,.6),SEA)
	c.box(trolley,U*6.094,Vector3(.576,.1,.546),GOLD)
	rope = c.group(trolley,Vector3.ZERO)
	for side in [-1,1]:
		c.drum(rope,X*.139*side,.031,1.,GOLD,.031,8)
	hook = c.group(trolley,Vector3.ZERO)
	c.drum(hook,Vector3.ZERO,.317,.147,SEA,.312,8)
	c.drum(hook,-U*.106,.24,.085,GOLD,.219,8)
	for node in [base,mast,trolley,rope,hook]:
		if node==trolley: continue
		map.Batch.bake_upright(node,c.metal)

# The last exposure pays out a telescoping bed. Each bearing rises
# from the bed before its wheel seats at full pitch diameter. Keep
# the actual joints on the pitch plane, even during the reveal.
func deploy(u: float):
	var span := smoothstep(.02,.64,u)
	bridge.visible = span>0.
	bridge.scale.x = maxf(.001,span)
	bridge.position.x = -14.+7.*span
	for j in 5:
		var at := .16+.125*j
		var lift := smoothstep(at,at+.08,u)
		posts[j].visible = lift>0.
		posts[j].scale.y = maxf(.001,lift)
		posts[j].position.y = -1.04+.5*lift
		var seat := smoothstep(at+.08,at+.18,u)
		line[j].visible = seat>0.
		line[j].get_child(0).scale.y = maxf(.001,seat)
	fixed_bed.visible = u>=.74
	moving_bed.visible = not fixed_bed.visible
	var raise := smoothstep(.84,1.,u)
	works.visible = raise>0.
	works.scale.y = maxf(.001,raise)
	# Keep the rising planetary stage clear of the seated input wheel.
	works.position.y = .18*(1.-raise)
	deployed = u>=1.

func sync(map,s):
	var ready := R.open(s)
	if not ready and not (s.Helio.count(s)==23 and s.Helio.active(s)):
		if root: root.hide()
		return
	if ready: R.init(s)
	if not root: build(map)
	root.show()
	root.position = map.sunpress.root.position+OFFSET
	var phi: float = map.sunpress.output_phase
	for j in 5:
		phi = map.city.mesh_phase(PI/2,phi,112 if not j else 32,32)
		line[j].rotation.y = fmod(phi,TAU)
	if not ready or not deployed: deploy(1. if ready else s.Helio.progress(s))
	# The planetary clutch is open until the exposure ends.
	var phase := R.angles(s) if ready else [0.,0.,0.]
	sun.rotation.y = fmod(phase[0],TAU)
	ring.rotation.y = fmod(phase[1],TAU)
	carrier.rotation.y = fmod(phase[2],TAU)
	for k in 3:
		planets[k].rotation.y = fmod(map.city.mesh_phase(k*TAU/3,phase[0]-phase[2],24,18),TAU)
	if not ready:
		plan_lantern(s,-1)
		if not last_order.is_empty() and last_order[0]!=-1:
			for town in towns:
				for part in town: part.hide()
			last_order = [-1]
		arm.rotation.y = R.HOME*R.STEP
		trolley.position.z = 3.2
		hook.position.y = 5.917
		rope.position.y = (6.064+5.917)*.5
		rope.scale.y = 6.064-5.917
		return
	var r: Dictionary = s.fleet.rime
	if destination>=0 and r.tiers[destination]==5: plan_lantern(s,-1)
	# Landed sections keep their transforms until another delivery or
	# a restored save changes the skyline.
	if last_order!=r.order:
		last_order = r.order.duplicate()
		for i in 12:
			for j in 5:
				var part = towns[i][j]
				if j>=r.tiers[i]:
					part.hide()
					continue
				part.show()
				part.position = place(i)+U*HEIGHT[j]
				part.rotation.y = R.STOPS[i]*R.STEP
				part.scale.y = 1.
	var angle := R.head(s)*R.STEP
	var reach := 3.2
	var height := 5.917
	if r.jobs:
		var job: Dictionary = r.jobs.front()
		var i: int = job.site
		var tier: int = job.tier
		var span := R.cycles(job)
		var turn := absf(job.steps)/32.
		var lift: float = job.hoist
		var travel := R.progress(s)*span
		# Only the middle stroke couples the boom to the planetary
		# output. Take-up and lowering spend output travel on the drum.
		var offset := clampf(travel-lift*.14,0.,turn)
		angle = job.start*R.STEP+signf(job.steps)*offset*TAU
		var out := smoothstep(0.,lift*.24+turn,travel)
		var lower := smoothstep(lift*.24+turn,lift*.7+turn,travel)
		var back := smoothstep(lift*.7+turn,span,travel)
		reach = lerpf(3.2,R.RADII[i],out*(1.-smoothstep(.45,1.,back)))
		var size: float = HEIGHT[tier+1]-HEIGHT[tier]
		var y := lerpf(5.77-size,HEIGHT[tier],lower)
		height = lerpf(y+size+.147,5.917,smoothstep(0.,.45,back))
		var section = towns[i][tier]
		section.show()
		section.position = Z.rotated(U,angle)*lerpf(3.2,R.RADII[i],out)+U*y
		section.rotation.y = angle
		section.scale.y = .005+.995*smoothstep(0.,lift*.14,travel)
		section.position.y += size*(1.-section.scale.y)
	arm.rotation.y = angle
	trolley.position.z = reach
	hook.position.y = height
	rope.position.y = (6.064+height)*.5
	rope.scale.y = 6.064-height

func point(game,i: int) -> Vector2:
	if i==R.MAST: return game.screen_point(root.global_position+U*7.62)
	var n: int = game.state.fleet.rime.tiers[i]
	return game.screen_point(root.global_position+place(i)+U*HEIGHT[n])

func lever(game,k: int) -> Vector2:
	return game.screen_point(root.global_position+Vector3(2.28*(2*k-1),1.8,0.))

func hit(game,p: Vector2) -> int:
	for k in 2:
		if p.distance_to(lever(game,k))<34: return 20+k
	var best := 37.
	var index := -1
	for i in 12:
		var d := point(game,i).distance_to(p)
		if d<best:
			index = i
			best = d
	return index

func card(k: int) -> Rect2:
	return Rect2(814+134*k,319,124,77)

func pin_at(p: Vector2) -> int:
	for k in 3:
		if card(k).has_point(p): return k
	return -1

func press(game,p: Vector2) -> bool:
	held = -1
	offer = {}
	if not inside:
		var entrance: Rect2 = game.north.RIDGE_LINK if game.north.sunpress.side else LINK
		if game.north.sunpress.inside and R.open(game.state) and entrance.has_point(p):
			held = 50
			return true
		return false
	if side:
		held = 51
		return true
	if RIG.has_point(p) and R.count(game.state)<R.TOTAL:
		held = 41
		return true
	if BRAKE.has_point(p):
		held = 40
		return true
	for k in 3:
		if card(k).has_point(p):
			held = 30+k
			return true
	for k in 4:
		if game.north.organ.button(k+4).has_point(p):
			held = 44+k
			return true
	held = hit(game,p)
	if R.can_light(game.state) and R.reaches(game.state,R.MAST) and point(game,R.MAST).distance_to(p)<29:
		held = R.MAST
	if held in range(12): offer = R.dispatch(game.state,held,R.capacity(game.state))
	lifted = R.count(game.state)
	return true

func warn(text: String):
	status = text
	until = Time.get_ticks_msec()+2600

func release(game,p: Vector2):
	var s = game.state
	var a := held
	held = -1
	if a==50:
		var entrance: Rect2 = game.north.RIDGE_LINK if game.north.sunpress.side else LINK
		if entrance.has_point(p): game.north.view_rime(game)
		return
	if a==51:
		game.north.view_rime(game)
		return
	if a<0 or not inside: return
	var i := hit(game,p)
	var r: Dictionary = s.fleet.rime
	if a==41:
		if not RIG.has_point(p): return
		if not R.toggle(s):
			warn("Drag a teal neighbour to the gold pier on five lifts")
			return
		warn("Automatic lines at 12% travel" if R.automatic(s) else "Manual bracing   •   Existing line stays attached")
	elif a in [20,21]:
		if i<0 or i>=12: return
		if not R.submit(s,i,a-20):
			if r.jobs.size()>=R.capacity(s): warn("Queue full   •   Refund the last lift or let one finish")
			elif not R.ready(s,i): warn("Raise a neighbouring tower for support first")
			elif s.Honey.pending(s): warn("Wait for the Apiary shaft to clear")
			else: warn("More brass needed for this lift")
			return
		plan_lantern(s,destination)
	elif a<=R.MAST:
		if a in range(12) and i in [20,21]:
			if not R.dispatch_ready(s): warn("Light two lanterns to book a route")
			elif not offer: warn("No lifts available   •   Check the queue and pier")
			elif s.brass<offer.price: warn("Need more brass   •   Drag a handle for one lift")
			elif R.book_dispatch(s,a,i-20,offer):
				plan_lantern(s,a)
				game.play_sound(game.SEAT,-6.)
				game.save()
			else: warn("Route changed   •   Pick up the pier again")
			return
		if i==a:
			until = 0
			if a==destination:
				plan_lantern(s,-1)
			elif R.projected(s,a)>=5:
				warn("Lit lanterns can warm nearby lifts" if r.tiers[a]==5 else "Lantern already booked")
			elif not R.ready(s,a) or site==a:
				plan_lantern(s,a)
			else:
				plan_lantern(s,-1)
				site = a
			return
		if lifted!=R.count(s) or not r.jobs or i!=r.jobs.front().site: return
		if R.light(s,a,lifted):
			var message := "Winch warmed   •   40% less crane torque"
			if R.relay(s): message = "Automatic heat learned   •   Linked to Auto brace"
			elif r.get("warmups",0)==R.RELAY: message = "Crew trained   •   Automatic heat needs Auto brace and a lantern"
			warn(message)
		elif R.brace(s,a):
			warn("Auto brace unlocked   •   Tap to enable" if R.trained(s)==R.TRAINING and not r.has("automatic") else "Guy line secured   •   32% less torque")
		else: return
	elif a in range(30,33):
		var dst := pin_at(p)
		if dst<0: return
		if dst!=a-30:
			if not R.move_pin(s,a-30,dst): return
			warn("Pin moved   •   Current lift unchanged")
		elif not R.pin(s,dst):
			warn("Drag a pin to another upgrade" if r.pins[dst] else "Earn a pin every six lifts")
			return
	elif a==40:
		if not BRAKE.has_point(p) or not R.refund(s): return
		plan_lantern(s,destination)
	else:
		if not game.north.organ.button(a-40).has_point(p): return
		if a==47: s.Honey.allocate(s,0)
		else:
			if s.Honey.shifting(s): s.Honey.allocate(s,0)
			s.Honey.shift(s,a-44)
	game.play_sound(game.LATCH if a>=30 else game.SEAT,-6.)
	game.save()

class Paths:
	var key: Array
	var forecasts := []
	func run(trial,i: int,order: Dictionary):
		if i>=30:
			for k in 3:
				forecasts.append(trial.rigging_forecast(i-30,k) if k==i-30 or R.can_move(trial,i-30,k) else null)
			return
		for k in 2:
			forecasts.append(trial.dispatch_forecast(i,k,order) if order else trial.crane_forecast(i,k))

var task := -1
var pending: Paths
var key := []
var quotes := []
var refresh := 0.

func finish_request():
	if task<0: return
	WorkerThreadPool.wait_for_task_completion(task)
	task = -1
	if key==pending.key: quotes = pending.forecasts
	pending = null

func selected(game) -> int:
	var i := hit(game,game.north.pointer) if held in [20,21] else site
	return i if i in range(12) and R.ready(game.state,i) else -1

func compare(game,dt: float):
	if task>=0 and WorkerThreadPool.is_task_completed(task): finish_request()
	var s = game.state
	var order := offer if held in range(12) and hit(game,game.north.pointer) in [20,21] else {}
	var i := held if order else selected(game)
	var r: Dictionary = s.fleet.rime
	if held in range(30,33) and r.pins[held-30]>0 and r.pins.min()<3 and R.count(s)<60: i = held
	var blocked: bool = r.jobs.size()<2 if i>=30 else (i<0 or r.jobs.size()>=R.capacity(s) or s.brass<(order.price if order else R.cost(i,R.projected(s,i))))
	if side or blocked:
		key = []
		quotes = []
		return
	var current := [i,R.count(s),r.jobs.duplicate(true),r.pins.duplicate(),R.automatic(s),
		s.drive,s.governor,s.couplings[4],s.Honey.gear(s),s.Honey.shifting(s),s.reserve>0.,s.queued_winds,order]
	if current!=key:
		key = current
		quotes = []
		refresh = 0.
	refresh -= dt
	if task>=0 or refresh>0.: return
	refresh = .3
	pending = Paths.new()
	pending.key = key
	task = WorkerThreadPool.add_task(pending.run.bind(s.simulation_copy(),i,order),false,"Rimeworks routes")

func preview(h,chosen: int):
	var g = h.game
	for mode in 2:
		if held in [20,21] and mode!=held-20: continue
		var job := R.route(g.state,chosen,mode)
		var path := PackedVector2Array()
		var samples := maxi(1,abs(int(job.steps))*4)
		var color: Color = h.MINT if not mode else h.GOLD
		for j in samples+1:
			var angle: float = (job.start+job.steps*float(j)/samples)*R.STEP
			path.append(g.screen_point(root.global_position+Z.rotated(U,angle)*4.86+U*1.4))
		if job.steps:
			h.draw_polyline(path,h.INK,6,true)
			h.draw_polyline(path,color,2.5,true)
			var mid := samples/2
			g.north.arrow(h,path[mid-2],path[mid+1],color,false)
		h.draw_dashed_line(path[-1],point(g,chosen),color,2.,7.,true,true)

const PIN_NAMES := ["Queue","Load","Winch"]

func pins_quoted(s) -> bool:
	var r: Dictionary = s.fleet.rime
	return quotes.size()==3 and not key.is_empty() and key[0]==held and key[1]==R.count(s) and key[2]==r.jobs and key[3]==r.pins and key[4]==R.automatic(s)

func pin_help(h,src: int,dst: int) -> Array:
	var s = h.game.state
	var r: Dictionary = s.fleet.rime
	var title: String = "Move one "+PIN_NAMES[src]+" pin"
	if dst<0 or dst==src:
		if src==0 and r.jobs.size()==R.capacity(s): return [title,"Queue full   •   A slot must be empty to move its pin"]
		return [title,"Drag to a highlighted upgrade   •   Slide away to cancel"]
	if not R.can_move(s,src,dst):
		return [title,"Three pins maximum" if r.pins[dst]>=3 else "Queue full   •   Let one lift land first"]
	title = "%s → %s   •   Active lift unchanged"%[PIN_NAMES[src],PIN_NAMES[dst]]
	if r.jobs.size()<=1: return [title,"Release to change future lifts"]
	if not pins_quoted(s) or not quotes[dst]:
		return [title,"Comparing waiting lifts…"]
	var old = quotes[src]
	var next = quotes[dst]
	var timing := "Queue would stall"
	if is_finite(next.seconds):
		timing = "Queue ~"+h.duration_text(next.seconds)
		if is_finite(old.seconds):
			var delta: float = old.seconds-next.seconds
			if absf(delta)>=.1: timing += "   •   %.1f s %s"%[absf(delta),"faster" if delta>0. else "slower"]
			else: timing += "   •   Same time"
	if next.drive.y>0.: timing += "   •   Peak %.1f / %.1f N·m"%[next.drive.x,next.drive.y]
	return [title,timing]

func overlay(h) -> Array:
	var g = h.game
	var s = g.state
	var r: Dictionary = s.fleet.rime
	var n := R.count(s)
	var title := "Rimeworks   •   %d / 60 lifts"%n
	if side:
		if s.Ember.visitable(s): g.north.ridge_link(h,"Emberfall   [E]","Fit gear pairs to power the furnaces")
		return [title,"V or tap to return to the crane"]
	if n<R.TOTAL:
		title = "%d / 60 lifts   •   +%s brass / turn per lift"%[n,h.amount(s.North.trade_gain(s,.12))]
	var moving: bool = held in range(30,33) and r.pins[held-30]>0 and r.pins.min()<3 and n<60
	var dst_pin := pin_at(g.north.pointer)
	var change: bool = moving and R.can_move(s,held-30,dst_pin)
	var over := hit(g,g.north.pointer)
	var sending := held in range(12) and not offer.is_empty() and over in [20,21]
	if sending:
		var names := PackedStringArray()
		var last := point(g,held)
		var tiers := {}
		for i in offer.sites:
			var level: int = tiers.get(i,R.projected(s,i))
			names.append("%d %s"%[i+1,R.LEVELS[level]])
			tiers[i] = level+1
			var next := point(g,i)
			if last.distance_to(next)>1.: h.draw_dashed_line(last,next,h.GOLD,3,7)
			h.ring(next,25,h.GOLD)
			last = next
		title = " → ".join(names) if names.size()<=3 else "%s   …   %s"%[names[0],names[-1]]
	elif destination>=0:
		var remaining := "%d lifts to book"%path.size() if path.size()>1 else ("1 lift to book" if path else "All lifts booked")
		title = "Lantern %d   •   %s"%[destination+1,remaining]
		var route := PackedVector2Array()
		for pier in path:
			if route.has(point(g,pier)): break
			route.append(point(g,pier))
		for j in range(1,route.size()):
			h.draw_dashed_line(route[j-1],route[j],h.GOLD,3,7)
		h.ring(point(g,destination),40,h.GOLD)
		if path: h.ring(point(g,site),26,h.MINT)
	var help := "Drag a gear handle to a numbered pier   •   Tap a pier to compare routes"
	var chosen := -1 if moving else selected(g)
	var full: bool = r.jobs.size()>=R.capacity(s)
	var quoted: bool = quotes.size()==2 and key and key[-1]==(offer if sending else {}) and key[0]==(held if sending else chosen) and key[1]==n and key[2]==r.jobs and key[3]==r.pins and key[4]==R.automatic(s)
	if not n and not r.jobs: help = "Tap pier 9 or 10   •   Drag a gear handle to your chosen pier"
	if full: help = "Queue full   •   Tap a pier to plan the next lift"
	var active: int = r.jobs[0].site if r.jobs else -1
	if full and destination>=0 and held not in [20,21]: chosen = -1
	if sending: chosen = -1
	if chosen>=0: preview(h,chosen)
	if active>=0 and r.jobs[0].brace>=0:
		var a := point(g,r.jobs[0].brace)
		var p := point(g,active)
		h.draw_line(a,p,h.INK,6,true)
		h.draw_dashed_line(a,p,h.MINT,3,8,true,true)
		help = "Braced from pier %d   •   32%% less crane torque"%(r.jobs[0].brace+1)
	var lighting := R.can_light(s)
	if active>=0 and r.jobs[0].has("light"):
		var src := point(g,r.jobs[0].light)
		var dst := point(g,active)
		h.draw_line(src,dst,Color(1.,.66,.12,.32),9,true)
		h.draw_line(src,dst,h.GOLD,2,true)
		help = "Winch warmed   •   40% less crane torque"
	var assist := false
	for i in 12:
		var p := point(g,i)
		var can := not R.automatic(s) and R.support(s,i) and R.can_brace(s)
		if r.tiers[i]==5:
			var tip: Vector2 = g.screen_point(root.global_position+place(i)+U*3.8)
			for size in [19,13,8]:
				h.draw_circle(tip,size,Color(1.,.74,.18,.13))
			h.draw_circle(tip,4,Color("fffbc0"))
		if lighting and R.reaches(s,i): h.ring(p,26,h.MINT)
		if can:
			h.ring(p,31,h.MINT)
			assist = true
		if i==active:
			h.draw_arc(p,35,-PI/2,TAU*R.progress(s)-PI/2,60,h.GOLD,5,true)
		if R.ready(s,i) or i==active or can:
			if not n and not r.jobs and chosen<0: h.ring(p,28,h.GOLD)
			var tint: Color = h.GOLD if i==active or i==chosen else h.WHITE
			h.draw_circle(p,18,h.INK)
			h.label(p.x-18,p.y+6,str(i+1),17,tint,true,36)
	if lighting:
		help = "Drag a teal lantern to the gold pier   •   40% less torque"
		if R.reaches(s,R.MAST):
			h.ring(point(g,R.MAST),24,h.MINT)
			help = "Drag mast light to gold   •   Teach automatic heat %d / 3"%r.get("warmups",0)
			if r.get("warmups",0)==R.RELAY: help = "Drag the mast light to gold   •   40% less torque"
		elif n+r.jobs.size()<R.TOTAL and r.get("warmups",0)<R.RELAY:
			help = "Drag teal lantern to gold pier   •   Learn auto heat %d / 3"%r.get("warmups",0)
	elif assist: help = "Drag a teal neighbour to the gold pier   •   32% less crane torque"
	elif R.spare(s): help = "Spend a pin   •   Add a queue slot, lighten the load or shorten the hoist"
	for k in 2:
		var p := lever(g,k)
		var tint: Color = h.MINT if k==0 else h.GOLD
		h.draw_circle(p,30,h.INK)
		h.ring(p,30,tint)
		h.label(p.x-30,p.y+6,"2/7" if k==0 else "−2/5",17,tint,true,60)
	if held in [20,21]:
		g.north.arrow(h,lever(g,held-20),g.north.pointer,h.MINT if held==20 else h.GOLD)
	if sending:
		h.ring(lever(g,over-20),36,h.WHITE)
		var start := point(g,held)
		var end := lever(g,over-20)
		var dir := start.direction_to(end)
		g.north.arrow(h,start+dir*27,end-dir*40,h.MINT if over==20 else h.GOLD,false)
	elif held in range(13) and (R.support(s,held) or (lighting and R.reaches(s,held))): g.north.arrow(h,point(g,held),g.north.pointer,h.MINT)
	h.panel(791,116,440,550,h.INK,h.EDGE,20)
	h.label(814,158,"Rimeworks",26,h.WHITE,true)
	if n<R.TOTAL:
		var trained := R.trained(s)
		var text := "Brace   %d / %d"%[trained,R.TRAINING] if trained<R.TRAINING else ("Auto brace   On" if R.automatic(s) else "Auto brace   Off")
		if R.relay(s): text = "Auto brace + heat"
		var ink: Color = h.MINT if R.automatic(s) else (h.GOLD if trained==R.TRAINING else h.FAINT)
		h.panel(RIG.position.x,RIG.position.y,RIG.size.x,RIG.size.y,h.PANEL,ink,12)
		h.label(RIG.position.x,156,text,17,ink,true,RIG.size.x)
	var desc := "Ring brake or carrier brake"
	if active>=0 and r.jobs[0].brace>=0:
		var job: Dictionary = r.jobs[0]
		var before: float = job.weight*(.68 if job.has("light") else 1.)
		desc = "Crane   %.1f → %.1f N·m   •   %s"%[before,R.crane_torque(job),"Warm" if job.has("light") else "Braced"]
	if moving and r.jobs.size()>1:
		desc = "Current queue   •   Peak drive load and finish"
	elif chosen>=0:
		var level := R.projected(s,chosen)
		desc = "Pier %d   •   %s   •   %.1fM brass"%[chosen+1,R.LEVELS[level],R.cost(chosen,level)/1000000.]
	elif sending: desc = "Lantern %d   •   %d lift%s   •   %.1fM brass"%[held+1,offer.sites.size(),"" if offer.sites.size()==1 else "s",offer.price/1000000.]
	elif n==60: desc = "All twelve lanterns lit"
	h.label(814,193,desc,18,h.WHITE)
	var staging: bool = not moving and n<R.TOTAL and s.Ember.visitable(s)
	if staging:
		h.panel(814,204,392,63,h.PANEL,h.GOLD,12)
		h.label(814,230,"Emberfall   [E]",19,h.GOLD,true,392)
		var detail := "Fit five gear pairs while the crane works"
		if s.Ember.booked(s): detail = "First street   •   %d / 5 pairs fitted"%s.fleet.ember.parts.size()
		h.label(814,253,detail,16,h.WHITE,false,392)
	for k in 2:
		if staging: break
		var value: String = ["2/7   •   Counterclockwise, stronger","−2/5   •   Clockwise, faster"][k]
		if moving and r.jobs.size()>1:
			var branch: int = held-30 if k==0 else dst_pin
			value = "Now" if k==0 else "After"
			if k==1 and not change: value = "Drag onto another upgrade to compare"
			elif pins_quoted(s) and quotes[branch]:
				var q = quotes[branch]
				if q.drive.y>0.: value += "   •   %.1f / %.1f N·m"%[q.drive.x,q.drive.y]
				value += "   •   ~"+h.duration_text(q.seconds) if is_finite(q.seconds) else "   •   Stall"
			else: value += "   •   Comparing…"
		elif sending:
			value = "2/7 only" if k==0 else "Short path"
			if quoted:
				var drive: Vector3 = quotes[k].drive
				if drive!=Vector3.ZERO: value += "   •   %.1f / %.1f N·m"%[drive.x,drive.y]
				value += "   •   ~"+h.duration_text(quotes[k].seconds) if is_finite(quotes[k].seconds) else "   •   Stall"
			else: value += "   •   %.1f sun turns"%offer.turns[k]
		elif chosen>=0:
			var job := R.route(s,chosen,k)
			var label := "2/7" if k==0 else "−2/5"
			value = "%s   •   %.0f°"%[label,absf(job.steps)*360./32.]
			if full: value += "   •   Queue full"
			elif s.brass<R.cost(chosen,job.tier): value += "   •   Need "+h.amount(ceili(R.cost(chosen,job.tier)-s.brass))+" brass"
			elif quoted:
				var drive: Vector3 = quotes[k].drive
				if drive!=Vector3.ZERO: value += "   •   %.1f / %.1f N·m"%[drive.x,drive.y]
				value += "   •   ~"+h.duration_text(quotes[k].seconds) if is_finite(quotes[k].seconds) else "   •   Stall"
			else: value += "   •   Comparing routes"
		h.label(814,225+k*31,value,17,h.MINT if k==0 else h.GOLD)
	var pins := "Next pin in %d lifts"%(6-n%6) if n<54 else "All pins earned"
	if n%6==5 and n<54: pins = "Next lift earns a pin"
	if R.spare(s): pins = "Spend a pin   •   +1 slot or −11% load or turns"
	elif n>=6 and n<54: pins += "   •   Drag to move pins"
	if moving: pins = "Applies to waiting and future lifts"
	h.label(814,301,pins,17,h.FAINT)
	for k in 3:
		var p := card(k).position
		var edge: Color = h.GOLD if R.spare(s) and r.pins[k]<3 else h.EDGE
		if moving: edge = h.GOLD if held==30+k else (h.MINT if R.can_move(s,held-30,k) else h.EDGE)
		h.panel(p.x,p.y,124,77,h.PANEL,edge,12)
		h.label(p.x,p.y+28,PIN_NAMES[k],17,h.WHITE,true,124)
		var amount: int = r.pins[k]
		if change: amount += int(k==dst_pin)-int(held==30+k)
		var bonus := ("+%d slot%s"%[amount,"s" if amount!=1 else ""]) if k==0 else "−%d%%"%(11*amount)
		if not amount: bonus = "None" if moving else ("Next +1 slot" if k==0 else "Next −11%")
		h.label(p.x,p.y+57,bonus,16,h.MINT if amount else h.FAINT,false,124)
		for j in 3:
			h.draw_circle(p+Vector2(48+j*14,69),3.5,h.GOLD if j<amount else h.EDGE)
	if moving:
		var grip: Vector2 = g.north.pointer
		h.draw_circle(grip,10,h.INK)
		h.draw_circle(grip,7,h.GOLD)
		h.draw_circle(grip-Vector2(2,2),3,h.WHITE)
	var info := "Select a pier beside the inlet"
	if r.jobs:
		var j: Dictionary = r.jobs[0]
		info = "Pier %d   •   %s   •   %d%%   •   %d / %d queued"%[j.site+1,R.LEVELS[j.tier],R.progress(s)*100,r.jobs.size()-1,R.capacity(s)-1]
	elif n: info = "Ready for another lift" if n<60 else "The ridge is restored"
	if chosen>=0:
		info = "Lift start   •   Required / available torque"
		if full: info = "Wait for a slot or refund the last lift"
		elif quoted and is_finite(quotes[0].seconds) and is_finite(quotes[1].seconds):
			var gain: float = quotes[0].seconds-quotes[1].seconds
			var faster := "−2/5" if gain>0. else "2/7"
			if absf(gain)>.1 and not assist and not lighting and not R.spare(s):
				var cue := "Times include queued lifts" if r.jobs else "Drag the handle to pier %d"%(chosen+1)
				help = "%s saves ~%s   •   %s"%[faster,h.duration_text(absf(gain)),cue]
	if sending: info = "Peak drive load   •   Finish incl. queue" if quoted else "Comparing routes"
	h.label(814,444,info,18,h.GOLD,true)
	var v: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
	h.label(814,488,"Drive   %.1f / %.1f N·m   •   %.1f rpm"%[v.x,v.y,v.z],17,h.MINT)
	if not sending and n<60 and r.tiers.has(5) and not staging:
		var cue := "Light one more lantern to book routes"
		if R.dispatch_ready(s): cue = "Pier → handle   •   Fill open slots"
		if moving: cue = "Release away from cards to cancel"
		h.label(814,512,cue,16,h.FAINT)
	if r.jobs.size()>1:
		h.panel(814,522,392,46,h.PANEL,h.EDGE,10)
		h.label(814,552,"Refund last   •   Pier %d"%(r.jobs.back().site+1),16,h.WHITE,false,392)
	elif not sending and not g.state.Ember.open(g.state):
		var hint := "Tap an unnumbered pier to plan a lantern"
		if chosen>=0: hint = "Tap pier %d again to plan its lantern"%(chosen+1)
		if destination>=0: hint = "Tap pier %d to clear the plan"%(destination+1)
		h.label(814,552,hint,17,h.FAINT)
	if staging and not assist and not lighting and s.Ember.preparing(s):
		help = "E to fit the first Emberfall street   •   The crane keeps working"
	if n==60:
		h.panel(814,521,392,48,h.PANEL,h.GOLD,11)
		h.label(814,552,"Emberfall   [E]",18,h.GOLD,true,392)
		help = "All lifts complete   •   E to open Emberfall"
	if destination>=0 and path and not full and not assist and not lighting and held<0 and not R.spare(s):
		if quoted and is_finite(quotes[0].seconds) and is_finite(quotes[1].seconds):
			var faster := "teal 2/7" if quotes[0].seconds<=quotes[1].seconds else "gold −2/5"
			help = "Drag %s to pier %d   •   Shorter lift"%[faster,site+1]
		else: help = "Drag a handle to pier %d   •   Lanterns warm nearby lifts"%(site+1)
	if R.dispatch_ready(s) and not full and not assist and not lighting and not R.spare(s) and held<0 and not staging and n<60:
		var slots: int = R.capacity(s)-r.jobs.size()
		if slots>1: help = "Drag a dark pier to a handle   •   Book up to %d lifts"%slots
	if R.trained(s)==R.TRAINING and not r.has("automatic") and not lighting:
		help = "Auto brace unlocked   •   Tap to secure future lifts at 12% travel"
	if v.z<=0. and r.jobs and not assist: help = "Stalled   •   Choose 24 → 40 and press 1"
	if n<60 and not lighting and not assist and chosen<0 and held<0 and Time.get_ticks_msec()<until: help = status
	if sending:
		help = "Release for %s   •   Slide away to cancel"%("2/7 only" if over==20 else "fewest turns")
		if s.brass<offer.price: help = "Need more brass   •   Drag a handle to the pier for one lift"
	for k in 4:
		var box: Rect2 = g.north.organ.button(k+4)
		var on: bool = s.Honey.shifting(s) if k==3 else k==s.Honey.gear(s)
		var ink: Color = h.GOLD if on else h.WHITE
		h.panel(box.position.x,box.position.y,box.size.x,box.size.y,h.PANEL,ink if on else h.EDGE,11)
		h.label(box.position.x,box.position.y+29,["24 → 40","32 → 32","40 → 24","Auto"][k],16,ink,false,box.size.x)
	if moving: return pin_help(h,held-30,dst_pin)
	return [title,help]
