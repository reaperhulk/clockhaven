extends "res://tests/industrial_route.gd"
## Keep the mixer at 30 Hz while the shaft advances between contacts.
const I = preload("res://indexer.gd")

func run():
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,1)
	s.muted = true
	set_meta("chapter",[1,s,""])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	key(KEY_ESCAPE)
	settle()
	game.chamber.level = 0
	game.race_sound.level = 0
	key(KEY_I)
	s.muted = false
	settle()
	s.muted = true
	var b = map.cutter
	assert(b.inside)
	s.governor = true
	# Leave the two heavy cuts on the last head of plate three.
	for n in 16:
		var pin: int = n%6 if n<12 else [2,4,1,5][n-12]
		assert(I.fit(s,pin,I.material(n,pin)))
		s.advance_offline(120.)
		assert(I.done(s)==n+1)
	assert(I.fit(s,0,2))
	settle()
	s.muted = false
	var ensemble := "--ensemble" in OS.get_cmdline_user_args()
	var music = game.chamber
	if ensemble:
		if not music.enabled: music.setup(game)
		music.level = 2
		# Start the same full arrangement on every run.
		for part in music.PARTS.size():
			var player = music.players[part]
			player.stream = load("res://audio/score/foundry_%s.ogg"%music.PARTS[part])
			player.volume_linear = music.GAIN[2]*[1.,.76,.62][part]
			player.play(8.)
	for frame in 420:
		if frame==30:
			for i in 120:
				if I.ready(s,0): break
				wait_for_drive(.25)
			assert(I.ready(s,0))
			pull(b.point(game,b.cups[0]),b.point(game,b.feed[2]))
			assert(I.active(s).oiled==0)
		if frame==70 or frame==110:
			for i in 120:
				if I.adjustable(s): break
				wait_for_drive(.25)
			var hub: Vector2 = b.point(game,b.feed[2])
			pull(hub,hub)
			assert(I.active(s).coarse==(frame==70))
		if frame==150:
			wait_for_drive(100.)
			assert(I.done(s)==17)
		if frame==190:
			assert(I.fit(s,3,2))
			for i in 240:
				if I.active(s).has("checked"): break
				wait_for_drive(.25)
			assert(I.active(s).auto_oil and I.active(s).auto_feed)
		if frame==235:
			# Reopening a serviced cut must not repeat the valve.
			b.inside = false
			b.listen(game)
			b.inside = true
		if frame==285:
			wait_for_drive(100.)
			assert(I.done(s)==18)
		b.listen(game)
		if ensemble:
			if frame==345: b.inside = false
			music.tick(game,1./30.)
			var keys: float = music.players[0].volume_linear
			if frame==0: assert(keys>.33 and keys<.34)
			if frame==330: assert(absf(keys-.17)<.001)
			if frame==419: assert(keys>.30 and keys<.34)
		await process_frame
	print("PASS: Crown mill mix")
	game.free()
	quit()
