extends RefCounted
const W = preload("res://weir.gd")
var gauge = preload("res://tests/ember.gd").new()

func check(t,n: int):
	var view = t.map.weir
	var line: Array = view.rows[n/4]
	var d: Dictionary = view.bays[n]
	for lane in range(n%4,n%4+2):
		var previous = t.map.road.bays[55+lane].feed.back() if n<4 else view.rows[n/4-1][lane].back()
		for gear in line[lane]:
			gauge.mesh(previous,gear,34,34)
			previous = gear
	var prev = line[n%4].back()
	for gear in d.gears:
		gauge.mesh(prev,gear,34,34)
		prev = gear
	gauge.mesh(prev,line[n%4+1].back(),34,34)
	var lift: float = d.leaf.position.y-d.p.y-5.95
	assert(absf(lift+d.pan.position.y-d.p.y-5.95-W.turns(n)*W.LEAD)<.00001)
	for j in 3:
		assert(absf(d.shafts[j].rotation.y*W.LEAD/TAU-lift*(1. if j==1 else -1.))<.00001)

func clearance(view):
	var positions := []
	for row in view.rows:
		for pair in row:
			for wheel in pair: positions.append(Vector2(wheel.position.x,wheel.position.z))
	for bay in view.bays:
		for wheel in bay.gears: positions.append(Vector2(wheel.position.x,wheel.position.z))
	for n in W.SIZE:
		var p: Vector3 = view.bays[n].p+view.footing(n)
		for centre in positions:
			# The housing extends .83 at gear height. Include full tooth tips.
			assert(centre.distance_to(Vector2(p.x,p.z))>1.8+.83)
		assert(absf(p.z-view.bays[n].p.z)>1.52+1.04)

func continuity(s):
	var idle = s.simulation_copy()
	idle.couplings[4] = 0
	idle.advance_offline(250.)
	assert(W.progress(idle)==W.progress(s))
	var a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a.restore(0.)
		assert(absf(W.progress(a)-W.progress(s))<.000001)
	var b = s.simulation_copy()
	a.advance_offline(200.)
	for i in 400: b.advance(.5)
	assert(W.count(a)==W.count(s)+1 and W.count(a)==W.count(b))
	assert(W.reward(a)==W.reward(b) and is_equal_approx(a.brass,b.brass))
	assert(is_equal_approx(a.Honey.travel(a),b.Honey.travel(b)))

