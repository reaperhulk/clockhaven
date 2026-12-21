extends RefCounted
const O = preload("res://optics.gd")
const M = preload("res://metalwork.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const INK := Color("102545")
const TEAL := Color("067169")
const GOLD := Color("eb9845")
const PALE := Color("fff0a3")
const RED := Color("bc482a")
const GLOW := Color("57ffd8")
const DYE := [Color("08cbd1"),Color("ff5c39"),Color("9180ff"),Color("1bef90"),Color("ffbe2d")]
const LINK := Rect2(810,308,390,62)
const FROM_LIFT := Rect2(738,442,440,56)
const EARLY := Rect2(810,445,390,62)
const RACK := Rect2(60,589,222,71)
const LIFT := Rect2(946,589,270,71)
const PADS := Rect2(803,589,181,71)
const ROUTE := Rect2(996,589,224,71)
const RECOVER := Rect2(490,590,300,66)
var root: Node3D
var stations := []
var arms := []
var batches := []
var row := -1
var inside := false
var wide := false
var heard := -1
var heard_pads := -1
var held := -1
var picked_up_ready := false
var teaching := false
var stage := -1
var serial := -1
var notice := ""
var until := 0
var mesh := {}
var metal: ShaderMaterial
var glass: ShaderMaterial
var hint_key := []
var hint_until := 0
var hint_spindle := -1
var hint_seconds := 0.

func axis(map,n: int) -> Vector3:
	return map.junction.seat(map,n+6,3)+U*5.25

func part(parent,p: Vector3,key: int,lit := false) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh[key]
	item.material_override = glass if lit else metal
	parent.add_child(item)
	item.position = p
	return item

func prepare(c):
	if metal: return
	metal = c.metal.duplicate()
	metal.set_shader_parameter("bounce",.24)
	glass = c.metal.duplicate()
	glass.set_shader_parameter("bounce",.77)
	var base := M.new()
	# Rise from the last gear cap at 1.9235, clear of the next lift.
	base.disk(.145,-1.65,3.35,GOLD,20,false)
	base.disk(.323,-1.66,2.602,TEAL,24,false)
	for h in [-3.08,-2.88,-.43,-.24]:
		base.disk(.367,h,.148,GOLD,24,false)
	base.disk(.67,.037,.149,TEAL,20,false)
	base.disk(1.52,.19,.205,INK,48,false)
	base.ring(1.42,1.61,.265,.153,GOLD,48)
	base.ring(1.44,1.59,.391,.16,TEAL,48)
	base.ring(1.43,1.636,.496,.067,PALE,48)
	base.ring(1.5,1.64,.364,.05,GOLD,48)
	for j in 48:
		base.bar(j*TAU/48.,1.46,1.58,.045,.541,.033,GOLD if j%4 else RED)
	# Mount behind the largest Confluence gear, on the rail at y=.2775.
	base.bar(PI,2.29,2.55,.26,1.02375,1.4925,TEAL)
	# Fixed housings sit on the bezel graduations. Opposed shoes
	# reach the outer track, clear of the twelve moving spokes.
	var shoes := M.new()
	for a in [PI/2,-PI/2]:
		base.bar(a,1.45,1.59,.29,.63875,.1625,INK)
		base.bar(a,1.435,1.605,.311,.743,.046,GOLD)
		base.bar(a,1.49,1.55,.22,.777,.022,PALE)
		shoes.bar(a,1.27,1.45,.214,.673,.092,RED)
		shoes.bar(a,1.27,1.35,.214,.59525,.0635,INK)
		shoes.bar(a,1.282,1.341,.184,.733,.028,GLOW)
	mesh[11] = shoes.bake()
	mesh[0] = base.bake()
	var yoke := M.new()
	yoke.bar(0.,0.,1.,.28,1.85,.16,GOLD)
	yoke.bar(0.,.05,.8,.16,1.96,.06,TEAL)
	mesh[8] = yoke.bake()
	var cap := M.new()
	cap.disk(.21,1.995,.13,INK,20,false)
	cap.disk(.146,2.10,.08,PALE,20,false)
	mesh[10] = cap.bake()
	var plunger := M.new()
	plunger.disk(.135,.075,.15,PALE,20,false)
	plunger.disk(.09,.575,.85,TEAL,16,false)
	mesh[9] = plunger.bake()
	var disk := M.new(true)
	disk.disk(1.38,.416,.189,TEAL,48,true)
	disk.ring(1.222,1.381,.529,.069,GOLD,48)
	disk.ring(.927,1.21,.54,.086,INK,48)
	disk.disk(.92,.57,.11,GOLD,32,true)
	disk.disk(.84,.654,.095,INK,32,true)
	for j in 12:
		var a := TAU*j/12
		disk.bar(a,.928,1.24,.152,.61,.071,GOLD,.088)
		disk.bar(a,.964,1.202,.056,.662,.038,GLOW if j==0 else PALE,.079)
	mesh[1] = disk.bake()
	var rim := M.new()
	rim.ring(.941,1.293,0.,.34,TEAL,32)
	rim.ring(1.204,1.32,.199,.083,GOLD,32)
	rim.ring(.914,1.036,.208,.118,PALE,32)
	rim.disk(.947,-.14,.112,INK,32,false)
	for j in 16:
		rim.bar(j*TAU/16.,1.012,1.245,.082,.245,.067,GOLD)
	mesh[2] = rim.bake()
	for i in 5:
		var iris := M.new(true)
		var tint: Color = DYE[i]
		iris.disk(.917,.026,.159,tint.darkened(.37),32,true)
		for j in 12:
			var a := TAU*j/12
			for sector in 2:
				var b := a+(.026 if sector==0 else PI/6)
				var shade: Color = GOLD if sector==0 else (tint if j%2 else tint.lightened(.35))
				var p := iris.radial(a,.915)+U*.104
				var q := iris.radial(b,.915)+U*.104
				var u := iris.radial(a,.516)+U*.423
				var v := iris.radial(b,.516)+U*.423
				iris.quad(p,u,v,q,shade)
				iris.quad(u,iris.radial(a,.17)+U*.54,iris.radial(b,.17)+U*.54,v,shade.lightened(.16))
				a = b
		iris.disk(.191,.54,.119,PALE,12,true)
		mesh[3+i] = iris.bake()

func build(map,n: int):
	var c = map.city
	var a := axis(map,n)
	var fixed = c.group(root,a)
	var panes := []
	var p := -Z*3.57+U*2.51
	c.box(fixed,p-U*1.01,Vector3(6.4,.412,1.32),TEAL)
	c.box(fixed,p-U*.8,Vector3(6.4,.085,1.43),GOLD)
	c.box(fixed,p-U*1.248,Vector3(6.4,.104,1.24),INK)
	c.box(fixed,U*.113-Z*1.86,Vector3(.634,.183,3.72),GOLD)
	c.box(fixed,U*.22-Z*2.43,Vector3(.442,.115,1.96),TEAL)
	c.drum(fixed,p-U*1.524,.32,1.72,GOLD,.211,12)
	for f in [-1,1]:
		var post: Vector3 = p+X*(3.04*f)
		c.drum(fixed,post,.131,2.046,GOLD,-1,12)
		c.drum(fixed,post+U*.94,.229,.21,TEAL,-1,10)
		c.drum(fixed,post+U*1.224,.217,.38,PALE,.02,10)
		var frame: Vector3 = a+p+X*(1.472*f)
		var socket = c.group(root,frame)
		socket.rotation.x = .32
		part(socket,Vector3.ZERO,2)
		var pane = c.group(socket,Vector3.ZERO)
		part(pane,Vector3.ZERO,3+(2*n+int(f==1))%5,true)
		panes.append(pane)
		c.drum(fixed,frame-a-U*.746,.259,.704,GOLD,.186,12)
	map.Batch.bake_upright(fixed,c.metal)
	part(root,a,0)
	var rotor = c.group(root,a)
	part(rotor,Vector3.ZERO,1)
	var blank = c.group(rotor,U*.712)
	var cut := part(blank,Vector3.ZERO,3,true)
	var head := part(root,a-Z*2.55,8)
	head.scale.z = .26
	var cap := part(root,a-Z*2.42,10)
	var pad := part(root,a,9)
	var shoes := part(root,a,11,true)
	stations.append({"shoes":shoes,"head":head,"cap":cap,"reach":0.,"home":a,"pad":pad,"cut":cut,"rotor":rotor,"blank":blank,"panes":panes,"last":-1.})

# Extend from the opposed bearing caps. The two jaws travel on
# separate sides of the spindle line above the polishing slides.
func make_arm(c):
	var frame = c.group(root,Vector3.ZERO)
	arms.append({"frame":frame,
		"mast":c.drum(frame,Vector3.ZERO,.079,1.,GOLD),
		"joint":c.drum(frame,Vector3.ZERO,.153,.26,TEAL),
		"beam":c.box(frame,Vector3.ZERO,Vector3(.14,.155,1.),GOLD),
		"slide":c.drum(frame,Vector3.ZERO,.095,1.,PALE),
		"jaw":c.drum(frame,Vector3.ZERO,.212,.13,TEAL,.14),
		"pin":c.drum(frame,Vector3.ZERO,.115,.22,GLOW)})

func carry(s,n: int,dest: int,side: int,t: float):
	var b: Dictionary = stations[n]
	var arm: Dictionary = arms[side]
	arm.frame.visible = true
	var dir := Z*(1. if side==0 else -1.)
	var base: Vector3 = b.home+dir*1.52+U*.766
	var rise := smoothstep(.0,.085,t)*(1.-smoothstep(.915,1.,t))
	var reach := smoothstep(.085,.15,t)*(1.-smoothstep(.85,.915,t))
	var clamp_down := smoothstep(.15,.215,t)*(1.-smoothstep(.785,.85,t))
	var lift := smoothstep(.215,.35,t)*(1.-smoothstep(.65,.785,t))
	var across := smoothstep(.35,.65,t)
	var offset: Vector3 = (stations[dest].home-b.home)*across+dir*(1.08*sin(PI*across))+U*lift*2.14
	b.blank.position = U*.712+b.rotor.basis.inverse()*offset
	b.blank.rotation.y = angle_difference(b.last,stations[dest].last)*across
	var head := base+U*maxf(.001,3.08*rise)
	var lens: Vector3 = b.home+offset
	var end := head.lerp(Vector3(lens.x,head.y,lens.z),reach)
	var drop := maxf(.001,(end.y-lens.y-.712-.5995*b.blank.scale.y-.065)*clamp_down)
	arm.mast.position = (head+base)*.5
	arm.mast.scale.y = head.y-base.y
	arm.joint.position = head
	arm.joint.scale = Vector3.ONE*maxf(.001,rise)
	arm.beam.visible = reach>.001
	if arm.beam.visible:
		arm.beam.position = (head+end)*.5
		arm.beam.rotation.y = atan2(end.x-head.x,end.z-head.z)
		arm.beam.scale.z = head.distance_to(end)
	arm.pin.position = end
	arm.pin.visible = reach>.01
	arm.slide.position = end-U*drop*.5
	arm.slide.scale.y = drop
	arm.jaw.position = end-U*drop
	arm.jaw.scale = Vector3.ONE*maxf(.001,clamp_down)

func ungroup():
	for batch in batches:
		batch.enable(false)
		batch.free()
	batches.clear()

func sync(map,s):
	if not O.open(s):
		if root:
			ungroup()
			root.queue_free()
			root = null
			stations.clear()
			arms.clear()
		return
	O.init(s)
	if not root:
		root = map.city.group(map,Vector3.ZERO)
		prepare(map.city)
	root.position = map.junction.root.position
	var r := O.row(s)
	var last := r+1 if O.can_stage_next(s) else r
	while stations.size()<6*(last+1): build(map,stations.size())
	var o: Dictionary = s.fleet.optics
	var forming := {}
	for i in o.jobs:
		var job: Dictionary = o.jobs[i]
		forming[job.id] = smoothstep(.45,1.,O.fraction(s,i)) if job.step==2 else 0.
	var phases := O.phases(s,stations.size())
	for n in stations.size():
		var b: Dictionary = stations[n]
		var i := n%6
		var phase := phases[n]
		if phase!=b.last:
			b.rotor.rotation.y = fmod(phase,TAU)
			b.last = phase
		var working: bool = r==n/6 and o.jobs.has(i)
		var staged: bool = o.has("layout") and n==last*6+o.layout[0]
		b.blank.visible = working or staged
		if b.blank.visible and not arms.is_empty():
			b.blank.position = U*.712
			b.blank.rotation.y = 0.
		b.shoes.visible = working and o.jobs[i].brake
		var polishing: bool = working and o.jobs[i].step==2
		var reach: float = smoothstep(0.,.16,O.fraction(s,i)) if polishing else 0.
		# A spring retracts the empty slide. Park before coupling the
		# gallery to the bridge shafts or building the overview batches.
		if not polishing and o.done<O.SIZE and n/6==r:
			reach = move_toward(b.reach,0.,root.get_process_delta_time()*4.)
		if b.reach!=reach:
			b.reach = reach
			b.head.scale.z = .26+2.42*reach
			b.cap.position.z = b.home.z-2.42*(1.-reach)
		b.pad.visible = polishing and reach>=1.
		if staged:
			b.cut.mesh = mesh[3]
			b.blank.scale = Vector3(.805,.25,.805)
		if working:
			b.cut.mesh = mesh[3+o.jobs[i].id%5]
			var amount: float = (o.jobs[i].step+O.fraction(s,i))/3.
			b.blank.scale = Vector3(.805+.08*amount,.25+.74*amount,.805+.08*amount)
			if b.pad.visible:
				var top: float = b.blank.position.y+.5995*b.blank.scale.y
				var gap := .22 if O.faces(o.jobs[i])==1 else 0.
				var drop := smoothstep(.16,.20,O.fraction(s,i))
				gap = lerpf(1.77-top-.001,gap,drop)
				b.pad.position.y = b.home.y+top+gap
				b.pad.scale.y = 1.77-top-gap
		for k in 2:
			var id := 2*n+k
			var fill: float = forming.get(id,1. if id<o.done+o.jobs.size() else 0.)
			b.panes[k].visible = fill>.01
			if fill>.01 and not is_equal_approx(b.panes[k].scale.x,fill):
				b.panes[k].scale = Vector3.ONE*fill
	if o.has("carriage"):
		while arms.size()<2: make_arm(map.city)
		var a: int = r*6+o.carriage.a
		var b: int = r*6+o.carriage.b
		var t := O.exchange_fraction(s)
		teaching = not o.carriage.auto
		carry(s,a,b,0,t)
		carry(s,b,a,1,t)
	elif arms:
		if teaching and inside and o.get("exchanges",0):
			explain("Swap learned   •   Auto routing can now repeat this exchange")
		teaching = false
		for arm in arms: arm.frame.visible = false
	if ((inside and wide) or (map.span.inside and map.span.wide) or (map.choir.inside and map.choir.wide)) and o.done==O.SIZE:
		if not batches: batches = map.Instances.districts(map,[root],true)
		for batch in batches: batch.sync_group(true)
	elif batches: ungroup()

func point(g,i: int) -> Vector2:
	return g.screen_point(root.global_position+axis(g.north,6*row+i)+U*.97)

func pad_point(g,i: int) -> Vector2:
	return point(g,i)+Vector2(65,-29)

func pause_mark(h,p: Vector2,tint: Color):
	h.draw_circle(p,21,h.INK)
	h.ring(p,20,tint)
	for x in [-6,2]: h.draw_rect(Rect2(p+Vector2(x,-8),Vector2(4,16)),tint)

func hit(g,p: Vector2) -> int:
	for i in 6:
		if point(g,i).distance_to(p)<68: return i
	return -1

func lift_link(g) -> Rect2:
	return g.north.junction.LINK if O.preparing(g.state) else FROM_LIFT

# The last tower leaves room on the right for the three cuts. Read
# the same live job as the gallery so the player can watch the handoff.
func lift_panel(h):
	var s = h.game.state
	var o: Dictionary = s.fleet.optics
	var path: Array = []
	var job := {}
	var spindle := -1
	if not o.done and o.jobs:
		spindle = o.jobs.keys()[0]
		job = o.jobs[spindle]
		path = job.route if job.route.size()>job.path.size() else job.path
	var goal := O.lesson(s)
	if o.done==O.SIZE: goal = ["All five galleries lit","Press C to connect them at Confluence"]
	var x := FROM_LIFT.position.x
	h.panel(x-20,222,480,296,h.INK,h.EDGE,20)
	h.label(x,268,"Luminarium",29,h.WHITE,true)
	h.label(x+279,266,"Gallery %d / 5"%(O.row(s)+1),18,h.MINT,true,161)
	if not o.done:
		for j in 3:
			var left := x+150*j
			var status := "Unassigned"
			var color = h.FAINT
			if j<path.size():
				status = "Spindle %d"%(path[j]+1)
				color = h.GOLD
				if j<job.step or (j==job.step and job.ready):
					status = "Finished"
					color = h.MINT
				elif j==job.step:
					status = "%s %d%%"%["Paused" if job.brake else "Cutting",100*O.fraction(s,spindle)]
			h.panel(left,289,140,72,h.PANEL,color,11)
			h.label(left,318,O.TASK[j],18,color,true,140)
			h.label(left,345,status,16,h.WHITE,false,140)
	else:
		h.label(x,318,"%d / 60 lenses   •   %d tools in use"%[o.done,o.jobs.size()],19,h.MINT,true,440)
		h.label(x,347,"%d / 6 routes learned in this gallery"%o.paths.size(),16,h.FAINT,false,440)
	h.label(x,395,goal[0] if goal else "Six drives power each gallery",18,h.WHITE,true,440)
	h.label(x,421,goal[1] if goal else "Complete all five to reach Confluence",16,h.FAINT,false,440)
	h.panel(x,FROM_LIFT.position.y,FROM_LIFT.size.x,FROM_LIFT.size.y,h.PANEL,h.GOLD,12)
	h.label(x,478,"Open Luminarium   [S]",19,h.GOLD,true,440)

func entry(s) -> Rect2:
	return EARLY if O.preparing(s) else LINK

func press(g,p: Vector2) -> bool:
	held = -1
	if not inside:
		if g.north.highlift.inside and not g.north.highlift.wide and O.open(g.state) and lift_link(g).has_point(p):
			held = 14
			return true
		if g.north.junction.inside and O.open(g.state) and entry(g.state).has_point(p):
			held = 10
			return true
		return false
	if wide:
		held = 11
		return true
	var s = g.state
	stage = O.row(s)
	if O.count(s)>=O.SIZE: return true
	if O.preparing(s) or row>stage:
		var path: Array = s.fleet.optics.get("layout",[])
		if LIFT.has_point(p): held = 12
		elif not path and RACK.has_point(p): held = 26
		elif path and hit(g,p)==path.back(): held = 20+path.back()
		return true
	if RACK.has_point(p): held = 13 if O.can_stage_next(s) else 6
	elif ROUTE.has_point(p): held = 7
	elif PADS.has_point(p) and O.pads_learned(s): held = 9
	elif RECOVER.has_point(p) and stalled(s): held = 8
	else:
		var i := hit(g,p)
		if s.fleet.optics.jobs.has(i):
			if s.fleet.optics.jobs[i].ready and not O.waiting(s.fleet.optics,i): return true
			if (O.pad_ready(s,i) or O.can_rest(s,i)) and p.distance_to(pad_point(g,i))<26.: return true
			held = i
			picked_up_ready = O.waiting(s.fleet.optics,i)
			serial = 3*s.fleet.optics.jobs[i].id+s.fleet.optics.jobs[i].step
	return true

func stalled(s) -> bool:
	return O.active(s) and (not s.couplings[4] or s.Honey.forecast(s,s.Honey.gear(s)).z<=0.)

func explain(message: String):
	notice = message
	until = Time.get_ticks_msec()+2000

func release(g,p: Vector2):
	until = 0
	var k := held
	held = -1
	var s = g.state
	if k==14:
		if O.open(s) and lift_link(g).has_point(p): g.north.view_optics(g)
		return
	if k==13:
		if stage==O.row(s) and RACK.has_point(p) and O.can_stage_next(s): g.north.view_optics(g,false,true)
		return
	if k==12:
		if not LIFT.has_point(p) or stage!=O.row(s): return
		if row>stage: g.north.view_optics(g)
		elif O.preparing(s): g.north.view_lift(g)
		return
	if k>=20:
		if not inside or stage!=O.row(s) or not O.stage(s,k-20,hit(g,p)): return
		g.play_sound(g.SEAT if k==26 else g.LATCH,-7.)
		g.save()
		return
	if k>=10:
		if k==11 or entry(s).has_point(p): g.north.view_optics(g)
		return
	if not inside or k<0 or stage!=O.row(s): return
	var dest := hit(g,p)
	if k==8:
		if not RECOVER.has_point(p) or not stalled(s): return
		s.Honey.shift(s,0)
		g.north.action(g,"reduction")
	elif k==9:
		if not PADS.has_point(p) or not O.cycle_pads(s): return
		explain(["Manual pads   •   Pull each lens to 2×","At 20% polish, add a pad for any gallery gain","At 20% polish, add a pad for more than 20% gallery gain"][s.fleet.optics.policy])
	elif k==7:
		if not ROUTE.has_point(p) or not O.toggle(s): return
	elif k==6:
		if not O.feed(s,dest):
			if s.Honey.pending(s): explain("Finish the Apiary queue before loading glass")
			elif not O.can_feed(s): explain("Finish a lens to release a slot")
			elif dest>=0: explain("Choose an empty spindle")
			else: explain("Drop the blank on a round spindle")
			return
	else:
		var o: Dictionary = s.fleet.optics
		if not o.jobs.has(k) or 3*o.jobs[k].id+o.jobs[k].step!=serial: return
		if O.can_rest(s,k) and p.distance_to(pad_point(g,k))<26. and g.north.start.distance_to(p)>30.:
			if not O.rest(s,k): return
			explain("Grinder %d paused until the next cut   •   Tap to resume early"%(k+1))
			g.play_sound(g.LATCH,-7.,p.x,.86)
			g.save()
			return
		if O.pad_ready(s,k) and p.distance_to(pad_point(g,k))<26. and g.north.start.distance_to(p)>30.:
			if not O.pad(s,k): return
			g.play_sound(g.LATCH,-7.,p.x,1.14 if O.faces(o.jobs[k])==2 else .88)
			g.save()
			return
		if dest==k:
			if g.north.start.distance_to(p)>14.: return
			if not O.brake(s,k): return
		elif O.can_queue(s,k):
			if not O.queue_cut(s,k,dest):
				explain("Drag to a free spindle to queue the next cut")
				return
			var job: Dictionary = o.jobs[k]
			explain("Remaining route cleared" if not job.route else "%s queued on spindle %d"%[O.TASK[job.step+1],dest+1])
		elif picked_up_ready and O.exchange(s,k,dest):
			g.play_sound(g.LATCH,-7.,p.x,.83)
			g.save()
			return
		elif not O.transfer(s,k,dest):
			explain("Choose an empty spindle" if o.jobs[k].ready else "Wait for the cut to finish")
			return
	g.play_sound(g.SEAT if k==6 else g.LATCH,-7.)
	g.save()

# The governor compares multiple gears for each candidate. Refresh
# the idle hint at 4 Hz and immediately on tool or drive changes.
# A deliberate hover or drag always uses the live forecast below.
func pause_hint(s,now := Time.get_ticks_msec()) -> int:
	var o: Dictionary = s.fleet.optics
	var key := [o.start,o.done,s.drive,s.governor,s.couplings[4],s.Honey.gear(s),s.Honey.shifting(s)]
	for i in o.jobs:
		var job: Dictionary = o.jobs[i]
		key.append([i,job.step,O.running(job),O.faces(job)])
	if now>=hint_until or key!=hint_key:
		hint_key = key
		hint_until = now+250
		hint_spindle = O.suggested_pause(s)
		if hint_spindle>=0: hint_seconds = O.next_cut(s)-O.next_cut(s,hint_spindle)
	return hint_spindle

func overlay(h) -> Array:
	var g = h.game
	var s = g.state
	var o: Dictionary = s.fleet.optics
	var done := O.count(s)
	var title := "Luminarium   •   Gallery %d / 5   •   %d / 60 lenses"%[row+1,done]
	if wide: return [title,"V or tap to return to the spindles"]
	if O.preparing(s) or row>O.row(s): return preparation(h,o.get("layout",[]))
	if done>=60:
		h.panel(445,584,390,65,h.INK,h.GOLD,14)
		h.label(445,624,"Confluence   [C]",21,h.GOLD,true,390)
		var links: int = s.Sync.count(s)/2
		if links==25: return [title,"All five galleries linked   •   Open the Belfry with 5"]
		if not links: return [title,"Open Confluence to link the spindles   •   25 links unlock the Belfry"]
		return [title,"Continue in Confluence   •   %d / 25 links to the Belfry"%links]
	var jobs: Dictionary = o.jobs
	var step := 0
	var tip := "Drag a glass blank to a spindle   •   Grind, bevel, then polish"
	var can := O.can_feed(s)
	var source := -1
	var pointer: Vector2 = g.north.pointer if held>=0 else h.mouse
	var target := hit(g,pointer)
	var queuing := O.can_queue(s,held)
	var clearing := queuing and O.planned(jobs[held],target)
	if held in range(6) and jobs.has(held) and (O.waiting(o,held) or queuing): source = held
	if held<0:
		for i in 6:
			if O.waiting(o,i):
				source = i
				break
	if source>=0:
		step = jobs[source].step+1
		tip = "Drag the finished cut to another spindle to %s"%O.TASK[step].to_lower()
		if jobs[source].route.size()>step and o.auto: tip = "Route busy   •   Drag to a free spindle to redirect or wait"
		if queuing:
			tip = "Drag to a free spindle to queue "+O.TASK[step].to_lower()
			if clearing: tip = "Release to clear the remaining route"
			elif target!=held and jobs.has(target): tip = "Spindle busy   •   Choose a free tool"
	elif not can:
		tip = "Tap a working spindle to brake or resume   •   All spindles share torque"
		if held<0 and done and o.auto:
			for i in jobs:
				if O.can_queue(s,i) and jobs[i].route.size()<=jobs[i].step+1:
					tip = "Drag a turning lens to a free spindle to queue its next cut"
					break
	if held<0 and (done<=1 or source>=0 or not jobs):
		var lesson := O.lesson(s)
		if lesson: tip = lesson[0]+"   •   "+lesson[1]
	var swap := O.partner(o,source) if source>=0 else -1
	var exchanging := picked_up_ready and held==source and source>=0 and O.exchangeable(o,source,target)
	if swap>=0:
		var lesson := O.exchange_hint(o,source,swap)
		tip = lesson[0]+"   •   "+lesson[1]
	var suggested := pause_hint(s) if done>=24 and held<0 and source<0 and not can else -1
	var rest_preview := -1
	var pad_preview := -1
	var prospective := -1
	var current: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
	var forecast := current
	for i in 6:
		var p := point(g,i)
		var col: Color = h.WHITE
		var label := "Spindle %d"%(i+1)
		var status := "%.2f× speed"%s.Cross.factor(s.Cross.target(6+row*6+i))
		if jobs.has(i):
			var job: Dictionary = jobs[i]
			col = h.MINT if job.ready else h.GOLD
			var f := O.fraction(s,i)
			label = O.TASK[job.step]+"  %d%%"%(100 if job.ready else int(f*100))
			status = "%.1f rpm"%(s.Honey.rpm(s)*O.gain(s,i))
			if job.ready:
				status = "Move to "+O.TASK[job.step+1]
				if not O.waiting(o,i): status = "Exchanging"
				elif exchanging and i in [source,target]:
					status = "Receive "+O.TASK[jobs[target if i==source else source].step+1]
				elif i==swap: status = "Swap with %d"%(source+1)
				elif o.auto and job.route.size()>job.step+1: status = "Waiting for %d"%(job.route[job.step+1]+1)
			elif o.get("rest",-1)==i:
				status = "Until next cut"
				label = "Paused  %d%%"%int(f*100)
			elif job.brake: status = "Tap to resume"
			elif o.auto and job.route.size()>job.step+1:
				status += "   →   %d"%(1+job.route[job.step+1])
				if (jobs.size()==1 or target==i) and not queuing:
					draw_route(h,job.route,job.step)
			if O.can_rest(s,i):
				var dot := pad_point(g,i)
				var aiming: bool = held==i and pointer.distance_to(dot)<26.
				var tint: Color = h.MINT if aiming or suggested==i else h.GOLD
				if suggested==i: h.ring(dot,25,h.MINT)
				h.draw_line(p+(dot-p).normalized()*28.,dot,tint,2.,true)
				pause_mark(h,dot,tint)
				if held==i or (held<0 and (target==i or pointer.distance_to(dot)<23.)):
					rest_preview = i
				elif held<0 and source<0 and not can:
					tip = "Pull a grinder to its pause mark to free torque until the next cut"
			if O.pad_ready(s,i):
				var dual := O.faces(job)==2
				var dot := pad_point(g,i)
				var tint: Color = h.GOLD if dual else h.MINT
				h.draw_line(p+(dot-p).normalized()*28.,dot,tint,2.,true)
				h.draw_circle(dot,21,h.INK)
				h.ring(dot,20,tint)
				h.label(dot.x-20,dot.y+6,"1×" if dual else "2×",16,tint,false,40)
				if dual: label = "%s ×2  %d%%"%["Auto" if job.get("auto_pad",false) else "Polish",f*100]
				if held==i or (held<0 and (target==i or pointer.distance_to(dot)<23.)):
					pad_preview = i
				elif held<0 and source<0 and not dual:
					tip = "Pull the lens to 2×   •   Two pads double polishing torque and work per turn"
					if job.get("pad_checked",false): tip = "One pad   •   Pull the lens toward 2× to check the new gallery rate"
			h.draw_arc(p,53,-PI/2,-PI/2+TAU*f,48,col,4,true)
			if O.waiting(o,i): h.ring(p,58,h.MINT)
			label = "%d · %s"%[i+1,label]
		elif source>=0 or can:
			var test: Vector3 = O.handoff(s,source,i) if queuing else s.Rain.forecast(s,O.torque(s,i,step))
			var rpm: float = test.z*O.gain(s,i)
			status = "%s  ~%.0f s"%[O.TASK[step],O.travel(row,step)*60./(rpm*TAU)] if rpm>0. else "Would stall"
			if step==0 and o.auto and o.paths.has(i):
				label = "Route %d → %d → %d"%[i+1,o.paths[i][1]+1,o.paths[i][2]+1]
				if not jobs and (target==i or (done==1 and target<0 and held<0)):
					col = h.MINT
					draw_route(h,o.paths[i])
					h.ring(p,54,col,.8)
			if target==i and clearing:
				status = "Clear route"
				col = h.GOLD
			elif target==i:
				prospective = i
				forecast = test
				if held==6 and can and o.auto and rpm>0.:
					for j in jobs:
						if not O.planned(jobs[j],i): continue
						if o.paths.has(i) and o.paths[i][1]==j and o.get("exchanges",0)&(1<<O.pair_key(i,j)):
							tip = "Paired routes   •   These lenses will swap automatically"
						else:
							tip = "Spindle %d needs this tool   •   Swap when both cuts finish"%(j+1)
						break
				if queuing:
					tip = "Queue %s on spindle %d   •   Other loads held steady"%[O.TASK[step].to_lower(),i+1]
					if rpm<=0.: tip = "Would stall at current loads   •   Choose a slower spindle"
				col = h.MINT if rpm>0 else h.GOLD
			if held==6 or source>=0 or target==i: h.ring(p,54,col,.9 if i==target else .45)
		h.panel(p.x-83,p.y+64,166,61,h.INK,col,12)
		h.label(p.x-83,p.y+88,label,17,col,true,166)
		h.label(p.x-83,p.y+111,status,16,h.FAINT,false,166)
	if suggested>=0 and rest_preview<0 and pad_preview<0:
		tip = "Drag grinder %d to the mint pause mark   •   Next cut ~%.0f s sooner"%[suggested+1,hint_seconds]
	if rest_preview>=0 and (held<0 or target==held or pointer.distance_to(pad_point(g,held))<26.):
		var i := rest_preview
		var eta := O.next_cut(s,i)
		var before := O.next_cut(s)
		var left := "~%.1f s"%before if is_finite(before) else "Stall"
		var right := "~%.1f s"%eta if is_finite(eta) else "Stall"
		var rate := O.throughput(s)
		forecast = s.Rain.forecast(s,-O.torque(s,i,0))
		tip = "Pause %d   •   Next cut %s → %s"%[i+1,left,right]
		if rate>0.: tip += "   •   Gallery %+.0f%%"%[100.*(O.throughput(s,-1,i)/rate-1.)]
		if held==i and not queuing and pointer.distance_to(pad_point(g,i))>=26. and point(g,i).distance_to(pointer)>8.:
			g.north.arrow(h,point(g,i),pointer,h.GOLD)
	else: rest_preview = -1
	if pad_preview>=0:
		var i := pad_preview
		var dual := O.faces(jobs[i])==2
		forecast = O.pad_forecast(s,i)
		var rate := forecast.z*O.gain(s,i)*(1. if dual else 2.)
		var left := O.travel(row,2)*(1.-O.fraction(s,i))/TAU
		var action := "Lift pad" if dual else "Add pad"
		tip = action+"   •   "+("Would stall" if rate<=0 else "~%.1f s left   •   %.1f spindle rpm"%[left*60./rate,forecast.z*O.gain(s,i)])
		var baseline := O.throughput(s)
		if rate>0 and baseline>0:
			tip += "   •   Gallery %+.0f%%"%[100.*(O.throughput(s,i)/baseline-1.)]
		if jobs[i].brake: tip = action+"   •   Tap to resume after adjustment"
		if held==i:
			var start := point(g,i)
			var end := pointer
			if pointer.distance_to(pad_point(g,i))<26.:
				end = pad_point(g,i).move_toward(start,26.)
			if start.distance_to(end)>12.: g.north.arrow(h,start,end,h.MINT)
	if held>=0 and rest_preview>=0 and pointer.distance_to(pad_point(g,held))<26.:
		var a := point(g,held)
		g.north.arrow(h,a,pad_point(g,held).move_toward(a,26.),h.MINT)
	elif held==6 or (source>=0 and held==source):
		var a: Vector2 = RACK.get_center() if held==6 else point(g,held)
		if exchanging:
			var load := O.torque(s,source,jobs[target].step+1)+O.torque(s,target,jobs[source].step+1)
			forecast = s.Rain.forecast(s,load)
			prospective = target
			draw_route(h,[source,target,source])
			var keep: String = O.exchange_hint(o,source,target)[1]
			tip = "Release to exchange   •   "+keep if forecast.z>0. else "Both cuts would stall   •   Try a free tool"
		elif queuing and target>=0 and (clearing or not jobs.has(target)):
			draw_route(h,[held,target])
		elif a.distance_to(pointer)>8.: g.north.arrow(h,a,pointer,h.MINT)
	h.panel(47,575,1186,99,h.INK,h.EDGE,18)
	var ahead := O.can_stage_next(s)
	h.panel(60,589,222,71,h.PANEL,h.GOLD if can or ahead else h.EDGE,12)
	h.label(60,618,"Gallery %d →"%(row+2) if ahead else "Glass blank",20,h.GOLD if can or ahead else h.FAINT,true,222)
	var rack := "48M brass" if can else ("Finish this gallery" if done%12+jobs.size()==12 else "All slots in use")
	if ahead: rack = "Edit first lens" if o.has("layout") else "Plan first lens"
	h.label(60,643,rack,16,h.FAINT,false,222)
	h.label(297,618,"Lenses in work",16,h.FAINT,false,169)
	h.label(297,647,"%d / %d"%[jobs.size(),O.capacity(s)],20,h.WHITE,true,169)
	if stalled(s) and pad_preview<0 and rest_preview<0:
		h.panel(490,590,300,66,h.PANEL,h.GOLD,10)
		h.label(490,629,"Engage reduction",18,h.GOLD,true,300)
		tip = "Stall   •   Tap a spindle to free torque or engage reduction"
	else:
		h.label(470,618,"After pause" if rest_preview>=0 else "After pad change" if pad_preview>=0 else "After handoff" if prospective>=0 else "Drive torque",16,h.FAINT,false,325)
		h.label(470,647,"%.1f / %.1f N·m"%[forecast.x,forecast.y],21,h.MINT if forecast.z>0 else h.GOLD,true,325)
	if O.pads_learned(s):
		var mode: int = o.get("policy",0)
		h.panel(803,589,181,71,h.PANEL,h.MINT if mode else h.GOLD,12)
		h.label(803,618,"Polishing pads",18,h.MINT if mode else h.GOLD,true,181)
		h.label(803,643,["Manual","Any gain","Gain > 20%"][mode],16,h.WHITE,false,181)
		if held==9 or (held<0 and PADS.has_point(pointer)):
			tip = "Tap to cycle   •   Auto pads check gallery gain at 20% polish"
	else:
		h.label(803,618,"Auto pads",18,h.FAINT,true,181)
		h.label(803,643,"Finish at 2×",16,h.FAINT,false,181)
	h.panel(996,589,224,71,h.PANEL,h.MINT if done and o.auto else h.EDGE,12)
	h.label(996,618,"Auto routing" if done else "Route memory",18,h.MINT if done and o.auto else h.FAINT,true,224)
	h.label(996,643,("%s   •   %d/6 learned"%["On" if o.auto else "Off",o.paths.size()]) if done else "Finish a lens",16,h.FAINT,false,224)
	if held<0 and rest_preview<0 and Time.get_ticks_msec()<until: tip = notice
	if o.has("carriage") and held<0 and not stalled(s):
		var c: Dictionary = o.carriage
		title = "%s   •   %d ↔ %d   •   %d%%"%["Auto exchange" if c.auto else "Teaching exchange",c.a+1,c.b+1,100*O.exchange_fraction(s)]
		tip = "Both cuts begin when the arms land   •   The shaft drives the exchange"
	if can and source<0 and s.brass<O.COST: tip = "Need 48M brass for a blank"
	return [title,tip]

func preparation(h,path: Array) -> Array:
	var g = h.game
	var s = g.state
	var step := path.size()
	var title := "Luminarium   •   First lens   •   Freight %d / 180"%s.Ballast.count(s)
	var tip := "Drag a blank to a spindle   •   Grinding starts on the final delivery"
	var ahead := row>O.row(s)
	if ahead:
		var left := 12-O.count(s)%12
		title = "Plan gallery %d   •   %d %s left in gallery %d"%[row+1,left,"lens" if left==1 else "lenses",row]
		tip = "Drag a blank to choose the first grinder   •   The current gallery keeps turning"
	if step==1: tip = "Drag from spindle %d to plan the bevel   •   Tap it for a refund"%(path.back()+1)
	if step==2: tip = "Drag from spindle %d to plan the polish   •   Tap it to undo"%(path.back()+1)
	if step==3: tip = "Starts on delivery   •   Tap spindle %d to undo the last step"%(path.back()+1)
	if ahead and step==3: tip = "Starts when gallery %d finishes   •   Tap spindle %d to undo the polish"%[row,path.back()+1]
	if ahead and step>1 and not s.fleet.optics.auto: tip = "Routing off   •   Turn on Auto routing in the current gallery to follow this path"
	if not step and s.brass<O.COST: tip = "Need 48M brass to reserve a blank"
	var origin: Vector2 = point(g,path.back()) if step else RACK.get_center()
	var current := hit(g,g.north.pointer if held>=20 else h.mouse)
	draw_route(h,path)
	for i in 6:
		var p := point(g,i)
		var selected: bool = step>0 and path.back()==i
		var color: Color = h.MINT if selected else (h.GOLD if path.has(i) else h.WHITE)
		var status := "%.2f× speed"%s.Cross.factor(s.Cross.target(6+row*6+i))
		if selected: status = "Tap to undo"
		elif step<3:
			var added: float = O.torque_at(s,row,i,step)-(O.load_at(s) if ahead else s.fleet.ballast.load)
			var rpm: float = s.Rain.forecast(s,added).z*O.gain_at(s,row,i)
			status = "%s  ~%.0f s"%[O.TASK[step],60.*O.travel(row,step)/(TAU*rpm)] if rpm>0. else "Would stall"
		if selected or (held>=20 and step<3): h.ring(p,54,color,1. if selected or current==i else .5)
		h.panel(p.x-83,p.y+64,166,61,h.INK,color,12)
		h.label(p.x-83,p.y+88,"Spindle %d"%(i+1),17,color,true,166)
		h.label(p.x-83,p.y+111,status,16,h.FAINT,false,166)
	h.panel(47,575,1186,99,h.INK,h.EDGE,18)
	h.panel(60,589,222,71,h.PANEL,h.MINT if step else h.GOLD,12)
	h.label(60,618,"Blank seated" if step else "Glass blank",20,h.MINT if step else h.GOLD,true,222)
	h.label(60,643,("Awaiting drive" if ahead else "Waiting for freight") if step else "48M brass",16,h.FAINT,false,222)
	for j in 3:
		var x := 302+j*210
		var ink: Color = h.MINT if j<step else (h.GOLD if j==step else h.FAINT)
		h.label(x,618,"%d   %s"%[j+1,O.TASK[j]],17,ink,true,196)
		h.label(x,644,"Spindle %d"%(path[j]+1) if j<step else "Choose a spindle" if j==step else "—",16,h.WHITE,false,196)
	if held>=20 and step<3: g.north.arrow(h,origin,g.north.pointer,h.MINT)
	if ahead:
		var status := "Running"
		for job in s.fleet.optics.jobs.values():
			if job.ready or job.brake: status = "Check tools"
		if stalled(s): status = "Stalled"
		h.panel(946,589,270,71,h.PANEL,h.GOLD if status!="Running" else h.EDGE,12)
		h.label(952,618,"Gallery %d   •   %s"%[row,status],17,h.MINT if status=="Running" else h.GOLD,true,260)
		h.label(952,644,"Return to tools",16,h.WHITE,false,260)
		return [title,tip]
	var n: int = s.Ballast.bay(s)
	var progress: float = s.Ballast.position(s,n)/(TAU*s.Ballast.travel(n,5))
	h.panel(946,589,270,71,h.PANEL,h.EDGE,12)
	var freight := "Tower 36   •   %d%%"%(progress*100)
	if not s.Ballast.active(s):
		freight = "Dispatch freight"
		if step: tip = "Press B to dispatch the remaining freight   •   Your route is saved"
	elif s.Honey.forecast(s,s.Honey.gear(s)).z<=0.: freight = "Lift stalled"
	h.label(952,618,freight,17,h.MINT,true,260)
	h.label(952,644,"Return to lift   [B]",16,h.FAINT,false,260)
	return [title,tip]


# Separate lanes keep both transfers legible even when polish returns
# to the grinding spindle. Stop each arrow at the edge of the collet.
func draw_route(h,path: Array,completed := 0):
	var g = h.game
	for j in range(1+completed,path.size()):
		var a := point(g,path[j-1])
		var b := point(g,path[j])
		# Nest a return journey outside the shorter curve. On a
		# through route, leave the shared spindle on the opposite side.
		var outer := false
		if path.size()==3 and (path[1]-path[0])*(path[2]-path[1])<0:
			var longer := 1 if abs(path[1]-path[0])>abs(path[2]-path[1]) else 2
			outer = j==longer
		var lane := Vector2.UP*(155. if outer else 88.)
		var offset := Vector2.RIGHT*signf(b.x-a.x)*(-24. if outer else 24.)
		var start := a+offset+Vector2.UP*50.
		var end := b-offset+Vector2.UP*50.
		var arc := PackedVector2Array()
		for i in 41:
			arc.append(start.bezier_interpolate(start+lane,end+lane,end,i/40.))
		var color: Color = h.GOLD if j==1 else h.MINT
		h.draw_polyline(arc,h.INK,8,true)
		h.draw_polyline(arc,color,3,true)
		h.draw_circle(start,7,h.INK,true,-1,true)
		h.draw_circle(start,4,color,true,-1,true)
		h.draw_colored_polygon(PackedVector2Array([end+Vector2.DOWN*8,end+Vector2(-13,-16),end+Vector2(13,-16)]),h.INK)
		h.draw_colored_polygon(PackedVector2Array([end+Vector2.DOWN*3,end+Vector2(-9,-14),end+Vector2(9,-14)]),color)
