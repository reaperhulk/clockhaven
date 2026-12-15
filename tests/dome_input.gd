extends "res://tests/rim.gd"
## Replay integer pointer events, with the same per-frame governor as
## play. The motor is unclutched while the roof is in hand.
func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [2,2,3,0]
	s.projects = [3,1,0,0,0]
	s.brass = 3290
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(2)
	settle()
	assert(s.invest(2,1,1))
	for i in 2400:
		if s.dome_drive(2): break
		game._process(0.05)
	assert(s.dome_drive(2) and game.dial_ready())
	if OS.get_environment("DOME_INPUT_FILM"):
		await record(s)
		quit()
		return
	var left: float = s.dial_remaining(2)*s.DOME_RATIO
	var misses := 0
	var runs := 0
	for hz in [30,60,90,120,144]:
		var failures := 0
		var count := ceili(hz*left)
		for j in 12:
			game.yaw = j*TAU/12
			for tilt in [0.28,0.68,1.4]:
				game.pitch = tilt
				game.update_camera()
				var mark: Vector2 = game.dial_mark()
				for k in 9:
					var offset := Vector2.ZERO if k==8 else Vector2.from_angle(k*PI/4)*9
					var start := (mark+offset).round()
					for direct in [false,true]:
						var end: Vector2 = game.dial_mark(left)
						var path := PackedVector2Array()
						for i in range(1,count+1):
							var t := float(i)/count
							var p: Vector2 = start.lerp(end,t) if direct else game.dial_mark(left*t)+(start-mark)*(1-t)
							path.append(p.round())
						game.state = s.simulation_copy()
						game.rim_budget = 0
						button(start,true)
						assert(game.turning_dial and game.state.couplings[1]==0)
						var ticks := 0
						for p in path:
							ticks += 1
							game.refill_rim(1.0/hz)
							move(p)
							var work: float = game.state.shafts[1]-s.shafts[1]
							assert(work<=ticks*4.0/hz+0.00001)
							if not game.turning_dial: break
						if game.dial_ready(): failures += 1
						button(path[-1],false)
						assert(game.state.couplings[1]==1)
						game.state = s
						runs += 1
		print(hz," Hz | ",failures," missed stops")
		misses += failures
	assert(misses==0 and runs==3240)
	flick(s)
	print("PASS: Dome input | ",runs," integer strokes, capped flicks, idle and regrip")
	quit()

func flick(s):
	var pick: Vector2 = game.dial_mark()
	var goal: Vector2 = game.dial_mark(s.dial_remaining(2)*s.DOME_RATIO)
	var shaft: float = s.shafts[1]
	button(pick,true)
	game.refill_rim(0.5)
	move(goal)
	var held: float = s.shafts[1]
	assert(is_equal_approx(held-shaft,0.14))
	assert(game.turning_dial and game.orbit_grip.least==0)
	for i in 30:
		game.refill_rim(1.0/60)
		move(goal)
		move(pick)
	assert(s.shafts[1]==held)
	button(pick,false)
	assert(s.couplings[1]==1)
	# A second grab in the same frame shares the remaining budget.
	game.refill_rim(1.0/60)
	button(game.dial_mark(),true)
	move(goal)
	button(goal,false)
	button(game.dial_mark(),true)
	move(goal)
	assert(absf(s.shafts[1]-held-4.0/60)<0.00001)
	button(goal,false)
	assert(s.couplings[1]==1)

var cursor
var frame := 0

func capture(p: Vector2, down: bool):
	cursor.show_at(p,down)
	game._process(1.0/30)
	await RenderingServer.frame_post_draw
	var path := OS.get_environment("DOME_INPUT_FILM").path_join("%03d.jpg"%frame)
	assert(root.get_texture().get_image().save_jpg(path,0.96)==OK)
	frame += 1

func record(s):
	assert(DisplayServer.get_name()!="headless")
	DirAccess.make_dir_recursive_absolute(OS.get_environment("DOME_INPUT_FILM"))
	cursor = preload("res://tests/pointer.gd").new()
	game.hud.add_child(cursor)
	for i in 12: await capture(game.dial_mark(),false)
	var goal: Vector2 = game.dial_mark(s.dial_remaining(2)*s.DOME_RATIO).round()
	button(game.dial_mark(),true)
	move(goal)
	var held: float = s.shafts[1]
	for i in 35: await capture(goal,true)
	assert(game.turning_dial and s.shafts[1]==held)
	button(goal,false)
	for i in 18:
		await capture(goal.lerp(game.dial_mark()+Vector2(8,4),smoothstep(0,17,i)),false)
	var mark: Vector2 = game.dial_mark()
	var pick := (mark+Vector2(8,4)).round()
	var span: float = s.dial_remaining(2)*s.DOME_RATIO
	var path := PackedVector2Array()
	for i in range(1,31):
		var t := i/30.0
		path.append((game.dial_mark(t*span)+(pick-mark)*(1-t)).round())
	button(pick,true)
	for p in path:
		move(p)
		await capture(p,true)
	assert(not game.turning_dial and s.couplings[1]==1 and s.progress(5)>=s.DOME_STOP)
	button(goal,false)
	for i in 24: await capture(goal,false)
	print("PASS: off-center regrip | ",frame," frames")
