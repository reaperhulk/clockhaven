extends "res://tests/zoom.gd"
## Use the game loop for the Skyport completion, including its cam origin.
## Hold the camera over the crossing to inspect the sleeping platform.
func run():
	var output := OS.get_environment("CAPTURE_DIR")
	if output: assert(DirAccess.make_dir_recursive_absolute(output)==OK)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,0,0]
	s.projects[0] = 3
	s.brass = 10000
	assert(s.buy(2))
	game.island.populate(s)
	game.hud.hide()
	game.automatic = false
	var docks = game.island.districts
	for i in 600:
		if s.progress(2)>0.99: break
		game._process(0.1)
	assert(s.jobs.has(2) and s.progress(2)>0.99)
	var previous := 0.0
	var opening := false
	var rising := 0
	var seated := 0
	for i in 300:
		game._process(1.0/30)
		game.stop_flight()
		game.automatic = false
		game.zoom = 20
		game.focus = s.PLOTS[2].lerp(docks.location(2),0.42)+Vector3.UP
		game.pitch = 0.81
		game.yaw = 0.22
		game.update_camera()
		if i==0: game._process(0)
		if output:
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(output.path_join("%03d.jpg"%i),0.98)==OK)
		var turn: float = game.streets.progress[2]
		assert(turn>=previous and turn-previous<0.01)
		previous = turn
		var frozen = game.north.dormant
		if docks.deploying.has(2):
			opening = true
			assert(frozen.groups.dock2.visible)
			if frozen.fades.has("dock2"):
				var alpha: float = frozen.fades.dock2.get_shader_parameter("opacity")
				assert(absf(alpha+docks.docks[2].scale.x-1.0)<0.0011)
				rising += 1
		elif opening:
			assert(not frozen.groups.dock2.visible and not frozen.fades.has("dock2"))
			assert(is_equal_approx(turn,1.0/3))
			seated += 1
			if seated==15: break
	assert(rising>10 and seated==15)
	print("PASS: Starwatch platform | ",rising," frames of powered handoff")
	quit()
