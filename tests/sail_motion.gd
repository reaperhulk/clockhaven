extends "res://tests/rim.gd"
func run():
	game=preload("res://main.tscn").instantiate()
	game.benchmarking=true
	root.add_child(game)
	game.set_process(false)
	var s=game.state
	s.levels=[3,2,0,0]
	s.projects=[3,0,0,0,0]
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
	var trace := FileAccess.open(path.path_join("sails.csv"),FileAccess.WRITE)
	var dock = game.island.districts.docks[1]
	# The tower is yawed within the dock. Project from the fixed hub,
	# independent of the rotating joint whose motion we are measuring.
	var bearing: Node3D = dock.find_child("Sails",true,false).get_parent()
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
