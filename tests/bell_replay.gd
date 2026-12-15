extends RefCounted
## Record the Great Bell from purchase through its first toll from the actual campaign.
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
	var pickup := -1
	var grip := Vector2.ZERO
	var finished := -1
	for i in 1600:
		pointer = src.lerp(dest,smoothstep(42,72,i))
		if i>72: pointer = dest.lerp(crown(0),smoothstep(72,84,i))
		if i>=84: pointer = crown(4.0*smoothstep(84,132,i))
		if i>=134: pointer = pointer.lerp(Vector2(925,530),smoothstep(134,156,i))
		if pickup<0 and state.raising_bell(): pickup = i+24
		if pickup>=0:
			if i<=pickup:
				grip = game.screen_point(game.island.yoke.global_position)
				pointer = pointer.lerp(grip,smoothstep(pickup-24,pickup,i))
			elif i<=pickup+24:
				pointer = grip.lerp(game.haul_point(1)+Vector2.UP,smoothstep(pickup,pickup+24,i))
			else:
				pointer = pointer.lerp(Vector2(925,530),smoothstep(pickup+24,pickup+44,i))
		if i in [42,72,84,132] or (pickup>=0 and i in [pickup,pickup+24]):
			down = i in [42,84,pickup]
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			click.position = pointer
			game._input(click)
			if i==pickup: assert(game.hauling)
			if pickup>=0 and i==pickup+24: assert(state.progress(3)>=state.FRAME_END)
		if down:
			var event := InputEventMouseMotion.new()
			event.button_mask = MOUSE_BUTTON_MASK_LEFT
			event.position = pointer
			game._input(event)
		if i==133: assert(is_equal_approx(state.seated[3],state.seat_limit(3)))
		if i==288: assert(state.jobs.has(3) and state.progress(3)>state.SEAT_LIMIT)
		game._process(1.0/24)
		if state.levels[3] and finished<0: finished = i
		game.hud.mouse = pointer
		cursor.queue_redraw()
		await RenderingServer.frame_post_draw
		var frame := window.get_texture().get_image()
		assert(frame.save_jpg(output.path_join("%03d.jpg"%i),0.98)==OK)
		if finished>=0 and i-finished>=96: break
	assert(finished>=0 and pickup>=0)
	print("PASS: captured hand fitting, frame lift at ",pickup," and Bell completion at ",finished)
