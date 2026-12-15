extends "res://tests/bench.gd"
## Exercise both roof targets and every fitted wheel through each lift.
var site := 0

func grip(angle: float) -> Vector2:
	return game.screen_point(game.socket_face(site)+Vector3.BACK.rotated(Vector3.UP,-angle)*0.44)

func check_spindles(height: float):
	var city = game.island
	var axles: Array = [city.spindle_axle] if site==0 else city.works_axles
	for axle in axles:
		var half: float = axle.mesh.height*axle.scale.y/2
		assert(absf(axle.position.y-half)<0.00001)
		assert(absf(axle.position.y+half-height)<0.00001)

func check_stack(count: int, pending: bool):
	check_miter()
	var city = game.island
	var s = game.state
	var fraction: float = s.seated[site]/s.seat_limit(site) if pending else (s.progress(site)/s.SEAT_LIMIT if s.jobs.has(site) else 1.0)
	check_spindles(0.12+city.MILL_STEP*(count-1+smoothstep(0,1,fraction)))
	for i in 4:
		var wheel: MeshInstance3D = city.mill_wheels[i] if site==0 else city.works_pairs[i][0]
		assert(wheel.is_visible_in_tree()==(i<count))
		if site==1: assert(city.works_pairs[i][1].is_visible_in_tree()==(i<count))
		if i>=count: continue
		var offsets: Array = s.mill_offsets if site==0 else s.works_offsets
		var turn: float = s.seated[site] if pending and i==count-1 else s.output_angle+offsets[i]
		assert(absf(angle_difference(-turn,wheel.global_rotation.y))<0.00001)
		if site==1:
			var follower: MeshInstance3D = city.works_pairs[i][1]
			var delta := follower.global_position-wheel.global_position
			assert(absf(delta.length()-0.46*36/16)<0.00001 and absf(delta.y)<0.00001)
			var axis := atan2(delta.x,delta.z)
			var phase := (axis+turn)*16+(axis+PI-follower.global_rotation.y)*20
			assert(absf(wrapf(phase-PI,-PI,PI))<0.0001)
			assert(follower.mesh.get_aabb().size.y+0.03<city.MILL_STEP)
		var bounds: AABB = wheel.mesh.get_aabb()
		assert(wheel.global_position.distance_to(city.roof_socket(site,i+1))<0.0001)
		assert(wheel.global_basis.get_scale().is_equal_approx(Vector3.ONE))
		assert(bounds.size.y+0.03<city.MILL_STEP)
		assert(bounds.position.y+wheel.position.y>0.04)

func check_bore(wheel: MeshInstance3D):
	# Check the innermost edge for a full turn relative to the axle.
	var radius := INF
	var points := wheel.mesh.get_faces()
	for i in range(0,points.size(),3):
		for j in 3:
			var a := points[i+j].slide(Vector3.UP)
			var b := points[i+(j+1)%3].slide(Vector3.UP)
			var nearest := Geometry3D.get_closest_point_to_segment(Vector3.ZERO,a,b)
			radius = minf(radius,nearest.length())
	print("Bore ",radius)
	assert(radius>=game.island.ROOF_SHAFT and radius-game.island.ROOF_SHAFT<0.0001)

# Sweep the last part of the drop from both sides, including grazing
# angles. Tooth faces may share a plane only after the bores line up.
func check_pair_entry(level: int):
	var city = game.island
	var target: Vector3 = game.mount_point(1)
	var count := 0
	var aligned := 0
	var least := INF
	for pitch in [0.28,0.68,1.05,1.30]:
		for j in 12:
			game.yaw = TAU*j/12
			game.pitch = pitch
			game.update_camera()
			var dest: Vector2 = game.screen_point(target)
			game.start = game.screen_point(game.bench_source())
			game.placing = true
			for side in 8:
				for i in range(36,76):
					game.update_drag(dest+Vector2.from_angle(side*PI/4)*i*0.2)
					if not city.roof_mate.visible or city.roof_mate.scale.y<1: continue
					var delta: Vector3 = city.loose.position-target
					if delta.slide(Vector3.UP).length()<0.00001:
						aligned += 1
						continue
					var d: Vector3 = city.loose.position-city.roof_mate.global_position
					if d.slide(Vector3.UP).length()>1.151: continue
					least = minf(least,d.y)
					assert(d.y>0.15)
					count += 1
			game.abort_drag()
			assert(not city.roof_mate.visible)
	assert(count>100 and aligned>100)
	print("Brassworks level ",level," | ",count," lateral poses | minimum height ",least)
	game.act("home")
	# Retracing a drag must fold the same geometry back onto its foot.
	var source: Vector2 = game.screen_point(game.bench_source())
	var end: Vector2 = game.screen_point(target)
	var sizes := []
	var base: float = city.works_pairs[level-1][1].mesh.get_aabb().position.y
	button(source,true)
	for i in 121:
		var step := mini(i,120-i)
		move(source.lerp(end,step/60.0))
		var mate: MeshInstance3D = city.roof_mate
		var size := mate.scale.y if mate.visible else 0.0
		if i<=60: sizes.append(size)
		else: assert(is_equal_approx(size,sizes[step]))
		if not mate.visible: continue
		var sole: float = mate.position.y+size*base
		assert(absf(sole-city.works_pairs[level-1][1].position.y-base)<0.00001)
	assert(sizes.front()==0 and sizes.back()==1)
	assert(sizes.filter(func(x): return x>0 and x<1).size()>5)
	button(source,false)
	assert(not city.roof_mate.visible and game.state.workshop_order<0)

