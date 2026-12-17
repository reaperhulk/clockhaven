extends RefCounted
const H = preload("res://honey.gd")
var train := preload("res://tests/silk.gd").new()
# Shortest tours from a subset search, starting and ending at the hive.
const PATHS := [[5],
	[9, 10],
	[5, 9, 15],
	[11, 12, 15],
	[5, 2, 12, 15],
	[5, 9, 10, 15],
	[5, 1, 2, 6, 15],
	[15, 7, 6, 2, 5],
	[5, 8, 12, 13, 15],
	[5, 2, 6, 7, 12, 15],
	[9, 5, 1, 2, 6, 10],
	[11, 15, 13, 12, 8, 10],
	[5, 1, 2, 6, 12, 13, 15],
	[5, 2, 6, 7, 8, 12, 15],
	[15, 12, 7, 6, 2, 1, 5],
	[5, 2, 6, 7, 12, 13, 16, 15],
	[5, 4, 1, 2, 7, 8, 12, 15],
	[5, 1, 2, 6, 7, 8, 12, 13, 15]]

func check(t):
	var b = t.map.hive
	var s = t.game.state
	var last = t.map.garden.fixed.back()
	for g in b.fixed:
		train.mesh(last,g,32,32)
		last = g
	var k := H.gear(s)
	train.mesh(b.left[k],b.right[k],H.TEETH[k],64-H.TEETH[k])
	assert(absf(angle_difference(b.line[0].rotation.y,fmod(-H.travel(s),TAU)))<.00001)
	for j in range(1,b.line.size()): train.mesh(b.line[j-1],b.line[j],32,32)
	assert(b.rail.to_global(Vector3.BACK*.5).distance_to(b.spindle.to_global(Vector3.UP*.5))<.00005)
	assert(b.rail.to_global(Vector3.FORWARD*.5).distance_to(b.pivot.global_position)<.00005)

func velocity(t,k):
	var s = t.game.state
	var b = t.map.hive
	var a: float = b.fixed.back().rotation.y
	var l: float = b.left[k].rotation.y
	var r: float = b.right[k].rotation.y
	var at: float = s.shafts[4]
	t.wait_for_drive(.05)
	var delta: float = s.shafts[4]-at
	assert(delta>0.)
	assert(absf(angle_difference(a,b.fixed.back().rotation.y)-delta)<.00001)
	assert(absf(angle_difference(l,b.left[k].rotation.y)-delta)<.00001)
	assert(absf(angle_difference(r,b.right[k].rotation.y)+delta*H.ratio(k))<.00001)

func offline(s):
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	var at := H.travel(a)
	a.couplings[4] = 0
	a.advance_offline(600.)
	assert(H.travel(a)==at and H.pending(a)==2)
	a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(a.save_game()==OK)
		a = s.get_script().new()
		a.restore(0.)
		assert(absf(H.travel(a)-at)<.000001 and H.pending(a)==2)
	a.advance_offline(120.)
	for j in 480: b.advance(.25)
	assert(H.count(a)==H.count(s)+2 and H.count(a)==H.count(b))
	assert(H.gold(a)==H.gold(b) and absf(H.travel(a)-H.travel(b))<.00001)
	assert(is_equal_approx(a.shafts[4],b.shafts[4]))

func shift(t,k):
	var b = t.map.hive
	var s = t.game.state
	t.wait_for_drive(t.decision)
	var at := H.travel(s)
	t.pull(b.tray(k).get_center(),b.clutch(t.game))
	assert(H.gear(s)==k and H.travel(s)==at,str([H.count(s),k,H.gear(s),at,H.travel(s),b.side]))

func play(t):
	var game = t.game
	var s = game.state
	var b = t.map.hive
	var fast: bool = t.decision==1.
	var start: float = t.elapsed
	t.visit(t.map.lathe.MAP.get_center())
	t.visit(t.map.garden.LINK.get_center())
	t.visit(b.LINK.get_center())
	assert(b.inside and H.open(s) and not H.count(s))
	train.clearance(game,b,t.map.garden.fixed.back())
	assert(not H.submit(s,1,[9,9]) and not H.submit(s,0,[6]))
	await t.capture("hive")
	t.key(KEY_F1)
	await t.capture("hive-help")
	t.key(KEY_ESCAPE)
	var checked := false
	var viewed := false
	var measured := []
	var next := 0
	for frame in 4000:
		check(t)
		if H.count(s)==18: break
		if fast and H.pending(s):
			var best := H.gear(s)
			for k in 3:
				if H.forecast(s,k).z>H.forecast(s,best).z: best = k
			if best!=H.gear(s): shift(t,best)
		elif H.pending(s) and not H.forecast(s,H.gear(s)).z: shift(t,0)
		if next<18 and (not H.pending(s) or (fast and H.pending(s)==1)):
			assert(b.target(s)==next and H.turns(PATHS[next])<=H.PAR[next])
			if fast:
				t.wait_for_drive(t.decision)
				var p: Vector2 = b.socket(game,PATHS[next][0])
				t.click(p,true,false)
				for id in PATHS[next]:
					t.wait_for_drive(.35)
					p = b.socket(game,id)
					t.move_to(p)
				if next==15: await t.capture("trace")
				t.click(p,false,false)
			else:
				for j in 3:
					for m in H.NEED[next][j]:
						t.wait_for_drive(t.decision)
						var p: Vector2 = b.socket(game,6*j+m)
						t.pull(p,p)
			next += 1
			assert(H.count(s)+H.pending(s)==next,str([next,b.path]))
		if fast and H.pending(s) and H.gear(s) not in measured and H.fraction(s)<.7:
			measured.append(H.gear(s))
			velocity(t,H.gear(s))
			t.wait_for_drive(.30)
		else: t.wait_for_drive(.35)
		if H.pending(s)==2 and not checked:
			assert(b.target(s)==18 and not H.submit(s,next,PATHS[next]))
			offline(s)
			checked = true
		if next==18 and not viewed:
			viewed = true
			t.key(KEY_V)
			t.settle()
			assert(b.side)
			await t.capture("bee")
			if t.output: print("Bee | %d draw calls | %d primitives"%[RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
			t.key(KEY_V)
			t.settle()
	assert(H.count(s)==18 and not H.pending(s))
	var finish: float = t.elapsed
	if fast: assert(checked and H.stars(s)==18 and measured.size()==3,str(measured))
	else:
		assert(not H.gold(s)&1)
		var p: Vector2 = b.cap(game,0)
		t.pull(p,p)
		assert(b.target(s)==0)
		p = b.socket(game,5)
		t.pull(p,p)
		t.wait_for_drive(60.)
		assert(H.gold(s)&1 and s.fleet.hive.orders.size()==18)
	await t.capture("honey")
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: apiary | %.2f seconds | %.2f cumulative"%[finish-start,t.crown+finish])
