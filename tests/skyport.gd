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

# Focus a free wheel before ordering. Releasing short must leave the
# airship and brass where they are, even across a trip to the overview.
func free_wheel(level: int, funded: bool):
	game.state = State.new()
	var s = game.state
	s.muted = true
	s.levels = [3,2,level,0]
	s.projects[0] = 3
	game.island.populate(s)
	game.act("home")
	game._process(2)
	settle()
	s.brass = s.cost(2) if funded else 0
	var cash: float = s.brass
	game.hud.mouse = Vector2.ZERO
	var origin: Dictionary = game.current_view()
	assert(game.roof_subject()==2)
	var screen := root.get_screen_transform()
	var canvas := screen.affine_inverse()
	for pass_id in 2:
		await RenderingServer.frame_post_draw
		var at: Vector2 = game.hud.hits.focus_roof.get_center()
		assert(game.hud.target(at)=="focus_roof")
		button(at,true)
		button(at,false)
		settle()
		game._process(0)
		assert(game.focused_workshop==2 and game.roof_focused)
		await photo("free-wheel-%d-%d"%[level,pass_id])
		for j in 32:
			var p := grip(TAU*j/32)
			assert(game.hud.target(p)=="seat",str([level,j,p,game.hud.target(p)]))
		var first: float = s.seated[2]
		var last: float = s.seat_limit(2) if pass_id else 1.
		var away: Vector3 = game.island.jack_driver.global_position-game.island.jack_nut.global_position
		var start: float = atan2(away.x,away.z)+s.seat_limit(2)*.5
		var marker: Vector3 = Vector3.BACK.rotated(Vector3.UP,start)*game.guide_radius()*game.zoom/800
		var center: Vector3 = game.socket_face(site)
		var p: Vector2 = canvas*(screen*game.screen_point(center+marker.rotated(Vector3.UP,-first))).round()
		button(p,true)
		assert(game.seating==2)
		for i in range(1,25):
			p = canvas*(screen*game.screen_point(center+marker.rotated(Vector3.UP,-lerpf(first,last,i/24.)))).round()
			move(p)
		button(p,false)
		if not pass_id:
			assert(s.brass==cash and s.planned_job()<0 and s.jobs.is_empty())
			check_lift(level-1+s.seated[2]/16)
			game.focus_roof()
			settle()
			game._process(0)
			assert(game.focused_workshop<0 and game.focus.is_equal_approx(origin.focus))
	assert(s.jobs.has(2)==funded and s.workshop_order==(-1 if funded else 2))
	assert(s.brass==0)
	check_lift(level-1+s.SEAT_LIMIT)
	if funded:
		for i in 300:
			if not s.jobs.has(2): break
			game._process(.25)
		assert(s.levels[2]==level+1)
		game.hud.timer = 0
		await photo("free-done-"+str(level))
	game.focus_roof()
	settle()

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
	assert(s.change_cam(5) and not s.overloaded())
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

func nut_arc(angle: float) -> Vector2:
	return game.band_center()+Vector2.from_angle(angle)*Vector2(1,game.view_sine)*game.band_radius()

func setup_jack(level: int):
	game.state = State.new()
	var s = game.state
	s.muted = true
	s.levels = [3,5,level,0]
	s.projects[0] = 3
	game.island.populate(s)
	game.act("home")
	game._process(2)
	settle()
	game.automatic = false
	s.brass = 0
	assert(s.plan_workshop(2))
	s.seat(2,s.seat_limit(2))
	var price := ceili(s.cost(2)*(0.44 if level==4 else 0.5))
	s.brass = price-0.1
	assert(not s.follower_ready() and s.turn_follower(0.5)==0)
	s.brass = price
	game._process(0)
	assert(game.band_ready() and game.band_site()==2)

