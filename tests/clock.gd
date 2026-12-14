extends "res://tests/inspection.gd"
## Check the swept envelope of the moving metal, including gears behind
## opaque dials. All distances are in the local frame of one clock face.
# Project the triangles onto the dial. The narrowest point of a
# polygonal bore lies halfway along a facet, between the vertices.
func bore(part: Node3D) -> float:
	var faces: PackedVector3Array = part.get_child(0).mesh.get_faces()
	var radius := INF
	for i in range(0,faces.size(),3):
		var tri := PackedVector2Array()
		for j in 3:
			var v := faces[i+j]
			tri.append(Vector2(v.x,v.z))
		assert(not Geometry2D.is_point_in_polygon(Vector2.ZERO,tri))
		for j in 3:
			if tri[j]==tri[j-1]: continue
			var point := Geometry2D.get_closest_point_to_segment(Vector2.ZERO,tri[j-1],tri[j])
			radius = minf(radius,point.length())
	return radius

func clearance(clock):
	var minute: AABB = clock.minute.get_child(0).mesh.get_aabb()
	var hour: AABB = clock.hour.get_child(0).mesh.get_aabb()
	var gap: float = clock.minute.position.y+minute.position.y-clock.hour.position.y-hour.end.y
	assert(gap>0.03)
	var reach := 0.0
	var top := 0.0
	var back_top := 0.0
	var front_low := INF
	var rims := PackedFloat64Array()
	for wheel in clock.wheels:
		var axle: Vector3 = wheel.position
		var rim := 0.0
		for vertex in wheel.get_child(0).mesh.get_faces():
			rim = maxf(rim,vertex.slide(Vector3.UP).length())
			if is_equal_approx(axle.y,clock.BACK):
				back_top = maxf(back_top,axle.y+vertex.y)
			else:
				front_low = minf(front_low,axle.y+vertex.y)
			reach = maxf(reach,axle.slide(Vector3.UP).length()+vertex.slide(Vector3.UP).length())
			top = maxf(top,axle.y+vertex.y)
		rims.append(rim)
	var layer_gap := front_low-back_top
	assert(layer_gap>0.009)
	var hub_gap: float = minf(bore(clock.wheels[5]),bore(clock.hour))-clock.SPINDLE
	assert(hub_gap>0.0009)
	for i in range(1,4):
		var neighbor := 1+i%3
		var pos: Vector3 = clock.wheels[i].position
		assert(pos.distance_to(clock.wheels[neighbor].position)>rims[i]+rims[neighbor])
		assert(is_equal_approx(pos.distance_to(clock.wheels[0].position),0.34))
	assert(clock.wheels[4].position.slide(Vector3.UP)==clock.wheels[1].position.slide(Vector3.UP))
	assert(is_equal_approx(clock.wheels[4].position.distance_to(clock.wheels[5].position),0.34))
	print("Motion works | layer gap ",layer_gap," | spindle gap ",hub_gap)
	assert(top+0.03<clock.hour.position.y+hour.position.y)
	# Every projected ray crosses the continuous inner ring at radius
	# 0.66 or enters the solid backing first. The inner ring extends
	# into the backing, with no gap underneath it.
	assert(reach<0.64*cos(PI/64) and 0.66<0.7*cos(PI/64))
	assert(clock.LIP_BASE<0.09 and 0.66<1.15*cos(PI/48))
	for layer in [[back_top,clock.BACK_LIMIT],[top,clock.FRONT_LIMIT]]:
		var slope := tan(asin(layer[1]))
		var margin: float = clock.LIP_TOP-layer[0]-(0.66+reach)*slope
		assert(margin>0.005)
		print("Dial lip clearance ",margin)
	assert(clock.LIP_TOP+0.025<clock.hour.position.y+hour.position.y)
	print("Clock | hand gap ",gap)

