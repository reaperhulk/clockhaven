extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game.north.show()
	game.north.build(game.island,true)
	var scene := PackedScene.new()
	var layers: Node = game.north.dormant
	for layer in layers.get_children(): layer.owner = layers
	if scene.pack(layers)!=OK or ResourceSaver.save(scene,layers.CACHE,ResourceSaver.FLAG_COMPRESS)!=OK:
		quit(1)
		return
	print("PASS: frozen kingdom ",layers.get_child_count()," layers")
	quit()
