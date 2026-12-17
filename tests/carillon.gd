extends "res://tests/rim.gd"

func snapshot(name: String):
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	var folder := OS.get_environment("CAPTURE_DIR")
	if folder:
		DirAccess.make_dir_recursive_absolute(folder)
		assert(root.get_texture().get_image().save_png(folder+"/"+name+".png")==OK)

func preset():
	var music = game.carillon
	var s = game.state
	var clock = game.island.clocks[0]
	for i in 6:
		music.select(i)
		for j in 4:
			var start: Vector2 = music.pin(game,j,0).round()
			var end: Vector2 = music.pin(game,j,1).round()
			button(start,true)
			assert(music.dragging)
			move(end)
			if i==0 and j==1:
				# The first note lands while the next is still held.
				game._process(music.to_strike*.01)
				await snapshot("setting")
				for step in 2000:
					if not music.armed: break
					game._process(.05)
				assert(music.dragging and s.chimes[i]==1)
			button(end,false)
			assert(music.queued+s.chimes[i]==j+1)
		if i==0:
			await snapshot("preset")
			# Re-clicking the current row should preserve a full rack.
			button(Vector2(952,180),true)
			button(Vector2(952,180),false)
			assert(music.queued==3)
		var steps := 0
		while music.armed:
			var before: int = s.chimes[i]
			game._process(.05)
			if before<s.chimes[i]:
				var angle: float = PI-clock.minute.rotation.y
				var past := wrapf(angle-music.HOURS[i][before]*TAU/12,-PI,PI)
				assert(past>=-.00001 and past<.15,str(past))
			steps += 1
			assert(steps<2000)
		assert(s.chimes[i]==4)
	print("Carillon | all 24 preset strikes verified against the minute hand")
	s.chimes.fill(0)
	music.select(0)
	# Simulate one frame ending just short of the last pin, across
	# midnight. Leaving the tune drops only the unplayed pin.
	music.select(1)
	for j in 4: music.seat(game,j)
	var speed: float = -clock.train.speeds[clock.drivers[0]]
	var saved: float = s.shafts[1]
	s.shafts[1] += (music.to_strike+TAU*.75-.001)/speed
	music.tick(game)
	assert(s.chimes[1]==3 and music.queued==1)
	music.select(0)
	s.shafts[1] += .01/speed
	music.tick(game)
	assert(s.chimes[1]==3 and not music.armed)
	s.shafts[1] = saved
	s.chimes.fill(0)

func press_b():
	var key := InputEventKey.new()
	key.keycode = KEY_B
	key.pressed = true
	game._input(key)
	settle()
	game.update_camera()
	game._process(0)

func city_music():
	var music = game.carillon
	var s = game.state
	music.select(1)
	for j in 4:
		var p: Vector2 = music.pin(game,j,0)
		button(p,true)
		button(music.pin(game,j,1),false)
		if j==1:
			# Leaving part way through a drag preserves only seated pins.
			button(music.pin(game,j+1,0),true)
			assert(music.dragging)
			press_b()
			assert(not music.open and not music.dragging and music.queued==2)
			s.couplings[1] = 0
			game._process(20)
			assert(music.queued==2 and s.chimes[1]==0)
			s.couplings[1] = 1
			press_b()
			assert(music.open and music.tune==1 and music.queued==2)
	await snapshot("loaded")
	button(Vector2(913,700),true)
	button(Vector2(913,700),false)
	settle()
	assert(not music.open and music.queued==4)
	var reward: float = s.rewind_gain()
	s.brass = s.cost(0)
	game.act(0)
	assert(s.jobs.has(0))
	var clock = game.island.clocks[0]
	for step in 1600:
		if step==10: game.act("shift")
		var n: int = s.chimes[1]
		game._process(.05)
		if s.chimes[1]==n: continue
		var angle: float = PI-clock.minute.rotation.y
		var past := wrapf(angle-music.HOURS[1][n]*TAU/12,-PI,PI)
		assert(past>=-.00001 and past<.15,str(past))
		if n==1: await snapshot("building")
		if n==3: break
		assert(s.rewind_gain()==reward)
	assert(s.chimes[1]==4 and not music.armed and is_equal_approx(s.rewind_gain(),reward+.1))
	await snapshot("earned")
	game._process(4)
	assert(music.last_strike==0)
	press_b()
	assert(music.open and music.tune==0)
	s.chimes.fill(0)
	print("City performance | 4 strikes through a build and shift, +0.1 on final strike")

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	var music = game.carillon
	game.act("carillon")
	assert(not music.open)
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,0,0,0]
	s.couplings.fill(1)
	game.island.populate(s)
	game.act("home")
	game._process(4)
	settle()
	game.update_camera()
	await snapshot("city")
	button(Vector2(121,80),true)
	button(Vector2(121,80),false)
	assert(music.open)
	settle()
	game.update_camera()
	game._process(0.01)
	await snapshot("first")
	var p: Vector2 = music.pin(game,0,0)
	button(p,true)
	button(p,false)
	assert(not music.armed)
	s.projects = [3,3,4,4,4]
	game.island.populate(s)
	s.shift(true)
	game._process(1)
	await preset()
	await city_music()
	s.muted = false
	for i in 6:
		await snapshot("tune%d"%i)
		var row := Vector2(952,180+i*72)
		button(row,true)
		button(row,false)
		assert(music.tune==i)
		for j in 4:
			p = music.pin(game,j,0)
			var goal: Vector2 = music.pin(game,j,1)
			button(p,true)
			move(goal)
			button(goal,false)
			assert(music.armed)
			if i+j==0:
				s.couplings[1] = 0
				game._process(12)
				assert(music.armed and s.chimes[i]==0)
				s.couplings[1] = 1
			var steps := 0
			while music.armed:
				game._process(0.1)
				steps += 1
				assert(steps<500)
			elapsed += steps
			assert(s.chimes[i]==j+1)
			if i==4 and j==1: await snapshot("play")
	await snapshot("done")
	button(Vector2(902,180),true)
	button(Vector2(902,180),false)
	assert(music.replay.is_running())
	music.replay.custom_step(0.55)
	assert(music.sounding==1 and s.chimes.count(4)==6)
	button(Vector2(913,700),true)
	button(Vector2(913,700),false)
	settle()
	assert(not music.open)
	assert(is_equal_approx(s.rewind_gain(),2.6))
	if OS.get_environment("CARILLON_TEST_SAVES"):
		assert(s.save_game()==OK)
		s.chimes.fill(0)
		s.restore()
	assert(s.chimes.count(4)==6)
	s.rewind()
	assert(s.chimes.count(0)==6 and is_equal_approx(s.permanent(),3.6))
	# A final pin waiting at the instant of rewind must neither pay
	# this era nor survive to strike in the next one.
	s.levels = [3,2,3,1]
	s.projects = [3,3,0,0,0]
	s.chimes[0] = 3
	game.island.populate(s)
	music.select(0)
	music.seat(game,3)
	game.act("rewind")
	game.act("yes")
	game._process(game.REWIND_TIME)
	assert(not music.armed and s.banked_tunes==6 and s.rewinds==2)
	print("PASS: carillon 24 strikes in ",elapsed*0.1," s, stopped clutch, save and rewind")
	# Accelerated strikes share one audio buffer. Let the mixer drain it.
	for player in music.voices: player.stop()
	for player in game.sounds: player.stop()
	await create_timer(0.5).timeout
	game.queue_free()
	await process_frame
	await process_frame
	quit()
