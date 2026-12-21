extends "res://tests/first_minute.gd"
## Replay the first Sunwheel plan and two continuous hand strokes.
## OPENING_FILM records each 24 Hz sample with the pointer overlay.

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [2,2,0,0]
	game.island.populate(s)
	game.fly_to(1)
	settle()
	s.brass = 40
	s.speed = s.steady_speed(false)
	game._process(0)
	var line = game.island.districts.lines[1]
	var start: Vector2 = game.screen_point(line.ports[0])
	var hub: Vector2 = game.screen_point(line.origin)
	if recording:
		DirAccess.make_dir_recursive_absolute(film)
		pointer = preload("res://tests/pointer.gd").new()
		game.hud.add_child(pointer)
		pointer.position = start+Vector2(-55,65)
	await approach(start)
	button(start,true)
	for j in range(1,19):
		var p := start.lerp(hub,smoothstep(0,18,j))
		move(p)
		await record(p,true)
	button(hub,false)
	assert(s.order==1 and s.ordered_slot==1)
	for j in 35: await record(hub,false)
	for part in 2:
		var arc: PackedVector2Array = game.hud.fitting_path()
		var pickup := arc[0].round()
		await approach(pickup)
		button(pickup,true)
		assert(game.turning_rim==1)
		var end := arc.size()-1 if part else floori(arc.size()/2.)
		for j in range(1,end+1):
			var p := arc[j].round()
			move(p)
			await record(p,true)
			assert(game.dial_slip==0)
		var stop := arc[end].round()
		button(stop,false)
		for j in 14: await record(stop,false)
		await approach(stop+Vector2(68,-36))
	assert(is_equal_approx(s.progress(4),s.HAND_LIMIT) and s.order==1)
	print("PASS: Sunwheel rim | two strokes | ",frame," frames")
	quit()
