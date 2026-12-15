extends "res://tests/bench.gd"
## Track a real drag through the magnetic boundary and follow the powered
## shaft under the rotating building ring, including the last retraction.
var smallest := INF
var fastest := 0.0
var views := 0

func drag_to_bed(id: int, funded: bool):
	var city = game.island
	var s = game.state
	s.brass = s.cost(id) if funded else 0
	var src: Vector2 = game.screen_point(game.bench_source())
	var grip := src+Vector2(12,6)
	var target: Vector2 = game.screen_point(game.mount_point(id))
	var step := grip.distance_to(target)/60
	var previous := src
	button(grip,true)
	assert(game.placing)
	for i in range(1,61):
		var p := grip.lerp(target,i/60.0)
		move(p)
		var point: Vector2 = game.screen_point(city.loose.global_position)
		var speed := point.distance_to(previous)/step
		fastest = maxf(fastest,speed)
		assert(speed<1.9, "Unexpected jump at %d step %d, %.2fx pointer travel"%[id,i,speed])
		previous = point
		if game.mount_at(p)==id:
			assert(city.loose.global_position.distance_to(game.mount_point(id))<0.0001)
	views += 1
	var preview: Vector3 = city.loose.global_position
	button(target,false)
	var insert: Node3D = city.mounts[id][1]
	assert(insert.is_visible_in_tree() and insert.global_position.distance_to(preview)<0.0001)
	if not funded:
		assert(s.workshop_order==id)
		game.uncouple()
		return
	assert(s.jobs.has(id) and s.jobs[id].prefit)

