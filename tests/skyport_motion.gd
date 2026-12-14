extends "res://tests/mill_motion.gd"
## Measure the lit middle porthole independently of the ship transform.
func run():
	var reverse := "--nut" in OS.get_cmdline_user_args()
	var replay := "--replay" in OS.get_cmdline_user_args()
	if not output or (not replay and DisplayServer.get_name()=="headless"):
		printerr("Set CAPTURE_DIR and use a display or replay with -- --replay.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	site = 2
	s.levels = [3,2,2 if reverse else 1,0]
	s.projects[0] = 3
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.automatic = false
	game.pitch = 0.70
	game.zoom = 7.5
	game.focus = Vector3(3.03,4.62 if reverse else 4.06,-3.54)
	game.yaw = -0.42
	game.update_camera()
	s.brass = s.cost(2)-4.2*s.rate() if reverse else 425
	var cursor := Control.new()
	cursor.name = "Pointer"
	game.hud.add_child(cursor)
	cursor.draw.connect(paint)
	var funded_at: float = s.output_angle+(s.cost(2)-s.brass)*TAU/s.yield_per_turn()
	var peak := 0.0
	var origin := 0.0
	var phase_peak := Vector2.ZERO
	var errors: Array[Vector2] = []
	var speed_peak := 0.0
	var accel_peak := 0.0
	var rest: float = game.island.jack_nut.global_rotation.y
	var frames := 144 if reverse else 396
	var wall_start := 0.32 if reverse else 0.16
	var center := Vector2.ZERO
	var start := 0.0
	var radius := 0.0
	for i in frames:
		var angle := 1.13*smoothstep(9,30,i)+1.5*smoothstep(40,65,i)
		if reverse:
			# Capture the starting handle once. The motor takes over
			# shortly after the second 16% stroke has been seated.
			angle = 2.56*smoothstep(8,41,i)
			pointer = grip(angle)
			if i==43:
				assert(s.follower_ready())
				center = game.band_center()
				start = game.follower_stop_angle()+2.56/1.5
				radius = game.band_radius()
			if i>=43:
				var turn := 2.56/1.5*smoothstep(60,90,i)
				var handle := center+Vector2.from_angle(start-turn)*Vector2(1,game.view_sine)*radius
				pointer = pointer.lerp(handle,smoothstep(43,59,i))
				angle += turn*1.5
			if i>92: pointer = pointer.lerp(Vector2(1110,609),smoothstep(92,110,i))
			if i in [8,42,60,91]:
				down = i in [8,60]
				button(pointer,down)
		else:
			pointer = grip(angle)
			if i>65: pointer = pointer.lerp(Vector2(990,590),smoothstep(65,81,i))
			if i in [9,30,40,65]:
				down = i in [9,40]
				button(pointer,down)
		if down: move(pointer)
		game._process(1.0/24)
		var file := output.path_join("%03d.jpg"%i)
		if not replay:
			game.hud.mouse = pointer
			game.hud.queue_redraw()
			cursor.queue_redraw()
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(file,0.98)==OK)
		var frame := Image.load_from_file(file)
		if not frame or frame.get_size()!=Vector2i(1280,800):
			printerr("Missing or wrong-sized frame ",i)
			quit(1)
			return
		var y := window_center(frame)
		if i==0: origin = y
		# A 16 radian lift starts with one or two hand strokes. The building
		# rises another 0.16 units once the motor takes up the load.
		var work := minf(1.0,minf(angle/16.0,wall_start)+maxf(0,s.output_angle-funded_at)/16.0)
		var pixels := (0.40*work+0.16*smoothstep(wall_start,1.0,work))*cos(0.70)*800/7.5
		var error := absf(origin-y-pixels)
		if not is_finite(error) or error>0.8:
			printerr("Skyport lift error ",error," pixels at frame ",i)
			quit(1)
			return
		peak = maxf(peak,error)
		var driver := tooth_error(frame,game.island.jack_driver,16,(work+int(reverse))*16)
		var nut := tooth_error(frame,game.island.jack_nut,24,-rest-work*16*2/3)
		if not is_finite(driver+nut) or absf(driver)>1.5 or absf(nut)>1.5:
			printerr("Skyport tooth phase error at frame ",i," driver ",driver," nut ",nut)
			quit(1)
			return
		var residual := Vector2(driver,nut)
		phase_peak = phase_peak.max(residual.abs())
		errors.append(residual)
		# Signed phase residuals stay far from a tooth wrap. At 24 Hz,
		# 12 frames span half a second and six degrees/sec is one rpm.
		if i>=12:
			var speed := (residual-errors[i-12])/3.0
			speed_peak = maxf(speed_peak,maxf(absf(speed.x),absf(speed.y)))
			if i>=24:
				var accel := (speed-(errors[i-12]-errors[i-24])/3.0)*2.0
				accel_peak = maxf(accel_peak,maxf(absf(accel.x),absf(accel.y)))
		if speed_peak>0.5 or accel_peak>1.5:
			printerr("Skyport motion error at frame ",i," rpm ",speed_peak," rpm/s ",accel_peak)
			quit(1)
			return
	if reverse:
		assert(s.jobs.has(2) and is_equal_approx(s.roof_share(2),0.32))
	elif s.levels[2]!=2:
		printerr("Skyport lift did not finish")
		quit(1)
		return
	print("Peak speed error ",speed_peak," rpm, peak acceleration error ",accel_peak," rpm/s")
	print("PASS: ",frames," Skyport frames, peak lift error ",peak," pixels, peak tooth errors in degrees ",phase_peak)
	quit()

