extends RefCounted
const E = preload("res://eastworks.gd")

func route(s,n: int,goal: int) -> Array:
	var queue := E.path(s).duplicate()
	var prev := {}
	for i in queue: prev[i] = -1
	while queue:
		var i: int = queue.pop_front()
		if i==goal:
			var chain := [i]
			while prev[i]>=0:
				i = prev[i]
				chain.push_front(i)
			return chain
		for d in E.DIR:
			var j: int = i+d
			if j in prev or j not in range(35) or not E.adjacent(i,j) or E.blocked(n,j): continue
			if j==E.EXIT and j!=goal: continue
			queue.append(j)
			prev[j] = i
	return []

func check(v):
	var sites := {Vector2i.ZERO:v.feed.back()}
	for item in v.east.wheels:
		var node = item[0]
		var key := Vector2i(roundi(node.position.x/3.4),roundi(node.position.z/3.4))
		assert(not sites.has(key))
		sites[key] = node
	var todo := [Vector2i.ZERO]
	var seen := {Vector2i.ZERO:true}
	while todo:
		var p: Vector2i = todo.pop_front()
		for dir in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var q: Vector2i = p+dir
			if q not in sites: continue
			var delta: Vector3 = sites[q].position-sites[p].position
			assert(absf(delta.length()-3.4)<.00003)
			var a := atan2(delta.x,delta.z)
			assert(absf(angle_difference(34*(2.*a+PI-sites[p].rotation.y-sites[q].rotation.y),PI))<.0003)
			if q in seen: continue
			seen[q] = true
			todo.append(q)
	assert(seen.size()==sites.size())

func continuity(s):
	var idle = s.simulation_copy()
	idle.couplings[4] = 0
	idle.advance_offline(210.)
	assert(idle.fleet.east==s.fleet.east and E.progress(idle)==E.progress(s))
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a.restore(0.)
		# ConfigFile writes the unwrapped start angle as decimal text.
		# Check drift in radians and in the actual lift before comparing
		# the discrete state. Keep the restored angle for offline replay.
		var loaded: Dictionary = a.fleet.east.duplicate()
		var drift := absf(loaded.start-s.fleet.east.start)
		print("Eastworks save | start drift %.12f rad | progress drift %.12f"%[drift,absf(E.progress(a)-E.progress(s))])
		assert(drift<1e-8 and E.active(a) and E.active(s))
		assert(absf(E.progress(a)-E.progress(s))<1e-9)
		assert(absf(E.limit(a)-E.limit(s))<1e-8)
		loaded.start = s.fleet.east.start
		assert(loaded==s.fleet.east)
	a.advance_offline(210.)
	for i in 420: b.advance(.5)
	assert(not E.active(a) and a.fleet.east==b.fleet.east and is_equal_approx(a.brass,b.brass))
	assert(a.Falls.draft(a)==b.Falls.draft(b))

