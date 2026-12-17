extends RefCounted
const D = preload("res://delta.gd")

# Check every possible choice at a fork, not just the played route.
func clearance(b):
	var pairs := 0
	for i in 37:
		for j in D.SIZE:
			if not D.adjacent(i,j): continue
			for k in 3:
				var x: Vector3 = b.pivot(i,j,k)
				for a in 37:
					if a==i or a==j: continue
					assert(x.distance_to(b.site(a))>3.6)
					if not D.adjacent(i,a): continue
					for q in 3:
						var y: Vector3 = b.pivot(i,a,q)
						var sum: int = D.TEETH[k]+D.TEETH[q]
						assert(x.distance_to(y)>.05*maxi(sum,128-sum)+.20,str([i,j,a,k,q]))
						pairs += 1
	print("Saltglass fork envelopes ",pairs)

func mesh(a,b,driver: int,driven: int):
	var d: Vector3 = b.global_position-a.global_position
	assert(absf(d.length()-.05*(driver+driven))<.00008 and absf(d.y)<.00002,str(d))
	var beta := atan2(d.x,d.z)
	var phase: float = (beta-a.global_rotation.y)*driver+(beta+PI-b.global_rotation.y)*driven
	assert(absf(angle_difference(phase,PI))<.001,str([phase,driver,driven]))

func check(t):
	var b = t.map.coast
	var prev = t.map.organ.banks[3]
	for wheel in b.line:
		mesh(prev,wheel,32,32)
		prev = wheel
	var s = t.game.state
	var d: Dictionary = s.fleet.delta
	for k in 2:
		var flowing: bool = D.active(s) and k<d.queue.front().help.size()
		assert(b.markers[k].visible==flowing)
		if flowing:
			var job: Dictionary = d.queue.front()
			var pipe = b.edges[job.site].pipes[k]
			var local: Vector3 = pipe.transform.affine_inverse()*b.markers[k].transform.origin
			assert(absf(local.x)<.0001 and absf(local.y)<.0001 and absf(local.z)<.921)
	for i in D.SIZE:
		var expected := 1. if d.links.has(i) else 0.
		if d.queue and i==d.queue.front().site: expected = smoothstep(0.,1.,D.progress(s))
		assert(is_equal_approx(b.drained[i],expected))
		assert(b.sites[i].visible!=b.edges.has(i))
	for i in b.edges:
		var job: Dictionary = d.links.get(i,{})
		if not job: job = d.queue.front()
		var e: Dictionary = b.edges[i]
		assert(e.pipes.size()==job.help.size())
		for k in e.pipes.size():
			var slide: Vector3 = e.pipes[k].transform.affine_inverse()*e.gates[k].position
			var expected := .31 if job.get("outlet",-1)==job.help[k] else 0.
			assert(slide.distance_to(Vector3(expected,0,-1.16))<.00001)
			var inlet: Vector3 = b.site(job.help[k])
			assert(e.pipes[k].position.is_equal_approx((inlet+b.site(i))*.5))
		var parent = prev if job.parent==D.GATE else b.edges[job.parent].drive
		mesh(parent,e.lower,32,e.teeth)
		mesh(e.upper,e.output,64-e.teeth,32)
		assert(e.hub.rotation.y==e.output.global_rotation.y or absf(angle_difference(e.hub.rotation.y,e.output.global_rotation.y))<.00001)

func motion(t,step := .22):
	var s = t.game.state
	var b = t.map.coast
	var start: float = s.Honey.travel(s)
	var old := {}
	for i in b.edges: old[i] = b.edges[i].hub.rotation.y
	t.wait_for_drive(step)
	var delta: float = s.Honey.travel(s)-start
	for i in old:
		var expected: float = delta*D.ratio(D.rank_at(s,i))
		var actual: float = b.edges[i].hub.rotation.y-old[i]
		assert(absf(angle_difference(expected,actual))<.00005,str([i,expected,actual]))
	check(t)