func check_nut_views(level: int, powered := false):
	var city = game.island
	var s = game.state
	var hidden := 0
	var min_dist := INF
	# Trace the rendered arc back to the plane of the nut. Check
	# obstructions and clearance to the input across three elevations.
	for n in 72:
		game.pitch = [0.48,0.68,1.05][n/24]
		game.yaw = TAU*(n%24)/24
		game.zoom = 7.5
		game.focus = Vector3(3.03,4.06,-3.54)
		game.update_camera()
		var stop: float = game.sky_grip().y-game.GOLD_ARC if powered else game.follower_stop_angle()
		var span: float = game.GOLD_ARC*2 if powered else s.follower_remaining()
		var nut: Vector3 = city.jack_nut.global_position
		for i in 13:
			var a: float = stop+i*span/12
			var p: Vector2 = game.gold_point(2,a) if powered else nut_arc(a)
			if powered: assert(game.roof_at(p)==2)
			else: assert(game.on_band(p))
			var ray: Vector3 = game.camera.project_ray_origin(p)
			var point := Plane(Vector3.UP,nut.y+0.69*0.21*1.13).intersects_ray(ray,-game.camera.basis.z) as Vector3
			min_dist = minf(min_dist,(point-city.jack_driver.global_position).slide(Vector3.UP).length())
			if preload("res://tests/inspection.gd").obscured(city,ray,point):
				print("blocked ",n," ",i," ",game.yaw," ",game.pitch," ",point)
				hidden+=1
	print("Skyport ",level," hidden ",hidden," minimum spacing ",min_dist)
	assert(hidden==0 and min_dist>0.55)

func lift_nut(level: int):
	setup_jack(level)
	var city = game.island
	var s = game.state
	assert(game.hud.target(nut_arc(game.follower_stop_angle()+s.follower_remaining()))=="band")
	await photo("jack-home-"+str(level))
	check_nut_views(level)
	if level==3:
		for tilt in [1.4,0.28]:
			game.pitch = tilt
			game.yaw = 1.04
			game.update_camera()
			game._process(0)
			assert(game.hidden_nut.visible)
			assert(game.hidden_nut.global_position.distance_to(city.jack_nut.global_position)>1)
			assert(game.screen_point(game.hidden_nut.global_position).distance_to(game.screen_point(city.jack_nut.global_position))<0.01)
			await photo("jack-tilt-"+str(tilt))
			assert(game.hud.target(nut_arc(game.follower_stop_angle()+s.follower_remaining()))=="band")
	game.pitch = [0,0.7,0.70,1.05,0.77][level]
	game.yaw = [0,-.42,-0.42,1.04,0.36][level]
	game.zoom = 7.5
	game.focus = Vector3(3.03,4.06,-3.54)
	game.update_camera()
	game._process(0)
	await photo("jack-start-"+str(level))
	var stop: float = game.follower_stop_angle()
	var span: float = s.follower_remaining()
	var angle := stop+span
	var p := nut_arc(angle)
	assert(game.hud.target(p)=="band")
	button(p,true)
	assert(game.seating==2 and game.turning_band)
	var before: float = city.ship.global_position.y
	for i in range(1,13):
		game._process(1.0/60)
		p = nut_arc(angle-i*0.05)
		move(p)
		assert(nut_arc(stop+s.follower_remaining()).distance_to(p)<0.01)
		assert(absf(s.seated[2]-s.seat_limit(2)-i*0.075)<0.00002)
		check_lift(level-1+s.seated[2]/16)
		assert(absf(city.ship.global_position.y-before-i*0.05*city.jack_lead/TAU)<0.00001)
	var held: float = s.seated[2]
	move(nut_arc(angle-0.42))
	move(p)
	button(p,false)
	assert(absf(held-s.seated[2])<0.00001)
	game.uncouple()
	assert(not game.band_ready() and s.plan_workshop(2))
	game._process(0)
	button(p,true)
	assert(game.turning_band)
	if level==4:
		for j in range(1,26):
			game._process(1.0/60)
			p = nut_arc(angle-0.60-(span-0.60)*j/25)
			move(p)
		assert(not game.band_ready() and is_equal_approx(s.seated[2],s.FOLLOWER_STOP*16))
		await photo("jack-stop")
	var hand: float = s.seated[2]
	var base: Vector3 = city.ship.global_position
	s.brass = s.cost(2)-0.00001
	game._process(0.001)
	assert(s.jobs.has(2) and not game.turning_band and game.seating==-1 and not game.pushing_roof)
	assert(not game.hidden_nut.visible)
	assert(city.ship.global_position.distance_to(base)<0.0002)
	assert(absf(s.roof_share(2)*16-hand)<0.00001)
	check_lift(level-1+s.progress(2))
	button(p,false)
	assert(s.push_roof(2,100)>0 and s.can_push_gold(2))
	game._process(.02)
	check_nut_views(level,true)
	game._process(30)
	assert(s.levels[2]==level+1)

