extends "res://tests/north_input.gd"

const State = preload("res://kingdom.gd")

func drive(s,burst: bool):
	var a = s.simulation_copy()
	assert(a.spring_pull(burst))
	assert(a.reserve==0 and a.queued_winds==3)
	a.advance(.04)
	assert(a.reserve==0 and a.motor_torque()==a.stall_torque())
	var cfg := ConfigFile.new()
	for k in a.SAVE_KEYS: cfg.set_value("town",k,a.get(k))
	var b := State.new()
	b.restore_config(cfg,0.)
	assert(b.spring_burst==burst)
	var delay: float = a.next_click_travel()/a.TAP_SPEED
	a.advance(delay)
	var engaged: float = a.input_angle
	a.advance(.46-delay)
	b.advance_offline(.46)
	assert(a.reserve>0 and a.queued_winds==0 and a.spring_burst==burst)
	var turns: float = a.reserve*a.charge_angle()+a.input_angle-engaged
	assert(absf(turns-TAU*(1 if burst else 3))<1e-5,str(turns))
	if burst: assert(not a.queue_wind() and not a.spring_pull(true))
	for i in 720: a.advance(.05)
	b.advance_offline(36.)
	assert(absf(a.brass-b.brass)<.0001)
	assert(absf(a.output_angle-b.output_angle)<.00001)
	assert(a.reserve==0 and not a.spring_burst and a.wind_slots()==3)

func held_drums() -> State:
	# The waterwheel and trade masts can hold even a fully wound
	# spring on Speed. Regear the existing charge without a new click.
	var s := State.new()
	s.levels = [4,2,3,1]
	s.projects = [3,3,2,3,0]
	s.brass = 2e6
	assert(s.invest(3,2,2))
	s.advance(10.)
	assert(s.invest(4,3,1))
	s.shift(true)
	s.advance(10.)
	assert(s.spring_pull(false))
	s.advance(4.)
	assert(s.speed==0 and s.reserve==s.CAPACITY and s.overloaded())
	return s

func check_stall():
	var s := held_drums()
	var from := s.input_angle
	var crank := s.crank
	var before := s.shafts.duplicate()
	assert(s.spring_pull(true) and not s.queued_winds)
	assert(s.speed==0 and s.input_angle==from and not s.overloaded())
	s.advance(3.)
	assert(s.speed>0 and s.crank==crank and s.shafts[2]>before[2] and s.shafts[3]>before[3])
	assert(is_equal_approx(s.input_angle-from,(s.CAPACITY-s.reserve)*s.charge_angle()))
	print("PASS: burst starts two stalled drums without another winding")

func check_work():
	var s := State.new()
	assert(not s.spring_pull(true))
	s.levels = [4,1,0,0]
	s.projects[0] = 3
	for fast in [false,true]:
		s.drive = fast
		drive(s,false)
		drive(s,true)
		for charge in [1.,5.,12.]:
			s.reserve = charge
			var work: float = (s.motor_torque()-s.stall_torque())*charge*s.charge_angle()
			s.spring_burst = true
			assert(is_equal_approx(work,(s.motor_torque()-s.stall_torque())*charge*s.charge_angle()))
			s.spring_burst = false
		s.reserve = 0
	print("Equal spring work, real click delay, save and offline discharge")

func move_fork(p: Vector2):
	var move := InputEventMouseMotion.new()
	move.position = p
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._input(move)