func test_level(level: int):
	var s = game.state
	var city = game.island
	s.brass = 0
	game.act("home")
	game._process(0)
	if site==1 and level in [1,4]: check_pair_entry(level)
	var initial: float = 0.12+(level-1)*city.MILL_STEP
	check_spindles(initial)
	await photo(s.NAMES[site]+"-ready-"+str(level))
	var driver: MeshInstance3D = city.mill_wheels[level-1] if site==0 else city.works_pairs[level-1][0]
	if level==1:
		check_bore(driver)
		if site==1: check_bore(city.works_pairs[0][1])
	var src: Vector2 = game.screen_point(game.bench_source())
	var dest: Vector2 = game.screen_point(game.mount_point(site))
	button(src,true)
	move(game.screen_point(s.PLOTS[site]+Vector3.UP*1.2))
	game._process(0.31)
	assert(city.loose.global_position.distance_to(city.roof_socket(site,level))<0.0001)
	move(dest)
	assert(game.mount_at(dest)==site and city.loose.visible)
	var preview: Vector3 = city.loose.global_position
	assert(city.loose_wheel[0].mesh==driver.mesh)
	var follower := Transform3D.IDENTITY
	if site==1:
		assert(city.roof_mate.is_visible_in_tree())
		assert(city.roof_mate.mesh==city.works_pairs[level-1][1].mesh)
		follower = city.roof_mate.global_transform
		game._process(0.1)
		assert(follower.is_equal_approx(city.roof_mate.global_transform))
	button(dest,false)
	if site==1:
		assert(not city.roof_mate.visible)
		assert(follower.is_equal_approx(city.works_pairs[level-1][1].global_transform))
	assert(s.workshop_order==site and s.can_seat(site))
	check_spindles(initial)
	assert(preview.distance_to(driver.global_position)<0.0001)
	await photo(s.NAMES[site]+"-planned-"+str(level))
	for j in 16:
		assert(game.hud.target(grip(TAU*j/16))=="seat")
	button(grip(0),true)
	move(grip(0.65))
	var partial: float = initial+city.MILL_STEP*smoothstep(0,s.seat_limit(site),0.65)
	check_spindles(partial)
	move(grip(0.4))
	check_spindles(partial)
	button(grip(0.4),false)
	assert(is_equal_approx(s.seated[site],0.65))
	game.uncouple()
	game._process(0.25)
	check_stack(level,true)
	drag(game.bench_source(),game.mount_point(site))
	button(grip(0.65),true)
	for i in range(1,13): move(grip(0.65+0.13*i))
	assert(is_equal_approx(s.seated[site],s.seat_limit(site)))
	check_stack(level,true)
	await photo(s.NAMES[site]+"-stop-"+str(level))
	s.brass = s.cost(site)-0.00001
	var angle: float = driver.global_rotation.y
	game._process(0.001)
	assert(game.seating==-1 and s.jobs.has(site) and s.seated[site]==0)
	driver = city.mill_wheels[level-1] if site==0 else city.works_pairs[level-1][0]
	assert(absf(angle_difference(angle,driver.global_rotation.y))<0.004)
	assert(preview.distance_to(driver.global_position)<0.0001)
	button(grip(2.21),false)
	var height := preview.y
	for frame in 800:
		if not s.jobs.has(site): break
		game._process(1.0/30)
		check_stack(level,false)
		var next: float = driver.global_position.y
		assert(next>=height-0.0001 and next-height<0.025)
		height = next
	assert(s.levels[site]==level+1)
	await photo(s.NAMES[site]+"-built-"+str(level))

func check_miter():
	var city = game.island
	if not city.mill_box.visible: return
	var vertical: Node3D = city.mill_box.find_child("MillRiser",true,false)
	var driven: Node3D = city.mill_box.find_child("MillCross",true,false)
	var phase: float = game.state.output_angle
	assert(absf(angle_difference(vertical.rotation.y,-phase))<0.00001)
	assert(absf(angle_difference(driven.rotation.y,phase))<0.00001)
	assert(vertical.global_position.distance_to(driven.global_position)<0.00001)
	assert(absf(vertical.global_basis.y.normalized().dot(driven.global_basis.y.normalized()))<0.00001)
	var foot: Vector3 = city.mill_shaft.to_global(Vector3.UP)
	assert(foot.distance_to(vertical.to_global(Vector3.DOWN*city.MILL_RISE))<0.00001)
	if not city.mill_face.visible: return
	var pin: Node3D = city.mill_face.find_child("MillPinion",true,false)
	var inlet := pin.to_global(Vector3.UP*(city.MILL_SEAT-city.MILL_Z))
	assert(inlet.distance_to(driven.to_global(Vector3.UP*(city.MILL_SEAT-city.MILL_POST)))<0.00001)
	assert(pin.global_basis.y.normalized().dot(driven.global_basis.y.normalized())>0.9999)

