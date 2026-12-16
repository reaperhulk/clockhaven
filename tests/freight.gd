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
		s.north.fill(3)
		s.north[9] = 0
		s.north[N.SUPPLIES[i]] = 1 if N.SUPPLIES[i]%2 else 2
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
		check_supply(s,i)
		var cart = line.loads[trip.cart]
		for step in [0.,.5,1.]:
			s.shafts[4] = lerpf(trip.departure,trip.arrival,step)
			map.sync(s)
			assert(s.delivered(i)==(step==1.))
			assert(absf(cart.position.z-lerpf(-line.R,line.span+line.R,step))<.001)
			if step==.5:
				await capture("cargo%d"%i)
				if i==3:
					map.selected = N.SUPPLIES[i]
					map.frame(game,true)
					settle()
					await capture("incoming")
					map.selected = i
					map.frame(game,true,true)
					settle()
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
				assert(N.weight_price(loaded,N.SUPPLIES[i])==0)
	assert(s.deliveries()==4 and is_equal_approx(s.rewind_gain(),2.8))
	await fit_supplies(s)
	var expected: float = s.permanent()+s.rewind_gain()
	s.rewind()
	assert(s.freight.is_empty() and is_equal_approx(s.permanent(),expected))
	print("PASS: freight dispatch")
	quit()

func check_supply(s, source: int):
	var target: int = N.SUPPLIES[source]
	var stage := 1 if target%2 else 2
	var trial = s.simulation_copy()
	trial.north[target] = stage
	trial.drive = false
	trial.couplings[4] = 1
	var base := N.price(trial,target)
	var full := base+N.weight_cost(target)
	assert(N.weight_price(trial,target)>0 and N.needs_weight(trial,target))
	trial.shafts[4] = trial.freight[source].arrival-.1
	var trip: float = trial.freight_seconds(source)
	for balance in [0,base,full-1,full]:
		trial.brass = balance
		var copy = trial.simulation_copy()
		var quote = trial.lift_quote(target,true)
		for key in trial.SAVE_KEYS: assert(trial.get(key)==copy.get(key))
		assert(is_finite(quote.ready) and is_finite(quote.seconds))
		if balance==base: assert(absf(quote.ready-trip)<.00001)
		if balance==full: assert(quote.ready==0)
		if quote.ready>0:
			copy.advance(quote.ready-.00001)
			assert(not N.start(copy,target,true))
			copy.advance(.00002)
		var before: float = copy.brass
		var cost := base if copy.delivered(source) else full
		assert(N.start(copy,target,true) and is_equal_approx(before-copy.brass,cost))
		assert(not N.needs_weight(copy,target))
		copy.advance(quote.seconds-quote.ready-.001)
		assert(copy.north[target]==stage)
		copy.advance(.002)
		assert(copy.north[target]==stage+1)
	# A delivered part also works before learning the local recipe.
	if target in [5,6]:
		trial.north[2 if target==5 else 1] = 0
		assert(not N.can_balance(trial,target))
		trial.advance_offline(trip+.01)
		assert(N.can_balance(trial,target))
		trial.brass = base
		assert(N.start(trial,target,true) and trial.brass==0)

func fit_supplies(s):
	for source in N.SUPPLIES:
		var i: int = N.SUPPLIES[source]
		s.north.fill(3)
		s.north[9] = 0
		s.north[i] = 1 if i%2 else 2
		map.selected = source
		map.frame(game,true,true)
		settle()
		map.hint_age = 0
		await capture("delivered%d"%source)
		var dock: Vector2 = map.freight_point(game,source,true)
		var visit: Vector2 = map.freight_tag(dock).get_center() if i%2 else dock
		click(visit,true,false)
		click(visit,false,false)
		settle()
		print("Visit ",source," -> ",i," at ",visit," selected ",map.selected," following ",map.following," detail ",map.detail)
		assert(map.detail and not map.following and map.selected==i)
		var pin: Vector2 = map.grip_point(game,i)
		s.brass = N.price(s,i)
		await capture("weight%d"%i)
		pull(pin,pin-Vector2(118,0))
		assert(N.balanced(s,i) and s.brass==0 and s.north_site==i)
		s.advance(180)
		game._process(0.01)
		assert(s.north_site==-1)
	print("PASS: four delivered weights, live forecasts and fit gestures")
