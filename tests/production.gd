extends "res://tests/north_input.gd"

func tap(box: Rect2):
	click(box.get_center(),true,false)
	click(box.get_center(),false,false)

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	map = game.north
	var s = game.state
	var panel = game.hud.production
	s.muted = true
	s.levels = [1,0,0,0]
	game.island.populate(s)
	game._process(1)
	await try_dies(s,panel)
	await cams(s,panel)
	s.levels = [2,0,0,0]
	game.island.populate(s)
	game._process(4)
	tap(panel.CITY)
	assert(panel.opened)
	await capture("city")
	for i in 4:
		var before: float = s.brass
		var quote: Vector2 = s.press_forecast(i>=2,i%2==1)
		tap(panel.cell(i))
		assert(s.drive==(i%2==1) and s.twin_press==(i>=2) and s.brass==before)
		var angle: float = s.output_angle
		var batch: float = s.yield_per_turn()
		s.advance_offline(30)
		print(i," | ",quote," | actual ",s.rate())
		assert(is_equal_approx(quote.x,s.rate()))
		assert(is_equal_approx(quote.y,s.speed*s.ratio(s.drive)*60/TAU))
		assert(is_equal_approx(s.brass-before,batch*(s.output_angle-angle)/TAU))
		assert(s.simulation_copy().twin_press==s.twin_press)
	assert(s.press_forecast(true,true).x>s.press_forecast(false,true).x)
	assert(s.press_forecast(true,true).y<s.press_forecast(false,true).y)
	s.brass = 39
	var restored = s.get_script().new()
	var cfg := ConfigFile.new()
	for field in s.SAVE_KEYS: cfg.set_value("town",field,s.get(field))
	restored.restore_config(cfg,0.)
	assert(restored.twin_press)
	cfg.erase_section_key("town","twin_press")
	restored.restore_config(cfg,0.)
	assert(not restored.twin_press)
	game.hud.mouse = panel.row(0).get_center()
	await capture("invest")
	var p: Vector2 = panel.row(0).position+Vector2(30,22)
	var price: int = s.cost(0)
	var cash: float = s.brass
	pull(p,p+Vector2(26,0))
	assert(s.brass==cash and not s.jobs)
	pull(p,p+Vector2(160,0))
	assert(s.brass==cash-price and s.jobs.has(0))
	var quick: float = panel.completion(s,0,false,true)
	var rich: float = panel.completion(s,0,true,true)
	print("Gearmill 3 | single ",quick," s | twin ",rich," s")
	assert(quick<rich)
	tap(panel.CITY)
	await select_die(panel,false,"die-lift")
	assert(not s.twin_press and not panel.opened)
	await select_die(panel,true)
	tap(panel.CITY)
	panel.forecasts(game,0)
	assert(panel.balances[3]>panel.balances[1] and panel.following[1]==38)
	var copy = s.simulation_copy()
	copy.advance_offline(rich-.02)
	assert(copy.jobs.has(0))
	copy.advance_offline(.04)
	assert(copy.levels[0]==3 and absf(panel.balances[3]-copy.brass)<.25)
	await capture("lift")
	s.advance_offline(120)
	tap(panel.CITY)
	tap(panel.KEY_CITY)
	assert(s.queued_winds==1)
	game._process(15)
	key(KEY_K)
	settle()
	assert(map.browsing and not s.complete(5))
	var pos: Vector3 = game.focus
	key(KEY_SPACE)
	assert(s.queued_winds==1)
	tap(panel.KEY_MAP)
	assert(s.queued_winds==2)
	tap(panel.MAP)
	tap(panel.FILL)
	assert(s.queued_winds==6 and not s.wind_slots())
	game._process(1)
	assert(map.browsing and s.reserve>0 and pos==game.focus)
	await capture("map")
	key(KEY_ESCAPE)
	assert(map.browsing and not panel.opened)
	await capture("wind")
	# All three optional ranks compete with a district on the wide map.
	s.levels = [3,2,3,1]
	s.projects = [3,3,0,0,0]
	s.brass = 4910
	game.island.populate(s)
	settle()
	tap(panel.MAP)
	assert(panel.upgrades(s)==[0,1,2])
	await capture("district")
	pull(p,p+Vector2(160,0))
	assert(s.jobs.has(0) and s.brass<s.PROJECT_COSTS[2][0] and map.browsing)
	assert(not s.invest(3,0))
	s.advance_offline(80)
	assert(s.levels[0]==4 and s.invest(3,0))
	settle()
	assert(panel.active_id(game)==6)
	await capture("district-lift")
	var active: float = panel.completion(s,6,s.twin_press,s.drive)
	assert(is_finite(active))
	var future = s.simulation_copy()
	future.advance_offline(active+.05)
	assert(future.projects[2]==1)
	await bearings(s,panel)
	await airlift(s,panel)
	report_captures()
	print("PASS: production")
	quit()

