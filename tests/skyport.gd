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
	var stroke: float = 16*game.state.work_factor()
	assert(absf(angle_difference(driver.global_rotation.y,-travel*stroke))<0.00002)
	var height: float = city.ship.global_position.y-1.4-nut.global_position.y
	assert(absf(height-(0.64+0.4*travel))<0.00002)
	for i in 5:
		var sleeve: Node3D = city.jack_tubes[i]
		var turn := maxf(0,travel-i)*stroke*2/3
		assert(absf(angle_difference(sleeve.rotation.y,turn))<0.00002)
		if not i: continue
		var relative: float = city.jack_tubes[i-1].rotation.y-sleeve.rotation.y
		var step: float = city.jack_tubes[i].position.y-city.jack_tubes[i-1].position.y
		assert(absf(angle_difference(relative,(step-0.04)*TAU/city.jack_lead))<0.00004)
		assert(step>=0.03999 and step<=0.44001)

# Check actual castings, including the worst angular alignment of a
# screw crest against the flat between two bore vertices.
func check_castings():
	var city = game.island
	var lead: float = TAU*0.4/(16*game.state.work_factor()*2/3)
	var clearance := INF
	for p in city.jack_nut.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		clearance = minf(clearance,Vector2(p.x,p.z).length()*cos(PI/24))
	for i in 5:
		var mesh: Mesh = city.jack_tubes[i].get_child(0).mesh
		var bore := INF
		var crest := 0.0
		var low := 0.0
		var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for p in vertices:
			var r := Vector2(p.x,p.z).length()
			bore = minf(bore,r*cos(PI/24))
			if p.y< -0.037: crest = maxf(crest,r)
		if i:
			assert(crest<clearance)
			for p in vertices:
				if p.y>=-0.037 or absf(Vector2(p.x,p.z).length()-crest)>0.00001: continue
				var angle := atan2(p.x,p.z)
				assert(absf(angle_difference(angle,(-p.y-0.047)*TAU/lead))<0.00002)
				low = minf(low,p.y)
			assert(low< -0.46)
		clearance = minf(clearance,bore)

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

func check_handoff(level: int):
	var s = game.state
	s.jobs.clear()
	s.cancel_order()
	s.levels[2] = level
	s.brass = 0
	game.island.populate(s)
	game.act("home")
	game._process(0.2)
	assert(s.plan_workshop(2))
	button(grip(0),true)
	move(grip(0.56))
	assert(is_equal_approx(s.seated[2],0.56))
	s.brass = s.cost(2)-0.00001
	game._process(0.001)
	assert(game.pushing_roof and game.seating==2)
	var mill: Array = s.mill_offsets.duplicate()
	var works: Array = s.works_offsets.duplicate()
	var feed: Array = s.feed_phase.duplicate()
	var phase: float = s.progress(2)*16-s.output_angle
	var share: float = s.roof_share(2)
	# Slow input must yield to the shaft, including across the first
	# sample after funding. A reversal can't add travel on the way back.
	for i in range(1,16):
		game._process(1.0/30)
		move(grip(0.56+i*0.002))
		assert(s.roof_share(2)==share)
		assert(absf(s.progress(2)*16-s.output_angle-phase)<0.00001)
		check_lift(level-1+s.progress(2))
	move(grip(0.39))
	move(grip(0.59))
	assert(s.roof_share(2)==share)
	for i in range(1,12):
		game._process(1.0/30)
		move(grip(0.59+i*0.14))
		check_lift(level-1+s.progress(2))
	button(grip(2.13),false)
	assert(s.roof_share(2)>share and not game.pushing_roof)
	assert(mill==s.mill_offsets and works==s.works_offsets and feed==s.feed_phase)
	s.shift(not s.drive)
	game._process(0.5)
	check_lift(level-1+s.progress(2))

func check_stall():
	var s = game.state
	var city = game.island
	s.levels = [4,2,1,0]
	s.jobs.clear()
	s.speed = 0
	s.reserve = 0
	s.projects[1] = 1
	s.brass = 100000
	s.shift(true)
	assert(s.invest(2,1,2))
	s.jobs[5].left = s.jobs[5].handoff
	assert(s.change_cam(s.jobs[5]) and not s.overloaded())
	var dome: float = s.gravity()
	assert(s.buy(2) and s.overloaded())
	assert(is_equal_approx(s.gravity()-dome,32.0*0.4/16))
	city.populate(s)
	game._process(0)
	var mast: Transform3D = city.jack_tubes[0].global_transform
	var nut: Transform3D = city.jack_nut.global_transform
	var ship: Transform3D = city.ship.global_transform
	game._process(60)
	assert(s.speed==0 and s.progress(2)==0)
	assert(is_equal_approx(s.lift_torque(2),0.8))
	assert(mast.is_equal_approx(city.jack_tubes[0].global_transform))
	assert(nut.is_equal_approx(city.jack_nut.global_transform))
	assert(ship.is_equal_approx(city.ship.global_transform))
	s.shift(false)
	game._process(0.5)
	assert(s.progress(2)>0 and city.ship.global_position.y>ship.origin.y)
	assert(is_equal_approx(s.lift_torque(2),0.8+4.8*s.lift_rpm(2)*TAU/60))
	check_lift(s.progress(2))

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	site = 2
	var s = game.state
	s.muted = true
	var city = game.island
	var sleeves: Array = city.mast_meshes.duplicate()
	var nut: Array = city.jack_castings.duplicate()
	var balloon: Mesh = city.envelope_mesh
	assert(sleeves.size()==5 and nut.size()==2 and balloon)
	assert(city.mill_castings.size()==2 and city.works_castings.size()==2 and city.flue_meshes.size()==2)
	s.levels = [3,2,1,0]
	s.projects[0] = 3
	game.island.populate(s)
	game.act("home")
	game._process(2)
	check_castings()
	for level in range(1,5): await lift(level)
	await direct_grip(false)
	await direct_grip(true)
	for level in range(1,5): check_handoff(level)
	check_stall()
	s.jobs.clear()
	assert(city.mast_meshes==sleeves and city.jack_castings==nut and city.envelope_mesh==balloon)
	# A restored sun changes the lead but leaves the end stops intact.
	s.suns = 3
	for level in range(1,5):
		s.levels[2] = level
		s.engage(2,s.WORK[2])
		game.island.populate(s)
		check_castings()
		assert(city.jack_castings==nut and city.envelope_mesh==balloon)
		if level==1:
			for i in 5: assert(city.mast_meshes[i]!=sleeves[i])
			sleeves = city.mast_meshes.duplicate()
		else: assert(city.mast_meshes==sleeves)
		for j in 101:
			s.jobs[2].left = s.jobs[2].angle*(1-j/100.0)
			game.island.drive_jack(s)
			check_lift(level-1+j/100.0)
	print("PASS: four Skyport lifts, 16:24 engagement, continuous mast height and hold")
	quit()
