extends "res://tests/mill_motion.gd"
## Track the exposed follower during hand fitting, then both enamel marks.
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
	site = 1
	s.levels = [2,1,0,0]
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.automatic = false
	game.pitch = 0.82
	game.zoom = 7.5
	game.focus = Vector3(1.7,1.9,0.96)
	game.yaw = 0
	game.update_camera()
	s.brass = 81
	var cursor := Control.new()
	cursor.name = "Pointer"
	game.hud.add_child(cursor)
	cursor.draw.connect(paint)
	var src: Vector2 = game.screen_point(game.bench_source())
	var dest: Vector2 = game.screen_point(game.mount_point(1))
	var peak := 0.0
	var powered := 0
	var stop: float = s.seat_limit(1)
	var funded_at: float = s.output_angle+(s.cost(1)-s.brass)*TAU/s.yield_per_turn()
	for i in 120:
		pointer = src.lerp(dest,smoothstep(2,16,i))
		if i>16: pointer = dest.lerp(grip(0),smoothstep(16,23,i))
		if i>=23: pointer = grip(2.1*smoothstep(23,47,i))
		if i>48: pointer = pointer.lerp(Vector2(1080,620),smoothstep(48,60,i))
		if i in [2,23]:
			down = true
			button(pointer,true)
		if down: move(pointer)
		if i in [16,48]:
			button(pointer,false)
			down = false
		game._process(1.0/24)
		var file := output.path_join("%03d.jpg"%i)
		if not replay:
			game.hud.mouse = pointer
			game.hud.queue_redraw()
			cursor.queue_redraw()
			await RenderingServer.frame_post_draw
			if game.island.roof_mate.visible: assert(game.hud.choice_cues.is_empty())
			assert(root.get_texture().get_image().save_jpg(file,0.98)==OK)
		if i>=13:
			var pair: Array = game.island.works_pairs[0].duplicate()
			if i<16:
				pair[1] = game.island.roof_mate
				assert(pair[1].is_visible_in_tree() and pair[1].scale.y==1.0)
			var image := Image.load_from_file(file)
			if not image or image.get_size()!=Vector2i(1280,800):
				printerr("Missing or wrong-sized frame ",i)
				quit(1)
				return
			if s.jobs.has(1): powered += 1
			var turn := minf(stop,2.1*smoothstep(23,47,i))+maxf(0,s.output_angle-funded_at)
			for j in 2:
				if j==0 and i<61: continue
				var r := 0.575 if j else 0.46
				var center: Vector3 = pair[j].global_position+Vector3.UP*r*0.21*1.13
				var angle := preload("res://tests/motion.gd").enamel_angle(game,image,center,r*0.52,r*0.81,true)
				var axis: float = game.island.sites[1].rotation.y+PI/2
				# Calculate the gap at rest once, then integrate the 4:5
				# reduction from pointer travel and shaft travel past funding.
				var rest := axis+PI+(axis*16-PI)/20
				var expected := -rest-turn*0.8 if j else turn
				var error := absf(rad_to_deg(angle_difference(angle,expected)))
				if not is_finite(error) or error>3:
					printerr("Brassworks gear ",j," phase error ",error," degrees at frame ",i)
					quit(1)
					return
				peak = maxf(peak,error)
	if powered<20:
		printerr("Too few powered samples")
		quit(1)
		return
	print("PASS: Brassworks 16:20 reduction, peak error ",peak," degrees over hand stroke and ",powered," powered frames")
	quit()
