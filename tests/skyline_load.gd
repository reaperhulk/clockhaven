extends SceneTree
## Open the map at each handoff and verify every hub and idler transform.
const Library = preload("res://wheel_library.gd")

func _initialize():
	call_deferred("run")

func run():
	var reference := []
	for timing in ["cold","exit","loading","partial","ready"]:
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
		var peak := 0
		var frames := 0
		while frames<1000:
			if north.dormant or timing=="cold": break
			if timing=="loading" and north.loading: break
			if timing=="partial" and north.sites.size()==3 and not north.pending.is_empty(): break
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
		print(timing," preparation frames ",frames," peak us ",peak," map entry us ",elapsed)
		game.free()
		await process_frame
	print("PASS: skyline preparation")
	quit()
