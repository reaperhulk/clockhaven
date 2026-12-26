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
	var rotor: Node3D = dock.find_child("Sails",true,false)
	var bearing: Node3D = rotor.get_parent()
	if "--miter" in OS.get_cmdline_user_args():
		await miter_views(dock,path)
		return
	if assemble:
		await deployment(s,dock,path)
		return
	var trace := FileAccess.open(path.path_join("sails.csv"),FileAccess.WRITE)
	var post: Node3D = dock.find_child("SailRiser",true,false)
	var miter: Node3D = dock.find_child("SailMiter",true,false)
	var axle: Node3D = dock.find_child("SailAxle",true,false)
	var pivot := bearing.to_global(Vector3.UP*game.Districts.SAIL_TIP.y)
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
		check_miter_phase(s.shafts[0],post,miter,axle,rotor)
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
	var pose: Transform3D = game.camera.transform
	var run_on := 72 if "--run-on" in OS.get_cmdline_user_args() else 0
	for frame in 600:
		game._process(1.0/24)
		# The normal return flight uses wall time rather than sampling time.
		if s.complete(1) and game.flight and game.flight.is_running():
			game.stop_flight()
			game.automatic = false
		assert(game.camera.transform.is_equal_approx(pose) and is_equal_approx(game.zoom,5.4))
		trace.store_csv_line([frame,s.progress(4) if not s.complete(1) else 1.0,s.shafts[0]])
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(path.path_join("%03d.jpg"%frame),0.96)==OK)
		if s.complete(1):
			if run_on==0: break
			run_on -= 1
	trace.close()
	assert(s.complete(1))
	print("PASS: sail deployment captured")
	quit()

func miter_views(dock: Node3D, path: String):
	game.automatic = false
	var miter: Node3D = dock.find_child("SailMiter",true,false)
	game.focus = miter.global_position
	game.zoom = 2.1
	game.pitch = 0.38
	for angle in [180,135,90,225,270,300]:
		game.yaw = miter.get_parent().get_parent().global_rotation.y+deg_to_rad(angle)
		game.update_camera()
		game._process(1.0/30)
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(path.path_join(str(angle)+".png"))==OK)
	if "--turn" in OS.get_cmdline_user_args():
		await turn_miter(dock,miter,path)
	print("PASS: miter views")
	quit()

func check_miter_phase(angle: float, post: Node3D, miter: Node3D, axle: Node3D, rotor: Node3D):
	assert(absf(angle_difference(angle,post.rotation.y))<0.00001)
	for node in [miter,axle,rotor]:
		assert(absf(angle_difference(-angle,node.rotation.y))<0.00001)

func turn_miter(dock: Node3D, miter: Node3D, path: String):
	var post: Node3D = dock.find_child("SailRiser",true,false)
	var axle: Node3D = dock.find_child("SailAxle",true,false)
	var rotor: Node3D = dock.find_child("Sails",true,false)
	var initial: float = game.state.shafts[0]
	var heading := miter.get_parent_node_3d().get_parent_node_3d().global_rotation.y
	var trace := FileAccess.open(path.path_join("miter.csv"),FileAccess.WRITE)
	trace.store_csv_line(["frame","shaft_rad","riser_rad","miter_rad","axle_rad","rotor_rad"])
	for frame in 216:
		if frame==40: game.act("wind")
		if frame==94 or frame==170: game.act("shift")
		game._process(1.0/30)
		var angle: float = game.state.shafts[0]
		check_miter_phase(angle,post,miter,axle,rotor)
		trace.store_csv_line([frame,angle,post.rotation.y,miter.rotation.y,axle.rotation.y,rotor.rotation.y])
		var pan := smoothstep(0,200,frame)
		var back := smoothstep(125,215,frame)
		game.pitch = lerpf(0.31,0.28,pan)
		game.yaw = heading+deg_to_rad(lerpf(301,242,pan))
		game.zoom = lerpf(1.35,5.6,back)
		game.focus = miter.global_position.lerp(rotor.global_position,0.72*back)
		game.update_camera()
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(path.path_join("turn-%03d.jpg"%frame),0.97)==OK)
	trace.close()
	assert(game.state.shafts[0]-initial>TAU)
	print("Miter revolutions ",(game.state.shafts[0]-initial)/TAU)
