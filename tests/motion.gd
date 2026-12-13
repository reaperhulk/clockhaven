extends SceneTree
## Measure a visible cyan enamel index against the expected shaft position.
## The mark sits on the face of the Sunwheel foundation's 32-tooth driver.
## The inverse of the projected X/Z basis accounts for tilt, zoom and yaw.
static func marker_error(game, frame: Image) -> float:
	var face: Vector3 = game.Districts.location(1)+Vector3.UP*(0.24+0.704*0.21*1.13)
	var center: Vector2 = game.screen_point(face)
	var projection := Transform2D(game.screen_point(face+Vector3.RIGHT)-center,
		game.screen_point(face+Vector3.BACK)-center,center)
	var inverse := projection.affine_inverse()
	var moment := Vector2.ZERO
	var radius := ceili(0.62*maxf(projection.x.length(),projection.y.length()))
	var crop := Rect2i(Vector2i(center)-Vector2i.ONE*radius,Vector2i.ONE*radius*2)
	for y in range(crop.position.y,crop.end.y):
		for x in range(crop.position.x,crop.end.x):
			var point := inverse*Vector2(x+0.5,y+0.5)
			if point.length_squared()<0.4**2 or point.length_squared()>0.61**2: continue
			var pixel := frame.get_pixel(x,y)
			var weight := maxf(0.0,minf(pixel.g,pixel.b)-pixel.r-0.14)
			moment += point*weight
	if moment.is_zero_approx(): return INF
	return absf(rad_to_deg(wrapf(atan2(moment.x,moment.y)+game.state.shafts[0],-PI,PI)))

func _initialize():
	call_deferred("run")

func run():
	var path := OS.get_environment("CAPTURE_DIR")
	var replay := "--replay" in OS.get_cmdline_user_args()
	if not path or (not replay and DisplayServer.get_name()=="headless"):
		printerr("Set CAPTURE_DIR and use a display to record, or pass -- --replay with a recording.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(path)
	var game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.levels = [3,2,0,0]
	s.muted = true
	s.brass = 420
	game.island.populate(s)
	game._process(3)
	game.fly_to(1)
	game.flight.custom_step(6)
	game._process(0.1)
	game.build_project(0,1)
	var errors := []
	for j in 180:
		if j==45: game.build_project(0,2)
		if j==90: game.uncouple()
		if j==123: game.build_project(0,1)
		game._process(1.0/30)
		var filename := path.path_join("%03d.jpg" % j)
		if not replay:
			await RenderingServer.frame_post_draw
			var err := root.get_texture().get_image().save_jpg(filename,0.96)
			if err != OK:
				quit(1)
				return
		var frame := Image.load_from_file(filename)
		if not frame or frame.get_size()!=Vector2i(1280,800):
			printerr("Expected a 1280 × 800 capture at ",filename)
			quit(1)
			return
		errors.append(marker_error(game,frame))
	var worst := errors.find(errors.max())
	errors.sort()
	print("Marker error (degrees) | median ",errors[90]," | p95 ",errors[170]," | max ",errors.back()," at frame ",worst)
	if errors.back()>4:
		quit(1)
		return
	print("PASS: 180 rendered positions through a shift, disconnection and restart")
	quit()