func bearings(s,panel):
	var r = panel.rollers
	var cost: int = s.RACE_PRICE
	var trial = s.simulation_copy()
	trial.jobs.clear()
	trial.brass = cost
	assert(not trial.fit_race(5) and not trial.fit_race(2))
	var normal: float = r.finish(trial,3,0)
	var saving: float = r.finish(trial,3,3)
	print("Spend first | ",normal," s vs ",saving," s")
	assert(normal<saving)
	trial.brass -= 1
	assert(not trial.fit_race(3) and not trial.bearing_site)
	var box: Rect2 = r.box(panel.extent(s))
	var a: Vector2 = box.get_center()
	var tide: Vector2 = r.socket(game,3)
	var cloud: Vector2 = r.socket(game,4)
	var cash: float = s.brass
	click(a,true,false)
	game.abort_drag()
	click(tide,false,false)
	assert(not r.held and s.brass==cash)
	pull(a,Vector2(20,20))
	click(a,true,false)
	assert(r.held)
	key(KEY_ESCAPE)
	click(tide,false,false)
	assert(not s.bearing_site and s.brass==cash)
	var eta: float = r.finish(s,3,3)
	assert(eta<r.finish(s,3,0))
	var v: float = s.speed
	var shaft: float = s.shafts[2]
	var torque: float = s.lift_torque(6,false)
	var load: float = s.lift_torque(6)-torque
	click(a,true,false)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = tide
	game._input(motion)
	await capture("bearing-targets")
	click(tide,false,false)
	assert(s.bearing_site==3 and s.brass==cash-cost)
	assert(s.speed==v and s.shafts[2]==shaft)
	assert(s.lift_torque(6,false)==torque)
	assert(is_equal_approx(s.lift_torque(6)-torque,load*.5))
	assert(game.island.districts.collar_site==3)
	var copy = s.simulation_copy()
	copy.advance_offline(eta-.03)
	assert(copy.jobs.has(6))
	copy.advance_offline(.06)
	assert(not copy.jobs.has(6))
	await capture("bearing-fitted")
	tap(panel.MAP)
	assert(not panel.opened)
	await capture("bearing-tray")
	pull(r.TRAY.get_center(),cloud)
	assert(s.bearing_site==4 and s.brass==cash-cost and game.island.districts.collar_site==4)
	assert(is_equal_approx(s.lift_torque(6)-torque,load))
	assert(not s.fit_race(4))
	print("Floodgates | ",r.finish(s,3,0)," s vs ",eta," s")
	assert(s.invest(4,0,2))
	settle()
	click(r.TRAY.get_center(),true,false)
	game._input(motion)
	await capture("bearing-parallel")
	key(KEY_ESCAPE)
	click(tide,false,false)
	assert(s.bearing_site==4)
	var both = s.simulation_copy()
	var high: float = both.drag()
	assert(both.fit_race(3) and both.drag()>high)
	both.shift(false)
	assert(is_equal_approx(both.hoist_speed(3,1),both.steady_speed(false)*both.ratio(false)*both.gearing(1)))
	var saved := ConfigFile.new()
	for field in both.SAVE_KEYS: saved.set_value("town",field,both.get(field))
	var decoded := ConfigFile.new()
	assert(decoded.parse(saved.encode_to_text())==OK)
	var loaded = s.get_script().new()
	loaded.restore_config(decoded,0.)
	assert(loaded.bearing_site==3)
	loaded.advance_offline(120)
	for tick in 480: both.advance(.25)
	assert(is_equal_approx(both.shafts[2],loaded.shafts[2]) and is_equal_approx(both.brass,loaded.brass))
	loaded.rewind()
	assert(not loaded.bearing_site)
	var heavy = s.simulation_copy()
	heavy.jobs.clear()
	heavy.projects = [3,3,4,4,3]
	heavy.brass = 100000
	assert(heavy.invest(5,3,2))
	var weight: float = heavy.gravity()
	var friction: float = heavy.drag()
	assert(heavy.fit_race(5))
	assert(heavy.gravity()==weight and heavy.drag()<friction)
	assert(not r.ready(heavy))
	heavy.shift(false)
	heavy.fit(5,1)
	heavy.advance_offline(300)
	assert(heavy.complete(5) and not r.unlocked(heavy))
	key(KEY_K)
	settle()
	game.fly_to(4)
	settle()
	await capture("bearing-close")
	# Cast locally with the airship still moored. The bearing tray
	# must be usable with an empty wallet, including on the city map.
	s.bearing_site = 0
	s.levels = [3,4,2,1]
	s.jobs.clear()
	s.brass = 0
	game.island.populate(s)
	key(KEY_K)
	settle()
	assert(r.visible_on_map(game) and r.ready(s))
	await capture("cast-tray")
	s.brass = 0
	click(r.TRAY.get_center(),true,false)
	motion.position = r.socket(game,4)
	game._input(motion)
	click(motion.position,false,false)
	assert(s.bearing_site==4 and s.brass==0 and game.island.districts.collar_site==4)
	print("PASS: bearing transfer")

