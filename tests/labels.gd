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
		assert(not rect.grow(game.pickup_radius()).has_point(source))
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
	for stage in 4:
		s.levels = [[2,0,0,0],[2,1,0,0],[3,2,0,0],[4,3,2,0]][stage]
		s.projects = [[0,0,0,0,0],[0,0,0,0,0],[3,0,0,0,0],[3,3,0,0,0]][stage]
		var before := seen
		s.brass = 1000
		game.island.populate(s)
		game.act("home")
		game._process(0)
		game.automatic = false
		game.hud.mouse = Vector2.ZERO
		if stage>=2:
			# The Bell fork keeps both supplier roofs visible. Optional
			# upgrade prices must appear at their own projected sockets.
			for site in [0,1]:
				game.hud.mouse = game.screen_point(game.mount_point(site))
				game.hud.queue_redraw()
				await process_frame
				assert(game.hud.pins.has(site))
				assert(is_same(game.hud.target(game.hud.pins[site].get_center()),site))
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
					if stage>=2:
						assert(game.hud.pins.has(2),"Lost the next fitting during orbit")
						assert(not game.hud.pins.has(0))
						assert(game.hud.pins.has(1)==(stage==3),"Wrong Brassworks visibility during orbit")
		if stage<2:
			assert(seen-before>95*hz,"Workshop choices hidden during orbit")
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
	assert(peak<maxf(26,2100.0/hz),"Sudden price jump of %f pixels" % peak)
	print("PASS: orbit labels | ",hz," Hz | ",seen," prices | largest step ",peak," px")
	if hz==60: await check_lifts()
	quit()

# A label can clear the controls but still hide the part being built.
# Measure actual castings separately from the projected HUD bounds.
var views := 0
var shown := 0
var eligible := 0

func check_castings(id: int, step: int):
	var map = game.island.districts
	var center: Vector3 = map.location(id)
	var radius := 0.0
	var top := 0.0
	for part in map.lifts[id][step][0].find_children("*","MeshInstance3D",true,false):
		if part.mesh is QuadMesh or not part.is_visible_in_tree(): continue
		var transform: Transform3D = part.global_transform
		for i in part.mesh.get_surface_count():
			for vertex in part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				var p: Vector3 = transform*vertex-center
				top = maxf(top,p.y)
				radius = maxf(radius,Vector2(p.x,p.z).length())
	assert(radius>0 and radius<=game.hud.LIFT_RADIUS[id-1],str([id,step,radius]))
	assert(top<=game.hud.LIFT_TOP[id-1][step],str([id,step,top]))

func inspect_view(id: int, home: bool):
	var hud = game.hud
	game.update_camera()
	hud.queue_redraw()
	await process_frame
	var key := "visit"+str(id)
	var bounds: Rect2 = hud.lift_bounds(id).grow(-4)
	var center: Vector3 = game.Districts.location(id)
	center.y += 0.74+game.state.projects[id-1]*0.77
	if Rect2(10,156,1260,539).has_point(game.screen_point(center)): eligible += 1
	if home: assert(hud.pins.has(key),"Missing label on return "+str(id))
	for pin in hud.pins.values():
		assert(not pin.intersects(bounds),str([id,pin,bounds]))
		if hud.hits.has("district_panel"):
			assert(not pin.intersects(hud.hits.district_panel),str([id,pin,"district panel"]))
	var rect: Rect2 = hud.pins.get(key,Rect2())
	if rect.has_area():
		assert(is_same(hud.target(rect.get_center()),key))
		shown += 1
	views += 1

func check_lifts():
	game.free()
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	for frame in 3: await process_frame
	s.brass = 1000000
	for id in range(1,6):
		s.levels = [[3,1,0,0],[3,2,1,0],[3,2,3,1],[3,2,3,1],[3,2,3,1]][id-1]
		s.projects = [[0,0,0,0,0],[3,0,0,0,0],[3,3,0,0,0],[3,3,0,0,0],[3,3,4,4,0]][id-1]
		for step in s.PROJECTS[id-1].size():
			s.projects[id-1] = step
			assert(s.invest(id,step))
			s.jobs[id+3].left *= 0.001
			game.island.populate(s)
			game.act("home")
			game._process(0)
			game.hud.mouse = Vector2.ZERO
			game.hud.pins.clear()
			check_castings(id,step)
			await inspect_view(id,true)
			game.dragging = true
			game.moved = true
			game.hud.queue_redraw()
			await process_frame
			assert(not game.hud.pins.has("visit"+str(id)))
			game.dragging = false
			game.moved = false
			for angle in [0.35,0.82,1.23]:
				game.pitch = angle
				game.hud.pins.clear()
				for yaw in range(-180,180,2):
					game.yaw = deg_to_rad(yaw)
					await inspect_view(id,false)
			s.jobs.clear()
	assert(shown>=eligible*0.98)
	print("PASS: lift labels | ",views," views | ",shown," of ",eligible)
