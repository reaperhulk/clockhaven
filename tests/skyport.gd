extends "res://tests/mill.gd"
## Follow the pair from hand fitting to the end stop on each mast section.
func check_lift(travel: float):
	var city = game.island
	var driver: Node3D = city.jack_driver
	var nut: Node3D = city.jack_nut
	var axis := nut.global_position-driver.global_position
	assert(absf(axis.length()-1.15)<0.00001 and absf(axis.y)<0.00001)
	var bearing := atan2(axis.x,axis.z)
	var contact := (bearing-driver.global_rotation.y)*16+(bearing+PI-nut.global_rotation.y)*24
	assert(absf(wrapf(contact-PI,-PI,PI))<0.0001)
	assert(absf(angle_difference(driver.global_rotation.y,-travel*16))<0.00002)
	var height: float = city.ship.global_position.y-1.4-nut.global_position.y
	assert(absf(height-(0.64+0.4*travel))<0.00002)
	for i in range(1,5):
		var step: float = city.jack_tubes[i].position.y-city.jack_tubes[i-1].position.y
		assert(step>=0.03999 and step<=0.44001)

func lift(level: int):
	var city = game.island
	var s = game.state
	game.act("home")
	s.brass = 0
	game._process(0)
	var feed: float = s.feed_phase[2]
	check_lift(level-1)
	await photo("sky-ready-"+str(level))
	drag(game.bench_source(),game.mount_point(2))
	assert(s.workshop_order==2 and s.can_seat(2))
	await photo("sky-plan-"+str(level))
	if output:
		var cancel: Rect2 = game.hud.pins["cancel_plan"]
		assert(not cancel.intersects(game.hud.pins["visit2"]))
		assert(game.hud.target(cancel.get_center())=="cancel_plan")
	for j in 16:
		assert(game.hud.target(grip(TAU*j/16))=="seat")
	button(grip(0),true)
	move(grip(0.6))
	move(grip(0.45))
	button(grip(0.45),false)
	check_lift(level-1+0.6/16)
	game.uncouple()
	game._process(0.5)
	check_lift(level-1+0.6/16)
	drag(game.bench_source(),game.mount_point(2))
	button(grip(0.6),true)
	for i in range(1,17): move(grip(0.6+i*0.13))
	check_lift(level-1+s.SEAT_LIMIT)
	await photo("sky-stop-"+str(level))
	var height: float = city.ship.global_position.y
	s.brass = s.cost(2)-0.000001
	game._process(0.001)
	assert(s.jobs.has(2) and game.seating<0 and s.seated[2]==0 and s.feed_phase[2]==feed)
	assert(absf(height-city.ship.global_position.y)<0.001)
	button(grip(2.68),false)
	for frame in 1200:
		if not s.jobs.has(2): break
		if frame==18: s.shift(not s.drive)
		if frame==49: s.wind()
		var before: float = s.output_angle
		var angle: float = city.jack_nut.rotation.y
		game._process(1.0/30)
		var travel: float = level-1+s.progress(2)
		check_lift(travel)
		if s.jobs.has(2):
			assert(absf(angle_difference(angle,city.jack_nut.rotation.y)-(s.output_angle-before)*2/3)<0.00001)
		var now: float = city.ship.global_position.y
		assert(now>=height-0.00001 and now-height<0.03)
		height = now
	assert(s.levels[2]==level+1)
	game._process(0.7)
	assert(is_equal_approx(height,city.ship.global_position.y))
	await photo("sky-done-"+str(level))

func direct_grip(funded: bool):
	var s = game.state
	s.levels = [3,2,1,0]
	s.jobs.clear()
	s.cancel_order()
	s.seated[2] = 0.0
	game.island.populate(s)
	game.act("home")
	game._process(1)
	s.brass = s.cost(2) if funded else 0
	var cash: float = s.brass
	game.hud.mouse = grip(0)
	await photo("winch-start")
	assert(game.hud.target(grip(0))=="seat")
	button(grip(0),true)
	move(grip(1.0))
	button(grip(1.0),false)
	assert(s.brass==cash and s.planned_job()<0 and s.jobs.is_empty())
	check_lift(1.0/16)
	assert(game.hud.hand_percent(2)==6)
	await photo("winch-hold-"+str(funded))
	button(grip(1.0),true)
	move(grip(1.9))
	move(grip(2.61))
	assert(game.seating<0)
	button(grip(2.61),false)
	assert(s.jobs.has(2)==funded)
	if funded: assert(game.hud.job_status(2)=="Skyport   16%")
	assert(s.workshop_order==(-1 if funded else 2))
	assert(s.brass==0)
	check_lift(s.SEAT_LIMIT)
	if not funded:
		assert(game.hud.hand_percent(2)==floori(100*s.SEAT_LIMIT))
		game.uncouple()
		assert(s.planned_job()<0)
		drag(game.bench_source(),game.mount_point(2))
		assert(s.workshop_order==2)

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	site = 2
	var s = game.state
	s.muted = true
	s.levels = [3,2,1,0]
	s.projects[0] = 3
	game.island.populate(s)
	game.act("home")
	game._process(2)
	for level in range(1,5): await lift(level)
	await direct_grip(false)
	await direct_grip(true)
	print("PASS: four Skyport lifts, 16:24 engagement, continuous mast height and hold")
	quit()
