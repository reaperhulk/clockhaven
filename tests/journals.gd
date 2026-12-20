extends "res://tests/inspection.gd"

# Check the baked shoulder and the actual radius swept under the bridge.
# The closest point of the bore lies at the midpoint of a chord.
func check_fit(city, shaft: MeshInstance3D, driver: bool):
	var inside := INF
	var top := -INF
	var shoulder := -INF
	var radius := 0.
	var marker := 0
	var arrays := shaft.mesh.surface_get_arrays(0)
	for i in arrays[Mesh.ARRAY_VERTEX].size():
		var p: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
		var r := p.slide(Vector3.UP).length()
		var c: Color = arrays[Mesh.ARRAY_COLOR][i]
		inside = minf(inside,p.y)
		top = maxf(top,p.y)
		if p.y<city.BEARING_FLOOR: shoulder = maxf(shoulder,p.y)
		else:
			radius = maxf(radius,r)
			if c.r<.1 and p.y>city.OUTPUT_SEAT-.0001: marker += 1
	assert(marker==4 and absf(top-city.OUTPUT_SEAT)<.00001)
	assert(absf(inside-(city.INPUT_SEAT if driver else city.CLUTCH_Y))<.00001)
	assert(shoulder<city.BEARING_FLOOR-.002)
	var gap: float = city.bore_radius(driver)*cos(PI/24)-radius
	assert(absf(gap-city.JOURNAL_GAP)<.00001)
	for set_root in city.pairs:
		var wheel: Node3D = set_root[1 if driver else 2]
		assert(wheel.global_position.slide(Vector3.UP).distance_to(shaft.global_position)<.00001)
		assert(wheel.global_position.y+wheel.get_child(0).mesh.get_aabb().end.y<shoulder)

# Measure the dark sector in the rendered gold face without consulting
# its expected angle. Unproject pixel centers into the shaft plane.
func marker_angle(shaft: Node3D, radius: float, image: Image) -> float:
	var face: Vector3 = shaft.global_position+Vector3.UP*game.island.OUTPUT_SEAT
	var center: Vector2 = game.screen_point(face)
	var basis := Transform2D(game.screen_point(face+Vector3.RIGHT)-center,
		game.screen_point(face+Vector3.BACK)-center,center)
	var project := basis.affine_inverse()
	var span := ceili(maxf(basis.x.length(),basis.y.length())*radius)
	var moment := Vector2.ZERO
	for x in range(int(center.x)-span,int(center.x)+span+1):
		for y in range(int(center.y)-span,int(center.y)+span+1):
			var p := (project*Vector2(x+.5,y+.5))/radius
			if p.length()<.38 or p.length()>.76: continue
			var dark := maxf(0.,.65-image.get_pixel(x,y).r)
			moment += p*dark
	assert(moment.length()>1.)
	return atan2(moment.x,moment.y)-PI/16.

func run():
	var replay := "--replay" in OS.get_cmdline_user_args()
	var sample := "--sample" in OS.get_cmdline_user_args()
	assert(not replay or output)
	var errors := []
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game.hud.hide()
	game._process(0.)
	game.automatic = false
	var city = game.island
	var s = game.state
	check_fit(city,city.input_arbor,true)
	check_fit(city,city.output_arbor,false)
	if output:
		DirAccess.make_dir_recursive_absolute(output)
		game.zoom = 3.4
		game.focus = (city.input_arbor.global_position+city.output_arbor.global_position)*.5+Vector3.UP*.63
		game.pitch = 1.08
		game.yaw = -.95
		game.update_camera()
		if not replay: await RenderingServer.frame_post_draw
	for i in 144:
		var step := i%48
		# Change clutch at rest. Take up a little pawl slack before
		# accelerating through a complete revolution of the drive.
		var travel := .0 if step<3 else -.03 if step==3 else .058*sin(PI*(step-3)/45.)
		if step==0: s.shift(i==48)
		var before: float = s.input_angle
		var first: float = city.input_arbor.rotation.y
		var second: float = city.output_arbor.rotation.y
		s.turn_crank(travel)
		city.tick(0.,s)
		var delta: float = s.input_angle-before
		if step<4: assert(is_zero_approx(delta))
		near(city.input_arbor.rotation.y,first+delta)
		near(city.output_arbor.rotation.y,second-delta*s.ratio(s.drive))
		near(city.pairs[int(s.drive)][1].rotation.y,s.input_angle)
		near(city.winding_idler.rotation.y,s.input_angle+city.mesh_phase(PI,0,28,14))
		near(city.pairs[int(s.drive)][2].rotation.y,city.output_arbor.rotation.y+city.pair_phase[int(s.drive)]+city.mesh_offset)
		if output:
			var file := output.path_join("%03d.png"%i)
			var image: Image
			if replay: image = Image.load_from_file(file)
			else:
				await RenderingServer.frame_post_draw
				image = root.get_texture().get_image()
				if not sample or i%24==0: assert(image.save_png(file)==OK)
			assert(image and image.get_size()==Vector2i(1280,800))
			for shaft in [city.input_arbor,city.output_arbor]:
				var radius: float = city.bore_radius(shaft==city.input_arbor)*cos(PI/24)-city.JOURNAL_GAP
				var observed := marker_angle(shaft,radius,image)
				errors.append(absf(rad_to_deg(angle_difference(observed,shaft.rotation.y))))
	if errors:
		errors.sort()
		assert(errors.size()==288)
		print("Arbor marker degrees | median ",errors[144]," | p95 ",errors[273]," | peak ",errors[-1])
		assert(errors[273]<2. and errors[-1]<3.)
	assert(s.input_angle>TAU)
	print("PASS: two keyed arbors, bearing clearance, pawl slack and 144 shift samples")
	game.free()
	quit()
