extends SceneTree

func _initialize():
	call_deferred("measure")

func measure():
	var game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	await preload("res://benchmark.gd").measure(game,8,20)