func check_opening():
	var city = game.island
	var mill: Node3D = city.sites[0]
	var pinion: Node3D = mill.find_child("MillPinion",true,false)
	var wheel: Node3D = mill.find_child("MillWheel",true,false)
	var seen := 0
	for i in 960:
		game._process(1.0/120)
		if game.state.levels[0]: break
		var wall_top := 0.3
		var roof_bottom := INF
		for node in mill.get_children():
			if not node.visible: continue
			if node.has_meta("rise"):
				var half: float = node.get_meta("rise")*node.scale.y/2
				assert(absf(node.position.y-half-0.30)<0.00001)
				wall_top = node.position.y+half
			if node.has_meta("tier"):
				roof_bottom = minf(roof_bottom,node.position.y-node.mesh.height*node.scale.y/2)
		assert(roof_bottom>=wall_top)
		check_miter()
		if game.state.progress(0)>0.97:
			assert(city.spindle_axle.is_visible_in_tree())
			check_spindles(0.12)
		if not city.mill_face.visible: continue
		assert(city.mill_box.visible and city.mill_box.scale.y==1.0)
		var seat: Vector3 = city.mill_box.to_global(Vector3(0,0.18,city.MILL_SEAT))
		assert(seat.distance_to(city.mill_face.to_global(Vector3.BACK*city.MILL_SEAT))<0.00001)
		assert(city.mill_face.scale.is_equal_approx(Vector3.ONE*city.mill_face.scale.x))
		seen += 1
		assert(city.mill_shaft.visible and city.takeoffs[0].wheels.is_visible_in_tree())
		var span := pinion.global_position.distance_to(wheel.global_position)
		var scale: float = city.mill_face.global_basis.x.length()
		assert(absf(span-0.828*scale)<0.00001)
		var axis := pinion.global_basis.y.normalized()
		assert(axis.dot(wheel.global_basis.y.normalized())>0.9999)
		assert(absf(angle_difference(wheel.rotation.y,-game.state.output_angle/2))<0.00001)
		# Avoid dividing world-space rounding error by the unfolding scale.
		var delta: Vector3 = wheel.get_parent().transform.affine_inverse()*pinion.get_parent().position
		var bearing := atan2(delta.x,delta.z)
		var phase := 24*(bearing-wheel.rotation.y)+12*(bearing+PI-pinion.rotation.y)
		assert(absf(wrapf(phase-PI,-PI,PI))<0.0001)
	assert(seen>=60 and game.state.levels[0]==1)

func check_selector():
	game.act("home")
	settle()
	var city = game.island
	for fast in [false,true]:
		assert(game.state.drive==fast)
		var gear: Node3D = city.pairs[int(fast)][1]
		var r := 0.96 if fast else 0.72
		var face: Vector3 = gear.global_position+Vector3.UP*city.gear_height(r)*0.5
		for pitch in [0.4,0.84,1.25]:
			game.pitch = pitch
			for yaw in 8:
				game.yaw = yaw*TAU/8
				game.update_camera()
				for tooth in 24:
					var p: Vector2 = game.screen_point(face+city.ring_point(TAU*tooth/24,r,0))
					assert(game.hud.on_selector(p))
					assert(game.hud.world_hit(p)!=null)
				assert(not game.hud.on_selector(game.screen_point(face)+Vector2.RIGHT*1.2*800/game.zoom))
		game.act("home")
		settle()
		var point: Vector2 = game.screen_point(face)+Vector2.RIGHT*r*800/game.zoom
		assert(game.hud.target(point)=="shift")
		button(point,true)
		button(point,false)
		assert(game.state.drive!=fast)

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	for i in 6: game.act("wind")
	drag(game.bench_source(),game.mount_point(0))
	check_opening()
	game._process(5)
	assert(is_equal_approx(game.island.sites[0].rotation.y,game.island.MILL_YAW))
	settle()
	check_selector()
	for level in range(1,5): await test_level(level)
	site = 1
	s.levels[1] = 1
	game.island.populate(s)
	game._process(3)
	var feed: float = s.feed_phase[1]
	for level in range(1,5):
		await test_level(level)
		assert(s.feed_phase[1]==feed)

	print("PASS: eight roof upgrades, hand stops, funding and stacked shaft angles")
	quit()
