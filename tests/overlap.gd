extends "res://tests/mill.gd"
## The roof wheel sometimes projects over the pickup. Replay each gesture
## from that view, including taps and a reversal across the pickup center.
var checks := 0

func exercise():
	var s = game.state
	var src: Vector2 = game.screen_point(game.bench_source())
	assert(game.socket_contains(src,2))
	var cash: float = s.brass
	assert(is_same(game.hud.target(src),"driver"))
	button(src,true)
	assert(game.placing and game.seating<0)
	button(src,false)
	assert(s.jobs.is_empty() and s.brass==cash and s.planned_job()<0)
	var angle: float = PI/2-game.yaw
	var rim := grip(angle)
	if grip(angle+PI).distance_to(src)>rim.distance_to(src):
		angle += PI
		rim = grip(angle)
	assert(is_same(game.hud.target(rim),"seat"))
	button(rim,true)
	assert(game.seating==2 and not game.placing)
	move(grip(angle+0.6))
	var held: float = s.seated[2]
	assert(absf(held-0.6)<0.001)
	move(src)
	assert(game.seating==2 and not game.placing)
	button(src,false)
	assert(s.seated[2]>=held and s.jobs.is_empty() and s.brass==cash)
	s.seated[2] = 0.0
	checks += 1

func run():
	root.disable_3d = true
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	site = 2
	var s = game.state
	s.muted = true
	s.projects[0] = 3
	for level in range(1,5):
		s.levels = [4,3,level,0]
		game.island.populate(s)
		game.act("home")
		game._process(0)
		game.automatic = false
		game.hud.mouse = Vector2.ZERO
		s.brass = 5000
		var axis: Vector3 = game.socket_face(2)-game.bench_source()
		var bearing := atan2(axis.x,axis.z)
		for size in [10.0,game.zoom,28.0]:
			game.zoom = size
			game.pitch = asin(axis.normalized().y)
			for offset in [-0.04,0.0,0.04]:
				game.yaw = bearing+offset
				game.update_camera()
				game.hud.queue_redraw()
				await process_frame
				exercise()
	assert(checks==36)
	print("PASS: overlapping Skyport controls | ",checks," views with pickup, tap and hand lift")
	quit()
