extends SceneTree
## Record the tooth faces and the independent input angle through two shifts.

func _initialize():
	call_deferred("run")

func run():
	var path := OS.get_environment("RACE_FILM")
	assert(path and DisplayServer.get_name()!="headless")
	DirAccess.make_dir_recursive_absolute(path)
	var game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [5,5,5,1]
	s.projects = [3,3,4,4,4]
	s.couplings = [1,2,1,2,1]
	game.island.populate(s)
	game.act("home")
	game._process(5)
	game.stop_flight()
	game.automatic = false
	game.hud.hide()
	var pin: Vector3 = game.island.race_driver.global_position
	var hub: Vector3 = game.island.distribution.global_position
	var radial := (pin-hub).normalized()
	game.focus = pin-radial*0.57
	game.pitch = 1.30
	game.zoom = 3.2
	game.yaw = atan2(radial.x,radial.z)+1.05
	game.update_camera()
	# Screen coordinates of the top land and the two fixed deck axes
	# in half modules. Never sample a rotating transform for the axes.
	var map = game.island.districts
	var trace := FileAccess.open(path.path_join("race.csv"),FileAccess.WRITE)
	for center in [pin,hub]:
		var top: Vector3 = center+Vector3.UP*map.FACE/2
		var p: Vector2 = game.screen_point(top)
		var x: Vector2 = game.screen_point(top+Vector3.RIGHT*map.PITCH)-p
		var z: Vector2 = game.screen_point(top+Vector3.BACK*map.PITCH)-p
		trace.store_csv_line([p.x,p.y,x.x,x.y,z.x,z.y])
	for i in 72:
		if i==12: game.act("wind")
		if i==24 or i==50: game.act("shift")
		game._process(1.0/48)
		trace.store_csv_line([i,s.race_input(),int(s.drive)])
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(path.path_join("%03d.jpg"%i),0.96)==OK)
	trace.close()
	game.free()
	print("PASS: race motion captured")
	quit()
