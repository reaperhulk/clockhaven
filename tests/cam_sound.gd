extends "res://tests/roof_drive.gd"

var recording := OS.get_cmdline_user_args().has("--record")

func run():
	for mode in ["hand","motor","heavy","muted"]:
		if recording and mode in ["hand","muted"]: continue
		game = preload("res://main.tscn").instantiate()
		game.benchmarking = true
		root.add_child(game)
		game.set_process(false)
		await check_cam(mode)
		var key := InputEventKey.new()
		key.pressed = true
		key.keycode = KEY_M
		key.meta_pressed = true
		game._input(key)
		assert(not game.state.muted)
		key.meta_pressed = false
		game._input(key)
		assert(game.state.muted)
		game.free()
	print("PASS: cam sounds follow load direction, hand and motor travel, mute and repeated inputs")
	await process_frame
	await create_timer(0.4).timeout
	quit()

func check_cam(mode: String):
	var s = game.state
	var site := 2 if mode=="heavy" else 1
	s.levels = [3,2,3,0]
	s.projects = [3,1,0,0,0] if site==2 else [2,0,0,0,0]
	s.brass = 40000
	s.muted = mode=="muted"
	game.island.populate(s)
	game.act("home")
	game.fly_to(site)
	settle()
	assert(s.invest(site,s.projects[site-1],1))
	game.island.sync_sections(s)
	var slot: int = game.voice
	game.act("hand")
	game.build_project(s.projects[site-1],1)
	assert(slot==game.voice and game.shifts==0)
	var bars: AudioStreamPlayer = game.sounds[5]
	var id := site+3
	for frame in 240:
		if s.progress(id)>=0.25: break
		game._process(0.25)
	game._process(1.0/30)
	assert(bars.stream==null and s.phase_index(id)==0)
	if mode=="hand":
		var pin: Node3D = game.island.districts.roof_pins[site]
		button(grip(pin,0,site),true)
		assert(game.turning_pinion)
		for i in range(1,301):
			move(grip(pin,0.08*i,site))
			if s.phase_index(id):
				assert(bars.stream==game.LIGHTER)
				button(grip(pin,0.08*i,site),false)
				break
			assert(bars.stream==null)
			game._process(1.0/30)
	elif recording:
		game._process(s.compare_pairs(site).times[0]-1.5)
		for i in 120:
			game._process(1.0/30)
			if i==41: assert(s.phase_index(id)==0)
			if i==47: assert(s.phase_index(id)==1)
			await process_frame
	else:
		for frame in 1200:
			if s.phase_index(id): break
			assert(bars.stream==null)
			game._process(1.0/30)
	assert(s.phase_index(id)==1)
	assert(bars.stream==(null if s.muted else (game.HEAVIER if site==2 else game.LIGHTER)))
	bars.stream = null
	s.muted = false
	for frame in 12: game._process(1.0/30)
	assert(bars.stream==null)
	if mode=="motor" and not recording:
		game.last_click = Time.get_ticks_msec()
		slot = game.voice
		var start: int = game.ratchet
		for i in 40: game.act("wind")
		var count: int = s.queued_winds
		assert(count==int(s.CAPACITY/s.winding_charge()))
		assert(game.ratchet==start and s.reserve==0 and game.voice==slot)
		game.last_click -= 100
		game._process(0.1)
		assert(game.ratchet==start and game.voice==slot)
		game._process(0.02)
		assert(game.ratchet==start+1 and game.voice!=slot)
		game.last_click = Time.get_ticks_msec()
		slot = game.voice
		game._process(0.6)
		assert(game.ratchet==start+count and not s.accepts_wind() and game.voice==slot)
		game.last_click -= 100
		game.act("wind")
		assert(s.queued_winds==0 and slot==game.voice)
