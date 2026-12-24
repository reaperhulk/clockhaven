extends "res://tests/north_input.gd"

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	map = game.north
	var s = game.state
	var panel = game.hud.production
	var view = panel.press_view
	s.muted = true
	key(KEY_D)
	assert(not view.active)
	s.levels = [1,1,0,0]
	s.brass = 0.
	game.island.populate(s)
	game.reset_view()
	settle()
	var origin: Vector3 = game.focus+Vector3(-.3,0,.3)
	game.focus = origin
	game.automatic = false
	game.zoom = 9.
	game.update_camera()
	key(KEY_D)
	assert(view.active)
	settle()
	if "--film" in OS.get_cmdline_user_args():
		await film(s,view)
		return
	await capture("manual")
	var die: Vector2 = view.die(game)
	var down := die+Vector2(0,50)
	click(die,true,false)
	assert(view.grip==view.DIE)
	key(KEY_ESCAPE)
	click(down,false,false)
	assert(view.active and not s.twin_press)
	pull(die,die+Vector2(110,60))
	game._process(.2)
	assert(game.island.press.extension==0.)
	die = view.die(game)
	down = die+Vector2(0,50)
	assert(not s.twin_press)
	click(die,true,false)
	game._process(.6)
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = down
	game._input(event)
	assert(not s.twin_press and game.island.press.extension>.5 and game.island.press.extension<1.)
	await capture("pull")
	var before := [s.speed,s.output_angle,s.brass]
	click(down,false,false)
	assert(s.twin_press and [s.speed,s.output_angle,s.brass]==before)
	game._process(.25)
	assert(game.island.press.extension==1.)
	await capture("twin")
	var cam: Vector2 = view.knob(game)
	click(cam,true,false)
	event.position = view.stop(game,2)
	game._input(event)
	assert(is_equal_approx(game.island.press.setting,2.))
	assert(view.knob(game).distance_to(event.position)<1.)
	await capture("bank")
	assert(not s.press_cam)
	click(event.position,false,false)
	assert(s.press_cam==2 and s.twin_press)
	assert(s.plan_workshop(0))
	game._process(s.funding_seconds(s.drive)+.1)
	assert(s.jobs.has(0))
	await capture("funded")
	for step in [3,2,1,5,6,4]:
		var a: Vector2 = view.stop(game,0)
		var dest := a.lerp(view.stop(game,3),s.knob_position(step)/3.)
		pull(view.knob(game),dest)
		game._process(.01)
		assert(s.bank_stop()==step,str([step,s.bank_stop()]))
		assert(view.knob(game).distance_to(dest)<1.)
		if step==2: await capture("half")
		if step==5: await capture("extra-quarter")
	pull(view.knob(game),view.stop(game,1))
	assert(s.press_cam==1 and not s.twin_press)
	game._process(.3)
	pull(view.knob(game),view.stop(game,0))
	assert(not s.press_cam and not s.twin_press)
	key(KEY_X)
	assert(s.drive)
	key(KEY_SPACE)
	assert(s.queued_winds==1)
	key(KEY_D)
	settle()
	assert(not view.active and game.focus.distance_to(origin)<.001 and absf(game.zoom-9.)<.001)
	click(panel.CITY.get_center(),true,false)
	click(panel.CITY.get_center(),false,false)
	assert(panel.opened)
	click(view.TUNE.get_center(),true,false)
	click(view.TUNE.get_center(),false,false)
	assert(view.active and not panel.opened)
	settle()
	click(view.knob(game),true,false)
	game.abort_drag()
	click(view.stop(game,3),false,false)
	assert(not s.press_cam)
	key(KEY_ESCAPE)
	settle()
	assert(not view.active)
	# Check the sightline at full height and the low-speed restart
	# while the press stays framed on a loaded district drive.
	s.advance_offline(120.)
	s.levels = [3,2,0,0]
	s.projects[0] = 2
	s.brass = 5000
	s.shift(true)
	assert(s.invest(1,2,2))
	game.island.populate(s)
	game.reset_view()
	key(KEY_D)
	settle()
	game._process(4.)
	assert(s.speed==0 and view.active)
	var phase: float = game.island.press.crank.rotation.z
	game._process(.2)
	assert(phase==game.island.press.crank.rotation.z)
	await capture("stalled")
	key(KEY_X)
	game._process(.4)
	assert(s.speed>0 and game.island.press.crank.rotation.z!=phase)
	key(KEY_ESCAPE)
	settle()
	s.advance_offline(200.)
	s.levels = [5,5,5,1]
	s.projects = [3,3,4,4,4]
	game.island.populate(s)
	game.reset_view()
	key(KEY_D)
	settle()
	assert(view.active and view.pick(game,view.knob(game))==view.CAM)
	await capture("late")
	key(KEY_D)
	settle()
	await tune_bank(panel)
	report_captures()
	print("PASS: direct press adjustments, cam reserve and camera return")
	quit()

