extends RefCounted
const L = preload("res://locks.gd")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const GOLD := "ebad56"
const BLUE := "124561"
const TRIM := ["e16932","25d8cc","a681f7"]
var root: Node3D
var gears := []
var gates := []
var pistons := []
var fanlights := []
var selected := 0
var draft := []
var options := []
var hint := -1
var plan := {}
var threading := false
var previous := Vector2.ZERO
var last := []
var planning := false
const LIVE := Rect2(802,238,419,54)
const RESUME := Rect2(802,306,419,49)
var cam_lift := -1
var cam_target := -1
var run := []
var outlets := []
var pressure_site := -1
var wide := false
var collars := []
var installed := -1
var trained := 0
var heard := -1

class PressureTimes:
	var key: Array
	var values: Vector3
	func compare(trial):
		values = Vector3(trial.pressure_time(-1),trial.pressure_time(1),trial.pressure_time(0))

var request := -1
var pending: PressureTimes
var pressure_key := []
var estimates := Vector3.ZERO
var sampled_at := 0
var boost_lift := -1
var boost_result := ""

func finish_request():
	if request<0: return
	WorkerThreadPool.wait_for_task_completion(request)
	if pending.key==pressure_key: estimates = pending.values
	request = -1
	pending = null

# Only the private snapshot crosses the thread boundary. Never show
# another charge's times while waiting for a fresh pair of forecasts.
func compare(s):
	var job: Dictionary = s.fleet.ice.raising
	var key := [L.count(s),job.hits,job.bank,job.get("cam",-1),s.fleet.hive.stop,
		s.drive,s.couplings[4],s.governor,s.Honey.gear(s),s.Honey.shifting(s),
		s.reserve>0.,s.queued_winds]
	if key!=pressure_key:
		pressure_key = key
		estimates = Vector3.ZERO
	if request>=0 and WorkerThreadPool.is_task_completed(request): finish_request()
	var now := Time.get_ticks_msec()
	if request>=0 or (estimates!=Vector3.ZERO and now-sampled_at<400): return
	sampled_at = now
	pending = PressureTimes.new()
	pending.key = key
	request = WorkerThreadPool.add_task(pending.compare.bind(s.simulation_copy()),false,"North Locks pressure")

func duration(seconds: float) -> String:
	if not is_finite(seconds): return "stall"
	return "%.1fs"%maxf(.1,seconds) if seconds<100 else "%ds"%roundi(seconds)


# A keyed collar seats above the spindle crown. Its offset pin inherits
# the real arbor transform, including reversals on neighbouring works.
func make_collars(b):
	var m := preload("res://metalwork.gd").new()
	m.ring(.106,.18,.328,.11,b.GOLD,20)
	m.disk(.32,.42,.079,b.NAVY,24,false)
	m.ring(.319,.416,.425,.08,b.GOLD,24)
	m.disk(.14,.495,.071,b.GOLD,16,false)
	m.bar(0.,.108,.56,.155,.501,.077,b.GOLD)
	m.bar(0.,.177,.518,.101,.55,.024,b.MINT)
	var start := m.vertices.size()
	m.disk(.091,.601,.123,b.NAVY,12,false)
	m.disk(.069,.674,.023,Color("fff8b5"),12,false)
	for j in range(start,m.vertices.size()): m.vertices[j] += Z*.47
	var mesh = m.bake()
	for work in b.works:
		var cap := MeshInstance3D.new()
		cap.mesh = mesh
		cap.material_override = b.finish
		work.joint.add_child(cap)
		cap.hide()
		collars.append(cap)

