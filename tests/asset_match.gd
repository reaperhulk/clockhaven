extends SceneTree
## Compare the shipped mesh buffers to fresh generator output, before
## lighting, occlusion or a distant camera can mask a mismatch.
const Library = preload("res://wheel_library.gd")

func _initialize():
	call_deferred("run")

func run():
	Library.mode = Library.Mode.RECORD
	var game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	game.set_meta("bake",true)
	root.add_child(game)
	game.set_process(false)
	game.north.build(game.island,true)
	var parts := 0
	for key in Library.inventory:
		var generated: ArrayMesh = Library.inventory[key]
		var stored: ArrayMesh = load(Library.DIR+key+".res")
		assert(stored and generated!=stored,key)
		assert(stored.get_surface_count()==generated.get_surface_count(),key)
		for i in generated.get_surface_count():
			assert(stored.surface_get_primitive_type(i)==generated.surface_get_primitive_type(i),key)
			assert(stored.surface_get_arrays(i)==generated.surface_get_arrays(i),key)
		if key.begins_with("part_"): parts += 1
	assert(parts==22 and Library.inventory.size()>parts)
	print("PASS: casting buffers match | ",parts," fixed parts, ",Library.inventory.size()," meshes")
	quit()
