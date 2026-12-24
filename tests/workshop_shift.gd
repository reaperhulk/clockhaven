extends "res://tests/north_input.gd"

func compare(s, site: int):
	var trial = s.simulation_copy()
	assert(trial.plan_workshop(site))
	var fixed = trial.workshop_times(site)
	assert(trial.toggle_workshop_catch())
	var both: Vector2 = trial.simulation_copy().workshop_elapsed(site)
	print("Site ",site," | Torque ",fixed[0]," | Speed ",fixed[2]," | Shift ",both)
	assert((both.y<fixed[2].y)==(site==1))
	assert(both.y<fixed[0].y)
	trial.advance_offline(both.y-.02)
	assert(trial.jobs.has(site) and not trial.drive)
	trial.advance_offline(.04)
	assert(not trial.jobs.has(site))

func reload_state(s):
	var cfg := ConfigFile.new()
	for k in s.SAVE_KEYS: cfg.set_value("town",k,s.get(k))
	var saved := ConfigFile.new()
	assert(saved.parse(cfg.encode_to_text())==OK)
	var loaded = s.get_script().new()
	loaded.restore_config(saved,0.)
	return loaded

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	map = game.north
	var s = game.state
	var panel = game.hud.production
	s.muted = true
	s.levels = [1,0,0,0]
	s.brass = 0.
	compare(s,0)
	compare(s,1)
	s.brass = 9.
	assert(s.plan_workshop(1))
	game.island.populate(s)
	game.reset_view()
	settle()
	var hoop = game.island.cranks[1]
	assert(hoop.visible and hoop.get_child(0).material_override==game.island.funding_finish)
	await capture("planned")
	var p: Vector2 = game.screen_point(game.mount_point(1))
	click(panel.DIAL,true,false)
	assert(panel.pressed==panel.CATCH)
	key(KEY_ESCAPE)
	click(p,false)
	assert(not s.payment_shift)
	click(panel.DIAL,true,false)
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._input(motion)
	await capture("pull")
	click(p,false)
	assert(s.drive and s.payment_shift)
	key(KEY_C)
	assert(not s.drive and not s.payment_shift)
	key(KEY_X)
	key(KEY_C)
	assert(s.payment_from_speed)
	var loaded = reload_state(s)
	assert(loaded.payment_shift and loaded.payment_from_speed)
	loaded.cancel_order()
	assert(loaded.drive and not loaded.payment_shift)
	key(KEY_C)
	assert(s.drive and not s.payment_shift)
	key(KEY_X)
	pull(panel.DIAL,p)
	assert(s.drive and s.payment_shift)
	s.seated[1] = s.seat_limit(1)
	var quote: Vector2 = s.simulation_copy().workshop_elapsed(1)
	game._process(quote.x-.002)
	assert(not s.jobs.has(1) and hoop.rotation.y==0.)
	assert(game.island.funding_setting.x>.99)
	await capture("armed")
	var height: float = hoop.get_node("Posts").scale.y
	click(panel.DIAL,true,false)
	assert(panel.pressed==panel.CATCH)
	game._process(.004)
	click(p,false)
	assert(s.jobs.has(1) and not s.drive and not s.payment_shift)
	assert(absf(hoop.rotation.y)<.02 and absf(height-hoop.get_node("Posts").scale.y)<.02)
	assert(hoop.get_child(0).material_override==game.island.metal)
	game._process(.5)
	assert(absf(hoop.rotation.y)>.02)
	await capture("powered")
	loaded = reload_state(s)
	assert(is_equal_approx(loaded.jobs[1].hoop_origin,s.jobs[1].hoop_origin))
	game._process(12.)
	s.levels = [3,2,0,0]
	s.brass = 0.
	assert(s.stage(1,1))
	s.brass = s.order_price()*.5
	game.island.populate(s)
	game.fly_to(1)
	settle()
	assert(game.island.cranks[4].get_child(0).material_override==game.island.funding_finish)
	assert(absf(game.island.funding_setting.x-.5)<.01)
	await capture("sunwheel")
	report_captures()
	print("PASS: funding, shift choice, cancellation and continuous lift")
	quit()