func build(b,map):
	make_collars(b)
	var c = map.city
	root = c.group(b.root,Vector3.ZERO)
	var base = c.group(root,Vector3.ZERO)
	for k in 3:
		var p: Vector3 = b.site(27+k)-Z*3.2
		var rotor = map.wheel(root,p,32,c.BRASS if k==1 else c.COPPER)
		gears.append(rotor)
		c.box(base,p-UP*.94+Z*1.6,Vector3(.95,.38,3.2),GOLD)
		c.drum(base,p-UP*1.03,1.56,.76,BLUE,1.55,24)
		c.drum(base,p-UP*.35,.32,.62,GOLD)
		c.drum(rotor,UP*.15,.22,.23,GOLD)
		c.drum(rotor,UP*.4,.69,.39,BLUE,.61)
		for j in 8:
			var a := j*TAU/8
			c.drum(rotor,UP*.61+(X*cos(a)+Z*sin(a))*.52,.067,.08,GOLD)
		c.drum(rotor,UP*.71,.34,.21,GOLD)
		c.drum(base,p+UP*1.18,.39,.75,BLUE)
		for h in [.89,1.51]: c.drum(base,p+UP*h,.43,.1,GOLD)
		var piston = c.group(root,p+UP*1.56)
		c.drum(piston,UP*.5,.227,1.,"a9e9ec")
		pistons.append(piston)
		map.Batch.bake_upright(rotor,c.metal)
		c.box(base,p-UP*1.04-Z*1.47,Vector3(3.19,.65,1.93),BLUE)
		c.box(base,p-UP*.74-Z*2.29,Vector3(3.19,.16,.27),GOLD)
		for sign0 in [-1,1]:
			var col: Vector3 = p+X*sign0*1.32-Z*1.64
			c.drum(base,col+UP*2.47,.245,7.5,BLUE,.21,10)
			for j in 7: c.drum(base,col+UP*(1.57+j*.75),.275,.125,GOLD)
			c.drum(base,col+UP*6.46,.271,.79,TRIM[k],0.,8)
		c.box(base,p+UP*6.25-Z*1.64,Vector3(2.2,.14,.35),GOLD)
		c.box(base,p+UP*6.-Z*1.64,Vector3(2.66,.36,.45),BLUE)
		# Enamel fanlights sit entirely above the gate's upper travel stop.
		var crest := p+UP*6.16-Z*1.64
		var lights = c.group(root,crest)
		fanlights.append(lights)
		var lens = c.drum(lights,Z*.42,.157,.03,c.LIT,-1.,16)
		lens.rotation.x = PI*.5
		for j in 13:
			var angle := (j-6)*PI/16.
			var radial := UP*cos(angle)+X*sin(angle)
			var rib = c.box(base,crest+radial*.59,Vector3(.18,.61,.19),TRIM[k] if j%2 else BLUE)
			rib.rotation.z = -angle
			var light = c.box(lights,radial*.64+Z*.105,Vector3(.073,.395,.024),c.LIT)
			light.rotation.z = -angle
			var cap = c.box(base,crest+radial*.9,Vector3(.177,.084,.26),GOLD)
			cap.rotation.z = -angle
		map.Batch.bake_upright(lights,c.metal)
		for side in [-1.,1.]:
			for j in 6:
				c.drum(base,p+X*side*1.32+UP*(1.62+.75*j)-Z*1.64,.255,.06,TRIM[k])
		for j in 3:
			var boss = c.drum(base,crest+Z*(.20+.08*j),[.40,.32,.207][j],.095,[GOLD,BLUE,TRIM[k]][j],-1,12)
			boss.rotation.x = PI*.5
		var gate = c.group(root,p)
		gates.append(gate)
		c.drum(gate,Vector3.ZERO,.4,.31,GOLD)
		c.box(gate,-Z*.86,Vector3(.4,.28,1.52),BLUE)
		for y in [-1.45,0.]:
			c.box(gate,UP*y-Z*1.64,Vector3(2.05,.2,.31),GOLD)
		for j in 9:
			c.box(gate,X*(j-4)*.23-UP*.72-Z*1.64,Vector3(.17,1.28,.2),TRIM[k] if j%2 else BLUE)
		for j in 7:
			for y in [-1.45,0.]:
				var stud = c.drum(gate,X*(j-3)*.28+UP*y-Z*1.469,.05,.04,BLUE,-1,8)
				stud.rotation.x = PI*.5
		map.Batch.bake_upright(gate,c.metal)
	map.Batch.bake_upright(base,c.metal)

func sync(b,map,s):
	if not L.open(s):
		if root: root.hide()
		if installed>0:
			for cap in collars: cap.hide()
		installed = 0
		trained = 0
		plan = {}
		threading = false
		planning = false
		last.clear()
		draft.clear()
		selected = 0
		return
	if b.held==13: trim_cam(s)
	if not root: build(b,map)
	root.show()
	for g in 3:
		gears[g].rotation.y = fmod(map.city.mesh_phase(PI,b.wheels[27+g].rotation.y,32,32),TAU)
		gates[g].position.y = 1.84+.62*(L.levels(s)[g]+L.progress(s,g))
		pistons[g].scale.y = gates[g].position.y-1.56
	var f: Dictionary = s.fleet.ice
	for g in 3:
		fanlights[g].visible = L.primed(s)==g or (L.active(s) and f.raising.gate==g and f.raising.has("primed"))
	var mask: int = f.get("valves",0)
	if L.active(s) and f.raising.has("cam"): mask |= 1<<f.raising.cam
	if installed!=mask:
		for i in collars.size(): collars[i].visible = (mask&(1<<i))!=0
		installed = mask
	var status := [L.count(s),f.get("valves",0),L.primed(s),f.get("raising",{}).get("gate",-1),f.has("waiting"),s.Honey.pending(s)]
	if status==last: return
	last = status
	trained = String.num_int64(f.get("valves",0),2).count("1")
	if not L.active(s) or f.has("waiting"): planning = false
	if not available(s,selected):
		draft.clear()
		for g in 3:
			if available(s,g):
				selected = g
				break
	refresh(s)

