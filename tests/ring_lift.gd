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
	roof = game.island.districts.docks[2].find_child("Dome",true,false)
	handle = game.Districts.DOME_GRIP
	for hz in [30,60,120]:
		for unlock in [false,true]:
			game.state = s.simulation_copy()
			game.state.muted = true
			await replay(hz,unlock)
	print("PASS: Orrery ring lift | ",contacts," rolling contacts, slip ",worst_slip)
	quit()
