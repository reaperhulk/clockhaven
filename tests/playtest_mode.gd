extends SceneTree

func _initialize():
	call_deferred("run")

func check_gaps(game):
	var s = preload("res://kingdom.gd").new()
	var gaps = game.gaps
	s.levels = [2,0,0,0]
	assert(s.plan_workshop(1))
	gaps.sample(0,gaps.context(s))
	gaps.interrupt(9999)
	assert(gaps.first.is_empty())
	gaps.sample(12000,gaps.context(s))
	gaps.sample(22000,gaps.context(s))
	assert(gaps.first=="Saving for Brassworks 1" and gaps.first_at==12000)
	s.brass = 38
	assert(s.buy(1))
	gaps.sample(24000,gaps.context(s))
	gaps.sample(39000,"")
	gaps.sample(85000,"")
	var report: String = gaps.report(game)
	assert(report.contains("First gap at 00:12"))
	assert(report.contains("12.0 s  Saving for Brassworks 1"))
	assert(report.contains("15.0 s  Building Brassworks 1"))
	assert(report.find("15.0 s")<report.find("12.0 s"))
	assert(gaps.longest.size()==2)
	s.levels = [3,2,3,1]
	s.jobs.clear()
	s.projects = [3,3,0,0,0]
	s.brass = 5000
	assert(s.invest(3,0) and s.uncouple(3))
	assert(s.stage(4,1))
	assert(gaps.context(s)=="Saving for Sky docks + Disconnected Floodgates")
	s.cancel_order()
	s.jobs.clear()
	s.projects = [3,3,4,4,4]
	s.north_site = 0
	assert(gaps.context(s)=="Saving for Dawn Gate Link")
	s.north_left = 2.0
	s.couplings[4] = 1
	assert(gaps.context(s)=="Building Dawn Gate Link")
	game.gaps = preload("res://playtest_gaps.gd").new()
	game._process(0)
	var move := InputEventMouseMotion.new()
	game._input(move)
	assert(not game.gaps.activity.is_empty())
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._input(move)
	assert(game.gaps.activity.is_empty())
	game._process(0)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	game._process(0)
	assert(game.gaps.activity.is_empty())
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	game._process(0)
	assert(not game.gaps.activity.is_empty())

func opening_scene(state):
	var game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	game.state = state
	root.add_child(game)
	game.set_process(false)
	game._process(0)
	return game

func check_opening_resume():
	var s = preload("res://kingdom.gd").new()
	s.muted = true
	var game = opening_scene(s)
	for i in 6: game.act("wind")
	game._process(1)
	# Fit from a custom camera, then shift partway down the cam.
	game.change_zoom(0.85)
	game.yaw = 0.46
	game.update_camera()
	game.act(0)
	game._process(0.45)
	game.act("shift")
	game._process(0.12)
	assert(game.starter_flight and s.progress(0)>0)
	assert(s.save_game()==OK)
	var cfg := ConfigFile.new()
	assert(cfg.load(s.SAVE)==OK)
	var stamp: float = cfg.get_value("town","time")
	var elapsed := 0.0
	for away in [0.0,0.25,1.75,4.0]:
		game._process(away-elapsed)
		elapsed = away
		var restored = preload("res://kingdom.gd").new()
		restored.restore(stamp+away)
		var resumed = opening_scene(restored)
		assert(resumed.starter_flight==game.starter_flight)
		assert(resumed.starter_flight==(away<4))
		assert(absf(resumed.zoom-game.zoom)<0.00001)
		assert(resumed.camera.global_transform.is_equal_approx(game.camera.global_transform))
		assert(resumed.island.deck.global_transform.is_equal_approx(game.island.deck.global_transform))
		assert(absf(resumed.island.motion-game.island.motion)<0.00001)
		for i in 4:
			var wheel = resumed.island.flank_wheels[i]
			var reference = game.island.flank_wheels[i]
			assert(wheel.is_visible_in_tree()==reference.is_visible_in_tree())
			if wheel.is_visible_in_tree(): assert(wheel.global_transform.is_equal_approx(reference.global_transform))
		if not away:
			resumed.change_zoom(0.9)
			assert(not resumed.starter_flight and not restored.jobs[0].has("camera_origin"))
		resumed.free()
	game.free()
	print("Opening | camera and shaft match at reload and after offline travel")

