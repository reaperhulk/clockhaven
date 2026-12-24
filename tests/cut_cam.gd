extends "res://tests/map_parallel.gd"
const State = preload("res://kingdom.gd")

func setup(s):
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,0,0,0]
	s.couplings = [1,1,0,0,0]
	s.bridge_gears = [State.WINDMILL_CLUTCH]
	s.brass = 10050.

func restore(s):
	var cfg := ConfigFile.new()
	for name in s.SAVE_KEYS: cfg.set_value("town",name,s.get(name))
	var disk := ConfigFile.new()
	assert(disk.parse(cfg.encode_to_text())==OK)
	var loaded := State.new()
	loaded.restore_config(disk,0.)
	return loaded

func check_precision():
	var s := State.new()
	setup(s)
	assert(s.invest(3,0,1))
	var now := s.bridge_route(4,1,0)
	var timed := s.bridge_route(4,1,1)
	var queue := s.bridge_route(4,1,2)
	assert(now.finish<timed.finish and timed.finish<queue.finish)
	assert(not now.fine and timed.fine and not queue.gears)
	assert(not s.bridge_route(4,2,1).fine)
	assert(s.stage_cut(4,1))
	var loaded = restore(s)
	assert(loaded.cut_order())
	var copy = loaded.simulation_copy()
	copy.cancel_order()
	assert(not copy.order and not copy.jobs[6].has("cut_index"))
	assert(copy.stage_after(4,1) and not copy.cut_order())
	var delay: float = loaded.funding_seconds(false)
	assert(delay>1 and delay<timed.finish)
	var paused = loaded.simulation_copy()
	assert(paused.uncouple(3))
	paused.advance_offline(60.)
	assert(paused.cut_order() and not paused.jobs.has(7))
	assert(paused.fit(3,1))
	paused.advance_offline(60.)
	assert(paused.precision_gear(1))
	loaded.advance_offline(delay-.001)
	assert(loaded.cut_order() and loaded.brass>=5150)
	loaded.advance_offline(.002)
	assert(not loaded.order and loaded.jobs.size()==2)
	loaded.advance_offline(timed.finish-delay-.001+.00001)
	assert(not loaded.jobs and loaded.precision_gear(1))
	assert(absf(loaded.brass-timed.brass)<.01)
	var step := .017
	for i in ceili(60./step): s.advance(step)
	assert(s.precision_gear(1) and s.bridge_gears.size()==2)
	var gear = restore(s)
	assert(gear.precision_gear(1))
	var base: float = gear.stall_torque()
	assert(gear.fit_bridge_gear(1,3) and gear.stall_torque()==base+3)
	assert(gear.fit_bridge_gear(1,4) and gear.stall_torque()==base and is_equal_approx(gear.bridge_yield(),.35))
	print("PASS: precision at %.3fs, %.2f brass, manual transfer and offline"%[timed.finish,timed.brass])

func run():
	check_plans()
	check_payoff()
	check_precision()
	sweep()
	check_handoff()
	if "--logic" in OS.get_cmdline_user_args():
		quit()
		return
	var folder := OS.get_environment("BRANCH_SHOTS")
	if folder: DirAccess.make_dir_recursive_absolute(folder)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	setup(s)
	s.brass = 1795.
	game.island.populate(s)
	game.act("home")
	game._process(1.)
	await capture("invitation")
	pull(3,1,true)
	var mill: Vector2 = game.hud.cut_cam.hub(game)
	assert(mill.is_finite())
	move(mill)
	await capture("plan",mill)
	button(mill,false)
	assert(s.pair_mode==1 and not s.jobs)
	game._process(3.)
	await capture("saving-pair")
	game._process(s.funding_seconds(s.drive)+.001)
	assert(s.cut_order() and s.jobs.has(6))
	await capture("first-paid")
	game.state = State.new()
	s = game.state
	setup(s)
	assert(s.invest(3,0,1))
	game.island.populate(s)
	game.act("home")
	game._process(1.)
	var cam = game.hud.cut_cam
	var cash: float = s.brass
	pull(4,2,true)
	var card: Vector2 = cam.card(1).get_center()
	move(card)
	await capture("wrong-pair",card)
	assert(cam.hint=="Try Reduction")
	button(card,false)
	assert(not s.order and s.brass==cash)
	pull(4,1,true)
	var hub: Vector2 = cam.hub(game)
	print("Windmill ",hub)
	assert(hub.is_finite())
	move(hub)
	await capture("windmill",hub)
	assert(cam.rows[1].fine)
	button(hub,false)
	assert(s.cut_order() and s.brass==cash)
	await capture("armed")
	var delay: float = s.funding_seconds(s.drive)
	game._process(delay+.1)
	assert(s.jobs.size()==2)
	await capture("engaged")
	game._process(8.)
	await capture("cutting")
	var finish: float = s.lift_path(s.simulation_copy(),6).finish
	print("Until final tooth ",finish)
	game._process(finish-.01)
	game._process(.011)
	assert("Precision" in game.hud.message)
	await capture("reward")
	game._process(60.)
	assert(s.precision_gear(1) and s.jobs.is_empty())
	game.hud.production.opened = true
	await capture("earned")
	var gear = game.hud.production.gears
	var start: Vector2 = gear.box(game.hud.production,game).position+Vector2(76,29)
	button(start,true)
	move(gear.socket(game,3))
	await capture("fit")
	button(gear.socket(game,3),false)
	assert(s.bridge_gears[1]==3 and s.bridge_torque()==3)
	print("PASS: Windmill precision cam")
	quit()

