extends SceneTree

var game
var peak := 0.0

func _initialize(): call_deferred("run")

func check_anchor(world: Vector3, point: Vector2):
	var drift := point.distance_to(game.screen_point(world))
	peak = maxf(peak,drift)
	assert(drift<0.02,"Zoom drift %f at %s in district %d" % [drift,point,game.region])

func cycles(point: Vector2):
	var initial: float = game.zoom
	var world: Vector3 = game.camera.project_position(point,32)
	check_anchor(world,point)
	for i in 12:
		for inward in [true,false]:
			if i%3==0:
				var scroll := InputEventPanGesture.new()
				scroll.position = point
				scroll.delta.y = -0.85 if inward else 0.85
				game._input(scroll)
			elif i%3==1:
				var wheel := InputEventMouseButton.new()
				wheel.pressed = true
				wheel.position = point
				wheel.factor = 0.65
				wheel.button_index = MOUSE_BUTTON_WHEEL_UP if inward else MOUSE_BUTTON_WHEEL_DOWN
				game._input(wheel)
			else:
				var pinch := InputEventMagnifyGesture.new()
				pinch.position = point
				pinch.factor = 1.2 if inward else 1.0/1.2
				game._input(pinch)
			check_anchor(world,point)
			if inward: assert(game.zoom<initial)
			else: assert(is_equal_approx(initial,game.zoom))
	# Non-pointer controls should leave a manually panned focus intact.
	var focus: Vector3 = game.focus
	for key in [KEY_PLUS,KEY_MINUS]:
		var press := InputEventKey.new()
		press.pressed = true
		press.keycode = key
		game._input(press)
		assert(game.focus==focus)
		if key==KEY_PLUS: assert(game.zoom<initial)
		else: assert(is_equal_approx(initial,game.zoom))
	game.act("closer")
	assert(game.zoom<initial)
	game.act("wider")
	assert(is_equal_approx(initial,game.zoom) and game.focus==focus)

	# Clamp the camera size first, then use the applied change for the anchor.
	game.change_zoom(0.001,point)
	assert(is_equal_approx(game.zoom,1.45))
	check_anchor(world,point)
	game.change_zoom(999,point)
	assert(is_equal_approx(game.zoom,32))
	check_anchor(world,point)
	game.change_zoom(initial/game.zoom,point)
	check_anchor(world,point)

func click(point: Vector2, down: bool, shift := true):
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = point
	press.pressed = down
	press.shift_pressed = down and shift
	game._input(press)

func key(code: Key):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	game._input(event)

# A sparse trackpad can deliver only mouse-down and mouse-up. A high
# rate mouse crosses the click threshold in many smaller steps.
func check_camera_samples():
	var p := Vector2(127,290)
	var span := Vector2(62,27)
	var yaw: float = game.yaw
	var pitch: float = game.pitch
	var focus: Vector3 = game.focus
	var center: Vector2 = game.screen_point(focus)
	for shift in [false,true]:
		for count in [1,4,64]:
			click(p,true,shift)
			for i in range(1,count):
				var move := InputEventMouseMotion.new()
				move.position = p+span*i/count
				move.relative = span/count
				move.button_mask = MOUSE_BUTTON_MASK_LEFT
				game._input(move)
			click(p+span,false)
			assert(not game.panning and not game.dragging and not game.pivot_learned)
			if shift:
				assert(game.yaw==yaw and game.pitch==pitch)
				check_anchor(focus,center+span)
			else:
				assert(absf(game.yaw-yaw+span.x*0.008)<0.00001)
				assert(absf(game.pitch-pitch-span.y*0.004)<0.00001)
				assert(game.orbit_hint>3 and game.pivot_time>0)
				check_anchor(focus,center)
			game.focus = focus
			game.yaw = yaw
			game.pitch = pitch
			game.update_camera()
	key(KEY_RIGHT)
	game._process(1)
	assert(game.orbit_hint>0 and game.pivot_time==0)
	game._process(3)
	assert(game.orbit_hint==0)
	key(KEY_LEFT)
	assert(not game.pivot_area(Vector2(520,80)) and game.pivot_area(p))

func check_pan():
	var center: Vector2 = game.screen_point(game.focus)
	var ray: Vector3 = game.focus
	var delta := Vector2(79,45)
	var old_zoom: float = game.zoom
	var yaw: float = game.yaw
	var money: float = game.state.brass
	var point: Vector2 = game.screen_point(game.island.handle.to_global(game.island.GRIP))
	var motion := InputEventMouseMotion.new()
	motion.position = point+delta
	motion.relative = delta
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	click(point,true)
	assert(game.panning and not game.winding and not game.placing)
	game._input(motion)
	click(motion.position,false)
	assert(not game.panning and not game.dragging)
	assert(game.zoom==old_zoom and game.yaw==yaw and game.state.brass==money)
	check_anchor(ray,center+delta)
	motion.relative = -delta
	motion.button_mask = MOUSE_BUTTON_MASK_RIGHT
	game._input(motion)
	check_anchor(ray,center)
	key(KEY_QUESTION)
	assert(game.controls_open)
	game._input(motion)
	key(KEY_SPACE)
	assert(game.state.brass==money)
	check_anchor(ray,center)
	key(KEY_ESCAPE)
	assert(not game.controls_open)
	key(KEY_F1)
	key(KEY_SLASH)
	assert(not game.controls_open)

