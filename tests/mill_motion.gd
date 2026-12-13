extends "res://tests/mill.gd"
var pointer := Vector2.ZERO
var down := false

func paint():
	var cursor = game.hud.get_node("Pointer")
	cursor.draw_circle(pointer,12,Color("092338cd"),true,-1,true)
	cursor.draw_circle(pointer,10,Color.WHITE,false,2,true)
	cursor.draw_circle(pointer,6,Color("ffcf78") if down else Color("607989"),true,-1,true)

func run():
	var replay := "--replay" in OS.get_cmdline_user_args()
	if not output or (not replay and DisplayServer.get_name()=="headless"):
		printerr("Set CAPTURE_DIR and use a display or replay with -- --replay.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(output)
	var powered := 0
	var peak := 0.0
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	for i in 6: game.act("wind")
	drag(game.bench_source(),game.mount_point(0))
	settle()
	for frame in 720:
		if s.levels[0]: break
		game._process(1.0/24)
	assert(s.levels[0]==1)
	game.act("home")
	game._process(0.1)
	var cursor := Control.new()
	cursor.name = "Pointer"
	game.hud.add_child(cursor)
	cursor.draw.connect(paint)
	var src: Vector2 = game.screen_point(game.bench_source())
	var dest: Vector2 = game.screen_point(game.mount_point(0))
	var lever: Vector2 = game.screen_point(Vector3(0,0.62,2.366))
	var crank: Vector3 = game.island.handle.global_position
	var finish := 0
	var start: float = s.crank
	var funded_at: float = s.output_angle+(s.cost(0)-s.brass)*TAU/s.yield_per_turn()
	for i in 430:
		pointer = src.lerp(dest,smoothstep(16,43,i))
		if i>=43: pointer = dest.lerp(grip(0),smoothstep(43,54,i))
		if i>=54: pointer = grip(1.63*smoothstep(54,85,i))
		if i>85: pointer = pointer.lerp(lever,smoothstep(85,109,i))
		if i>112:
			var p: Vector3 = crank+game.island.GRIP.rotated(Vector3.UP,-start-TAU*smoothstep(128,177,i))
			pointer = lever.lerp(game.screen_point(p),smoothstep(112,128,i))
		if i>177: pointer = pointer.lerp(Vector2(1030,615),smoothstep(177,192,i))
		if i in [16,43,54,85,109,112,128,177]:
			down = i in [16,54,109,128]
			button(pointer,down)
		if down: move(pointer)
		game._process(1.0/24)
		if i==86: assert(is_equal_approx(s.seated[0],s.seat_limit(0)))
		if i==179: assert(s.drive and s.reserve>5)
		if s.levels[0]==2: finish += 1
		var file := output.path_join("%03d.jpg"%i)
		if not replay:
			game.hud.mouse = pointer
			cursor.queue_redraw()
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(file,0.98)==OK)
		# The pointer and mint turn guide cover the mark until release.
		if i<96: continue
		var frame := Image.load_from_file(file)
		if not frame or frame.get_size()!=Vector2i(1280,800):
			printerr("Missing or wrong-sized frame ",i)
			quit(1)
			return
		var center: Vector3 = game.island.mill_wheels[0].global_position+Vector3.UP*(game.island.SOCKET_FACE-game.island.SEATED_Y)
		var angle := preload("res://tests/motion.gd").enamel_angle(game,frame,center,0.23,0.35,true)
		var expected: float = s.seat_limit(0)+maxf(s.output_angle-funded_at,0)
		var error := absf(rad_to_deg(angle_difference(angle,expected)))
		if not is_finite(error) or error>4:
			printerr("Spindle phase error ",error," degrees at frame ",i)
			quit(1)
			return
		if s.output_angle>funded_at: powered += 1
		peak = maxf(peak,error)
		if finish>=30: break
	if finish<30 or powered<30:
		printerr("Upgrade did not finish with enough powered samples")
		quit(1)
		return
	print("PASS: roof spindle peak error ",peak," degrees, ",powered," powered frames")
	quit()
