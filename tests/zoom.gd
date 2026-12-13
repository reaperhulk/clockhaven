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
	assert(is_equal_approx(game.zoom,3.2))
	check_anchor(world,point)
	game.change_zoom(999,point)
	assert(is_equal_approx(game.zoom,32))
	check_anchor(world,point)
	game.change_zoom(initial/game.zoom,point)
	check_anchor(world,point)

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game._process(0)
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
	for region in range(1,6):
		game.fly_to(region)
		game.flight.custom_step(7)
		assert(game.region==region)
		game.focus += Vector3(0.83,0.1,-0.26)
		game.update_camera()
		cycles(Vector2(928,467))
	print("PASS: reversible pinch, trackpad, wheel, keyboard and button zoom, peak drift ",peak," px")
	quit()
