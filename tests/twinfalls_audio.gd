extends "res://tests/industrial_route.gd"
## Separate the pump, hoist and water sounds using one real basin.
## Advance the shaft faster between gestures, leaving the mixer at 30 Hz.
const Falls = preload("res://twinfalls.gd")

func run():
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,11)
	s.muted = true
	set_meta("chapter",[11,s,""])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	key(KEY_ESCAPE)
	settle()
	key(KEY_ENTER)
	settle()
	var view = map.sunline.falls
	var route = preload("res://tests/twinfalls.gd").new()
	for i in 7:
		var plan := route.solution(s,i,true)
		for k in 2: assert(Falls.fit(s,k,plan[k]))
		if i==6:
			assert(plan[2]>=6)
			break
		assert(Falls.send(s,plan[2]))
		s.advance_offline(90.)
		assert(Falls.count(s)==i+1)
	settle()
	settle()
	game.chamber.level = 0
	game.race_sound.level = 0
	s.muted = false
	var ended := -1
	for frame in 390:
		if frame==30:
			pull(view.SLIDER,view.stop(route.solution(s,6,true)[2]))
			assert(Falls.active(s))
		if frame==78:
			pull(view.head(game),view.outlet(game,0))
			assert(s.fleet.falls.primed[1]==0)
		if frame==142:
			assert(Falls.can_bypass(s))
			var voice: int = game.voice
			pull(view.freight(game,1),view.outlet(game,0))
			assert(game.voice==voice and Falls.can_bypass(s))
		if frame==165:
			pull(view.freight(game,1),view.outlet(game,1))
			assert(s.fleet.falls.bypass==1)
		wait_for_drive(.23 if (frame>=78 and frame<142) or frame>=165 else 1./30.)
		if ended<0 and Falls.count(s)==7:
			ended = frame
			var voice: int = game.voice
			view.tick(map.sunline,game)
			assert(game.voice==voice)
		await process_frame
	assert(ended>183 and ended<310)
	print("PASS: Twinfalls mix | ",ended)
	game.free()
	quit()