func sweep():
	var tested := 0
	var matched := 0
	var staged := 0
	for region in [3,4]:
		var active: int = 7-region
		for pair in [1,2]:
			for slot in [1,2]:
				for step in 4:
					for cash in [0,1]:
						for cam in [false,true]:
							var s := State.new()
							setup(s)
							s.projects[active-1] = step
							s.projects[region-1] = 3-step
							s.matching_angle = .73*TAU
							s.brass = s.lift_price(active+3)+s.lift_price(region+3)-cash*750
							assert(s.invest(active,step,pair))
							if cam and not s.toggle_cam(active): continue
							var quote := s.bridge_route(region,slot,1)
							if not quote.get("fine",false): continue
							assert(s.stage_cut(region,slot))
							if cam: staged += 1
							var offline = restore(s)
							offline.advance_offline(quote.finish+.000001)
							assert(offline.precision_gear(1) and not offline.jobs and not offline.order)
							assert(absf(offline.brass-quote.brass)<.01)
							var before: float = quote.finish-.00001
							while before>0:
								s.advance(minf(before,.071))
								before -= .071
							assert(not s.jobs.is_empty())
							s.advance(.000011)
							assert(not s.jobs and s.precision_gear(1))
							assert(absf(s.brass-quote.brass)<.01)
							tested += 1
							if pair!=slot: matched += 1
	print("Timed cuts ",tested," including mixed ",matched," and cam shifts ",staged)
	assert(tested>30 and matched and staged)

func check_handoff():
	var s := State.new()
	setup(s)
	s.bridge_gears.append(3)
	s.matching_angle = .5*TAU
	s.brass = 20000.
	assert(s.invest(4,0,1))
	assert(s.stage_cut(3,1))
	var manual = s.simulation_copy()
	assert(manual.fit_bridge_gear(0,4))
	manual.shift(true)
	manual.wind()
	manual.advance_offline(120.)
	assert(manual.precision_gear(2))
	s.advance(1.)
	s.shift(true)
	s.wind()
	s.advance_offline(120.)
	assert(s.precision_gear(2) and not s.precision_gear(1))
	assert(s.fit_bridge_gear(2,3) and s.bridge_torque()==5)
	s.rewind()
	assert(not s.precision_mask)
	# A late drop or a new purchase must never create a free gear.
	var late := State.new()
	setup(late)
	assert(late.invest(3,0,1))
	late.advance(10.)
	assert(not late.stage_cut(4,1) and not late.order)
	var spent := State.new()
	setup(spent)
	assert(spent.invest(3,0,1) and spent.stage_cut(4,1))
	spent.brass = 0.
	spent.advance_offline(120.)
	assert(not spent.jobs and spent.projects[3]==1 and not spent.precision_mask)
	print("PASS: third gear, winding, speed, late drop and missed payment")

func check_plans():
	for first in [3,4]:
		for mode in 3:
			for cash in [1795.,10050.]:
				var s := State.new()
				setup(s)
				s.brass = cash
				var q := s.pair_route(first,1,mode)
				assert(q and is_finite(q.finish) and q.fine==(mode==1),str([first,mode,cash,q]))
				assert(s.brass==cash and not s.order and not s.jobs)
				assert(s.plan_pair(first,1,mode))
				var disk = restore(s)
				assert(disk.pair_mode==mode)
				disk.advance_offline(q.finish+.000001)
				assert(not disk.jobs and not disk.order and disk.projects.slice(2,4)==[1,1])
				assert(absf(disk.brass-q.brass)<.01)
				var cancel = s.simulation_copy()
				cancel.cancel_order()
				cancel.advance(120.)
				assert(not cancel.jobs and not cancel.projects[2] and cancel.pair_mode==-1)
				if q.wait>.01:
					s.advance(q.wait-.01)
					assert(not s.jobs and s.order==first)
				s.advance(.011)
				assert(s.jobs.has(first+3) and s.pair_mode==-1)
				s.advance(q.finish-q.wait-(.001 if q.wait>.01 else .011)+.000001)
				assert(not s.jobs and s.precision_gear(1)==q.fine and absf(s.brass-q.brass)<.01)
	print("PASS: funded and unfunded pairs, both directions, cancellation and reload")

func sun_time(s,mode: int,seat: int) -> float:
	var trial = s.simulation_copy()
	var quote: Dictionary = trial.pair_route(3,1,mode)
	assert(trial.plan_pair(3,1,mode))
	var elapsed: float = quote.finish+.0001
	trial.advance(elapsed)
	if mode==1: assert(trial.precision_gear(1) and trial.fit_bridge_gear(1,seat))
	for site in [3,3,3,4,4,4,5,5,5,5]:
		elapsed += trial._wait_for_price(trial.lift_price(site+3))
		assert(trial.invest(site,trial.projects[site-1],1))
		elapsed += trial.lift_path(trial,site+3).finish
	assert(trial.complete(5))
	return elapsed

func check_payoff():
	const Campaign = preload("res://tests/campaign.gd")
	for cam in [-1,0]:
		var s := State.new()
		var bell := Campaign.campaign(Campaign.DIRECT.slice(0,15),5,false,s,false,false,cam,false,State.WINDMILL_CLUTCH)
		var quick := sun_time(s,0,0)
		var torque := sun_time(s,1,3)
		var brass := sun_time(s,1,4)
		print("Bell ",bell," cam ",cam," then Sun ",[quick,torque,brass])
		assert(brass<torque and torque<quick if cam<0 else torque<quick and quick<brass)
