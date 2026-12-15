extends "res://tests/mill.gd"
## Use real keyboard and pointer events on a planned roof, including
## the case where payment changes a seated gear to a powered gear.
var folder := OS.get_environment("ROOF_VIEW_FILM")
var frames := 0
var cursor

func focus_key():
	var key := InputEventKey.new()
	key.keycode = KEY_F
	key.pressed = true
	game._input(key)

func sample(at: Vector2, down := false):
	game._process(1.0/24)
	if folder:
		game.hud.mouse = at
		cursor.show_at(at,down)
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(folder.path_join("%03d.jpg"%frames),0.97)==OK)
	frames += 1

func check_view(id: int):
	site = id
	game.state = State.new()
	var s = game.state
	s.muted = true
	s.levels = [1,0,0,0] if not site else [3,1,0,0]
	game.island.populate(s)
	game.act("home")
	game.hud.timer = 0
	game._process(0)
	assert(s.plan_workshop(site))
	game.island.sample_builds(s)
	if site:
		game.yaw += 0.21
		game.change_zoom(0.92)
	var at := Vector2(110,269)
	for i in 6:
		if folder and i: at = game.hud.hits["focus_roof"].get_center()
		await sample(at)
	var rendered := DisplayServer.get_name()!="headless"
	if rendered and not folder:
		await RenderingServer.frame_post_draw
		at = game.hud.hits["focus_roof"].get_center()
	var origin: Dictionary = game.current_view()
	print(s.NAMES[site]," diameter ",736.0/game.zoom," px")
	if rendered:
		assert(game.hud.target(at)=="focus_roof")
		button(at,true)
		button(at,false)
	else: focus_key()
	assert(game.flight and game.flight.is_running())
	if not folder: settle()
	for i in 36: await sample(at)
	assert(not game.flight.is_running() and 736.0/game.zoom>=160)
	assert(game.roof_focused)
	if rendered:
		if not folder: await RenderingServer.frame_post_draw
		assert(game.hud.hits.has("focus_roof"))
		assert(not game.hud.hits.focus_roof.intersects(game.hud.socket_area))
	var center: Vector2 = game.screen_point(game.socket_face(site))
	assert(center.distance_to(Vector2(640,400))<105)
	if site:
		var other: Vector2 = game.screen_point(game.island.works_pairs[0][1].global_position)
		assert(other.x-center.x>180 and other.x<800)
	for i in 12: await sample(at.lerp(grip(0),smoothstep(0,11,i)))
	button(grip(0),true)
	assert(game.seating==site)
	focus_key()
	assert(not game.flight.is_running())
	for i in 18:
		var p := grip(0.8*smoothstep(0,17,i))
		move(p)
		await sample(p,true)
		assert(game.screen_point(game.socket_face(site)).distance_to(center)<0.01)
	assert(absf(s.seated[site]-0.8)<0.0001)
	button(grip(0.8),false)
	s.brass = s.cost(site)
	for i in 10: await sample(grip(0.8))
	assert(s.jobs.has(site))
	focus_key()
	if not folder: settle()
	var rest := grip(0.8)
	for i in 36: await sample(rest)
	assert(game.automatic==origin.auto and not game.roof_focused)
	assert(game.focus.is_equal_approx(origin.focus) and is_equal_approx(game.zoom,origin.zoom))
	assert(absf(angle_difference(game.yaw,origin.yaw))<0.0001)
	focus_key()
	game.flight.custom_step(0.2)
	game.change_zoom(0.91)
	assert(not game.flight.is_valid() and not game.roof_focused)

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	if folder:
		DirAccess.make_dir_recursive_absolute(folder)
		cursor = preload("res://tests/pointer.gd").new()
		game.hud.add_child(cursor)
	for id in 2: await check_view(id)
	print("PASS: workshop roof focus, stable grip and return")
	quit()
