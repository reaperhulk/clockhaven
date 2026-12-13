extends "res://tests/bench.gd"
const Train = preload("res://drive_train.gd")
var error := 0.0

func contact(first: Node3D, second: Node3D, a: int, b: int):
	var delta := second.global_position-first.global_position
	assert(absf(delta.y)<0.00001)
	assert(absf(delta.length()-(a+b)*2.326/58)<0.00001)
	var axis := atan2(delta.x,delta.z)
	var phase := a*(axis-first.global_rotation.y)+b*(axis+PI-second.global_rotation.y)
	error = maxf(error,absf(angle_difference(PI,phase)))
	assert(error<0.0001)

func run():
	check_loads()
	var train: Train = Train.build(true,1)
	assert(is_equal_approx(train.speeds[Train.MILL_WHEEL],-1.0))
	assert(is_equal_approx(train.available(Train.MILL_WHEEL,3),3))
	train.clutch(Train.ARBOR,false)
	assert(train.speeds[Train.MILL_PINION]==0 and train.speeds[Train.MILL_WHEEL]==0)
	assert(train.speeds[Train.JACK]!=0 and train.speeds[Train.DRUM]!=0)
	train.clutch(Train.ARBOR,true)
	assert(is_equal_approx(train.speeds[Train.PRESS],2.0))
	train.clutch(Train.ARBOR+1,false)
	assert(train.speeds[Train.PRESS]==0 and train.available(Train.PRESS,3)==0)
	assert(train.speeds[Train.MILL_WHEEL]!=0 and train.speeds[Train.JACK]!=0)
	train.clutch(Train.ARBOR+1,true)
	var worm := train.worm(Train.DRUM,2,48)
	var track := train.roller(worm,0.08,1.6)
	assert(is_equal_approx(train.speeds[track],-1.0/360))
	assert(is_equal_approx(train.available(track,3),1080))
	assert(is_equal_approx(train.reflected_load(track,1080),3))
	assert(is_equal_approx(train.speeds[worm],1.0/18))
	assert(is_equal_approx(train.available(worm,3),54))
	assert(is_equal_approx(train.reflected_load(worm,54),3))
	train.clutch(Train.RACE,false)
	assert(train.speeds[track]==0 and train.available(track,3)==0)
	assert(train.speeds[worm]==0 and train.available(worm,3)==0 and train.speeds[Train.CENTER]!=0)
	train.clutch(Train.OUTPUT,false)
	for i in range(1,train.steps.size()): assert(train.speeds[i]==0)
	train.clutch(Train.OUTPUT,true)
	assert(train.speeds[Train.ARBOR]!=0 and train.speeds[worm]==0)

	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.levels = [3,2,1,0]
	s.muted = true
	s.brass = 100000
	s.projects[0] = 2
	game.island.populate(s)
	game._process(1)
	var core: Node3D = game.island.core_wheel
	for i in 480:
		if i==120: s.shift(true)
		if i==240: s.wind()
		game._process(1.0/60)
		for site in 3:
			var parts: Array = game.island.takeoffs[site]
			var teeth := 12 if site==2 else 15
			contact(core,parts[1],40,teeth)
			contact(parts[1],parts[2],teeth,38)
	assert(s.drum_capacity(1,2)==4 and s.drum_capacity(1,1)==9)
	assert(s.invest(1,2,2))
	assert(s.drum_capacity(1,2)==4 and s.drum_capacity(1,1)==9)
	game._process(4)
	assert(s.overloaded() and s.speed==0 and is_inf(s.stage_seconds(1,2)))
	assert(s.torque()==6)
	assert("Reduction" in game.hud.stall_warning(s,1)[1])
	assert("Sunwheel" in game.hud.stall_warning(s,0)[0])
	var position: float = s.progress(4)
	var money: float = s.brass
	var phase := core.rotation.y
	game._process(28800)
	assert(s.progress(4)==position and s.brass==money and core.rotation.y==phase)
	assert(s.fit(1,1))
	game._process(1)
	assert(s.progress(4)>position and s.brass>money)
	assert(s.uncouple(1))
	position = s.progress(4)
	phase = core.rotation.y
	game._process(2)
	assert(s.progress(4)==position and core.rotation.y!=phase)
	check_lanes()
	check_full_stall()
	print("PASS: six live meshes | peak phase ",error," rad | stall, restart, clutch and worm reduction")
	quit()

