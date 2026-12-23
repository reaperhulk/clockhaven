extends RefCounted
const I = preload("res://indexer.gd")

func mesh(a,b,driver: int,driven: int):
	var d: Vector3 = b.global_position-a.global_position
	assert(absf(d.length()-.05*(driver+driven))<.00002 and absf(d.y)<.00002,str(d))
	var beta := atan2(d.x,d.z)
	var phase: float = (beta-a.global_rotation.y)*driver+(beta+PI-b.global_rotation.y)*driven
	assert(absf(angle_difference(phase,PI))<.0002,str([phase,driver,driven]))

func check(t):
	var b = t.map.cutter
	var a = t.map.sites[9].works.rotor
	for i in 6:
		mesh(a,b.line[i],56 if i==0 else 32,32)
		a = b.line[i]
	for k in 3: mesh(a,b.heads[k],32,I.TEETH[k])

func clearance(t):
	var b = t.map.cutter
	var zone := {"root":b.root,"fixed":b.line+b.heads}
	var radii := {}
	for k in 3: radii[b.heads[k]] = .05*I.TEETH[k]+.1
	preload("res://tests/silk.gd").new().clearance(t.game,zone,t.map.sites[9].works.rotor,radii)

func continuity(s):
	var off = s.simulation_copy()
	var copy = s.simulation_copy()
	off.advance_offline(180.)
	for k in 720: copy.advance(.25)
	assert(I.done(off)==2 and I.done(copy)==2)
	assert(absf(off.shafts[4]-copy.shafts[4])<.0001)
	assert(is_equal_approx(off.brass,copy.brass))
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		copy.restore(0.)
		assert(copy.index_cuts.size()==s.index_cuts.size())
		for j in copy.index_cuts.size():
			var left: Dictionary = copy.index_cuts[j]
			var right: Dictionary = s.index_cuts[j]
			assert(left.head==right.head and left.pin==right.pin and left.load==right.load)
			for field in ["start","finish"]: assert(absf(left[field]-right[field])<1e-9)
	copy.couplings[4] = 0
	var shaft: float = copy.shafts[4]
	copy.advance_offline(180.)
	assert(shaft==copy.shafts[4])
	off.rewind()
	assert(off.index_cuts.is_empty())

func check_feed(s):
	var n := I.done(s)
	var job := I.active(s)
	assert(s.index_cuts.size()==n+2)
	var copy = s.simulation_copy()
	var depth := I.progress(copy,I.active(copy))
	assert(I.shift(copy) and not I.active(copy).coarse)
	var fine = copy.simulation_copy()
	fine.advance_offline(120.)
	assert(not fine.index_cuts[n].coarse and not fine.index_cuts[n].has("auto_feed"))
	assert(absf(I.progress(copy,I.active(copy))-depth)<.000001)
	assert(I.shift(copy))
	assert(is_equal_approx(I.active(copy).finish,job.finish))
	assert(is_equal_approx(copy.index_cuts.back().finish,s.index_cuts.back().finish))
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		copy = s.get_script().new()
		copy.restore(0.)
		assert(I.active(copy).coarse and absf(I.progress(copy,I.active(copy))-depth)<.000001)
	var sim = s.simulation_copy()
	for i in 480: sim.advance(.25)
	copy.advance_offline(120.)
	assert(I.done(copy)==n+2 and I.done(sim)==n+2)
	assert(is_equal_approx(copy.brass,sim.brass))
	assert(absf(copy.shafts[4]-sim.shafts[4])<.0001)

