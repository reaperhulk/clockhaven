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
		if map.deploying.has(region):
			var title: String = game.hud.bridge_title(game.state)
			assert(title.ends_with("%d%%" % (100*angle/map.DOCK_SEATED)))
			assert(title.contains(game.state.REGIONS[region]))
			assert(ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x<=475)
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

# Start from the lens used before the unlock. Starting from the new
# overview masks a brief skyline flash during the first crossing.
func check_bench_sweep(region: int):
	var map = game.island.districts
	var s = game.state
	for roof in [-1,0,1]:
		game.act("home")
		if roof>=0:
			game.focus = game.socket_face(roof)
			game.zoom = 4.4
			game.pitch = 1.05
			game.yaw = game.island.sites[roof].rotation.y
		elif region==1:
			game.focus = Vector3.UP*0.2
			game.zoom = 13.7
		else:
			game.focus = Vector3(0,0.2,-1.55)
			game.pitch = 1.09
			game.zoom = 18.9
		game.update_camera()
		var start: float = s.output_angle
		map.deploying[region] = start
		map.extend(region,0)
		game.fly_to(region,0,true)
		var initial: float = game.zoom
		var previous: float = game.yaw
		var peak := 0.0
		var widest := initial
		for tick in range(1,156):
			s.output_angle = start+tick*0.01/map.CAM_RATIO
			game._process(0)
			var rate := absf(angle_difference(previous,game.yaw))/0.01
			peak = maxf(peak,rate)
			previous = game.yaw
			widest = maxf(widest,game.zoom)
			if tick>=56:
				var head: Vector2 = game.screen_point(map.lines[region].head.global_position)
				assert(Rect2(55,145,1170,535).has_point(head),"Bridge %d roof %d tick %d head %s"%[region,roof,tick,head])
			if initial<=14.6: assert(not game.north.dormant.is_visible_in_tree())
		assert(widest<=maxf(initial,14.6))
		if roof<0: assert(peak<1.1,"Sudden turn on the way to "+s.REGIONS[region])
		print(s.REGIONS[region]," | roof ",roof," | peak yaw ",peak," rad/cam rad | widest ",widest)
		s.output_angle = start+map.DOCK_SEATED/map.CAM_RATIO+0.001
		game._process(0)
		assert(not game.flight.is_running())

func bridge_button(point: Vector2, down: bool):
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = down
	game._input(event)

func check_early_grip(id: int):
	var docks = game.island.districts
	var line = docks.lines[id]
	var s = game.state
	start_bridge(id)
	var origin: float = s.output_angle
	s.output_angle = origin+1.9/docks.CAM_RATIO
	game._process(0)
	var hub: Vector2 = game.screen_point(line.origin)
	var gear: Vector2 = game.screen_point(line.ports[0])
	var pose: Transform3D = game.camera.transform
	bridge_button(hub,true)
	var drag := InputEventMouseMotion.new()
	drag.position = gear
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._input(drag)
	bridge_button(gear,false)
	assert(game.flight.is_running() and game.camera.transform==pose)
	# An intentional zoom releases the guided view, not the clutch.
	game.change_zoom(1.1)
	game._process(0)
	assert(not game.flight.is_running() and game.bridge_connecting())
	assert(game.hud.bridge_title(s).ends_with("59%"))
	await capture("connecting-"+str(id))
	hub = game.screen_point(line.origin)
	gear = game.screen_point(line.ports[0])
	var cost: int = s.PROJECT_COSTS[id-1][0]
	for cash in [0,cost]:
		s.brass = cash
		for code in [KEY_1,KEY_2]:
			var key := InputEventKey.new()
			key.keycode = code
			key.pressed = true
			game._input(key)
		for from in [hub,gear]:
			bridge_button(from,true)
			assert(not game.connected_drag and not game.dragging)
			bridge_button(gear if from==hub else hub,false)
		assert(s.brass==cash and s.jobs.is_empty() and not s.order and not s.couplings[id-1])
	# A press begun during deployment cannot buy a lift on release.
	bridge_button(hub,true)
	s.output_angle = origin+(docks.DOCK_SEATED+0.01)/docks.CAM_RATIO
	game._process(0)
	bridge_button(gear,false)
	assert(not game.bridge_connecting() and s.brass==cost and s.jobs.is_empty())
	s.brass = 0
	bridge_button(hub,true)
	assert(game.connected_drag==id)
	bridge_button(gear,false)
	assert(s.order==id)
	game.uncouple()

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

