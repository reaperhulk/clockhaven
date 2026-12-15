extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	const Library = preload("res://wheel_library.gd")
	const NightSky = preload("res://sky.gd")
	if ResourceSaver.save(NightSky.generate(),NightSky.CACHE,ResourceSaver.FLAG_COMPRESS)!=OK:
		quit(1)
		return
	Library.mode = Library.Mode.RECORD
	var game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	game.set_meta("bake",true)
	root.add_child(game)
	game.set_process(false)
	var city := Library.inventory.duplicate()
	game.north.show()
	game.north.build(game.island,true)
	var lots := PackedScene.new()
	var blocks = game.streets
	for block in blocks.get_children():
		block.owner = blocks
		for part in block.get_children(): part.owner = blocks
	if lots.pack(blocks)!=OK or ResourceSaver.save(lots,blocks.CACHE,ResourceSaver.FLAG_COMPRESS)!=OK:
		quit(1)
		return
	var scene := PackedScene.new()
	var layers: Node = game.north.dormant
	for layer in layers.get_children(): layer.owner = layers
	if scene.pack(layers)!=OK or ResourceSaver.save(scene,layers.CACHE,ResourceSaver.FLAG_COMPRESS)!=OK:
		quit(1)
		return
	if Library.write(city,"--compare" in OS.get_cmdline_user_args())!=OK:
		quit(1)
		return
	print("PASS: frozen kingdom ",layers.get_child_count()," layers")
	quit()
