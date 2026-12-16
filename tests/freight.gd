extends "res://tests/north_input.gd"

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	map = game.north
	const Bench = preload("res://benchmark.gd")
	Bench.prepare_stage(game,"complete")
	Bench.prepare_stage(game,"northreach")
	s.brass = 150000
	for i in map.Tram.ROUTES:
		map.frame(game,false)
		settle()
		var dock: Vector2 = map.freight_point(game,i,true)
		print("Dock ",i," ",dock)
		assert(map.pick(game,dock).y==i)
		click(dock,true,false)
		click(dock,false,false)
		settle()
		assert(map.following and map.selected==i)
		var line = map.sites[i].tram
		var base: Vector2 = map.freight_point(game,i,false)
		dock = map.freight_point(game,i,true)
		print("Delivery ",base," to ",dock)
		await capture("offer%d"%i)
		pull(base,base.lerp(dock,.4))
		assert(not s.freight.has(i))
		var balance: float = s.brass
		s.brass = 0
		pull(base,dock)
		assert(not s.freight.has(i))
		s.brass = balance
		if i%2:
			pull(map.freight_tag(base).get_center(),map.freight_tag(dock).get_center())
		else:
			pull(base,dock)
		assert(s.freight.has(i) and s.brass==balance-line.fare())
		assert(not line.dispatch(s))
		var trip: Dictionary = s.freight[i]
		var cart = line.loads[trip.cart]
		for step in [0.,.5,1.]:
			s.shafts[4] = lerpf(trip.departure,trip.arrival,step)
			map.sync(s)
			assert(s.delivered(i)==(step==1.))
			assert(absf(cart.position.z-lerpf(-line.R,line.span+line.R,step))<.001)
			if step==.5:
				await capture("cargo%d"%i)
				var paused = s.simulation_copy()
				paused.couplings[4] = 0
				paused.advance(60)
				assert(not paused.delivered(i))
				if not OS.get_environment("FREIGHT_TEST_SAVES"): continue
				assert(s.save_game()==OK)
				var loaded = s.get_script().new()
				loaded.restore(0)
				assert(loaded.freight[i].cart==trip.cart and not loaded.delivered(i))
				loaded.advance(300)
				assert(loaded.delivered(i))
	assert(s.deliveries()==4 and is_equal_approx(s.rewind_gain(),2.8))
	var expected: float = s.permanent()+s.rewind_gain()
	s.rewind()
	assert(s.freight.is_empty() and is_equal_approx(s.permanent(),expected))
	print("PASS: freight dispatch")
	quit()
