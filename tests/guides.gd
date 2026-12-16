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
	print("PASS: constellation guides and 15 replay routes")
	quit()
