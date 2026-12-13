extends "res://tests/rim.gd"
## Grab the actual pinion from its projected surface in both districts.
func grip(pin: Node3D, angle: float, id: int) -> Vector2:
	var offset := Vector3.BACK.rotated(Vector3.UP,angle)*0.29
	return game.screen_point(pin.global_position+offset+Vector3.UP*(0.035 if id==1 else 0.053))

func check(id: int):
	var s = game.state
	s.levels = [3,2,3,0]
	s.projects = [2,0,0,0,0] if id==1 else [3,2,0,0,0]
	s.couplings = [1,1,0,0,0]
	s.brass = 40000
	s.muted = true
	game.island.populate(s)
	game.act("home")
	game.fly_to(id)
	settle()
	assert(s.invest(id,2,1))
	game.island.sync_sections(s)
	for frame in 120:
		if s.progress(id+3)>=0.25: break
		game._process(0.25)
	game._process(1.0/30)
	var map = game.island.districts
	var pin: Node3D = map.roof_pins[id]
	var rim: Node3D = map.docks[id].find_child("Windlass" if id==1 else "Dome",true,false)
	var begin: float = s.shafts[id-1]
	var motor: float = s.output_angle
	var start_pin := pin.basis.z
	var start_rim := rim.basis.z
	var p := grip(pin,0,id)
	assert(game.dial_ready() and game.on_roof_pinion(p))
	assert(is_same(game.hud.target(p),"rim"))
	button(p,true)
	assert(game.turning_pinion and game.turning_dial)
	move(grip(pin,0.08,id))
	assert(s.couplings[id-1]==0 and s.output_angle==motor)
	var peak := 0.0
	for i in range(1,21):
		var tick := i if i<7 else (12-i if i<10 else i-6)
		var angle := tick*0.08
		peak = maxf(angle,peak)
		p = grip(pin,angle,id)
		move(p)
		game._process(1.0/30)
		assert(absf(s.shafts[id-1]-begin-peak)<0.0001)
		assert(absf(start_pin.signed_angle_to(pin.basis.z,Vector3.UP)-peak)<0.0001)
		assert(absf(start_rim.signed_angle_to(rim.basis.z,Vector3.UP)+peak/3)<0.0001)
	# Hold the same pinion at 120 Hz with uneven pointer delivery.
	# The short and long intervals both represent three radians per second.
	for i in 16:
		var ticks: int = [4,3,4,2][i%4]
		for j in ticks-1: game._process(1.0/120)
		peak += ticks*3.0/120
		p = grip(pin,peak,id)
		move(p)
		game._process(1.0/120)
		assert(absf(s.shafts[id-1]-begin-peak)<0.0001)
		assert(absf(start_rim.signed_angle_to(rim.basis.z,Vector3.UP)+peak/3)<0.0001)
	button(p,false)
	assert(not game.turning_pinion and s.couplings[id-1]==1)
	game._process(0.1)
	assert(s.shafts[id-1]>begin+peak)
	# Multiple input events and releases share the tick's travel budget.
	begin = s.shafts[id-1]
	for i in 5:
		button(grip(pin,0,id),true)
		move(grip(pin,1.0,id))
		button(grip(pin,1.0,id),false)
	assert(absf(s.shafts[id-1]-begin-0.14)<0.0001)
	game.yaw = PI
	game.update_camera()
	assert(not game.on_roof_pinion(grip(pin,0,id)))

func run():
	for id in [1,2]:
		game = preload("res://main.tscn").instantiate()
		game.benchmarking = true
		root.add_child(game)
		game.set_process(false)
		check(id)
		game.free()
	print("PASS: roof pinions, reversed travel, ratchet, clutch return and event budget")
	quit()
