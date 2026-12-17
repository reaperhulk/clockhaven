extends "res://tests/rim.gd"

var folder := OS.get_environment("COPPER_SHOTS")

func focus_key():
	var event := InputEventKey.new()
	event.keycode = KEY_F
	event.pressed = true
	game._input(event)

func snapshot(name: String):
	if DisplayServer.get_name()=="headless": return
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	if folder:
		DirAccess.make_dir_recursive_absolute(folder)
		assert(root.get_texture().get_image().save_png(folder.path_join(name+".png"))==OK)

func inspect_pin(region: int, hz: int):
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,0]
	s.projects = [2,0,0,0,0] if region==1 else [3,2,0,0,0]
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.fly_to(region)
	settle()
	s.brass = s.pinion_price(region)-1
	assert(s.stage(region,1) and s.turn_rim(region,8)>0)
	game._process(0)
	game.stop_flight()
	game.pitch = .4
	game.yaw = PI
	game.update_camera()
	focus_key()
	assert(not game.roof_focused)
	s.brass += 1
	assert(game.early_pinion() and not game.pinion_clear())
	var origin: Dictionary = game.current_view()
	var name: String = s.REGIONS[region]+"-"+str(hz)
	await snapshot(name+"-hidden")
	if DisplayServer.get_name()=="headless":
		focus_key()
	else:
		assert(game.hud.hits.has("focus_roof"))
		var hit: Vector2 = game.hud.hits.focus_roof.get_center()
		button(hit,true)
		button(hit,false)
	assert(game.roof_focused and game.flight.is_running())
	settle()
	game._process(0)
	await snapshot(name+"-close")
	assert(game.pinion_clear() and game.pinion_radius()>60)
	var center: Vector2 = game.pinion_center()
	for step in 36:
		var point: Vector2 = center+Vector2.from_angle(step*TAU/36)*Vector2(1,game.view_sine)*game.pinion_radius()*.84
		assert(game.on_roof_pinion(point) and game.hud.target(point)=="rim")
	var pin: Node3D = game.island.districts.roof_pins[region]
	var grip := Vector3(0,.035 if region==1 else .053,.29)
	var p: Vector2 = game.screen_point(pin.to_global(grip))
	button(p,true)
	assert(game.turning_pinion)
	focus_key()
	assert(game.roof_focused and not game.flight.is_running())
	var travel: float = s.pinion_remaining(region)
	var before: float = s.shafts[region-1]
	game._process(1./hz)
	for step in range(2*hz):
		p = game.screen_point(pin.to_global(grip.rotated(Vector3.UP,2./hz)))
		move(p)
		game._process(1./hz)
		if not game.turning_pinion: break
		assert(p.distance_to(game.screen_point(pin.to_global(grip)))<.01)
	button(p,false)
	assert(is_equal_approx(s.shafts[region-1]-before,travel))
	await snapshot(name+"-seated")
	focus_key()
	settle()
	assert(not game.roof_focused and game.focus.is_equal_approx(origin.focus))
	assert(is_equal_approx(game.zoom,origin.zoom) and is_equal_approx(game.pitch,origin.pitch))
	assert(absf(angle_difference(game.yaw,origin.yaw))<.00001)

# Sample 24 starting angles as the motor advances. Project a steady
# 2.5 rad/s hand stroke onto whole mouse pixels at both camera distances.
func pixel_shaft():
	var screen := root.get_screen_transform()
	var canvas := screen.affine_inverse()
	var s = game.state
	for hz in [30,60,120,144]:
		for j in 24:
			var trial = s.simulation_copy()
			game.state = trial
			game._process(j*.075)
			var left: float = trial.pinion_remaining(1)
			var path := PackedVector2Array()
			var steps := ceili(hz*left/2.5)
			for i in steps+1:
				var mark: Vector2 = game.pinion_center(Vector3.BACK.rotated(Vector3.UP,left*i/steps)*.29)
				path.append(canvas*(screen*mark).round())
			button(path[0],true)
			assert(game.turning_pinion)
			for p in path:
				move(p)
				game.refill_rim(1./hz)
			assert(not game.early_pinion() and trial.couplings[0]==1,str([game.roof_focused,hz,j,left]))
			button(path[-1],false)
		game.state = s
		game._process(0)

