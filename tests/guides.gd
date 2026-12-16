extends "res://tests/north_input.gd"

const State = preload("res://kingdom.gd")
const Campaign = preload("res://tests/campaign.gd")

func replay(s, cadence: int) -> Vector2i:
	var time := 0
	for task in Campaign.DIRECT:
		var paid := false
		while time<1800:
			if s.starting() or time%cadence==0: s.wind()
			if not paid:
				paid = s.buy(task) if task<4 else s.invest(task-3,s.projects[task-4])
			s.advance(1.)
			time += 1
			if paid and s.jobs.is_empty(): break
		assert(paid and s.jobs.is_empty() and s.brass>=0)
	assert(s.complete(5))
	var sun := time
	# Keep the same main gear and Reduction through the northern lifts.
	s.couplings[4] = 1
	for town in 10:
		for stage in 3:
			assert(N.start(s,town))
			for step in 240:
				if time%cadence==0: s.wind()
				s.advance(1.)
				time += 1
				if s.north_site<0: break
			assert(s.north[town]==stage+1)
	return Vector2i(sun,time-sun)

func check_choices(s):
	assert(s.chart_choices()==15)
	var control = s.simulation_copy()
	control.north[9] = 2
	control.rewind()
	assert(control.guide==-1)
	var times := {}
	for i in range(-1,4):
		var trial = s.simulation_copy()
		if i<0: trial = control.simulation_copy()
		else:
			trial.rewind(i)
			assert(trial.learned_charts==15 and trial.guide==i)
			assert(trial.chart_choices()==15 and trial.next_guide(-1)==i)
			assert(trial.permanent()==control.permanent())
		for cadence in [1800,6,2]:
			var t := replay(trial.simulation_copy(),cadence)
			times[Vector2i(i,cadence)] = t
			print("Era 2 | ",i," | wind interval ",cadence," | sun ",t.x," s | north ",t.y," s")
		trial.levels = [3,2,0,0]
		assert(is_equal_approx(trial.stall_torque(),16. if i==0 else 12.))
		assert(is_equal_approx(trial.drag(),1.9/trial.FREE_SPEED*(.4 if i==1 else 1.)))
		# Fast main + Overdrive reflect 12.54 N·m at the windmill.
		# Lower viscous drag alone cannot start the same load.
		var mill = trial.simulation_copy()
		mill.projects[0] = 2
		mill.shift(true)
		mill.brass = 2000.
		assert(mill.invest(1,2,2))
		assert(mill.overloaded()==(i!=0))
		mill.advance(.5)
		assert((mill.speed>0)==(i==0))
		assert(trial.spring_multiplier()==1.)
		trial.reserve = 1.
		assert(is_equal_approx(trial.spring_multiplier(),1.4 if i==2 else 1.14))
		assert(is_equal_approx(trial.work_factor(),control.work_factor(int(i==3))))
		if i<0: continue
		trial.levels[3] = 1
		trial.rewind((i+1)%4)
		assert(trial.guide==(i+1)%4 and trial.learned_charts==15)
		assert(trial.reserve==0 and trial.stall_torque()==0)

	for cadence in [1800,6,2]:
		var base: Vector2i = times[Vector2i(-1,cadence)]
		for i in 4:
			var t: Vector2i = times[Vector2i(i,cadence)]
			if i==2 and cadence==1800: assert(t==base)
			else: assert(t.x<base.x-30)
			# Carry speed, reserve and winding cadence through the Sun.
			# The Key leaves northern travel alone, but arrival phase varies.
			if i==3: assert(absi(t.y-base.y)<=3)
			elif i!=2 or cadence!=1800: assert(t.y<base.y-20)

func choose(id: String):
	var p: Vector2 = game.hud.hits[id].get_center()
	click(p,true,false)
	click(p,false,false)

func lift_seconds(s) -> float:
	var trial = s.simulation_copy()
	assert(trial.buy(0))
	for frame in 6000:
		trial.advance(1./240.)
		if trial.levels[0]: return (frame+1)/240.
	return INF

