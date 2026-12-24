extends "res://tests/north_input.gd"

func replay(s, site: int, fast: bool) -> float:
	var trial = s.simulation_copy()
	trial.shift(fast)
	var elapsed := 0.
	for id in [site,2]:
		assert(trial.buy(id) or trial.plan_workshop(id))
		while trial.planned_job()>=0 or trial.jobs:
			trial.advance(.05)
			elapsed += .05
			assert(elapsed<120.)
	assert(trial.region_open(2))
	return elapsed

func quotes(s):
	assert(s.dock_routes() and not s.available(2))
	var worst := 0.
	for bank in [0,76,104,410]:
		for cam in [-1,0,1,2,3]:
			var trial = s.simulation_copy()
			trial.brass = bank
			if cam<=0: trial.twin_press = cam==-1
			else:
				assert(trial.set_press_cam(cam))
				trial.queued_winds = 2
			for fast in [false,true]:
				var pair := Vector2.ZERO
				for site in 2:
					pair[site] = trial.dock_quote(site,fast)
					var actual := replay(trial,site,fast)
					worst = maxf(worst,absf(pair[site]-actual))
				if cam==0 and bank in [0,410]:
					print("Dock seconds | brass ",bank," speed ",fast," mill / press ",pair)
					assert((pair.x<pair.y)==(fast or bank==410))
	assert(worst<.11,str(worst))
	print("80 dock routes | worst error ",worst)

func payment(s):
	# A parallel press can still supply a planned dock. Once paid,
	# the purchase price stays fixed for the reserve cam and saves.
	for paid in [false,true]:
		var trial = s.simulation_copy()
		trial.levels[0] = 4
		trial.brass = 494 if paid else 104
		assert(trial.buy(1))
		if paid: assert(trial.buy(2))
		else: assert(trial.plan_workshop(2))
		var cfg := ConfigFile.new()
		for k in trial.SAVE_KEYS: cfg.set_value("town",k,trial.get(k))
		var loaded = trial.get_script().new()
		loaded.restore_config(cfg,0.)
		if paid:
			assert(loaded.jobs[2].price==390)
		else:
			loaded.advance_offline(12.)
			assert(loaded.levels[1]==2 and loaded.order_price()==300)
		loaded.advance_offline(90.)
		assert(loaded.region_open(2) and not loaded.separate_bearing())

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	map = game.north
	for site in 2:
		var s = preload("res://kingdom.gd").new()
		game.state = s
		s.muted = true
		s.levels = [3,1,0,0]
		s.projects[0] = 3
		s.brass = 0.
		if not site:
			quotes(s)
			payment(s)
		game.island.populate(s)
		game.fly_to(0)
		settle()
		await capture("choice"+str(site))
		if output:
			assert(game.hud.pins.has(0) and game.hud.pins.has(1))
			assert(game.hud.workshop_area.has_area())
			for i in 2: assert(not game.hud.workshop_area.intersects(game.hud.pins[i]))
		var start: Vector2 = game.screen_point(game.bench_source())
		var stop: Vector2 = game.screen_point(game.mount_point(site))
		pull(start,stop)
		assert(s.workshop_order==site)
		game._process(25.)
		assert(s.return_site()==2 and s.available(2))
		assert(s.cost(2)==(390 if not site else 300))
		await capture("ready"+str(site))
		assert(s.buy(2) or s.plan_workshop(2))
		game._process(45.)
		assert(s.region_open(2) and s.cost(2)==555)
		assert(s.next_goal().contains("Starwatch"))
		assert(game.island.jack_bearing.visible==(site==0))
		await capture("dock"+str(site))
		if not site:
			var before: float = s.branch_rate()
			assert(s.buy(1) or s.plan_workshop(1))
			game._process(30.)
			assert(not game.island.jack_bearing.visible and s.branch_rate()>before)
	report_captures()
	print("PASS: dock routes, projected costs and both physical sockets")
	quit()