func available(s,g: int) -> bool:
	var f: Dictionary = s.fleet.ice
	return L.levels(s)[g]<6 and not f.has("waiting") and not s.Honey.pending(s) and (not L.active(s) or f.raising.gate!=g)

func show_plan(s):
	if plan and plan.total==1:
		plan = {}
		hint = -1
		return
	var choices := L.plans(s,selected,draft)
	if not choices: return
	var index := 0
	for i in choices.size():
		if plan and choices[i].path==plan.path:
			index = (i+1)%choices.size()
			break
	plan = choices[index]
	plan.primed = L.primed(s)==selected
	plan.gate = selected
	plan.lift = L.count(s)
	plan.index = index+1
	plan.total = choices.size()
	hint = plan.path[draft.size()]

func refresh(s):
	options.clear()
	hint = -1
	if plan:
		var valid: bool = plan.gate==selected and plan.lift==L.count(s) and available(s,selected)
		if valid and draft.size()<plan.path.size() and plan.path.slice(0,draft.size())==draft:
			hint = plan.path[draft.size()]
			if plan.primed!=(L.primed(s)==selected):
				plan.primed = not plan.primed
				plan.load *= L.LOAD_FACTOR if plan.primed else 1./L.LOAD_FACTOR
		else: plan = {}
	if not available(s,selected): return
	var n: int = L.levels(s)[selected]
	for i in 30:
		if L.accepts(selected,n,draft,i) and L.solve(selected,n,draft+[i],L.LIMIT[n]):
			options.append(i)

func button(g: int) -> Rect2:
	return Rect2(802+g*143,177,133,54)

func add(b,game,i: int):
	if i<0: return
	var s = game.state
	if draft.size()>1 and i==draft[-2]:
		draft.pop_back()
	elif i in options: draft.append(i)
	else: return
	game.play_sound(game.SEAT,-10.)
	if i>=27:
		if L.submit(s,selected,draft,threading and plan and draft==plan.path):
			game.play_sound(game.LATCH,-6.)
			game.save()
		draft.clear()
		b.held = -1
		sync(b,game.north,s)
	refresh(s)

# Coalesced pointer events can jump over several outlets on a
# straight run. Only count rings the pointer actually crossed in order.
func trace_pipe(b,game,p: Vector2):
	var a := previous
	previous = p
	if threading and plan:
		while hint>=0:
			var center: Vector2 = b.point(game,hint)
			var crossing := Geometry2D.get_closest_point_to_segment(center,a,p)
			if center.distance_to(crossing)>34.: break
			var site := hint
			add(b,game,site)
			if b.held!=12 or site==hint: return
			a = crossing
	add(b,game,b.hit(game,p))

func press(b,game,p: Vector2):
	var s = game.state
	if s.Wind.open(s) and game.north.gale.LINK.has_point(p):
		game.north.view_gale(game,false)
		return
	if L.active(s):
		if planning and (LIVE.has_point(p) or button(s.fleet.ice.raising.gate).has_point(p)):
			planning = false
			return
		if not planning and draft and RESUME.has_point(p):
			planning = true
			return
	for g in 3:
		if button(g).has_point(p) and available(s,g):
			if g==selected and draft:
				planning = L.active(s)
				return
			selected = g
			planning = L.active(s)
			draft.clear()
			refresh(s)
			return
	if L.active(s) and not planning:
		var site: int = b.hit(game,p)
		var bank := L.pressure(s)
		if bank>=0 and site==s.fleet.ice.raising.path[bank]:
			b.held = 14
			cam_lift = L.count(s)
			pressure_site = site
		elif site==s.fleet.ice.raising.path[0] and L.socket(s)>=0:
			b.held = 13
			cam_lift = L.count(s)
			cam_target = L.socket(s)
			run.clear()
			outlets = L.outlets(s)
		elif L.recall(s,site):
			sync(b,game.north,s)
			game.play_sound(game.SEAT,-11.)
			game.save()
		elif L.relieve(s,site):
			game.save()
		return
	if not available(s,selected): return
	if Rect2(802,405,202,49).has_point(p):
		draft.clear()
		plan = {}
		planning = false
		refresh(s)
		return
	if Rect2(1021,405,202,49).has_point(p) and options:
		show_plan(s)
		return
	b.held = 12
	previous = p
	var start: int = b.hit(game,p)
	threading = plan and draft.is_empty() and start==L.SOURCE[selected]
	add(b,game,start)

