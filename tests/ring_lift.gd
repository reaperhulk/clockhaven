extends "res://tests/orrery.gd"

var output := OS.get_environment("RING_SHOTS")

func capture(name: String):
	if not output: return
	DirAccess.make_dir_recursive_absolute(output)
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(output.path_join(name+".png"))==OK)

func stroke(hz: int, stop: float, unlock := false):
	var s = game.state
	var dt := 1.0/hz
	var p: Vector2 = game.dial_mark()
	var key: float = game.dome_key()
	target = game.dial_mark(s.dial_remaining()/3)
	button(p,true)
	assert(game.turning_dial and not game.turning_pinion)
	game._process(dt)
	for step in 2*hz:
		if unlock and step==hz/4:
			s.brass = s.ORRERY_ROOF_PRICE
			target = game.dial_mark(s.dial_remaining()/3)
		p = game.dial_mark(minf(dt,s.dial_remaining()/3))
		move(p)
		game._process(dt)
		check_motion()
		assert(game.dome_key()==key)
		assert(p.distance_to(game.dial_mark())<.02)
		if not game.dial_ready(): break
	assert(is_equal_approx(s.progress(5),stop) and not game.turning_rim)
	assert(target.distance_to(p)<.02)
	var held: float = s.shafts[1]
	move(p+Vector2(2,0))
	button(p,false)
	assert(held==s.shafts[1])

# Lift the sphere itself. Payment may arrive before the first stop,
# or after the player has seated it but still holds the mouse down.
func globe_pull(hz: int, pay_early: bool):
	var s = game.state
	var sphere: Node3D = game.island.districts.docks[2].find_child("StarGlobe",true,false)
	var dt := 1./hz
	assert(s.next_tool_price(2)==3500)
	s.brass = 3499
	assert(not game.gate_ready() and s.lift_globe(1)==0)
	s.brass = 3500
	game._process(dt)
	assert(game.gate_ready() and not game.dial_ready())
	var offset := Vector2(4,-3)
	var pickup: Vector2 = game.screen_point(sphere.global_position)+offset
	assert(game.hud.target(pickup)=="rim")
	var start: float = s.shafts[1]
	if hz==60 and not pay_early:
		assert(game.gate_mark(.50).distance_to(game.gate_mark(.60))>30)
		await capture("globe")
	button(pickup,true)
	assert(game.gate_start>=0)
	var stop := .75 if pay_early else .60
	for i in 2*hz:
		if pay_early and i==hz/3:
			var held: float = s.shafts[1]
			s.brass = s.order_price()
			game._process(dt)
			assert(s.jobs.has(5) and not s.couplings[1] and s.shafts[1]==held)
			assert(game.gate_start>=0 and game.gate_limit()==.75)
		var cash: float = s.brass
		var p: Vector2 = game.gate_mark(minf(stop,.5+.15*(i+1)*dt))+offset
		move(p)
		assert(s.brass==cash)
		game._process(dt if game.gate_ready() else 0)
		check_motion()
		var grip: Vector2 = game.screen_point(sphere.global_position)+offset
		assert(p.distance_to(grip)<.02,str([hz,pay_early,i,s.progress(5),p,grip]))
		if not game.gate_ready(): break
	assert(not game.gate_ready() and is_equal_approx(s.progress(5),stop))
	assert(is_equal_approx(s.shafts[1]-start,(stop-.5)*26))
	if not pay_early:
		assert(not game.turning_rim and s.order==2)
		var copy = s.simulation_copy()
		copy.cancel_order()
		assert(copy.stage(2,2) and is_equal_approx(copy.progress(5),.60))
		assert(copy.turn_dial(1)==0 and copy.lift_globe(1)==0)
		if hz==60: await capture("globe-seat")
		s.brass = s.order_price()
		game._process(dt)
		move(game.gate_mark(.75))
		assert(game.gate_ready() and game.gate_start<0)
	button(game.gate_mark(stop)+offset,false)
	assert(s.couplings[1]==1 and not game.turning_rim)