func continuity(s):
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	var start := D.progress(s)
	a.couplings[4] = 0
	a.advance_offline(180.)
	assert(absf(start-D.progress(a))<.000001)
	a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a = s.get_script().new()
		a.restore(0.)
		for field in ["links","order","queue","levels","loans"]: assert(a.fleet.delta[field]==s.fleet.delta[field])
		assert(absf(a.fleet.delta.drag-s.fleet.delta.drag)<1e-10 and absf(start-D.progress(a))<.000001)
	var stop: int = D.count(s)+s.fleet.delta.queue.size()
	a.advance_offline(620.)
	for j in 1240: b.advance(.5)
	assert(not D.active(a) and D.count(a)==stop)
	assert(a.fleet.delta.order==b.fleet.delta.order and a.fleet.delta.links==b.fleet.delta.links)
	assert(absf(a.Honey.travel(a)-b.Honey.travel(b))<.00001)
	assert(is_equal_approx(a.brass,b.brass))
	a.rewind()
	assert(not D.open(a) and not D.count(a))

func play(t):
	var g = t.game
	var s = g.state
	var b = t.map.coast
	var start: float = t.elapsed
	var fast: bool = t.decision==1.
	if fast: t.key(KEY_D)
	else:
		t.key(KEY_U)
		t.settle()
		t.visit(b.LINK.get_center())
	t.settle()
	assert(b.inside and D.open(s))
	var d: Dictionary = s.fleet.delta
	clearance(b)
	for i in 37: assert(Rect2(24,106,730,575).has_point(b.point(g,i)),str([i,b.point(g,i)]))
	t.key(KEY_F1)
	await t.capture("delta-help")
	t.key(KEY_ESCAPE)
	await t.capture("delta")
	assert(not D.lend(s,1,0))
	var poor = s.simulation_copy()
	poor.brass = 0
	assert(not D.submit(poor,D.GATE,0,1) and not D.active(poor))
	assert(not D.submit(s,D.GATE,1,1))
	var aids := 0
	var drains := 0
	var placed := 0
	var last := 0
	var sampled := false
	var protected := false
	for tick in 10000:
		var n := D.count(s)
		if last!=n:
			print("Station ",n," | ",snappedf(t.elapsed-start,.1)," | ",d.levels)
			last = n
			motion(t)
			if fast and n in [9,17,21]:
				var home: int = 0 if n==17 else 1
				var src: Vector2 = b.card(home).get_center()
				var dst: Vector2 = b.card(1-home).get_center()
				var progress := D.progress(s)
				t.click(src,true,false)
				t.move_to(dst)
				if n==9: await t.capture("guild")
				t.click(dst,false,false)
				assert(d.loans.size()==(0 if n==17 else 1))
				assert(progress==D.progress(s))
			if n in [10,23,36]:
				await t.capture("delta%d"%n)
				t.key(KEY_V)
				t.settle()
				await t.capture("coast%d"%n)
				t.key(KEY_V)
				t.settle()
		if n==D.SIZE: break
		if fast and D.active(s) and D.progress(s)>.16:
			for a in [D.GATE]+d.order:
				if not D.can_help(s,a): continue
				var load := D.load_at(s)
				t.pull(b.point(g,a),b.point(g,d.queue[0].site))
				assert(load>D.load_at(s) and not D.divert(s,a))
				aids += 1
				if n==10 and d.queue.front().help.size()==1:
					t.wait_for_drive(0.)
					await t.capture("watercourse")
				t.wait_for_drive(1.)
				break
		if fast and D.draining(s):
			var job: Dictionary = d.queue.front()
			var load := D.load_at(s)
			var u := D.progress(s)
			assert(not D.drain(s,job.site,-1))
			if n==10: await t.capture("drain")
			t.pull(b.point(g,job.site),b.point(g,job.help[0]))
			assert(job.outlet==job.help[0] and not D.drain(s,job.site,job.help[0]))
			assert(D.load_at(s)<load and D.progress(s)==u)
			drains += 1
			if n==10:
				continuity(s)
				t.wait_for_drive(0.)
				await t.capture("drained")
		var i: int = n+d.queue.size()
		if i==5 or i==6: i = 11-i
		if i<D.SIZE and d.queue.size()<(D.capacity(s) if fast else 1) and s.brass>=D.price(i):
			var parent := -1
			var pair := 1
			var best := INF
			for a in range(37):
				if not D.possible(s,a,i): continue
				for k in 3:
					var rank := D.rank_at(s,a)+k-1
					if rank not in range(3): continue
					var score := absf(float(rank-(2-D.SOIL[i] if fast else 1)))
					if score<best:
						parent = a
						pair = k
						best = score
			assert(parent>=0,str([i,d.order]))
			t.wait_for_drive(t.decision)
			var p: Vector2 = b.point(g,parent)
			var dest: Vector2 = b.point(g,i)
			t.pull(p,dest)
			assert(b.target==i and b.source==parent,str([i,parent,b.source,b.target,p,dest]))
			var card: Vector2 = b.card(pair).get_center()
			var funds: float = s.brass
			t.click(card,true,false)
			t.move_to(dest)
			if i in [0,12,27]: await t.capture("delta-offer%d"%i)
			t.click(dest,false,false)
			assert(d.queue and d.queue.back().site==i and absf(funds-s.brass-D.price(i))<.001)
			assert(not D.submit(s,parent,i,pair))
			if i==1 and fast:
				t.pull(b.UNDO.get_center(),b.UNDO.get_center())
				assert(d.queue.size()==1 and absf(funds-s.brass)<.001)
				t.pull(p,dest)
				t.pull(card,dest)
				assert(d.queue.size()==2)
			if fast and n==9 and d.queue.size()==D.capacity(s):
				var copy = s.simulation_copy()
				assert(D.lend(copy,0,1))
				assert(not D.lend(copy,2,0) and not copy.fleet.delta.loans)
				assert(D.refund(copy) and D.lend(copy,2,0))
				protected = true
			placed += 1
			if i==14:
				continuity(s)
				sampled = true
			t.wait_for_drive(.7)
			continue
		t.wait_for_drive(1.)
		if tick%41==0: motion(t)
	assert(protected==fast)
	assert(placed==36 and D.count(s)==36 and sampled and (aids>0)==fast)
	assert(not D.active(s) and not D.refund(s))
	for batch in b.batches:
		assert(batch.visible and batch.multimesh.visible_instance_count==batch.parts.size())
		# The headless dummy renderer returns identity for every MultiMesh transform.
		if DisplayServer.get_name()=="headless": continue
		for k in batch.live.size():
			assert(batch.multimesh.get_instance_transform(k).is_equal_approx(batch.live[k].global_transform))
	if OS.get_environment("DELTA_FILM"): await film(t,OS.get_environment("DELTA_FILM"))
	t.key(KEY_ESCAPE)
	t.settle()
	print("Drained ",drains," | Delta seconds ",t.elapsed-start)
	assert(drains==(36 if fast else 0))
	if t.crown>0: assert(absf(t.elapsed-start-(1603.04 if fast else 2240.70))<12.)
	print("PASS: Saltglass | %.2f seconds | %.2f cumulative | %d diversions"%[t.elapsed-start,t.crown+t.elapsed,aids])

