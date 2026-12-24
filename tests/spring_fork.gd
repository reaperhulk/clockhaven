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

func check_stall():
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

func run():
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
