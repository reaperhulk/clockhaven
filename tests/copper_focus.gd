extends "res://tests/rim.gd"

var folder := OS.get_environment("COPPER_SHOTS")

func focus_key():
	var event := InputEventKey.new()
	event.keycode = KEY_F
	event.pressed = true
	game._input(event)

func snapshot(name: String):
	if DisplayServer.get_name()=="headless": return
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	if folder:
		DirAccess.make_dir_recursive_absolute(folder)
		assert(root.get_texture().get_image().save_png(folder.path_join(name+".png"))==OK)

func inspect_pin(region: int, hz: int):
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,0]
	s.projects = [2,0,0,0,0] if region==1 else [3,2,0,0,0]
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.fly_to(region)
	settle()
	s.brass = s.pinion_price(region)-1
	assert(s.stage(region,1) and s.turn_rim(region,8)>0)
	game._process(0)
	game.stop_flight()
	game.pitch = .4
	game.yaw = PI
	game.update_camera()
	focus_key()
	assert(not game.roof_focused)
	s.brass += 1
	assert(game.early_pinion() and not game.pinion_clear())
	var origin: Dictionary = game.current_view()
	var name: String = s.REGIONS[region]+"-"+str(hz)
	await snapshot(name+"-hidden")
	if DisplayServer.get_name()=="headless":
		focus_key()
	else:
		assert(game.hud.hits.has("focus_roof"))
		var hit: Vector2 = game.hud.hits.focus_roof.get_center()
		button(hit,true)
		button(hit,false)
	assert(game.roof_focused and game.flight.is_running())
	settle()
	game._process(0)
	await snapshot(name+"-close")
	assert(game.pinion_clear() and game.pinion_radius()>60)
	var center: Vector2 = game.pinion_center()
	for step in 36:
		var point: Vector2 = center+Vector2.from_angle(step*TAU/36)*Vector2(1,game.view_sine)*game.pinion_radius()*.84
		assert(game.on_roof_pinion(point) and game.hud.target(point)=="rim")
	var pin: Node3D = game.island.districts.roof_pins[region]
	var grip := Vector3(0,.035 if region==1 else .053,.29)
	var p: Vector2 = game.screen_point(pin.to_global(grip))
	button(p,true)
	assert(game.turning_pinion)
	focus_key()
	assert(game.roof_focused and not game.flight.is_running())
	var travel: float = s.pinion_remaining(region)
	var before: float = s.shafts[region-1]
	game._process(1./hz)
	for step in range(2*hz):
		p = game.screen_point(pin.to_global(grip.rotated(Vector3.UP,2./hz)))
		move(p)
		game._process(1./hz)
		if not game.turning_pinion: break
		assert(p.distance_to(game.screen_point(pin.to_global(grip)))<.01)
	button(p,false)
	assert(is_equal_approx(s.shafts[region-1]-before,travel))
	await snapshot(name+"-seated")
	focus_key()
	settle()
	assert(not game.roof_focused and game.focus.is_equal_approx(origin.focus))
	assert(is_equal_approx(game.zoom,origin.zoom) and is_equal_approx(game.pitch,origin.pitch))
	assert(absf(angle_difference(game.yaw,origin.yaw))<.00001)

func run():
	for hz in [30,60,120]:
		for region in [1,2]:
			await run_case(region,hz)
	print("PASS: copper focus, full stroke and return")
	quit()

func run_case(region: int, hz: int):
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	await inspect_pin(region,hz)
	game.free()
