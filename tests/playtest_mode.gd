extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var state = preload("res://kingdom.gd").new()
	if FileAccess.file_exists(state.SAVE) or FileAccess.file_exists("user://display.cfg"):
		printerr("Use a fresh XDG_DATA_HOME for this test.")
		quit(1)
		return
	state.levels = [2,0,0,0]
	state.brass = 500.0
	state.muted = true
	assert(state.buy(1))
	assert(state.save_game() == OK)
	assert(change_scene_to_file("res://main.tscn") == OK)
	await scene_changed
	assert(current_scene.state.jobs.has(1))
	current_scene.act("display")
	var settings = current_scene.display
	settings.store("choice",2)
	for i in [0,1,2]:
		current_scene.overlay.record(42.0)
		current_scene.act("aa"+str(i))
		assert(settings.opened and root.msaa_3d==settings.SAMPLES[i])
		assert(current_scene.overlay.intervals.is_empty())
	var cfg := ConfigFile.new()
	assert(cfg.load(settings.FILE)==OK)
	assert(cfg.get_value("display","choice")==2 and cfg.get_value("display","samples")==2)
	root.msaa_3d = Viewport.MSAA_DISABLED
	current_scene.act("playtest")
	await scene_changed
	assert(root.msaa_3d==Viewport.MSAA_4X)
	var game = current_scene
	var saved := FileAccess.get_file_as_bytes(state.SAVE)
	assert(game.playtest and game.state.brass == 0 and game.state.jobs.is_empty())
	game.state.muted = true
	for i in 6: game.act("wind")
	game.act(0)
	game._process(9.0)
	game.save()
	assert(game.splits.has("Gearmill") and game.state.levels[0] == 1)
	assert(FileAccess.get_file_as_bytes(state.SAVE) == saved)
	game.act("display")
	game.act("playtest")
	await scene_changed
	assert(not current_scene.playtest and current_scene.state.levels[0] == 2)
	assert(current_scene.state.jobs.has(1) and current_scene.state.brass >= 444.0)
	print("PASS: playtest clock, splits, save isolation, resuming construction")
	quit()
