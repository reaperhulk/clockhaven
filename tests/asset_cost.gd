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
		"hits":Library.hits,"generated":Library.misses}
	clock = now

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