func replay(hz: int, unlock: bool):
	var s = game.state
	var start: float = s.shafts[1]
	s.brass = 2299
	assert(s.stage(2,1) and s.turn_rim(2,8)==6.5)
	var skip = s.simulation_copy()
	assert(s.turn_pinion(4)>0 and is_equal_approx(s.progress(5),.36))
	assert(s.next_tool_price(2)==2300 and s.turn_dial(2)==0)
	game._process(0)
	if hz==60:
		game.hud.timer = 0
		game.act("focus_roof")
		assert(game.roof_focused)
		settle()
	game._process(.02)
	assert(s.tool_ready(2) and game.dial_ready())
	if hz==60 and not unlock: await capture("first-stop")
	stroke(hz,.50 if unlock else .43,unlock)
	if not unlock:
		assert(s.next_tool_price(2)==2900 and not s.tool_ready(2))
		var saved = s.simulation_copy()
		saved.cancel_order()
		assert(saved.stage(2,2) and is_equal_approx(saved.progress(5),.43))
		assert(saved.turn_pinion(1)==0 and saved.turn_dial(1)==0)
		if hz==60: await capture("seated")
		s.brass = 2899
		game._process(.02)
		assert(game.dial_ready())
		if hz==60: await capture("next-stop")
		stroke(hz,.50)
	if hz==60:
		assert(game.flight.is_running())
		settle()
		assert(is_equal_approx(game.zoom,game.ORRERY_VIEW))
		if not unlock: await capture("raised")
	if hz==60 and unlock:
		game.act("focus_roof")
		settle()
		assert(not game.roof_focused)
	skip.brass = 2900
	assert(skip.turn_dial(10)>0)
	assert(is_equal_approx(s.shafts[1],skip.shafts[1]) and is_equal_approx(s.shafts[1]-start,13.))
	await globe_pull(hz,unlock)
	if hz==60 and not unlock:
		for i in 800:
			if s.progress(5)>=.98: break
			game._process(.05)
			if game.gate_ready():
				assert(game.on_gate(game.gate_mark(s.progress(5))))
				assert(game.gate_mark(s.GLOBE_STOP).y>140)
		assert(s.progress(5)>=.98)
		# The outer orbit has a 1.46 radius plus its mounted jewel.
		var radius: float = 1.55*800/game.zoom
		assert(game.gate_mark(1.).y-radius>110)
		await capture("orbit")
		game.act("focus_roof")
		settle()
		assert(not game.roof_focused)

func prefit(hz: int):
	var s = game.state
	var dt := 1./hz
	game._process(dt)
	var p := point(0)
	assert(game.on_rim(p) and game.hud.target(p)=="rim")
	button(p,true)
	move(point(-.04))
	button(point(-.04),false)
	assert(not s.prepared[1] and s.couplings[1]==1)
	for pass_id in 2:
		p = point(0)
		button(p,true)
		game._process(dt)
		for i in (hz if not pass_id else 3*hz):
			var shaft: float = s.shafts[1]
			var turns: float = s.turns[1][0]
			var cash: float = s.brass
			p = point(3.*(i+1)*dt)
			move(p)
			assert(s.brass==cash and s.planned_job()<0 and not s.jobs and not s.couplings[1])
			assert(absf((s.turns[1][0]-turns)*s.gearing(1)-(s.shafts[1]-shaft))<1e-6)
			game._process(dt)
			check_motion()
			if not game.turning_rim: break
		button(p,false)
		var held: float = s.shafts[1]
		game._process(.1)
		assert(s.shafts[1]==held)
		if hz==60: await capture("hand-seated" if pass_id else "hand-partial")
		if not pass_id:
			assert(s.prepared[1]>0 and game.rim_ready())
			var cfg := ConfigFile.new()
			for key in s.SAVE_KEYS: cfg.set_value("town",key,s.get(key))
			var disk := ConfigFile.new()
			assert(disk.parse(cfg.encode_to_text())==OK)
			var resumed = s.get_script().new()
			resumed.restore_config(disk,0.)
			assert(is_equal_approx(resumed.prepared[1],s.prepared[1]) and resumed.open_orrery(2))
	assert(is_equal_approx(s.progress(5),.25) and not game.rim_ready())
	assert(s.stage(2,2) and game.early_pinion())
	s.cancel_order()
	s.brass = 4040
	assert(s.invest(2,2,1) and s.brass==0 and is_equal_approx(s.progress(5),.25))

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,0]
	s.projects = [3,2,0,0,0]
	s.couplings = [1,1,0,0,0]
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.fly_to(2)
	settle()
	s.brass = 2472.
	game._process(0.)
	await capture("unplanned")
	survey_handoff(s)
	roof = game.island.districts.docks[2].find_child("Dome",true,false)
	handle = game.Districts.DOME_GRIP
	for hz in [30,60,120]:
		await handoff(s,hz)
		game.state = s.simulation_copy()
		await prefit(hz)
		for unlock in [false,true]:
			game.state = s.simulation_copy()
			game.state.muted = true
			await replay(hz,unlock)
	print("PASS: Orrery ring lift | ",contacts," rolling contacts, slip ",worst_slip)
	quit()

