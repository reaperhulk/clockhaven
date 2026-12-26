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
	if "--air-film" in OS.get_cmdline_user_args():
		await air_film(s)
		return
	await sky_booking(panel.rollers)
	if "--booking-only" in OS.get_cmdline_user_args():
		report_captures()
		quit()
		return
	await sky_rescue(panel.rollers)
	if "--sky-only" in OS.get_cmdline_user_args():
		report_captures()
		quit()
		return
	await cast_orders(panel)
	if "--cast-only" in OS.get_cmdline_user_args():
		report_captures()
		quit()
		return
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
	await jack_bearings(panel)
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
	await bridge(s,panel)
	await bearings(s,panel)
	await airlift(s,panel)
	check_rigs(s)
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
	panel.compare_fork(s)
	assert(panel.fork_times.size()==2)
	for die in 2:
		for site in 2:
			var trial = s.simulation_copy()
			trial.twin_press = die==1
			assert(trial.plan_workshop(site))
			assert(is_equal_approx(panel.fork_times[die][site],trial.workshop_elapsed(site).y))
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
	assert(s.brass==cash-cost and s.overloaded() and s.speed==0)
	assert(s.jobs[6].has("flight") and not s.airlift_cost(3))
	game._process(.8)
	await capture("air-approach")
	assert(s.speed==0 and s.overloaded())
	game._process(.81)
	assert(s.speed>0 and s.jobs[6].airlift and not s.overloaded())
	key(KEY_ESCAPE)
	await capture("air-paid")
	# Restore the stalled configuration and try both quoted gear drops.
	for field in ["airlift","departure","seated_at"]: s.jobs[6].erase(field)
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
		assert(s.brass==0 and s.jobs[6].has("flight")==paid)
	print("PASS: counterweight restarts a stalled drum")

	key(KEY_K)
	settle()
	game.fly_to(3)
	settle()
	game.pitch = .38
	game.update_camera()
	var district = game.island.districts
	var weights = district.ballast[3]
	var frame = weights.get_parent()
	check_clearance(district,3)
	var height: float = frame.position.y
	game._process(.75)
	assert(frame.position.y<height and frame.position.y>0)
	await capture("weight-inbound")
	game._process(.45)
	await capture("weight-near")
	game._process(s.jobs[6].flight)
	assert(frame.position.y==0 and is_equal_approx(weights.position.y,.16))
	await capture("weight-contact")
	game._process(.48)
	assert(district.tenders[3].position.y>0 and frame.position.y==0)
	await capture("weight-return")
	game._process(1.)
	assert(not district.tenders.has(3))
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

# The pinion can turn at any phase during the descent. Compare the
# full swept cylinder with each projected edge of the moving castings.
func check_clearance(district,site: int):
	var dock: Node3D = district.docks[site]
	var shaft := Vector2.ZERO
	var radius := 0.
	if site==5:
		var pin = district.roof_pins[5]
		var axis: Vector3 = dock.to_local(pin.global_position)
		shaft = Vector2(axis.x,axis.z)
		for part in pin.find_children("*","MeshInstance3D",true,false):
			for v in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var offset: Vector3 = v
				radius = maxf(radius,Vector2(offset.x,offset.z).length())
		assert(radius>0 and shaft.length()>0)
	var blocks = district.ballast[site]
	var clearance := INF
	for part in [blocks,blocks.get_parent(),district.tenders[site]]:
		var arrays: Array = part.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for j in indices.size():
			var a := vertices[indices[j]]
			var b := vertices[indices[j-2 if j%3==2 else j+1]]
			var p := Geometry2D.get_closest_point_to_segment(shaft,Vector2(a.x,a.z),Vector2(b.x,b.z))
			clearance = minf(clearance,p.distance_to(shaft)-radius)
	assert(clearance>(.12 if site==5 else 2.62))
	print("Airlift clearance | site ",site," | ",clearance)

func check_rigs(s):
	for pair in [[4,3],[5,1],[5,3]]:
		var site: int = pair[0]
		s.jobs.clear()
		s.projects = [3,3,4,4,0] if site==5 else [3,3,0,0,0]
		s.projects[site-1] = pair[1]
		s.brass = 200000
		assert(s.invest(site,pair[1]) and s.airlift(site))
		game.island.populate(s)
		game._process(.25)
		check_clearance(game.island.districts,site)
		s.advance_offline(200.)
		game.island.sample_builds(s)
		assert(not game.island.districts.ballast and not game.island.districts.tenders)

