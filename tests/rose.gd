extends RefCounted
const R = preload("res://rose.gd")
var train := preload("res://tests/silk.gd").new()

func check(t):
	var s = t.game.state
	var v = t.map.lathe
	var prev = t.map.bridge.decks.back().out
	for g in v.fixed:
		train.mesh(prev,g,32,32)
		prev = g
	if not R.working(s): return
	var id := R.target(R.count(s))
	var k := id/3
	var wheel: Node3D = v.wheels[k]
	var ray: Vector3 = wheel.global_position-v.sun.global_position
	assert(absf(ray.length()-R.center(k))<.00003)
	var theta := atan2(ray.x,ray.z)
	var phase: float = R.SUN*(theta-v.sun.rotation.y)+R.TEETH[k]*(theta+PI-v.arm.rotation.y-wheel.rotation.y)
	assert(absf(angle_difference(phase,PI))<.0006)
	var tip: Vector3 = v.pens[k].global_position-v.sun.global_position
	assert(tip.distance_to(R.point(k,id%3,R.turn(s)))<.00004,str([tip,R.point(k,id%3,R.turn(s))]))
	assert(R.fraction(s)>=0. and R.fraction(s)<1.)

func play(t):
	var game = t.game
	var s = game.state
	var v = t.map.lathe
	var start: float = t.elapsed
	var fast: bool = t.decision==1.
	assert(R.open(s) and R.count(s)==0)
	for k in 4:
		for j in 3:
			var first := R.point(k,j,0.)
			for orbit in range(1,R.ORBITS[k]):
				assert(first.distance_to(R.point(k,j,TAU*orbit))>.1)
			assert(first.distance_to(R.point(k,j,TAU*R.ORBITS[k]))<.00001)
	assert(not v.MAP.intersects(t.map.yard.mark(game)))
	t.visit(v.MAP.get_center())
	assert(v.inside)
	train.clearance(game,v,t.map.bridge.decks.back().out)
	await t.capture("rose")
	t.key(KEY_F1)
	assert(game.controls_open)
	await t.capture("rose-help")
	t.key(KEY_ESCAPE)
	var before: float = s.brass
	t.pull(v.gear_box(1).get_center(),v.socket(game))
	t.pull(v.socket(game),v.notch(game,0))
	assert(not R.working(s) and not R.start(s,0,1) and s.brass==before)
	for n in R.SIZE:
		var id := R.target(n)
		var k := id/3
		assert(R.count(s)==n)
		t.wait_for_drive(t.decision)
		t.pull(v.gear_box(k).get_center(),v.socket(game))
		assert(v.chosen==k)
		t.wait_for_drive(t.decision)
		if n==0: await t.capture("throw")
		for frame in 40:
			if s.brass>=R.price(n): break
			t.wait_for_drive(1.)
		t.pull(v.socket(game),v.notch(game,id%3))
		assert(R.working(s) and not R.start(s,k,id%3))
		t.wait_for_drive(.2)
		check(t)
		assert(R.cuts(s).back().oiled==(n%4<R.bonus(s,1)))
		if n==0:
			var idle = s.simulation_copy()
			idle.couplings[4] = 0
			var angle := R.turn(idle)
			idle.advance_offline(100.)
			assert(R.turn(idle)==angle)
		if n==6:
			var copy = s.simulation_copy()
			var sample = s.simulation_copy()
			copy.advance_offline(180.)
			for j in 360: sample.advance(.5)
			assert(is_equal_approx(sample.brass,copy.brass) and R.count(sample)==n+1 and R.count(copy)==n+1)
			if OS.get_environment("NORTH_SAVE_TEST")=="1":
				assert(s.save_game()==OK)
				var saved = s.get_script().new()
				saved.restore(0.)
				assert(R.count(saved)==n and R.working(saved) and R.mounts(saved)==R.mounts(s))
				assert(absf(R.turn(s)-R.turn(saved))<1e-8)
				for i in n+1:
					var a: Dictionary = R.cuts(saved)[i]
					var b: Dictionary = R.cuts(s)[i]
					assert(a.oiled==b.oiled)
					assert(absf(a.start-b.start)<1e-8 and absf(a.stop-b.stop)<1e-8,str([a,b]))
		if fast and not R.cuts(s).back().oiled:
			t.wait_for_drive(t.decision)
			var weight := R.load_at(s)
			t.pull(v.eye(game,n,0),v.eye(game,n,2))
			assert(not R.cuts(s).back().oiled)
			t.click(v.eye(game,n,0),true,false)
			for j in range(1,4):
				t.move_to(v.eye(game,n,j))
				t.wait_for_drive(.22)
				if j==2 and n==2: await t.capture("oil")
			t.click(v.eye(game,n,3),false,false)
			assert(is_equal_approx(R.load_at(s),.46*weight))
		for j in 600:
			if not R.working(s): break
			t.wait_for_drive(.25)
			check(t)
		assert(R.count(s)==n+1)
		if n%4!=3: continue
		print("Dial ",R.NAMES[n/4]," at ",t.elapsed-start)
		assert(not R.start(s,0,0))
		if n in [3,23]:
			t.key(KEY_V)
			t.settle()
			assert(v.close)
			await t.capture(R.NAMES[n/4])
			t.key(KEY_V)
			t.settle()
		t.wait_for_drive(t.decision)
		var mode := int(n<11) if fast else int(n>=11)
		var motor: float = s.stall_torque()
		var drag: float = s.North.line_drag(s)
		t.pull(v.middle(game),v.housing(mode).get_center())
		assert(R.mounts(s).size()==n/4+1)
		if mode: assert(s.North.line_drag(s)<drag)
		else: assert(is_equal_approx(motor+R.TORQUE,s.stall_torque()))
	t.wait_for_drive(.4)
	await t.capture("gallery")
	if t.output:
		print("Lathe gallery | %d draw calls | %d primitives"%[RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	for i in 6:
		var p: Vector2 = v.jewel(game,i)
		assert(Rect2(25,107,738,555).has_point(p))
		t.pull(p,p)
		t.settle()
		assert(v.close and v.inspect==i and v.seals[i].visible)
		for j in 4: assert(v.etch[j].mesh==v.stroke(R.target(i*4+j)))
		if i==2: await t.capture("Crocus")
		t.key(KEY_V)
		t.settle()
		var mode: int = R.mounts(s)[i]
		t.pull(v.jewel(game,i),v.housing(1-mode).get_center())
		assert(R.mounts(s)[i]!=mode)
	var fresh = s.simulation_copy()
	fresh.rewind()
	assert(not R.open(fresh) and R.count(fresh)==0 and R.mounts(fresh).is_empty())
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: rose lathe | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.crown+t.elapsed])
