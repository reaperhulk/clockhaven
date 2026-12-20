extends SceneTree
## Load the real main scene so the player, preferences and mixing paths
## are the same as in the shipped app. Run with a fresh user directory.
func _initialize():
	call_deferred("run")

func check_race(game):
	var roll = game.race_sound
	var s = game.state
	assert(roll.player.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD)
	assert(roll.player.stream.loop_end==95999 and s.Train.PINION_TEETH==18)
	game.automatic = false
	game.zoom = 4.
	game.update_camera()
	game.chamber.level = 0
	s.speed = s.steady_speed(false)
	for frame in 360:
		if frame==120: s.shift(true)
		if frame==240:
			game.zoom = 22.
			game.update_camera()
		if frame==300: game.act("mute")
		var before: float = game.island.race_driver.rotation.y
		game._process(1./30.)
		var travel := absf(angle_difference(before,game.island.race_driver.rotation.y))
		if frame in [90,210,285]:
			print("Race ",frame," Hz ",travel*30*18/TAU," gain ",roll.player.volume_linear)
			assert(roll.player.playing)
			assert(absf(roll.player.pitch_scale*6.-travel*30*18/TAU)<.001)
		if frame>=300: assert(not roll.player.playing)
		await process_frame
	s.muted = false
	s.shift(false)
	game.chamber.level = 2
	print("PASS: race pitch follows 18 teeth through shift, zoom and mute")

func check_arbors(game):
	var s = game.state
	var map = game.north
	var roll = game.race_sound
	var focus: Vector3 = game.focus
	var zoom: float = game.zoom
	var sun: float = s.shafts[4]
	var project: int = s.projects[4]
	s.projects[4] = s.PROJECTS[4].size()
	map.build(game.island)
	map.show()
	map.browsing = true
	game.zoom = 4.
	game.chamber.level = 0
	s.north[0] = 3
	s.north[1] = 1
	map.sync(s)
	for frame in 210:
		var site: int = 0 if frame<90 else 1
		var gear: Node3D = map.sites[site].hub
		game.focus = gear.global_position
		if frame>=180: game.focus += Vector3.RIGHT*60.
		var angle := gear.rotation.y
		if frame<150 or frame>=180: s.shafts[4] += TAU/120.
		map.sync(s)
		roll.tick(game,0.,1./30.)
		if frame in [55,125]:
			var motion := angle_difference(angle,gear.rotation.y)
			assert(motion*map.N.direction_at(site)>0.)
			assert(roll.hub==site and roll.player.playing and roll.player.stream==roll.ARBOR)
			assert(absf(roll.player.pitch_scale*32./roll.ARBOR.get_length()-absf(motion)*30*32/TAU)<.001)
		if frame>=150: assert(not roll.player.playing)
		await process_frame
	s.north[0] = 0
	s.north[1] = 0
	s.projects[4] = project
	s.shafts[4] = sun
	map.browsing = false
	map.hide()
	game.focus = focus
	game.zoom = zoom
	game.chamber.level = 2
	print("PASS: northern hubs reverse, stall and leave earshot")

func click(game,action: String):
	var pos: Vector2 = game.hud.hits[action].get_center()
	assert(game.hud.target(pos)==action)
	for down in [true,false]:
		var ev := InputEventMouseButton.new()
		ev.position = pos
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		game._input(ev)

func browser_frame(game,photo := ""):
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	if photo and OS.get_environment("SCORE_DIR"):
		assert(root.get_texture().get_image().save_png(OS.get_environment("SCORE_DIR")+"/"+photo+".png")==OK)

func wait_for_music(game,index: int):
	var music = game.chamber
	for i in 200:
		music.tick(game,1./30.)
		if music.track==index and music.players[0].playing and music.queued<0: return
		await process_frame
	assert(false,"Track failed to start")