# Render a fixed-rate clip with the same update path as play.
func air_film(s):
	s.levels = [3,2,3,1]
	s.projects = [3,3,2,0,0]
	s.brass = 20000
	s.shift(true)
	assert(s.invest(3,2,2))
	s.advance_offline(150)
	game.island.populate(s)
	game.fly_to(3)
	settle()
	game.pitch = .42
	game.zoom = 9.8
	game.update_camera()
	single_frame = true
	for frame in 120:
		if frame==18: assert(s.airlift(3))
		game._process(1./24.)
		if frame==54: assert(s.speed==0)
		if frame==58: assert(s.speed>0)
		await capture("air-%03d"%frame)
	report_captures()
	print("PASS: airlift film")
	quit()

func bridge(s,panel):
	var gears = panel.gears
	var cash: float = s.brass
	var p: Vector2 = gears.box(panel,game).position+Vector2(29,29)
	var tide: Vector2 = gears.socket(game,3)
	var cloud: Vector2 = gears.socket(game,4)
	s.brass = 11999
	pull(p,tide)
	assert(s.bridge_gears.is_empty() and s.brass==11999)
	s.brass = 15000
	click(p,true,false)
	assert(gears.slot==0)
	key(KEY_ESCAPE)
	click(cloud,false,false)
	assert(s.bridge_gears.is_empty() and s.brass==15000)
	tap(panel.MAP)
	p = gears.TRAY.position+Vector2(29,31)
	s.cut_gears(.6*TAU)
	await capture("bridge-tray")
	click(p,true,false)
	assert(gears.slot==0)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = tide
	game._input(motion)
	await capture("bridge")
	s.cut_gears(.1*TAU)
	click(tide,false,false)
	assert(s.bridge_gears==[3] and s.brass==11400)
	pull(p,cloud)
	assert(s.bridge_gears==[4] and s.brass==11400)
	s.cut_gears(2*TAU)
	await capture("bridge-ready")
	pull(p+Vector2(47,0),tide)
	assert(s.bridge_gears==[4,3] and s.brass==11400)
	s.bridge_gears.clear()
	s.brass = cash
	tap(panel.MAP)
	assert(panel.opened)

func jack_bearings(panel):
	var original = game.state
	var s = original.get_script().new()
	game.state = s
	s.muted = true
	s.levels = [4,1,3,1]
	s.projects = [3,3,0,0,0]
	game.island.populate(s)
	settle()
	var r = panel.rollers
	assert(r.visible_on_map(game) and r.ready(s) and s.lends_race())
	var source: Vector2 = r.TRAY.get_center()
	var tide: Vector2 = r.socket(game,3)
	var cloud: Vector2 = r.socket(game,4)
	var back: Vector2 = r.RETURN_JACK.get_center()
	await capture("loan-tray")
	s.brass = s.PROJECT_COSTS[2][0]
	assert(s.invest(3,0,1))
	var normal: float = r.finish(s,3,0)
	var loan: float = r.finish(s,3,3)
	assert(loan<normal)
	var torque: float = s.gravity()
	var speed: float = s.speed
	var cash: float = s.brass
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	click(source,true,false)
	motion.position = tide
	game._input(motion)
	await capture("loan-lift")
	click(tide,false,false)
	assert(s.jack_loan and s.bearing_site==3 and s.brass==cash)
	assert(s.gravity()==torque and s.speed==speed)
	settle()
	assert(game.island.jack_bushing.visible and not game.island.jack_bearing.visible)
	assert(game.island.districts.collar_site==3)
	var cfg := ConfigFile.new()
	var saved = s.simulation_copy()
	for k in s.SAVE_KEYS: cfg.set_value("town",k,saved.get(k))
	var loaded = s.get_script().new()
	loaded.restore_config(cfg,0.)
	assert(loaded.jack_loan and loaded.bearing_site==3 and is_equal_approx(s.drag(),loaded.drag()))
	loaded = loaded.simulation_copy()
	loaded.advance_offline(loan+.1)
	assert(loaded.projects[2]==1)
	var restored = loaded.simulation_copy()
	assert(restored.return_race())
	var regular: float = restored.branch_rate()
	assert(loaded.branch_rate()<regular)
	print("Jack | Tideforge ",normal," → ",loan," | idle brass/s ",regular," → ",loaded.branch_rate())
	# A pre-loan save already paid for its own bearings.
	cfg.erase_section_key("town","jack_loan")
	var legacy = s.get_script().new()
	legacy.restore_config(cfg,0.)
	assert(not legacy.jack_loan and legacy.fit_race(4) and not legacy.return_race())
	pull(source,cloud)
	assert(s.bearing_site==4 and s.jack_loan and s.jobs.has(6))
	click(source,true,false)
	motion.position = back
	game._input(motion)
	await capture("loan-return")
	click(back,false,false)
	assert(not s.jack_loan and not s.bearing_site and not game.island.districts.collar_site)
	settle()
	assert(game.island.jack_bearing.visible and not game.island.jack_bushing.visible)
	s.advance_offline(100.)
	s.brass = 10000
	assert(s.buy(1))
	var recut = s.simulation_copy()
	assert(recut.fit_race(3))
	recut.advance_offline(60.)
	assert(recut.levels[1]==2 and recut.bearing_site==3 and not recut.jack_loan and not recut.return_race())
	click(source,true,false)
	assert(r.held)
	s.advance_offline(60.)
	cash = s.brass
	click(tide,false,false)
	assert(s.levels[1]==2 and not s.bearing_site and s.brass==cash)
	game.state = original
	game.island.populate(original)
	settle()

