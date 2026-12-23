extends RefCounted
const H = preload("res://heliograph.gd")
const SOLUTION := [0, 1, 5, 11, 9, 21, 10, 6, 75, 18, 218, 103, 77, 235, 206, 58, 188, 709, 669, 765, 666, 638, 78, 766]

# A light path can cross itself and use a mirror twice. Check every
# possible layout, including ones reached by turning the "wrong" mirror.
func optics():
	var cases := 0
	for n in H.TOTAL:
		var p: Array = H.PLATES[n]
		var solved := 0
		for mask in 1<<p[2].size():
			cases += 1
			var ray := H.trace(n,mask)
			var prev := Vector2i(-1,p[0])
			var expected := Vector2i.RIGHT
			var stars: Array = p[3].duplicate()
			for id in ray.path:
				var q := Vector2i(id%5,id/5)
				assert(q==prev+expected)
				var j: int = p[2].find(id)
				if j>=0:
					var normal := Vector2i(1,-1 if mask&(1<<j) else 1)
					var dot := normal.x*expected.x+normal.y*expected.y
					expected -= dot*normal
				stars.erase(id)
				prev = q
			assert(ray.exit==prev+expected)
			assert(ray.solved==(ray.exit==Vector2i(5,p[1]) and not stars))
			if ray.solved:
				solved += 1
				var chain := [H.ENTRY]
				var layout: int = p[4]
				for id in ray.path:
					if id not in p[2]: continue
					layout = H.stops(n,chain,layout)[id]
					chain.append(id)
				layout = H.stops(n,chain,layout)[H.EYE]
				assert(H.trace(n,layout).solved)
		assert(solved>0)
	print("Heliograph ray layouts ",cases)

var captured_fork := false

var retries := 0
var longest := 0
var recovery_us := 0
var thinking := 0.
var handoffs := 0

# Try a wrong branch before following the reference solution. Walk all
# the way to a dead end, then return directly to the last viable fork.
func detour(t,b,n: int,next: int):
	if b.stops.size()!=2: return
	var g = t.game
	var chosen: Array = b.chain.duplicate()
	var before: Array = b.layouts.duplicate()
	var old: Dictionary = g.state.fleet.helio.duplicate(true)
	for id in b.stops.keys():
		if id==next or H.can_complete(n,chosen+[id],b.stops[id]): continue
		var wrong: int = id
		var hops := 0
		while true:
			hops += 1
			var started := Time.get_ticks_usec()
			t.move_to(b.target(g,wrong))
			recovery_us = maxi(recovery_us,Time.get_ticks_usec()-started)
			assert(b.chain.back()==wrong and not b.trace.solved)
			if b.looped:
				pause_at_fork(t,hops,n)
				assert(b.chain==chosen and b.layouts==before and b.stops.has(next))
				await t.capture("loop%d"%n)
				retries += 1
				return
			if not b.stops: break
			wrong = b.stops.keys()[0]
		assert(b.rewind_to==chosen.size()-1 and g.state.fleet.helio==old)
		var lost: int = b.chain.size()-chosen.size()
		if lost>longest:
			longest = lost
			await t.capture("retry%d"%lost)
		pause_at_fork(t,hops,n)
		var end: Vector2 = b.target(g,chosen.back())
		var start: Vector2 = b.target(g,b.chain.back())
		var steps := ceili(start.distance_to(end)/6.)
		for step in steps: t.move_to(start.lerp(end,(step+1.)/steps))
		assert(b.chain==chosen and b.layouts==before and b.stops.has(next),str([n,chosen,b.chain]))
		assert(g.state.fleet.helio.mask==old.mask)
		retries += 1
		break

func pause_at_fork(t,hops: int,n: int):
	var s = t.game.state
	var printed := H.count(s)
	var mask: int = s.fleet.helio.mask
	# Simulate one long pause over a crossing as the press changes sheets.
	var cost := (25. if n==13 and not handoffs else 4.)+.25*hops
	t.wait_for_drive(cost)
	thinking += cost
	handoffs += H.count(s)-printed
	assert(H.draft(s)==n and s.fleet.helio.mask==mask and t.map.sunpress.held==H.ENTRY)

