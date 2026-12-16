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
	var profiles: Dictionary = load(Library.CITY).get_meta("profiles")
	assert(profiles.size()==Library.inventory.size())
	for key in Library.inventory: assert(profiles.has(key),key)
	var later: Dictionary = load(Library.NORTH).get_meta("profiles")
	for key in later: assert(not profiles.has(key),key)
	profiles.merge(later)
	game.north.build(game.island,true)
	assert(profiles.size()==Library.inventory.size())
	# Equal wheel sizes share the frame. Different striking schedules
	# require distinct face cams and independently driven joints.
	var sites = game.north.sites
	for i in [2,6]:
		var a = sites[i].works
		var b = sites[i+2].works
		assert(a.frame.get_child(0).mesh==b.frame.get_child(0).mesh)
		assert(a.rotor!=b.rotor and a.stations!=b.stations)
		assert(a.rotor.get_child(1).get_child(0).mesh!=b.rotor.get_child(1).get_child(0).mesh)
	assert(sites[1].slider!=sites[3].slider and sites[1].slider.get_child(0).mesh==sites[3].slider.get_child(0).mesh)
	assert(sites[0].rim!=sites[3].rim and sites[0].rim.mesh==sites[3].rim.mesh)
	assert(sites[1].weight!=sites[3].weight and sites[1].weight.mesh==sites[3].weight.mesh)
	# Shared castings must not couple the motion of separate mechanisms.
	var line = sites[3].tram
	assert(line.loads[0]!=line.loads[1])
	assert(line.loads[0].get_child(0).mesh==line.loads[1].get_child(0).mesh)
	assert(line.driver.get_child(0).mesh==sites[4].tram.driver.get_child(0).mesh)
	assert(line.follower.get_child(0).mesh!=sites[4].tram.follower.get_child(0).mesh)
	var a = sites[1].works
	var b = sites[3].works
	assert(a.slide!=b.slide and a.slide.get_child(0).mesh==b.slide.get_child(0).mesh)
	assert(a.frame.get_child(0).mesh!=b.frame.get_child(0).mesh)
	assert(a.slide.get_child(0).mesh!=sites[7].works.slide.get_child(0).mesh)
	for bank in sites[7].works.banks:
		assert(a.banks[0]!=bank and a.banks[0].get_child(0).mesh==bank.get_child(0).mesh)
	assert(a.banks[0].get_child(0).mesh!=b.banks[0].get_child(0).mesh)
	var parts := 0
	var lamps := 0
	for key in Library.inventory:
		var generated: ArrayMesh = Library.inventory[key]
		var stored: ArrayMesh = profiles[key]
		compare_mesh(generated,stored,key)
		assert(generated.has_meta("glass")==stored.has_meta("glass"),key)
		if generated.has_meta("glass"):
			lamps += 1
			compare_mesh(generated.get_meta("glass"),stored.get_meta("glass"),key)
			for field in ["glass_color","glass_first"]:
				assert(generated.get_meta(field)==stored.get_meta(field),key)
		if key.begins_with("part_"): parts += 1
	var lens: ArrayMesh = profiles["part_orrery_reader"]
	assert(lens.has_meta("glass") and lens.get_meta("glass_color")=="54ebed")
	assert(lamps==20 and parts==92 and Library.inventory.size()>parts)
	print("PASS: casting buffers match | ",parts," fixed parts, ",lamps," glass batches, ",Library.inventory.size()," meshes")
	quit()

func compare_mesh(generated: ArrayMesh, stored: ArrayMesh, key: String):
	assert(stored and generated!=stored,key)
	assert(stored.get_surface_count()==generated.get_surface_count(),key)
	for i in generated.get_surface_count():
		assert(stored.surface_get_primitive_type(i)==generated.surface_get_primitive_type(i),key)
		assert(stored.surface_get_arrays(i)==generated.surface_get_arrays(i),key)
