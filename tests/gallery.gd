extends SceneTree
## Repeatable lighting comparisons. Lock pose, sun, camera and gear phase.
const Bench = preload("res://benchmark.gd")
var game
const Library = preload("res://wheel_library.gd")
var traced := false
var probe := PackedStringArray()
var folder := OS.get_environment("CAPTURE_DIR")

func _initialize():
	call_deferred("run")

func plate(name: String):
	if "--collars" in OS.get_cmdline_user_args() and not (name.begins_with("lift-") or name=="tower-Crown"):
		return
	if traced or (probe and name!=probe[0]): return
	game.update_camera()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if probe:
		var px := Vector2(int(probe[1])+0.5,int(probe[2])+0.5)
		assert(root.get_visible_rect().has_point(px))
		trace_pixel(px)
		probe.clear()
		traced = true
		return
	var frame := root.get_texture().get_image()
	assert(frame.save_png(folder.path_join(name+".png"))==OK)
	if OS.get_cmdline_user_args() and not "--quick" in OS.get_cmdline_user_args():
		var samples := PackedFloat64Array()
		for i in 12:
			var start := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			samples.append((Time.get_ticks_usec()-start)/1000.0)
		samples.sort()
		print(name," median render ",samples[6]," ms")
	print(name," ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," draws")

func run():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--probe="):
			probe = arg.trim_prefix("--probe=").split(",")
			assert(probe.size()==3 and probe[1].is_valid_int() and probe[2].is_valid_int())
	if not probe: DirAccess.make_dir_recursive_absolute(folder)
	if OS.get_cmdline_user_args(): Library.mode = Library.Mode[OS.get_cmdline_user_args()[0]]
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game.hud.hide()
	game.state.muted = true
	game._process(0.1)
	await plate("starter")
	game.state.levels = [3,2,0,0]
	game.island.populate(game.state)
	game._process(3)
	game.automatic = false
	game.focus = game.state.PLOTS[1]+Vector3.UP*1.6
	game.pitch = 0.72
	game.yaw = -0.22
	game.zoom = 6.1
	await plate("works")
	game.focus = Vector3(0,0.5,3)
	game.pitch = 1.02
	game.yaw = 0.12
	game.zoom = 3.8
	await plate("teeth")
	game.act("home")
	Bench.prepare_stage(game,"construction")
	Bench.prepare_stage(game,"complete")
	game.act("home")
	game._process(4)
	await plate("kingdom")
	game.fly_to(5)
	game.flight.custom_step(3)
	game._process(0)
	await plate("sun")
	Bench.prepare_stage(game,"northreach")
	await plate("north")
	if "--north" in OS.get_cmdline_user_args() or "--collars" in OS.get_cmdline_user_args():
		var map = game.north
		game.stop_flight()
		game.automatic = false
		for i in range(1,map.sites.size()):
			var site: Dictionary = map.sites[i]
			game.focus = site.works.root.global_position+Vector3.UP*1.1
			game.zoom = 6.3
			game.pitch = 0.55
			game.yaw = site.works.angle+0.23
			game._process(0.21)
			await plate("hall-"+map.N.NAMES[i])
			game.focus = site.tower.global_position+Vector3.UP*site.height*0.6
			game.zoom = site.height+4.0
			game._process(0.21)
			await plate("tower-"+map.N.NAMES[i])
		if "--collars" in OS.get_cmdline_user_args():
			await inspect_lifts(map)
	assert(not probe,"No matching gallery pose")
	print("PASS: gallery")
	quit()

# Inspect even optional counterweights. Freeze the gears, then sample
# both ends of each guide and the midpoint from different azimuths.
func inspect_lifts(map):
	for i in map.sites.size():
		var site: Dictionary = map.sites[i]
		var band: MeshInstance3D = map.collar if i==0 else site.weight
		if not band: continue
		var high: float = map.UPPER if i==0 else site.height-0.87
		var saved := band.position.y
		var shown := band.visible
		band.show()
		game.zoom = 3.8
		game.pitch = 0.5
		for step in 3:
			band.position.y = lerpf(map.LOWER,high,step*0.5)
			game.focus = band.global_position
			game.yaw = -PI/2+0.09*(step-1)
			await plate("lift-%02d-%d"%[i,step])
		band.position.y = saved
		band.visible = shown

# Candidate surfaces, including backfaces, in depth order. Read raw
# render buffers to avoid the vertex snapping in Mesh.get_faces().
func trace_pixel(pixel: Vector2):
	var origin: Vector3 = game.camera.project_ray_origin(pixel)
	var direction: Vector3 = game.camera.project_ray_normal(pixel)
	var hits := []
	for part in game.find_children("*","MeshInstance3D",true,false):
		if not part.is_visible_in_tree() or not part.mesh is ArrayMesh: continue
		var inv: Transform3D = part.global_transform.affine_inverse()
		var p := inv*origin
		var v := inv.basis*direction
		if not part.get_aabb().intersects_ray(p,v): continue
		var mesh: ArrayMesh = part.mesh
		for surface in mesh.get_surface_count():
			if mesh.surface_get_primitive_type(surface)!=Mesh.PRIMITIVE_TRIANGLES: continue
			var arrays := mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices = arrays[Mesh.ARRAY_INDEX]
			for k in range(0,indices.size() if indices else points.size(),3):
				var a := points[indices[k] if indices else k]
				var b := points[indices[k+1] if indices else k+1]
				var c := points[indices[k+2] if indices else k+2]
				var hit = Geometry3D.ray_intersects_triangle(p,v,a,b,c)
				if hit!=null:
					hits.append([origin.distance_to(part.global_transform*hit),mesh.resource_path,part.get_path(),surface,k/3,hit])
	hits.sort_custom(func(a,b): return a[0]<b[0])
	for hit in hits: print("PIXEL ",pixel," ",hit)
