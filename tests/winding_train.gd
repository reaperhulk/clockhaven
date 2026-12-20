extends "res://tests/crank.gd"
## Enter the gearbox before the first purchase. A shift changes the next
## stroke, while the counter keeps the work already transmitted.
var folder := OS.get_environment("CAPTURE_DIR")

func key(code: Key):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	game._input(event)

func check_pose(name: String, degrees: Vector3):
	var hud = game.hud
	game._process(0.)
	for i in 2: await RenderingServer.frame_post_draw
	assert(game.inspecting and hud.workshop_area.has_area())
	assert(not hud.workshop_area.intersects(hud.gearbox_bounds()))
	for rect in hud.controls: assert(not hud.workshop_area.intersects(rect))
	var travel: Vector3 = hud.starter_travel(game.state)
	assert((travel*(180./PI)).distance_to(degrees)<.01,str(name," ",travel))
	assert(absf(angle_difference(game.island.handwheel.rotation.y,-travel.x))<.0001)
	assert(absf(game.island.motion-travel.z)<.0001)
	if folder:
		assert(root.get_texture().get_image().save_png(folder.path_join(name+".png"))==OK)

func run():
	if folder: DirAccess.make_dir_recursive_absolute(folder)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	game._process(.1)
	key(KEY_G)
	await check_pose("start",Vector3.ZERO)
	button(grip(0),true)
	for i in range(1,13): move(grip(s.CLICK*i/12.))
	button(grip(s.CLICK),false)
	assert(s.brass==2)
	await check_pose("torque",Vector3(60,120,120))
	var center: Vector2 = game.hud.selector_center()
	button(center,true)
	button(center,false)
	assert(s.drive)
	await check_pose("shift",Vector3(60,120,120))
	key(KEY_SPACE)
	game._process(.25)
	await check_pose("speed",Vector3(120,240,360))
	assert(is_equal_approx(game.hud.prime_torque.x,2.*game.hud.prime_torque.y))
	for i in 4: key(KEY_SPACE)
	await check_pose("queued",Vector3(120,240,360))
	game._process(1.)
	await check_pose("funded",Vector3(360,720,1320))
	key(KEY_G)
	game._process(2.)
	assert(not game.inspecting and game.offer_driver())
	print("PASS: winding train | handle, selector, queued travel and return to first fit")
	game.free()
	quit()
