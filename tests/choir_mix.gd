extends "res://tests/industrial_route.gd"
## Play the final terrace's first trained cylinder at real shaft speed.
## Use a 24 Hz movie writer for a clip with the original Godot mixer.
const S = preload("res://score.gd")

func run():
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,13)
	s.muted = true
	set_meta("chapter",[13,s,""])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	key(KEY_ESCAPE)
	settle()
	for i in 85:
		var p := S.sheet(s,i)
		var solution := S.solve(p,[0,0,0])
		for k in p.bands.size(): assert(S.shift(s,k,solution[k]))
		if i==84: break
		assert(S.send(s,1))
		if i<3: assert(S.echo(s,p.goal.find(p.goal.min())))
		s.advance_offline(60.)
		assert(S.count(s)==i+1)
	key(KEY_3)
	settle()
	var v = map.sunline.score
	game.chamber.level = 0
	game.race_sound.level = 0
	s.muted = false
	var earned := S.reward(s)
	var chosen := -1
	var struck := -1
	var done := -1
	var pin := -1
	for frame in 600:
		if frame==18:
			pull(v.CONDUCT.get_center(),v.CONDUCT.get_center())
			assert(S.quick(s) and S.booked(s)==3)
		if frame==42:
			for row in 3:
				var beat := S.next_pin(s,row)
				if beat>pin:
					pin = beat
					chosen = row
			assert(chosen>=0)
			var point: Vector2 = v.reader(game,chosen)
			pull(point,point)
			assert(s.fleet.score.reed==[chosen,pin])
		wait_for_drive(1./24.)
		if struck<0 and S.struck(s):
			struck = frame
			assert(v.heard==pin and v.accent_note in v.voices)
			assert(game.sounds[12+chosen].pitch_scale==.5)
			print("Bass contact frame ",frame," | beat ",pin+1," | voice ",v.accent_note)
		if done<0 and S.count(s)>84:
			done = frame
			assert(S.reward(s)==earned+9+S.ACCENT and not s.fleet.score.has("reed"))
			assert(S.dismiss(s))
			settle()
		await process_frame
		if done>=0 and frame>=done+36: break
	assert(struck>=42 and done>struck)
	print("PASS: Choir mix | accent ",struck," | changeover ",done)
	game.free()
	quit()