func play(t):
	var g = t.game
	var s = g.state
	var view = t.map.weir
	var start: float = t.elapsed
	var fast: bool = t.decision==1. or t.fieldwork
	assert(W.open(s) and W.count(s)==0)
	t.key(KEY_8)
	t.settle()
	assert(view.inside)
	await t.capture("weir")
	t.key(KEY_F1)
	assert(g.controls_open)
	await t.capture("weir-help")
	t.key(KEY_ESCAPE)
	for n in W.SIZE:
		t.settle()
		assert(view.focus==n and not W.links(s))
		var side := 1+n%2
		var cash: float
		var rect := Rect2(42,114,724,531)
		for i in 3:
			assert(rect.has_point(view.hub(g,i)),str([n,i,view.hub(g,i)]))
		if not n:
			assert(not W.balance(s,1))
			t.pull(view.hub(g,side),Vector2(20,215))
			assert(not W.links(s))
		t.wait_for_drive(t.decision)
		t.pull(view.hub(g,side),view.hub(g,0))
		assert(W.links(s)==side and not W.connect_side(s,side) and not W.active(s))
		t.wait_for_drive(t.decision)
		var lower := W.target(s,n,false)
		t.pull(view.tray(lower).get_center(),view.hub(g,0))
		assert(s.fleet.weir.mass==lower and not W.balance(s,lower))
		t.wait_for_drive(t.decision)
		cash = s.brass
		t.pull(view.hub(g,3-side),view.hub(g,0))
		assert(W.active(s) and is_equal_approx(cash-W.COST,s.brass))
		t.wait_for_drive(.2)
		var staged := fast and n>=8
		if staged:
			t.wait_for_drive(t.decision)
			var reserve := W.target(s,n,true)
			var before := W.progress(s)
			var load := W.load_at(s)
			assert(rect.has_point(view.stop(g)))
			t.pull(view.tray(reserve).get_center(),view.stop(g))
			assert(s.fleet.weir.reserve==reserve and W.progress(s)==before and W.load_at(s)==load)
			if n==12: await t.capture("weir-staged")
		if n in [0,7,31]: continuity(s)
		var changed := false
		for tick in 220:
			if W.count(s)>n: break
			check(t,n)
			var d: Dictionary = view.bays[n]
			var angle: float = d.gears[0].rotation.y
			var travel: float = s.Honey.travel(s)
			var u := W.progress(s)
			var load := W.load_at(s)
			if n==12 and tick>0 and u>=.43 and not changed and OS.get_environment("WEIR_FRAMES"):
				await film(t,n,OS.get_environment("WEIR_FRAMES"))
				changed = true
			if n>=4 and s.fleet.weir.upper and not changed:
				assert(s.fleet.weir.lower)
				changed = true
				if n==5: await t.capture("weir-change")
				if staged:
					assert(s.fleet.weir.mass==W.target(s,n,true) and not s.fleet.weir.reserve)
				elif fast:
					t.wait_for_drive(t.decision)
					var before := W.progress(s)
					var k := W.target(s,n,true)
					t.pull(view.tray(k).get_center(),view.hub(g,0))
					assert(W.progress(s)==before and W.load_at(s)<load)
					if n==5: await t.capture("weir-balanced")
					continue
			t.wait_for_drive(2.)
			var delta: float = (s.Honey.travel(s)-travel)*s.Rime.ratio(s)
			assert(delta>0. and absf(angle_difference(angle-delta,d.gears[0].rotation.y))<.0001)
			if W.active(s): assert(absf((W.progress(s)-u)*TAU*W.turns(n)-delta)<.00001)
		assert(W.count(s)==n+1,str([n,W.progress(s),W.load_at(s)]))
		assert(W.reward(s)==10*(n+1)-(0 if fast else maxi(0,n-3)*3))
		check(t,n)
		if n%4==3: print("Weir ",n+1," | ",snappedf(t.elapsed-start,.01))
	clearance(view)
	t.key(KEY_V)
	t.settle()
	t.wait_for_drive(.1)
	assert(view.wide and view.batches)
	await t.capture("weir-complete")
	if t.output:
		var calls := RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
		var grouped := RenderingServer.get_rendering_info(calls)
		view.ungroup()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var separate := RenderingServer.get_rendering_info(calls)
		assert(grouped<separate)
		print("Weir draws | grouped ",grouped," | separate ",separate)
	t.key(KEY_ESCAPE)
	t.settle()
	var fresh = s.simulation_copy()
	fresh.rewind()
	assert(not W.open(fresh) and W.count(fresh)==0)
	print("PASS: Crown Weir | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.crown+t.elapsed])

func film(t,n: int,folder: String):
	DirAccess.make_dir_recursive_absolute(folder)
	var g = t.game
	var original = g.state
	var elapsed: float = t.elapsed
	g.state = original.simulation_copy()
	var d: Dictionary = t.map.weir.bays[n]
	for i in 120:
		var angle: float = d.gears[1].rotation.y
		var lift: float = d.leaf.position.y
		t.wait_for_drive(1./24.)
		check(t,n)
		var delta := angle_difference(angle,d.gears[1].rotation.y)
		assert(delta>0. and absf(d.leaf.position.y-lift-W.LEAD*delta/TAU)<.000005)
		await RenderingServer.frame_post_draw
		var image: Image = t.root.get_texture().get_image()
		assert(image.save_jpg(folder.path_join("%03d.jpg"%i),.96)==OK)
	assert(g.state.fleet.weir.upper)
	g.state = original
	t.elapsed = elapsed
	t.wait_for_drive(0.)
