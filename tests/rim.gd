extends "res://tests/route.gd"
## Back-drive every unfunded district using screen coordinates, including
## the wrap from +PI to -PI, and verify the powered takeover.
func point(angle: float) -> Vector2:
	return game.rim_center()+game.rim_radius()*Vector2(cos(angle),sin(angle)*sin(game.pitch))

func button(p: Vector2, down: bool):
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = p
	event.pressed = down
	game._input(event)

func move(p: Vector2):
	var event := InputEventMouseMotion.new()
	event.position = p
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._input(event)

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	game.island.populate(s)
	game._process(2)
	for region in range(1,6):
		var k := region-1
		var id := region+3
		game.fly_to(region)
		settle()
		var line = game.island.districts.lines[region]
		for step in s.PROJECTS[k].size():
			s.brass = 0
			game.build_project(step,1)
			game._process(0)
			var start: float = s.shafts[k]
			var old: float = s.turns[k][0]
			var angle: float = s.output_angle
			var initial := 2.85 if region not in [2,3] else -0.25
			button(point(initial),true)
			assert(game.turning_rim==region,"Missed rim in "+s.REGIONS[region])
			move(point(initial-0.1))
			assert(s.shafts[k]==start)
			move(game.rim_center())
			move(point(initial))
			assert(s.shafts[k]==start)
			for j in range(1,10): move(point(initial+j*0.1))
			button(point(initial+0.9),false)
			game._process(0)
			assert(absf(s.prepared[k]-0.9)<0.0001)
			assert(absf(s.turns[k][0]-old-1.35)<0.0001)
			assert(absf(s.shafts[k]-start-0.9)<0.0001)
			assert(s.brass==0 and s.output_angle==angle and not s.jobs.has(id))
			var before: float = s.progress(id)
			game.uncouple()
			assert(s.progress(id)==before and not s.order)
			game.build_project(step,2)
			button(point(initial),true)
			for j in range(1,121): move(point(initial+j*0.1))
			game._process(0)
			assert(absf(s.progress(id)-s.HAND_LIMIT)<1e-7)
			assert(s.turn_rim(region,TAU)==0 and not game.rim_ready())
			var pin: float = line.wheels[1][0].rotation.y
			var rim: float = game.island.cranks[id].rotation.y
			var saved: float = s.shafts[k]
			s.brass = s.order_price()
			game._process(0.00001)
			move(point(initial+0.2))
			button(point(initial+0.2),false)
			assert(s.jobs.has(id) and s.prepared[k]==0 and not s.order)
			assert(absf(s.progress(id)-s.HAND_LIMIT)<0.0001)
			assert(absf(s.shafts[k]-saved)<0.0001 and s.brass<1)
			assert(absf(wrapf(pin-line.wheels[1][0].rotation.y,-PI,PI))<0.0001)
			assert(absf(wrapf(rim-game.island.cranks[id].rotation.y,-PI,PI))<0.0001)
			game._process(180)
			assert(not s.jobs.has(id) and not game.island.cranks.has(id))
			settle()
		assert(s.complete(region))
	print("PASS: manual assembly, ratchet, refitting and automatic takeover across 18 lifts")
	quit()
