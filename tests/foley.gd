extends "res://tests/rim.gd"
## With --write-movie and -- --record this same test records the real mix.
const DT := 1.0/30
const Sound = preload("res://lift_sound.gd")
var recording := false

func check_timbre():
	var s = preload("res://kingdom.gd").new()
	s.muted = false
	s.speed = 1.
	s.couplings[0] = 1
	s.jobs[4] = {"drag":2.}
	var tones := []
	for drag in [2.,32.]:
		s.jobs[4].drag = drag
		var listener := Sound.new()
		var cycle := []
		# At 20 contacts/s the limiter sounds only odd teeth.
		for i in 24:
			s.shafts[0] = (i+1)*Sound.NOTCH
			if listener.sample(s,1,i*Sound.NOTCH,.05):
				assert(listener.pitch>.89 and listener.pitch<1.02)
				cycle.append(listener.pitch)
		assert(cycle.size()==12 and cycle.slice(0,6)==cycle.slice(6))
		for i in 6: assert(cycle.count(cycle[i])==2)
		tones.append(cycle)
	for i in 12: assert(tones[1][i]<tones[0][i])
	print("PASS: six distinct contacts per turn at a two-tooth stride, lower under load")

func check_rates():
	# Two revolutions at the same speed yield the same alternating hits
	# at different frame rates. Navigation and elapsed time earn none.
	for fps in [24,30,60,144]:
		var listener := Sound.new()
		var s = preload("res://kingdom.gd").new()
		s.order = 1
		s.muted = false
		var count := 0
		for i in 6*fps:
			var before: float = s.shafts[0]
			s.shafts[0] = (i+1)*TAU/(3*fps)
			var hit := listener.sample(s,1,before,1.0/fps)
			if hit:
				count += 1
				assert(hit==Sound.PALLETS[count%2])
		assert(count==24)
		s.shafts[0] += TAU
		assert(listener.sample(s,1,s.shafts[0],0.5)==null)
		assert(listener.sample(s,1,s.shafts[0],0.01)==null)
		s.muted = true
		assert(listener.sample(s,1,0,0.1)==null)
		s.muted = false
		assert(listener.sample(s,0,0,0.1)==null)

# Include low refresh rates where frame intervals straddle the 80 ms
# limiter, and faster pulls that cross two or more detents in a frame.
func check_cadence():
	var s = preload("res://kingdom.gd").new()
	s.order = 1
	s.muted = false
	var cases := 0
	for fps in [24,30,60,90,120,144]:
		for hz in [4,9,11,12,15,20,25,30]:
			var listener := Sound.new()
			var stride := ceili(hz*Sound.MIN_INTERVAL)
			var next := 1
			s.shafts[0] = 0.125*Sound.NOTCH
			assert(not listener.sample(s,1,s.shafts[0],0.0))
			for i in 10*fps:
				var before: float = s.shafts[0]
				var manual: bool = i<5*fps
				s.shafts[0] = (0.125+(i+1)*hz/float(fps))*Sound.NOTCH
				var hit := listener.sample(s,1,s.shafts[0] if manual else before,1.0/fps)
				if s.shafts[0]<next*Sound.NOTCH:
					assert(not hit)
					continue
				assert(hit==Sound.PALLETS[next%2])
				assert(listener.gain==(-1.0 if manual else -6.0)+(2.0 if next%6==0 else 0.0))
				next += stride
			assert(next>hz*10)
			cases += 1
	print("Pallet cadence ",cases," traces at 24–144 fps")

# Fixed 30 fps listening reference, independent of render throughput.
func sampler():
	game.state.muted = false
	game.contact_index = 0
	for frame in 360:
		if frame in range(5,46,5): game.play_sound(game.PAWLS[(frame-5)/5%3])
		if frame in [57,71,86]: game.play_sound(game.SEAT)
		if frame in [100,115,129]: game.play_sound(game.LATCH)
		if frame==143: game.play_sound(game.SHIFT)
		if frame==158: game.play_sound(game.FINISH)
		if frame in [204,217,229,242]: game.carillon.strike(game,[204,217,229,242].find(frame))
		await process_frame
	print("PASS: mechanism sampler")
	game.free()
	await process_frame
	quit()