func film(t,folder: String):
	var game = t.game
	var b = t.map.coast
	DirAccess.make_dir_recursive_absolute(folder)
	var old := Vector3(game.yaw,game.pitch,game.zoom)
	var focus: Vector3 = game.focus
	var state = game.state
	var elapsed: float = t.elapsed
	game.state = state.simulation_copy()
	game.hud.hide()
	for i in 240:
		if i==40: t.key(KEY_1)
		if i==114: t.key(KEY_2)
		motion(t,1./30.)
		var u := smoothstep(0.,239.,i)
		game.yaw = lerpf(-.63,.18,u)
		game.pitch = lerpf(.49,1.04,u)
		game.zoom = lerpf(14.1,52.,u)
		game.focus = b.root.global_position+Vector3(lerpf(-6.2,0.,u),lerpf(1.68,.66,u),lerpf(-13.,-20.,u))
		game.update_camera()
		await RenderingServer.frame_post_draw
		var image: Image = t.root.get_texture().get_image()
		assert(image.save_jpg(folder.path_join("%03d.jpg"%i),.958)==OK)
		if i%40==0: print("Frame ",i," | calls ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," | rpm ",game.state.speed*game.state.ratio(game.state.drive)*game.state.gearing(game.state.couplings[4])*game.state.Honey.ratio(game.state.Honey.gear(game.state))*60/TAU)
	game.state = state
	t.elapsed = elapsed
	game.focus = focus
	game.yaw = old.x
	game.pitch = old.y
	game.zoom = old.z
	game.hud.show()
	game.update_camera()
