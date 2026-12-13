extends RefCounted
## Record a 12-second interaction in real time from the actual campaign.
## Simulate at the capture cadence even when rendering takes longer.
var game
var pointer := Vector2.ZERO
var down := false
var cursor := Control.new()

func paint():
	cursor.draw_circle(pointer,12,Color("092338cd"),true,-1,true)
	cursor.draw_circle(pointer,10,Color.WHITE,false,2,true)
	cursor.draw_circle(pointer,6,Color("ffcf78") if down else Color("607989"),true,-1,true)

func crown(angle: float) -> Vector2:
	return game.screen_point(game.socket_face(3)+Vector3.BACK.rotated(Vector3.UP,-angle)*0.44)

func record(scene):
	game = scene
	var output := OS.get_environment("CAPTURE_DIR")
	assert(output and DisplayServer.get_name()!="headless")
	DirAccess.make_dir_recursive_absolute(output)
	var state = game.state
	var window: Window = game.get_window()
	print("Brass on arrival ",state.brass)
	game.hud.add_child(cursor)
	cursor.draw.connect(paint)
	var src: Vector2 = game.screen_point(game.bench_source())
	var dest: Vector2 = game.screen_point(game.mount_point(3))
	for i in 288:
		pointer = src.lerp(dest,smoothstep(42,72,i))
		if i>72: pointer = dest.lerp(crown(0),smoothstep(72,84,i))
		if i>=84: pointer = crown(4.0*smoothstep(84,132,i))
		if i>=134: pointer = pointer.lerp(Vector2(925,530),smoothstep(134,156,i))
		if i in [42,72,84,132]:
			down = i in [42,84]
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			click.position = pointer
			game._input(click)
		if down:
			var event := InputEventMouseMotion.new()
			event.button_mask = MOUSE_BUTTON_MASK_LEFT
			event.position = pointer
			game._input(event)
		if i==133: assert(is_equal_approx(state.seated[3],state.seat_limit(3)))
		game._process(1.0/24)
		game.hud.mouse = pointer
		cursor.queue_redraw()
		await RenderingServer.frame_post_draw
		var frame := window.get_texture().get_image()
		assert(frame.save_jpg(output.path_join("%03d.jpg"%i),0.98)==OK)
	assert(state.jobs.has(3) and state.progress(3)>state.SEAT_LIMIT)
	print("PASS: captured hand fitting and powered takeover")
