extends RefCounted
const F = preload("res://thaw.gd")
var train := preload("res://tests/silk.gd").new()
var pairs := []

func mesh(t):
	var b = t.map.ice
	var last = t.map.atlas.fixed.back()
	for g in b.chain:
		train.mesh(last,g,32,32)
		last = g
	train.mesh(last,b.wheels[F.GATE],32,32)
	if not pairs:
		for i in F.SIZE:
			for j in i:
				if F.adjacent(i,j): pairs.append([i,j])
	for pair in pairs: train.mesh(b.wheels[pair[0]],b.wheels[pair[1]],32,32)

func advance(t,dt: float):
	var b = t.map.ice
	var s = t.game.state
	var before := []
	var cold := []
	for i in F.SIZE:
		var w: Dictionary = b.works[i]
		before.append(w.joint.rotation.y-b.wheels[i].rotation.y)
		cold.append(w.joint.rotation.y)
	var order: Array = s.fleet.ice.order.duplicate()
	t.wait_for_drive(dt)
	mesh(t)
	for i in F.SIZE:
		var w: Dictionary = b.works[i]
		if i in order:
			assert(absf(angle_difference(before[i],w.joint.rotation.y-b.wheels[i].rotation.y))<.00002)
			assert(not w.ice.visible)
		elif i not in s.fleet.ice.order:
			assert(w.joint.rotation.y==cold[i] and w.ice.visible)

func continuity(s):
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	var angle: float = s.Honey.travel(s)
	var u := F.fraction(s)
	a.couplings[4] = 0
	a.advance_offline(600.)
	assert(a.Honey.travel(a)==angle and F.fraction(a)==u)
	a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a = s.get_script().new()
		a.restore(0.)
		assert(absf(F.fraction(a)-u)<.00001 and a.fleet.ice.cut)
	a.advance_offline(250.)
	for step in 1000: b.advance(.25)
	assert(not F.active(a) and a.fleet.ice.order==b.fleet.ice.order)
	assert(is_equal_approx(a.shafts[4],b.shafts[4]) and is_equal_approx(a.brass,b.brass))
	assert(absf(a.Honey.travel(a)-b.Honey.travel(b))<.00001)
	a.rewind()
	assert(not F.count(a) and not F.open(a))

func choose(s,fast: bool) -> Array:
	var path := []
	for k in 1+s.fleet.ice.links:
		var best := -1
		var cost := INF
		for j in F.SIZE:
			if not F.valid(s,path+[j]): continue
			if not fast: return [j]
			var value: float = F.thickness(j)+[0.,2.,3.][F.TYPES[j]]
			if value<cost:
				cost = value
				best = j
		if best<0: break
		path.append(best)
	return path

func tap(t,k: int):
	t.wait_for_drive(t.decision)
	var p: Vector2 = t.map.ice.button(k).get_center()
	t.pull(p,p)