func check_shift_pull(panel,origin: Vector2):
	var fork = panel.spring_fork
	for burst in [false,true]:
		var s := held_drums()
		game.state = s
		s.muted = true
		game.island.populate(s)
		game.fly_to(3)
		settle()
		assert(panel.active_id(game)==6 and s.overloaded() and s.drive)
		var angle := s.input_angle
		var shaft := s.output_angle
		var shifts: int = game.shifts
		var focus: Vector3 = game.focus
		click(origin,true,false)
		move_fork(origin+Vector2.DOWN*60)
		if not burst:
			move_fork(fork.box(false).get_center())
			await capture("restart-guide")
		var end: Vector2 = fork.shift_box(burst).get_center()
		move_fork(end)
		await capture("restart-burst" if burst else "restart-long")
		var expected: float = fork.quote(s,6,burst,true)
		assert(is_finite(expected) and s.input_angle==angle and s.drive)
		if output:
			assert(is_equal_approx(fork.shifted[int(burst)],expected))
			assert(not is_finite(fork.times[0]))
		click(end,false)
		assert(not s.drive and game.shifts==shifts+1 and s.spring_burst==burst)
		assert(s.input_angle==angle and s.output_angle==shaft and not s.queued_winds)
		assert(is_equal_approx(fork.peak(s,burst,false),s.shaft_capacity(false)))
		assert(not s.overloaded() and game.focus.is_equal_approx(focus))
		s.advance(expected-.02)
		assert(s.jobs.has(6))
		s.advance(.04)
		assert(not s.jobs.has(6))
		print("Spring restart | Burst ",burst," | ",expected," s")
	# An empty spring still needs every physical stroke after shifting.
	var empty := held_drums()
	empty.reserve = 0.
	game.state = empty
	var before := empty.input_angle
	var count := empty.wind_slots()
	var expected: float = fork.quote(empty,6,true,true)
	click(origin,true,false)
	move_fork(origin+Vector2.DOWN*60)
	click(fork.shift_box(true).get_center(),false)
	assert(not empty.drive and empty.queued_winds==count and empty.spring_burst)
	assert(empty.reserve==0. and empty.input_angle==before)
	empty.advance(expected-.02)
	assert(empty.jobs.has(6))
	empty.advance(.04)
	assert(not empty.jobs.has(6))
	# The chosen gear must still be the alternative when the drag ends.
	var stale := held_drums()
	game.state = stale
	click(origin,true,false)
	move_fork(origin+Vector2.DOWN*60)
	assert(fork.held)
	stale.shift(false)
	click(fork.shift_box(true).get_center(),false)
	assert(not stale.drive and not stale.spring_burst and not fork.held)

func run():
	check_spare_claim()
	check_work()
	check_stall()
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	map = game.north
	var panel = game.hud.production
	var fork = panel.spring_fork
	var origin: Vector2 = panel.KEY_CITY.get_center()
	await transfer_press(fork)
	if "--transfer" in OS.get_cmdline_user_args():
		report_captures()
		quit()
		return
	await opening_fork(panel,origin)
	await check_shift_pull(panel,origin)
	for burst in [false,true]:
		var s := State.new()
		game.state = s
		s.muted = true
		s.levels = [4,2,3,1]
		s.projects = [3,3,2,0,0]
		s.brass = 2e6
		assert(s.invest(3,2,2))
		if burst:
			s.advance(10.)
			assert(s.phase_index(6)==1)
		game.island.populate(s)
		game.fly_to(3)
		settle()
		var focus: Vector3 = game.focus
		click(origin,true,false)
		move_fork(origin+Vector2(0,64))
		assert(fork.held)
		key(KEY_ESCAPE)
		click(origin,false)
		assert(not fork.held and not s.queued_winds)
		var before := s.input_angle
		var long: float = fork.quote(s,6,false)
		var high: float = fork.quote(s,6,true)
		print("Tidal wheel | phase ",s.phase_index(6)," | long ",long," | burst ",high)
		assert((high<long)==burst and s.input_angle==before)
		click(origin,true,false)
		var end: Vector2 = fork.box(burst).get_center()
		move_fork(end)
		await capture("wheel" if burst else "axle")
		click(end,false)
		assert(s.queued_winds==3 and s.spring_burst==burst)
		game._process(.4)
		assert(game.focus.is_equal_approx(focus))
		await capture("burst" if burst else "long")
		var finish := high if burst else long
		s.advance(finish-.42)
		assert(s.jobs.has(6))
		s.advance(.04)
		assert(not s.jobs.has(6))
	# Cancel a drop if the lift finishes under the pointer.
	var s = game.state
	assert(s.invest(3,3,1))
	click(origin,true,false)
	move_fork(origin+Vector2(0,64))
	assert(fork.held)
	s.advance(200.)
	click(fork.box(true).get_center(),false)
	assert(not s.spring_burst and not s.queued_winds)
	game.island.populate(s)
	game.fly_to(0)
	settle()
	key(KEY_K)
	settle()
	assert(map.browsing)
	var map_key: Vector2 = panel.KEY_MAP.get_center()
	click(map_key,true,false)
	move_fork(map_key+Vector2(0,60))
	assert(fork.held)
	var dest: Vector2 = fork.box(true).get_center()
	move_fork(dest)
	await capture("map")
	click(dest,false)
	assert(s.spring_burst and s.queued_winds==3 and map.browsing)
	game._process(1.)
	key(KEY_SPACE)
	assert(s.queued_winds==0 and s.spring_burst)
	report_captures()
	print("PASS: spring fork, both phases and physical winding")
	quit()

func first_mill():
	var s := State.new()
	for i in 6:
		assert(s.wind())
		s.advance(1.)
	s.advance(2.)
	assert(s.buy(0))
	s.workshop_elapsed(0)
	s.advance(2.)
	return s

