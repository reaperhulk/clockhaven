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
	var cut: int = w.get("split",0)
	var end: int = cut if cut else w.live.size()-1
	var x := minf(end,measures/1.65)
	var j := mini(w.live.size()-2,int(x))
	var a: Vector3 = c.center(v,w.live[j])
	var b: Vector3 = c.center(v,w.live[j+1])
	assert(c.pulse.position.distance_to(a.lerp(b,x-j)+Vector3.UP*1.08)<.0002)
	var water := 1.65*end/C.flow(s,w.live[0])
	if cut:
		var n: int = w.live[cut]
		assert(s.fleet.falls.primed[n]==s.Falls.BOTH)
		var span: int = w.live.size()-1-cut
		var rate := C.flow(s,n)
		var y := cut+minf(span,input*rate/1.65)
		var idx := mini(w.live.size()-2,int(y))
		var p: Vector3 = c.center(v,w.live[idx])
		var q: Vector3 = c.center(v,w.live[idx+1])
		assert(c.second_pulse.position.distance_to(p.lerp(q,y-idx)+Vector3.UP*1.08)<.0002)
		var other := 1.65*span/rate
		assert(w.has("released")==(input>=minf(water,other)-1e-8))
		var one := C.resistance(s,w.live[0],cut)
		var two := C.resistance(s,n,span)
		var expected := one+two if not w.has("released") else two if other>water else one
		assert(is_equal_approx(C.load_at(s),expected))
		water = maxf(water,other)
	assert(c.trees.back().visible==(smoothstep(0.,1.,input-water)>.001))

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
	var twins := 0
	var release := false
	for i in C.SIZE:
		var p := C.plan(i)
		var short := C.solve(p,[p.source])
		var rich := C.solve(p,[p.source],true)
		assert(short and rich and p.gold in rich)
		if short.size()<rich.size(): choices += 1
		var path := rich if fruit else short
		var split := C.split(s,path)
		if split: twins += 1
		if i==0:
			t.pull(c.HINT.get_center(),c.HINT.get_center())
			assert(c.hint==short[1])
			t.pull(c.point(g,path[0]),c.point(g,path[1]))
			t.pull(c.point(g,path[1]),c.point(g,path[0]))
			assert(C.draft(s)==[p.source])
		if i%3==0: t.click(c.point(g,path[0]),true,false)
		for j in range(1,path.size()):
			t.wait_for_drive(t.decision)
			if j==path.size()-1:
				assert(C.ready(p,C.draft(s)))
				if split and twins==1: await t.capture("branch")
			if i==1 and j==1 and C.active(s) and s.fleet.canopy.has("split"):
				await t.capture("moving")
			var point: Vector2 = c.point(g,path[j])
			if i%3==0:
				t.move_to(point)
				if j==path.size()-1: t.click(point,false,false)
			elif i%3==1: t.pull(point,point)
			else: t.pull(c.point(g,path[j-1]),point)
			if j<path.size()-1: assert(C.draft(s)==path.slice(0,j+1),str([i,j,path,C.draft(s),v.held,c.point(g,path[j])]))
		assert(C.index(s)+int(not s.fleet.canopy.queue.is_empty())==i+1,str([i,path,C.draft(s),s.brass]))
		if i==1: continuity(s)
		if split and twins==2 and s.fleet.canopy.queue:
			var a = s.simulation_copy()
			var b = s.simulation_copy()
			a.advance_offline(180.)
			for j in 360: b.advance(.5)
			assert(a.fleet.canopy==b.fleet.canopy and is_equal_approx(a.brass,b.brass))
		for step in 200:
			if not s.fleet.canopy.queue: break
			t.wait_for_drive(1.)
			if C.active(s):
				inspect_water(v,s)
				if not release and s.fleet.canopy.has("released"):
					await t.capture("released")
					release = true
		if split and twins==1:
			t.wait_for_drive(.1)
			inspect_water(v,s)
			await t.capture("both")
			var legacy = s.simulation_copy()
			legacy.fleet.canopy.erase("split")
			var duration := 1.+1.65*(path.size()-1)/C.flow(legacy,path[0])
			assert(is_equal_approx(C.turns(legacy,path),duration))
			legacy.advance_offline(180.)
			assert(C.count(legacy)==i+1)
			var stopped = s.simulation_copy()
			stopped.couplings[4] = 0
			stopped.advance_offline(180.)
			assert(C.progress(stopped)==C.progress(s))
			assert(C.turns(s,path)<duration)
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
	print("Twin feeds ",twins)
	if "--paired" in OS.get_cmdline_user_args(): assert(twins>40 and release)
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
