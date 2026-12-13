extends "res://tests/tower.gd"
## Capture a fixed view of the dial under load and after release.
func run():
	assert(output and DisplayServer.get_name() != "headless")
	DirAccess.make_dir_recursive_absolute(output)
	var trace := FileAccess.open(output.path_join("shaft.csv"), FileAccess.WRITE)
	var pointer := Vector2.ZERO
	var down := false
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3, 2, 3, 0]
	s.projects = [3, 3, 0, 0, 0]
	s.couplings = [1,1,0,0,0]
	game.island.populate(s)
	game.act("home")
	game._process(3)
	s.brass = s.cost(3)-460
	var src: Vector2 = game.screen_point(game.bench_source())
	var dest: Vector2 = game.screen_point(game.mount_point(3))
	var home: Vector3 = game.focus
	var start_zoom: float = game.zoom
	var start_pitch: float = game.pitch
	var finished = 0
	# Fit by hand, then move in close before recording at six samples per second.
	for i in 840:
		pointer = src.lerp(dest, smoothstep(8, 30, i))
		if i > 30: pointer = dest.lerp(point_on_crown(0), smoothstep(30, 40, i))
		if i >= 40: pointer = point_on_crown(3.9*smoothstep(40, 83, i))
		if i > 85: pointer = pointer.lerp(Vector2(900, 470), smoothstep(85, 96, i))
		if i in [8, 40]:
			down = true
			button(pointer, true)
		if down: move(pointer)
		if i in [30, 85]:
			button(pointer, false)
			down = false
		if i > 96:
			game.automatic = false
			var t := smoothstep(96, 144, i)
			game.focus = home.lerp(s.PLOTS[3]+Vector3.UP*5.5, t)
			game.zoom = lerpf(start_zoom, 9.8, t)
			game.pitch = lerpf(start_pitch, 0.43, t)
			game.yaw = 0.35*t
			game.update_camera()
		game._process((1.0 if i < 120 else 4.0)/24)
		if i >= 144:
			var face = game.island.clocks[0].dial
			var pt: Vector2 = game.screen_point(face.to_global(Vector3.UP*0.406))
			var x: Vector2 = game.screen_point(face.to_global(Vector3.UP*0.406+Vector3.RIGHT))-pt
			var z: Vector2 = game.screen_point(face.to_global(Vector3.UP*0.406+Vector3.BACK))-pt
			if game.flight and game.flight.is_running():
				game.stop_flight()
				game.hud.hide()
			game.hud.queue_redraw()
			await RenderingServer.frame_post_draw
			var crop := Rect2i(Vector2i(pt.round())-Vector2i(80, 80), Vector2i(160, 160))
			var center := pt-Vector2(crop.position)
			var dial := root.get_texture().get_image().get_region(crop)
			assert(dial.save_png(output.path_join("%03d.png"%i))==OK)
			trace.store_csv_line(PackedStringArray([i, center.x, center.y, x.x, x.y, z.x, z.y, s.shafts[1], int(s.levels[3])]))
		if s.levels[3]:
			finished += 1
			if finished > 20: break
	trace.close()
	assert(finished==21)
	print("PASS: captured Bell load and release")
	quit()
