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
	# Equal wheel sizes share the frame. Different striking schedules
	# require distinct face cams and independently driven joints.
	var sites = game.north.sites
	for i in [2,6]:
		var a = sites[i].works
		var b = sites[i+2].works
		assert(a.frame.get_child(0).mesh==b.frame.get_child(0).mesh)
		assert(a.rotor!=b.rotor and a.stations!=b.stations)
		assert(a.rotor.get_child(1).get_child(0).mesh!=b.rotor.get_child(1).get_child(0).mesh)
	assert(sites[1].weight!=sites[3].weight and sites[1].weight.mesh==sites[3].weight.mesh)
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
	assert(parts==51 and Library.inventory.size()>parts)
	print("PASS: casting buffers match | ",parts," fixed parts, ",Library.inventory.size()," meshes")
	quit()