func mixer(game):
	var bus := AudioServer.get_bus_index(game.effects_bus)
	assert(bus>0 and game.effects_level==2)
	for i in game.sounds.size():
		var target: StringName = game.sounds[i].bus
		if i<3: target = AudioServer.get_bus_send(AudioServer.get_bus_index(target))
		assert(target==game.effects_bus)
	assert(game.race_sound.player.bus==&"Master")
	for part in game.chamber.players: assert(part.bus==&"Master")
	click(game,"effects_level1")
	assert(AudioServer.get_bus_volume_db(bus)==-9.)
	var prefs := ConfigFile.new()
	assert(prefs.load(game.display.FILE)==OK and prefs.get_value("audio","effects")==1)
	click(game,"effects_level0")
	assert(AudioServer.is_bus_mute(bus))
	game.carillon.strike(game,0)
	assert(game.carillon.voices[0].bus==game.effects_bus)
	game.chamber.tick(game,.1)
	assert(not game.chamber.yielding_to_solo and game.chamber.level==1)
	for player in game.carillon.voices: player.stop()
	game.chamber.foreground = 0.
	click(game,"effects_level2")
	assert(not AudioServer.is_bus_mute(bus) and AudioServer.get_bus_volume_db(bus)==0.)
	click(game,"mute")
	assert(game.state.muted and game.display.opened)
	var unmute := InputEventKey.new()
	unmute.pressed = true
	unmute.keycode = KEY_M
	game._input(unmute)
	assert(not game.state.muted and game.display.opened)
	print("PASS: independent city effects, pan sends, solo priority and master mute")

func browser(game):
	var music = game.chamber
	game.act("display")
	await browser_frame(game,"settings")
	mixer(game)
	click(game,"soundtrack")
	assert(music.browsing)
	await browser_frame(game)
	assert(music.spacing==1)
	var initial: float = music.rest
	click(game,"music_spacing2")
	assert(music.spacing==2 and music.rest==initial)
	music.pause_between_pieces()
	assert(music.rest>=120. and music.rest<=240.)
	music.tick(game,8.)
	await browser_frame(game,"quiet")
	var draw: float = music.break_draw
	click(game,"music_spacing1")
	assert(is_equal_approx(music.rest,lerpf(24.,54.,draw)-8.))
	click(game,"music_level2")
	assert(is_equal_approx(music.rest,lerpf(24.,54.,draw)-8.))
	click(game,"music_spacing0")
	assert(music.rest==0. and music.recent.is_empty())
	click(game,"music_level1")
	music.pause_between_pieces()
	assert(music.rest>=2. and music.rest<=5.)
	await browser_frame(game)
	click(game,"score_resume")
	assert(music.rest==0. and music.queued<0 and music.recent.is_empty())
	# A selection during the first threaded load must leave Lanterns unspent.
	music.request()
	assert(music.track==0 and not music.pending.is_empty())
	click(game,"piece_8")
	await wait_for_music(game,8)
	assert(music.manual and music.recent.is_empty())
	for i in 40: music.tick(game,1./30.)
	assert(music.players[1].volume_linear>.07 and music.players[2].volume_linear>.06)
	for player in music.players: player.seek(37.)
	await process_frame
	click(game,"music_spacing2")
	assert(music.track==8 and music.has_piece() and music.switching==0.)
	var settings := ConfigFile.new()
	assert(settings.load(game.display.FILE)==OK)
	assert(settings.get_value("audio","music_spacing")==2 and settings.get_value("audio","music")==1)
	await browser_frame(game,"escapement")
	assert(not game.hud.hits.has("score_resume"))
	click(game,"piece_9")
	music.tick(game,1./30.)
	assert(music.players[0].playing and music.switching>0.)
	click(game,"piece_10")
	await wait_for_music(game,10)
	assert(music.manual and music.recent.is_empty())
	for player in music.players:
		assert(player.stream.resource_path.contains("afterglow"))
	click(game,"music_level0")
	await browser_frame(game,"off")
	assert(not game.hud.hits.has("piece_0") and not music.players[0].playing)
	click(game,"music_level1")
	await wait_for_music(game,0)
	assert(not music.manual and music.recent==[0])
	var before: Array = music.bag.duplicate()
	await browser_frame(game)
	music.feature()
	for i in 30: music.tick(game,1./30.)
	assert(music.players.all(func(part): return part.stream_paused))
	click(game,"piece_9")
	assert(music.players.all(func(part): return not part.stream_paused))
	await wait_for_music(game,9)
	await browser_frame(game,"quayside")
	assert(music.bag==before and music.recent==[0])
	click(game,"score_back")
	for i in 220: music.tick(game,1./30.)
	assert(music.players[1].volume_linear<.001 and music.players[2].volume_linear<.001)
	await browser_frame(game)
	click(game,"soundtrack")
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_M
	game._input(ev)
	assert(game.state.muted and game.display.opened and music.browsing)
	game._input(ev)
	assert(not game.state.muted)
	ev.keycode = KEY_ESCAPE
	game._input(ev)
	assert(not music.browsing and game.display.opened)
	await browser_frame(game)
	click(game,"soundtrack")
	await browser_frame(game)
	click(game,"score_back")
	assert(not music.browsing and game.display.opened)
	# Unmuting plays a latch. Let the audio thread release the final
	# sample and the three music streams before tearing down the buses.
	music.silence()
	for player in game.sounds: player.stop()
	game.queue_free()
	await process_frame
	var until := Time.get_ticks_msec()+400
	while Time.get_ticks_msec()<until:
		OS.delay_msec(5)
		await process_frame
	print("PASS: soundtrack browser, fades, last request, shuffle isolation, mute and back")
	quit()

