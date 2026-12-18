extends RefCounted
const C = preload("res://canopy.gd")

func continuity(s):
	var idle = s.simulation_copy()
	idle.couplings[4] = 0
	idle.advance_offline(200.)
	assert(C.progress(s)==C.progress(idle))
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a.restore(0.)
		assert(a.fleet.canopy==s.fleet.canopy)
	a.advance_offline(210.)
	for i in 420: b.advance(.5)
	assert(not C.active(a) and C.count(a)==2)
	assert(a.fleet.canopy==b.fleet.canopy and is_equal_approx(a.brass,b.brass))

func inspect_water(v,s):
	var w: Dictionary = s.fleet.canopy
	var c = v.canopy
	var pump: Array = s.fleet.falls.log[w.live[0]*5+4]
	var input: float = (s.Honey.travel(s)-w.start)*s.Rime.ratio(s)/TAU
	var measures: float = input*(s.Falls.RATIOS[pump[0]]+s.Falls.RATIOS[pump[1]])
	var x := minf(w.live.size()-1,measures/1.65)
	var j := mini(w.live.size()-2,int(x))
	var a: Vector3 = c.center(v,w.live[j])
	var b: Vector3 = c.center(v,w.live[j+1])
	assert(c.pulse.position.distance_to(a.lerp(b,x-j)+Vector3.UP*1.08)<.0002)
	assert(c.trees.back().visible==(smoothstep(0.,1.,input-1.65*(w.live.size()-1)/C.flow(s,w.live[0]))>.001))

func play(t):
	var g = t.game
	var s = g.state
	var v = t.map.sunline
	var c = v.canopy
	var start: float = t.elapsed
	var fruit: bool = t.decision!=1. and not t.fieldwork
	t.key(KEY_4)
	t.settle()
	assert(v.close==-7 and C.open(s))
	await t.capture("canopy-open")
	var choices := 0
	for i in C.SIZE:
		var p := C.plan(i)
		var short := C.solve(p,[p.source])
		var rich := C.solve(p,[p.source],true)
		assert(short and rich and p.gold in rich)
		if short.size()<rich.size(): choices += 1
		var path := rich if fruit else short
		if i==0:
			t.pull(c.HINT.get_center(),c.HINT.get_center())
			assert(c.hint==short[1])
			t.pull(c.point(g,path[0]),c.point(g,path[1]))
			t.pull(c.point(g,path[1]),c.point(g,path[0]))
			assert(C.draft(s)==[p.source])
		if i%3==0: t.click(c.point(g,path[0]),true,false)
		for j in range(1,path.size()):
			t.wait_for_drive(t.decision)
			var point: Vector2 = c.point(g,path[j])
			if i%3==0:
				t.move_to(point)
				if j==path.size()-1: t.click(point,false,false)
			elif i%3==1: t.pull(point,point)
			else: t.pull(c.point(g,path[j-1]),point)
			if j<path.size()-1: assert(C.draft(s)==path.slice(0,j+1),str([i,j,path,C.draft(s),v.held,c.point(g,path[j])]))
		assert(C.index(s)+int(not s.fleet.canopy.queue.is_empty())==i+1,str([i,path,C.draft(s),s.brass]))
		if i==1: continuity(s)
		for step in 200:
			if not s.fleet.canopy.queue: break
			t.wait_for_drive(1.)
			if C.active(s): inspect_water(v,s)
		if i in [5,36,90]:
			t.wait_for_drive(.1)
			await t.capture("canopy-%d"%i)
		if i==36:
			t.key(KEY_F1)
			await t.capture("canopy-help")
			t.key(KEY_F1)
	for step in 200:
		if not C.active(s): break
		t.wait_for_drive(1.)
	assert(C.count(s)==C.SIZE and not C.editable(s))
	assert(choices>=100)
	assert(c.trees.size()==C.SIZE and c.bases.size()==28)
	assert(c.trees.all(func(tree): return tree.visible and tree.scale.is_equal_approx(Vector3.ONE)))
	if fruit: assert(C.reward(s)==19*C.SIZE)
	await t.capture("canopy-survey")
	if t.output: print("Gardens survey | ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," draws | ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," primitives")
	t.key(KEY_V)
	t.settle()
	await t.capture("canopy-bloom")
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Hanging Gardens | %.2f seconds | %.2f cumulative | %d trade | %d detours"%[t.elapsed-start,t.crown+t.elapsed,C.reward(s),choices])
