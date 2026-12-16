extends RefCounted

# Count authored ArrayMesh vertices once per visible instance, outside
# the timed loop. This measures geometry before camera culling and does
# not depend on the number of shadow passes or the GPU vertex cache.
static func geometry_counts(city: Node3D) -> Dictionary:
	var total := 0
	var attributes := 0
	for part in city.find_children("*","GeometryInstance3D",true,false):
		if not part.is_visible_in_tree(): continue
		var mesh: Mesh
		var count := 1
		if part is MeshInstance3D:
			mesh = part.mesh
		elif part is MultiMeshInstance3D and part.multimesh:
			mesh = part.multimesh.mesh
			count = part.multimesh.visible_instance_count
			if count<0: count = part.multimesh.instance_count
		if mesh is ArrayMesh:
			for surface in mesh.get_surface_count():
				var size: int = mesh.surface_get_array_len(surface)
				var format: int = mesh.surface_get_format(surface)
				total += count*size
				# Separate stream for color, texture coordinates and custom
				# channels. Excludes positions, normals, tangents and indices.
				attributes += count*size*RenderingServer.mesh_surface_get_format_attribute_stride(format,size)
	return {"casting_vertices":total,"attribute_bytes":attributes}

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
		"intervals_us": {},
	}
	var stages := ["start", "construction", "complete"]
	var profiling := "--profile-render" in OS.get_cmdline_user_args()
	if profiling: stages.append_array(["dawn_gate", "northreach"])
	for stage in stages:
		prepare_stage(game,stage)
		# Collect raw boundaries without sorting or writing during measurement.
		# The gap before pre_draw includes the engine loop and any present
		# wait. pre_draw to post_draw is wall time, not GPU execution time.
		var trace := []
		var last := Time.get_ticks_usec()
		for i in frames+warmup:
			var begin := Time.get_ticks_usec()
			game._process(1.0/60)
			var updated := Time.get_ticks_usec()
			await RenderingServer.frame_pre_draw
			var drawing := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			if i>=warmup:
				trace.append({
					"total":now-last,
					"update":updated-begin,
					"outside":begin-last+drawing-updated,
					"draw":now-drawing,
				})
			last = now
		report.intervals_us[stage] = trace
		var samples := PackedFloat64Array()
		for row in trace: samples.append(row.total/1000.0)
		samples.sort()
		var metrics := {
			"median_ms": (samples[(frames-1)/2]+samples[frames/2])/2,
			"p95_ms": samples[ceili(frames*0.95)-1],
			"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			"primitives": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		}
		metrics.merge(geometry_counts(game.island))
		for layer in [game.streets,game.north]:
			var additions := geometry_counts(layer)
			for key in additions: metrics[key] += additions[key]
		report.stages[stage] = metrics
		print(stage," ",JSON.stringify(metrics))
		if output:
			var image := tree.root.get_texture().get_image()
			if image.save_png(output.path_join(stage+".png")) != OK:
				tree.quit(1)
				return
		if profiling and stage=="complete":
			report.profile = await profile(game,mini(30,frames),mini(10,warmup))
	if output:
		var file := FileAccess.open(output.path_join("render.json"),FileAccess.WRITE)
		if not file:
			tree.quit(1)
			return
		file.store_string(JSON.stringify(report,"  "))
		file.close()
	print("PASS: render")
	tree.quit()

# Render the same completed pose in both directions through the list.
# The two baseline readings show how much the runner drifted.
static func profile(game, frames: int, warmup: int) -> Dictionary:
	var window: Window = game.get_tree().root
	var original := window.msaa_3d
	var modes := ["full","separate_bridges","grouped_repeats","all_dials","fine_trim","no_roof_wheels","no_grain","no_sky","msaa_2x","no_msaa","hud_only"]
	var reference_image: Image
	var runs := []
	# Alternate which renderer goes first in each adjacent comparison.
	# No screenshot readback between paired windows.
	var pairs := []
	for sweep in 3:
		if sweep==2:
			modes = []
			for i in 3: modes.append_array(["full","grouped_repeats","grouped_repeats","full"])
		for mode in modes:
			match mode:
				"no_msaa": window.msaa_3d = Viewport.MSAA_DISABLED
				"msaa_2x": window.msaa_3d = Viewport.MSAA_2X
				_: window.msaa_3d = original
			# Keep shadow behavior unchanged. The extra pass draws the hidden
			# clock wheels too, with the same camera, time and antialiasing.
			for clock in game.island.clocks:
				clock.visibility(game.camera.basis.z,game.sun.shadow_enabled or mode=="all_dials")
			game.backdrop.visible = mode!="no_sky"
			window.disable_3d = mode=="hud_only"
			RenderingServer.global_shader_parameter_set("surface_detail",mode!="no_grain")
			var city = game.island
			city.districts.overview_mode(mode!="separate_bridges",mode=="grouped_repeats")
			city.wheel_detail(game.wheel_density(),mode=="fine_trim")
			var samples := PackedFloat64Array()
			var updates := PackedFloat64Array()
			var last := Time.get_ticks_usec()
			for i in warmup+frames:
				var start := Time.get_ticks_usec()
				game._process(0.0)
				if i>=warmup: updates.append((Time.get_ticks_usec()-start)/1000.0)
				if mode=="no_roof_wheels":
					for wheel in city.mill_wheels: wheel.hide()
					for pair in city.works_pairs:
						for wheel in pair: wheel.hide()
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				if i>=warmup: samples.append((now-last)/1000.0)
				last = now
			samples.sort()
			var row := {
				"mode":mode,
				"median_ms":(samples[(frames-1)/2]+samples[frames/2])/2,
				"p95_ms":samples[ceili(0.95*frames)-1],
				"draw_calls":int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				"primitives":int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			}
			if sweep==2:
				updates.sort()
				row.update_ms = (updates[(frames-1)/2]+updates[frames/2])/2
				pairs.append(row)
				continue
			# Read back after the timed block. Some drivers round a 2x
			# request up to 4x, yielding the same pixels at both settings.
			if mode in ["full","separate_bridges","grouped_repeats","all_dials","fine_trim","msaa_2x","no_msaa"]:
				var image := window.get_texture().get_image()
				image.convert(Image.FORMAT_RGBA8)
				if not reference_image: reference_image = image
				row.matches_reference = image.get_data()==reference_image.get_data()
				if mode=="fine_trim":
					row.merge(pixel_difference(image,reference_image))
			runs.append(row)
			print("profile ",JSON.stringify(row))
		modes.reverse()
	return {"frames":frames,"warmup":warmup,"runs":runs,"pairs":pairs}

static func pixel_difference(image: Image, reference: Image) -> Dictionary:
	assert(image.get_size()==reference.get_size())
	image.convert(Image.FORMAT_RGBA8)
	reference.convert(Image.FORMAT_RGBA8)
	var pixels := image.get_data()
	var original := reference.get_data()
	var changed := 0
	var strong := 0
	if pixels!=original:
		for i in range(0,pixels.size(),4):
			var peak := 0
			for c in 3: peak = maxi(peak,absi(pixels[i+c]-original[i+c]))
			if peak: changed += 1
			if peak>32: strong += 1
	return {"changed":changed,"strong":strong,"pixel_count":pixels.size()/4}

# Stages are visited in order on the same running game.
static func prepare_stage(game, stage: String):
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

	if stage in ["dawn_gate", "northreach"]:
		if stage=="northreach": game.state.north.fill(3)
		game.north.enter(game)
		game.flight.custom_step(2)
		game.update_camera()
		game._process(4.5)

# A separate startup trial, without the steady-state warmup in measure().
# Read pixels only at the two boundaries. frame_post_draw by itself does
# not guarantee the GPU has finished drawing into the viewport.
static func asset_flight(game):
	var tree: SceneTree = game.get_tree()
	if DisplayServer.get_name()=="headless":
		printerr("The casting flight requires a graphical display.")
		tree.quit(1)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	game.automatic = false
	game.state.muted = true
	var lens: float = game.zoom
	var center: Vector3 = game.focus
	var trace := []
	var first: Image
	var first_us := 0
	var last := 0
	for frame in 49:
		var start := Time.get_ticks_usec()
		var t := smoothstep(0,48,frame)
		game.zoom = lerpf(lens,14.0,t)
		game.yaw = t*0.7
		game.focus = center.lerp(Vector3(0,0.2,0),t)
		game.update_camera()
		game._process(1.0/60)
		# Benchmark mode disables streaming in _process. Match the normal
		# opening's one preparation step per frame below SKYLINE_START.
		if not game.north.dormant: game.north.prepare_step(game.island)
		var updated := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if frame==0:
			first = tree.root.get_texture().get_image()
			first_us = Time.get_ticks_usec()
			last = first_us
		else:
			trace.append([now-last,updated-start])
			last = now
	var final := tree.root.get_texture().get_image()
	var end := Time.get_ticks_usec()
	var folder := OS.get_environment("FLIGHT_CAPTURE")
	if folder:
		if first.save_png(folder.path_join("first.png"))!=OK or final.save_png(folder.path_join("orbit.png"))!=OK:
			tree.quit(1)
			return
	print("FLIGHT ",JSON.stringify({
		"first_us":first_us,"orbit_us":end-first_us,"drain_us":end-last,"frames":trace,
		"renderer":RenderingServer.get_video_adapter_name(),"resolution":str(first.get_size()),
		"vsync":DisplayServer.window_get_vsync_mode(),"sites":game.north.sites.size(),
		"assets":game.island.Library.hits,"generated":game.island.Library.misses,
		"primitives":int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"draws":int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	}))
	tree.quit()
