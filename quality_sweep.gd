extends RefCounted
## Compare the same settled city through two lenses. Keep the HUD and
## simulation out of the frame. Measure before reading pixels back.
const Bench = preload("res://benchmark.gd")
const MODES := [
	# name, shadow tier, MSAA index, 3D scale
	["low",0,0,1.], ["auto",1,2,1.], ["high",2,2,1.],
	["auto_2x",1,1,1.], ["auto_off",1,0,1.],
	["scale_150",1,0,1.5], ["scale_200",1,0,2.],
]

static func run(game):
	var tree: SceneTree = game.get_tree()
	var root := tree.root
	var folder := OS.get_environment("CAPTURE_DIR")
	if folder.is_empty() or DisplayServer.get_name()=="headless":
		printerr("Set CAPTURE_DIR and use a graphical display")
		tree.quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		printerr("Cannot create ",folder)
		tree.quit(1)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	game.display.window = root
	Bench.prepare_stage(game,"construction")
	Bench.prepare_stage(game,"complete")
	game.automatic = false
	game.hud.hide()
	var report := {"version":Engine.get_version_info().string,"gpu":RenderingServer.get_video_adapter_name(),
		"renderer":RenderingServer.get_current_rendering_method(),"size":str(root.size),
		"vsync_mode":DisplayServer.window_get_vsync_mode(),"views":{}}
	for view in ["brassworks","city"]:
		game.focus = game.state.PLOTS[1]+Vector3.UP*1.6 if view=="brassworks" else Vector3.UP*1.8
		game.zoom = 5.0 if view=="brassworks" else 21.0
		game.pitch = .72
		game.yaw = -.22
		for mode in MODES:
			# Avoid a huge supersampled framebuffer on a Retina display.
			if mode[3]>1. and root.size.x*root.size.y*mode[3]*mode[3]>9000000: continue
			var key: String = view+"-"+mode[0]
			report.views[key] = await measure(game,mode)
			var image := root.get_texture().get_image()
			if image.save_png(folder.path_join(key+".png"))!=OK:
				tree.quit(1)
				return
			print(key," median ",report.views[key].median_ms," ms | calls ",report.views[key].draw_calls)
	var file := FileAccess.open(folder.path_join("quality.json"),FileAccess.WRITE)
	if not file:
		tree.quit(1)
		return
	file.store_string(JSON.stringify(report,"  "))
	file.close()
	print("PASS: quality sweep")
	tree.quit()

static func measure(game,mode: Array) -> Dictionary:
	game.display.shadow_quality(mode[1],false)
	game.display.smooth_edges(mode[2],false)
	var root: Window = game.get_window()
	root.scaling_3d_scale = mode[3]
	game.update_camera()
	for i in 5: await RenderingServer.frame_post_draw
	var samples := PackedFloat64Array()
	var last := Time.get_ticks_usec()
	for i in 15:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append((now-last)/1000.)
		last = now
	var ordered := samples.duplicate()
	ordered.sort()
	return {
		"median_ms":ordered[7], "samples_ms":samples, "scale":root.scaling_3d_scale,
		"msaa":root.msaa_3d, "shadows":game.sun.shadow_enabled, "shadow_tier":mode[1],
		"draw_calls":int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"primitives":int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
	}
