extends SceneTree
## Exercise the actual HUD draw and hit lists during a 120 degree/s orbit.
## Disable 3D only, so the same checks can run with the headless renderer.
var game
var seen := 0
var peak := 0.0
var previous := {}

func _initialize(): call_deferred("run")

func check_frame():
	var pins: Dictionary = game.hud.pins
	var source: Vector2 = game.screen_point(game.bench_source())
	var hub: Vector2 = game.screen_point(game.island.handle.global_position+Vector3.UP*game.island.GRIP.y)
	var arm: Vector2 = Vector2(1,sin(game.pitch))*game.island.GRIP.x*800/game.zoom
	var selector: Vector2 = game.screen_point(Vector3(0,0.62,2.366))
	assert(is_same(game.hud.target(source),"driver"))
	for id in pins:
		var rect: Rect2 = pins[id]
		assert(Rect2(10,105,1260,599).encloses(rect))
		assert(is_same(game.hud.target(rect.get_center()),id))
		assert(not rect.grow(maxf(24,410/game.zoom)).has_point(source))
		assert(not rect.grow(maxf(10,145/game.zoom)).intersects(Rect2(hub-arm,2*arm)))
		assert(not rect.grow(625/game.zoom).has_point(selector))
		for other in pins:
			if not is_same(other,id): assert(not rect.grow(5).intersects(pins[other]))
		if previous.has(id):
			peak = maxf(peak,rect.get_center().distance_to(previous[id].get_center()))
	seen += pins.size()
	previous = pins

func run():
	root.disable_3d = true
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	for i in 32: await process_frame
	var hz := roundi(1.0/game.get_process_delta_time())
	assert(hz in [30,60,120],"Run with --fixed-fps 30, 60 or 120")
	for stage in 3:
		s.levels = [[2,0,0,0],[3,2,0,0],[4,3,2,0]][stage]
		s.projects = [[0,0,0,0,0],[3,0,0,0,0],[3,3,0,0,0]][stage]
		s.brass = 1000
		game.island.populate(s)
		game.act("home")
		game._process(0)
		game.automatic = false
		game.hud.mouse = Vector2.ZERO
		for direction in [1,-1]:
			game.hud.pins.clear()
			for pitch in [0.28,0.35,0.51,0.68,0.82,0.99,1.09,1.25,1.40]:
				game.pitch = pitch
				previous = {}
				for yaw in range(-180*direction,180*direction,direction*roundi(120.0/hz)):
					game.yaw = deg_to_rad(yaw)
					game.update_camera()
					game.reveal_drive()
					assert(game.hidden_drive.visible)
					game.hud.queue_redraw()
					await process_frame
					check_frame()
	game.pitch = 1.09
	# At a steep pitch the Skyport price can get trapped between controls.
	for yaw in [-180,-165]:
		game.yaw = deg_to_rad(yaw)
		game.update_camera()
		for frame in hz:
			var prior: Dictionary = game.hud.pins
			game.hud.queue_redraw()
			await process_frame
			if frame>hz*0.75: assert(game.hud.pins==prior,"Stationary prices drifted")
	assert(seen>=405*hz,"Prices disappeared")
	assert(peak<maxf(26,2100.0/hz),"Sudden price jump of %f pixels" % peak)
	print("PASS: orbit labels | ",hz," Hz | ",seen," prices | largest step ",peak," px")
	quit()
