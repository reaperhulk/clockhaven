extends SceneTree
## Isolate the main gameplay callback from drawing and presentation waits.
const Benchmark = preload("res://benchmark.gd")
const WARMUP := 100
const FRAMES := 600
const STEP := 1.0/120

func _initialize():
	call_deferred("measure")

func measure():
	var game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game.state.muted = true
	var report := {}
	for stage in ["start","construction","complete"]:
		Benchmark.prepare_stage(game,stage)
		for i in WARMUP: game._process(STEP)
		var samples := PackedInt64Array()
		samples.resize(FRAMES)
		for i in FRAMES:
			await process_frame
			var start := Time.get_ticks_usec()
			game._process(STEP)
			samples[i] = Time.get_ticks_usec()-start
		report[stage] = samples
		var sorted := samples.duplicate()
		sorted.sort()
		print(stage," update in us | median ",sorted[FRAMES/2]," p95 ",sorted[FRAMES*95/100-1]," | active ",game.state.jobs.keys())
	var output := OS.get_environment("CAPTURE_DIR")
	if output:
		var file := FileAccess.open(output.path_join("updates_us.json"),FileAccess.WRITE)
		if not file:
			printerr("Cannot write timing report to ",output)
			quit(1)
			return
		file.store_string(JSON.stringify(report))
	quit()