func reload_town(s):
	var cfg := ConfigFile.new()
	for k in s.SAVE_KEYS: cfg.set_value("town",k,s.get(k))
	var disk := ConfigFile.new()
	assert(disk.parse(cfg.encode_to_text())==OK)
	var saved := State.new()
	saved.restore_config(disk,0.)
	return saved

func check_spare_claim():
	var s = first_mill()
	assert(s.cost(1)==26 and not s.spring_unlocked())
	assert(s.plan_workshop(1))
	s.advance_offline(60.)
	assert(s.levels[1]==1 and s.buy(0))
	s.advance_offline(30.)
	assert(not s.spring_unlocked() and not s.spring_pull(true))
	for rank in [3,4]:
		assert(s.buy(0))
		s.advance_offline(30.)
		assert(s.spring_unlocked()==(rank==4))
	var pending = first_mill()
	pending._wait_for_price(13)
	assert(pending.plan_workshop(1) and pending.buy(0))
	var saved = reload_town(pending)
	saved.workshop_elapsed(0)
	assert(not saved.spring_unlocked() and saved.spare_reserved)
	saved.cancel_order()
	assert(saved.spring_unlocked() and saved.cost(1)==38)
	pending.advance_offline(90.)
	assert(not pending.spring_unlocked() and pending.levels[1]==1)
	print("PASS: one spare for the spring fork or the discounted press")

func pull_roof(s,fork):
	var a: Vector2 = fork.source(game)
	var cap = game.island.roof_coupling
	await capture("roof-spring")
	assert(fork.route_ready(game) and not fork.offer(game))
	assert(cap.visible and cap.rotation.is_equal_approx(game.island.mill_wheels[0].rotation))
	for option in [-5,-4,-3,-2,-1,0,1]:
		var trial = s.simulation_copy()
		game.state = trial
		var end: Vector2 = fork.destination(game,option!=0)
		var expected: float = fork.quote(trial,1,option==1)
		var funds: float = trial.brass
		var camera: Vector3 = game.focus
		click(a,true,false)
		assert(fork.routing and not fork.moving and not game.placing)
		move_fork(end)
		if option==-5:
			trial.reserve = trial.CAPACITY
			assert(fork.route_choice(game,fork.destination(game,false))==-1)
			assert(fork.route_choice(game,end)==1)
			end = fork.destination(game,false)
		elif option==-4: trial.shift(not trial.drive)
		elif option==-3:
			trial.advance_offline(30.)
			assert(trial.levels[1])
		elif option==-2: key(KEY_ESCAPE)
		elif option==-1: end = Vector2(12,400)
		else:
			await capture("roof-burst" if option else "roof-long")
			assert(fork.route_choice(game,end)==option and not trial.queued_winds)
			if output: assert(is_equal_approx(expected,fork.times[option]))
		click(end,false)
		assert(not fork.routing and not game.dragging and game.focus==camera)
		if option<0:
			assert(not trial.queued_winds and not trial.spring_burst)
			continue
		assert(trial.brass==funds and trial.spare_in_mill and trial.reserve==0)
		assert(trial.queued_winds==6 and trial.spring_burst==bool(option))
		var saved = reload_town(trial)
		saved.advance_offline(expected+.005)
		trial.advance(expected-.005)
		assert(trial.jobs.has(1))
		trial.advance(.01)
		assert(trial.levels[1]==1 and absf(saved.brass-trial.brass)<.001)
		print("Roof pull ",option," | ",expected,"s")
	game.state = s
	print("PASS: roof spring pulls and cancelled drops")

func opening_fork(panel,origin: Vector2):
	var s = first_mill()
	game.state = s
	s.muted = true
	game.island.populate(s)
	game.reset_view()
	settle()
	await capture("first-choice")
	assert(s.plan_workshop(0))
	s.workshop_elapsed(0)
	assert(s.spring_unlocked() and s.cost(1)==38)
	assert(s.plan_workshop(1))
	game.island.populate(s)
	game.reset_view()
	settle()
	var fork = panel.spring_fork
	for funded in [false,true]:
		if funded:
			s.advance(s.funding_seconds(s.drive)+.001)
			game.island.populate(s)
			game._process(s.simulation_copy().workshop_elapsed(1).y*.5)
		var baseline: float = fork.quote(s,1)
		var long: float = fork.quote(s,1,false)
		var high: float = fork.quote(s,1,true)
		print("Press funded ",funded," | no pull, long, burst ",[baseline,long,high])
		assert((high<long)==funded and maxf(long,high)<baseline)
		if funded: await pull_roof(s,fork)
		click(origin,true,false)
		move_fork(origin+Vector2.DOWN*64)
		assert(fork.held)
		var end: Vector2 = fork.box(funded).get_center()
		move_fork(end)
		await capture("press-lifting" if funded else "press-saving")
		if output: assert(is_equal_approx(fork.unassisted,baseline))
		if not funded:
			key(KEY_ESCAPE)
			click(end,false)
			assert(not s.queued_winds)
			continue
		click(end,false)
		assert(s.queued_winds==6 and s.spring_burst)
		var copy = reload_town(s)
		assert(copy.spring_unlocked() and copy.spring_burst)
		copy.advance_offline(high+.001)
		s.advance(high-.001)
		assert(s.jobs.has(1))
		s.advance(.002)
		assert(copy.levels[1]==1 and s.levels[1]==1)
		assert(absf(copy.brass-s.brass)<.001)
		s.levels[3] = 1
		s.rewind()
		assert(not s.spare_in_mill)

