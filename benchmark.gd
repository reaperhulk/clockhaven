extends RefCounted

# Same workload in editor tests and the native release executable.
static func measure(game, warmup := 30, frames := 120):
	var tree: SceneTree = game.get_tree()
	if DisplayServer.get_name() == "headless":
		printerr("Rendering requires a graphical display.")
		tree.quit(1)
		return
	game.set_process(false)
	game.benchmarking = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var output := OS.get_environment("CAPTURE_DIR")
	var report := {
		"renderer": RenderingServer.get_video_adapter_name(),
		"api": RenderingServer.get_video_adapter_api_version(),
		"resolution": str(tree.root.size),
		"vsync_mode": DisplayServer.window_get_vsync_mode(),
		"frames": frames,
		"warmup": warmup,
		"stages": {},
	}
	for stage in ["start", "construction", "complete"]:
		if stage == "construction":
			game.state.levels = [5,5,5,1]
			game.state.projects = [3,3,2,3,0]
			game.state.couplings = [1,2,1,2,0]
			game.state.brass = 45000
			game.state.invest(3,2)
			game.state.invest(4,3)
			game.island.populate(game.state)
			game._process(12.0)
		if stage == "complete":
			game._process(50.0)
			game.state.levels = [5,5,5,1]
			game.state.projects = [3,3,4,4,4]
			game.state.couplings = [1,2,1,2,1]
			game.state.brass = 5849
			game.state.rewinds = 3
			game.island.populate(game.state)
			game._process(2.0)
		var samples := []
		var last := Time.get_ticks_usec()
		for i in frames+warmup:
			game._process(1.0/60)
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			if i >= warmup:
				samples.append((now-last)/1000.0)
			last = now
		samples.sort()
		var metrics := {
			"median_ms": (samples[frames/2-1]+samples[frames/2])/2,
			"p95_ms": samples[ceili(frames*0.95)-1],
			"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			"primitives": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		}
		report.stages[stage] = metrics
		print(stage," ",JSON.stringify(metrics))
		if output:
			var image := tree.root.get_texture().get_image()
			if image.save_png(output.path_join(stage+".png")) != OK:
				tree.quit(1)
				return
	if output:
		var file := FileAccess.open(output.path_join("render.json"),FileAccess.WRITE)
		if not file:
			tree.quit(1)
			return
		file.store_string(JSON.stringify(report,"  "))
		file.close()
	print("PASS: render")
	tree.quit()