# A shadow toggle may add back caps, but cannot change a side wall
# or a tooth. Compare the submitted triangles, even at subpixel sizes.
func check_caps(clock):
	for meshes in clock.variants:
		var closed: PackedVector3Array = meshes[2].get_faces()
		var exposed := PackedVector3Array()
		for i in range(0,closed.size(),3):
			var a := closed[i]
			var b := closed[i+1]
			var c := closed[i+2]
			if a.y==b.y and a.y==c.y and (c-a).cross(b-a).y<0: continue
			exposed.append(a)
			exposed.append(b)
			exposed.append(c)
		assert(meshes[3].get_faces()==exposed,"Clock detail moved a visible surface")

# The two coupled layers always change detail together. Shadows
# need the closed mesh even if all rear caps face away from us.
func check_detail(city, clock):
	var poses := []
	for wheel in clock.wheels: poses.append(wheel.transform)
	var front: Vector3 = clock.dial.global_basis.y.normalized()
	var counts := []
	for setting in [[22,false,false],[22,false,true],[22,true,false],[300,false,false]]:
		city.wheel_detail(setting[0],setting[1])
		clock.visibility(front,setting[2])
		var triangles := 0
		for i in clock.wheels.size():
			assert(clock.wheels[i].transform==poses[i])
			triangles += clock.parts[i].mesh.get_faces().size()/3
		counts.append(triangles)
	print("Clock triangles | distant, shadows, full, close ",counts)
	assert(counts[0]<counts[1] and counts[1]<counts[2] and counts[2]==counts[3])
	clock.visibility(-front,false)
	for wheel in clock.wheels: assert(not wheel.visible)
	clock.visibility(-front,true)
	for wheel in clock.wheels: assert(wheel.visible)

# Compare an exposed edge, both sides of each visibility threshold
# and an oblique rear pose against the complete train at the same time.
func compare_edges(clock):
	game.display.shadows = 0
	var peak := 0
	for cosine in [-0.19,0.0,clock.FRONT_LIMIT-0.0001,clock.FRONT_LIMIT+0.0001,
			clock.BACK_LIMIT-0.0001,clock.BACK_LIMIT+0.0001]:
		game.yaw = acos(cosine/cos(game.pitch))
		game.update_camera()
		assert(not game.sun.shadow_enabled)
		assert(clock.wheels[0].visible==(cosine>clock.BACK_LIMIT))
		assert(clock.wheels[-1].visible==(cosine>clock.FRONT_LIMIT))
		if not output: continue
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		var reduced := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		for dial in game.island.clocks: dial.visibility(game.camera.basis.z,true)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var full := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		assert(full>reduced)
		peak = maxi(peak,full-reduced)
		var reference := root.get_texture().get_image()
		assert(frame.get_data()==reference.get_data(),str("Clock edge changed at ",cosine))
	if output: print("Dial edge | six pixel matches | peak triangles skipped ",peak)
	game.display.shadows = 1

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
	check_caps(front)
	check_detail(city,front)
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
	await compare_edges(front)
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
				assert(game.camera.basis.z.dot(clock.dial.global_basis.y.normalized())<=clock.BACK_LIMIT)
			near(sun.rotation.y,-s.shafts[1]/3.0)
			for j in 3:
				var satellite = clock.wheels[j+1]
				var a := TAU*j/3
				var contact: float = (a-sun.rotation.y)*12+(a+PI-satellite.rotation.y)*36
				near(contact,PI)
			var pin = clock.wheels[4]
			var output_gear = clock.wheels[5]
			near(pin.rotation.y,clock.wheels[1].rotation.y)
			near((PI-pin.rotation.y)*12-output_gear.rotation.y*48,PI)
			near(output_gear.rotation.y-clock.offsets[5],-s.shafts[1]/36.0)
	assert(hidden>=144)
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
				near(line.drums[j].rotation.z,-original[k]-travel*s.gearing(s.couplings[k]))
				near(line.returns[j].rotation.z,-angle*s.gearing(j+1))
		var star: float = original[1]+travel*s.gearing(s.couplings[1])
		for dial in city.clocks:
			near(dial.minute.rotation.y,PI-dial.EPOCH-star/3.0)
			near(dial.wheels[0].rotation.y,-star/3.0)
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