func check_shavings(s):
	var job := I.active(s)
	var fast := I.fast_idle(job)
	var slow: int = 3-job.head-fast
	var stopped = s.simulation_copy()
	stopped.couplings[4] = 0
	assert(not I.route(stopped,slow) and stopped.brass==s.brass)
	for k in [fast,slow]:
		var a = s.simulation_copy()
		var cash: float = a.brass
		assert(not I.route(a,job.head) and I.route(a,k))
		assert(not I.route(a,slow) and not I.route(a,fast))
		assert(is_equal_approx(a.brass,cash+(0 if k==fast else I.SALVAGE)))
		assert(is_equal_approx(I.active(a).load,job.load*(I.CLEARED if k==fast else 1.)))
		assert(I.progress(a,I.active(a))==I.progress(s,job))
		assert(a.index_cuts.back().finish==s.index_cuts.back().finish)
		var b = a.simulation_copy()
		if OS.get_environment("NORTH_SAVE_TEST")=="1":
			assert(a.save_game()==OK)
			b.restore(0.)
			assert(I.active(b).chips==k and not I.route(b,slow))
		a.advance_offline(180.)
		for i in 360: b.advance(.5)
		assert(I.done(a)==s.index_cuts.size() and I.done(a)==I.done(b))
		assert(absf(a.shafts[4]-b.shafts[4])<.0001 and is_equal_approx(a.brass,b.brass))

func service(s):
	var a = s.simulation_copy()
	var n := I.done(a)
	var job := I.active(a)
	var stop := I.trip(a,job)
	assert(stop>job.start and stop<job.finish)
	var idle = s.simulation_copy()
	idle.couplings[4] = 0
	idle.advance_offline(180.)
	assert(not I.active(idle).has("oiled") and idle.shafts[4]==s.shafts[4])
	var manual = s.simulation_copy()
	manual.governor = false
	assert(is_inf(I.trip(manual,I.active(manual))))
	manual.advance_offline(180.)
	assert(not manual.index_cuts[n].has("checked"))
	# A governor re-enabled after the trip should service once without
	# moving the shaft backwards or processing a second queued blank.
	var late = s.simulation_copy()
	late.governor = false
	for j in 600:
		late.advance(.125)
		if late.shafts[4]>stop: break
	var shaft: float = late.shafts[4]
	late.governor = true
	late.advance(.01)
	assert(late.shafts[4]>=shaft and late.index_cuts[n].has("auto_oil"))
	var b = s.simulation_copy()
	for j in 600:
		b.advance(.125)
		if b.index_cuts[n].has("checked"): break
	var order: Dictionary = b.index_cuts[n]
	assert(order.has("auto_oil") and order.oiled!=job.head)
	assert(b.shafts[4]>=stop-1e-8)
	if order.get("coarse",false): assert(is_equal_approx(order.anchor,stop))
	var copy = b.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(b.save_game()==OK)
		copy.restore(0.)
		assert(I.active(copy).checked and I.active(copy).auto_oil)
	for j in 1440: b.advance(.125)
	copy.advance_offline(180.)
	assert(is_equal_approx(copy.brass,b.brass) and absf(copy.shafts[4]-b.shafts[4])<.0001)
	var stepped = a.simulation_copy()
	a.advance_offline(180.)
	for j in 720: stepped.advance(.25)
	assert(I.done(a)==s.index_cuts.size() and I.done(a)==I.done(stepped))
	assert(absf(a.shafts[4]-stepped.shafts[4])<.0001 and is_equal_approx(a.brass,stepped.brass))
	assert(is_equal_approx(a.index_cuts[n].finish,stepped.index_cuts[n].finish))

