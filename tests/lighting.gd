extends "res://tests/inspection.gd"
## Keep the camera, moving parts and sky frozen while moving just the
## lighting across the two boundaries. This isolates exposure changes
## from silhouette motion, aliasing and rear dial culling.
func run():
	check_studio()
	assert(output and DisplayServer.get_name()!="headless")
	DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	await check_plate()
	game.state.levels = [5,5,5,1]
	game.state.projects = [3,3,4,4,4]
	game.state.couplings = [1,2,1,2,1]
	game.island.populate(game.state)
	game.act("home")
	game._process(4)
	game.automatic = false
	game.hud.hide()
	game.zoom = 17
	game.update_camera()
	var means := []
	var previous: Image
	for z in [13.79999,13.80001,15.2,16.65,18.1,19.49999,19.50001]:
		game.zoom = z
		game.update_light()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		assert(image.save_png(output.path_join("lighting-%d.png"%roundi(z*100000)))==OK)
		if means.size() in [1,6]:
			var delta := image.compute_image_metrics(previous,false)
			print("Lighting cutoff ",z," ",delta)
			assert(delta.mean<0.001)
		previous = image
		var sample := image.duplicate() as Image
		sample.resize(80,50,Image.INTERPOLATE_LANCZOS)
		var mean := 0.0
		for y in 50:
			for x in 80:
				var pixel := sample.get_pixel(x,y)
				mean += (pixel.r+pixel.g+pixel.b)*255/12000
		means.append(mean)
	print("Lighting mean RGB ",means)
	assert(means.min()>10 and means.max()-means.min()<3.0)
	assert(not game.sun.visible and not game.sun.shadow_enabled and game.map_light.visible)
	print("PASS: continuous lighting across both zoom thresholds")
	await check_sky()
	await check_sun_direction()
	quit()

# The aurora repeats once per TAU / 0.012 seconds. Test an interval
# spanning the seam and a complete period, excluding independent stars.
func sky_frame(seconds: float) -> Image:
	RenderingServer.global_shader_parameter_set("world_time",seconds)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func check_sky():
	game.island.hide()
	game.streets.hide()
	game.north.hide()
	var sky = game.backdrop
	sky.set_twilight(0)
	assert(not sky.stars.visible)
	var day := await sky_frame(0)
	assert(day.get_pixel(20,20).b+0.07<day.get_pixel(20,day.get_height()-20).b)
	sky.set_twilight(1)
	assert(sky.stars.visible)
	var stars := await sky_frame(0)
	var lens: float = game.camera.size
	for size in [8.1,56.0,61.0,69.0]:
		game.camera.size = size
		var wide := await sky_frame(0)
		assert(stars.get_data()==wide.get_data(),"Sky changed at zoom "+str(size))
	game.camera.size = lens
	print("PASS: sky fills the working and map views")
	# Compare the shipped sky against its source with the clock held still.
	# A checkout without the bake still exercises the procedural path.
	if ResourceLoader.exists(sky.CACHE):
		assert(sky.baked)
		var field: ArrayMesh = sky.stars.mesh
		assert(field.surface_get_array_len(0)==440*4)
		assert(field.surface_get_array_index_len(0)==440*6)
		var texture: Texture2D = sky.sky.get_shader_parameter("curtains")
		var source = sky.generate()
		sky.sky.set_shader_parameter("curtains",ImageTexture.create_from_image(source.get_meta("curtains")))
		sky.stars.mesh = source.get_meta("stars")
		var generated := await sky_frame(0)
		assert(stars.get_data()==generated.get_data())
		sky.stars.mesh = field
		sky.sky.set_shader_parameter("curtains",texture)
		print("PASS: baked aurora and indexed stars match generated sky")
	sky.stars.hide()
	var base := await sky_frame(0)
	var sparkle := base.compute_image_metrics(stars,false)
	assert(sparkle.max>80 and sparkle.mean<1.0)
	var shifted := await sky_frame(1.0)
	var motion := base.compute_image_metrics(shifted,false)
	assert(motion.mean>1.0)
	const PERIOD := TAU/0.012
	var before := await sky_frame(PERIOD-1.0/120)
	var after := await sky_frame(PERIOD+1.0/120)
	var seam := before.compute_image_metrics(after,false)
	var repeat_frame := await sky_frame(PERIOD)
	var drift := base.compute_image_metrics(repeat_frame,false)
	print("Sky seam ",seam," period drift ",drift," motion ",motion)
	assert(seam.max<=5 and seam.mean<0.15)
	assert(drift.max<=2 and drift.mean<0.01)
	print("PASS: daylight gradient, starlight and continuous aurora wrap")

