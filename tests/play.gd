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
	assert(panel.worst_ms==240 and panel.spikes==0)
	panel.reset_history()
	for i in 100: panel.record(8.0)
	panel.record(16.0)
	panel.record(170.0)
	panel.summarize()
	assert(panel.p95_ms==8.0 and panel.spikes==2 and panel.worst_ms==170)
	key.keycode = KEY_P
	game._input(key)
	assert(not panel.visible and not RenderingServer.frame_post_draw.is_connected(panel.sample))
	# Check the actual animated clutch pair after a long offline jump.
	for fast in [true,false]:
		var index := int(fast)
		var pair = game.island.pairs[index]
		var teeth = game.state.PAIRS[index]
		game.island.turn_shafts(50000.0,60000.0,fast)
		for j in 48:
			var turn := j*0.17
			game.island.turn_shafts(50000.0+turn,60000.0+turn*game.state.ratio(fast),fast)
			var contact = (PI-pair[1].rotation.y)*teeth.x+(TAU-pair[2].rotation.y)*teeth.y
			assert(absf(wrapf(contact-PI,-PI,PI)) < 0.0001)
			assert(pair[0].visible and not game.island.pairs[1-index][0].visible)
	var s = game.state
	s.muted = true
	assert(not s.buy(0))
	assert(not game.island.citadel.visible and game.island.bench.visible)
	var initial: float = game.zoom
	var scroll := InputEventMouseButton.new()
	scroll.pressed = true
	scroll.button_index = MOUSE_BUTTON_WHEEL_UP
	scroll.position = Vector2(640,400)
	game._input(scroll)
	assert(game.zoom < initial)
	var pinch := InputEventMagnifyGesture.new()
	pinch.factor = 0.8
	pinch.position = scroll.position
	game._input(pinch)
	assert(game.zoom > initial)
	game.act("home")
	# Rotate the front wheel one revolution with real pointer events.
	var center = game.screen_point(Vector3(0,0.24,4.34))
	scroll.button_index = MOUSE_BUTTON_LEFT
	scroll.position = center+Vector2(100,0)
	game._input(scroll)
	var motion := InputEventMouseMotion.new()
	for j in range(1,38):
		motion.position = center + Vector2.RIGHT.rotated(TAU*j/36)*Vector2(100,100*sin(game.pitch))
		game._input(motion)
		if j==3:
			assert(is_equal_approx(game.island.crank_angle,PI/6))
			assert(s.brass==0)
	scroll.pressed = false
	scroll.position = motion.position
	game._input(scroll)
	assert(s.brass == 12)
	var socket = game.screen_point(Vector3(-1.88,0.15,3.02))
	assert(game.hud.target(socket) == 0)
	scroll.position = game.screen_point(game.bench_source())
	scroll.pressed = true
	game._input(scroll)
	assert(game.placing and not game.winding)
	scroll.position = socket
	scroll.pressed = false
	game._input(scroll)
	assert(s.jobs.has(0) and not s.buy(0))
	game._process(1)
	assert(s.progress(0) > 0 and s.progress(0) < 1 and s.levels[0] == 0)
	game._process(20)
	assert(s.levels[0] == 1 and not game.island.citadel.visible)
	game.act("home")
	assert(game.zoom > initial)
	game.act("inspect")
	assert(game.inspecting and game.camera.size < 7)
	game.act("shift")
	game.act("inspect")
	assert(not game.inspecting and s.drive)
	assert(not s.buy(1) and not s.buy(2))
	s.brass = 100000
	game.act(0)
	var walls := 0
	for node in game.island.sites[0].get_children():
		if node.has_meta("rise"): walls += 1
	assert(walls == 5)
	for step in 12:
		game._process(0.05)
		for node in game.island.sites[0].get_children():
			if not node.has_meta("rise"): continue
			var height: float = node.scale.y*node.get_meta("rise")
			assert(is_equal_approx(node.position.y-height/2,0.3))
			var lift := maxf(0,(s.progress(0)-s.SEAT_LIMIT)/(1-s.SEAT_LIMIT))
			assert(is_equal_approx(height,1.34+0.16*smoothstep(0,1,lift)))
	game._process(40)
	assert(game.island.sites[1].visible)
	game.act(1)
	game.act(0)
	assert(s.jobs.size() == 2)
	game._process(50)
	assert(game.region == 1 and game.island.districts.stage == 1)
	game._process(5)
	assert(not game.flight.is_running())
	assert(game.focus.is_equal_approx(game.region_point(1).lerp(game.island.districts.lines[1].origin,0.29)))
	var bridge = game.Districts.bridge_ends(game.Districts.location(1))
	var midpoint = game.screen_point((bridge[0]+bridge[1])/2)
	assert(game.hud.world_hit(midpoint) == "visit0")
	assert(not s.invest(1,2))
	for i in 3:
		game.build_project(i)
		game._process(60)
	assert(s.projects == [3,0,0,0,0] and not game.island.citadel.visible)
	game.act(1)
	game._process(40)
	game.act(2)
	game._process(40)
	assert(game.region == 2 and game.island.citadel.visible and not game.island.upper.visible)
	# Use torque for the heavy dome, then release the load for the tour.
	game.act("hand")
	for i in 3:
		game.build_project(i)
		game._process(60)
	assert(game.island.upper.visible and not game.island.roof.visible)
	game.act("drive")
	assert(not s.buy(3))
	game.act(2)
	game._process(45)
	game.act(2)
	game._process(45)
	game.act(3)
	game._process(60)
	assert(game.island.roof.visible and game.island.districts.stage == 31)
	await process_frame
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
	assert(not game.island.platform.visible and game.camera.h_offset == 0)
	assert(is_equal_approx(s.brass, before + steady))
	var skip := InputEventMouseButton.new()
	skip.pressed = true
	skip.button_index = MOUSE_BUTTON_LEFT
	game._input(skip)
	assert(game.tour_time < 0 and game.island.citadel.position.y == 0)
	assert(game.camera.h_offset == 0)
	game.act("ledger")
	assert(game.camera.h_offset > 0)
	game.act("ledger")
	game.act("tour")
	for i in range(9*game.route.size()):
		game._process(0.25)
	assert(game.tour_time < 0 and is_equal_approx(game.camera.size,game.overview()))
	for site in game.island.sites:
		assert(is_zero_approx(site.position.y))
	var loaded = preload("res://kingdom.gd").new()
	loaded.restore()
	assert(loaded.levels == s.levels and loaded.drive and loaded.projects == [3,3,0,0,0])
	# Reject both short writes and corruption of the same byte length.
	var original := FileAccess.get_file_as_bytes(s.SAVE)
	assert(not original.is_empty())
	var wrong := original.duplicate()
	wrong[0] ^= 1
	for incomplete in [PackedByteArray(),original.slice(0,original.size()/2),wrong]:
		var pending := FileAccess.open(s.SAVE+".tmp",FileAccess.WRITE)
		pending.store_buffer(incomplete)
		pending.close()
		assert(s.commit_save(original)==ERR_FILE_CANT_WRITE)
		assert(FileAccess.get_file_as_bytes(s.SAVE)==original)
	assert(s.save_game()==OK)
	var cfg := ConfigFile.new()
	assert(cfg.load(s.SAVE) == OK)
	cfg.erase_section_key("town","projects")
	assert(cfg.save(s.SAVE) == OK)
	var legacy = preload("res://kingdom.gd").new()
	legacy.restore()
	assert(legacy.projects == [3,3,0,0,0] and legacy.levels == s.levels)
	cfg.set_value("town","projects",s.projects)
	cfg.set_value("town","time",Time.get_unix_time_from_system()-86400)
	assert(cfg.save(s.SAVE) == OK)
	assert(is_equal_approx(loaded.restore(),28800*steady))
	var tower_id = game.island.sites[3].get_instance_id()
	s.brass = 100000.0
	for i in 3:
		for n in 4:
			game.act(i)
			game._process(50)
	assert(s.levels == [5,5,5,1] and game.island.districts.stage == 31)
	assert(game.island.sites[3].get_instance_id() == tower_id)
	s.brass = 1000000
	assert(not s.invest(5,0))
	game.act("hand")
	for i in [4,3,5]:
		game.act("visit"+str(i))
		game.flight.custom_step(5)
		for j in 4:
			game.build_project(j)
			assert(s.jobs.has(i+3) and not s.invest(i,j))
			game._process(3.0)
			assert(s.progress(i+3)>0 and s.progress(i+3)<1)
			game._process(80)
		assert(s.complete(i))
	assert(game.island.districts.stage == 63)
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
	assert(game.island.districts.stage == 0 and s.speed == 0 and s.projects == [0,0,0,0,0])
	assert(s.rewinds == 1 and s.rate() == 0 and s.wind_value() == 6 and s.suns == 1)
	loaded.restore()
	assert(loaded.rewinds == 1 and loaded.levels == [0,0,0,0])
	# Save a staged input under the same isolated user directory as the
	# rest of this test. Restore both before and after offline funding.
	var timed = preload("res://kingdom.gd").new()
	timed.levels = [3,2,0,0]
	assert(timed.stage(1,1) and timed.toggle_payment(1))
	assert(timed.save_game()==OK)
	loaded.restore()
	assert(loaded.payment_shift and loaded.drive and loaded.order==1)
	loaded.cancel_order()
	assert(not loaded.payment_shift and not loaded.drive)
	assert(cfg.load(timed.SAVE)==OK)
	cfg.set_value("town","time",Time.get_unix_time_from_system()-60)
	assert(cfg.save(timed.SAVE)==OK)
	loaded.restore()
	assert(not loaded.payment_shift and not loaded.drive and loaded.projects[0]==1)
	var planned = preload("res://kingdom.gd").new()
	planned.levels[0] = 1
	assert(planned.plan_workshop(0))
	assert(planned.seat(0,0.75)==0.75)
	assert(planned.save_game()==OK)
	loaded = preload("res://kingdom.gd").new()
	loaded.restore()
	assert(loaded.workshop_order==0 and is_equal_approx(loaded.seated[0],0.75))
	loaded.advance(60)
	assert(loaded.levels[0]==2 and loaded.seated[0]==0)
	# Starting with zero brass, the clutch engages after exactly 13
	# brass worth of shaft travel, preserving the partial hand stroke.
	var mill = preload("res://kingdom.gd").new()
	mill.levels[0] = 1
	var funding_angle: float = mill.cost(0)*TAU/mill.yield_per_turn()
	assert(is_equal_approx(loaded.mill_offsets[0],0.75-funding_angle))
	assert(loaded.save_game()==OK)
	var restored = preload("res://kingdom.gd").new()
	restored.restore()
	assert(is_equal_approx(restored.mill_offsets[0],loaded.mill_offsets[0]))
	planned = preload("res://kingdom.gd").new()
	planned.levels[0] = 2
	assert(planned.plan_workshop(1))
	planned.seat(1,0.8)
	assert(planned.save_game()==OK)
	loaded = preload("res://kingdom.gd").new()
	loaded.restore()
	assert(loaded.workshop_order==1 and is_equal_approx(loaded.seated[1],0.8))
	assert(cfg.load(planned.SAVE)==OK)
	cfg.set_value("town","time",Time.get_unix_time_from_system()-60)
	assert(cfg.save(planned.SAVE)==OK)
	loaded.restore()
	assert(loaded.workshop_order==-1 and loaded.levels[1]==1 and loaded.seated[1]==0)
	loaded.brass = 0
	var original_feed: float = loaded.feed_phase[1]
	var threshold: float = loaded.output_angle+loaded.cost(1)*TAU/loaded.yield_per_turn()
	assert(loaded.plan_workshop(1))
	assert(loaded.seat(1,1.25)==1.25)
	assert(loaded.save_game()==OK)
	assert(cfg.load(loaded.SAVE)==OK)
	cfg.set_value("town","time",Time.get_unix_time_from_system()-60)
	assert(cfg.save(loaded.SAVE)==OK)
	restored.restore()
	assert(restored.levels[1]==2 and is_equal_approx(restored.works_offsets[0],1.25-threshold))
	assert(is_equal_approx(restored.feed_phase[1],original_feed))
	var dock = preload("res://kingdom.gd").new()
	dock.levels = [3,2,1,0]
	dock.projects[0] = 3
	dock.feed_phase[2] = 0.74
	assert(dock.seat(2,1.12)==1.12 and dock.planned_job()<0)
	assert(dock.save_game()==OK)
	restored.restore()
	assert(restored.planned_job()<0 and is_equal_approx(restored.seated[2],1.12))
	assert(restored.plan_workshop(0) and restored.seat(2,0.1)==0)
	restored.cancel_order()
	assert(restored.plan_workshop(2) and restored.save_game()==OK)
	assert(cfg.load(restored.SAVE)==OK)
	cfg.set_value("town","time",Time.get_unix_time_from_system()-120)
	assert(cfg.save(restored.SAVE)==OK)
	dock.restore()
	assert(dock.levels[2]==2 and dock.seated[2]==0 and dock.planned_job()<0)
	assert(is_equal_approx(dock.feed_phase[2],0.74))
	# A shortened stroke can round just below the 16% stop in the
	# saved array. Keep the next grip and the paid wall cam intact.
	for upgrade in [[1,1],[1,3],[2,3]]:
		var site: int = upgrade[0]
		for suns in [0,1,7,42]:
			for fraction in [0.0,0.4,1.0]:
				var order = preload("res://kingdom.gd").new()
				order.levels = [3,3,3,0]
				order.levels[site] = upgrade[1]
				order.suns = suns
				order.brass = ceili(order.cost(site)*0.5)
				assert(order.plan_workshop(site))
				order.seat(site,order.seat_limit(site))
				order.turn_follower(fraction*order.follower_remaining())
				assert(order.save_game()==OK)
				# At 42 suns the order can fund in 211 ms. Inspect the
				# saved grip before applying any offline shaft travel.
				assert(cfg.load(order.SAVE)==OK)
				var saved_at: float = cfg.get_value("town","time")
				loaded.restore(saved_at)
				if site==1 and upgrade[1]==3 and suns==42 and fraction==0.0:
					var delayed = preload("res://kingdom.gd").new()
					delayed.restore(saved_at+0.25)
					assert(delayed.jobs.has(site) and not delayed.follower_ready())
				assert(not loaded.can_seat(site) and loaded.follower_ready()==(fraction<1))
				assert(is_equal_approx(loaded.seated[site],order.seated[site]))
				var eta: Vector2 = loaded.workshop_times(site)[0]
				loaded.advance(eta.x+0.01)
				assert(loaded.jobs.has(site) and loaded.save_game()==OK)
				assert(cfg.load(loaded.SAVE)==OK)
				restored.restore(cfg.get_value("town","time"))
				assert(is_equal_approx(restored.jobs[site].get("wall_start",0.16),0.16+fraction*0.16))
				restored.advance(eta.y-eta.x+0.1)
				assert(restored.levels[site]==upgrade[1]+1)
	# A scheduled shift survives a save on either side of the cam.
	var tower := preload("res://kingdom.gd").new()
	tower.levels = [3,2,0,0]
	tower.projects[0] = 2
	tower.brass = 540
	assert(tower.invest(1,2) and tower.toggle_cam(1))
	var split := tower.stage_seconds(1,1)
	assert(tower.save_game()==OK and cfg.load(tower.SAVE)==OK)
	var at: float = cfg.get_value("town","time")+split
	loaded.restore(at-0.05)
	assert(loaded.cam_slot(1)==2 and loaded.couplings[0]==1)
	restored.restore(at+0.05)
	assert(not restored.cam_slot(1) and restored.couplings[0]==2)
	loaded.advance(0.1)
	assert(absf(loaded.shafts[0]-restored.shafts[0])<0.00001)
	print("PASS: performance overlay, winding, unlocks, production, saves, offline cap, tour, rewind")
	quit()
