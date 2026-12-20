extends "res://tests/inspection.gd"
## Compare each engraved winding wheel with the same casting in plain brass.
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

func compare_pose(title: String, distance: float, detailed: bool, wheel = null):
	if wheel==null: wheel = game.island.handwheel
	game.focus = wheel.global_position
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
	var center: bool = wheel==game.island.handwheel
	if center: await check_relief(title,finish,worked)
	var spokes := 8 if center else 5
	var teeth := 28 if center else 16
	var hits := 0
	var pitch: float = finish.get_shader_parameter("pitch")
	assert(is_equal_approx(pitch,teeth*.047))
	for i in spokes:
		for side in [-1,1]:
			var spoke := Vector3(.115*side*.5,0.,lerpf(.14,.95*(1.-3.5/teeth),.5))*pitch
			spoke.y = .4*game.island.gear_height(pitch)
			var p := Vector2i(root.get_final_transform()*game.screen_point(wheel.to_global(spoke.rotated(Vector3.UP,i*TAU/spokes))))
			var a := plain.get_pixelv(p)
			var b := worked.get_pixelv(p)
			if a.r-b.r>.12: hits += 1
	# The crank can hide a pair of spokes as it sweeps across the wheel.
	assert(hits>=(12 if center else 10),str(title," ",hits))
	print(title," | ",hits," channels | ",baseline.x," draws | ",baseline.y," primitives")

func check_train():
	var city = game.island
	var s = game.state
	s.brass = 12
	assert(s.buy(0))
	var span: float = s.jobs[0].angle/s.local_ratio(0)
	var wheels: Array = city.flank_wheels
	var material = wheels[0].get_child(0).material_override
	for i in 4:
		var wheel = wheels[i]
		var t := .58+.046*i
		s.jobs[0].left = s.jobs[0].angle*(1.-t)
		s.input_angle = s.jobs[0].wing_origin+t*span
		city.tick(0.,s)
		assert(wheel.is_visible_in_tree())
		var part = wheel.get_child(0)
		var finish = part.material_override
		assert(finish==city.flank_finish.paints[material])
		assert(is_equal_approx(finish.get_shader_parameter("saturation"),1.))
		await compare_pose("train-%d"%i,2.5,true,wheel)
	city.turn_flanks(s,s.input_angle,false)
	for wheel in wheels: assert(wheel.get_child(0).material_override==material)

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game._process(1./60.)
	game.hud.hide()
	game.automatic = false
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
	RenderingServer.global_shader_parameter_set("surface_detail",true)
	await check_train()
	print("PASS: handwheel engraving")
	game.free()
	quit()