func stroke(t,b,n,keep: bool,carry := false):
	var g = t.game
	var f: Dictionary = g.state.fleet.helio
	var old: int = f.mask
	var brass: float = g.state.brass
	var jobs: Array = f.jobs.duplicate()
	var lamp: Vector2 = b.emitter(g)
	for cancel in [true,false]:
		t.click(lamp,true,false)
		assert(b.held==H.ENTRY and not b.trace.lit and not b.trace.solved)
		var last := lamp
		for id in H.trace(n,SOLUTION[n]).path:
			if id not in H.PLATES[n][2]: continue
			var p: Vector2 = b.point(g,id)
			if carry and not cancel: await detour(t,b,n,id)
			var before: int = b.shown
			t.move_to(p)
			assert(b.chain.back()==id and not b.trace.solved)
			assert(b.segments==b.chain.size()-1)
			for j in b.rays.size(): assert(b.rays[j].visible==(j<b.segments))
			if not cancel and not captured_fork and b.stops.size()==2:
				captured_fork = true
				await t.capture("fork")
			t.move_to(last)
			assert(b.shown==before)
			t.move_to(p)
			last = p
			if not cancel and n==0 and b.chain.size()==2: await t.capture("drawing")
		if carry and not cancel: await detour(t,b,n,H.EYE)
		t.move_to(b.eye(g))
		assert(b.trace.solved and f.mask==old)
		if not cancel and n==23: await t.capture("traced")
		if carry and not cancel: return
		t.click(Vector2(60,180) if cancel else b.eye(g),false,false)
		assert(b.trace.solved!=cancel and g.state.brass==brass and jobs==f.jobs)
		if cancel: assert(f.mask==old and b.shown==old)
		else: assert(H.trace(n,f.mask).solved)
	if keep: return
	# Keep the timed tap and hint route comparable.
	f.mask = old
	b.sync(t.map,g.state)

func align(t,b,n):
	var g = t.game
	var fast: bool = t.decision==1.
	var flips := 0
	for step in 14:
		if b.trace.solved: break
		var i := -1
		if fast:
			var diff: int = b.mask^SOLUTION[n]
			for k in H.PLATES[n][2].size():
				if diff&(1<<k):
					i = H.PLATES[n][2][k]
					break
		else:
			t.pull(b.HINT.get_center(),b.HINT.get_center())
			i = b.hint
		assert(i>=0,str([n,b.mask,b.trace]))
		t.wait_for_drive(t.decision)
		var p: Vector2 = b.point(g,i)
		assert(b.hit(g,p)==i)
		var before: int = b.mask
		t.pull(p,p)
		t.wait_for_drive(.12)
		assert(before!=b.mask)
		flips += 1
	assert(b.trace.solved and flips>0)
	return flips

func motion(t,dt := .2):
	var s = t.game.state
	var b = t.map.sunpress
	var angle: float = b.gears.back().rotation.y
	var initial: float = s.Honey.travel(s)
	t.wait_for_drive(dt)
	var delta: float = (s.Honey.travel(s)-initial)*H.ratio(s)
	var gauge = preload("res://tests/delta.gd").new()
	var prev = t.map.fjord.lines[2].back()
	for j in 5:
		gauge.mesh(prev,b.gears[j],48 if j==0 else 32,112 if j==4 else 32)
		prev = b.gears[j]
	assert(absf(angle_difference(angle-delta,prev.rotation.y))<.00008)

func check_inlet(t):
	var b = t.map.ridge
	var s = t.game.state
	var gauge = preload("res://tests/delta.gd").new()
	var prev = t.map.sunpress.gears.back()
	assert(b.moving_bed.visible!=b.fixed_bed.visible)
	assert(b.fixed_bed.get_child_count()==1)
	for j in 5:
		if b.line[j].visible:
			assert(prev.visible and b.posts[j].scale.y==1.)
			gauge.mesh(prev,b.line[j],112 if j==0 else 32,32)
		prev = b.line[j]
	if H.active(s):
		assert(not b.deployed and not s.Rime.open(s) and b.sun.rotation.y==0.)
	else:
		assert(b.deployed and b.fixed_bed.visible and b.works.scale.y==1.)
		assert(b.line.all(func(w): return w.visible and w.get_child(0).scale.y==1.))