func cast_orders(panel):
	var original = game.state
	var s = original.get_script().new()
	game.state = s
	s.muted = true
	s.levels = [3,4,2,1]
	s.projects = [3,3,0,0,0]
	game.island.populate(s)
	game.act("home")
	settle()
	game._process(10.)
	s.brass = 1000
	var r = panel.rollers
	assert(r.at_press(game) and game.island.cast_bearings.visible)
	await capture("cast-city")
	var spindle: Vector2 = game.screen_point(game.island.cast_bearings.global_position)
	assert(r.pickup(game,spindle))
	var wheel = game.island.works_pairs[2][0]
	var kit = game.island.cast_bearings
	assert(kit.rotation.is_equal_approx(wheel.rotation))
	assert(is_equal_approx(kit.position.y-wheel.position.y,.46*.21*.8))
	if output: assert(game.hud.pins.has("cast_race"))
	var src: Vector2 = game.hud.pins.get("cast_race",Rect2(spindle,Vector2.ZERO)).get_center()
	click(src,true,false)
	assert(r.held and r.from_press)
	await capture("cast-overview")
	var line = game.island.districts.lines[3]
	var dest: Vector2 = game.screen_point(line.wheels[1][0].global_position)
	assert(r.cast_drop(game,dest)==Vector2i(3,2))
	var move := InputEventMouseMotion.new()
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	move.position = dest
	game._input(move)
	await capture("cast-overdrive")
	key(KEY_ESCAPE)
	click(dest,false,false)
	assert(not s.bearing_site and not s.order and not s.jobs)
	await capture("cast-cancel")
	click(spindle,true,false)
	assert(s.stage(4,1))
	click(r.cast_box(game,3).position+Vector2(42,84),false,false)
	assert(not r.held and not s.bearing_site and s.order==4 and s.brass==1000)
	s.cancel_order()
	click(spindle,true,false)
	var yaw: float = game.yaw
	for i in 24:
		game.yaw = i*TAU/24
		game.update_camera()
		for site in [3,4]:
			var spot: Vector2 = r.cast_socket(game,site)
			assert(spot.y-48>r.cast_box(game,site).end.y)
			assert(r.cast_drop(game,spot)==Vector2i(site,0))
	game.yaw = yaw
	game.update_camera()
	key(KEY_ESCAPE)
	pull(spindle,dest)
	assert(s.bearing_site==3 and s.order==3 and s.ordered_slot==2 and s.brass==1000)
	assert(not game.island.cast_bearings.visible and game.island.districts.collar_site==3)
	await capture("cast-planned")
	for site in [3,4]:
		for pair in [1,2]:
			for paid in [false,true]:
				var trial = s.simulation_copy()
				trial.cancel_order()
				trial.bearing_site = 0
				trial.brass = trial.lift_price(site+3) if paid else 0
				game.state = trial
				game.island.sample_builds(trial)
				var t: float = r.cast_time(trial,site,pair,true)
				assert(t<r.cast_time(trial,site,pair,false))
				var box: Rect2 = r.cast_box(game,site)
				pull(spindle,box.position+Vector2(42,84+(pair-1)*43))
				assert(trial.bearing_site==site and not trial.brass)
				assert(trial.jobs.has(site+3) if paid else trial.order==site)
				trial.advance_offline(t-.01)
				assert(trial.jobs.has(site+3) and trial.couplings[site-1]==pair)
				trial.advance(.02)
				assert(trial.projects[site-1]==1)
	game.state = s
	s.cancel_order()
	s.bearing_site = 0
	game.island.sample_builds(s)
	pull(spindle,r.cast_socket(game,4))
	assert(s.bearing_site==4 and not s.order and not s.jobs and s.brass==1000)
	game.state = original
	game.island.populate(original)
	game.act("home")
	settle()
	print("PASS: cast bearings from the press to Tideforge Overdrive")