# Fixed simulated time, real input and drive. Track both the hand
# adjustment and the automatic return after the mill takes payment.
func film(s,view):
	assert(output and s.plan_workshop(0))
	var marker = preload("res://tests/pointer.gd").new()
	game.hud.add_child(marker)
	var cursor := Vector2(890,420)
	var hold := Vector2.ZERO
	var motion := InputEventMouseMotion.new()
	var switched := false
	var before: float = s.output_angle
	for i in 216:
		if i<30: cursor = Vector2(890,420).lerp(view.die(game),smoothstep(6.,29.,i))
		if i==30:
			hold = cursor
			click(cursor,true,false)
		if i in range(30,49): cursor = hold+Vector2.DOWN*51*smoothstep(30.,46.,i)
		if i==48:
			click(cursor,false,false)
			assert(s.twin_press)
			hold = cursor
		if i in range(49,85): cursor = hold.lerp(view.knob(game),smoothstep(54.,84.,i))
		if i==85:
			click(cursor,true,false)
			hold = cursor
		if i in range(85,115): cursor = hold.lerp(view.stop(game,1),smoothstep(86.,109.,i))
		if i==114:
			click(cursor,false,false)
			assert(s.press_cam==1)
			hold = cursor
		if i>114: cursor = hold.lerp(Vector2(894,574),smoothstep(116.,142.,i))
		motion.position = cursor
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT if view.grip>=0 else 0
		game._input(motion)
		marker.show_at(cursor,view.grip>=0)
		game._process(1./24.)
		if s.jobs.has(0) and s.press_cam==1 and not s.twin_press: switched = true
		var crank: float = game.island.press.crank.rotation.z
		assert(s.output_angle>=before and absf(angle_difference(crank,s.output_angle))<.00001)
		before = s.output_angle
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(output.path_join("%03d.jpg"%i),.95)==OK)
	assert(switched)
	print("PASS: press film")
	quit()

func tune_bank(panel):
	var s = game.state.get_script().new()
	s.muted = true
	s.levels = [3,1,0,0]
	game.state = s
	assert(s.stage(1,1))
	game.island.populate(s)
	game.fly_to(1)
	settle()
	var focus: Vector3 = game.focus
	var src: Vector2 = panel.CITY.get_center()
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	var times := []
	var previous := -1
	for i in [0,2,4,6,1,3,5]:
		click(src,true,false)
		motion.position = src+Vector2.DOWN*36
		game._input(motion)
		assert(panel.selecting() and panel.tuning)
		motion.position = panel.mark(i)
		game._input(motion)
		assert(panel.tune_at(motion.position)==i and s.bank_stop()==previous)
		var quote: String = panel.tune_quote(game.hud,4,i)
		if i in [0,2,4]: await capture("reserve-"+str(i))
		assert((panel.tuned_balance<ceili(175.*i/4.))==(i>=4))
		click(motion.position,false)
		assert(s.bank_stop()==i and game.focus==focus)
		previous = i
		var cfg := ConfigFile.new()
		for k in s.SAVE_KEYS: cfg.set_value("town",k,s.get(k))
		var disk := ConfigFile.new()
		assert(disk.parse(cfg.encode_to_text())==OK)
		var saved = s.get_script().new()
		saved.restore_config(disk,0.)
		assert(saved.bank_stop()==i)
		var trial = s.simulation_copy()
		var finish: float = trial.lift_path(trial,4).finish
		var ready: float = finish+trial._wait_for_price(330)
		times.append([finish,ready])
		assert(game.hud.duration_text(finish) in quote and game.hud.duration_text(ready) in quote)
		var run = s.simulation_copy()
		var elapsed: float = run.funding_seconds(run.drive)+.0001
		run.advance(elapsed)
		assert(run.jobs.has(4) and run.press_limit()==ceili(175.*i/4.))
		for frame in 1000:
			if not run.jobs: break
			assert(run.twin_press==(run.brass<run.press_limit()-1e-7))
			run.advance(.043)
			elapsed += .043
		assert(not run.jobs and absf(elapsed-finish)<.044)
		run.advance(ready-elapsed)
		saved.advance_offline(ready)
		assert(saved.projects[0]==1 and absf(saved.brass-330.)<.01 and absf(run.brass-saved.brass)<.001)
	assert(times[0][0]<times[1][0] and times[1][0]<times[2][0])
	assert(times[0][1]>times[1][1] and times[1][1]>times[2][1])
	print("Terraces finish and Roof spires funded ",times)
