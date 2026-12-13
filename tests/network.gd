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
	var train: Train = Train.build(true,1)
	var worm := train.worm(Train.DRUM,2,48)
	assert(is_equal_approx(train.speeds[worm],1.0/18))
	assert(is_equal_approx(train.available(worm,3),54))
	assert(is_equal_approx(train.reflected_load(worm,54),3))
	train.clutch(Train.RACE,false)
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
	print("PASS: six live meshes | peak phase ",error," rad | stall, restart, clutch and worm reduction")
	quit()