func sky_booking(r):
	var original = game.state
	var base = original.get_script().new()
	game.state = base
	base.muted = true
	base.levels = [3,2,3,1]
	base.projects = [3,3,0,0,0]
	game.island.populate(base)
	game.act("home")
	settle()
	game._process(10.)
	base.brass = 20
	assert(r.moored(game))
	await capture("ship-ready")
	var balloon: Vector2 = game.screen_point(game.island.ship.global_position)
	var pin: Vector2 = game.hud.pins.get("air_cargo",Rect2(balloon,Vector2.ZERO)).get_center()
	assert(r.cargo_hit(game,pin))
	click(pin,true,false)
	assert(r.held and r.booking.size()==2)
	await capture("ship-compare")
	pin = balloon
	assert(r.cargo_hit(game,pin))
	key(KEY_ESCAPE)
	click(pin,false)
	assert(not r.held and not base.order)
	var first: Vector2 = r.booking_cell(game,3,1,1).get_center()
	click(pin,true,false)
	base.shift(true)
	click(first,false)
	assert(not base.order)
	base.shift(false)
	var checks := 0
	for site in [3,4]:
		var limit: int = r.booking_limit(game,site)
		assert(limit==(3 if site==3 else 4))
		for fast in [false,true]:
			for pair in [1,2]:
				for paid in 2:
					for cash in [0,80000]:
						var s = base.simulation_copy()
						game.state = s
						s.brass = cash
						s.shift(fast)
						var quote: Dictionary = s.district_path(site,pair,limit,s.Supply.AIRSHIP if paid else s.Supply.NONE)
						var target: Vector2 = r.booking_cell(game,site,pair,paid).get_center()
						click(pin,true,false)
						assert(r.held and r.booking_drop(game,target)==Vector3i(site,pair,paid),str([site,pair,paid,fast,cash,r.held,r.booking,r.cargo_hit(game,pin)]))
						var event := InputEventMouseMotion.new()
						event.position = target
						event.button_mask = MOUSE_BUTTON_MASK_LEFT
						game._input(event)
						if site==3 and fast and pair==2 and cash==0: await capture("ship-plan-%d"%paid)
						click(target,false)
						assert(not r.held and s.brass==cash and s.jobs.is_empty())
						checks += 1
						if not is_finite(quote.finish):
							assert(not s.order and not s.district_run)
							continue
						assert(s.district_run==site and s.district_limit==limit and s.ordered_slot==pair)
						assert(s.district_delivery==(limit-1 if paid else -1))
						var cfg := ConfigFile.new()
						for k in s.SAVE_KEYS: cfg.set_value("town",k,s.get(k))
						var saved = original.get_script().new()
						var disk := ConfigFile.new()
						assert(disk.parse(cfg.encode_to_text())==OK)
						saved.restore_config(disk,0.)
						saved.advance_offline(quote.finish-.02)
						assert(saved.jobs.has(site+3) and saved.projects[site-1]==limit-1)
						assert(saved.jobs[site+3].get("airlift",false)==bool(paid))
						assert(is_equal_approx(saved.drum_capacity(site,pair),r.booking_capacity(s,site,pair,limit)))
						saved.advance(.04)
						assert(saved.projects[site-1]==limit and not saved.district_run)
						var elapsed := 0.
						var minted := 0.
						while s.projects[site-1]<limit and elapsed<quote.finish+.2:
							minted += s.advance(.1)
							elapsed += .1
						assert(absf(quote.finish-elapsed)<.101,str([site,pair,paid,fast,cash,quote,elapsed]))
						assert(absf(cash+minted-quote.price-s.brass)<.02,str([site,pair,paid,fast,cash,quote,minted,s.brass]))
	game.state = base
	var line = game.island.districts.lines[3]
	var gear: Vector2 = game.screen_point(line.wheels[0][0].global_position)
	pull(pin,gear)
	assert(base.district_run==3 and base.district_delivery==2 and base.ordered_slot==1)
	game.uncouple()
	assert(not base.order and not base.district_run and base.district_delivery<0 and base.brass==20)
	base.projects[2] = 2
	base.brass = 80000
	click(pin,true,false)
	assert(r.booking_drop(game,Vector2(gear.x,80))==Vector3i.ZERO)
	await capture("ship-last")
	click(first,false)
	assert(base.district_run==3 and base.district_delivery==2)
	game._process(.2)
	assert(base.jobs[6].freight_cost==1700 and base.district_delivery==-1)
	game._process(base.FLIGHT_TIME)
	assert(base.jobs[6].airlift)
	await capture("ship-lift")
	game.state = original
	game.island.populate(original)
	game.act("home")
	settle()
	print("PASS: ",checks," Skyport bookings, pricing, cancellation and live vs offline replay")

