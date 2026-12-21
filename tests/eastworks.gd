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
	idle.advance_offline(200.)
	assert(E.progress(s)==E.progress(idle))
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
	var halfway := "--catch-weights" in OS.get_cmdline_user_args() and not bonus
	for n in E.SIZE:
		assert(n==E.count(s))
		var goals := E.targets(n)
		if n%2: goals.reverse(); goals.push_back(goals.pop_front())
		goals.insert(2,E.cache(n))
		for goal in goals:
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
			if halfway and E.recoverable(s) and E.progress(s)>=.5:
				assert(E.recoverable(s)==7)
				if n==0: await t.capture("east-catch")
				t.pull(e.lift_center(g,n,E.EXIT),e.at(g,E.cache(n)))
				assert(E.caught(s,n))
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
		if n%4==3: print("Streets ",n+1," | ",t.elapsed-start," | ",e.wheels.size()," gears")
	assert(not E.fit(s,15) and not E.undo(s))
	check(v)
	t.key(KEY_V)
	t.settle()
	assert(e.bays.all(func(b): return b.truss and not b.deck and not b.bed and b.truss.get_child_count()==1))
	assert(E.reward(s)==(1680 if bonus else 1360 if halfway else 1080))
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
