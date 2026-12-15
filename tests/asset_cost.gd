extends SceneTree
## Run in a fresh process for each strategy to avoid ResourceLoader reuse.
const Library = preload("res://wheel_library.gd")
const Bench = preload("res://benchmark.gd")
var result := {}
var clock: int
var memory: int

func _initialize():
	call_deferred("run")

func measure(stage: String):
	var now := Time.get_ticks_usec()
	result[stage] = {"ms":(now-clock)*0.001,"MiB":(OS.get_static_memory_usage()-memory)/1048576.0,
		"hits":Library.hits,"generated":Library.misses,"parts":Library.part_requests}
	clock = now

# Classify outside the timing window. Record all steps, including
# repeated visits while the skyline loads on another thread.
func next_step(north) -> String:
	if not north.source: return "skyline"
	if north.sites.size()==north.N.NAMES.size(): return "submit"
	if north.pending.is_empty(): return "foundation"
	var site: Dictionary = north.pending
	if site.tram and not site.tram.root: return "tram"
	if site.works and not site.works.root: return north.N.PLAN[north.sites.size()][2]
	return "tower"

func run():
	var mode := OS.get_cmdline_user_args()[0]
	Library.mode = Library.Mode[mode]
	memory = OS.get_static_memory_usage()
	clock = Time.get_ticks_usec()
	var game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game.state.muted = true
	game._process(0.01)
	measure("open")
	if "--opening" in OS.get_cmdline_user_args():
		# Headless benchmarks normally skip background preparation.
		# Run the same step after each simulated tick, excluding sleep.
		var ticks := PackedInt64Array()
		var ready := 0
		var prep := 0
		var steps := {}
		for frame in 180:
			await process_frame
			var step := "" if game.north.dormant else next_step(game.north)
			var start := Time.get_ticks_usec()
			game._process(1.0/60)
			if not game.north.dormant:
				var before := Time.get_ticks_usec()
				game.north.prepare_step(game.island)
				var end := Time.get_ticks_usec()
				prep += end-before
				ticks.append(end-start)
				if not steps.has(step): steps[step] = []
				steps[step].append(end-before)
			else:
				ticks.append(Time.get_ticks_usec()-start)
			if not ready and game.north.dormant: ready = frame+1
		assert(ready>0 and not game.north.visible)
		ticks.sort()
		result["opening"] = {"steps":steps,"prep":prep,"median":(ticks[89]+ticks[90])*0.5,"p95":ticks[170],"peak":ticks[-1],
			"ready":ready,"hits":Library.hits,"generated":Library.misses,"parts":Library.part_requests}
		print("COST ",mode," ",JSON.stringify(result))
		quit()
		return
	game.state.levels = [1,0,0,0]
	game.island.populate(game.state,0)
	measure("mill")
	Bench.prepare_stage(game,"construction")
	measure("districts")
	Bench.prepare_stage(game,"complete")
	measure("sun")
	Bench.prepare_stage(game,"northreach")
	measure("map")
	for i in 180: game._process(1.0/60)
	measure("updates")
	print("COST ",mode," ",JSON.stringify(result))
	quit()
