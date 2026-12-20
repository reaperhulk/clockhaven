extends "res://tests/mill.gd"
## Record the free upper wheel, a return stroke, automatic funding and
## a main shift. Measure travel from the actual 16-tooth driver.
const Audio = preload("res://lift_sound.gd")
const DT := 1.0/30

func check_grip():
	var listener := Audio.new()
	var s := State.new()
	s.levels = [3,2,1,0]
	s.muted = false
	# The idle Skyport has a free wheel even with no order. Release
	# within one frame. A regrip cannot erase the first crossing.
	listener.begin_grip(s,2)
	s.seat(2,0.82)
	listener.begin_grip(s,2)
	assert(listener.grip==2)
	assert(listener.workshop(s,2,s.seated[2],DT)==Audio.TONGUES[1])
	assert(listener.grip==-1)
	assert(not listener.workshop(s,-1,0,DT))
	s.seat(2,1.0)
	assert(not listener.workshop(s,2,s.seated[2],DT))
	assert(not listener.workshop(s,2,s.seated[2],0.5))
	assert(not listener.workshop(s,2,s.seated[2],DT))

func run():
	check_grip()
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	site = 1
	s.muted = true
	s.levels = [3,1,0,0]
	game.island.populate(s)
	game.act("home")
	game._process(0)
	assert(s.plan_workshop(site))
	game.island.sample_builds(s)
	game.focus_roof()
	settle()
	game._process(0)
	var cursor = preload("res://tests/pointer.gd").new()
	game.hud.add_child(cursor)
	var driver: MeshInstance3D = game.island.works_pairs[0][0]
	var initial_x: float = game.screen_point(driver.global_position).x
	var angle := 0.0
	var hand := 0
	var motor := 0
	var position: float = -driver.global_rotation.y
	var total := 0.0
	s.muted = false
	for i in 210:
		if i==10:
			button(grip(0),true)
			assert(game.seating==site)
		if i>=10 and i<72:
			angle += -0.046 if i>=32 and i<44 else 0.046
			move(grip(angle))
		if i==72: button(grip(angle),false)
		if i==90: s.brass = s.cost(site)
		# Cross the stereo field with the motor running. Keep the
		# original hand strokes and payment in the focused view.
		if i>=73:
			var x := lerpf(initial_x,224.,smoothstep(73,97,i))
			x += 832.*smoothstep(115,129,i)-416.*smoothstep(147,160,i)
			game.pan(Vector2(x-game.screen_point(driver.global_position).x,0))
		if i==142: game.act("shift")
		if i==185: game.act("mute")
		cursor.show_at(grip(angle),i>=10 and i<72)
		var slot: int = game.voice
		game._process(DT)
		driver = game.island.works_pairs[0][0]
		var current := -driver.global_rotation.y
		var work := total+angle_difference(position,current)
		position = current
		if i>=32 and i<56: assert(absf(work-total)<0.00001)
		var tooth := floori(work*8/TAU+0.00001)
		var contact := tooth>floori(total*8/TAU+0.00001)
		total = work
		if i>=185:
			assert(slot==game.voice and s.muted)
		elif contact:
			var player: AudioStreamPlayer = game.sounds[slot]
			assert(slot!=game.voice and player.stream==Audio.TONGUES[tooth%2])
			assert(is_equal_approx(player.pitch_scale,game.lift_audio.pitch))
			print("Workshop strike ",i," ",tooth%2," ",player.volume_db)
			if i<90: hand += 1
			else: motor += 1
		elif slot!=game.voice:
			assert(game.sounds[slot].stream==game.SEAT if i==90 else game.sounds[slot].stream in game.PRESS_HITS)
		await process_frame
	assert(hand==2 and motor>=3 and s.jobs.has(site))
	print("PASS: workshop ratchet | ",hand," hand and ",motor," powered impacts through shift")
	game.free()
	await process_frame
	await create_timer(0.4).timeout
	quit()