func sky_rescue(r):
	var original = game.state
	var s = original.get_script().new()
	game.state = s
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,2,0,0]
	s.brass = 20000
	s.shift(true)
	assert(s.invest(3,2,2))
	s.advance_offline(150)
	game.island.populate(s)
	game.act("home")
	settle()
	assert(s.overloaded() and not s.speed and r.moored(game))
	var price: int = s.airlift_cost(3)
	s.brass = price
	await capture("sky-stall")
	var balloon: Vector2 = game.screen_point(game.island.ship.global_position)
	assert(r.cargo_hit(game,balloon))
	if output: assert(game.hud.pins.has("air_cargo"))
	var pin: Vector2 = game.hud.pins.get("air_cargo",Rect2(balloon,Vector2.ZERO)).get_center()
	click(pin,true,false)
	assert(r.held and r.shipping)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = r.air_choice(r.air_socket(game,3),true).get_center()
	game._input(motion)
	await capture("sky-choices")
	var rows := [r.air_quote(game.hud,s,3,false),r.air_quote(game.hud,s,3,true)]
	assert(rows[0].finish>rows[1].finish and rows[0].funded<rows[1].funded)
	print("Tidal wheel | ",r.tradeoff(game.hud,rows,true))
	for paid in [false,true]:
		var quote: Dictionary = rows[int(paid)]
		var trial = s.simulation_copy()
		if paid: assert(trial.airlift(3))
		trial.shift(quote.fast)
		assert(trial.fit(3,quote.slot))
		trial.advance_offline(quote.finish-.01)
		assert(trial.jobs.has(6))
		trial.advance(.02)
		assert(not trial.jobs.has(6))
		trial.advance_offline(quote.funded-quote.finish-.02)
		assert(trial.brass<trial.lift_price(6))
		trial.advance(.02)
		assert(trial.brass>=trial.lift_price(6))
	key(KEY_ESCAPE)
	click(balloon,false,false)
	assert(s.brass==price and s.overloaded())
	var parallel = s.simulation_copy()
	parallel.brass = 20000
	parallel.projects[3] = 3
	assert(parallel.invest(4,3))
	game.state = parallel
	click(balloon,true,false)
	assert(r.held and r.manifest.size()==2)
	var initial: float = game.yaw
	for i in 24:
		game.yaw = i*TAU/24
		game.update_camera()
		var a: Vector2 = r.air_socket(game,3)
		var b: Vector2 = r.air_socket(game,4)
		assert(absf(a.x-b.x)>=296)
		for paid in [false,true]:
			assert(r.target(game,r.air_choice(a,paid).get_center())==3)
			assert(r.target(game,r.air_choice(b,paid).get_center())==4)
	game.yaw = initial
	game.update_camera()
	key(KEY_ESCAPE)
	game.fly_to(4)
	settle()
	assert(r.sling_ready(game))
	await capture("sky-trade")
	var bridge = game.island.districts.lines[4]
	var sling: Rect2 = r.sling_box(game)
	for point in [bridge.origin,bridge.ports[0],bridge.ports[1]]:
		assert(not sling.grow(48).has_point(game.screen_point(point)))
	parallel.couplings[3] = 0
	assert(not r.sling_ready(game))
	game.state = s
	game.act("home")
	settle()
	s.brass = 0
	var dest: Vector2 = r.air_socket(game,3)
	pull(balloon,r.air_choice(dest,false).get_center())
	assert(not s.overloaded() and s.couplings[2]==1 and not s.drive and not s.jobs[6].has("flight"))
	s.shift(true)
	assert(s.fit(3,2))
	assert(s.overloaded())
	game.fly_to(3)
	settle()
	s.brass = price
	assert(r.sling_ready(game))
	await capture("sky-sling")
	var here: Vector3 = game.focus
	var box: Rect2 = r.sling_box(game)
	assert(box.end.y==game.hud.torque_panel().end.y and box.position.y>=397)
	var hook: Vector2 = box.get_center()
	pull(hook,r.air_socket(game,3))
	assert(s.jobs[6].has("flight") and not s.brass and s.overloaded())
	assert(not r.sling_ready(game))
	game._process(.8)
	await capture("sky-flight")
	assert(not s.speed)
	game._process(.81)
	assert(s.jobs[6].airlift and s.speed>0 and game.focus==here and game.region==3)
	await capture("sky-restored")
	game.state = original
	game.island.populate(original)
	game.act("home")
	settle()
	print("PASS: free city regear and local counterweight delivery")