# Sample every visible transform, including meshes outside the primary
# train. A wall-clock animation on a remote rotor must fail this check.
func check_full_stall():
	game.free()
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,3]
	s.couplings = [1,2,1,2,2]
	s.brass = 150000
	game.island.populate(s)
	game._process(12)
	s.shift(true)
	assert(s.invest(5,3,2))
	game._process(120)
	assert(s.overloaded() and s.speed==0 and s.phase_index(8)==1)
	var still := {}
	for node in game.island.find_children("*","Node3D",true,false):
		if node.is_visible_in_tree(): still[node] = node.global_transform
	for i in 13:
		game._process(0.137)
		for node in still:
			assert(node.global_transform.is_equal_approx(still[node]),str(node.get_path()))
	s.shift(false)
	game._process(0.5)
	var active := 0
	for node in still:
		if not node.global_transform.is_equal_approx(still[node]): active += 1
	assert(active>100 and s.speed>0)
	print("Sun core stall held ",still.size()," transforms, restarted ",active)

# Every comparison in the stage panel must predict the sign of
# acceleration at rest, even when two other drums share the motor.
func check_loads():
	var checked := 0
	for fast in [false,true]:
		for a in 3:
			for b in 3:
				for c in 3:
					var s := State.new()
					s.levels = [3,2,3,1]
					s.projects = [2,1,2,0,0]
					s.brass = 20000
					s.drive = fast
					for region in [1,2,3]:
						assert(s.invest(region,s.projects[region-1]))
						var job: Dictionary = s.jobs[region+3]
						if region>1:
							job.left = job.handoff
							assert(s.change_cam(job))
					s.couplings = [a,b,c,0,0]
					for region in [1,2,3]:
						for slot in [1,2]:
							var trial = s.simulation_copy()
							var capacity: float = s.drum_capacity(region,slot)
							assert(trial.fit(region,slot))
							trial.advance(0.025)
							assert((trial.speed>0)==(capacity>s.holding(s.jobs[region+3].drag)))
							checked += 1
	print("Drum forecasts from rest ",checked)

# The turntable must remain on the underside of the deck, even when
# deployment pauses. Check the baked hulls, including their shoes.
func check_lanes():
	var s = game.state
	var city = game.island
	var map = city.districts
	assert(not map.sky_lanes.visible)
	s.levels[2] = 3
	map.refresh(s,true)
	assert(map.unfolding and map.sky_lanes.get_parent()==city.distribution)
	var origin: float = s.output_angle
	var bounds := AABB()
	for part in map.fleet[0].get_children():
		if part is MeshInstance3D and not part.mesh is QuadMesh:
			bounds = bounds.merge(part.transform*part.get_aabb())
	assert(absf(bounds.position.y-(map.HULL_BASE-map.SHOE))<0.00001)
	for i in 101:
		s.output_angle = origin+map.LANE_STROKE*i/100.0
		city.tick(0,s)
		assert(absf(map.sky_lanes.global_position.y-city.KEEL_Y)<0.00001)
		var boat: Node3D = map.fleet[0]
		var pose := boat.global_transform
		city.tick(3.0,s)
		assert(boat.global_transform.is_equal_approx(pose))
		if not boat.visible: continue
		var bottom: Vector3 = boat.to_global(Vector3.UP*bounds.position.y)
		var top: Vector3 = boat.to_global(Vector3.UP*bounds.end.y)
		var rail: Vector3 = map.sky_lanes.to_global(Vector3.UP*(map.RAIL_Y+map.RAIL_HEIGHT/2))
		assert(absf(bottom.y-rail.y)<0.00001)
		if top.y>city.KEEL_Y:
			assert(bottom.slide(Vector3.UP).length()+bounds.position.z>6.3)
	assert(not map.unfolding and map.sky_lanes.scale.is_equal_approx(Vector3.ONE))
	for i in 361:
		s.output_angle = origin+TAU*8*i/360.0
		city.tick(0,s)
		for j in 2:
			var pos: Vector3 = map.fleet[j].global_position.slide(Vector3.UP)
			var expected: Vector3 = city.ring_point(s.output_angle/8+PI*j,map.LANE_RADIUS)
			assert(pos.distance_to(expected)<0.00001)
	print("Sky lanes | 101 lift positions, 361 paired vessel positions on the 18:144 race")