func select_die(panel,twin: bool,shot := "",cancel := false):
	var start: Vector2 = panel.CITY.get_center()
	click(start,true,false)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = start+Vector2(0,30)
	game._input(motion)
	assert(panel.selecting())
	motion.position = panel.choice(twin).get_center()
	game._input(motion)
	if shot: await capture(shot)
	if cancel: key(KEY_ESCAPE)
	click(motion.position,false)
	assert(not panel.selecting())

func try_dies(s,panel):
	var angle: float = s.output_angle
	var cash: float = s.brass
	var speed: float = s.speed
	await select_die(panel,true,"die-first",true)
	assert(not s.twin_press and not panel.opened)
	await select_die(panel,true)
	assert(s.twin_press and s.output_angle==angle and s.brass==cash and s.speed==speed)
	assert(s.press_forecast(true,s.drive).x>s.press_forecast(false,s.drive).x)
	await select_die(panel,false)
	assert(not s.twin_press)
	for fast in [false,true]:
		var durations := []
		for twin in [false,true]:
			var trial = s.simulation_copy()
			trial.shift(fast)
			trial.twin_press = twin
			assert(trial.plan_workshop(0))
			var eta: Vector2 = trial.simulation_copy().workshop_elapsed(0)
			durations.append(eta.y)
			if not twin: continue
			# Give the player 150 ms to react to the payment.
			trial.advance(eta.x+.15)
			assert(trial.jobs.has(0))
			trial.twin_press = false
			var switched: float = eta.x+.15+trial.workshop_elapsed(0).y
			print("Gearmill 2 | Speed ",fast," | Single / Twin ",durations," | Twin to Single ",switched)
			assert(switched<durations.min())

func choose_cam(panel,cam: int,shot := ""):
	var start: Vector2 = panel.CITY.get_center()
	click(start,true,false)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = start+Vector2(0,30)
	game._input(motion)
	assert(panel.selecting())
	motion.position = panel.cam_box(cam).get_center()
	game._input(motion)
	panel.forecasts(game,panel.active_id(game))
	if shot: await capture(shot)
	click(motion.position,false)
	assert(game.state.press_cam==cam and not panel.selecting())

