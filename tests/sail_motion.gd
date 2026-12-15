extends "res://tests/rim.gd"
func run():
	game=preload("res://main.tscn").instantiate()
	game.benchmarking=true
	root.add_child(game)
	game.set_process(false)
	var s=game.state
	s.levels=[3,2,0,0]
	var assemble := "--assemble" in OS.get_cmdline_user_args()
	s.projects=[2 if assemble else 3,0,0,0,0]
	s.couplings=[2 if "--fast" in OS.get_cmdline_user_args() else 1,0,0,0,0]
	s.muted=true
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(1)
	settle()
	game.hud.hide()
	var path := OS.get_environment("SAIL_FILM")
	assert(path and DisplayServer.get_name()!="headless")
	DirAccess.make_dir_recursive_absolute(path)
	var dock = game.island.districts.docks[1]
	# The tower is yawed within the dock. Project from the fixed hub,
	# independent of the rotating joint whose motion we are measuring.
	var bearing: Node3D = dock.find_child("Sails",true,false).get_parent()
	if assemble:
		await deployment(s,dock,path)
		return
	var trace := FileAccess.open(path.path_join("sails.csv"),FileAccess.WRITE)
	var pivot := bearing.to_global(Vector3.UP*0.115)
	game.automatic=false
	game.focus=pivot
	game.zoom=5.5
	game.yaw=0.0
	game.pitch=0.35
	game.update_camera()
	for i in 78:
		if i==18: game.act("wind")
		if i==31: game.act("shift")
		if i==57: game.act("shift")
		game._process(1.0/30)
		var center=game.screen_point(pivot)
		var x=game.screen_point(pivot+bearing.global_basis.x)-center
		var y=game.screen_point(pivot+bearing.global_basis.z)-center
		trace.store_csv_line([i,s.shafts[0],center.x,center.y,x.x,x.y,y.x,y.y,s.couplings[0],s.drive])
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(path.path_join("%03d.jpg"%i),0.96)==OK)
	trace.close()
	print("PASS: sail motion captured")
	quit()

# Start with the collar seated by hand. Keep the camera locked to the
# finished bearing as the horizontal shaft advances and the rotor opens.
func deployment(s, dock: Node3D, path: String):
	s.brass = s.PROJECT_COSTS[0][2]-1
	assert(s.stage(1,2))
	s.turn_rim(1,TAU)
	s.turn_dial(TAU,1)
	assert(is_equal_approx(s.progress(4),s.TOWER_CAM))
	game.automatic = false
	game.focus = dock.to_global(Vector3(0,game.Districts.SAIL_HEIGHT,1.03))
	game.zoom = 5.4
	game.yaw = 0.0
	game.pitch = 0.35
	game.update_camera()
	var trace := FileAccess.open(path.path_join("deployment.csv"),FileAccess.WRITE)
	trace.store_csv_line(["frame","built","shaft_rad"])
	for frame in 600:
		game._process(1.0/24)
		trace.store_csv_line([frame,s.progress(4) if not s.complete(1) else 1.0,s.shafts[0]])
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(path.path_join("%03d.jpg"%frame),0.96)==OK)
		if s.complete(1): break
	trace.close()
	assert(s.complete(1))
	print("PASS: sail deployment captured")
	quit()
