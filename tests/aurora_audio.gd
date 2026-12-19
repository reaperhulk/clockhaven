extends "res://tests/industrial_route.gd"
## Route six includes a star, a numbered stop and several changes in speed.
const A = preload("res://aurora.gd")

func run():
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.aurora_start(game.survey,23)
	for route in [[0,1],[0,1,2],[0,1,2,3],[0,1,2,3,7],[1,2,3,7,6]]:
		for k in route: assert(A.extend(s,k))
		assert(A.start(s))
		s.advance(60.)
	assert(A.count(s)==5)
	set_meta("chapter",[23,s,"aurora"])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	s.muted = false
	game.race_sound.setup(game)
	game._process(.05)
	var line = map.sunline.line.parade.watch.chimes.high
	var view = line.aurora
	var steps := [2,3,7,6,2,1,5,-1]
	var leg := 0
	for frame in 360:
		# Show the recorded play time even on a slow software renderer.
		game.started_at = Time.get_ticks_msec()-roundi(frame*1000./30.)
		game._process(1./30.)
		if steps and frame>=12 and (frame-12)%13==0:
			var k: int = steps.pop_front()
			var p: Vector2 = view.SEND.get_center() if k<0 else view.point(line,game,k)
			pull(p,p)
			if k<0: assert(s.Beacons.High.active(s))
			if frame==25: assert(game.sounds[(game.voice+2)%3].stream==view.REEL)
		elif view.pulse>leg:
			leg = view.pulse
			print("Shutter ",leg," at frame ",frame)
			assert(game.sounds[(game.voice+2)%3].stream==view.SHUTTER)
			# Reopening a saved leg should not strike the same note twice.
			var voice: int = game.voice
			view.seen = -1
			view.pulse = -1
			view.tick(line,game)
			assert(view.pulse==leg and game.voice==voice)
		await process_frame
	assert(A.count(s)==6 and leg==4)
	game.free()
	await process_frame
	print("PASS: Aurora audio")
	quit()
