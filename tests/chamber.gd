extends SceneTree
## Load the real main scene so the player, preferences and mixing paths
## are the same as in the shipped app. Run with a fresh user directory.
func _initialize():
	call_deferred("run")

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
	for title in music.PIECES:
		var length := 0.
		for stem in music.PARTS:
			var stream = load("res://audio/score/%s_%s.ogg"%[title,stem])
			assert(not stream.loop and stream.get_length()>30.)
			if length: assert(absf(length-stream.get_length())<.001)
			length = stream.get_length()
	var chooser = music.get_script().new()
	for cycle in 12:
		var seen := []
		for i in 4:
			var selected: int = chooser.choose()
			assert(selected!=chooser.track and selected not in seen)
			seen.append(selected)
			chooser.track = selected
	game.act("display")
	game.hud.queue_redraw()
	if OS.get_environment("MUSIC_SHOT"):
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(OS.get_environment("MUSIC_SHOT"))==OK)
		for i in 3: assert(game.hud.target(Vector2(519+85*i,710))=="music_level"+str(i))
	game.act("music_level2")
	assert(music.level==2)
	game.act("close")
	var s = game.state
	s.levels[0] = 1  # The mill has engaged and the keys can play at full level.
	game.island.populate(s)
	for frame in 180:
		music.tick(game,1./30.)
		if music.players[0].playing: break
		await process_frame
	assert(music.players[0].playing and music.track==0)
	var p: Array = music.players
	var parade = game.north.sunline.line.parade
	for frame in 660:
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
		if frame==615: game.act("mute")
		music.tick(game,1./30.)
		if frame==70: assert(p[0].volume_linear>.2 and p[1].volume_linear<.001)
		if frame==150: assert(p[1].volume_linear>.15 and p[2].volume_linear<.001)
		if frame==255: assert(p[2].volume_linear>.12)
		if frame==302: assert(p.all(func(v): return v.volume_linear<.001))
		if frame==432: assert(p[0].volume_linear>.1)
		if frame==620: assert(not p.any(func(v):return v.playing))
		await process_frame
	var key := InputEventKey.new()
	key.pressed = true
	key.shift_pressed = true
	key.keycode = KEY_M
	game._input(key)
	assert(s.muted and music.level==0)
	var cfg := ConfigFile.new()
	assert(cfg.load(game.display.FILE)==OK and cfg.get_value("audio","music")==0)
	print("PASS: chamber score, four arrangements, fades, solo, mute and preferences")
	quit()
