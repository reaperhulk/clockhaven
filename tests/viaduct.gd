extends "res://tests/bench.gd"

var wheel: Node3D
var pin: Node3D
var socket: Node3D
var lower: Node3D

func check_mesh():
	var angle: float = game.state.shafts[4]
	assert(absf(angle_difference(-angle/2,wheel.rotation.y))<0.0001)
	assert(absf(angle_difference(PI,-64*wheel.rotation.y+12*(PI-pin.rotation.y)))<0.0001)
	assert(absf(angle_difference(PI,-32*socket.rotation.y+12*(PI-lower.rotation.y)))<0.0001)
	assert(absf(angle_difference(lower.rotation.y,pin.rotation.y))<0.0001)
	assert((lower.global_position-pin.global_position).slide(Vector3.UP).length()<0.0001)

func handle() -> Vector2:
	return game.screen_point(wheel.to_global(Vector3(0,0.164,0.65)))

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,0]
	s.couplings = [1,1,1,1,1]
	s.brass = 41400
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(5)
	settle()
	var map = game.island.districts
	var dock = map.docks[5]
	var line = map.lines[5]
	wheel = dock.find_child("ViaductCapstan",true,false)
	pin = dock.find_child("ViaductPinion",true,false)
	socket = dock.find_child("SocketWheel",true,false)
	lower = dock.find_child("SocketPinion",true,false)
	drag(line.origin,line.ports[0])
	assert(s.jobs.has(8) and s.turn_dial(1,5)==0)
	for i in 300:
		game._process(0.1)
		if game.dial_ready(): break
	assert(game.dial_ready() and not game.on_dial(game.dial_center()))
	check_mesh()
	await photo("winch")
	var p := handle()
	assert(p.distance_to(game.dial_mark())<0.01)
	button(p,true)
	assert(game.turning_dial and game.turning_rim==5)
	var start: float = s.shafts[4]
	game._process(0.35)
	assert(s.shafts[4]==start and s.couplings[4]==0)
	button(p,false)
	assert(s.couplings[4]==1)
	button(p,true)
	var v: Vector2 = game.dial_vector(p)
	# A burst between draws cannot buy extra work, even with regrips.
	for i in 12:
		var end: Vector2 = game.dial_center()+v.rotated(0.6)*Vector2(1,game.view_sine)
		move(end)
		button(end,false)
		button(p,true)
	assert(absf(s.shafts[4]-start-0.28)<0.0001)
	button(p,false)
	game._process(0)
	start = s.shafts[4]
	p = handle()
	button(p,true)
	v = game.dial_vector(p)
	var angle := 0.0
	var peak := 0.0
	for i in 270:
		var dt: float = 1.0/[30.0,60.0,144.0][i%3]
		game._process(dt)
		angle += dt*(-1.0 if i>=18 and i<28 else 1.0)
		peak = maxf(peak,angle)
		p = game.dial_center()+v.rotated(angle)*Vector2(1,game.view_sine)
		move(p)
		game._process(0)
		check_mesh()
		if not game.dial_ready(): break
		assert(s.couplings[4]==0)
		assert(absf(s.shafts[4]-start-2*peak)<0.0001)
		assert(handle().distance_to(game.dial_mark())<0.01)
	assert(is_equal_approx(s.progress(8),0.60) and s.couplings[4]==1)
	button(p,false)
	drag(line.ports[0],line.origin)
	var paused: float = s.shafts[4]
	game._process(1)
	assert(s.shafts[4]==paused)
	drag(line.origin,line.ports[0])
	game._process(60)
	assert(s.projects[4]==1)
	check_mesh()
	game.automatic = false
	game.focus = dock.to_global(Vector3.UP*0.9)
	game.zoom = 7.2
	game.pitch = 0.45
	game.update_camera()
	await photo("viaduct")
	s.brass = 50000
	assert(s.invest(5,1,1))
	var driver = map.drives[5].pinion
	var upper = dock.find_child("ZodiacPinion",true,false)
	var face = dock.find_child("ZodiacFace",true,false)
	for i in 100:
		game._process(0.6)
		var line_to_pin: Vector3 = upper.global_position-face.global_position
		var a := atan2(line_to_pin.x,line_to_pin.z)
		assert(absf(line_to_pin.y)<0.0001)
		assert(absf(line_to_pin.length()-72*game.Outer.DIAL_UNIT)<0.0001)
		assert((driver.global_position-upper.global_position).slide(Vector3.UP).length()<0.0001)
		assert(absf(angle_difference(driver.rotation.y-upper.rotation.y,a))<0.0001)
		var phase: float = 60*(a-face.rotation.y)+12*(a+PI-upper.rotation.y)
		assert(absf(angle_difference(PI,phase))<0.0001)
		assert(absf(angle_difference(-s.shafts[4]/5,face.rotation.y))<0.0001)
		check_mesh()
	assert(s.projects[4]==2)
	await photo("zodiac-drive")
	print("PASS: Viaduct | 32:12:64 phase, projected handle, reversal, stop and motor restart")
	quit()
