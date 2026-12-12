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
	var s = game.state
	s.muted = true
	assert(not s.buy(0))
	for i in 6:
		game.act("wind")
	assert(s.brass == 12)
	game.act(0)
	assert(s.rate() == 1)
	game.act("drive")
	assert(s.wind_value() == 1.5 and s.rate() == 2)
	assert(not s.buy(2))
	for i in [1,2,3]:
		game._process(s.cost(i)/s.rate())
		game.act(i)
		assert(s.levels[i] == 1)
	await process_frame
	assert(s.rate() == 220)
	# Check both the skip path and the last frame of the flyover.
	var before = s.brass
	game.act("tour")
	game._process(1.0)
	assert(game.island.citadel.position.y < -7 and game.camera.h_offset == 0)
	assert(is_equal_approx(s.brass, before + 220))
	var skip := InputEventMouseButton.new()
	skip.pressed = true
	skip.button_index = MOUSE_BUTTON_LEFT
	game._input(skip)
	assert(game.tour_time < 0 and game.island.citadel.position.y == 0)
	assert(game.camera.h_offset > 0)
	game.act("tour")
	for i in 46:
		game._process(0.25)
	assert(game.tour_time < 0 and game.camera.size == 14)
	for site in game.island.sites:
		assert(is_zero_approx(site.position.y))
	var loaded = preload("res://kingdom.gd").new()
	loaded.restore()
	assert(loaded.levels == s.levels and loaded.drive)
	var cfg := ConfigFile.new()
	assert(cfg.load(s.SAVE) == OK)
	cfg.set_value("town","time",Time.get_unix_time_from_system()-86400)
	assert(cfg.save(s.SAVE) == OK)
	assert(loaded.restore() == 28800*220)
	game.act("rewind")
	game.act("no")
	assert(s.levels[3])
	game.act("rewind")
	game.act("yes")
	for i in 14:
		game._process(0.1)
	assert(s.rewinds == 1 and s.rate() == 0 and s.wind_value() == 3)
	loaded.restore()
	assert(loaded.rewinds == 1 and loaded.levels == [0,0,0,0])
	print("PASS: winding, unlocks, production, saves, offline cap, tour, rewind")
	quit()
