extends "res://tests/mill_motion.gd"
## Measure the lit middle porthole independently of the ship transform.
func run():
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
	s.levels = [3,2,1,0]
	s.projects[0] = 3
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.automatic = false
	game.pitch = 0.70
	game.zoom = 7.5
	game.focus = Vector3(3.03,4.06,-3.54)
	game.yaw = -0.42
	game.update_camera()
	s.brass = 425
	var cursor := Control.new()
	cursor.name = "Pointer"
	game.hud.add_child(cursor)
	cursor.draw.connect(paint)
	var funded_at: float = s.output_angle+(s.cost(2)-s.brass)*TAU/s.yield_per_turn()
	var peak := 0.0
	var origin := 0.0
	for i in 396:
		var angle := 1.13*smoothstep(9,30,i)+1.5*smoothstep(40,65,i)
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
		# A 16 radian lift includes a 16% manual stroke. The building
		# rises another 0.16 units once the motor takes up the load.
		var work := minf(1.0,minf(angle/16.0,0.16)+maxf(0,s.output_angle-funded_at)/16.0)
		var pixels := (0.40*work+0.16*smoothstep(0.16,1.0,work))*cos(0.70)*800/7.5
		var error := absf(origin-y-pixels)
		if not is_finite(error) or error>0.8:
			printerr("Skyport lift error ",error," pixels at frame ",i)
			quit(1)
			return
		peak = maxf(peak,error)
	if s.levels[2]!=2:
		printerr("Skyport lift did not finish")
		quit(1)
		return
	print("PASS: 396 Skyport frames, peak lift error ",peak," pixels")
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