func check_save(s):
	var a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a = s.get_script().new()
		a.restore(0.)
		assert(s.fleet.helio==a.fleet.helio)
	var b = s.simulation_copy()
	var u := H.progress(a)
	a.couplings[4] = 0
	a.advance_offline(300.)
	assert(is_equal_approx(H.progress(a),u))
	a = s.simulation_copy()
	a.advance_offline(400.)
	for i in 400: b.advance(1.)
	assert(a.fleet.helio==b.fleet.helio and not H.active(a))
	assert(absf(a.Honey.travel(a)-b.Honey.travel(b))<.0001 and is_equal_approx(a.brass,b.brass))
	a.rewind()
	assert(not H.open(a) and not H.count(a))

func prices(t,b,s):
	var f: Dictionary = s.fleet.helio
	var before := f.duplicate(true)
	var funds: float = s.brass
	b.finish_request()
	b.compare(s,0.)
	b.finish_request()
	assert(b.times.size()==2 and f==before and funds==s.brass)
	for k in 2:
		var a = s.simulation_copy()
		var eta: float = b.times[k]
		if b.held==H.ENTRY: assert(H.align(a,b.n,b.mask,b.shown))
		if not H.feed(a,k==1):
			assert(k==1 and funds<H.FOIL and is_inf(eta))
			continue
		assert(is_finite(eta))
		a.advance_offline(eta-.05)
		assert(H.active(a))
		a.advance(.10)
		assert(not H.active(a) and H.count(a)==b.n+1)

var routes := [0,0]

func route_heat(t,b,s):
	var f: Dictionary = s.fleet.helio
	var plate: int = f.printed
	var src: Vector2 = b.splitter(t.game)
	for j in 2:
		var r: Rect2 = b.split_label(t.game,j)
		for i in 25: assert(not r.grow(27).has_point(b.point(t.game,i)))
	t.wait_for_drive(4. if "--consider" in OS.get_cmdline_user_args() else t.decision)
	if not H.can_split(s):
		assert(f.printed>plate and not H.reserved(s))
		return 0
	var choice := H.NOW if H.savings(s,H.NOW)>=H.savings(s,H.NEXT) else H.NEXT
	var dst: Vector2 = b.lens_point(t.game,choice-1)
	assert(not H.split(s,plate+1,choice) and not H.split(s,plate,3))
	assert(src.distance_to(dst)>60 and dst.distance_to(b.lens_point(t.game,2-choice))>60)
	# Exercise cancellation without logging an extra player action.
	assert(b.press(t.game,src))
	b.release(t.game,src)
	assert(H.can_split(s))
	var h: Dictionary = s.fleet.hive
	var stop: float = h.stop
	var u := H.progress(s)
	var turns := H.savings(s,choice)
	var before: float = b.gears.back().rotation.y
	t.click(src,true,false)
	assert(b.held==b.DRAG_LIGHT)
	t.move_to(dst)
	if routes[choice-1]==0: await t.capture("split%d"%choice)
	t.click(dst if plate%2 else b.split_label(t.game,choice-1).get_center(),false,false)
	assert(f.split==choice and b.forks[choice-1].visible)
	assert(is_equal_approx(H.progress(s),u) and b.gears.back().rotation.y==before)
	assert(not H.split(s,plate,choice))
	if choice==H.NOW: assert(is_equal_approx((stop-h.stop)*H.ratio(s)/TAU,turns))
	else: assert(h.stop==stop)
	if routes[choice-1]==0:
		await t.capture("beam%d"%choice)
		check_save(s)
		var trial = s.simulation_copy()
		assert(H.cancel(trial) and H.reserve(trial,f.reserve) and not H.can_split(trial))
	routes[choice-1] += 1
	return choice