func handoff(original,hz: int):
	var h = game.hud
	var dt := 1./hz
	for action in ["cancel","coast","paid1","paid2","plan1","plan2"]:
		var s = original.simulation_copy()
		game.state = s
		var paid: bool = not action.begins_with("plan")
		if paid: s.brass = 4200.
		var full: bool = action=="plan1"
		if not full: s.turn_rim(2,s.hand_stop(2)-.65,true)
		game._process(dt)
		var arc: PackedVector2Array = h.orrery_arc()
		assert(arc.size()>0)
		var p := arc[0].round()
		var angle: float = game.rim_vector(p).angle()
		button(p,true)
		assert(game.turning_rim==2)
		for i in 3*hz:
			game._process(dt)
			p = point(angle+3.*(i+1)*dt).round()
			move(p)
			if full and i==hz and hz==60: await capture("rim-half")
			if not game.turning_rim: break
		assert(game.orrery_handoff and s.open_orrery(2) and is_equal_approx(s.progress(5),.25))
		game._process(.02)
		if hz==60 and full: await capture("rim-ready")
		var line = game.island.districts.lines[2]
		var slot: int = 2 if action.ends_with("2") else 1
		var end: Vector2 = game.screen_point(line.ports[slot-1]).round()
		if action=="coast":
			end = point(game.rim_vector(p).angle()+.9).round()
			move(end)
			assert(not game.pair_drop(end))
		else:
			for step in range(1,13): move(p.lerp(end,step/12.).round())
			assert(game.pair_drop(end)==slot,str([hz,action,p,end]))
		if hz==60 and full: await capture("rim-plan")
		if action=="cancel":
			var esc := InputEventKey.new()
			esc.pressed = true
			esc.keycode = KEY_ESCAPE
			game._input(esc)
		var before: float = s.brass
		var phase: float = s.shafts[1]
		h.quote_age = INF
		h.lift_times(s,2)
		var eta: float = h.lift_paths[0][slot-1].finish
		button(end,false)
		assert(not game.orrery_handoff and not game.connected_drag and game.region==2 and s.shafts[1]==phase)
		if action in ["cancel","coast"]:
			assert(s.open_orrery(2) and s.brass==before)
			continue
		if paid: assert(s.brass==before-s.project_price(2) and s.couplings[1]==slot and s.jobs.has(5))
		else: assert(s.brass==before and s.order==2 and s.ordered_slot==slot)
		var replay = s.simulation_copy()
		replay.advance_offline(eta-.01)
		assert(replay.projects[1]==2)
		replay.advance(.02)
		assert(replay.complete(2))
	print("Rim to gear at ",hz," Hz | both pairs funded and planned, cancel and coast")

func survey_handoff(original):
	var view := Vector3(game.yaw,game.pitch,game.zoom)
	var count := 0
	for scale in [1.,1.45]:
		game.zoom = view.z*scale
		for tilt in [.28,.35,.7,1.2,1.4]:
			game.pitch = tilt
			for i in 12:
				game.state = original.simulation_copy()
				game.yaw = i*TAU/12
				game.update_camera()
				var arc: PackedVector2Array = game.hud.orrery_arc()
				assert(not arc.is_empty())
				button(arc[0].round(),true)
				assert(game.turning_rim==2)
				game.abort_drag()
				game.state.turn_rim(2,7,true)
				game.orrery_handoff = true
				game.connected_drag = 2
				game.start = point(game.rim_vector(arc[0]).angle()+game.state.hand_stop(2))
				for slot in [1,2]:
					var p: Vector2 = game.orrery_target(slot)
					assert(p.is_finite(),str([scale,tilt,i,slot]))
					for direction in [Vector2.ZERO,Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
						assert(game.pair_drop(p+direction*6)==slot)
				for sample in 48:
					assert(not game.pair_drop(point(sample*TAU/48).round()))
				game.abort_drag()
				count += 1
	game.state = original
	game.yaw = view.x
	game.pitch = view.y
	game.zoom = view.z
	game.update_camera()
	print("Orrery grips | ",count," views, both drops clear, rim releases safe")
