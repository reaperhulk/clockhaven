extends SceneTree

func _initialize():
	call_deferred("play")

func play():
	# Only run with an isolated save directory.
	if FileAccess.file_exists("user://kingdom.cfg"):
		printerr("Use a fresh XDG_DATA_HOME for this test.")
		quit(1)
		return
	var game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var key := InputEventKey.new()
	key.keycode = KEY_F3
	key.pressed = true
	var panel = game.overlay
	assert(not panel.visible)
	game._input(key)
	assert(panel.visible)
	key.echo = true
	game._input(key)
	assert(panel.visible)
	key.echo = false
	panel.record(5000.0)
	for ms in range(1,241):
		panel.record(float(ms))
	panel.summarize()
	assert(panel.intervals.size() == 240 and panel.latest_ms == 240)
	assert(panel.median_ms == 120.5 and panel.p95_ms == 228)
	assert(is_equal_approx(panel.fps,1000.0/120.5))
	key.keycode = KEY_P
	game._input(key)
	assert(not panel.visible and not RenderingServer.frame_post_draw.is_connected(panel.sample))
	var s = game.state
	s.muted = true
	assert(not s.buy(0))
	for i in 6:
		game.act("wind")
	assert(s.brass == 12)
	game.act(0)
	assert(s.rate() > 0 and s.forecast(true) > s.forecast(false))
	game.act("inspect")
	assert(game.inspecting and game.camera.size < 7)
	game.act("drive")
	game.act("inspect")
	assert(not game.inspecting)
	assert(s.wind_value() == 1.5 and s.drive)
	assert(not s.buy(2))
	for i in [1,2,3]:
		game._process(3+s.cost(i)/s.forecast(s.drive))
		game.act(i)
		assert(s.levels[i] == 1)
	await process_frame
	assert(s.rate() > 0 and game.island.districts.stage == 3)
	assert(game.island.pairs[1][0].visible)
	game._process(15.0)
	var steady = s.forecast(true)
	# Check both the skip path and the last frame of the flyover.
	var before = s.brass
	game.act("tour")
	game._input(key)
	assert(panel.visible and panel.intervals.is_empty() and game.tour_time >= 0)
	game._input(key)
	game._process(1.0)
	assert(game.island.citadel.position.y < -7 and game.camera.h_offset == 0)
	assert(is_equal_approx(s.brass, before + steady))
	var skip := InputEventMouseButton.new()
	skip.pressed = true
	skip.button_index = MOUSE_BUTTON_LEFT
	game._input(skip)
	assert(game.tour_time < 0 and game.island.citadel.position.y == 0)
	assert(game.camera.h_offset > 0)
	game.act("tour")
	for i in range(9*game.route.size()):
		game._process(0.25)
	assert(game.tour_time < 0 and game.camera.size == game.overview())
	for site in game.island.sites:
		assert(is_zero_approx(site.position.y))
	var loaded = preload("res://kingdom.gd").new()
	loaded.restore()
	assert(loaded.levels == s.levels and loaded.drive)
	var cfg := ConfigFile.new()
	assert(cfg.load(s.SAVE) == OK)
	cfg.set_value("town","time",Time.get_unix_time_from_system()-86400)
	assert(cfg.save(s.SAVE) == OK)
	assert(is_equal_approx(loaded.restore(),28800*steady))
	var tower_id = game.island.sites[3].get_instance_id()
	s.brass = 100000.0
	for i in 3:
		for n in 4:
			game.act(i)
	assert(s.levels == [5,5,5,1] and game.island.districts.stage == 7)
	assert(game.island.sites[3].get_instance_id() == tower_id)
	game.act("hand")
	game._process(0.1)
	assert(game.island.pairs[0][0].visible)
	game.act("tour")
	game.act("home")
	game.act("rewind")
	game.act("no")
	assert(s.levels[3])
	game.act("rewind")
	game.act("yes")
	for i in 14:
		game._process(0.1)
	assert(game.island.districts.stage == 0 and s.speed == 0)
	assert(s.rewinds == 1 and s.rate() == 0 and s.wind_value() == 3)
	loaded.restore()
	assert(loaded.rewinds == 1 and loaded.levels == [0,0,0,0])
	print("PASS: performance overlay, winding, unlocks, production, saves, offline cap, tour, rewind")
	quit()
