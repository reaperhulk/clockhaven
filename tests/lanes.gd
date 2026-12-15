extends "res://tests/district_color.gd"
## Hold the view below the workshop deck. Scrub one half revolution
## of the output shaft and record the keel, moving rails and vessels.
func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,2,0]
	s.projects = [3,1,0,0,0]
	var city = game.island
	city.populate(s)
	game.act("home")
	game._process(4)
	game.hud.hide()
	game.automatic = false
	game.zoom = 12.4
	game.yaw = 0.18
	game.pitch = 0.28
	game.focus = Vector3(0,-1.58,0)
	game.update_camera()
	var map = city.districts
	s.output_angle = 0
	s.levels[2] = 3
	map.refresh(s,true)
	var film := OS.get_environment("SKY_FILM")
	if film: DirAccess.make_dir_recursive_absolute(film)
	for i in 97:
		s.output_angle = map.LANE_STROKE*i/96.0
		game._process(0)
		if i in [48,72]:
			assert(not game.north.visible)
			await inspect_lift(map.sky_lanes,map.lane_finish,"carrier-%d"%i)
		if film:
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			assert(frame.save_jpg(film.path_join("%03d.jpg"%i),0.98)==OK)
	assert(not map.unfolding and not map.lane_finish)
	print("PASS: sky lanes restore color without extra draws")
	quit()
