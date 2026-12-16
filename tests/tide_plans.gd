extends "res://tests/bench.gd"
## Pick up the handle on both sides of payment. Keep the hand on it
## during funding and verify the selected motor clutch on release.

func grip(step: int, delta: float) -> Vector2:
	var progress: float = game.state.progress(6)
	if not step: return game.gate_mark(progress+delta)
	return game.dial_mark(delta,1)

func check_grip(step: int, slot: int):
	var s = game.state
	s.projects[2] = step
	s.jobs.clear()
	s.couplings[2] = 0
	s.prepared[2] = 0
	s.brass = 0
	game.hud.timer = 0
	game.island.populate(s)
	game.fly_to(3)
	settle()
	assert(s.stage(3,slot))
	s.turn_rim(3,100)
	assert(is_equal_approx(s.progress(6),0.25))
	if slot==1:
		s.brass = s.tooling_price(3)*0.65
		game._process(0)
		await photo("tide-countdown-"+str(step))
	s.brass = s.tooling_price(3)-1
	game._process(0)
	assert(not s.tool_ready(3))
	assert(s.pull_gate(1)==0 and s.turn_dial(1,3)==0)
	if slot==1: await photo("tide-wait-"+str(step))
	s.brass += 1
	game._process(0)
	assert(s.tool_ready(3))
	if slot==1: await photo("tide-ready-"+str(step))
	var point := grip(step,0)
	assert(game.hud.target(point)=="rim")
	button(point,true)
	assert(game.turning_rim==3 and game.turning_dial==bool(step))
	var shaft: float = s.shafts[2]
	var fork: float = s.turns[2][slot-1]
	for i in 8:
		game._process(1.0/60)
		move(grip(step,0.025 if step else 0.005))
	var seat: float = s.TIDE_SEAT if step else s.FIRST_GATE
	var at: float = s.progress(6)
	assert(at>0.25 and at<seat)
	assert(is_equal_approx(s.turns[2][slot-1]-fork,(s.shafts[2]-shaft)/s.gearing(slot)))
	if slot==1:
		for i in 120:
			game._process(1.0/60)
			if not s.tool_ready(3): break
			move(grip(step,0.025 if step else 0.005))
		assert(is_equal_approx(s.progress(6),seat))
		button(grip(step,0),false)
		await photo("tide-seated-"+str(step))
		s.cancel_order()
		assert(s.stage(3,slot) and is_equal_approx(s.progress(6),seat))
		at = s.progress(6)
	s.brass = s.order_price()
	game._process(1.0/60)
	assert(s.jobs.has(6) and s.tool_ready(3))
	if slot==1:
		assert(s.progress(6)>at and s.couplings[2]==slot)
		at = s.progress(6)
		button(grip(step,0),true)
	assert(game.turning_rim==3 and is_equal_approx(s.progress(6),at))
	for i in 5:
		move(grip(step,0.025 if step else 0.005))
		game._process(1.0/60)
	assert(not s.couplings[2] and s.progress(6)>at)
	button(grip(step,0),false)
	assert(s.couplings[2]==slot)
	print("Tideforge ",step," slot ",slot," through ",at," to ",s.progress(6))

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game.state.levels = [4,3,3,1]
	game.state.projects = [3,3,0,0,0]
	game.state.muted = true
	for step in 2:
		for slot in [1,2]: await check_grip(step,slot)
	print("PASS: Tideforge early grips, reseating and motor handoff")
	quit()