func first_launch():
	var s = game.state
	var city = game.island
	s.levels = [3,2,0,0]
	s.projects[0] = 3
	s.engage(2,s.WORK[2])
	city.populate(s)
	var silk: Node3D = city.rising[2].silk
	var previous := 0.0
	var filled := 0
	for i in range(750,1000):
		s.jobs[2].left = s.jobs[2].angle*(1-i*0.001)
		city.sample_builds(s)
		if not city.ship.is_visible_in_tree(): continue
		var height := silk.global_basis.y.length()
		assert(height>=previous-0.00001 and height-previous<0.02)
		assert(silk.position.is_equal_approx(Vector3.DOWN*0.834))
		if i==890:
			var halfway := silk.global_transform
			city.populate(s)
			silk = city.rising[2].silk
			assert(halfway.is_equal_approx(silk.global_transform))
		previous = height
		if is_equal_approx(height,1.0): filled += 1
	assert(filled>=55)
	var pose := silk.global_transform
	s.jobs.erase(2)
	s.levels[2] = 1
	city.sample_builds(s)
	assert(pose.is_equal_approx(silk.global_transform))
	check_lift(0)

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
	if "--journal" in OS.get_cmdline_user_args():
		await journal_motion()
		print("PASS: journal")
		quit()
		return
	first_launch()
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
	for level in [1,2,3,4]: await lift_nut(level)
	await city_strokes()
	for level in range(1,5): await free_wheel(level,level%2==0)
	await journal_motion()
	print("PASS: four Skyport lifts, 16:24 engagement, continuous mast height and hold")
	quit()

# Sparse pixel steps must not act like separate strokes. Drive the real
# projected handle from the city view with a slow hand and a faster one.
func city_strokes():
	var trials := 0
	var peak := 0.
	for level in range(1,5):
		setup_jack(level)
		var s = game.state
		s.brass = s.cost(2)
		assert(s.buy(2))
		game.island.populate(s,2)
		game._process(1.)
		assert(s.push_roof(2,100)>0)
		game._process(.05)
		var initial = s.simulation_copy()
		var start: float = game.sky_grip().y+game.GOLD_ARC
		await photo("city-jack-"+str(level))
		for speed in [.5,1.5]:
			for hz in [30,60,120,240]:
				for grid in [1.,.5]:
					s = initial.simulation_copy()
					game.state = s
					game._process(0.)
					var shaft: float = s.output_angle
					var hand: float = s.workshop_hand(2)
					var p: Vector2 = game.gold_point(2,start).snappedf(grid)
					assert(game.hud.target(p)=="roof")
					button(p,true)
					assert(game.pushing_gold)
					for tick in hz:
						game._process(1./hz)
						p = game.gold_point(2,start-speed*(tick+1)/hz).snappedf(grid)
						move(p)
						if speed==.5:
							assert(s.workshop_hand(2)==hand and game.roof_help_time==0)
						if tick==int(.75*hz)-1:
							var hint: String = game.hud.pair_hint(s,s.lift_rpm(2))
							assert(("Turn counterclockwise" if speed==.5 else "Helping to 75%") in hint)
						if level==1 and hz==120 and grid==1 and tick==89:
							await photo("city-coast" if speed==.5 else "city-help")
					var expected := maxf(0.,speed/s.follower_ratio(2)-(s.output_angle-shaft))
					var gain: float = s.workshop_hand(2)-hand
					peak = maxf(peak,absf(gain-expected))
					if speed>1: assert(game.roof_help_time>0 and gain>1.)
					button(p,false)
					trials += 1
	print("City jack | ",trials," drags | peak error ",peak," rad")
	assert(trials==64 and peak<.05)

