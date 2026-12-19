extends "res://tests/industrial_route.gd"
## Two pairs with simultaneous handoffs, including a unison on route ten.
const A = preload("res://aurora.gd")
const D = A.Day

func run():
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.daybreak_start(game.survey,23)
	var d: Dictionary = s.fleet.beacons.aurora
	for i in 8:
		assert(D.choose(s,1))
		var plan := D.plan(s)
		assert(D.adjust(s,plan.offset/plan.angle,.01) and D.start(s))
		s.advance(60.)
	assert(D.count(s)==8)
	set_meta("chapter",[23,s,"daybreak"])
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
	var paired := 0
	for frame in 360:
		if frame in [12,170]:
			var p: Vector2 = view.point(line,game,d.path[2])
			pull(p,p)
			var plan := D.plan(s)
			var rail: Vector2 = view.day.RAIL.get_center()
			pull(rail,rail+Vector2.RIGHT*view.day.WIDTH*plan.offset/plan.angle)
			pull(view.SEND.get_center(),view.SEND.get_center())
			assert(s.Beacons.High.active(s))
		var prior: Array = view.day.pulse.duplicate()
		game._process(1./30.)
		if view.day.pulse[0]>prior[0] and view.day.pulse[1]>prior[1]:
			print("Pair ",d.day.at," at frame ",frame)
			paired += 1
			var voice: int = game.voice
			view.day.reset()
			view.tick(line,game)
			assert(game.voice==voice)
		await process_frame
	assert(paired==2 and D.count(s)==10)
	game.free()
	await process_frame
	print("PASS: Daybreak audio")
	quit()
