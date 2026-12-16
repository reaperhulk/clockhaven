extends "res://tests/north_input.gd"

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	map = game.north
	const Bench = preload("res://benchmark.gd")
	Bench.prepare_stage(game,"complete")
	Bench.prepare_stage(game,"northreach")
	var s = game.state
	s.muted = true
	s.brass = 500000
	for town in map.Tram.ROUTES:
		s.north.fill(3)
		var dest: int = N.SUPPLIES[town]
		s.north[dest] = 1 if dest%2 else 2
		s.north[9] = 0
		s.couplings[4] = 1
		s.drive = false
		s.speed = s.steady_speed(false)
		s.reserve = 0.
		map.selected = town
		map.frame(game,true,true)
		settle()
		var line = map.sites[town].tram
		var base: Vector2 = map.freight_point(game,town,false)
		var dock: Vector2 = map.freight_point(game,town,true)
		pull(base,dock)
		assert(s.freight.has(town))
		var remaining: float = s.freight_seconds(town)
		game._process(remaining-.7)
		await capture("approach%d"%town)
		game._process(.8)
		assert(s.delivered(town) and map.following)
		await capture("locked%d"%town)
		pull(dock,base)
		assert(not s.returning(town))
		assert(map.freight_neighbor(s)==dest)
		visit_neighbor(dest)
		assert(map.detail and not map.following)
		await capture("supply%d"%town)
		visit_neighbor(town)
		assert(map.following)
		key(KEY_X)
		key(KEY_2)
		game._process(3.)
		print(town," rpm ",line.rpm(s))
		assert(line.rpm(s)>=line.RETURN_RPM)
		await capture("ready%d"%town)
		pull(dock,base.lerp(dock,.5))
		assert(not s.returning(town))
		pull(map.freight_tag(dock).get_center(),map.freight_tag(base).get_center())
		assert(s.returning(town) and s.pending_trips()==1 and not line.recall(s))
		var back: Dictionary = s.freight[town].back
		var cart: Node3D = line.loads[back.cart]
		assert(map.freight_neighbor(s)==dest)
		check_markers(town,dest)
		var copy = s.simulation_copy()
		for phase in [0.,.5,1.]:
			copy.shafts[4] = lerpf(back.departure,back.arrival,phase)
			map.sync(copy)
			assert(absf(cart.position.z-lerpf(line.span+line.R,-line.R,phase))<.001)
		map.sync(s)
		if OS.get_environment("FREIGHT_TEST_SAVES"):
			assert(s.save_game()==OK)
			var restored = s.get_script().new()
			restored.restore(0)
			assert(restored.returning(town))
			restored.advance_offline(90.)
			assert(restored.freight[town].back.paid)
		var paused = s.simulation_copy()
		paused.couplings[4] = 0
		assert(is_inf(paused.freight_seconds(town,true)))
		paused.advance(60)
		assert(paused.returning(town))
		var rapid: float = map.delivery_time(s,town,true)
		if town==3:
			key(KEY_1)
			assert(line.rpm(s)<line.RETURN_RPM)
		if town==3: check_funding(s,town,dest)
		var eta: float = map.delivery_time(s,town,true)
		assert(eta>0 and is_finite(eta) and s.freight_seconds(town)==0.)
		if town==3: assert(eta>rapid)
		var bulk = s.simulation_copy()
		var control = s.simulation_copy()
		control.freight[town].erase("back")
		var shown := false
		var frames := 0
		var dt: float = 1./[30.,60.,120.,24.][s.deliveries()-1]
		while s.returning(town) and frames<4000:
			game._process(dt)
			frames += 1
			if not shown and s.shafts[4]>(back.departure+back.arrival)*.5:
				var left: float = map.delivery_time(s,town,true)
				assert(absf(left+frames*dt-eta)<.01)
				await capture("empty%d"%town)
				assert(not line.payload or not line.payload.visible)
				shown = true
		print(town," return ",frames*dt," s | predicted ",eta," s")
		assert(absf(eta-frames*dt)<dt and s.freight_seconds(town,true)==0.)
		assert(shown and back.paid and s.pending_trips()==0 and not line.recall(s))
		game._process(1.)
		bulk.advance_offline(frames*dt+1.)
		control.advance_offline(frames*dt+1.)
		assert(absf(s.brass-bulk.brass)<.001)
		assert(absf(bulk.brass-control.brass-line.fare()*.5)<.001)
		assert(s.delivered(town) and N.weight_price(s,dest)==0)
		map.sync(s)
		await capture("paid%d"%town)
		var visit: Vector2 = map.freight_sign(game,dest).get_center() if town%2 else dock
		click(visit,true,false)
		click(visit,false,false)
		settle()
		assert(map.selected==dest and not map.following and map.freight_neighbor(s)<0)
	assert(s.deliveries()==4 and s.completed_returns()==4)
	var old: float = s.permanent()
	assert(is_equal_approx(s.rewind_gain(),3.2))
	s.rewind()
	assert(is_equal_approx(s.permanent(),old+3.2))
	if OS.get_environment("FREIGHT_TEST_SAVES"):
		assert(s.save_game()==OK)
		var after = s.get_script().new()
		after.restore(0)
		assert(after.banked_returns==4 and is_equal_approx(after.permanent(),s.permanent()))
	assert(s.freight.is_empty())
	print("PASS: empty carriers")
	quit()