func journal_motion():
	var s := State.new()
	game.state = s
	s.muted = true
	s.levels = [4,1,1,0]
	s.projects[0] = 3
	s.brass = 10000
	assert(s.buy(2))
	var city = game.island
	city.populate(s)
	game.stop_flight()
	game.region = 0
	game.automatic = false
	game.hud.hide()
	game._process(0.)
	assert(city.jack_cage.visible and city.jack_bearing.visible and not city.jack_bushing.visible)
	for part in [city.jack_bearing,city.jack_bushing,city.jack_cage]:
		assert(part.position.distance_to(city.jack_driver.position.slide(Vector3.UP))<.00001)
		for p in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			assert(p.slide(Vector3.UP).length()*cos(PI/32)>.046)
	for mesh in city.jack_inputs:
		var ends := 0
		for p in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if p.y<-.1 and p.slide(Vector3.UP).length()>.001:
				assert(absf(p.slide(Vector3.UP).length()-.046)<.00001 and absf(p.y+.16)<.00001)
				ends += 1
		assert(ends>=24)
	var arrays: Array = city.jack_cage.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var upper := 0
	var lower := 0
	for p in points:
		assert(p.y>=.18199 and p.y<=.24001 and p.slide(Vector3.UP).length()>.059)
		if absf(p.y-.182)<.00001: lower += 1
		if absf(p.y-.24)<.00001: upper += 1
	assert(lower==8 and upper==8)
	for i in range(0,indices.size(),3):
		var p := points[indices[i]]
		assert((points[indices[i+1]]-p).cross(points[indices[i+2]]-p).length()>.0000001)
	var eye: Vector3 = city.jack_driver.global_position-city.jack_nut.global_position
	game.yaw = atan2(eye.x,eye.z)+.55
	game.zoom = 1.4
	game.focus = city.jack_driver.global_position-Vector3.UP*.065
	game.update_camera(game.focus,.12)
	await photo("journal-detail")
	game.zoom = 4.
	game.yaw += .85
	game.focus = city.jack_driver.global_position-eye*.5+Vector3.UP*.45
	game.pitch = .57
	game.update_camera()
	await photo("journal-context")
	var travel := 0.
	for i in 2000:
		if not s.jobs.has(2): break
		if i==32: s.shift(true)
		if i==105: s.wind()
		if i==180: s.shift(false)
		var drive: float = city.jack_driver.rotation.y
		var cage: float = city.jack_cage.rotation.y
		var shaft := s.output_angle
		game._process(1./60.)
		var a := angle_difference(drive,city.jack_driver.rotation.y)
		var c := angle_difference(cage,city.jack_cage.rotation.y)
		assert(absf(2*c-a)<.00001)
		if s.jobs.has(2): assert(absf(a+s.output_angle-shaft)<.00001)
		travel -= a
	assert(travel>TAU*2 and not s.jobs.has(2))
	var held: float = city.jack_cage.rotation.y
	city.populate(s)
	city.drive_jack(s)
	assert(absf(angle_difference(held,city.jack_cage.rotation.y))<.00001)
	s.star_rollers = true
	city.drive_jack(s)
	assert(city.jack_bushing.visible and not city.jack_cage.visible and not city.jack_bearing.visible)
	s.star_rollers = false
	s.levels[1] = 2
	city.populate(s)
	city.drive_jack(s)
	assert(city.jack_bushing.visible and not city.jack_cage.visible and not city.jack_bearing.visible)
