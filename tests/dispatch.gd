extends "res://tests/north_input.gd"
## Dispatch under a changing load without assigning the shaft angle.
func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	map = game.north
	const Bench = preload("res://benchmark.gd")
	Bench.prepare_stage(game,"complete")
	Bench.prepare_stage(game,"northreach")
	s.north[9] = 0
	s.brass = 500000
	assert(N.start(s,9))
	game._process(.1)
	await capture("lifting")
	var dock: Vector2 = map.freight_point(game,3,true)
	click(dock,true,false)
	click(dock,false,false)
	settle()
	assert(map.following and map.selected==3)
	click(map.freight_point(game,3,false),true,false)
	assert(map.freight_drag)
	key(KEY_F1)
	assert(game.controls_open and not map.freight_drag)
	click(map.freight_point(game,3,true),false,false)
	assert(s.freight.is_empty())
	await capture("freight-help")
	key(KEY_ESCAPE)
	assert(not game.controls_open)
	for n in 600:
		if s.north_left<.5: break
		game._process(.1)
	assert(s.north_left>0 and s.north_left<.5)
	var base: Vector2 = map.freight_point(game,3,false)
	dock = map.freight_point(game,3,true)
	click(base,true,false)
	assert(map.freight_drag)
	game._process(1.0)
	print("Lift complete | selected ",map.selected," following ",map.following," holding ",map.freight_drag)
	assert(s.north[9]==1 and map.selected==3 and map.freight_drag and map.following)
	click(dock,false,false)
	assert(s.freight.has(3))
	# Use the same paid trip for a stall, governor handoff and spring boost.
	for mode in ["stall","governor","spring","reduction"]:
		var trial = s.simulation_copy()
		trial.governor = mode=="governor"
		trial.couplings[4] = 2 if mode=="stall" else 1
		trial.drive = mode=="stall"
		trial.reserve = 1.0 if mode=="spring" else 0.0
		assert(N.start(trial,9))
		if trial.governor:
			trial.north_left = N.change_at(trial,9)+.3
			assert(trial.couplings[4]==1)
		var eta: float = trial.freight_seconds(3)
		print(mode," forecast ",eta)
		if mode=="stall":
			assert(is_inf(eta))
			trial.advance(90)
			assert(not trial.delivered(3) and trial.speed==0)
			continue
		assert(eta>0 and is_finite(eta))
		trial.advance_offline(eta-.001)
		if trial.governor: assert(trial.couplings[4]==2)
		assert(not trial.delivered(3))
		trial.advance(.002)
		assert(trial.delivered(3))
	# Measure travel on both bends and both straights through an actual shift.
	map.hint_age = 0
	var line = map.sites[3].tram
	var cart = line.loads[s.freight[3].cart]
	var old: Vector3 = cart.position
	var shift := false
	var samples := 0
	for frame in 2000:
		var shaft: float = s.shafts[4]
		if not shift and s.freight_progress(3)>.4:
			shift = true
			map.action(game,"overdrive")
			await capture("tracking")
			key(KEY_ESCAPE)
			settle()
			await capture("transit")
			shaft = s.shafts[4]
			old = cart.position
		game._process(1./60)
		var distance: float = old.distance_to(cart.position)
		var arc: float = (s.shafts[4]-shaft)*line.R
		assert(absf(distance-arc)<.0001)
		old = cart.position
		samples += 1
		if s.delivered(3): break
	print("Tracked ",samples," carrier samples through shift")
	assert(shift and s.delivered(3) and map.hint.contains("Foundry"))
	await capture("receipt")
	print("PASS: concurrent dispatch")
	quit()
