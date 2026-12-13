extends "res://tests/inspection.gd"
## Keep the camera, moving parts and sky frozen while moving just the
## lighting across the two boundaries. This isolates exposure changes
## from silhouette motion, aliasing and rear dial culling.
func run():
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
	quit()
