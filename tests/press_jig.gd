extends "res://tests/north_input.gd"

const State = preload("res://kingdom.gd")

func restore(s):
	var cfg := ConfigFile.new()
	for k in s.SAVE_KEYS: cfg.set_value("town",k,s.get(k))
	var loaded := State.new()
	var saved := ConfigFile.new()
	assert(saved.parse(cfg.encode_to_text())==OK)
	loaded.restore_config(saved,0.)
	return loaded

func check_orders():
	var s := State.new()
	s.brass = 5000
	s.levels = [3,1,0,0]
	assert(not s.load_sector())
	s.levels[1] = 2
	s.projects[0] = 2
	s.shift(true)
	assert(s.invest(1,2,2))
	s.advance(5.)
	assert(s.speed==0 and s.load_sector())
	var target := s.strike_at
	s.advance_offline(60.)
	assert(s.strike_at==target and not s.sectors())
	s.shift(false)
	var loaded = restore(s)
	loaded.advance_offline(60.)
	for i in 1200: s.advance(.05)
	assert(s.sectors()==1 and loaded.sectors()==1 and not loaded.strike_at)
	assert(absf(s.brass-loaded.brass)<.0001,str([s.brass,loaded.brass]))
	assert(not s.fit_bridge_gear(0,4))
	s.advance_offline(180.)
	s.levels[2] = 3
	s.projects[1] = 3
	s.brass = 10000
	assert(s.buy(3))
	s.jobs[3].left = .01
	assert(s.load_sector())
	var control = s.simulation_copy()
	control.strike_at = 0.
	control.brass += s.SECTOR_PRICE
	for trial in [s,control]: trial.advance(.5)
	assert(s.levels[3] and not s.strike_at and not s.early_press())
	assert(absf(s.brass-control.brass)<.00001 and s.bridge_price(0)==8000)
	print("PASS: stalled press, partial blank survives Bell, unstruck brass refunded")

func check_contact(press,s):
	var jig = press.jig
	var trial = s.simulation_copy()
	var tip = jig.punch
	var vertices = jig.sectors[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var ratio: float = s.trains[0][0].speeds[game.island.Train.PRESS]
	assert(is_equal_approx(absf(ratio),1.))
	for i in 720:
		trial.output_angle = trial.last_strike+i*TAU/720.
		press.sample(trial.output_angle*ratio,0.)
		jig.sample(trial)
		var bottom: float = press.ram.position.y+tip.position.y-tip.mesh.size.y*.5
		var top := -INF
		for piece in jig.sectors:
			for v in vertices:
				top = maxf(top,(piece.transform*v).y+jig.bed.position.y)
		assert(bottom>=top-.000001)
		if not i: assert(is_equal_approx(bottom,top))
	jig.sample(s)
	game._process(0.)
	print("PASS: punch contacts the gear at bottom dead center, 720 clear poses")

func run():
	check_orders()
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	map = game.north
	var s = game.state
	var view = game.hud.production.press_view
	s.levels = [2,2,0,0]
	s.muted = true
	s.brass = 5.
	game.island.populate(s)
	game.reset_view()
	settle()
	key(KEY_D)
	settle()
	var src: Vector2 = view.LEFT.get_center()
	var p: Vector2 = view.jig(game)
	var press = game.island.press
	assert(press.jig.bed.is_visible_in_tree())
	pull(src,p)
	assert(not s.strike_at)
	s.brass = 100.
	click(src,true,false)
	key(KEY_ESCAPE)
	click(p,false)
	assert(not s.strike_at and view.active)
	await capture("empty")
	for i in 3:
		var before: float = s.brass
		pull(src,p)
		assert(s.strike_at>0 and s.brass==before-s.SECTOR_PRICE)
		assert(not s.load_sector())
		var stop: float = s.strike_at
		for frame in 480:
			game._process(1./60)
			if s.output_angle>=stop: break
			assert(s.sectors()==i)
		assert(s.sectors()==i+1 and not s.strike_at)
		assert(press.jig.sectors[i].visible)
		await capture("strike"+str(i+1))
		game._process(1.25)
	check_contact(press,s)
	assert(restore(s).bridge_gears==[0] and not s.load_sector())
	var torque: float = s.stall_torque()
	var rate: float = s.yield_per_turn()
	pull(p,src)
	assert(s.stall_torque()==torque+2 and s.bridge_gears==[3])
	game._process(.1)
	assert(not press.jig.bed.visible)
	await capture("mill")
	pull(src,view.RIGHT.get_center())
	assert(s.stall_torque()==torque and is_equal_approx(s.yield_per_turn(),rate*1.15))
	assert(restore(s).bridge_gears==[4] and not s.fit_bridge_gear(1,3))
	s.projects[0] = 3
	s.projects[1] = 3
	s.levels[2] = 3
	s.brass = 5000
	assert(s.buy(3))
	s.advance_offline(90.)
	assert(s.levels[3] and s.bridge_gears==[4] and s.fit_bridge_gear(0,3))
	assert(s.bridge_price(1)==s.GEAR_PRICES[1])
	report_captures()
	print("PASS: press jig, three real downstrokes and one transferable bridge gear")
	quit()