# Fixed strip covers the entire stroke even if the animation stalls.
func window_center(frame: Image) -> float:
	var total := 0
	var count := 0
	var gap := 0
	for y in range(354,420):
		var before := count
		for x in range(599,615):
			var c := frame.get_pixel(x,y)
			if c.r8>220 and c.g8>180 and c.b8<190:
				total += y
				count += 1
		# Ignore isolated highlights on the brass gear below the gondola.
		gap = gap+1 if count==before else 0
		if gap>=2:
			if count>=65: break
			total = 0
			count = 0
	return float(total)/count if count in range(65,121) else NAN

# The car hides the nut's enamel mark for part of its revolution. The
# exposed front arc still has several teeth. Sum the face color at the
# tooth frequency so every tooth contributes in the same direction.
# This measures phase modulo one tooth. tests/skyport.gd checks the turns.
func tooth_error(frame: Image, wheel: Node3D, teeth: int, expected: float) -> float:
	var r := teeth*0.02875
	var center: Vector2 = game.screen_point(wheel.global_position+Vector3.UP*r*0.21*0.5)
	var moment := Vector2.ZERO
	var gold := teeth==24
	for i in 720:
		var a := i*TAU/720
		var phi: float = a-game.yaw
		var direction := Vector2(sin(phi),cos(phi)*sin(game.pitch))
		# Fade out the back, then the side facing the other wheel.
		var weight := clampf((cos(phi)+0.15)*3,0,1)*clampf((0.74+sin(phi)*(-1 if gold else 1))*6,0,1)
		if weight==0: continue
		var total := 0.0
		for j in range(-2,10):
			var point: Vector2 = center+direction*(r*800/game.zoom+j*0.5)
			var color := frame.get_pixelv(Vector2i(point))
			if gold:
				total += smoothstep(130,175,color.g8)*smoothstep(60,100,color.r8-color.b8)
			else:
				total += smoothstep(55,85,color.r8-color.g8)*smoothstep(60,90,color.g8)
		moment += Vector2.from_angle(a*teeth)*(weight*total)
	if moment.length()<20: return INF
	return rad_to_deg(wrapf(moment.angle()+expected*teeth,-PI,PI))/teeth