func check_feed(id: int):
	var city = game.island
	var s = game.state
	var shaft: Node3D = city.feeds[id][0]
	var shell := shaft.get_child(0) as MeshInstance3D
	var radius := 0.0
	for v in shell.transform*shell.mesh.get_faces():
		radius = maxf(radius,Vector2(v.x,v.y).length())
	assert(radius>0.08)
	var top := shaft.position.y+radius
	var bottom := shaft.position.y-radius
	assert(bottom>0.021 and top<city.PLINTH_HEIGHT)
	# Check the actual cast profile, including the chords between
	# bore vertices. A radius measured at the vertices alone is optimistic.
	var journal: MeshInstance3D = city.mounts[id][2]
	var bore := INF
	var journal_inner := INF
	var faces := journal.mesh.get_faces()
	for i in faces.size():
		var v := faces[i]
		var w := faces[i+1 if i%3!=2 else i-2]
		var chord := Geometry2D.get_closest_point_to_segment(Vector2.ZERO,Vector2(v.x,v.z),Vector2(w.x,w.z))
		bore = minf(bore,chord.length())
		var offset: Vector3 = journal.to_global(v)-s.PLOTS[id]
		journal_inner = minf(journal_inner,offset.dot((city.Transmission.PLOTS[3]-s.PLOTS[id]).normalized()))
		assert(offset.y<city.LID_BOTTOM or offset.slide(Vector3.UP).length()>city.WELL_RADIUS)
	assert(bore>radius+0.004)
	# Measure the swept bed radius against the inner chords of the lock.
	var bed: Node3D = city.mounts[id][0]
	var lock: Node3D = city.mounts[id][3]
	var swept := 0.0
	for item in bed.find_children("*","MeshInstance3D",true,false):
		for v in (bed.global_transform.affine_inverse()*item.global_transform)*item.mesh.get_faces():
			swept = maxf(swept,Vector2(v.x,v.z).length())
	var inside := INF
	var highest := 0.0
	for item in lock.find_children("*","MeshInstance3D",true,false):
		var profile: PackedVector3Array = (lock.global_transform.affine_inverse()*item.global_transform)*item.mesh.get_faces()
		for i in profile.size():
			var v := profile[i]
			var w := profile[i+1 if i%3!=2 else i-2]
			var chord := Geometry2D.get_closest_point_to_segment(Vector2.ZERO,Vector2(v.x,v.z),Vector2(w.x,w.z))
			inside = minf(inside,chord.length())
			highest = maxf(highest,v.y)
			assert(Vector2(v.x,v.z).length()<minf(journal_inner,city.BEARING_RADIUS)-0.01)
	assert(swept>0.64 and inside>swept+0.004)
	assert(is_equal_approx(highest,city.LOCK_FACE) and highest<city.LID_BOTTOM-0.01)
	var insert: Node3D = city.mounts[id][1]
	var peak := 0.0
	for item in insert.find_children("*","MeshInstance3D",true,false):
		for v in (insert.global_transform.affine_inverse()*item.global_transform)*item.mesh.get_faces():
			peak = maxf(peak,v.y)
	assert(city.WELL_RADIUS*cos(PI/12)>city.BEARING_RADIUS)
	var closed := 0
	var count := 0
	var frames := 0
	var supported := 0
	while s.jobs.has(id):
		frames += 1
		assert(frames<3000)
		game._process(1.0/30)
		if not s.jobs.has(id): break
		var collar := city.sites[id].get_node_or_null("SocketCollar") as Node3D
		if collar and collar.get_child(0).visible:
			assert(insert.is_visible_in_tree())
			assert(insert.to_global(Vector3.UP*peak).y<city.LID_BOTTOM-0.01)
			closed += 1
		# Check the sill and the highest roof tier before any hardware
		# starts opening. The press only deploys on a full-height wall.
		var height := 0.3
		var roof_top := 0.0
		for part in city.sites[id].get_children():
			if not part.visible: continue
			if part.has_meta("rise"):
				var half: float = part.scale.y*part.get_meta("rise")/2
				assert(absf(part.position.y-half-0.30)<0.00001)
				height = part.position.y+half
			elif part.has_meta("tier"):
				var half: float = part.scale.y*part.mesh.height/2
				assert(part.position.y-half>=height)
				roof_top = maxf(roof_top,part.position.y+half)
		if id==1 and city.press.frame.visible:
			assert(height>1.63)
			var press = city.press
			var mount: Transform3D = press.frame.transform
			var anchor: Vector3 = mount*(Vector3.UP*press.BASE)
			assert(absf(anchor.y-press.BASE)<0.00001)
			assert(mount.basis.get_scale().is_equal_approx(Vector3.ONE*press.frame.scale.y))
			assert(press.riser.global_position.distance_to(press.cross.global_position)<0.00001)
			var center: Vector3 = press.frame.to_local(press.riser.global_position)
			assert(absf((mount*(center-Vector3.BACK*press.POST)).z-press.WALL)<0.00001)
		var yoke: Node3D = city.works_carrier.get_parent() if id==1 else city.jack_nut.get_parent().get_parent()
		if yoke.visible:
			assert(absf(roof_top-yoke.position.y)<0.00001)
			supported += 1
		var ring: Node3D = city.cranks[id]
		if shaft.visible and ring.visible:
			var hoop := ring.get_child(0) as MeshInstance3D
			var low := hoop.to_global(hoop.get_aabb().position).y
			var race := ring.get_node("ThrustRace") as MeshInstance3D
			var bounds := race.get_aabb()
			assert(absf(race.to_global(bounds.end).y-low)<0.00001)
			assert(absf(race.to_global(bounds.position).y-city.SHOE_Y)<0.00001)
			var aim: Vector3 = (s.PLOTS[3]-s.PLOTS[id]).normalized()
			assert(race.global_basis.z.dot(aim)>0.99999)
			assert(top<city.SHOE_Y-0.01)
			smallest = minf(smallest,low-top)
			assert(low-top>0.01)
			count += 1
	assert(closed>=3 and supported>=5)
	assert(count>100 and s.levels[id]==1)

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [2,0,0,0]
	for id in [1,2]:
		if id==2:
			s.levels = [3,2,0,0]
			s.projects[0] = 3
		game.island.populate(s)
		game.act("home")
		game._process(0)
		for angle in [0.0,-0.35,0.35]:
			game.yaw = angle
			game.update_camera()
			drag_to_bed(id,false)
		drag_to_bed(id,true)
		check_feed(id)
	print("PASS: bearing approach | ",views," drops | peak ",fastest,"x pointer | clearance ",smallest)
	quit()