# A visit used to spend 1.27 seconds pulling back to the very same
# overview and waiting there. Measure visible travel before settling.
func check_visits(hz: int):
	var dt := 1.0/hz
	var longest := 0.0
	var response := 0.0
	var worst := 0.0
	for id in range(1,6):
		game.act("home")
		var target: Vector3 = game.region_point(id)
		var start: Vector2 = game.screen_point(target)
		var previous := start
		var distance := 0.0
		var elapsed := 0.0
		var latency := 0.0
		game.act("visit"+str(id))
		var trip: Tween = game.flight
		while game.flight.is_running():
			if elapsed==dt:
				game.act("visit"+str(id))
				assert(game.flight==trip)
			game.flight.custom_step(dt)
			game._process(0)
			var p: Vector2 = game.screen_point(target)
			elapsed += dt
			if latency==0 and p.distance_to(start)>1: latency = elapsed
			distance += previous.distance_to(p)
			previous = p
			assert(elapsed<1.1)
		assert(latency>0 and latency<=0.09)
		response = maxf(response,latency)
		longest = maxf(longest,elapsed)
		worst = maxf(worst,distance/start.distance_to(previous))
		var pose: Transform3D = game.camera.transform
		game.act("visit"+str(id))
		assert(game.flight==trip and not game.flight.is_running())
		assert(game.camera.transform.is_equal_approx(pose))
	print("District visits | %d Hz | response %.3f s | longest %.3f s | path ratio %.3f" % [hz,response,longest,worst])
	assert(worst<1.4)
	for id in [3,4,3,5]:
		var yaw: float = game.yaw
		var travel := 0.0
		game.act("visit"+str(id))
		while game.flight.is_running():
			var prior: float = game.yaw
			game.flight.custom_step(dt)
			travel += absf(angle_difference(prior,game.yaw))
		assert(absf(travel-absf(angle_difference(yaw,game.yaw)))<0.0001)
	# A zoom during the approach must release the camera immediately.
	game.act("visit3")
	game.flight.custom_step(0.23)
	game._process(0)
	game.change_zoom(0.9)
	var interrupted: Transform3D = game.camera.transform
	game._process(0.2)
	assert(not game.flight.is_running() and game.camera.transform.is_equal_approx(interrupted))
	game.act("visit3")
	assert(game.flight.is_running())
	game.flight.custom_step(3)
	assert(game.district_framed and not game.flight.is_running())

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

# Exercise all five crossings together. A stopped drive must hold the
# exact tint, and a large final step must return the original materials.
func check_bridge_color():
	var map = game.island.districts
	var start: float = game.state.output_angle
	var saved := {}
	for i in range(1,6):
		map.deploying[i] = start
		var line = map.lines[i]
		var parts := [map.pinions[i],line.head,map.hinges[2*i-2],line.arms[0],map.drives[i].rim]
		for node in parts:
			var part = node.find_children("*","MeshInstance3D",true,false).front()
			saved[part] = part.material_override
	map.deploy(start+map.DOCK_SEATED*0.5/map.CAM_RATIO)
	for i in range(1,6):
		var coat = map.bridge_finishes[i]
		assert(is_equal_approx(coat.travel,0.5))
		for part in coat.originals:
			assert(not map.lines[i].winder.is_ancestor_of(part))
			for layer in map.lifts[i]: assert(not layer[0].is_ancestor_of(part))
		for socket in map.sockets:
			if map.docks[i].is_ancestor_of(socket): assert(coat.originals.has(socket))
	for part in saved:
		assert(saved[part]!=part.material_override)
		if part.material_override is ShaderMaterial:
			assert(is_equal_approx(part.material_override.get_shader_parameter("saturation"),0.5))
	map.deploy(start+map.DOCK_SEATED*0.5/map.CAM_RATIO)
	for coat in map.bridge_finishes.values(): assert(is_equal_approx(coat.travel,0.5))
	map.deploy(start+map.DOCK_SEATED*2/map.CAM_RATIO)
	assert(map.bridge_finishes.is_empty() and map.deploying.is_empty())
	for part in saved: assert(saved[part]==part.material_override)

func check_district_zoom():
	game.act("home")
	game.change_zoom(20.0/game.zoom)
	game._process(0)
	var frozen = game.north.dormant
	assert(frozen.is_visible_in_tree() and frozen.reveal==1.0)
	game.fly_to(1)
	game._process(0)
	assert(frozen.is_visible_in_tree() and frozen.reveal==1.0)
	var previous := 1.0
	while game.flight.is_running():
		game.flight.custom_step(1.0/60)
		game._process(0)
		var amount: float = frozen.reveal if frozen.is_visible_in_tree() else 0.0
		assert(amount<=previous and previous-amount<0.12)
		previous = amount
	assert(previous==0.0)
	game.change_zoom(17.0/game.zoom)
	game._process(0)
	assert(game.region==1 and frozen.is_visible_in_tree() and is_equal_approx(frozen.reveal,0.5))
	game.change_zoom(999)
	game._process(0)
	game.change_zoom(1.1)
	assert(game.north.browsing and game.region==0 and frozen.reveal==1.0)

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
		if region in [1,2]: check_bench_sweep(region)
		await check_view(region)
		await check_early_grip(region)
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
	for hz in [30,60,144]: check_visits(hz)
	check_landing([5,5,5,1],[3,3,4,4,4])
	check_bridge_color()
	check_district_zoom()
	print("PASS: tour landings, opening sight lines, shaft-driven camera arrival and interrupted flights")
	quit()
