extends "res://tests/bench.gd"
## Exercise both roof targets and every fitted wheel through each lift.
var site := 0

func grip(angle: float) -> Vector2:
	return game.screen_point(game.socket_face(site)+Vector3.BACK.rotated(Vector3.UP,-angle)*0.44)

func check_stack(count: int, pending: bool):
	var city = game.island
	var s = game.state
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

func test_level(level: int):
	var s = game.state
	var city = game.island
	s.brass = 0
	game.act("home")
	game._process(0)
	await photo(s.NAMES[site]+"-ready-"+str(level))
	var driver: MeshInstance3D = city.mill_wheels[level-1] if site==0 else city.works_pairs[level-1][0]
	var src: Vector2 = game.screen_point(game.bench_source())
	var dest: Vector2 = game.screen_point(game.mount_point(site))
	button(src,true)
	move(game.screen_point(s.PLOTS[site]+Vector3.UP*1.2))
	game._process(0.31)
	assert(city.loose.global_position.distance_to(city.roof_socket(site,level))<0.0001)
	move(dest)
	assert(game.mount_at(dest)==site and city.loose.visible)
	var preview: Vector3 = city.loose.global_position
	button(dest,false)
	assert(s.workshop_order==site and s.can_seat(site))
	assert(preview.distance_to(driver.global_position)<0.0001)
	await photo(s.NAMES[site]+"-planned-"+str(level))
	for j in 16:
		assert(game.hud.target(grip(TAU*j/16))=="seat")
	button(grip(0),true)
	move(grip(0.65))
	move(grip(0.4))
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
	game._process(12)
	assert(is_equal_approx(game.island.sites[0].rotation.y,game.island.MILL_YAW))
	settle()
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