func check_rotation():
	for mode in 3: check_spacing(mode)

func check_spacing(mode: int):
	var chooser = preload("res://chamber.gd").new()
	chooser.spacing = mode
	chooser.random.seed = 477
	var starts := {}
	var gaps := []
	var clock := 0.
	while clock<20.*3600.:
		var id: int = chooser.choose()
		if id in starts: gaps.append(clock-starts[id])
		starts[id] = clock
		chooser.pause_between_pieces()
		assert(chooser.rest>=chooser.BREAKS[mode].x and chooser.rest<=chooser.BREAKS[mode].y)
		clock += chooser.SECONDS[id]+chooser.rest
	gaps.sort()
	assert(gaps.size()>[900,600,250][mode] and gaps.front()>=9.*(36.+chooser.BREAKS[mode].x))
	print("20h shuffle | %s | %d plays | shortest %.1fs | median %.1fs"%[chooser.BREAK_LABELS[mode],gaps.size()+starts.size(),gaps.front(),gaps[gaps.size()/2]])
	if mode!=1: return
	# Simulate a save made with only the last five titles recorded.
	chooser.recent = chooser.recent.slice(-5)
	chooser.history_file = "user://legacy.cfg"
	chooser.remember_shuffle()
	var restored = chooser.get_script().new()
	restored.restore_shuffle(chooser.history_file)
	assert(restored.recent==chooser.recent and restored.bag==chooser.bag and restored.cycle==chooser.cycle)
	for step in 3:
		var heard: Array = restored.recent.duplicate()
		var next: int = restored.choose()
		assert(next not in heard and restored.recent.size()==6+step)

