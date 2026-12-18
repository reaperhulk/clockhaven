extends SceneTree
## Run with an isolated profile saved after the final gate.
func _initialize():
	call_deferred("run")

func run():
	var game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var map = game.north
	var s = game.state
	s.restore(0.)
	s.muted = true
	game.island.populate(s)
	map.enter(game)
	game.flight.custom_step(3.)
	game.update_camera()
	game._process(.01)
	if s.Weir.count(s)!=s.Weir.SIZE:
		push_error("The survey requires a profile with the Crown Weir restored")
		quit(1)
		return
	root.content_scale_size = Vector2i(1600,1024)
	root.size = root.content_scale_size
	root.transparent_bg = true
	game.hud.hide()
	game.backdrop.hide()
	game.focus = Vector3(215.,7.,-213.)
	game.zoom = 224.
	game.yaw = .78
	game.pitch = 1.46
	game.update_camera()
	game.update_sky(INF)
	var eye = game.camera
	eye.far = 840.
	# Split the orthographic render at an exact pixel boundary so the
	# editor never allocates a full-width multisampled framebuffer.
	var plate := Image.create(3200,1024,false,Image.FORMAT_RGBA8)
	var offset: Vector3 = eye.basis.x*game.zoom*root.size.x/(2.*root.size.y)
	for i in 2:
		eye.position = game.focus+eye.basis.z*400.+offset*(2*i-1)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var half := root.get_texture().get_image()
		assert(half.get_size()==root.size and half.get_pixel(0,0).a==0.)
		half.convert(Image.FORMAT_RGBA8)
		plate.blit_rect(half,Rect2i(Vector2i.ZERO,root.size),Vector2i(i*root.size.x,0))
	assert(plate.save_png("res://survey.png")==OK)
	print("PASS: survey plate ",plate.get_size())
	quit()
