extends "res://tests/rim.gd"
## Follow both Sunwheel tools across funding. Skip the saving intervals.
var film := OS.get_environment("TERRACE_FILM")
var cursor
var frame := 0
var peak := 0.0

func sample(p: Vector2, held := false):
	game.hud.mouse = p
	game._process(1.0/30)
	if film:
		cursor.show_at(p,held)
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(film.path_join("%03d.jpg"%frame),0.97)==OK)
	frame += 1

func run():
	var regrip := "--regrip" in OS.get_cmdline_user_args()
	await exercise(regrip)
	if not film and not regrip:
		game.free()
		await exercise(true)
	print("PASS: Terraces | center gear, crown through payment and powered regrip")
	quit()

func exercise(split: bool):
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	if film:
		DirAccess.make_dir_recursive_absolute(film)
		cursor = preload("res://tests/pointer.gd").new()
		game.hud.add_child(cursor)
	var s = game.state
	s.muted = true
	s.levels = [3,2,0,0]
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.fly_to(1)
	settle()
	var map = game.island.districts
	var line = map.lines[1]
	var dock: Node3D = map.docks[1]
	var wheel := dock.find_child("SocketWheel",true,false) as Node3D
	var pin := dock.find_child("SocketPinion",true,false) as Node3D
	var crown := dock.find_child("PierCrown",true,false) as MeshInstance3D
	s.brass = 0
	drag(line.origin,line.ports[0])
	assert(s.order==1 and s.turn_rim(1,6)==4)
	s.brass = 139
	game._process(0)
	assert(not game.dial_ready() and s.turn_dial(1,1)==0)
	s.brass = 140
	var p: Vector2 = game.dial_mark()
	for i in 12: await sample(p)
	assert(game.dial_ready() and game.on_dial_handle(p))
	button(p,true)
	assert(game.turning_dial)
	var start: float = s.shafts[0]
	for i in 80:
		if i==18:
			var stopped = s.simulation_copy()
			assert(stopped.turn_dial(TAU,1)>0 and is_equal_approx(stopped.progress(4),0.4))
			stopped.cancel_order()
			assert(stopped.turn_dial(1,1)==0 and stopped.stage(1,2))
			assert(is_equal_approx(stopped.progress(4),0.4))
			s.brass = s.order_price()
		p = game.dial_mark(minf(0.06,s.dial_remaining(1)))
		move(p)
		if not game.dial_ready():
			assert(is_equal_approx(s.progress(4),0.5))
			game._process(0)
		else: await sample(p,true)
		var phase := 32*wheel.rotation.y+12*pin.rotation.y
		assert(absf(angle_difference(phase,PI))<0.0001)
		assert(absf(angle_difference(wheel.rotation.y,-s.shafts[0]))<0.0001)
		var mark: Vector2 = game.screen_point(wheel.to_global(game.socket_index()))
		peak = maxf(peak,p.distance_to(mark))
		if not game.dial_ready(): break
		assert(not s.couplings[0])
		if i>=18: assert(s.jobs.has(4))
	button(p,false)
	assert(s.couplings[0]==1 and absf(s.shafts[0]-start-4)<0.0001)
	for i in 18: await sample(p)
	game._process(60)
	settle()
	assert(s.projects[0]==1)
	s.brass = 0
	drag(line.origin,line.ports[0])
	assert(s.order==1 and s.turn_rim(1,7)==4.75)
	assert(s.next_tool_price(1)==218)
	s.brass = 217
	game._process(0)
	assert(not game.gate_ready() and s.raise_pier(0.5)==0)
	s.brass = 218
	assert(is_equal_approx(game.gate_limit(),0.52))
	p = game.gate_mark(0.25)
	assert(p.distance_to(game.gate_mark(0.52))>20)
	for i in 14: await sample(p)
	assert(game.on_gate(p) and not game.dial_ready() and not wheel.is_visible_in_tree())
	button(p,true)
	assert(game.gate_start>=0)
	if split:
		await two_strokes(p)
		return
	for i in range(1,80):
		if i==24:
			var seated = s.simulation_copy()
			assert(seated.raise_pier(1)>0 and is_equal_approx(seated.progress(4),0.52))
			assert(seated.raise_pier(1)==0 and not seated.jobs.has(4))
			s.brass = s.order_price()
		var progress := minf(0.72,0.25+0.006*i)
		p = game.gate_mark(progress)
		move(p)
		if i==79: game._process(0)
		else: await sample(p,true)
		assert(is_equal_approx(s.progress(4),progress))
		assert(s.couplings[0]==int(i==79) and crown.is_visible_in_tree())
		var mark: Vector2 = game.screen_point(crown.to_global(Vector3.UP*crown.get_aabb().end.y))
		peak = maxf(peak,p.distance_to(mark))
	button(p,false)
	assert(s.couplings[0]==1 and s.jobs.has(4))
	for i in 24: await sample(p)
	print("Terrace grip drift ",peak," px")
	assert(peak<0.01 and s.progress(4)>0.72)

func two_strokes(p: Vector2):
	var s = game.state
	for i in range(1,46):
		p = game.gate_mark(0.25+i*0.006)
		move(p)
		await sample(p,true)
	assert(is_equal_approx(s.progress(4),0.52) and s.order==1)
	assert(game.gate_start<0 and not game.gate_ready())
	# Holding at the pawl must not leave the powered lift stalled.
	for i in 180:
		if s.jobs.has(4): break
		game._process(0.1)
	assert(s.jobs.has(4) and s.couplings[0]==1)
	button(p,false)
	for i in 30: await sample(p)
	var from: float = s.progress(4)
	assert(from>0.52 and from<0.72)
	p = game.gate_mark(from)
	assert(game.on_gate(p))
	button(p,true)
	assert(s.couplings[0]==0)
	for i in range(1,31):
		var goal := lerpf(from,0.72,i/30.0)
		p = game.gate_mark(goal)
		move(p)
		assert(is_equal_approx(s.progress(4),goal))
		await sample(p,true)
	button(p,false)
	assert(s.couplings[0]==1 and not game.gate_ready() and s.progress(4)>0.72)