func play(t):
	var start: float = t.elapsed
	var g = t.game
	var s = g.state
	var b = t.map.sunpress
	var fast: bool = t.decision==1.
	assert(H.open(s))
	optics()
	if "--press" in OS.get_cmdline_user_args():
		t.key(KEY_L)
		t.settle()
		t.key(KEY_V)
		t.settle()
		assert(t.map.fjord.close)
		await t.capture("press-link")
		t.visit(t.map.RIDGE_LINK.get_center())
	elif fast: t.key(KEY_H)
	else:
		t.key(KEY_L)
		t.settle()
		t.visit(b.LINK.get_center())
	t.settle()
	assert(b.inside)
	t.key(KEY_F1)
	await t.capture("press-help")
	t.key(KEY_ESCAPE)
	await t.capture("sunpress")
	var f: Dictionary = s.fleet.helio
	var flips := 0
	var foils := 0
	var check := "--press" in OS.get_cmdline_user_args()
	var draw := check and "--draw" in OS.get_cmdline_user_args()
	var reserve := check and "--reserve" in OS.get_cmdline_user_args()
	var carry := draw and "--carry" in OS.get_cmdline_user_args()
	var booked := 0
	var early := 0
	var practice := "--practice" in OS.get_cmdline_user_args()
	var hot := 0
	var defaults := 0
	var shown_auto := false
	var split := "--split" in OS.get_cmdline_user_args()
	for n in H.TOTAL:
		assert(b.n==n and not b.trace.solved and not H.submit(s,false))
		assert(H.trace(n,SOLUTION[n]).solved)
		for i in H.PLATES[n][2]:
			assert(Rect2(25,120,721,530).has_point(b.point(g,i)))
		if check:
			var cell: int = H.PLATES[n][2][0]
			var point: Vector2 = b.point(g,cell)
			var old: int = f.mask
			t.click(point,true,false)
			assert(b.shown==(old^1) and f.mask==old and b.trace==H.trace(n,old^1))
			if n==1: await t.capture("mirror-preview")
			t.move_to(Vector2(65,180))
			assert(b.shown==old and b.trace==H.trace(n,old))
			t.click(Vector2(65,180),false,false)
			assert(f.mask==old)
			if draw: t.wait_for_drive(t.decision)
			await stroke(t,b,n,draw,carry)
		if draw:
			t.wait_for_drive(.25*(b.chain.size()-1))
			flips += 1
		else: flips += align(t,b,n)
		if n==0:
			var poor = s.simulation_copy()
			poor.brass = 0.
			if carry:
				assert(not H.expose(poor,n,b.mask,b.shown,true) and poor.fleet.helio==f)
				assert(not H.expose(poor,n,b.mask+1,b.shown,false) and poor.fleet.helio==f)
				assert(H.expose(poor,n,b.mask,b.shown,false))
			else: assert(not H.submit(poor,true) and H.submit(poor,false))
		if f.jobs.size()==2: assert(not H.submit(s,false))
		for tick in 500:
			if reserve or f.jobs.size()<(2 if fast else 1): break
			t.wait_for_drive(1.)
			if tick%17==0: motion(t)
		t.wait_for_drive(t.decision)
		var k := int(fast and n%4!=0 and s.brass>=H.FOIL)
		if check: prices(t,b,s)
		var full: bool = f.jobs.size()==2
		var load := H.load_at(s) if full else 0.
		var dest: Vector2 = b.slot(k).get_center()
		var funds: float = s.brass
		if carry:
			assert(b.held==H.ENTRY and b.trace.solved and f.mask!=b.shown)
			for step in 6: t.move_to(b.eye(g).lerp(dest,(step+1)/6.))
			assert(b.trace.solved and funds==s.brass)
		else:
			t.click(b.eye(g),true,false)
			t.move_to(dest)
		if n in [0,11,23]: await t.capture("route-light%d"%n)
		t.click(dest,false,false)
		assert(absf(funds-s.brass-H.FOIL*k)<.001)
		if full:
			assert(H.reserved(s) and H.draft(s)==n and not H.turn(s,H.PLATES[n][2][0]))
			assert(H.heated(s)==(f.printed>=8))
			if H.heated(s):
				hot += 1
				assert(is_equal_approx(H.load_at(s),load*H.HEAT_LOAD))
			if booked==0 or hot==1:
				check_save(s)
				b.compare(s,0.)
				b.finish_request()
				b.compare(s,0.)
				b.finish_request()
				assert(is_finite(b.times[0]) and b.times[0]==b.times[1])
				await t.capture("reserve%d"%n)
				assert(b.beams[0].visible==H.heated(s))
				t.pull(b.HINT.get_center(),b.HINT.get_center())
				assert(not H.reserved(s) and s.brass==funds and is_equal_approx(H.load_at(s),load))
				assert(not H.cancel(s) and not b.beams[0].visible)
				t.pull(b.eye(g),dest)
				assert(H.reserved(s))
			assert(H.auto_next(s)==(f.printed>=H.PREHEAT_AT))
			if f.printed==H.PREHEAT_AT:
				await t.capture("preheat")
				var release = s.simulation_copy()
				assert(H.cancel(release) and not H.auto_next(release))
				var total: float = s.print_time(false)
				var batch = s.simulation_copy()
				batch.advance_offline(total-.05)
				assert(H.active(batch))
				batch.advance(.1)
				assert(not H.active(batch))
			booked += 1
			var routed := 0
			for tick in 200:
				if not H.reserved(s): break
				if H.auto_next(s) and H.can_split(s) and not shown_auto:
					shown_auto = true
					b.finish_request()
					b.compare(s,0.)
					b.finish_request()
					assert(b.forks[1].visible and not b.forks[0].visible)
					await t.capture("auto-next")
				if split and H.can_split(s): routed = await route_heat(t,b,s)
				if practice and H.can_focus(s):
					assert(f.printed>=4 and f.printed<8)
					if not early: await t.capture("practice")
					var u := H.progress(s)
					var load_before := H.load_at(s)
					t.pull(b.source_point(g,0),b.receiver(g,0))
					assert(H.heated(s) and b.beams[0].visible and is_equal_approx(u,H.progress(s)))
					assert(is_equal_approx(load_before*H.HEAT_LOAD,H.load_at(s)))
					var cancel = s.simulation_copy()
					assert(H.cancel(cancel) and not H.heated(cancel))
					early += 1
				t.wait_for_drive(.5)
			assert(f.jobs.size()==2 and f.jobs.back()==bool(k) and not H.heated(s))
			if f.printed>=9:
				assert(not f.has("split") and not b.forks[0].visible and not b.forks[1].visible)
				var turns: float = (s.fleet.hive.stop-s.fleet.hive.start)*H.ratio(s)/TAU
				var expected := H.cycles(f.printed,f.jobs[0])
				var automatic: bool = f.printed>H.PREHEAT_AT and not routed
				if automatic: defaults += 1
				assert(is_equal_approx(turns,expected*(.8 if automatic or routed==H.NEXT else 1.)))
		assert(H.draft(s)==n+1,str([n,b.held,f,b.trace]))
		foils += k
		motion(t)
		if n==5: check_save(s)
		if n in [9,18]: await t.capture("press%d"%n)
	var recorded := false
	var assist := fast and "--skip-focus" not in OS.get_cmdline_user_args()
	var focused := 0
	for tick in 500:
		if not H.active(s): break
		if f.printed==23: check_inlet(t)
		if assist and H.can_focus(s):
			var i: int = f.printed-22
			var a := b.source_point(g,i) as Vector2
			var dest := b.receiver(g,i) as Vector2
			print("Focus ",i," at ",t.elapsed-start," ",a," → ",dest)
			assert(Rect2(31,116,722,550).has_point(a) and a.distance_to(dest)>64.)
			t.wait_for_drive(t.decision)
			await t.capture("focus%d"%i)
			assert(b.press(g,a) and b.held==27)
			b.release(g,a)
			assert(not H.heated(s) and not H.focus(s,f.printed-1))
			var stalled = s.simulation_copy()
			stalled.couplings[4] = 0
			var at := H.progress(stalled)
			assert(H.focus(stalled,f.printed))
			stalled.advance_offline(120.)
			assert(is_equal_approx(at,H.progress(stalled)))
			var progress := H.progress(s)
			var load := H.load_at(s)
			t.click(a,true,false)
			t.move_to(dest)
			t.click(dest,false,false)
			assert(H.heated(s) and not H.focus(s,f.printed))
			assert(is_equal_approx(H.progress(s),progress) and is_equal_approx(H.load_at(s),load*H.HEAT_LOAD))
			motion(t)
			assert(b.beams[i].visible and not b.beams[1-i].visible)
			assert(b.trim.visible==(i==0) and b.face.visible==(i==1))
			assert(is_equal_approx(H.load_at(s),H.pressure(s)*H.ratio(s)))
			check_save(s)
			await t.capture("heated%d"%i)
			focused += 1
		if f.printed==23 and not recorded and OS.get_environment("HELIO_FILM"):
			await film(t,OS.get_environment("HELIO_FILM"))
			recorded = true
		t.wait_for_drive(1.)
	check_inlet(t)
	assert(focused==(2 if assist else 0) and not f.has("heated"))
	assert(not b.trim.visible and b.beams.all(func(beam):return not beam.visible))
	assert(f.printed==24 and foils==f.quick)
	assert(b.face.visible and not b.sockets.visible and b.face.get_parent()==b.gears.back())
	if t.crown>0: assert(absf(t.elapsed-start-(536.32 if assist else 541.92 if fast else 711.52))<4.)
	if reserve:
		print("Auto preheats ",defaults)
	if carry:
		print("Deliberation | ",thinking," seconds | ",handoffs," handoffs | heat ",routes," | booked ",booked," | focused ",early)
	elif split:
		assert(routes[0]>0 and routes[1]>0 and routes[0]+routes[1]==14)
		assert(t.elapsed-start<430.)
		print("PASS: Eighth lamp ",routes)
	if reserve and not carry:
		assert(booked>=12 and hot>=8)
		if practice:
			assert(early==4)
			if not split:
				assert(defaults==10)
				# The Prism replay turns mirrors individually from a different checkpoint.
				var expected := 453.32 if "prism" in OS.get_cmdline_user_args() else 437.80
				assert(absf(t.elapsed-start-expected)<5.)
			print("PASS: Guided heat ",early)
		elif not split: assert(absf(t.elapsed-start-448.30)<5.)
		print("PASS: Press reservations ",booked," heated ",hot)
	if carry:
		print("Recovery | ",retries," forks | longest ",longest," | max input us ",recovery_us)
		assert(retries==36 and longest==10 and handoffs>0)
		if reserve and split and practice and "--consider" in OS.get_cmdline_user_args():
			assert(early==4 and booked>=18 and defaults>0 and shown_auto)
			assert(routes.min()>0 and t.elapsed-start<485.)
		print("PASS: continuous exposures")
	await t.capture("press24")
	t.key(KEY_V)
	t.settle()
	assert(b.side)
	await t.capture("sun-dial")
	if check:
		t.visit(t.map.RIDGE_LINK.get_center())
		assert(t.map.ridge.inside)
		t.key(KEY_H)
	else: t.key(KEY_V)
	t.settle()
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Heliograph | %.2f seconds | %.2f cumulative | %d %s | %d foil"%[t.elapsed-start,t.crown+t.elapsed,flips,"strokes" if draw else "turns",foils])