func play(t):
	var g = t.game
	var s = g.state
	var v = t.map.sunline
	var e = v.east
	var start: float = t.elapsed
	var film := OS.get_environment("EASTWORKS_FRAMES")
	var frames := 0
	if film: DirAccess.make_dir_recursive_absolute(film)
	t.key(KEY_G)
	t.settle()
	assert(v.inside and v.close==-3 and E.open(s))
	await t.capture("east-open")
	var cash: float = s.brass
	t.pull(e.at(g,14),e.at(g,15))
	assert(E.path(s)==[14,15])
	var back: Vector2 = e.UNDO.get_center()
	t.pull(back,back)
	assert(E.path(s)==[14] and s.brass==cash)
	var bonus: bool = t.decision>1. and not t.fieldwork
	var hoists := "--hoists" in OS.get_cmdline_user_args()
	var planning := hoists and "--plan-streets" in OS.get_cmdline_user_args()
	var plans := 0
	var halfway := (hoists or "--catch-weights" in OS.get_cmdline_user_args()) and not bonus
	var links := 0
	var branches := 0
	var saved := 0
	for n in E.SIZE:
		assert(n==E.count(s))
		var goals := E.targets(n)
		var swap := E.floors(n,0)<E.floors(n,1) if hoists and n>=8 else n%2!=0
		if swap: goals.reverse(); goals.push_back(goals.pop_front())
		goals.insert(2,E.cache(n))
		for goal in goals:
			if hoists:
				if goal in E.path(s): continue
				var branch := E.branch(s,goal)
				assert(branch.size()>1)
				if goal==E.EXIT:
					for tick in 240:
						var ready: bool = E.bridge_ready(s) if planning else s.fleet.east.queue.size()<2
						if ready: break
						t.wait_for_drive(.5)
				t.wait_for_drive(t.decision)
				if planning and goal==E.EXIT and n==8: await t.capture("supports")
				t.pull(e.at(g,goal),e.at(g,branch[0]))
				if planning and goal==E.EXIT and n>=8:
					assert(E.paired(s) and s.fleet.east.queue.size()==3)
					if n==8:
						t.wait_for_drive(.1)
						await t.capture("early-bridge")
						continuity(s)
						var sim = s.simulation_copy()
						var w: Dictionary = sim.fleet.east
						var prior := E.second_height(sim)
						assert(E.toggle(sim))
						sim.advance(.5)
						assert(E.second_height(sim)==prior)
						assert(E.toggle(sim))
						w.start = w.clutch-w.credit
						for tick in 600:
							if w.queue[0]==E.EXIT: break
							sim.advance(.1)
						assert(w.queue==[E.EXIT] and E.progress(sim)<.02)
					for tick in 240:
						if E.can_balance(s): break
						t.wait_for_drive(.5)
					assert(E.can_balance(s))
				assert(goal in E.path(s),str([n,goal,branch,v.note]))
				branches += 1
				if n>=8 and goal==goals[1]:
					var point: Vector2 = e.at(g,goal)
					t.wait_for_drive(t.decision)
					t.pull(point,point)
					assert(E.paired(s))
					links += 1
				continue
			var line := route(s,n,goal)
			assert(line,str([n,goal]))
			for k in range(1,line.size()):
				t.wait_for_drive(t.decision)
				var i: int = line[k]
				for step in 160:
					if E.allowed(s,i): break
					t.wait_for_drive(.5)
				assert(E.allowed(s,i),str([n,i,E.path(s)]))
				t.pull(e.at(g,line[k-1]),e.at(g,i))
				assert(i in E.path(s),str([n,i,E.path(s),v.note]))
			if n==0 and goal==E.EXIT: continuity(s)
		if n==1:
			t.map.sunline.sync(t.map,s)
			await t.capture("east-weight")
		if not bonus and E.can_balance(s):
			for step in 160:
				if s.fleet.east.queue[0]==E.EXIT or (halfway and E.progress(s)>=.75): break
				t.wait_for_drive(.5)
			if halfway and n==0: await t.capture("east-queue")
			var before := E.load_at(s)
			var factor := .25 if s.fleet.east.queue[0]==E.EXIT else 1.
			t.pull(e.at(g,E.cache(n)),e.at(g,E.EXIT))
			assert(E.balanced(s) and is_equal_approx(before*factor,E.load_at(s)))
		if hoists:
			if n<E.BRAKE_AT:
				assert(not E.toggle_brake(s))
				saved += 7
			else:
				var dial: Vector2 = e.at(g,E.cache(n))
				if n==E.BRAKE_AT:
					await t.capture("brake-ready")
					t.pull(dial,Vector2(30,360))
					assert(not E.armed(s))
					t.pull(dial,dial)
					assert(E.armed(s))
					t.pull(dial,dial)
					assert(not E.armed(s) and not E.stop_trade(s))
					t.pull(dial,dial)
					await t.capture("brake-set")
					continuity(s)
				var keep := 8 if saved%15==0 else 15-saved%15
				assert(E.armed(s) and E.stop_trade(s)==keep)
				saved += keep
		var angle: float = v.feed.back().rotation.y
		var travel: float = s.Honey.travel(s)
		t.wait_for_drive(.2)
		var change: float = angle_difference(angle,v.feed.back().rotation.y)
		assert(absf(absf(change)-(s.Honey.travel(s)-travel)*s.Rime.ratio(s))<.0003,str([n,change,(s.Honey.travel(s)-travel)*s.Rime.ratio(s)]))
		check(v)
		if n in [1,17]: await t.capture("east-%d"%n)
		if n==3:
			t.key(KEY_F1)
			await t.capture("east-controls")
			t.key(KEY_F1)
		var pivot: Vector3 = e.tile(n,E.EXIT)-Vector3.UP*1.96
		for step in 2400:
			if E.count(s)>n: break
			if hoists and n>=E.BRAKE_AT and E.recoverable(s):
				if n==E.BRAKE_AT and E.progress(s)>.2 and not t.has_meta("checked_brake"):
					t.set_meta("checked_brake",true)
					await t.capture("brake-running")
					continuity(s)
					var manual = s.simulation_copy()
					assert(E.catch_weight(manual) and not E.stop_trade(manual))
					assert(E.armed(manual) and not E.catch_weight(manual))
			elif halfway and E.recoverable(s) and E.progress(s)>=.5:
				assert(E.recoverable(s)==7)
				if n==0: await t.capture("east-catch")
				t.pull(e.lift_center(g,n,E.EXIT),e.at(g,E.cache(n)))
				assert(E.caught(s,n))
			if hoists and n==E.BRAKE_AT and E.caught(s,n) and not t.has_meta("caught_brake"):
				t.set_meta("caught_brake",true)
				assert(E.banked(s)==112 and not E.can_arm(s) and not E.stop_trade(s))
				assert(is_equal_approx(E.load_at(s),E.full_load(s,E.path(s).size())))
				await t.capture("brake-caught")
			if planning and n==E.SIZE-1 and E.planning(s) and not E.west_ready(s):
				var hub: Vector2 = e.pin(E.SOURCE)
				var funds: float = s.brass
				var old := E.load_at(s)
				assert(not E.book(s,E.SOURCE) and not E.stage_west(s,0) and not E.stage_west(s,2))
				await t.capture("first-pump")
				t.pull(e.pump_row(1).get_center(),hub)
				assert(E.west_ready(s) and not E.stage_west(s,1) and E.load_at(s)==old)
				assert(s.brass==funds and not s.Falls.open(s) and s.Falls.draft(s)==[-1,-1])
				var clear = s.simulation_copy()
				assert(E.undo(clear) and not E.west_ready(clear) and clear.brass==funds)
				await t.capture("west-ready")
				continuity(s)
			elif planning and n<E.SIZE-1 and E.planning(s) and E.planned(s)<0:
				var j := int(E.floors(n+1,0)<E.floors(n+1,1))
				var tower: int = E.targets(n+1)[j]
				var quote := E.blueprint(s,tower)
				var fee := (quote.size()-1)*E.COST
				var pos: Vector2 = e.pin(tower)
				var hub: Vector2 = e.pin(E.SOURCE)
				var balance: float = s.brass
				var old := E.load_at(s)
				if n==16 and OS.get_environment("NORTH_SHOTS"):
					await t.capture("next-street")
					t.pull(pos,Vector2(30,380))
					assert(E.planned(s)<0 and s.brass==balance)
					t.pull(pos,hub)
					assert(E.planned(s)==tower and is_equal_approx(s.brass,balance-fee))
					t.pull(back,back)
					assert(E.planned(s)<0 and is_equal_approx(s.brass,balance))
				t.click(pos,true,false)
				t.move_to(hub)
				if n==16: await t.capture("trace-next")
				t.click(hub,false,false)
				assert(E.planned(s)==tower and is_equal_approx(s.brass,balance-fee),str([n,E.planned(s),tower]))
				assert(E.load_at(s)==old and not E.book(s,tower))
				plans += 1
				branches += 1
				if n==16:
					await t.capture("booked")
					continuity(s)
			var bed: Node3D = e.bays[n].bed
			var inlet: Vector3 = e.tile(n,E.SOURCE)
			assert((bed.transform*inlet).distance_to(inlet)<.0001)
			if s.fleet.east.queue[0]!=E.EXIT: assert(not bed.visible)
			elif E.progress(s)>.49: assert(bed.transform.is_equal_approx(Transform3D.IDENTITY))
			var deck: Node3D = e.bays[n].deck
			assert((deck.transform*pivot).distance_to(pivot)<.0001)
			var record: bool = not film.is_empty() and n==0 and s.fleet.east.queue[0]==E.EXIT and E.progress(s)>.55
			t.wait_for_drive(1./24. if record else .5)
			if record:
				await RenderingServer.frame_post_draw
				var image: Image = t.root.get_texture().get_image()
				assert(image.save_jpg(film.path_join("%04d.jpg"%frames),.96)==OK)
				frames += 1
		t.settle()
		assert(E.count(s)==n+1)
		if planning and n>=16 and n<39:
			assert(E.planned(s)==-1 and E.active(s))
			assert(E.progress(s)<.05 and s.fleet.east.queue.size()==1)
		if hoists:
			assert(E.banked(s)==saved and E.caught(s,n))
			if n>=E.BRAKE_AT:
				assert(is_equal_approx(s.fleet.east.catches[n],1.-(8. if n==16 or n%2==1 else 7.)/15.))
		if hoists and n==E.BRAKE_AT: await t.capture("brake-paid")
		if n%4==3: print("Streets ",n+1," | ",t.elapsed-start," | ",e.wheels.size()," gears")
	assert(not E.fit(s,15) and not E.undo(s))
	check(v)
	t.key(KEY_V)
	t.settle()
	assert(e.bays.all(func(b): return b.truss and not b.deck and not b.bed and b.truss.get_child_count()==1))
	if hoists:
		assert(t.has_meta("checked_brake") and t.has_meta("caught_brake") and links==32 and saved==293)
		if planning:
			assert(plans==23 and not E.west_ready(s))
			assert(s.Falls.draft(s)==[1,-1] and not s.Falls.active(s))
		print("Eastworks hoists ",links," | branches ",branches," | bonus ",saved)
	assert(E.reward(s)==(1373 if hoists else 1680 if bonus else 1360 if halfway else 1080))
	assert(e.grouped==e.wheels.size())
	var slots := [0,0]
	for item in e.wheels:
		if DisplayServer.get_name()=="headless": break
		var k: int = item[1]
		var tr: Transform3D = e.distant[k].multimesh.get_instance_transform(slots[k])
		assert(tr.origin.distance_to(item[0].position)<.0001)
		var a: float = v.feed.back().rotation.y
		if k: a = g.island.mesh_phase(PI,a,34,34)
		assert(absf(angle_difference(tr.basis.get_euler().y,a))<.0001)
		slots[k] += 1
	await t.capture("east-survey")
	if t.output:
		print("Eastworks survey | ",e.wheels.size()," gears | ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," draws | ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," primitives")
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Eastworks | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.crown+t.elapsed])
