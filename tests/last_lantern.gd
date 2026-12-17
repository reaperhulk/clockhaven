extends "res://tests/bench.gd"
## The last socket stroke starts with the fifteenth facade and leaves it half raised.
var eye := preload("res://orbit_pick.gd").new()
var peak := 0.0
var rim_error := 0.0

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
	if output: DirAccess.make_dir_recursive_absolute(output)
	for district in range(1,6):
		for step in (3 if district<=2 else 4): await stocked(district,step)
	for hz in [30,60,120]: await stroke(hz,2 if hz==120 else 1)
	print("PASS: Last lantern | peak inlay error ",peak," px | rim ",rim_error," px")
	quit()

# A stocked arrival should offer the same first stroke as a plan.
# Read the projected rim through actual mouse events on both forks.
func stocked(district: int, step: int):
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	var k := district-1
	var id := district+3
	s.levels = [3,2,0,0] if district==1 else [3,2,3,0]
	if district==2:
		s.projects[0] = 3
		s.couplings[0] = 1
	if district>=3:
		s.levels[3] = 1
		s.projects = [3,3,4,4,0] if district==5 else [3,3,0,0,0]
	s.projects[k] = step
	var label: String = s.REGIONS[district]+"-"+str(step)
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(district)
	settle()
	s.brass = s.PROJECT_COSTS[k][step]
	var source = s.simulation_copy()
	var pickup := 2.85 if district in [1,3] else -.25
	payment(source,district,pickup)
	if [district,step] in [[2,1],[3,2],[5,3]]:
		s = source.simulation_copy()
		game.state = s
		assert(s.invest(district,step,1))
		game._process(.1)
		button(point(pickup),true)
		assert(game.turning_rim==district)
		game._process(s.stage_seconds(district,1)+.1)
		assert(not game.turning_rim and game.rim_ready() and s.hand_start(district)==.5)
		button(point(pickup),false)
	for slot in [1,2]:
		for hz in [30,60,120,144]:
			s = source.simulation_copy()
			game.state = s
			assert(s.invest(district,step,slot))
			game._process(.3)
			var dt: float = 1./hz
			assert(game.rim_ready() and not game.dial_ready())
			var angle := pickup
			var p := point(angle).round()
			assert(game.hud.target(p)=="rim")
			button(p,true)
			assert(game.turning_rim==district and s.couplings[k]==slot)
			move(point(angle-.09).round())
			assert(s.couplings[k]==slot)
			move(point(angle+.12).round())
			assert(not s.couplings[k])
			button(p,false)
			assert(s.couplings[k]==slot)
			game._process(.15)
			var start: float = s.shafts[k]
			var fork: float = s.turns[k][slot-1]
			var left: float = s.hand_remaining(district,true)
			var before: float = s.stage_seconds(district,slot)
			button(p,true)
			var ticks := 0
			var speed := 2.5 if hz==60 else 3.95
			var initial: float = game.rim_vector(p).angle()
			for i in hz*5:
				angle += speed*dt
				p = point(angle).round()
				move(p)
				ticks += 1
				if not game.rim_ready(): break
				var tooth := point(initial+s.shafts[k]-start)
				rim_error = maxf(rim_error,p.distance_to(tooth))
				assert(rim_error<1.5 and point(game.rim_pickup+s.shafts[k]).distance_to(tooth)<.01)
				assert(not s.couplings[k])
				game._process(dt)
				if hz==60 and slot==1 and ticks==42: await photo("rim-"+label)
			assert(not game.turning_rim and s.couplings[k]==slot)
			assert(is_equal_approx(s.progress(id),.25) and s.tool_ready(district),label)
			assert(is_equal_approx(s.shafts[k]-start,left))
			assert(is_equal_approx((s.turns[k][slot-1]-fork)*s.gearing(slot),left))
			button(p,false)
			game._process(0)
			var saved: float = before-ticks*dt-s.stage_seconds(district,slot)
			assert(is_finite(saved) and saved>0,str([label,slot,hz,saved]))
			if hz==60:
				print("Stocked ",label," fork ",slot," | saved ",saved," seconds")
				if slot==1: await photo("handoff-"+label)
	game.free()

# Cross the price within a frame, comparing a press with an active stroke.
func payment(source, district: int, angle: float):
	var k := district-1
	for forward in [false,true]:
		var s = source.simulation_copy()
		game.state = s
		s.brass = 0
		assert(s.stage(district,1))
		game._process(.1)
		var p := point(angle).round()
		button(p,true)
		assert(game.turning_rim==district)
		if forward:
			p = point(angle+.2).round()
			move(p)
			assert(s.progress(district+3)>0)
		var shaft: float = s.shafts[k]
		s.brass = s.order_price()-.1
		game._process(.25)
		assert(s.jobs.has(district+3) and game.turning_rim==district)
		if forward:
			assert(not s.couplings[k] and shaft==s.shafts[k])
		else:
			assert(s.couplings[k]==1 and s.shafts[k]>shaft)
		shaft = s.shafts[k]
		p = point(angle+.3).round()
		move(p)
		assert(not s.couplings[k] and s.shafts[k]>shaft)
		if not forward: assert(point(game.rim_pickup+shaft).distance_to(point(angle).round())<1.5)
		# Further events in this frame share one capped allowance.
		for i in range(4,12):
			p = point(angle+.1*i).round()
			move(p)
		assert(s.shafts[k]-shaft<=.140001)
		button(p,false)
		assert(s.couplings[k]==1)
