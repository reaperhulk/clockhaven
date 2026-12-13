extends SceneTree
## Run the same clutch sequence in CI and in the optional 30 fps recording.
func _initialize():
	call_deferred("run")

func run():
	var output := OS.get_environment("CAPTURE_DIR")
	if output:
		assert(DisplayServer.get_name()!="headless")
		assert(DirAccess.make_dir_recursive_absolute(output)==OK)
	var game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [5,5,5,1]
	s.projects = [2,2,2,0,0]
	s.brass = 50000
	game.island.populate(s)
	game.act("home")
	game._process(5)
	game.automatic = false
	game.hud.hide()
	var line = game.island.districts.lines[1]
	var center: Vector3 = Vector3.ZERO
	for j in 2:
		for k in 2: center += line.wheels[j][k].global_position/4
	assert(s.invest(1,2,1))
	game.island.sync_sections(s)
	var peak := 0.0
	for i in 240:
		if i==90: assert(s.uncouple(1))
		if i==135: assert(s.fit(1,2))
		var slot := 1 if i<90 else (0 if i<135 else 2)
		var old := []
		for j in 2:
			old.append([line.wheels[j][0].rotation.y,line.wheels[j][1].rotation.y,line.returns[j].rotation.z])
		var motor: float = s.output_angle
		game._process(1.0/30)
		for j in 2:
			var a := angle_difference(old[j][0],line.wheels[j][0].rotation.y)
			var b := angle_difference(old[j][1],line.wheels[j][1].rotation.y)
			var shaft := angle_difference(old[j][2],line.returns[j].rotation.z)
			assert(absf(b-shaft)<0.000002)
			if slot!=j+1: assert(a==0 and b==0 and shaft==0)
			else:
				assert(absf(a)>0.0001 and absf(a-(s.output_angle-motor))<0.000002)
				peak = maxf(peak,absf(a*s.LOCAL[j].x+b*s.LOCAL[j].y))
		var t := smoothstep(12,155,i)
		game.focus = center
		game.zoom = 3.2
		game.pitch = lerpf(0.28,1.04,t)
		game.yaw = 2*PI/3+0.28*smoothstep(4,231,i)
		game.update_camera()
		if output:
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(output.path_join("%03d.jpg"%i),0.984)==OK)
	assert(peak<0.00003)
	print("PASS: 240 frames, peak phase step error ",peak)
	quit()
