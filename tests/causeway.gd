extends RefCounted
const C = preload("res://causeway.gd")
var gauge = preload("res://tests/ember.gd").new()

func check(t,n: int):
	var map = t.map
	var s = t.game.state
	var d: Dictionary = map.road.bays[n]
	var prev = map.engraver.beds[n].drive.back() if n<5 else map.road.bays[n-5].feed.back()
	for wheel in d.feed:
		gauge.mesh(prev,wheel,34,34)
		prev = wheel
	for j in d.gears.size()/2:
		var k: int = s.fleet.road.parts[2*n+j]
		gauge.axle(prev,d.gears[j*2])
		gauge.mesh(d.gears[j*2],d.gears[j*2+1],C.TEETH[k],64-C.TEETH[k])
		prev = d.gears[j*2+1]
	if d.slide.visible:
		var pin: Vector3 = prev.transform*d.crank.transform*d.pin.position
		assert(absf(pin.z-d.slide.position.z)<.00003)
		assert(absf(pin.x-d.slide.position.x)<.621)
		assert(d.slide.position.y-pin.y>.69 and d.slide.position.y-pin.y<.71)

func continuity(s):
	var idle = s.simulation_copy()
	idle.couplings[4] = 0
	idle.advance_offline(250.)
	assert(C.count(s)==C.count(idle) and C.progress(idle)==C.progress(s))
	var off = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		off.restore(0.)
		assert(C.fitted(s)==C.fitted(off) and absf(C.progress(off)-C.progress(s))<.00001)
	var other = off.simulation_copy()
	off.advance_offline(180.)
	for tick in 360: other.advance(.5)
	assert(C.count(off)==C.fitted(s) and C.count(other)==C.count(off))
	assert(is_equal_approx(off.Honey.travel(off),other.Honey.travel(other)) and is_equal_approx(off.brass,other.brass))

func play(t):
	var g = t.game
	var map = t.map
	var s = g.state
	var view = map.road
	var fast: bool = t.decision==1.
	var start: float = t.elapsed
	assert(C.open(s) and C.count(s)==0)
	t.key(KEY_7)
	t.settle()
	assert(view.inside)
	await t.capture("causeway")
	t.key(KEY_F1)
	assert(g.controls_open)
	await t.capture("causeway-help")
	t.key(KEY_ESCAPE)
	var staged := 0
	var trade := 0
	for id in C.SIZE*2:
		for tick in 400:
			if not C.active(s) or (fast and C.stage(s)): break
			t.wait_for_drive(.8)
			check(t,C.bay(s))
		t.settle()
		t.wait_for_drive(t.decision)
		assert(C.fitted(s)==id and view.focus==id/2)
		var best := INF
		var pick := -1
		for k in 3:
			if not C.legal(s,id,k):
				assert(not C.fit(s,k))
				continue
			var load := C.load_for(s,id,k)
			var rpm: float = s.Rain.forecast(s,load-C.load_at(s)).z*C.ratio(s,id,k)
			assert(rpm>0.)
			var cost := C.turns(s,id)/rpm if fast else float(k)
			if cost<best:
				best = cost
				pick = k
		assert(pick>=0)
		if id%2==0: trade += 7-2*pick
		var a: Vector2 = view.card(pick).get_center()
		var b: Vector2 = view.hub(g,id)
		assert(Rect2(65,137,672,488).has_point(b),str(b))
		if not id:
			t.pull(a,Vector2(35,300))
			assert(C.fitted(s)==0)
		var before: float = s.brass
		t.pull(a,b)
		assert(C.fitted(s)==id+1 and is_equal_approx(before-s.brass,C.COST[pick]))
		if C.count(s)<id:
			staged += 1
			assert(not C.fit(s,0))
		t.wait_for_drive(.1)
		if id in [0,1,56,119]: continuity(s)
		if id%2:
			while C.count(s)<id: t.wait_for_drive(.8)
			assert(C.active(s))
			var n := id/2
			var d: Dictionary = view.bays[n]
			var gear = d.gears[3]
			var angle: float = gear.rotation.y
			var travel: float = s.Honey.travel(s)
			t.wait_for_drive(.25)
			var delta: float = (s.Honey.travel(s)-travel)*C.ratio(s,id,pick)
			assert(delta>0. and absf(angle_difference(angle,gear.rotation.y)-delta)<.0001,str([id,angle,gear.rotation.y,delta,angle_difference(angle,gear.rotation.y),s.fleet.road.parts]))
			check(t,n)
			if id==11: await t.capture("press")
			if fast:
				for sample in 200:
					if C.can_stamp(s): break
					t.wait_for_drive(.08)
				assert(C.can_stamp(s))
				t.pull(view.hub(g,id),view.die_point(g))
				assert(s.fleet.road.strikes[n]>0. and not C.stamp(s))
				trade += 3
				if id==11 and OS.get_environment("CAUSEWAY_FRAMES"):
					await film(t,n,OS.get_environment("CAUSEWAY_FRAMES"))
		if id%20==19: print("Causeway ",id," ",t.elapsed-start)
	for j in 400:
		if not C.active(s): break
		t.wait_for_drive(.25)
	assert(C.count(s)==C.SIZE*2 and not C.fit(s,1))
	assert(C.reward(s)==trade)
	assert(staged==C.SIZE if fast else staged==0)
	for n in C.SIZE: check(t,n)
	t.key(KEY_V)
	t.settle()
	assert(view.wide and view.batches)
	t.wait_for_drive(.1)
	for batch in view.batches:
		for item in batch.parts: assert(not item.visible)
	await t.capture("roads")
	if t.output:
		var calls := RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
		var grouped := RenderingServer.get_rendering_info(calls)
		view.ungroup()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var separate := RenderingServer.get_rendering_info(calls)
		print("Causeway draws | grouped ",grouped," | separate ",separate)
		assert(grouped<separate)
	var next = s.simulation_copy()
	next.rewind()
	assert(not C.open(next) and not C.count(next))
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: North Causeway | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.crown+t.elapsed])

func film(t,n: int,path: String):
	DirAccess.make_dir_recursive_absolute(path)
	var g = t.game
	var original = g.state
	var elapsed: float = t.elapsed
	g.state = original.simulation_copy()
	var d: Dictionary = t.map.road.bays[n]
	var offset: float = d.crank.rotation.y
	for i in 144:
		t.wait_for_drive(1./24.)
		check(t,n)
		assert(absf(angle_difference(offset,d.crank.rotation.y))<.00001)
		var hit: bool = C.stroke(g.state,n)>=g.state.fleet.road.strikes[n]
		assert(d.crown.visible==hit and d.foil.visible!=hit)
		await RenderingServer.frame_post_draw
		var img: Image = t.root.get_texture().get_image()
		assert(img.save_jpg(path.path_join("%03d.jpg"%i),.96)==OK)
	g.state = original
	t.elapsed = elapsed
	t.wait_for_drive(0.)
