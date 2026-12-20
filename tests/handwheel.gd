extends "res://tests/inspection.gd"
## Compare the engraved input wheel with the same casting in plain brass.
## Probe the center of each recessed channel in the moving wheel's frame.

func snap() -> Image:
	for i in 2: await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func cost() -> Vector2i:
	return Vector2i(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

# Compare identical pigment, engraving, light and pose. Only the cut
# normals differ. Measure reflected light and check for clipped highlights.
func check_relief(title: String, finish, worked: Image):
	finish.set_shader_parameter("relief",false)
	var flat := await snap()
	finish.set_shader_parameter("relief",true)
	if output and title=="wheel-0":
		assert(flat.save_png(output.path_join("flat.png"))==OK)
	var brighter := 0
	var darker := 0
	var white := 0
	var a := flat.get_data()
	var b := worked.get_data()
	var pixels := flat.get_width()*flat.get_height()
	var stride := a.size()/pixels
	assert(stride in [3,4] and flat.get_format()==worked.get_format())
	for i in range(0,a.size(),stride):
		var change := int(b[i+1])-int(a[i+1])
		if change>8: brighter += 1
		if change < -8: darker += 1
		if change>8 and b[i+2]>=250 and b[i+1]>=250 and b[i]>=250: white += 1
	print(title," relief | lighter ",brighter," darker ",darker," clipped ",white)
	assert(mini(brighter,darker)>pixels*.00025,title)
	assert(white*100<brighter,title)

func compare_pose(title: String, distance: float, detailed: bool):
	var wheel = game.island.handwheel
	var part = wheel.get_child(0)
	var finish = part.material_override
	game.zoom = distance
	game.update_camera()
	part.material_override = game.island.metal
	var plain := await snap()
	var baseline := cost()
	part.material_override = finish
	var worked := await snap()
	assert(cost()==baseline)
	if output:
		assert(worked.save_png(output.path_join(title+".png"))==OK)
	if not detailed:
		assert(plain.get_data()==worked.get_data(),title)
		return
	await check_relief(title,finish,worked)
	var hits := 0
	var pitch: float = finish.get_shader_parameter("pitch")
	for i in 8:
		for side in [-1,1]:
			var spoke := Vector3(.115*side*.5,0.,lerpf(.14,.95*.875,.5))*pitch
			spoke.y = .4*game.island.gear_height(pitch)
			var p := Vector2i(root.get_final_transform()*game.screen_point(wheel.to_global(spoke.rotated(Vector3.UP,i*TAU/8))))
			var a := plain.get_pixelv(p)
			var b := worked.get_pixelv(p)
			if a.r-b.r>.12: hits += 1
	# The crank can hide a pair of spokes as it sweeps across the wheel.
	assert(hits>=12,str(title," ",hits))
	print(title," | ",hits," channels | ",baseline.x," draws | ",baseline.y," primitives")

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game._process(1./60.)
	game.hud.hide()
	game.automatic = false
	game.focus = game.island.handwheel.global_position
	for i in 4:
		if i:
			game.state.turn_crank(.213)
			game.island.tick(0.,game.state)
		# The 28-tooth handwheel turns once per two turns of the 14-tooth input.
		near(game.island.handwheel.rotation.y,-game.state.input_angle*0.5)
		await compare_pose("wheel-%d"%i,3.,true)
	assert(game.state.input_angle>.5)
	await compare_pose("middle",6.,true)
	await compare_pose("survey",32.,false)
	RenderingServer.global_shader_parameter_set("surface_detail",false)
	await compare_pose("plain",3.,false)
	print("PASS: handwheel engraving")
	game.free()
	quit()
