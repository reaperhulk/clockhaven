extends "res://tests/industrial_route.gd"
## Record a conducted introduction at 24 frames/sec with --write-movie.
const A = preload("res://aurora.gd")
const D = A.Day

func run():
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.high_noon_start(game.survey,23)
	assert(D.back(s))
	set_meta("chapter",[23,s,"daybreak"])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	s.muted = false
	game.race_sound.setup(game)
	var high = map.sunline.line.parade.watch.chimes.high
	var a = high.aurora
	var d: Dictionary = s.fleet.beacons.aurora
	var sequence := []
	var prior := -1
	for frame in 24*24:
		if frame==36:
			var start: Vector2 = a.day.PLAY.get_center()
			pull(start,start)
			assert(D.playing(s))
		if D.playing(s):
			var beat: int = d.day.jubilee.beat
			if beat!=prior:
				prior = beat
				sequence.append(d.day.at)
				if beat<3:
					var pt: Vector2 = a.point(high,game,A.ORDER[[18,8,9][beat]+2])
					pull(pt,pt)
				print("Movement ",d.day.at+1," frame ",frame)
		# Display simulated play time even when software rendering takes longer.
		game.started_at = maxi(0,Time.get_ticks_msec()-roundi(frame*1000./24.))
		game._process(1./24.)
		await process_frame
	assert(sequence.slice(0,3)==[0,18,8])
	game.free()
	await process_frame
	print("PASS: Jubilee recording")
	quit()