func play(t):
	var g = t.game
	var s = g.state
	var b = t.map.cutter
	var fast: bool = t.decision==1.
	var start: float = t.elapsed
	assert(not s.North.program_cam(s,1,2))
	var poor = s.simulation_copy()
	poor.brass = I.COST[0]-1
	assert(not I.fit(poor,0,0) and poor.index_cuts.is_empty())
	if fast: t.key(KEY_I)
	else: t.pull(b.LINK.get_center(),b.LINK.get_center())
	t.settle()
	assert(b.inside)
	if not s.governor: t.key(KEY_A)
	check(t)
	clearance(t)
	if OS.get_environment("INDEX_FILM"): await film(t,OS.get_environment("INDEX_FILM"))
	t.key(KEY_F1)
	await t.capture("index-help")
	t.key(KEY_ESCAPE)
	await t.capture("index")
	var offset := 0.
	var aided := 0
	var shifted := 0
	var routed := 0
	var seen := 0
	var cleared := 0
	for tick in 5000:
		var n := I.done(s)
		if n==24: break
		var j: int = s.index_cuts.size()
		if j<=n+int(fast) and j/6==n/6:
			var pin: int = I.BATCH[n/6].find(j%6/2) if fast and n>=12 else j%6
			if fast and n>=12 and j%2: pin = I.BATCH[n/6].rfind(j%6/2)
			var head := I.material(n,pin) if fast else pin/2
			t.wait_for_drive(t.decision)
			var p: Vector2 = b.point(g,b.pins[pin])
			var q: Vector2 = b.point(g,b.feed[head])
			assert(Rect2(20,99,735,588).has_point(p) and Rect2(20,99,735,588).has_point(q))
			var funds: float = s.brass
			t.click(p,true,false)
			assert(b.held==pin,str([p,b.held]))
			t.move_to(q)
			if not j: await t.capture("index-preview")
			t.click(q,false,false)
			assert(s.index_cuts.size()==j+1)
			assert(is_equal_approx(funds-s.brass,I.COST[I.material(n,pin)]))
			if (fast and j in [7,13,17]) or (not fast and j==22): service(s)
			if j==7 and fast:
				assert(s.index_cuts[6].head!=head and not s.index_cuts[7].has("oiled"))
			if j==1 and fast:
				assert(not I.fit(s,3,1))
				var cancel: Vector2 = b.UNDO.get_center()
				t.pull(cancel,cancel)
				assert(s.index_cuts.size()==1 and is_equal_approx(funds,s.brass))
				t.pull(p,q)
				continuity(s)
			assert(not I.fit(s,pin,head))
			check(t)
			continue
		var job := I.active(s)
		if not fast and n==22 and job:
			if seen==0 and I.progress(s,job)>.3:
				await t.capture("mill-pump")
				seen = 1
			if seen==1 and job.has("checked"):
				await t.capture("mill-governor")
				seen = 2
		if job and (fast or (t.fieldwork and I.progress(s,job)>=.45)) and not job.has("oiled"):
			var k := 1 if job.head==0 else 0
			if I.ready(s,k):
				var load: float = job.load
				if not aided: await t.capture("index-oil")
				t.pull(b.point(g,b.cups[k]),b.point(g,b.feed[job.head]))
				assert(job.has("oiled") and job.load<load and not I.oil(s,k))
				aided += 1
		if fast and I.adjustable(s) and not job.get("coarse",false) and I.seconds(s,job,I.COARSE)<I.seconds(s,job,1.):
			var hub: Vector2 = b.point(g,b.feed[job.head])
			var depth := I.progress(s,job)
			var stop: float = job.finish
			var load: float = job.load
			if shifted in [0,2,4]: await t.capture("mill-feed-%d"%n)
			t.pull(hub,hub)
			assert(job.coarse and is_equal_approx(job.load,load*I.COARSE))
			assert(absf(I.progress(s,job)-depth)<.000001)
			assert(is_equal_approx(stop-s.shafts[4],I.COARSE*(job.finish-s.shafts[4])))
			if j==n+2: assert(job.finish==s.index_cuts.back().start)
			if not shifted: check_feed(s)
			shifted += 1
		if fast and I.swarf(s):
			if not routed: check_shavings(s)
			var k := I.fast_idle(job)
			var saved := I.seconds(s,job,1.)-I.seconds(s,job,1.,I.CLEARED)
			if saved<3.: k = 3-job.head-k
			var src: Vector2 = b.point(g,b.feed[job.head])
			var dst: Vector2 = b.point(g,b.feed[k])
			if routed in [0,6]:
				b.sync(t.map,s)
				assert(b.shavings[job.head].visible)
				await t.capture("swarf-%d"%routed)
				var finish: float = job.finish
				t.click(src,true,false)
				t.move_to(dst)
				t.move_to(src)
				t.click(src,false,false)
				assert(I.swarf(s) and job.finish==finish)
				if I.adjustable(s):
					t.pull(src,src)
					assert(not job.coarse)
					t.pull(src,src)
					assert(job.coarse and is_equal_approx(job.finish,finish))
			t.click(src,true,false)
			assert(b.held==12)
			t.move_to(dst)
			if not routed:
				b.sync(t.map,s)
				assert(not b.shavings[job.head].visible)
				await t.capture("swarf-drag")
			t.click(dst,false,false)
			assert(job.chips==k and not I.swarf(s))
			cleared += int(k==I.fast_idle(job))
			routed += 1
		t.wait_for_drive(1.)
		if tick%9==0: check(t)
		if I.done(s)>n:
			print("Cut ",n+1," | ",t.elapsed-start-offset)
			offset = t.elapsed-start
			if n==12: await t.capture("index-third")
	assert(I.done(s)==24 and not I.fit(s,0,1))
	if fast:
		assert(aided<24 and aided>12)
		for order in s.index_cuts: assert(order.has("oiled"))
	elif t.fieldwork: assert(aided>0)
	else: assert(aided==0)
	await t.capture("index-done")
	print("Automatic oil ",s.index_cuts.filter(func(c): return c.has("auto_oil")).size()," | automatic feed ",s.index_cuts.filter(func(c): return c.has("auto_feed")).size())
	print("Mill duration ",t.elapsed-start," | shavings ",routed," | cleared ",cleared)
	assert(routed==(8 if fast else 0))
	assert(s.index_cuts.filter(func(c): return c.has("auto_oil")).size()==(0 if fast or t.fieldwork else 18))
	assert(s.index_cuts.filter(func(c): return c.has("auto_feed")).size()==(0 if fast else 11))
	assert(t.gaps.all(func(gap): return gap[0]<=57.))
	if fast: assert(cleared>0 and cleared<routed and t.gaps.all(func(gap): return gap[0]<=32.))
	assert(shifted==(12 if fast else 0))
	assert(absf(t.elapsed-start-(647. if fast else (925. if t.fieldwork else 974.)))<12.)
	print("PASS: Crown mill | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.crown+t.elapsed])
	t.key(KEY_2)
	t.key(KEY_ESCAPE)
	t.settle()
	assert(not b.inside and not t.map.detail)

# Optional real-time replay from a copy of the newly completed Crown.
# The regular route then starts with the original angle and treasury.
func film(t,folder: String):
	var game = t.game
	var b = t.map.cutter
	var original = game.state
	game.state = original.simulation_copy()
	var s = game.state
	DirAccess.make_dir_recursive_absolute(folder)
	var gesture := -1
	for frame in 375:
		var from: Vector2 = b.point(game,b.pins[0 if frame<82 else 1])
		var target: Vector2 = b.point(game,b.feed[0])
		var tick := frame-12 if frame<82 else frame-82
		if I.ready(s,1) and gesture<0: gesture = frame
		if gesture>=0:
			tick = frame-gesture
			from = b.point(game,b.cups[1])
		if tick==0: t.click(from,true,false)
		if tick in range(24):
			t.move_to(from.lerp(target,smoothstep(0.,21.,tick)))
		if tick==24: t.click(target,false,false)
		var start: float = s.shafts[4]
		var old := []
		for head in b.heads: old.append(head.rotation.y)
		game._process(1./30.)
		check(t)
		for k in 3:
			var d: float = (s.shafts[4]-start)*32./I.TEETH[k]
			assert(absf(angle_difference(old[k]+d,b.heads[k].rotation.y))<.00002)
		game.hud.queue_redraw()
		await RenderingServer.frame_post_draw
		var pixels = t.root.get_texture().get_image()
		assert(pixels.save_jpg(folder.path_join("%03d.jpg"%frame),.96)==OK)
		if frame%75==0: print("Mill frame ",frame," | draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	game.state = original
	t.settle()
	assert(s.index_cuts.size()==2 and s.index_cuts[0].has("oiled"))
