extends "res://tests/skyport_motion.gd"
## A powered turn measured against the same motor running unattended.
## On a display, independently track the nut, handwheel and middle window.
func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	site = 2
	s.levels = [3,2,1,0]
	s.projects[0] = 3
	var city = game.island
	city.populate(s)
	game.act("home")
	game._process(3)
	game.automatic = false
	game.pitch = 0.70
	game.zoom = 7.5
	game.focus = Vector3(3.03,4.06,-3.54)
	game.yaw = -0.42
	game.update_camera()
	var rest: float = city.jack_nut.global_rotation.y
	s.brass = s.cost(2)
	assert(s.buy(2))
	city.populate(s,2)
	var motor = s.simulation_copy()
	var cursor := Control.new()
	cursor.name = "Pointer"
	game.hud.add_child(cursor)
	cursor.draw.connect(paint)
	if output: DirAccess.make_dir_recursive_absolute(output)
	var peak := Vector3.ZERO
	var speed := 0.0
	var acceleration := 0.0
	var errors: Array[Vector2] = []
	var origin := 0.0
	var initial := 0.0
	var extra := 0.0
	var paused := false
	for i in 100:
		# Sample at 30 Hz, at rest, under hand power and after release.
		game._process(1.0/30)
		motor.advance(1.0/30)
		var angle := clampf((i-15)*0.15,0,7.65)
		pointer = game.screen_point(game.socket_face(2)+Vector3.BACK.rotated(Vector3.UP,-angle)*0.74)
		if i>66: pointer = pointer.lerp(game.gold_point(2,game.sky_grip().y+game.GOLD_ARC),smoothstep(66,97,i))
		if i==15:
			initial = s.progress(2)*16
			assert(game.hud.target(pointer)=="roof")
			down = true
			button(pointer,true)
			assert(game.pushing_roof)
		if down: move(pointer)
		if i==66:
			down = false
			button(pointer,false)
		var shaft: float = motor.progress(2)*16
		if down and not paused:
			extra = maxf(0,minf(8,initial+angle)-shaft)
			paused = initial+angle>=8
		var work := (shaft+extra)/16
		if i in range(22,59): assert(absf(game.roof_wheel_rpm-4.5*60/TAU)<0.01)
		assert(absf(work-s.progress(2))<0.00001)
		assert(absf(extra/16-s.roof_share(2))<0.00001)
		assert(s.brass==motor.brass and s.output_angle==motor.output_angle)
		assert(absf(angle_difference(city.jack_driver.global_rotation.y,-16*work))<0.00002)
		assert(absf(angle_difference(city.jack_nut.global_rotation.y,rest+16*work*2/3))<0.00002)
		if output:
			game.hud.mouse = pointer
			cursor.queue_redraw()
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			assert(frame.save_jpg(output.path_join("%03d.jpg"%i),0.98)==OK)
			var y := window_center(frame)
			var rise := (0.40*work+0.16*smoothstep(0.16,1.0,work))*cos(0.70)*800/7.5
			if i==0: origin = y+rise
			var phase := Vector2(tooth_error(frame,city.jack_driver,16,work*16),tooth_error(frame,city.jack_nut,24,-rest-work*16*2/3))
			peak = peak.max(Vector3(phase.x,phase.y,origin-y-rise).abs())
			errors.append(phase)
			# A 15-frame difference spans half a second. Divide degrees
			# by three to convert the residual to revolutions per minute.
			if i>=15:
				var rate := (phase-errors[i-15])/3
				speed = maxf(speed,maxf(absf(rate.x),absf(rate.y)))
				if i>=30:
					var change := (rate-(errors[i-15]-errors[i-30])/3)*2
					acceleration = maxf(acceleration,maxf(absf(change.x),absf(change.y)))
	assert(paused and extra>5 and s.progress(2)>0.5 and not game.pushing_roof)
	if output:
		print("Peak degrees and pixels ",peak," rpm ",speed," rpm/s ",acceleration)
		assert(peak.x<1.5 and peak.y<1.5 and peak.z<0.8 and speed<0.5 and acceleration<1.5)
	await nut_finish(rest)
	print("PASS: Skyport assist | 16:24 pair, 50% and 75% stops and unchanged brass")
	quit()

func nut_finish(rest: float):
	var s = game.state
	var city = game.island
	assert(s.can_push_gold(2) and s.push_roof(2,99)==0)
	var motor = s.simulation_copy()
	var ratio: float = s.follower_ratio(2)
	var origin: Vector2 = game.gold_center(2)
	var axes: Vector2 = Vector2(1,game.view_sine)*game.gold_radius(2)
	var start: float = game.sky_grip().y+game.GOLD_ARC
	pointer = origin+Vector2.from_angle(start)*axes
	await photo("nut-ready")
	assert(game.hud.target(pointer)=="roof")
	button(pointer,true)
	assert(game.pushing_gold)
	down = true
	var before: float = s.progress(2)
	move(origin+Vector2.from_angle(start+.1)*axes)
	move(pointer)
	assert(s.progress(2)==before)
	var work: float = before*16
	var index := 100
	for tick in 60:
		game._process(1./60)
		motor.advance(1./60)
		pointer = game.gold_center(2)+Vector2.from_angle(start-.05*(tick+1))*axes
		move(pointer)
		work = minf(work+.05/ratio,16*s.GOLD_STOP)
		assert(absf(s.progress(2)*16-work)<.0001)
		assert(absf(angle_difference(city.jack_nut.global_rotation.y,rest+work*ratio))<.00002)
		assert(absf(angle_difference(city.jack_driver.global_rotation.y,-work))<.00002)
		assert(motor.brass==s.brass and motor.output_angle==s.output_angle)
		if tick%2==1 and output:
			game.hud.get_node("Pointer").queue_redraw()
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			assert(image.save_jpg(output.path_join("%03d.jpg"%index),.98)==OK)
			index += 1
			var err := tooth_error(image,city.jack_nut,24,-rest-work*ratio)
			assert(absf(err)<1.5,str(err))
		if tick==13: await photo("nut-turn")
		if not s.can_push_gold(2): break
	assert(is_equal_approx(s.progress(2),s.GOLD_STOP))
	assert(s.push_roof(2,99,true)==0 and s.progress(2)>motor.progress(2))
	button(pointer,false)
	down = false
	var release := pointer
	for j in 18:
		game._process(1./30)
		pointer = release+Vector2(100,60)*smoothstep(0,15,j)
		if output:
			game.hud.get_node("Pointer").queue_redraw()
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(output.path_join("%03d.jpg"%index),.98)==OK)
			index += 1
	await photo("nut-done")
	assert(not game.pushing_gold)
	print("Skyport nut | ",before," to 75%, vs ",motor.progress(2)," unattended")
