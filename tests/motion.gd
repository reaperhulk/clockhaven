extends SceneTree
## Measure a visible cyan enamel index against the expected shaft position.
## The mark sits on the face of the Sunwheel foundation's 32-tooth driver.
## The inverse of the projected X/Z basis accounts for tilt, zoom and yaw.
static func marker_angle(game, frame: Image) -> float:
	var face: Vector3 = game.Districts.location(1)+Vector3.UP*(0.24+0.704*0.21*1.13)
	return enamel_angle(game,frame,face,0.4,0.61)

static func enamel_angle(game, frame: Image, face: Vector3, inner: float, outer: float, bright := false, stacked := false) -> float:
	var center: Vector2 = game.screen_point(face)
	var projection := Transform2D(game.screen_point(face+Vector3.RIGHT)-center,
		game.screen_point(face+Vector3.BACK)-center,center)
	var inverse := projection.affine_inverse()
	var moment := Vector2.ZERO
	var marks := PackedVector2Array()
	var radius := ceili((outer+0.01)*maxf(projection.x.length(),projection.y.length()))
	var crop := Rect2i(Vector2i(center)-Vector2i.ONE*radius,Vector2i.ONE*radius*2)
	for y in range(crop.position.y,crop.end.y):
		for x in range(crop.position.x,crop.end.x):
			var point := inverse*Vector2(x+0.5,y+0.5)
			if point.length_squared()<inner*inner or point.length_squared()>outer*outer: continue
			var pixel := frame.get_pixel(x,y)
			# Reject blued steel seen between spokes. The enamel is cyan,
			# with roughly equal green and blue even in shadow.
			var blue := maxf(pixel.b-pixel.g,0.0)
			var weight := maxf(0.0,minf(pixel.g,pixel.b)-pixel.r-0.14-2*blue)
			# At overview scale the index is only a few pixels across.
			# JPEG subsampling washes out chroma where copper borders it.
			if bright: weight = maxf(0.0,minf(pixel.g-0.68,minf(pixel.g,pixel.b)-pixel.r-0.025)-blue)
			if not stacked: moment += point*weight
			elif weight>0: marks.append(point*weight)
	# Older enamel marks can show through the upper spokes. Find the
	# strongest angular cluster without consulting the predicted phase.
	if stacked:
		var strongest := 0.0
		for pivot in marks:
			var total := Vector2.ZERO
			for mark in marks:
				if absf(pivot.angle_to(mark))<0.14: total += mark
			if total.length_squared()>strongest:
				strongest = total.length_squared()
				moment = total
	if moment.is_zero_approx(): return INF
	return -atan2(moment.x,moment.y)

static func marker_error(game, frame: Image) -> float:
	var theta := marker_angle(game,frame)
	if not is_finite(theta): return INF
	return absf(rad_to_deg(wrapf(theta-game.state.shafts[0],-PI,PI)))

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
	var marks := []
	var turns := 0.0
	var meter := []
	var peak_error := 0.0
	var stopped := 0.0
	for j in 180:
		if j==45: game.build_project(0,2)
		if j==90: game.uncouple()
		if j==123: game.build_project(0,1)
		var initial: float = s.lift_rpm(4)
		game._process(1.0/30)
		# Integrate the HUD speed independently of the shaft angle.
		turns += (initial+s.lift_rpm(4))*0.5/(60*30)
		meter.append(turns)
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
		var angle := marker_angle(game,frame)
		if not is_finite(angle):
			printerr("Lost enamel index at frame ",j)
			quit(1)
			return
		marks.append(angle)
		errors.append(absf(rad_to_deg(wrapf(angle-s.shafts[0],-PI,PI))))
		# A 0.2 s window suppresses subpixel jitter. Keep the sign so a
		# backwards turn cannot look like a valid increase in speed.
		if j>=6:
			var rpm := wrapf(angle-marks[j-6],-PI,PI)*300/TAU
			var expected: float = (turns-meter[j-6])*300
			peak_error = maxf(peak_error,absf(rpm-expected))
			if j>=96 and j<123: stopped = maxf(stopped,absf(rpm))
	print("Peak visible speed error ",peak_error," rpm | disconnected drift ",stopped," rpm")
	var worst := errors.find(errors.max())
	errors.sort()
	print("Marker error (degrees) | median ",errors[90]," | p95 ",errors[170]," | max ",errors.back()," at frame ",worst)
	if errors.back()>4 or peak_error>2.0 or stopped>0.5:
		quit(1)
		return
	print("PASS: 180 rendered positions through a shift, disconnection and restart")
	quit()