func transfer_press(fork):
	var s = first_mill()
	game.state = s
	s.muted = true
	assert(s.plan_workshop(0))
	s.workshop_elapsed(0)
	game.island.populate(s)
	game.reset_view()
	settle()
	s.brass = 4.
	await capture("spare-roof")
	var a: Vector2 = fork.source(game)
	var b: Vector2 = fork.bearing(game)
	assert(fork.offer(game))
	var cap = game.island.roof_coupling
	assert(cap.visible and cap.get_parent()==game.island.spindle)
	assert(cap.rotation.is_equal_approx(game.island.mill_wheels[0].rotation))
	var blocked = s.simulation_copy()
	assert(blocked.spring_pull(true) and not blocked.move_spare())
	assert(blocked.workshop_order<0 and blocked.spare_in_mill and not blocked.spare_reserved)
	game.hud.mouse = a
	await capture("spare-hover")
	click(a,true,false)
	assert(fork.moving)
	move_fork(a.lerp(b,.46))
	game._process(.02)
	assert(cap.global_basis.is_equal_approx(fork.lift_basis))
	assert(game.screen_point(cap.to_global(Vector3.UP*.064)).distance_to(fork.pointer)<1.)
	await capture("spare-moving")
	if not output: fork.compare_spare(s)
	for option in 3:
		var swap := option==1
		var live = s.simulation_copy()
		assert(live.move_spare() if swap else live.plan_workshop(1))
		if option==2: assert(live.spring_pull(true))
		var elapsed := 0.
		while not live.levels[1] and elapsed<40:
			live.advance_offline(.05)
			elapsed += .05
		assert(absf(elapsed-[fork.bids.x,fork.bids.y,fork.with_burst][option])<.12)
		print("Press ready in %.2fs with "%elapsed, ["no pull","spare","one Burst"][option])
	move_fork(b)
	game._process(.01)
	assert(cap.global_basis.is_equal_approx(fork.lift_basis))
	await capture("spare-drop")
	key(KEY_ESCAPE)
	click(b,false)
	assert(not fork.moving and s.spring_unlocked() and s.workshop_order<0)
	game._process(.02)
	assert(s.plan_workshop(1) and s.cost(1)==38)
	var cash: float = s.brass
	click(a,true,false)
	click(b,false)
	assert(s.workshop_order==1 and s.spare_reserved and s.cost(1)==26 and s.brass==cash)
	assert(not s.move_spare() and not s.spring_pull(true))
	var pending_start = reload_town(s)
	var pending = reload_town(s)
	assert(pending.cost(1)==26 and not pending.spring_unlocked())
	pending.advance_offline(60.)
	assert(pending.levels[1]==1 and not pending.spare_in_mill)
	game._process(.01)
	await capture("spare-reserved")
	key(KEY_0)
	game._process(.02)
	assert(cap.visible and s.spring_unlocked() and s.cost(1)==38)
	s.brass = 40.
	click(a,true,false)
	game._process(.01)
	await capture("spare-funded")
	if not output: fork.compare_spare(s)
	assert(fork.with_burst<fork.bids.y)
	key(KEY_ESCAPE)
	click(b,false)
	game._process(0.)
	s.brass = 37.
	assert(s.plan_workshop(1))
	click(a,true,false)
	assert(fork.moving)
	game._process(1.)
	assert(s.jobs.has(1) and not fork.moving)
	click(b,false)
	assert(s.spring_unlocked() and s.brass<5)
	s = pending_start
	game.state = s
	s.cancel_order()
	s.brass = 33
	game.island.populate(s)
	game._process(0.)
	click(a,true,false)
	move_fork(b)
	click(b,false)
	assert(s.jobs.has(1) and s.brass==7 and not s.spare_in_mill and not s.spring_unlocked())
	game._process(.2)
	await capture("spare-paid")
	print("PASS: transfer the spring spare into the first press")