func check_spring(s):
	var base = State.new()
	assert(base.turn_crank(3*TAU)==6 and base.reserve==0 and not base.can_charge())
	for guide in 4:
		var trial = s.simulation_copy()
		trial.guide = guide
		var clicks := ceili(trial.cost(0)/trial.starter_value())
		assert(trial.turn_crank(trial.CLICK*(clicks+.5))==clicks)
		assert(trial.priming_spring() and trial.reserve==0)
		var saved = trial.simulation_copy()
		assert(saved.queue_wind())
		saved.advance_offline(.2)
		assert(saved.reserve==2. and saved.queued_winds==0 and saved.input_angle==trial.input_angle)
		var before := lift_seconds(trial)
		assert(absf(before-game.hud.first_lift_seconds(trial))<.005)
		assert(not game.hud.prime_covered)
		var stepped = trial.simulation_copy()
		for j in 6:
			stepped.turn_crank(stepped.next_click_travel())
			var eta := float(game.hud.first_lift_seconds(stepped))
			assert(absf(eta-lift_seconds(stepped))<.005)
			if guide==3: assert(game.hud.prime_covered==(j>=2))
			var fast = stepped.simulation_copy()
			fast.shift(true)
			assert(absf(game.hud.prime_times[1]-lift_seconds(fast))<.005)
			assert(fast.buy(0))
			assert(is_equal_approx(game.hud.prime_torque[1],fast.shaft_capacity(true)))
			assert(is_equal_approx(game.hud.prime_torque[0],fast.shaft_capacity(false)))
		var angle: float = trial.input_angle
		var output_angle: float = trial.output_angle
		trial.turn_crank(-.12)
		trial.turn_crank(.12)
		assert(is_equal_approx(trial.stroke,trial.CLICK*.5))
		assert(trial.turn_crank(2*TAU)==6 and trial.reserve==trial.CAPACITY)
		trial.advance(10)
		assert(trial.speed==0 and trial.input_angle==angle and trial.output_angle==output_angle)
		assert(trial.brass==trial.cost(0) and not trial.queue_wind())
		var after := lift_seconds(trial)
		print("Starter guide ",guide," | ",before," s uncharged | ",after," s charged")
		assert(after<before and absf(after-game.hud.first_lift_seconds(trial))<.005)
		assert(game.hud.prime_covered)

	var city = game.island
	var clicks := ceili(s.cost(0)/s.starter_value())
	var start: float = s.crank
	var point: Vector2 = game.screen_point(city.handle.to_global(city.GRIP))
	click(point,true,false)
	assert(game.winding)
	for j in range(1,(clicks+3)*8+1):
		var a: float = start+j*s.CLICK/8.
		point = game.screen_point(city.handle.global_position+city.GRIP.rotated(Vector3.UP,-a))
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		game._input(motion)
		game._process(1./60.)
		if j==8*clicks: await capture("priming")
		if j==8*clicks+21: await capture("winding")
	click(point,false,false)
	assert(s.reserve==6. and s.brass==s.cost(0))
	await capture("half")
	if OS.get_environment("CHART_TEST_SAVES"):
		assert(s.save_game()==OK)
		var restored := State.new()
		restored.restore(0)
		assert(restored.priming_spring() and restored.reserve==6. and is_equal_approx(restored.crank,s.crank))
	game.act("ledger")
	await capture("spring-book")
	if output:
		choose("drive")
		assert(s.drive)
		await capture("spring-speed")
		choose("hand")
		assert(not s.drive)
		choose("wind")
	else: game.act("wind")
	assert(s.queued_winds==1 and s.reserve==6.)
	for j in 8: key(KEY_SPACE)
	assert(s.queued_winds==3)
	game._process(.6)
	assert(s.reserve==12. and s.queued_winds==0)
	await capture("spring-ready")
	if output: assert(not game.hud.hits.has("wind") and game.hud.hits.has(0))
	game.act("ledger")
	await capture("charged")
	pull(game.screen_point(game.bench_source()),game.screen_point(game.mount_point(0)))
	assert(s.jobs.has(0))
	game._process(.3)
	assert(s.speed>0 and s.reserve<12.)
	await capture("assisted")

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	map = game.north
	preload("res://benchmark.gd").prepare_stage(game,"complete")
	s.rewinds = 0
	s.north.fill(3)
	s.shafts[4] = 100.
	for town in map.chart.ROUTES:
		s.freight[town] = {"departure":80.,"arrival":90.,"first_star":99.99}
	assert(s.chart_choices()==0)
	s.freight[7].first_star = 95.
	assert(s.chart_choices()==4 and s.next_guide(0)==2)
	game.act("rewind")
	assert(game.hud.confirm and game.hud.next_star==2)
	await capture("one")
	game.act("star1")
	assert(game.hud.next_star==2)
	game.act("no")
	assert(s.guide==-1 and s.learned_charts==0)
	for town in map.chart.ROUTES: s.freight[town].first_star = 95.
	check_choices(s)
	game.act("rewind")
	await capture("all")
	if output: choose("star3")
	else: game.act("star3")
	assert(game.hud.next_star==3)
	await capture("key")
	if output: choose("yes")
	else: game.act("yes")
	for j in 16: game._process(.1)
	assert(s.guide==3 and s.rewinds==1 and s.learned_charts==15)
	assert(s.freight.is_empty() and s.chart_choices()==15)
	if OS.get_environment("CHART_TEST_SAVES"):
		assert(s.save_game()==OK)
		var restored := State.new()
		restored.restore(0)
		assert(restored.guide==3 and restored.chart_choices()==15)
		# An older save has no learned charts. Loading it over a newer
		# session must not keep either the guide or its mechanical effect.
		var cfg := ConfigFile.new()
		assert(cfg.load(State.SAVE)==OK)
		for field in ["guide","learned_charts"]: cfg.erase_section_key("town",field)
		assert(cfg.save(State.SAVE)==OK)
		restored.restore(0)
		assert(restored.guide==-1 and restored.learned_charts==0)
	await capture("next")
	game.act("ledger")
	await capture("book")
	game.act("ledger")
	settle()
	await check_spring(s)
	print("PASS: constellation guides and 15 replay routes")
	quit()
