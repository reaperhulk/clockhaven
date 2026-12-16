extends SceneTree
## Open the map at each handoff and verify every hub and idler transform.
const Library = preload("res://wheel_library.gd")

func _initialize():
	call_deferred("run")

func key(game, code: Key):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	game._input(event)

func fly(game, timing: String):
	var north = game.north
	var start: Transform3D = game.camera.transform
	var lens: float = game.zoom
	var clock := Time.get_ticks_usec()
	key(game,KEY_K)
	var cost := Time.get_ticks_usec()-clock
	assert(north.browsing and not north.dormant and not north.visible)
	if timing=="midway":
		assert(not north.loading and north.sites.size()==3)
	else:
		assert(north.loading)
	assert(game.flight.is_running())
	game.flight.custom_step(0.32 if timing=="midway" else 0.08)
	assert(game.zoom>lens)
	if timing=="retry" or timing=="back":
		if timing=="back":
			game.hud.hits.city = Rect2(1063,32,174,43)
			for down in [true,false]:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.position = game.hud.hits.city.get_center()
				click.pressed = down
				game._input(click)
		else:
			key(game,KEY_ESCAPE)
		assert(not north.browsing and north.loading)
		game.flight.custom_step(3)
		game._process(0)
		assert(game.camera.transform.is_equal_approx(start))
		key(game,KEY_K)
		assert(north.browsing and north.loading)
	var peak := 0
	var frames := 0
	while not north.dormant and frames<1000:
		await process_frame
		var before: int = north.sites.size()
		var tick := Time.get_ticks_usec()
		game._process(1.0/60)
		peak = maxi(peak,Time.get_ticks_usec()-tick)
		if game.flight and game.flight.is_running(): assert(north.sites.size()-before<=2)
		if not north.dormant: assert(not north.visible)
		frames += 1
	assert(north.dormant and north.visible and north.sites.size()==10)
	if game.flight and game.flight.is_running():
		if timing=="midway":
			assert(north.reveal_start>0.3 and north.dormant.reveal==0.0)
			game.flight.custom_step(0.01)
			assert(north.dormant.reveal>0 and north.dormant.reveal<0.1)
		game.flight.custom_step(3)
	game.update_camera()
	game._process(0)
	assert(north.dormant.reveal==1.0 and is_equal_approx(game.zoom,56.0))
	print("Map flight | ",timing," | input us ",cost," | peak update us ",peak," | frames ",frames)

func run():
	var reference := []
	for timing in ["cold","exit","loading","partial","ready","flight","retry","back","midway"]:
		# Exercise both threaded requests on every run, including teardown.
		Library.inventory = {}
		Library.opened = false
		Library.north_loaded = false
		Library.misses = 0
		var game = preload("res://main.tscn").instantiate()
		game.benchmarking = true
		root.add_child(game)
		game.set_process(false)
		game.state.muted = true
		var north = game.north
		assert(Library.needs_north() and not Library.misses)
		if timing=="exit":
			north.prepare_step(game.island)
			assert(north.loading and north.loading_castings)
			game.free()
			assert(Library.north_loaded)
			await process_frame
			continue
		var flying: bool = timing in ["flight","retry","back","midway"]
		var peak := 0
		var frames := 0
		while frames<1000:
			if north.dormant or timing=="cold" or (flying and timing!="midway"): break
			if timing=="loading" and north.loading: break
			if timing in ["partial","midway"] and north.sites.size()==3 and not north.pending.is_empty(): break
			var before: int = north.sites.size()
			var clock := Time.get_ticks_usec()
			north.prepare_step(game.island)
			peak = maxi(peak,Time.get_ticks_usec()-clock)
			assert(not north.visible and north.sites.size()-before<=1)
			frames += 1
			await process_frame
		assert(frames<1000)
		if timing=="loading": assert(north.loading and north.loading_castings)
		if timing=="partial": assert(north.sites.size()==3 and not north.pending.is_empty())
		if timing=="ready": assert(north.dormant and not north.loading)
		var start := Time.get_ticks_usec()
		if flying:
			await fly(game,timing)
		else:
			north.enter(game)
		var elapsed := Time.get_ticks_usec()-start
		assert(north.dormant and not north.loading and north.sites.size()==10)
		assert(not north.loading_castings and Library.north_loaded and not Library.misses)
		assert(north.previous_build.size()==10 and north.dormant.groups.size()==61)
		var count: int = north.get_child_count()
		game.state.north.fill(3)
		game.state.shafts[4] = 1.234
		north.sync(game.state)
		north.build(game.island)
		assert(north.get_child_count()==count)
		var snapshot := [count,north.batches.size()]
		for site in north.sites:
			snapshot.append(site.hub.transform)
			for gear in site.chain: snapshot.append(gear.transform)
		if timing=="cold": reference = snapshot
		assert(snapshot==reference)
		if not flying: print(timing," preparation frames ",frames," peak us ",peak," map entry us ",elapsed)
		game.free()
		await process_frame
	print("PASS: skyline preparation")
	quit()
