extends "res://tests/rim.gd"
func run():
	var output := OS.get_environment("WELL_FILM")
	assert(output and DisplayServer.get_name()!="headless")
	DirAccess.make_dir_recursive_absolute(output)
	var full := "--full" in OS.get_cmdline_user_args()
	var frame:=0
	var trace := FileAccess.open(output.path_join("hubs.csv"),FileAccess.WRITE)
	for region in [1,2,4,3]:
		game=preload("res://main.tscn").instantiate()
		game.benchmarking=true
		root.add_child(game)
		game.set_process(false)
		var s=game.state
		s.muted=true
		s.levels=[3,2,3,1]
		s.projects=[1,1,0,1,0]
		if region>=3: s.projects=[3,3,0,1,0]
		s.couplings=[1,1,0,1,0]
		game.island.populate(s)
		game.act("home")
		game._process(4)
		game.fly_to(region)
		settle()
		game.automatic=false
		var dock=game.island.districts.docks[region]
		game.hud.hide()
		s.brass=50000
		game.build_project(s.projects[region-1],1)
		assert(s.jobs.has(region+3))
		var count:=156 if region==3 else 120
		for n in count:
			game._process(1.0/6 if region==3 else 1.0/12)
			if not full and s.progress(region+3)>(0.12 if region==3 else 0.075): break
			var t:=smoothstep(0.0,count-1,n)
			game.pitch=1.12+sin(t*PI)*0.24-t*0.15 if region!=3 else 0.69+0.56*t
			game.yaw=-0.43+t*0.77
			game.focus=dock.to_global(Vector3.UP*(t*0.55 if region!=3 else 0.0))
			game.zoom=3.75+t*1.85
			game.update_camera()
			var socket: Node3D = dock.get_node("Socket")
			var center: Vector2 = game.screen_point(socket.to_global(Vector3.UP*0.07392))
			var x: Vector2 = game.screen_point(socket.to_global(Vector3.UP*0.07392+Vector3.RIGHT))-center
			var z: Vector2 = game.screen_point(socket.to_global(Vector3.UP*0.07392+Vector3.BACK))-center
			trace.store_csv_line(PackedStringArray([frame,region,s.progress(region+3),s.shafts[region-1],center.x,center.y,x.x,x.y,z.x,z.y]))
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(output.path_join("%04d.jpg"%frame),0.96)==OK)
			if n%30==0: print("Frame ",frame," region ",region," progress ",s.progress(region+3))
			frame+=1
		game.free()
	trace.close()
	assert(frame>=85)
	print("PASS: ",frame," gear inspection frames")
	quit()