func cams(s,panel):
	assert(not s.set_press_cam(1))
	s.levels = [2,1,0,0]
	s.brass = 0
	game.island.populate(s)
	game._process(.1)
	await choose_cam(panel,2,"cam-idle")
	panel.compare_fork(s)
	assert(panel.fork_times.size()==5)
	for site in 2:
		var route = s.simulation_copy()
		assert(route.plan_workshop(site))
		assert(is_equal_approx(panel.fork_times[3][site],route.workshop_elapsed(site).y))
	assert(s.twin_press and s.plan_workshop(0))
	var payment: float = s.funding_seconds(s.drive)
	game._process(payment+.15)
	assert(s.jobs.has(0) and s.twin_press and s.press_limit()==27)
	await choose_cam(panel,3,"cam-build")
	assert(s.press_limit()==41)
	var forecast: float = panel.times[6]
	var left: float = panel.balances[6]
	var copy = s.simulation_copy()
	copy.advance_offline(forecast-.02)
	assert(copy.jobs.has(0) and not copy.twin_press)
	copy.advance_offline(.04)
	assert(copy.twin_press and not copy.jobs and absf(copy.brass-left)<.4)
	await choose_cam(panel,1)
	assert(not s.twin_press)
	await select_die(panel,false)
	assert(not s.press_cam and not s.twin_press)
	s.advance_offline(60)
	s.levels = [2,0,0,0]
	s.brass = 0

func airlift(s,panel):
	var r = panel.rollers
	s.levels = [3,2,3,1]
	s.projects = [3,3,2,0,0]
	s.bearing_site = 0
	s.reserve = 0
	s.brass = 20000
	s.shift(true)
	assert(s.invest(3,2,2))
	s.advance_offline(150)
	assert(s.overloaded() and s.speed==0)
	game.island.populate(s)
	settle()
	assert(map.browsing and r.air_visible(s))
	await capture("airlift")
	var cost: int = s.airlift_cost(3)
	var cash: float = s.brass
	var a: Vector2 = r.AIR_TRAY.get_center()
	var b: Vector2 = r.air_socket(game,3)
	pull(a,Vector2(20,20))
	click(a,true,false)
	assert(r.held and r.shipping)
	key(KEY_ESCAPE)
	click(b,false,false)
	assert(s.brass==cash and s.overloaded())
	tap(panel.MAP)
	assert(panel.opened)
	var tray: Rect2 = r.air_box(panel.extent(s))
	await capture("air-panel")
	click(tray.get_center(),true,false)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = b
	game._input(motion)
	assert(r.held and r.shipping)
	await capture("air-quote")
	click(b,false,false)
	assert(s.brass==cash-cost and not s.overloaded() and s.speed==0)
	assert(s.jobs[6].airlift and not s.airlift_cost(3))
	game._process(.1)
	assert(s.speed>0)
	key(KEY_ESCAPE)
	await capture("air-paid")
	# Restore the stalled configuration and try both quoted gear drops.
	s.jobs[6].erase("airlift")
	s.speed = 0
	s.brass = 0
	for paid in [false,true]:
		if paid: s.brass = cost
		s.shift(true)
		assert(s.fit(3,2))
		assert(s.overloaded())
		click(a,true,false)
		motion.position = r.air_choice(b,paid).get_center()
		game._input(motion)
		await capture("air-tune" if paid else "air-free")
		click(motion.position,false,false)
		assert(not s.drive and s.couplings[2]==1 and not s.overloaded())
		assert(s.brass==0 and s.jobs[6].has("airlift")==paid)
	print("PASS: counterweight restarts a stalled drum")

	key(KEY_K)
	settle()
	game.fly_to(3)
	settle()
	var weights = game.island.districts.ballast[3]
	var start: float = weights.position.y
	await capture("weight-start")
	game._process(10.)
	assert(weights.position.y<start)
	await capture("weight-late")
	game.pitch = .34
	game.update_camera()
	await capture("weight-side")
	game._process(120.)
	assert(not game.island.districts.ballast and not s.jobs)
