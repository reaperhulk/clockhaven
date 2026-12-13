extends "res://tests/inspection.gd"
## Check the swept envelope of the moving metal, including gears behind
## opaque dials. All distances are in the local frame of one clock face.
func clearance(clock):
	var minute: AABB = clock.minute.get_child(0).mesh.get_aabb()
	var hour: AABB = clock.hour.get_child(0).mesh.get_aabb()
	var gap: float = clock.minute.position.y+minute.position.y-clock.hour.position.y-hour.end.y
	assert(gap>0.03)
	var reach := 0.0
	var top := 0.0
	for wheel in clock.wheels:
		var axle: Vector3 = wheel.get_parent().position
		for vertex in wheel.get_child(0).mesh.get_faces():
			reach = maxf(reach,axle.slide(Vector3.UP).length()+vertex.slide(Vector3.UP).length())
			top = maxf(top,axle.y+vertex.y)
	assert(top+0.03<clock.hour.position.y+hour.position.y)
	# Even at the most oblique culled angle the complete gear silhouette
	# must fall inside the inscribed circle of the 48-sided backing.
	var slope := tan(acos(clock.REAR))
	var margin := 1.15*cos(PI/48)-reach-(top-0.09)*slope
	assert(margin>0.02)
	print("Clock | hand gap ",gap," | backing margin ",margin)

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [5,5,5,1]
	s.projects = [3,3,4,4,4]
	s.couplings = [1,2,1,2,1]
	var city = game.island
	city.populate(s)
	game.act("home")
	game._process(0)
	assert(city.clocks.size()==4)
	var front = city.clocks[0]
	clearance(front)
	near(front.minute.rotation.y,PI-TAU/6)
	near(front.hour.rotation.y,PI-TAU*10.16666666666667/12)
	game.automatic = false
	game.zoom = 3.2
	game.pitch = 0.28
	game.yaw = 0
	game.focus = front.dial.global_position
	await capture("bell-face")
	for clock in city.clocks:
		for wheel in clock.wheels: assert(wheel.is_visible_in_tree())
	game.zoom = 28.7
	game.pitch = 0.68
	var hidden := 0
	for i in 72:
		game.yaw = TAU*i/72
		game.update_camera()
		if i in [12,43]: s.shift(not s.drive)
		if i==24: s.wind()
		var before: float = s.shafts[1]
		var hand: float = front.minute.rotation.y
		var hour: float = front.hour.rotation.y
		game._process([1.0/30,1.0/144,0.12][i%3])
		var travel: float = s.shafts[1]-before
		assert(travel>0)
		near(front.minute.rotation.y-hand,-travel/3.0)
		near(front.hour.rotation.y-hour,-travel/36.0)
		for clock in city.clocks:
			near(clock.minute.rotation.y,front.minute.rotation.y)
			near(clock.hour.rotation.y,front.hour.rotation.y)
			var sun = clock.wheels[0]
			if not sun.visible:
				hidden += 1
				assert(game.camera.basis.z.dot(clock.dial.global_basis.y.normalized())<=-clock.REAR)
			near(sun.rotation.y,-1.8*s.shafts[1])
			for j in 3:
				var satellite = clock.wheels[j+1]
				var a := TAU*j/3
				var contact: float = (a-sun.rotation.y)*12+(a+PI-satellite.rotation.y)*18
				near(contact,PI)
	assert(hidden>72)
	game.zoom = 3.2
	game.pitch = 0.28
	game.yaw = 1.12
	await capture("bell-side")
	await check_rewind()
	print("PASS: four clock faces, 12:1 hands and live tooth phase through ",hidden," hidden poses")
	quit()

func check_rewind():
	var s = game.state
	var city = game.island
	game.act("home")
	game.act("drive")
	game._process(0.5)
	assert(s.drive and absf(s.input_angle*2-s.output_angle)>0.1)
	var phase: float = city.mesh_offset
	var expected: float = s.work_factor(1)
	var original: Array = s.shafts.duplicate()
	var turns: Array = s.turns.duplicate(true)
	s.couplings[3] = 0
	game.act("rewind")
	await capture("rewind-reward")
	game.act("yes")
	var key := InputEventKey.new()
	key.keycode = KEY_LEFT
	key.pressed = true
	var yaw: float = game.yaw
	game._input(key)
	assert(game.yaw==yaw)
	for i in 39:
		game._process(0.02)
		var travel: float = city.motion-s.output_angle
		var driver: float = s.input_angle+travel/2.0
		near(city.pairs[1][1].rotation.y,driver)
		near(city.pairs[1][2].rotation.y,city.pair_phase[1]-city.motion+phase)
		near(city.handwheel.rotation.y,-driver/2.0)
		for j in 4: near(city.mill_wheels[j].rotation.y,-city.motion-s.mill_offsets[j])
		assert(s.shafts==original and s.turns==turns)
		for k in 5:
			var line = city.districts.lines[k+1]
			for j in 2:
				var angle: float = turns[k][j]+(travel if s.couplings[k]==j+1 else 0.0)
				near(line.wheels[j][0].rotation.y,angle)
				near(line.returns[j].rotation.z,-angle*s.gearing(j+1))
		var star: float = original[1]+travel*s.gearing(s.couplings[1])
		for dial in city.clocks:
			near(dial.minute.rotation.y,PI-dial.EPOCH-star/3.0)
			near(dial.wheels[0].rotation.y,-1.8*star)
		assert(s.rewinds==0 and absf(travel)<=TAU)
		if i==23: await capture("rewind-closing")
	await capture("rewind-sealed")
	game._process(0.04)
	assert(s.rewinds==1 and s.suns==1 and s.work_factor()==expected)
	assert(s.permanent()==3 and city.engaged==0 and city.mesh_offset==0)
	assert(city.districts.sockets.size()==5)
	for socket in city.districts.sockets:
		assert(is_instance_valid(socket) and city.districts.is_ancestor_of(socket))
	await capture("rewind-reset")
	if output:
		var a := Image.load_from_file(output.path_join("rewind-sealed.png"))
		var b := Image.load_from_file(output.path_join("rewind-reset.png"))
		assert(a.get_data()==b.get_data(),"Visible cut at era change")
	game._process(0.18)
	await capture("rewind-opening")
	game._process(0.25)
	assert(game.rewinding==0 and not game.bezel.visible and game.hud.modulate.a==1)
	assert(s.rewinds==1 and s.suns==1 and s.wind())
	print("Rewind | continuous overdrive, sealed reset, one sun and fresh bench")
