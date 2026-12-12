extends SceneTree

# Run in a fresh XDG_DATA_HOME on a graphical display.
func _initialize():
	call_deferred("measure")

func measure():
	if FileAccess.file_exists("user://kingdom.cfg") or DisplayServer.get_name() == "headless":
		printerr("Use an isolated save directory and a graphical display.")
		quit(1)
		return
	var game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	for stage in ["start", "complete"]:
		if stage == "complete":
			game.state.levels = [5,5,5,1]
			game.state.brass = 5849
			game.state.rewinds = 3
			game.island.populate(game.state)
			game._process(2.0)
		var samples := []
		for i in 28:
			var start := Time.get_ticks_usec()
			game._process(1.0/60)
			await RenderingServer.frame_post_draw
			if i >= 8:
				samples.append((Time.get_ticks_usec()-start)/1000.0)
		samples.sort()
		print(stage, "  median ms ", samples[10], "  draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "  primitives ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		if OS.has_environment("CAPTURE_DIR"):
			root.get_texture().get_image().save_png(OS.get_environment("CAPTURE_DIR").path_join(stage+".png"))
	quit()
