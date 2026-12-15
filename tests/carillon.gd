extends "res://tests/rim.gd"

func snapshot(name: String):
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	var folder := OS.get_environment("CAPTURE_DIR")
	if folder:
		DirAccess.make_dir_recursive_absolute(folder)
		assert(root.get_texture().get_image().save_png(folder+"/"+name+".png")==OK)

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
	s.muted = false
	game._process(1)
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
	print("PASS: carillon 24 strikes in ",elapsed*0.1," s, stopped clutch, save and rewind")
	# Accelerated strikes share one audio buffer. Let the mixer drain it.
	for player in music.voices: player.stop()
	await create_timer(0.5).timeout
	game.queue_free()
	await process_frame
	await process_frame
	quit()
