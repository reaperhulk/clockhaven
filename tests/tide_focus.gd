extends "res://tests/bench.gd"
## Follow one F visit from the first tower through the coupling.
## Keep the motor live during camera travel and drive the grips through input.
var line
var dock: Node3D
var steps := 0
var peak := 0.
const AREA := Rect2(8,106,1264,597)

func focus_key():
	var e := InputEventKey.new()
	e.keycode = KEY_F
	e.pressed = true
	game._input(e)

func transit(hz: int):
	assert(game.flight.is_running())
	for tick in 2*hz:
		var before: Vector2 = game.screen_point(dock.global_position)
		game.flight.custom_step(1./hz)
		game._process(1./hz)
		var after: Vector2 = game.screen_point(dock.global_position)
		peak = maxf(peak,after.distance_to(before)*hz)
		steps += 1
		assert(AREA.has_point(after))
		if not game.flight.is_running(): return
	assert(false,"Camera did not settle")

func controls():
	var h = game.hud
	var labels := []
	var source: Vector2 = game.screen_point(line.origin)
	for slot in 2:
		var tip: Vector2 = game.screen_point(line.ports[slot])
		var axis := tip.direction_to(game.screen_point(line.ports[1-slot]))
		var rect: Rect2 = h.fitting_rect(tip,-axis,h.pair_outline(line,slot))
		assert(rect.has_area() and AREA.encloses(rect),str([slot,tip,rect]))
		assert(not rect.grow(50).has_point(source))
		labels.append(rect)
	assert(not labels[0].intersects(labels[1]))
	var hub: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	for i in 48:
		var radial := Vector2.from_angle(i*TAU/48)*Vector2(1,game.view_sine)
		var mark: Vector2 = hub+radial*.73*800/game.zoom
		assert(AREA.has_point(mark) and game.on_key(mark),str(mark))
		assert(AREA.has_point(game.rim_center()+radial*game.rim_radius()))

func slide(side: int):
	var s = game.state
	var p: Vector2 = game.gate_mark(s.progress(6),side)
	assert(game.hud.target(p)=="rim")
	button(p,true)
	assert(game.axle_side==side)
	focus_key()
	assert(game.roof_focused and game.axle_side==side)
	var initial: float = s.progress(6)
	for i in range(1,61):
		var cursor: Vector2 = game.gate_mark(lerpf(initial,.50,i/60.),side)
		move(cursor)
		game._process(1./60)
		assert(not game.flight.is_running())
		if side==-1 and i==24: break
		if game.axle_side: assert(cursor.distance_to(game.gate_mark(s.progress(6),side))<.02)
	button(game.gate_mark(s.progress(6),side),false)

func pull():
	var s = game.state
	var path: PackedVector2Array = game.hud.paddle_path()
	assert(game.paddle_ready() and path.size()==25)
	assert(game.hud.target(path[0])=="rim")
	button(path[0],true)
	assert(game.pulling_paddle)
	var shaft: float = s.shafts[2]
	for i in range(1,path.size()):
		for j in range(1,4):
			var cursor := path[i-1].lerp(path[i],j/3.)
			game._process(1./60)
			move(cursor)
			if not game.pulling_paddle: break
		if not game.pulling_paddle: break
	button(path[-1],false)
	assert(s.shafts[2]>shaft and not game.flight.is_running())

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.levels = [3,2,3,1]
	s.projects = [3,3,1,0,0]
	s.couplings = [1,1,0,0,0]
	s.muted = true
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(3)
	settle()
	dock = game.island.districts.docks[3]
	line = game.island.districts.lines[3]
	s.brass = 5000
	assert(s.stage(3,1) and s.turn_rim(3,8)>0)
	game._process(0)
	var original: Dictionary = game.current_view()
	focus_key()
	transit(60)
	assert(game.roof_focused)
	s.brass = s.order_price()
	game._process(65)
	transit(30)
	assert(s.projects[2]==2)
	for step in [2,3]:
		game.hud.timer = 0
		controls()
		s.brass = 5500 if step==2 else 6000
		drag(line.origin,line.ports[0])
		assert(s.order==3 and s.turn_rim(3,10)>0)
		game._process(.02)
		game.hud.timer = 0
		if step==2:
			assert(game.axle_clear(-1) and game.axle_clear(1))
			await photo("axle")
			slide(-1)
			slide(1)
			assert(is_equal_approx(s.progress(6),.50))
			await photo("joined")
		else:
			await photo("coupling")
			pull()
			assert(s.journals_seated())
		s.brass = s.order_price()
		game._process(.05)
		for n in 1800:
			game._process(1./60)
			if game.flight.is_running():
				assert(step==2 and s.progress(6)>=.75)
				transit(120)
				assert(s.progress(6)<.80)
			if s.progress(6)>=.82: break
		assert(s.progress(6)>=.82)
		controls()
		await photo("blades" if step==2 else "gears")
		pull()
		if step==2: game._process(90)
	focus_key()
	transit(60)
	assert(not game.roof_focused and game.focus.is_equal_approx(original.focus))
	assert(is_equal_approx(game.zoom,original.zoom))
	assert(is_equal_approx(game.pitch,original.pitch) and is_equal_approx(game.yaw,original.yaw))
	assert(peak<700)
	focus_key()
	assert(game.flight.is_running())
	game.flight.custom_step(.15)
	game.change_zoom(.92)
	var manual: Dictionary = game.current_view()
	game._process(.2)
	assert(not game.roof_focused and not game.flight.is_running())
	assert(game.current_view()==manual)
	print("PASS: Tideforge focus | ",steps," camera steps, peak dock speed ",peak," px/s")
	quit()