# Follow the copper stripe across the funding event or catch it already
# running. Neither stroke may credit the drum twice at the handoff.
func shaft_stroke(slot: int, planned: bool, hz: int):
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,0,0]
	s.projects[0] = 2
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.fly_to(1)
	settle()
	s.brass = 430
	assert(s.stage(1,slot))
	assert(s.turn_rim(1,6)>0 and s.turn_dial(2,1)>0)
	if not planned: s.brass = s.order_price()
	game._process(.02)
	assert(game.early_pinion() and s.sail_shaft_stage(1))
	if slot==1 and not planned and hz==60: pixel_shaft()
	var from: Dictionary = game.current_view()
	focus_key()
	settle()
	game._process(0)
	assert(game.roof_focused and game.pinion_clear())
	if slot==1 and not planned and hz==60: pixel_shaft()
	var pin: Node3D = game.island.districts.roof_pins[1]
	var grip := Vector3(0,.035,.29)
	var left: float = s.pinion_remaining(1)
	var start: float = s.shafts[0]
	var initial: float = s.turns[0][slot-1]
	var target: Vector2 = game.screen_point(pin.to_global(grip.rotated(Vector3.UP,left)))
	var p: Vector2 = game.screen_point(pin.to_global(grip))
	assert(game.hud.target(p)=="rim")
	button(p,true)
	assert(game.turning_pinion and not s.couplings[0])
	var dt := 1./hz
	for i in hz*3:
		if planned and i==hz/3:
			assert(s.order==1)
			s.brass = s.order_price()-.001
		var before: float = s.shafts[0]
		game._process(dt)
		assert(s.shafts[0]==before and not s.couplings[0])
		var turn: float = minf(2.*dt,s.pinion_remaining(1))
		p = game.screen_point(pin.to_global(grip.rotated(Vector3.UP,turn)))
		move(p)
		assert(absf(s.shafts[0]-before-turn)<s.STOP_EPSILON,str([i,hz,planned,slot,s.shafts[0]-before-turn]))
		assert(is_equal_approx((s.turns[0][slot-1]-initial)*s.gearing(slot),s.shafts[0]-start))
		if not game.turning_pinion: break
		if i==hz/2 and hz==60 and slot==2 and planned: await snapshot("shaft")
	button(p,false)
	assert(is_equal_approx(s.progress(4),s.SAIL_SEAT) and s.couplings[0]==slot)
	assert(is_equal_approx(s.shafts[0]-start,left))
	game._process(0)
	assert(game.flight.is_running() and target.distance_to(game.screen_point(pin.to_global(grip)))<.01)
	settle()
	for i in hz*10:
		if game.sail_ready(): break
		game._process(dt)
	assert(game.sail_ready() and game.roof_focused)
	if hz==60 and slot==2 and planned: await snapshot("sails")
	for i in 49:
		p = game.sail_mark(s.sail_remaining()*i/48.)
		assert(Rect2(18,124,1244,561).has_point(p),str(p))
	p = game.sail_mark()
	assert(game.hud.target(p)=="rim")
	button(p,true)
	assert(game.pulling_sail)
	button(p,false)
	focus_key()
	settle()
	assert(not game.roof_focused and game.focus.is_equal_approx(from.focus))
	game.free()

func run():
	for slot in [1,2]:
		for planned in [false,true]:
			for hz in [30,60,120]: await shaft_stroke(slot,planned,hz)
	for hz in [30,60,120]:
		for region in [1,2]:
			await run_case(region,hz)
	print("PASS: copper focus, full stroke and return")
	quit()

func run_case(region: int, hz: int):
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	await inspect_pin(region,hz)
	game.free()
