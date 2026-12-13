extends "res://tests/bench.gd"

func run():
	if not output or DisplayServer.get_name()=="headless":
		printerr("Set CAPTURE_DIR and use a display.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game.display.setup(root)
	game.display.shadow_quality(2,false)
	var s = game.state
	s.levels = [3,2,0,0]
	s.projects[0] = 2
	s.muted = true
	s.brass = 540
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.automatic = false
	game.focus = Vector3(1.8,0.76,-0.15)
	game.pitch = 1.18
	game.yaw = -0.56
	game.zoom = 5.0
	game.hud.hide()
	game.update_camera()
	var log := FileAccess.open(output.path_join("trace.csv"),FileAccess.WRITE)
	log.store_csv_line(["frame","draw","output","speed","progress","overload"])
	for i in 84:
		if i==35: game.act("shift")
		game._process(1.0/24)
		log.store_csv_line([i,Engine.get_frames_drawn(),s.output_angle,s.speed,s.progress(4),s.overloaded()])
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		assert(image.save_jpg(output.path_join("%03d.jpg"%i),0.98)==OK)
	log.close()
	print("PASS: 84 frames recorded")
	quit()