# Start with the last sheet on press. Record at 3x time, checking every
# gear contact throughout the transition as the sockets retract.
func film(t,folder: String):
	var g = t.game
	var b = t.map.sunpress
	var original = g.state
	var elapsed: float = t.elapsed
	var focus: Vector3 = g.focus
	var pose := Vector3(g.yaw,g.pitch,g.zoom)
	DirAccess.make_dir_recursive_absolute(folder)
	g.state = original.simulation_copy()
	g.hud.hide()
	var costs := []
	for i in 240:
		motion(t,.10)
		check_inlet(t)
		var u := smoothstep(0.,239.,i)
		g.yaw = lerpf(-.77,.08,u)
		g.pitch = lerpf(.52,1.13,u)
		g.zoom = lerpf(22.,17.3,u)
		g.focus = b.root.global_position+Vector3(lerpf(-5.,0.,u),.47,-.34)
		g.update_camera()
		await RenderingServer.frame_post_draw
		var image: Image = t.root.get_texture().get_image()
		assert(image.save_jpg(folder.path_join("%03d.jpg"%i),.96)==OK)
		costs.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	costs.sort()
	print("Heliograph draws | median ",costs[120]," | p95 ",costs[228]," | reveal ",b.courses.back().scale.y)
	g.state = original
	g.focus = focus
	g.yaw = pose.x
	g.pitch = pose.y
	g.zoom = pose.z
	t.elapsed = elapsed
	g.hud.show()
	g.update_camera()
	t.wait_for_drive(0.)