# Repeat identical events at each setting, including two isolated
# references that must stay audible when effects are turned off.
func levels():
	game.state.muted = false
	game.chamber.setup(game)
	game.race_sound.setup(game)
	var keys: AudioStreamPlayer = game.chamber.players[0]
	keys.stream = load("res://audio/score/lanterns_keys.ogg")
	keys.volume_linear = .34
	var gears: AudioStreamPlayer = game.race_sound.player
	gears.volume_linear = .052
	for level in [2,1,0]:
		game.set_effects(level,false)
		for frame in 192:
			match frame:
				9: game.play_sound(game.PRESS_HIT,-3.,230.)
				24: game.play_sound(game.PAWLS[1],-2.,1010.)
				39: game.carillon.strike(game,1)
				88: game.carillon.voices.back().stop()
				96: gears.play()
				125: gears.stop()
				132: keys.play()
				186: keys.stop()
			await process_frame
	print("PASS: effects comparison")
	game.free()
	await process_frame
	quit()

func run():
	check_timbre()
	check_rates()
	check_cadence()
	recording = "--record" in OS.get_cmdline_user_args()
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	if "--levels" in OS.get_cmdline_user_args():
		await levels()
		return
	if "--sampler" in OS.get_cmdline_user_args():
		await sampler()
		return
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,3]
	s.couplings = [1,2,1,2,2]
	s.brass = 150000
	game.island.populate(s)
	game._process(12)
	game.fly_to(5)
	settle()
	assert(s.invest(5,3,2))
	game.island.sync_sections(s)
	for i in 1800:
		if s.phase_index(8)==1: break
		game._process(DT)
	assert(s.phase_index(8)==1)
	if not recording:
		game.race_sound.setup(game)
		game.race_sound.level = 1
	var pointer
	if recording:
		var overlay := CanvasLayer.new()
		overlay.layer = 100
		game.add_child(overlay)
		pointer = preload("res://tests/pointer.gd").new()
		overlay.add_child(pointer)
	s.muted = false
	var ticks := 0
	var hand := 0
	var stops := 0
	var angle := 2.85
	var previous: float = s.shafts[4]
	for i in 360:
		if i==24:
			button(point(angle),true)
			assert(game.turning_rim==5)
		if i>=24 and i<126:
			angle += -0.086 if i>=60 and i<72 else 0.086
			move(point(angle))
			if pointer: pointer.show_at(point(angle),true)
		if i==126:
			button(point(angle),false)
			if pointer: pointer.hide()
		if i==156: game.act("shift")
		if i==222: game.build_project(3,1)
		if i==266: game.act("shift")
		# Move the live lift across the view after the overload clears.
		if i in [275,310,345]:
			var x := 640. if i==345 else (320. if i==275 else 960.)
			var hub: Vector2 = game.screen_point(game.island.districts.lines[5].origin)
			game.pan(Vector2(x-hub.x,0))
		var slot: int = game.voice
		game._process(DT)
		var current: float = s.shafts[4]
		var crossed := floori(current/Sound.NOTCH)>floori(previous/Sound.NOTCH)
		if i>=60 and i<84: assert(absf(current-previous)<0.00001)
		if i>=198 and i<222: assert(current==previous and s.speed==0)
		if not recording and i in [150,205,350]:
			assert(game.race_sound.player.playing==(i!=205))
		if game.voice!=slot:
			var player: AudioStreamPlayer = game.sounds[slot]
			if player.stream==Sound.STOP:
				assert(player.pitch_scale==1.)
				stops += 1
				print("Load caught at ",i)
				assert(s.overloaded() and s.speed==0)
			else:
				assert(is_equal_approx(player.pitch_scale,game.lift_audio.pitch))
				assert(crossed and player.stream==Sound.PALLETS[floori(current/Sound.NOTCH)%2])
				if i>=24 and i<126: hand += 1
				else: ticks += 1
		else: assert(not crossed)
		previous = current
		if recording: await process_frame
	print("Hand ",hand," motor ",ticks," stop ",stops)
	assert(stops==1 and hand>=10 and ticks>=3 and s.speed>0)
	if not recording:
		for impact in [game.SEAT,game.LATCH]:
			var prior := 0.
			for i in 6:
				var slot: int = game.voice
				game.play_sound(impact)
				var pitch: float = game.sounds[slot].pitch_scale
				assert(pitch!=prior and pitch>.95 and pitch<1.05)
				prior = pitch
		for note in game.STARTER_NOTES:
			var slot: int = game.voice
			game.play_sound(note)
			assert(game.sounds[slot].pitch_scale==1.)
	game.sound_bell()
	game.play_sound(game.FINISH)
	assert(game.sounds[4].stream==game.BELL and game.sounds[3].stream==game.FINISH)
	game.act("mute")
	for player in game.sounds: assert(not player.playing)
	print("PASS: lift audio follows detents, reversal, stall, restart and mute")
	game.free()
	await process_frame
	await create_timer(0.4).timeout
	quit()
