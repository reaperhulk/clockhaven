extends "res://tests/crank.gd"
## Grab the knob during three queued taps, reverse, then seat the spare
## before the next three taps have finished. Record or replay at 30 Hz.
func run():
	var folder := OS.get_environment("CAPTURE_DIR")
	var replay := "--replay" in OS.get_cmdline_user_args()
	assert(folder and (replay or DisplayServer.get_name()!="headless"))
	DirAccess.make_dir_recursive_absolute(folder)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game.state.muted = true
	game._process(0)
	var cursor = preload("res://tests/pointer.gd").new()
	game.hud.add_child(cursor)
	var city = game.island
	var p := grip(0.3*PI)
	var down := false
	var peak := 0.0
	var phase := 0.0
	for j in 115:
		if j==6:
			for k in 3: game.act("wind")
		if j==9:
			button(p,true)
			down = true
		if j>=9 and j<=62:
			p = grip(0.3*PI+0.5*smoothstep(12,24,j)-0.28*smoothstep(27,36,j)+1.45*smoothstep(39,62,j))
			move(p)
		if j==62:
			button(p,false)
			down = false
		if j>62 and j<78: p=p.lerp(game.screen_point(game.bench_source()),smoothstep(62,77,j))
		if j==78:
			for k in 3: game.act("wind")
			button(p,true)
			down = true
		if j>78 and j<=88:
			p = game.screen_point(game.bench_source()).lerp(game.screen_point(game.mount_point(0)),smoothstep(78,88,j))
			move(p)
		if j==88:
			button(p,false)
			down = false
		game._process(1.0/30)
		if j>=9 and j<62:
			peak = maxf(peak,p.distance_to(game.screen_point(city.handle.to_global(city.GRIP))))
		cursor.show_at(p,down)
		var file := folder.path_join("%03d.jpg"%j)
		if not replay:
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(file,0.98)==OK)
		var frame := Image.load_from_file(file)
		assert(frame and frame.get_size()==Vector2i(1280,800))
		if j<89:
			var face: Vector3 = city.handwheel.global_position+Vector3.UP*0.15*1.13
			# The carried gear crosses this annulus. Separate its smaller
			# enamel mark from the winding wheel's leading spoke.
			var seen := preload("res://tests/motion.gd").enamel_angle(game,frame,face,0.76,1.12,true,true)
			assert(is_finite(seen))
			phase = maxf(phase,absf(rad_to_deg(angle_difference(seen,-city.handwheel.rotation.y))))
		if j==88: assert(game.state.jobs.has(0) and city.taps_pending())
	assert(game.state.progress(0)>0 and peak<0.01 and phase<1.0)
	print("PASS: crank handoff | grip error ",peak," px | peak phase ",phase," degrees")
	quit()
