extends "res://tests/bench.gd"
## Exercise the roof target and the common shaft at each mill size.
func grip(angle: float) -> Vector2:
	return game.screen_point(game.socket_face(0)+Vector3.BACK.rotated(Vector3.UP,-angle)*0.44)

func check_stack(count: int, pending: bool):
	var city = game.island
	var s = game.state
	for i in 4:
		var wheel: MeshInstance3D = city.mill_wheels[i]
		assert(wheel.is_visible_in_tree()==(i<count))
		if i>=count: continue
		var turn: float = s.seated[0] if pending and i==count-1 else s.output_angle+s.mill_offsets[i]
		assert(absf(angle_difference(-turn,wheel.rotation.y))<0.00001)
		var bounds: AABB = wheel.mesh.get_aabb()
		assert(wheel.global_position.distance_to(city.mill_socket(i+1))<0.0001)
		assert(wheel.global_basis.get_scale().is_equal_approx(Vector3.ONE))
		assert(bounds.size.y+0.03<city.MILL_STEP)
		assert(bounds.position.y+wheel.position.y>0.04)

func test_level(level: int):
	var s = game.state
	var city = game.island
	s.brass = 0
	game.act("home")
	game._process(0)
	await photo("mill-ready-"+str(level))
	var src: Vector2 = game.screen_point(game.bench_source())
	var dest: Vector2 = game.screen_point(game.mount_point(0))
	button(src,true)
	move(game.screen_point(s.PLOTS[0]+Vector3.UP*1.2))
	assert(city.loose.global_position.distance_to(city.mill_socket(level))<0.0001)
	move(dest)
	assert(game.mount_at(dest)==0 and city.loose.visible)
	var preview: Vector3 = city.loose.global_position
	button(dest,false)
	assert(s.workshop_order==0 and s.can_seat(0))
	assert(preview.distance_to(city.mill_wheels[level-1].global_position)<0.0001)
	await photo("mill-planned-"+str(level))
	for j in 16:
		assert(game.hud.target(grip(TAU*j/16))=="seat")
	button(grip(0),true)
	move(grip(0.65))
	move(grip(0.4))
	button(grip(0.4),false)
	assert(is_equal_approx(s.seated[0],0.65))
	game.uncouple()
	game._process(0.25)
	check_stack(level,true)
	drag(game.bench_source(),game.mount_point(0))
	button(grip(0.65),true)
	for i in range(1,9): move(grip(0.65+0.13*i))
	assert(is_equal_approx(s.seated[0],s.seat_limit(0)))
	check_stack(level,true)
	await photo("mill-stop-"+str(level))
	s.brass = s.cost(0)-0.00001
	var angle: float = city.mill_wheels[level-1].rotation.y
	game._process(0.001)
	assert(game.seating==-1 and s.jobs.has(0) and s.seated[0]==0)
	assert(absf(angle_difference(angle,city.mill_wheels[level-1].rotation.y))<0.004)
	assert(preview.distance_to(city.mill_wheels[level-1].global_position)<0.0001)
	button(grip(1.7),false)
	var height := preview.y
	for frame in 400:
		if not s.jobs.has(0): break
		game._process(1.0/30)
		check_stack(level,false)
		var next: float = city.mill_wheels[level-1].global_position.y
		assert(next>=height-0.0001 and next-height<0.025)
		height = next
	assert(s.levels[0]==level+1)
	await photo("mill-built-"+str(level))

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
	settle()
	for level in range(1,5): await test_level(level)
	print("PASS: four mill upgrades, hand stops, funding and stacked shaft angles")
	quit()
