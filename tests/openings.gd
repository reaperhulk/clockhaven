extends "res://tests/inspection.gd"
## Keep the bridge head visible as the fork emerges. Sample the camera
## at fixed shaft positions, then check arrival against real motor loads.

func start_bridge(region: int):
	var map = game.island.districts
	map.deploying[region] = game.state.output_angle
	map.extend(region,0)
	game.act("home")
	game.fly_to(region,0,true)

func check_view(region: int):
	var map = game.island.districts
	start_bridge(region)
	var start: float = game.state.output_angle
	for angle in [0.56,0.82,0.95,1.08,1.20,1.32,1.55,1.85,2.28,2.8,3.23]:
		game.state.output_angle = start+angle/map.CAM_RATIO
		game._process(0)
		var p: Vector3 = map.lines[region].head.global_position
		var ray: Vector3 = game.camera.basis.z
		assert(Rect2(55,145,1170,535).has_point(game.screen_point(p)))
		assert(not obscured(game.island,p+ray*24,p+ray*0.45),
			"Drive head hidden in %s at cam angle %.2f" % [game.state.REGIONS[region],angle])
		if angle==0.95 or angle==1.85:
			var pose: Transform3D = game.camera.transform
			await capture("opening-%s-%.2f" % [game.state.REGIONS[region],angle])
			assert(pose.is_equal_approx(game.camera.transform))
	assert(not game.flight.is_running())

func check_arrival(region: int, fast: bool, shift: bool):
	var s = game.state
	var map = game.island.districts
	s.shift(fast)
	s.reserve = 1.0 if fast else 0.0
	s.speed = s.steady_speed(fast)
	start_bridge(region)
	var elapsed := 0.0
	var frame := 0
	while map.deploying.has(region):
		var dt: float = [1.0/30,1.0/60,1.0/144][frame%3]
		if shift and frame==45: s.shift(not fast)
		game._process(dt)
		elapsed += dt
		frame += 1
		assert(game.flight.is_running()==map.deploying.has(region))
		assert(elapsed<8)
	assert(map.docks[region].scale.is_equal_approx(Vector3.ONE))
	assert(game.focus.is_equal_approx(game.region_point(region).lerp(map.lines[region].origin,0.29)))
	print(s.REGIONS[region]," | fast ",fast," | shift ",shift," | seated %.3f s" % elapsed)

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	for region in [1,2,5]:
		match region:
			1: s.levels = [3,1,0,0]
			2:
				s.levels = [3,2,1,0]
				s.projects = [3,0,0,0,0]
			5:
				s.levels = [3,2,3,1]
				s.projects = [3,3,4,4,0]
		game.island.populate(s)
		game._process(4)
		await check_view(region)
		check_arrival(region,false,false)
		check_arrival(region,true,false)
		check_arrival(region,false,true)
		# Manual zoom releases the camera without stopping construction.
		start_bridge(region)
		game._process(0.6)
		game.change_zoom(0.85)
		var pose: Transform3D = game.camera.transform
		game._process(8)
		assert(not game.island.districts.deploying.has(region))
		assert(game.camera.transform.is_equal_approx(pose))
	print("PASS: opening sight lines, shaft-driven camera arrival and interrupted flights")
	quit()
