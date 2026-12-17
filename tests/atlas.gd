extends RefCounted
const E = preload("res://ephemeris.gd")
var train := preload("res://tests/silk.gd").new()

func mesh(t):
	var m = t.map.atlas
	var s = t.game.state
	var last = t.map.arcade.wheels[9]
	for g in m.fixed:
		train.mesh(last,g,32,32)
		last = g
	assert(absf(angle_difference(last.rotation.y,m.reduction[0].rotation.y))<.00001)
	train.mesh(m.reduction[0],m.reduction[1],12,48)
	for j in 3:
		assert(absf(angle_difference(m.pinions[j].rotation.y,m.reduction[1].rotation.y))<.00001)
		train.mesh(m.pinions[j],m.gears[j],E.TEETH[j],60-E.TEETH[j])
		assert(absf(angle_difference(m.arms[j].rotation.y,-E.angle(s,j)))<.00001)

func advance(t,dt: float):
	var b = t.map.atlas
	var s = t.game.state
	var at: float = s.Honey.travel(s)
	var positions := []
	for g in b.gears: positions.append(g.rotation.y)
	t.wait_for_drive(dt)
	var step: float = s.Honey.travel(s)-at
	for j in 3:
		var expected: float = positions[j]-step/E.PERIOD[j]
		assert(absf(angle_difference(expected,b.gears[j].rotation.y))<.00001)
	mesh(t)

func continuity(t):
	var s = t.game.state
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	a.couplings[4] = 0
	var angles := []
	for j in 3: angles.append(E.angle(a,j))
	a.advance_offline(300.)
	for j in 3: assert(angles[j]==E.angle(a,j))
	a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a = s.get_script().new()
		a.restore(0.)
		assert(E.active(a) and absf(E.motion(a)-E.motion(b))<.00001)
	a.advance_offline(180.)
	for i in 720: b.advance(.25)
	assert(not E.active(a) and not E.active(b))
	assert(a.fleet.atlas==b.fleet.atlas)
	assert(is_equal_approx(a.shafts[4],b.shafts[4]) and is_equal_approx(a.brass,b.brass))
	a.rewind()
	assert(not E.open(a) and not E.count(a))

func tap(t,p):
	t.wait_for_drive(t.decision)
	t.pull(p,p)

func play(t):
	var b = t.map.atlas
	var game = t.game
	var s = game.state
	var fast: bool = t.decision==1.
	var start: float = t.elapsed
	t.visit(t.map.lathe.MAP.get_center())
	t.visit(t.map.garden.LINK.get_center())
	t.visit(t.map.hive.LINK.get_center())
	t.visit(t.map.arcade.LINK.get_center())
	t.visit(b.LINK.get_center())
	assert(b.inside and E.open(s))
	assert(not E.start(s,0,1) and not E.start(s,2,2) and not E.start(s,1,3) and not E.brake(s,0))
	var a: Dictionary = s.fleet.atlas
	await t.capture("atlas")
	t.key(KEY_F1)
	await t.capture("atlas-help")
	t.key(KEY_ESCAPE)
	var prior := -1
	var checked := false
	var catches := 0
	for frame in 200:
		mesh(t)
		if a.chart!=prior:
			print("Chart ",a.chart," | ",snappedf(t.elapsed-start,.01))
			prior = a.chart
		if a.chart==24: break
		if fast and a.chart>=7 and not a.brakes&1:
			tap(t,b.brake(0).get_center())
			assert(a.brakes==1 and not E.brake(s,1))
		if fast and a.chart>=16 and not a.brakes&2:
			tap(t,b.brake(1).get_center())
			assert(a.brakes==3)
		var max_gap := 0
		for j in 3:
			if E.gap(s,j) and (fast or not max_gap): max_gap = maxi(max_gap,E.gap(s,j))
		var k := 0
		while k<3 and E.STEPS[k+1]<=max_gap: k += 1
		var mask := 0
		for j in 3:
			var left := E.gap(s,j)
			if not left: continue
			if fast and left>E.STEPS[k] and not (left&E.STEPS[k]): continue
			mask |= 1<<j
			tap(t,b.moon(game,j))
			if not fast: break
		assert(b.mask==mask and mask!=0,str([a,b.mask,mask]))
		t.wait_for_drive(t.decision)
		var c: Vector2 = b.center(game)
		var to: Vector2 = b.notch(game,k)
		t.click(c,true,false)
		t.move_to(to)
		if a.chart==14 and k==3: await t.capture("forecast")
		t.click(to,false,false)
		assert(E.active(s) and a.mask==mask and not b.mask)
		assert(not E.start(s,mask,1) and not E.brake(s,0))
		var angle: float = s.Honey.travel(s)
		var phase: Array = a.phase.duplicate()
		var expected := 0
		var next := []
		for j in 3:
			var steps := mini(E.gap(s,j),E.STEPS[k]) if mask&(1<<j) else 0
			expected = maxi(expected,steps)
			next.append((phase[j]+steps)%E.PERIOD[j])
		advance(t,.16)
		if a.chart==1:
			var pose := E.angle(s,1)
			var other := 1 if s.Honey.gear(s)==0 else 0
			t.pull(b.cog(other).get_center(),b.cog(other).get_center())
			assert(E.angle(s,1)==pose and s.Honey.gear(s)==other)
			t.pull(b.cog(3).get_center(),b.cog(3).get_center())
			assert(E.angle(s,1)==pose and s.Honey.shifting(s))
		if a.chart>=6 and not checked:
			continuity(t)
			checked = true
		for i in 240:
			mesh(t)
			if not E.active(s): break
			if fast:
				for j in 3:
					if E.window(s,j):
						if catches==3: await t.capture("catch")
						var p: Vector2 = b.moon(game,j)
						t.pull(p,p)
						assert(a.manual&(1<<j) and not E.catch_moon(s,j))
						catches += 1
			advance(t,.5)
		assert(not E.active(s) and a.phase==next,str([next,a]))
		assert(absf(s.Honey.travel(s)-angle-TAU*expected)<.00001)
	if fast: assert(catches>=4)
	assert(absf(t.elapsed-start-(1038.8 if fast else 1677.52))<20.)
	assert(checked and a.chart==24 and not E.start(s,1,1))
	await t.capture("charted")
	t.key(KEY_V)
	t.settle()
	assert(b.side)
	await t.capture("orrery")
	if t.output: print("Orrery | %d draw calls | %d primitives"%[RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	t.key(KEY_ESCAPE)
	t.settle()
	print("Manual catches ",catches)
	print("PASS: star atlas | %.2f seconds | %.2f cumulative | %d strokes | %d turns"%[t.elapsed-start,t.crown+t.elapsed,a.strokes,a.turns])
