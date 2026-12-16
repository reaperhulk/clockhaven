extends "res://tests/bench.gd"

func view(title: String, center: Vector3, size: float, turn: float):
	game.automatic = false
	game.zoom = size
	game.yaw = turn
	game.pitch = .73
	game.focus = center
	game.update_camera()
	game._process(.01)
	await photo(title)

func run():
	assert(output and DisplayServer.get_name()!="headless")
	DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game.state.muted = true
	game._process(.016)
	game.hud.hide()
	await photo("opening")
	await view("wide",Vector3(0,.2,0),14,.7)
	preload("res://benchmark.gd").prepare_stage(game,"complete")
	await view("restored",Vector3(0,1,2),20,.23)
	await view("gallery",Vector3(5,-1,7),9.5,.23)
	print("PASS: street lighting")
	quit()