func check_pivot():
	# A thin front surface on top of the real city. Reject the hidden
	# shape in front and the back face behind the selected point.
	var point := Vector2(727,422)
	var pivot: Vector3 = game.camera.project_position(point,22)
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	game.island.add_child(part)
	part.global_transform = Transform3D(game.camera.basis,pivot-game.camera.basis.z*0.5)
	var hidden := part.duplicate() as MeshInstance3D
	game.island.add_child(hidden)
	hidden.position += game.camera.basis.z*2
	hidden.hide()
	var money: float = game.state.brass
	click(point,true)
	click(point,false)
	assert(game.focus.distance_to(pivot)<0.001,str(game.focus," expected ",pivot))
	assert(game.state.brass==money and not game.placing)
	var center: Vector2 = game.screen_point(game.focus)
	for i in 16:
		key(KEY_RIGHT)
		assert(game.pivot_learned and game.orbit_hint==0 and game.pivot_time>0)
		check_anchor(pivot,center)
	part.free()
	hidden.free()

func check_map_return():
	var district: int = game.region
	var pivot: Vector3 = game.focus
	var pose: Transform3D = game.camera.transform
	var lens: float = game.zoom
	key(KEY_K)
	assert(game.north.browsing)
	game.flight.custom_step(3)
	game._process(0)
	key(KEY_K)
	game.flight.custom_step(0.18)
	game._process(0)
	assert(game.returning_from_map)
	key(KEY_K)
	game.flight.custom_step(3)
	game._process(0)
	key(KEY_K)
	game.flight.custom_step(3)
	game._process(0)
	assert(not game.north.browsing and not game.returning_from_map)
	assert(game.region==district and game.focus==pivot and is_equal_approx(game.zoom,lens))
	assert(game.camera.transform.is_equal_approx(pose))
	assert(not game.automatic)
	key(KEY_K)
	game.flight.custom_step(3)
	game._process(0)
	game.north.action(game,"city")
	game.flight.custom_step(0.12)
	game._process(0)
	var wide: float = game.zoom
	assert(wide>40.0)
	game.change_zoom(0.97)
	assert(is_equal_approx(game.zoom,wide*0.97))
	var interrupted: Transform3D = game.camera.transform
	game._process(0.2)
	assert(not game.returning_from_map and not game.flight.is_running())
	assert(game.camera.transform.is_equal_approx(interrupted))

func check_closeup():
	var press = game.island.press
	game.stop_flight()
	game.focus = press.frame.to_global(Vector3(0,1.1,0.25))
	game.yaw = game.island.sites[1].rotation.y
	game.pitch = 0.33
	game.zoom = 4.85
	game.update_camera()
	var pin: Vector3 = press.crank.to_global(Vector3(0,-press.THROW,0.406))
	var point: Vector2 = game.screen_point(pin)
	click(point,true)
	click(point,false)
	assert(game.focus.distance_to(pin)<0.001)
	var center: Vector2 = game.screen_point(pin)
	for i in 18:
		if i%2:
			var gesture := InputEventMagnifyGesture.new()
			gesture.position = center
			gesture.factor = 1.16
			game._input(gesture)
		else:
			var wheel := InputEventMouseButton.new()
			wheel.button_index = MOUSE_BUTTON_WHEEL_UP
			wheel.pressed = true
			wheel.position = center
			game._input(wheel)
		check_anchor(pin,center)
	assert(is_equal_approx(game.zoom,1.45))
	key(KEY_RIGHT)
	check_anchor(pin,center)
	assert(game.state.complete(5) and not game.hud.sun_guide(game.state))
	var folder := OS.get_environment("CLOSEUP_DIR")
	if folder:
		DirAccess.make_dir_recursive_absolute(folder)
		game.pivot_time = 0
		game.hud.queue_redraw()
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(folder.path_join("close.png"))==OK)
	key(KEY_R)
	assert(game.automatic and game.zoom==game.overview())

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game._process(0)
	check_camera_samples()
	check_pan()
	cycles(Vector2(928,467))
	game.act("ledger")
	cycles(Vector2(296,512))
	game.act("ledger")
	game.state.levels = [5,5,5,1]
	game.state.projects = [3,3,4,4,4]
	game.island.populate(game.state)
	game._process(4)
	game.act("home")
	cycles(Vector2(947,317))
	check_pivot()
	await check_closeup()
	for region in range(1,6):
		game.fly_to(region)
		game.flight.custom_step(7)
		assert(game.region==region)
		game.focus += Vector3(0.83,0.1,-0.26)
		game.update_camera()
		cycles(Vector2(928,467))
		key(KEY_RIGHT)
		check_map_return()
	key(KEY_K)
	key(KEY_R)
	assert(not game.north.browsing and game.automatic and game.region==0)
	assert(game.focus==game.center_point())
	print("PASS: pivot, pan, help, reversible pinch, trackpad, wheel, keyboard and button zoom, peak drift ",peak," px")
	quit()
