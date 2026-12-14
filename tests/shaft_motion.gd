extends SceneTree
## Read the brass helix along the centerline of the rendered spindle.
## A full shaft revolution moves the crossing by one collar spacing.
func _initialize():
	call_deferred("run")

func crossing(image: Image, start: Vector2, end: Vector2) -> float:
	var weighted := 0.0
	var count := 0
	assert(absf(start.y-end.y)<0.01)
	for x in range(ceili(end.x+18),floori(start.x-18)):
		for y in range(roundi(start.y)-2,roundi(start.y)+2):
			var pixel := image.get_pixel(x,y)
			if pixel.g<0.62 or pixel.r<0.75: continue
			weighted += (x+0.5-start.x)/(end.x-start.x)
			count += 1
	# The 0.38 radian strip covers about 28 pixels per scanline.
	assert(count>=80 and count<=136,str("Unreadable spiral ",count))
	return weighted/count

func run():
	var path := OS.get_environment("CAPTURE_DIR")
	if path: DirAccess.make_dir_recursive_absolute(path)
	var game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,0,0]
	s.projects[0] = 2
	s.brass = 1000
	s.drive = true
	game.island.populate(s)
	game.act("home")
	game._process(5)
	game.automatic = false
	game.hud.hide()
	assert(s.invest(1,2,2))
	game.island.sync_sections(s)
	game._process(60)
	assert(s.overloaded() and s.speed==0)
	# Start away from the collar so the stripe stays exposed throughout.
	s.output_angle = 1.2
	var line = game.island.districts.lines[1]
	var axle: Node3D = line.shafts[1]
	var frame := axle.get_parent_node_3d()
	var axis := frame.global_basis.x
	game.yaw = atan2(axis.x,axis.z)
	game.pitch = 0.65
	game.zoom = 1.50
	game.focus = frame.to_global(Vector3.BACK*1.02)
	var peak := 0.0
	var last := 0.0
	var peak_step := 0.0
	var free := 0.0
	for i in 24:
		if i==4: s.shift(false)
		if i==12:
			assert(s.uncouple(1))
			free = line.wheels[1][0].rotation.y
		if i==18: assert(s.fit(1,1))
		var before: float = s.output_angle
		game._process(0.12)
		game.update_camera()
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if path and i in [3,11,17,23]: image.save_png(path.path_join("shaft-%02d.png"%i))
		# Project from the fixed bearing and the commanded stroke, so
		# a missing slide cannot pass by moving the sample with the mesh.
		var slide: float = 0.0 if i<12 else line.GAP
		var stop: float = frame.global_position.distance_to(line.bearings[1])-line.FACE
		var a: Vector2 = game.screen_point(frame.to_global(Vector3.BACK*(0.59-slide)))
		var b: Vector2 = game.screen_point(frame.to_global(Vector3.BACK*(stop-0.116-slide)))
		var measured: float = crossing(image,a,b)*TAU+game.pitch-PI/2
		peak = maxf(peak,absf(angle_difference(measured,s.output_angle)))
		if i:
			var change := angle_difference(last,measured)
			peak_step = maxf(peak_step,absf(change-(s.output_angle-before)))
			if i<4: assert(absf(change)<0.002)
		if i>=12: assert(line.wheels[1][0].rotation.y==free)
		last = measured
	print("Spiral error in degrees ",rad_to_deg(peak)," step ",rad_to_deg(peak_step))
	assert(rad_to_deg(peak)<2 and rad_to_deg(peak_step)<2)
	print("PASS: rendered shaft through stall, restart, release and reduction")
	game.free()
	quit()
