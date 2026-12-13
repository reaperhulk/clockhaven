extends "res://tests/inspection.gd"
## Keep the bridge head visible as the fork emerges. Sample the camera
## at fixed shaft positions, then check arrival against real motor loads.

func start_bridge(region: int, source := 0):
	var map = game.island.districts
	map.deploying[region] = game.state.output_angle
	map.extend(region,0)
	game.act("home")
	if source:
		game.fly_to(source)
		game.flight.custom_step(5)
	game.fly_to(region,0,true)

func check_view(region: int):
	var map = game.island.districts
	start_bridge(region)
	var start: float = game.state.output_angle
	# The taller belfry crosses the northern sight line at the end of
	# the pullback. Sample the whole transition to the bridge close-up.
	var samples := [0.56,0.82,0.95,1.08,1.20,1.32,1.55,1.85,2.28,2.8,3.23]
	if region==5:
		for i in range(58,96,2):
			if i!=82: samples.append(i/100.0)
		samples.sort()
	for angle in samples:
		game.state.output_angle = start+angle/map.CAM_RATIO
		game._process(0)
		var p: Vector3 = map.lines[region].head.global_position
		var ray: Vector3 = game.camera.basis.z
		assert(Rect2(55,145,1170,535).has_point(game.screen_point(p)))
		assert(not obscured(game.island,p+ray*24,p+ray*0.45),
			"Drive head hidden in %s at cam angle %.2f" % [game.state.REGIONS[region],angle])
		if angle==0.95 or angle==1.85 or (region==5 and angle==0.56):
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

# Finishing either outer district can trigger the same northern reveal.
# Accumulate yaw through the entire path so a spin that returns to its
# initial bearing cannot pass the check.
func check_turn(source: int):
	var s = game.state
	s.shift(true)
	s.reserve = 5.0
	s.speed = s.steady_speed(true)
	start_bridge(5,source)
	var turn := 0.0
	var frames := 0
	while game.flight.is_running():
		var previous: float = game.yaw
		game._process(1.0/60)
		turn += absf(angle_difference(previous,game.yaw))
		frames += 1
		assert(frames<480)
	print(s.REGIONS[source]," to Meridian | yaw %.1f degrees" % rad_to_deg(turn))
	assert(turn<PI/6)

func check_landing(levels: Array, projects: Array, finish_mill := false):
	game.state.levels = levels
	game.state.projects = projects
	game.island.populate(game.state)
	game.act("home")
	game.act("tour")
	var dt := 1.0/120
	game._process((game.route.size()-1)*2.25-dt)
	var eye: Vector3 = game.camera.basis.z
	var key := Vector3(0,0.23,4.34)
	var previous: Vector2 = game.screen_point(key)
	if finish_mill:
		game.state.projects[0] = 3
		game.island.populate(game.state)
	game._process(dt*1.01)
	assert(game.tour_time<0)
	assert(eye.angle_to(game.camera.basis.z)<0.001)
	assert(previous.distance_to(game.screen_point(key))<0.2)
	if finish_mill:
		assert(game.flight.is_running())
		game.flight.custom_step(2)
	assert(game.automatic and is_equal_approx(game.pitch,game.overview_pitch()))

# Fixed simulation steps for a half-speed 30 fps inspection clip.
func record_pickup():
	assert(output and DisplayServer.get_name()!="headless")
	var s = game.state
	s.levels = [3,1,0,0]
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.automatic = false
	game.hud.hide()
	var map = game.island.districts
	var line = map.lines[1]
	map.deploying[1] = s.output_angle
	map.extend(1,0)
	for i in 192:
		game._process(1.0/60)
		var t := smoothstep(22,163,i)
		game.focus = line.origin-Vector3.UP*lerpf(0.84,0.5,t)+line.axis*(1.46*t-0.13)
		game.zoom = lerpf(3.2,4.85,t)
		game.pitch = lerpf(0.38,0.92,t)
		game.yaw = -1.22+1.35*smoothstep(0,184,i)
		game.update_camera()
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(output.path_join("%03d.jpg"%i),0.986)==OK)
	assert(map.deploying.is_empty())
	print("PASS: 192 pickup frames")

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	if "--record-pickup" in OS.get_cmdline_user_args():
		await record_pickup()
		quit()
		return
	check_landing([0,0,0,0],[0,0,0,0,0])
	check_landing([3,2,0,0],[0,0,0,0,0])
	check_landing([3,2,0,0],[2,0,0,0,0],true)
	check_landing([3,2,0,0],[3,0,0,0,0])
	s.projects = [0,0,0,0,0]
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
	check_turn(3)
	check_turn(4)
	check_landing([5,5,5,1],[3,3,4,4,4])
	print("PASS: tour landings, opening sight lines, shaft-driven camera arrival and interrupted flights")
	quit()
