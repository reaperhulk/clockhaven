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