func run():
	var state = preload("res://kingdom.gd").new()
	if FileAccess.file_exists(state.SAVE) or FileAccess.file_exists("user://display.cfg"):
		printerr("Use a fresh XDG_DATA_HOME for this test.")
		quit(1)
		return
	check_opening_resume()
	# A partial turn is held even when quitting between ratchet clicks.
	assert(state.turn_crank(0.65)==0)
	assert(state.turn_crank(-0.4)==0)
	assert(state.save_game()==OK)
	var resumed = preload("res://kingdom.gd").new()
	resumed.restore()
	assert(is_equal_approx(resumed.crank,0.25) and is_equal_approx(resumed.stroke,0.65))
	assert(is_equal_approx(resumed.input_angle,1.30) and resumed.brass==0)
	assert(resumed.turn_crank(0.4)==0 and is_equal_approx(resumed.stroke,0.65))
	assert(resumed.turn_crank(state.CLICK-0.65)==1 and resumed.brass==2)
	assert(resumed.stroke==0)
	# Freeze the offline clock to verify the exact saved position first.
	resumed.levels[0] = 1
	assert(resumed.queue_wind() and resumed.queue_wind())
	resumed.advance(0.04)
	assert(resumed.save_game()==OK)
	var frozen := ConfigFile.new()
	assert(frozen.load(resumed.SAVE)==OK)
	frozen.set_value("town","time",Time.get_unix_time_from_system()+60)
	assert(frozen.save(resumed.SAVE)==OK)
	var pending = preload("res://kingdom.gd").new()
	pending.restore()
	assert(pending.queued_winds==2 and pending.reserve==0)
	assert(is_equal_approx(pending.stroke,resumed.stroke))
	resumed.advance(1)
	pending.advance_offline(1)
	assert(pending.queued_winds==0 and is_equal_approx(pending.reserve,resumed.reserve))
	assert(is_equal_approx(pending.input_angle,resumed.input_angle))
	state.levels = [3,2,3,1]
	state.brass = 5500.0
	state.muted = true
	# A paused winch cannot complete while the test is changing scenes,
	# even when offline catch-up spans several seconds on slow machines.
	state.projects = [3,3,0,0,0]
	assert(state.invest(3,0,2))
	state.advance(0.5)
	assert(state.uncouple(3))
	assert(state.turn_rim(3,0.5)==0.5)
	var held: float = state.progress(6)
	assert(state.stage(4,2))
	assert(state.turn_rim(4,1.25)==1.25)
	state.cancel_order()
	assert(state.save_game() == OK)
	assert(change_scene_to_file("res://main.tscn") == OK)
	await scene_changed
	assert(is_equal_approx(current_scene.island.crank_angle,state.crank))
	assert(current_scene.state.jobs.has(6) and current_scene.state.prepared[3]==1.25)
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
	check_gaps(game)
	assert(game.splits.has("Gearmill") and game.state.levels[0] == 1)
	assert(FileAccess.get_file_as_bytes(state.SAVE) == saved)
	game.act("display")
	game._process(0)
	assert(game.gaps.activity.is_empty())
	game.act("playtest")
	await scene_changed
	var restored = current_scene.state
	assert(not current_scene.playtest and restored.levels[0]==3)
	assert(restored.progress(6)==held and restored.brass>=600)
	assert(restored.prepared[3]==1.25 and restored.shafts[3]==1.25)
	var turns: float = restored.turns[2][1]
	assert(restored.turn_rim(3,1.5)==1.5)
	assert(is_equal_approx(restored.turns[2][1],turns+1))
	assert(restored.fit(3,2))
	current_scene._process(1)
	assert(restored.progress(6)>held)
	print("PASS: playtest clock, splits, save isolation, resuming construction")
	quit()
