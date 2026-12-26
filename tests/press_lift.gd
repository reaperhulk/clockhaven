extends "res://tests/bench.gd"
## Inspect the first press from funding to the seated roof.

# Use actual chord distances, including the flat between adjacent
# bore vertices. Vertex radii alone overstate a moving part's clearance.
func extent(mesh: Mesh) -> Vector2:
	var faces := mesh.get_faces()
	var result := Vector2(INF,0)
	for i in faces.size():
		var a := Vector2(faces[i].x,faces[i].z)
		var other := faces[i+1 if i%3!=2 else i-2]
		var b := Vector2(other.x,other.z)
		var chord := Geometry2D.get_closest_point_to_segment(Vector2.ZERO,a,b)
		result.x = minf(result.x,chord.length())
		result.y = maxf(result.y,a.length())
	return result

func seat_gap(city,id: int) -> float:
	var support := extent(city.takeoffs[id].support.mesh)
	var worst := 0.
	for node in city.sites[id].get_children():
		if not node.has_meta("rise"): continue
		var part: MeshInstance3D = node if node is MeshInstance3D else node.get_child(0)
		for v in node.transform*part.mesh.get_faces():
			worst = maxf(worst,Vector2(v.x,v.z).length())
	assert(worst>1.)
	return support.x-worst

func clearance(city,id: int,hoist):
	var gap := seat_gap(city,id)
	var rotor := extent(hoist.hand_mesh)
	var bearing := INF
	var pin := 0.
	var faces: PackedVector3Array = hoist.scale_mesh.get_faces()
	for i in faces.size():
		var a := Vector2(faces[i].x,faces[i].z)
		var other := faces[i+1 if i%3!=2 else i-2]
		var b := Vector2(other.x,other.z)
		if a.length()<.2: pin = maxf(pin,a.length())
		else: bearing = minf(bearing,Geometry2D.get_closest_point_to_segment(Vector2.ZERO,a,b).length())
	print("Lift ",id," clearance | seat ",gap," | bearing ",bearing-rotor.y," | pin ",rotor.x-pin)
	assert(gap>.005 and bearing-rotor.y>.01 and rotor.x-pin>.005)

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game.automatic = false
	game.hud.hide()
	var s = game.state
	var city = game.island
	s.muted = true
	s.levels = [2,0,0,0]
	s.brass = 100.
	assert(s.buy(1))
	city.populate(s)
	await inspect_lift(1,city.press,"press")
	s.levels = [3,2,0,0]
	s.projects[0] = 3
	s.brass = 10000.
	assert(s.buy(2))
	city.populate(s)
	assert(seat_gap(city,2)>.005)
	print("PASS: press lift")
	quit()

func inspect_lift(id: int,hoist,label: String):
	var s = game.state
	var city = game.island
	game.zoom = 5.3
	game.focus = s.PLOTS[id]+Vector3.UP*1.25
	game.pitch = .65
	game.yaw = .19
	game.update_camera()
	if output: DirAccess.make_dir_recursive_absolute(output)
	clearance(city,id,hoist)
	var samples := 0
	var error := 0.
	var shot := 0
	var marks := [34,41,46,52,59,64,69,75,86,98]
	for step in 1800:
		game._process(1./60.)
		if not s.jobs.has(id): break
		if hoist.hand.is_visible_in_tree():
			var marker: Vector3 = hoist.hand.global_basis.z.normalized()
			var drive: Vector3 = city.cranks[id].global_basis.z.normalized()
			error = maxf(error,marker.angle_to(drive))
			samples += 1
			var top: float = hoist.register.to_global(Vector3.UP*hoist.scale_mesh.get_aabb().end.y).y
			for part in city.sites[id].get_children():
				if part.visible and part.has_meta("tier"):
					var low: float = part.global_position.y-part.scale.y*part.mesh.height/2
					assert(top<low)
		if shot<marks.size() and s.progress(id)*100>=marks[shot]:
			await photo(label+"-%d"%marks[shot])
			shot += 1
	assert(shot==marks.size() and s.levels[id]==1)
	print(label," motion | ",samples," steps | peak phase error ",error)
	assert(samples>100 and error<.00001 and not is_instance_valid(hoist.register))
	await photo(label+"-done")
	# Reloading after the roof closes must not resurrect a hidden
	# indicator or require another draw for the finished casing.
	if output:
		var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		city.populate(s,id)
		game._process(0.)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var loaded := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		print(label," completed draws | live ",draws," | reloaded ",loaded)
		assert(not is_instance_valid(hoist.register) and draws==loaded)
