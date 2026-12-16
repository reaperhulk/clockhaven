extends "res://tests/bench.gd"
## The last socket stroke starts with the fifteenth facade and leaves it half raised.
var eye := preload("res://orbit_pick.gd").new()
var peak := 0.0

func controls():
	var line = game.island.districts.lines[2]
	var hub: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	for i in 48:
		var radial := Vector2.from_angle(i*TAU/48)*Vector2(1,game.view_sine)
		var point: Vector2 = hub+radial*.73*800/game.zoom
		assert(game.on_key(point) and not game.hud.torque_panel().has_point(point),str(point))
		assert(Rect2(8,106,1264,597).has_point(game.rim_center()+radial*game.rim_radius()))
	for index in 2:
		var tip: Vector2 = game.screen_point(line.ports[index])
		var axis := tip.direction_to(game.screen_point(line.ports[1-index]))
		var rect: Rect2 = game.hud.fitting_rect(tip,-axis,game.hud.pair_outline(line,index))
		assert(rect.has_area() and not rect.grow(66).has_point(hub))

func stroke(hz: int, slot: int):
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,0]
	s.projects = [3,0,0,0,0]
	s.couplings = [1,0,0,0,0]
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(2)
	settle()
	var map = game.island.districts
	var wheel: Node3D = map.docks[2].find_child("SocketWheel",true,false)
	var last: Node3D = map.lifts[2][0][0].get_child(map.HOUSES-1)
	s.brass = 0
	assert(s.stage(2,slot) and s.turn_rim(2,10)>0)
	s.brass = s.tooling_price(2)
	assert(s.turn_dial(TAU,2)>0)
	s.brass = s.order_price()
	assert(s.invest(2,0,slot) and s.turn_dial(TAU,2)>0)
	var dt := 1./hz
	game._process(0)
	assert(not game.dial_ready() and not last.visible)
	if hz==60: await photo("coast")
	game.act("focus_roof")
	settle()
	assert(game.roof_focused)
	controls()
	for tick in 15*hz:
		game._process(dt)
		if game.dial_ready(): break
		assert(not last.visible)
	assert(game.dial_ready() and s.progress(5)>=.66-1e-8)
	if hz==60: await photo("pickup")
	var target: Vector2 = game.dial_mark(s.dial_remaining(2))
	var p: Vector2 = game.dial_mark()
	assert(game.hud.target(p)=="rim")
	button(p,true)
	assert(game.turning_dial and not s.couplings[1])
	var start: float = s.shafts[1]
	var origin: float = s.turns[1][slot-1]
	var mark: Vector3 = game.socket_index()
	for i in hz*3:
		game._process(dt)
		var point := wheel.to_global(mark)
		peak = maxf(peak,game.screen_point(point).distance_to(game.dial_mark()))
		if i%4==0:
			var hit: Vector3 = eye.pick(game.island,game.camera,game.dial_mark())
			assert(eye.found and hit.distance_to(point)<.01,str([i,hit,point]))
		assert(target.distance_to(game.dial_mark(s.dial_remaining(2)))<.01)
		if hz==60 and i==45: await photo("turn")
		p = game.dial_mark(minf(2*dt,s.dial_remaining(2)))
		move(p)
		if not game.turning_dial: break
	assert(not game.turning_dial and s.couplings[1]==slot)
	button(p,false)
	game._process(0)
	assert(is_equal_approx(s.progress(5),.83) and not game.dial_ready())
	assert(absf(last.scale.y-.5)<.001,str(last.scale))
	assert(is_equal_approx(s.shafts[1]-start,(s.turns[1][slot-1]-origin)*s.gearing(slot)))
	assert(peak<.01)
	if hz==60: await photo("half")
	game._process(60)
	assert(s.projects[1]==1 and not s.jobs.has(5))
	controls()
	if hz==60: await photo("finished")
	game.act("focus_roof")
	settle()
	assert(not game.roof_focused)
	game.free()

func run():
	for step in 3: await stocked(step)
	for hz in [30,60,120]: await stroke(hz,2 if hz==120 else 1)
	print("PASS: Last lantern | peak inlay error ",peak," px")
	quit()

# A stocked arrival should offer the same first stroke as a plan.
# Read the projected rim through actual mouse events on both forks.
func stocked(step: int):
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,0]
	s.projects = [3,step,0,0,0]
	s.couplings = [1,0,0,0,0]
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(2)
	settle()
	s.brass = s.PROJECT_COSTS[1][step]
	var source = s.simulation_copy()
	for slot in [1,2]:
		for hz in [30,60,120]:
			s = source.simulation_copy()
			game.state = s
			assert(s.invest(2,step,slot))
			game._process(.3)
			var dt: float = 1./hz
			assert(game.rim_ready() and not game.dial_ready())
			var angle := -.25
			var p := point(angle).round()
			assert(game.hud.target(p)=="rim")
			button(p,true)
			assert(game.turning_rim==2 and s.couplings[1]==slot)
			move(point(angle-.09).round())
			assert(s.couplings[1]==slot)
			move(point(angle+.12).round())
			assert(not s.couplings[1])
			button(p,false)
			assert(s.couplings[1]==slot)
			game._process(.15)
			var start: float = s.shafts[1]
			var fork: float = s.turns[1][slot-1]
			var left: float = s.hand_remaining(2,true)
			var before: float = s.stage_seconds(2,slot)
			button(p,true)
			var ticks := 0
			for i in hz*5:
				angle += 2.5*dt
				p = point(angle).round()
				move(p)
				ticks += 1
				if not game.rim_ready(): break
				assert(not s.couplings[1])
				game._process(dt)
				if hz==60 and slot==1 and ticks==42: await photo("rim-"+str(step))
			assert(not game.turning_rim and s.couplings[1]==slot)
			assert(is_equal_approx(s.progress(5),.25) and game.dial_ready())
			assert(is_equal_approx(s.shafts[1]-start,left))
			assert(is_equal_approx((s.turns[1][slot-1]-fork)*s.gearing(slot),left))
			button(p,false)
			game._process(0)
			var saved: float = before-ticks*dt-s.stage_seconds(2,slot)
			assert(is_finite(saved) and saved>0)
			if hz==60:
				print("Stocked ",step," fork ",slot," | saved ",saved," seconds")
				if slot==1: await photo("handoff-"+str(step))
	game.free()