func visit_neighbor(i: int):
	assert(map.freight_neighbor(game.state)==i)
	var p := Vector2(map.freight_sign(game,i).get_center())
	click(p,true,false)
	click(p,false,false)
	settle()
	assert(map.selected==i)

# Arrange a plan just before the empty carrier arrives. Only its rebate
# can start the lift in this interval. Check both sides of the crossing.
func check_funding(source,town: int,dest: int):
	var s = source.simulation_copy()
	var target: float = s.freight[town].back.arrival
	while target-s.shafts[4]>.1: s.advance(.01)
	s.brass = N.price(s,dest)-N.rebate(town)
	assert(N.start(s,dest) and s.north_left==0)
	var bulk = s.simulation_copy()
	var frames := 0
	while s.returning(town) and frames<1000:
		assert(s.north_left==0)
		s.advance(.001)
		frames += 1
	assert(s.north_left>0)
	s.advance(.2)
	bulk.advance_offline(frames*.001+.2)
	assert(absf(s.brass-bulk.brass)<.001 and absf(s.north_left-bulk.north_left)<.00001)

# Sweep a whole cart spacing before pickup and both half-loop journeys.
# Check clearance independently against the actual HUD primitives.
func check_markers(town: int,dest: int):
	var line = map.sites[town].tram
	var sign: Rect2 = map.freight_sign(game,dest)
	var spacing: float = line.length/line.loads.size()
	var hidden := 0
	var overlaps := 0
	var closest := INF
	for back in [false,true]:
		var target: Vector2 = map.freight_point(game,town,not back)
		var begin: float = line.span+PI*line.R*.5 if back else line.length-PI*line.R*.5
		for step in 801:
			var distance := lerpf(-spacing,line.length*.5,step/800.)
			var d: float = fposmod(begin+N.direction_at(town)*distance,line.length)
			var local: Vector3 = line.sample(d)
			var gap := minf(local.z,line.span-local.z)
			var height := .27
			if not back and distance>0: height += .265*smoothstep(line.CLEAR,line.CLEAR+line.RISE,gap)
			var cart: Vector2 = game.screen_point(line.root.to_global(local+Vector3.UP*height))
			var tag: Rect2 = map.freight_tag(cart)
			if tag.intersects(sign) or sign.grow(19).has_point(cart): overlaps += 1
			assert(Rect2(0,90,1280,607).encloses(tag),str(town," ",back," ",tag))
			if map.dock_visibility(cart,target)==0:
				hidden += 1
				continue
			var stem := Geometry2D.get_closest_point_to_segment(target,tag.get_center(),cart)
			var clear := minf(stem.distance_to(target)-2.5,cart.distance_to(target)-18.5)
			var delta := (target-tag.get_center()).abs()-tag.size*.5
			clear = minf(clear,delta.max(Vector2.ZERO).length()-1.)
			closest = minf(closest,clear-31.5)
	print(town," | 1602 positions | ",overlaps," sign collisions | ",hidden," rings hidden | min gap ",closest)
	assert(closest>0 and hidden>0 and hidden<801 and overlaps==0)