func aimed(b,game,bank: int) -> int:
	var s = game.state
	if b.held!=14 or cam_lift!=L.count(s): return 0
	var path: Array = s.fleet.ice.raising.path
	if pressure_site!=path[bank]: return 0
	var target: int = b.hit(game,game.north.pointer)
	for step in [-1,1]:
		if target==path[bank+step]: return step
	return 0

func drop_pressure(b,game,p: Vector2):
	var s = game.state
	if cam_lift!=L.count(s): return
	var bank := L.pressure(s)
	if bank<0: return
	var target: int = b.hit(game,p)
	var load: bool = target==s.fleet.ice.raising.path[bank-1]
	var before: float = s.Honey.work(s) if load else s.fleet.hive.stop
	if L.prime(s,pressure_site,target-27):
		boost_lift = L.count(s)
		boost_result = "%s primed   •   25%% less pump torque next lift"%L.NAME[target-27]
		game.play_sound(game.LATCH,-10.,p.x)
		game.save()
	elif L.divert(s,pressure_site,target):
		boost_lift = L.count(s)
		if load:
			boost_result = "Load   •   Pump torque reduced by %.2f N·m"%(before-s.Honey.work(s))
		else:
			boost_result = "Turns   •   Stroke shortened by %.2f turns"%((before-s.fleet.hive.stop)/TAU)
		game.play_sound(game.LATCH,-10.,p.x)
		game.save()

# Only discard the expired head of the gesture. Never carry a drag
# across lifts, or replace it with a different sequence of valves.
func trim_cam(s):
	if cam_lift!=L.count(s) or cam_target<0: return
	var next := L.socket(s)
	if next==cam_target: return
	var passed := outlets.find(next)
	if passed<0:
		cam_target = -1
		run.clear()
		outlets.clear()
		return
	outlets = outlets.slice(passed)
	run = run.slice(mini(passed,run.size()))
	cam_target = next

func trace_cam(s,site: int):
	trim_cam(s)
	if site<0 or cam_lift!=L.count(s) or cam_target<0: return
	if run.size()>1 and run[-2]==site: run.pop_back()
	elif run.size()<outlets.size() and outlets[run.size()]==site: run.append(site)

func on_socket(b,game,p: Vector2) -> bool:
	var s = game.state
	return cam_lift==L.count(s) and cam_target>=0 and cam_target==L.socket(s) and b.hit(game,p)==(cam_target if not run else run.back())

func drop_cam(b,game,p: Vector2):
	var s = game.state
	trace_cam(s,b.hit(game,p))
	if not on_socket(b,game,p): return
	if L.program(s,run):
		sync(b,game.north,s)
		game.play_sound(game.SEAT,-8.)
		game.save()