func play(t):
	var b = t.map.ice
	var game = t.game
	var s = game.state
	var fast: bool = t.decision==1.
	var start: float = t.elapsed
	if fast:
		t.key(KEY_J)
		t.settle()
		t.wait_for_drive(1.8)
	else:
		t.visit(t.map.lathe.MAP.get_center())
		t.visit(t.map.garden.LINK.get_center())
		t.visit(t.map.hive.LINK.get_center())
		t.visit(t.map.arcade.LINK.get_center())
		t.visit(t.map.atlas.LINK.get_center())
		t.visit(b.LINK.get_center())
	assert(b.inside and F.open(s))
	assert(not F.launch(s,[]) and not F.launch(s,[2]) and not F.launch(s,[1,1]) and not F.launch(s,[1,5]))
	for i in F.SIZE:
		var target: Vector2 = b.fracture(game,i)
		assert(Rect2(34,124,714,540).has_point(target),str([i,target]))
		for j in F.SIZE:
			if i!=j: assert(target.distance_to(b.point(game,j))>52,str([i,j,target]))
	await t.capture("frost")
	t.key(KEY_F1)
	await t.capture("frost-help")
	t.key(KEY_ESCAPE)
	var f: Dictionary = s.fleet.ice
	if fast:
		tap(t,1)
		assert(f.links==2 and F.spare(s)==0 and not F.key(s,1,1))
	else:
		tap(t,0)
		assert(f.links==0)
	var checked := false
	var staged := false
	var first := true
	var midway := false
	for turn in F.SIZE:
		if F.count(s)==F.SIZE: break
		if fast and F.count(s)>=9 and f.links==2:
			tap(t,0)
			tap(t,3)
			assert(f.lining==2 and f.links==1)
		t.wait_for_drive(t.decision)
		var order := choose(s,fast)
		assert(order)
		var p: Vector2 = b.point(game,order[0])
		t.click(p,true,false)
		for i in order:
			p = b.point(game,i)
			t.move_to(p)
			advance(t,.4)
		assert(b.path==order,str([b.path,order]))
		if first and fast:
			t.move_to(b.point(game,order[-2]))
			assert(b.path==order.slice(0,-1))
			t.move_to(p)
			await t.capture("heat-route")
		first = false
		var at: float = s.Honey.travel(s)
		t.click(p,false,false)
		assert(F.active(s) and f.path==order and absf(s.Honey.travel(s)-at)<.00001)
		assert(not F.key(s,0,-1) and not F.split(s,order[0]))
		for j in 600:
			if not F.active(s): break
			if (fast or t.fieldwork) and F.can_cut(s):
				var id := F.current(s)
				advance(t,t.decision)
				if id!=F.current(s) or not F.can_cut(s): continue
				var u := F.fraction(s)
				var load := F.torque(s)
				var src: Vector2 = b.point(game,id)
				var dst: Vector2 = b.fracture(game,id)
				t.click(src,true,false)
				t.move_to(src.lerp(dst,.5))
				if f.cuts==14: await t.capture("seam")
				t.click(dst,false,false)
				assert(is_equal_approx(u,F.fraction(s)) and F.torque(s)<load and not F.split(s,id))
				if fast and not staged and F.count(s)>=4:
					var route := choose(s,true)
					var q: Vector2 = b.point(game,route[0])
					t.pull(q,q)
					assert(f.queue==[route[0]])
					t.pull(q,q)
					assert(f.queue.is_empty())
					t.click(q,true,false)
					for cell in route:
						q = b.point(game,cell)
						t.move_to(q)
						advance(t,.4)
					t.click(q,false,false)
					assert(f.queue==route and not F.launch(s,route))
					staged = true
					await t.capture("next-route")
				if fast and not checked and F.count(s)>=4:
					continuity(s)
					checked = true
			advance(t,.5)
		assert(not F.active(s))
		print("Frostmere ",F.count(s)," | ",snappedf(t.elapsed-start,.01))
		if F.count(s)>=14 and not midway:
			midway = true
			t.key(KEY_V)
			t.settle()
			await t.capture("thaw")
			t.key(KEY_V)
			t.settle()
	assert(F.count(s)==F.SIZE and not F.launch(s,[1]) and not F.key(s,1,-1))
	if fast: assert(staged and checked and f.cuts==30)
	var finish: float = t.elapsed
	if t.fieldwork: assert(f.cuts>0)
	assert(absf(finish-start-(694.8 if fast else (813.4 if t.fieldwork else 1219.3)))<15.)
	var low: float = s.North.trade(s)
	var index: float = s.Honey.travel(s)
	tap(t,6)
	assert(not s.Honey.shifting(s) and s.North.trade(s)>low)
	assert(s.Honey.travel(s)>index)
	advance(t,.32)
	tap(t,7)
	assert(s.Honey.shifting(s) and s.Honey.gear(s)==0)
	var old: float = s.Honey.travel(s)
	advance(t,.28)
	assert(s.Honey.travel(s)>old)
	t.key(KEY_V)
	t.settle()
	await t.capture("valley")
	if t.output: print("Frostmere | %d draw calls | %d primitives"%[RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Frostmere | %.2f seconds | %.2f cumulative | %d routes | %d cuts | %d contacts"%[finish-start,t.crown+finish,f.runs,f.cuts,pairs.size()+4])