# Sample the same vertical facade from equal and opposite bearings.
# The Fresnel term is identical and the sunlight must stay fixed.
func check_sun_direction():
	var face := MeshInstance3D.new()
	face.mesh = QuadMesh.new()
	game.add_child(face)
	game.camera.size = 2.0
	for shader in [preload("res://dormant.gdshader"),preload("res://lift_preview.gdshader"),
		preload("res://streets.gdshader"),preload("res://restoring.gdshader")]:
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("opacity",1.0)
		material.set_shader_parameter("saturation",0.0)
		face.material_override = material
		var values := []
		for side in [-1,1]:
			game.camera.position = Vector3(side*8,10,8)
			game.camera.look_at(Vector3.ZERO)
			var frame := await sky_frame(0)
			values.append(frame.get_pixelv(frame.get_size()/2).r8)
		print(shader.resource_path," facade ",values)
		assert(values.min()>5 and values.max()-values.min()<=2)
	print("PASS: constant sunlight while orbiting")

# Sample the imported pixels, including the duplicated edges where a
# reflection crosses the octahedral fold on the back of the probe.
func check_studio():
	var image := preload("res://studio.png").get_image()
	assert(image.get_size()==Vector2i(128,256))
	var total := [0.,0.]
	var detail := [0.,0.]
	for tile in 2:
		var top := tile*128
		for i in 128:
			for edge in [0,127]:
				assert(image.get_pixel(edge,top+i)==image.get_pixel(edge,top+127-i))
				assert(image.get_pixel(i,top+edge)==image.get_pixel(127-i,top+edge))
			for x in 128:
				var c := image.get_pixel(x,top+i)
				assert(c.v<1.)
				total[tile] += c.get_luminance()
				if x:
					var d := c.get_luminance()-image.get_pixel(x-1,top+i).get_luminance()
					detail[tile] += d*d
	# Wider reflections spread roughly the same light over more surface.
	assert(total[0]>0 and absf(total[1]/total[0]-1.)<.05)
	assert(detail[0]>3.*detail[1] and detail[1]>0)
	print("PASS: studio folds, highlight headroom and roughness response ", detail)

# Sample the front of the raised socket, where the camera can see the
# plate up to its edge. Nothing movable should shade these measurements.
func check_plate():
	var view: Array = [game.focus,game.pitch,game.yaw,game.zoom,game.display.shadows]
	game.hud.hide()
	game.focus = Vector3(1.39,0.,2.56)
	game.pitch = 1.18
	game.yaw = -.22
	game.zoom = 3.3
	game.display.shadow_quality(0,false)
	var bench: Node3D = game.island.bench
	var plate: MeshInstance3D
	for node in bench.get_children():
		if node is MeshInstance3D and node.material_override is ShaderMaterial and node.material_override.shader==preload("res://bench_plate.gdshader"):
			plate = node
	assert(plate)
	var material := plate.material_override
	var costs := []
	var readings := []
	for applied in [false,true]:
		plate.material_override = material if applied else preload("res://batch.gd").painted
		await capture("bench-seat" if applied else "bench-flat")
		costs.append([Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		var frame := root.get_texture().get_image()
		var values := Vector3.ZERO
		var radii := PackedFloat32Array([.754,.803,.92])
		for i in 3:
			for j in 21:
				var p: Vector3 = Vector3(1.88,-.02,0.)+Vector3.BACK.rotated(Vector3.UP,-.70+.03*j)*radii[i]
				var pixel: Vector2i = Vector2i(game.screen_point(bench.to_global(p)))
				var color := frame.get_pixelv(pixel)
				# Detect brass by warmth, independent of overall exposure.
				values[i] += (color.r-color.b if i==1 else color.get_luminance())/21.
		readings.append(values)
		if applied: await check_relief("bench",material,frame)
	print("Bench contact, brass line and open plate ",readings," draws and primitives ",costs)
	assert(costs[0]==costs[1])
	assert(readings[1].x<readings[0].x*.90 and readings[1].y>readings[0].y+.10)
	assert(absf(readings[1].z-readings[0].z)<.002)
	# At city scale neither wire nor socket lip is resolved. Toggling
	# the plate normals must leave every pixel unchanged.
	game.zoom = 24.
	game.update_camera()
	for i in 2: await RenderingServer.frame_post_draw
	var wide := root.get_texture().get_image()
	material.set_shader_parameter("relief",false)
	for i in 2: await RenderingServer.frame_post_draw
	assert(wide.get_data()==root.get_texture().get_image().get_data())
	material.set_shader_parameter("relief",true)
	print("PASS: socket bevels fade at city scale")
	game.display.shadow_quality(view[4],false)
	game.focus = view[0]
	game.pitch = view[1]
	game.yaw = view[2]
	game.zoom = view[3]
	game.update_camera()