func overlay(b,h) -> Array:
	var game = h.game
	var s = game.state
	var f: Dictionary = s.fleet.ice
	var busy := L.active(s)
	var quicker := 0
	var aimed_cam: bool = b.held==13 and on_socket(b,game,game.north.pointer)
	var n: int = L.levels(s)[selected]
	var ready := available(s,selected) and (not busy or planning)
	h.label(805,151,"North Locks",26,h.WHITE,true)
	h.label(1016,150,"%d / 18 lifts"%L.count(s),18,h.GOLD,false,198)
	for g in 3:
		var r := button(g)
		var ink: Color = h.GOLD if selected==g and ready else (h.WHITE if available(s,g) else h.FAINT)
		if busy and f.raising.gate==g: ink = h.MINT
		if busy and draft and g==selected: ink = h.GOLD
		h.panel(r.position.x,r.position.y,r.size.x,r.size.y,h.INK,ink,11)
		h.label(r.position.x,r.position.y+33,"%s  %d/6"%[L.NAME[g],L.levels(s)[g]],17,ink,true,r.size.x)
		if L.primed(s)==g: h.cog(r.position+Vector2(12,12),8,h.GOLD)
	var info := "All three gates are open"
	if busy:
		info = "Raising %s   •   %d%%"%[L.NAME[f.raising.gate],L.progress(s,f.raising.gate)*100.]
		if not ready and f.raising.has("primed"): info += "   •   Primed −25% load"
	elif ready and draft:
		var mark := L.next_mark(selected,n,draft)
		info = "Continue to the gold gate" if mark>=27 else "Continue to marker %d"%(L.MARKS[selected][n].find(mark)+1)
	elif ready: info = "Start at Go" if plan else "Start at the teal ring"
	elif s.Honey.pending(s): info = "Waiting for the bee"
	if busy and ready:
		h.panel(LIVE.position.x,LIVE.position.y,LIVE.size.x,LIVE.size.y,h.INK,h.MINT,11)
		var action := "View lift"
		if L.socket(s)>=0: action = "Set cam"
		if L.valve(s)>=0 and L.valve(s)==L.socket(s): action = "Open valve"
		if L.pressure(s)>0: action = "Use pressure"
		info += "   •   "+action+"  →"
	h.label(793,268,info,19,h.MINT,true,442)
	if busy:
		h.draw_rect(Rect2(806,282,415,5),h.EDGE)
		h.draw_rect(Rect2(806,282,415*L.progress(s,f.raising.gate),5),h.GOLD)
	var title := "North Locks   •   %d / 18 lifts"%L.count(s)
	var help := "Press V to inspect the gates"
	if ready:
		var marks: Array = L.MARKS[selected][n]
		title = ("Queue " if busy else "Route to ")+L.NAME[selected]+"   •   %d / %d sites"%[draft.size(),L.LIMIT[n]]
		help = "Trace through the numbers   •   Show pipe to compare routes and set a cam"
		if draft: help = "Continue through teal rings   •   Retrace one step to undo"
		var reward := "West   −5% base lock torque per lift"
		if selected==1: reward = "Crown   −4.5% base turns per lift"
		if selected==2: reward = "East   +%s brass / turn"%h.amount(s.North.trade_gain(s,.25))
		h.label(792,323,reward,18,h.WHITE,false,444)
		var preview := "Visit mills to ease the load"
		var primed := L.primed(s)==selected
		if primed: preview = "Primed   •   25% less pump torque this lift"
		if draft:
			var torque := L.torque(s,selected,draft)*(L.LOAD_FACTOR if primed else 1.)
			preview = "%s   •   %.1f turns   •   %.1f N·m"%["Primed" if primed else "So far",L.turns(s,selected,draft),torque]
		if plan:
			title = "%s pipe %d / %d   •   %d automatic   •   %d new valves"%[L.NAME[selected],plan.index,plan.total,plan.path.size()-1-plan.fresh,plan.fresh]
			preview = "%.2f turns   •   %.1f N·m at start"%[plan.turns,plan.load]
			help = "Trace the gold pipe   •   Trained valves open automatically"
			if plan.fresh:
				help = "Finish to train new valves   •   Use the gold cam for earlier relief"
				if not draft or (threading and b.held==12):
					preview = "Tap %.2f   /   Drag %.2f turns   •   %.1f N·m"%[plan.turns,plan.linked,plan.load]
					help = "Drag from Go to the gate in one stroke to set the cam"
					if draft: help = "Keep holding through the gold gate to set the cam"
			for j in range(maxi(1,draft.size()),plan.path.size()):
				var a: Vector2 = b.point(game,plan.path[j-1])
				var z: Vector2 = b.point(game,plan.path[j])
				h.draw_line(a,z,h.INK,10,true)
				h.draw_dashed_line(a,z,h.GOLD,5,10,true,true)
		elif not draft and trained and not primed:
			preview = "%d automatic valves   •   Reuse gold sites"%trained
		h.label(792,364,preview,17,h.MINT if plan else h.FAINT,false,444)
		var action := "Show pipe"
		if plan: action = "Hide pipe" if plan.total==1 else "Next pipe"
		for k in 2:
			h.panel(802+k*219,405,202,49,h.INK,h.EDGE,11)
			h.label(802+k*219,436,action if k else "Clear path",18,h.WHITE,false,202)
		for j in draft.size()-1:
			var a: Vector2 = b.point(game,draft[j])
			var z: Vector2 = b.point(game,draft[j+1])
			h.draw_line(a,z,h.INK,11,true)
			h.draw_line(a,z,h.MINT,5,true)
		for i in 30:
			var p: Vector2 = b.point(game,i)
			var dest := i==27+selected
			if plan and i in plan.path and i not in draft:
				h.draw_circle(p,10,h.INK)
				h.draw_circle(p,6,h.GOLD)
			if i in options or i==L.SOURCE[selected] or dest or i in marks or i in draft:
				var color: Color = h.GOLD if dest or i==hint else (h.MINT if i in options or i in draft else h.WHITE)
				var radius := 31 if i in options else 21
				h.draw_circle(p,radius,h.INK)
				h.draw_circle(p,radius,color,false,3,true)
				var caption := "Go" if i==L.SOURCE[selected] else ("▲" if dest else (str(marks.find(i)+1) if i in marks else ""))
				if caption: h.label(p.x-32,p.y+6,caption,18,color,true,64)
				elif i in draft or i==hint: h.draw_circle(p,8,color)
			if f.get("valves",0)&(1<<i):
				h.draw_circle(p+Vector2(17,-19),9,h.INK)
				h.cog(p+Vector2(17,-19),7,h.GOLD)
	elif busy:
		var desc: String = "Queued   •   "+L.NAME[f.waiting.gate] if f.has("waiting") else "Select another gate to queue a lift"
		if not f.has("waiting") and not options: desc = "Last gate   •   "+L.NAME[f.raising.gate]
		if draft:
			h.panel(RESUME.position.x,RESUME.position.y,RESUME.size.x,RESUME.size.y,h.INK,h.GOLD,11)
			desc = "Resume %s   •   %d / %d sites"%[L.NAME[selected],draft.size(),L.LIMIT[n]]
		h.label(792,337,desc,18,h.GOLD if draft else h.WHITE,true,444)
		var tally := "%d / %d valves open"%[f.raising.hits,f.raising.path.size()-1]
		if f.raising.has("saved"): tally += "   •   %.2f turns saved"%f.raising.saved
		h.label(792,389,tally,17,h.MINT,false,444)
		var cam: int = f.raising.get("cam",-1)
		var next := L.socket(s)
		var detail := "Trained valves open automatically"
		help = "Automatic valves   •   V to inspect"
		if cam>=0:
			detail = "Cam set   •   Tap it to recall"
			help = "The cam returns when the pulse opens the valve"
			if f.raising.has("cam_queue"):
				detail = "Cam route   •   %d valves left"%(1+f.raising.cam_queue.size())
				help = "Tap the teal cam to recall it and clear its route"
		elif next>=0:
			detail = "Drag the gold cam through teal rings"
			help = "Set the cam ahead of time or tap when the ring fills"
			if L.valve(s)==next:
				detail = "Tap the teal valve now"
				help = "Tap for relief now   •   All outlets learn when the lift finishes"
			if b.held==13:
				help = "Move to the teal ring   •   Release elsewhere to cancel"
				if aimed_cam: help = "Release to open the valve" if L.valve(s)==next else "Release to set the cam"
				elif cam_target!=next or cam_lift!=L.count(s): help = "Pulse passed   •   Release to try again"
		var charge := L.pressure(s)
		if f.raising.has("primed"): title = "Primed   •   25% less pump torque this lift"
		if boost_lift==L.count(s): title = boost_result
		if next>=0:
			var count := L.outlets(s).size()
			if count==1:
				title = "Open early   •   Save %.2f turns   •   Reopens on later lifts"%L.sweep_saving(s,1)
			else:
				title = "Link %d valves   •   Save %.2f pump turns"%[count,L.sweep_saving(s,count)]
				if b.held!=13:
					help = "Drag the gold cam through the numbers   •   Valves reopen on future lifts"
		if next>=0 and b.held==13 and cam_lift==L.count(s) and cam_target==next and run:
			title = "Cam route   •   %d / %d valves   •   Save %.2f more turns"%[run.size(),outlets.size(),L.sweep_saving(s,run.size())]
			detail = "Follow the next teal ring" if run.size()<outlets.size() else "All remaining valves linked"
			help = "Release on the last gold ring   •   Retrace to undo"
			if aimed_cam:
				help = "Release to set the cam   •   Pull away to cancel"
				if run.size()==outlets.size() and run.size()>1: help = "Release to let the cam travel and free the pump for pressure boosts"
		if charge>0:
			var choice := aimed(b,game,charge)
			compare(s)
			detail = "Drag the gold gear to Load or Turns"
			title = "Pressure ready   •   Comparing lift times"
			if estimates!=Vector3.ZERO:
				var load_time := duration(estimates.x)
				var turn_time := duration(estimates.y)
				if load_time!=turn_time: quicker = -1 if estimates.x<estimates.y else 1
				title = "Estimate   •   No boost %s   /   Load %s   /   Turns %s"%[duration(estimates.z),load_time,turn_time]
				if quicker: detail = "Drag the gold gear to %s for a faster lift"%("Load" if quicker<0 else "Turns")
				elif not is_finite(estimates.x): detail = "Engage a lower gear or check the clutch"
			help = "Load   −25% pump torque     •     Turns   −15% travel left"
			if choice<0:
				var pump: float = s.Honey.work(s)
				detail = "Pump torque   %.2f → %.2f N·m"%[pump,pump*L.LOAD_FACTOR]
			elif choice>0:
				var turns: float = (s.fleet.hive.stop-s.Honey.travel(s))/TAU
				detail = "Turns left   %.2f → %.2f"%[turns,turns*L.STROKE_FACTOR]
			if choice: help = "Release to use stored pressure   •   Pull away to cancel"
			else:
				for g in 3:
					if not L.can_prime(s,g): continue
					help = "Boost this lift or drag to another gate to prime its next lift"
					if b.held==14 and b.hit(game,game.north.pointer)==27+g:
						detail = "Prime %s   •   25%% less pump torque"%L.NAME[g]
						help = "Release to store this charge until %s starts"%L.NAME[g]
						break
		elif next<0 and cam<0 and f.raising.has("used"):
			detail = "Pump %.1f N·m   •   %.2f turns left"%[s.Honey.work(s),(s.fleet.hive.stop-s.Honey.travel(s))/TAU]
		h.label(792,432,detail,17,h.FAINT,false,444)
	elif L.count(s)==18:
		h.label(792,316,"The northern pass is clear",19,h.WHITE,true,444)
		h.label(792,347,"Rig wind towers to power the organ",17,h.MINT,false,444)
		h.panel(803,368,420,83,h.INK,h.GOLD,14)
		h.label(803,418,"Gale Reach   [Y]",23,h.GOLD,true,420)
	if busy:
		if ready: return [title,help]
		var route: Array = f.raising.path
		var at := L.progress(s,f.raising.gate)*(route.size()-1)
		for j in route.size()-1:
			var a: Vector2 = b.point(game,route[j])
			var z: Vector2 = b.point(game,route[j+1])
			# Leave the installed pins visible inside their bezels.
			var line_start := a.move_toward(z,18.) if installed&(1<<route[j]) else a
			var line_end := z.move_toward(a,18.) if installed&(1<<route[j+1]) else z
			h.draw_line(line_start,line_end,h.INK,10,true)
			h.draw_line(line_start,line_end,h.GOLD,4,true)
			if int(at)==j:
				var p := a.lerp(z,at-j)
				h.draw_circle(p,9,h.INK)
				h.draw_circle(p,6,h.GOLD)
		for site in route.slice(1):
			if f.get("valves",0)&(1<<site):
				var v: Vector2 = b.point(game,site)
				h.draw_circle(v,18,h.INK,false,5,true)
				h.draw_circle(v,18,h.GOLD,false,2,true)
		var target := L.socket(s)
		var cam: int = f.raising.get("cam",-1)
		if target>=0 or cam>=0:
			var origin: Vector2 = b.point(game,route[0] if cam<0 else cam)
			if cam<0:
				h.draw_circle(origin,23,h.INK)
				if b.held==13:
					h.ring(origin,10,h.FAINT)
					h.draw_circle(origin,4,h.FAINT)
				else: h.cog(origin,16,h.GOLD)
			h.ring(origin,23,h.MINT if cam>=0 else h.GOLD)
			if cam>=0:
				h.draw_circle(origin,20,h.INK)
				h.cog(origin,15,h.MINT)
				for site in f.raising.get("cam_queue",[]):
					var next_pin: Vector2 = b.point(game,site)
					h.draw_circle(next_pin,11,h.INK)
					h.ring(next_pin,10,h.GOLD)
					h.draw_circle(next_pin,4,h.GOLD)
				var step := route.find(cam)-1
				var fraction := clampf(inverse_lerp(f.raising.cam_start,step+.2,at),0.,1.)
				if fraction>0.: h.draw_arc(origin,29,-PI/2,-PI/2+TAU*fraction,48,h.MINT,4,true)
			else:
				var drawing: bool = b.held==13 and cam_lift==L.count(s) and cam_target==target and not run.is_empty()
				if drawing:
					for i in run:
						var knot: Vector2 = b.point(game,i)
						h.draw_circle(knot,15,h.INK)
						h.ring(knot,15,h.GOLD)
						h.draw_circle(knot,6,h.GOLD)
					origin = b.point(game,run.back())
					target = outlets[run.size()] if run.size()<outlets.size() else run.back()
				var line := outlets if drawing else L.outlets(s)
				var first := run.size() if drawing else 0
				for k in range(first,line.size()):
					var marker: Vector2 = b.point(game,line[k])
					h.draw_circle(marker,20,h.INK)
					h.ring(marker,18,h.MINT)
					h.label(marker.x-18,marker.y+6,str(k+1),17,h.WHITE,true,36)
				var p: Vector2 = b.point(game,target)
				var live := L.valve(s)==target
				if first<line.size():
					h.draw_circle(p,30,h.INK,false,8,true)
					h.draw_circle(p,30,h.MINT,false,3,true)
				if drawing: h.ring(origin,25,h.GOLD)
				if live and not aimed_cam and first<line.size():
					h.draw_circle(p,20,h.INK)
					h.draw_circle(p,16,h.MINT)
					h.label(p.x-18,p.y+6,str(first+1),17,h.INK,true,36)
				if live: h.draw_arc(p,35,-PI/2,-PI/2+TAU*(.92-fmod(at,1.))/.76,48,h.MINT,4,true)
				if drawing or (b.held==13 and cam_target==target and cam_lift==L.count(s)):
					var pointer: Vector2 = origin if aimed_cam and drawing else game.north.pointer
					if pointer.distance_to(origin)>52: game.north.arrow(h,origin.move_toward(pointer,26),pointer.move_toward(origin,20),h.GOLD,false)
					h.draw_circle(pointer,17,h.INK)
					h.cog(pointer,16,h.GOLD)
		var bank := L.pressure(s)
		if bank>0:
			var choice := aimed(b,game,bank)
			var source: Vector2 = b.point(game,route[bank])
			h.draw_circle(source,22,h.INK)
			h.ring(source,23,h.GOLD)
			h.cog(source,16,h.GOLD)
			for step in [-1,1]:
				var at_site: Vector2 = b.point(game,route[bank+step])
				var tone: Color = h.MINT if step<0 else h.GOLD
				var mark := "Load" if step<0 else "Turns"
				if choice==step:
					h.draw_line(source.move_toward(at_site,24),at_site.move_toward(source,24),tone,6.,true)
					h.ring(at_site,30,tone)
				h.draw_circle(at_site,27,tone if choice==step else h.INK)
				h.ring(at_site,28,tone)
				if quicker==step and not choice: h.ring(at_site,33,tone)
				var ink: Color = h.INK if choice==step else tone
				if estimates==Vector3.ZERO:
					h.label(at_site.x-28,at_site.y+5,mark,15,ink,true,56)
				else:
					h.label(at_site.x-28,at_site.y-2,mark,14,ink,true,56)
					h.label(at_site.x-28,at_site.y+14,duration(estimates.x if step<0 else estimates.y),13,ink,true,56)
			for g in 3:
				if not L.can_prime(s,g): continue
				var seat: Vector2 = b.point(game,27+g)
				var over: bool = b.held==14 and b.hit(game,game.north.pointer)==27+g
				h.draw_circle(seat,29,h.GOLD if over else h.INK)
				h.ring(seat,29,h.GOLD)
				h.label(seat.x-30,seat.y-2,L.NAME[g],14,h.INK if over else h.WHITE,true,60)
				h.label(seat.x-30,seat.y+14,"Prime",13,h.INK if over else h.GOLD,true,60)
			if not choice and b.held==14 and pressure_site==route[bank]:
				var pointer: Vector2 = game.north.pointer
				if L.can_prime(s,b.hit(game,pointer)-27):
					var seat: Vector2 = b.point(game,b.hit(game,pointer))
					pointer = seat.move_toward(source,46)
				h.draw_line(source,pointer,h.GOLD,3.,true)
				h.draw_circle(pointer,16,h.INK)
				h.cog(pointer,13,h.GOLD)
	return [title,help]