func run():
	if FileAccess.file_exists("user://display.cfg") or FileAccess.file_exists("user://kingdom.cfg"):
		quit(1)
		return
	assert(change_scene_to_file("res://main.tscn")==OK)
	await scene_changed
	var game = current_scene
	game.set_process(false)
	var music = game.chamber
	assert(music.enabled and music.players.size()==3 and music.level==1)
	if "--browser" in OS.get_cmdline_user_args():
		await browser(game)
		return
	check_rotation()
	var total := 0.
	for title in music.PIECES:
		var length := 0.
		for stem in music.PARTS:
			var stream = load("res://audio/score/%s_%s.ogg"%[title,stem])
			assert(not stream.loop and stream.get_length()>30.)
			assert(absf(stream.get_length()-music.SECONDS[music.PIECES.find(title)])<.51)
			if length: assert(absf(length-stream.get_length())<.001)
			length = stream.get_length()
		total += length
	assert(total>700.)
	var chooser = music.get_script().new()
	var history := []
	chooser.restore_shuffle("user://trial.cfg")
	for cycle in 12:
		var seen := []
		for i in music.PIECES.size():
			var selected: int = chooser.choose()
			assert(selected not in history and selected not in seen)
			chooser.remember_shuffle()
			chooser = music.get_script().new()
			chooser.restore_shuffle("user://trial.cfg")
			assert(chooser.track==selected and chooser.cycle==cycle+1)
			assert(chooser.bag.size()==music.PIECES.size()-i-1)
			history.append(selected)
			if history.size()>music.SPACING: history.pop_front()
			seen.append(selected)
			chooser.track = selected
	game.act("display")
	game.hud.queue_redraw()
	if OS.get_environment("MUSIC_SHOT"):
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(OS.get_environment("MUSIC_SHOT"))==OK)
		for i in 3: assert(game.hud.target(Vector2(519+85*i,710))=="music_level"+str(i))
		for i in 3: assert(game.hud.target(Vector2(519+85*i,650))=="gear_level"+str(i))
	game.act("gear_level2")
	assert(game.race_sound.level==2)
	game.act("music_level2")
	assert(music.level==2)
	game.act("close")
	var s = game.state
	s.levels[0] = 1  # The mill has engaged and the keys can play at full level.
	game.island.populate(s)
	await check_race(game)
	await check_arbors(game)
	for frame in 180:
		music.tick(game,1./30.)
		if music.players[0].playing: break
		await process_frame
	assert(music.players[0].playing and music.track==0)
	var resumed = music.get_script().new()
	resumed.restore_shuffle("user://score.cfg")
	assert(resumed.track==0 and resumed.choose()!=0)
	var p: Array = music.players
	var parade = game.north.sunline.line.parade
	var wheel = parade.watch.chimes
	var pins := [1,1,3,5]
	wheel.heard = 0
	var held := 0.
	for frame in 780:
		if frame==75:
			s.levels[1] = 1
			game.island.populate(s)
		if frame==165:
			s.projects[0] = 3
			game.island.populate(s)
		if frame==235: game.play_sound(game.SEAT)
		if frame==270: game.carillon.strike(game,0)
		if frame==288: game.carillon.strike(game,1)
		# Three close arrivals over a street chord, then a tie in a single tick.
		if frame==450:
			for layer in 3: game.play_chime(layer,parade.NOTES[5-layer],-17.,true)
			parade.ring_arrivals(game,1)
		if frame==456: parade.ring_arrivals(game,3)
		if frame==462: parade.ring_arrivals(game,7)
		if frame==540:
			parade.strikes = 0
			parade.ring_arrivals(game,7)
		if frame==615: wheel.sound_until(game,pins,1)
		if frame==624: wheel.sound_until(game,pins,2)
		if frame==628:
			assert(game.sounds[6].playing and game.sounds[7].playing)
			assert(game.sounds[6].stream==game.sounds[7].stream)
		if frame==648: wheel.sound_until(game,pins,4)
		if frame==649:
			wheel.sound_until(game,pins,4)
			assert(wheel.voice==4)
		if frame==735: game.act("mute")
		music.tick(game,1./30.)
		if frame==70: assert(p[0].volume_linear>.2 and p[1].volume_linear<.001)
		if frame==150: assert(p[1].volume_linear>.15 and p[2].volume_linear<.001)
		if frame==255: assert(p[2].volume_linear>.12)
		if frame==302:
			assert(p.all(func(v): return v.volume_linear<.001))
		if frame==314:
			assert(p.all(func(v): return v.stream_paused))
			held = music.elapsed()
			assert(held>8.)
		if frame==403:
			assert(p.all(func(v): return v.stream_paused and absf(v.get_playback_position()-held)<.001))
		if frame==440:
			var resumed_at: float = music.elapsed()
			assert(resumed_at>held+.9 and resumed_at<held+1.25)
			assert(p.all(func(v): return not v.stream_paused and absf(v.get_playback_position()-resumed_at)<.001))
			print("PASS: three parts held at ",held," through the solo and resumed at ",resumed_at)
		if frame==432: assert(p[0].volume_linear>.1)
		if frame==740: assert(not p.any(func(v):return v.playing))
		await process_frame
	var key := InputEventKey.new()
	key.pressed = true
	key.shift_pressed = true
	key.keycode = KEY_M
	game._input(key)
	assert(s.muted and music.level==0)
	var cfg := ConfigFile.new()
	assert(cfg.load(game.display.FILE)==OK and cfg.get_value("audio","music")==0)
	assert(cfg.get_value("audio","gears")==2)
	print("PASS: chamber score, eleven arrangements, shuffle recovery, fades, solo, mute and preferences")
	quit()
