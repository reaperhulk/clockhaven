extends "res://tests/district_cam.gd"

func run():
	var folder := OS.get_environment("BRANCH_SHOTS")
	if folder: DirAccess.make_dir_recursive_absolute(folder)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game.automatic = false
	for id in [3,4,5]:
		await lift(id,30*(1<<(id-3)))
	print("PASS: Overview rims")
	quit()

func lift(id: int,hz: int):
	var s = rig(id,2 if id==3 else 3,false)
	game.state = s
	s.shift(false)
	s.fit(id,1)
	assert(s.toggle_cam(id))
	game.island.populate(s)
	game.act("home")
	settle()
	var rim = game.overview_rim
	await capture("rim%d"%id)
	assert(rim.site==id and game.hud.target(rim.pickup)=="hoist_rim")
	await capture("offer%d"%id,rim.pickup)
	var pose: Transform3D = game.camera.transform
	var axes := Vector2(rim.radius,rim.radius*game.view_sine)
	var start: float = ((rim.pickup-rim.center)/axes).angle()
	game._process(1./hz)
	button(rim.pickup,true)
	assert(game.turning_rim==id)
	var dt := 1./hz
	var key := id-1
	var unassisted: float = s.lift_path(s.simulation_copy(),id+3).finish
	var phase: float = s.shafts[key]
	var idle: float = s.turns[key][1]
	var peak := 0.
	var point: Vector2
	for i in range(1,hz+1):
		var theta := 2.4*i/hz
		point = rim.center+Vector2.from_angle(start+theta)*axes
		move(point)
		game._process(dt)
		assert(not s.couplings[key] and s.turns[key][1]==idle)
		assert(absf(s.shafts[key]-phase-theta)<.0001,str([id,i,s.shafts[key]-phase,theta,game.rim_budget]))
		var ring: Node3D = game.island.cranks[id+3]
		var error := absf(wrapf(ring.rotation.y+s.shafts[key],-PI,PI))
		peak = maxf(peak,error)
		if i==hz/2: await capture("held%d"%id,point)
	assert(peak<.00001 and absf(rim.travel-2.4)<.0001)
	var before: float = s.shafts[key]
	move(rim.center+Vector2.from_angle(start+2.)*axes)
	game._process(dt)
	move(point)
	button(point,false)
	assert(absf(s.shafts[key]-before)<.00001 and s.couplings[key]==1 and s.cam_slot(id)==2)
	assert(not game.turning_rim and not game.region and game.camera.transform==pose)
	await capture("release%d"%id)
	assert(rim.site==id)
	button(rim.pickup,true)
	start = ((rim.pickup-rim.center)/axes).angle()
	# A fast flick cannot spend another frame's budget.
	game._process(dt)
	before = s.shafts[key]
	for i in range(1,6):
		move(rim.center+Vector2.from_angle(start+i*.22)*axes)
	assert(s.shafts[key]-before<=s.rim_speed_limit(id)*dt+.00001)
	var duration := 1.+2*dt
	for i in range(1,4*hz):
		duration += dt
		game._process(dt)
		point = rim.center+Vector2.from_angle(start+1.1+3.*i/hz)*axes
		move(point)
		if not game.turning_rim: break
	assert(not game.turning_rim and s.couplings[key]==1 and s.cam_slot(id)==2)
	assert(is_equal_approx(s.progress(id+3),s.HAND_LIMIT))
	button(point,false)
	assert(not game.region)
	var trial = restore(s)
	var time = trial.lift_path(trial.simulation_copy(),id+3)
	trial.advance_offline(time.seconds+.01)
	assert(trial.output_slot(id)==2)
	var saved: float = unassisted-time.finish-duration
	assert(saved>1.)
	print("Overview ",id," | ",hz," Hz | peak error ",peak," rad | saved ",saved," s")
	if id==4: return
	# The heavy half has its own stop. Dropping it must return the
	# second pair selected by the cam, even after a saved game.
	game.state = trial
	game.island.populate(trial)
	await capture("second%d"%id)
	assert(rim.site==id and trial.hand_start(id)==.5)
	game._process(dt)
	button(rim.pickup,true)
	assert(game.turning_rim==id)
	start = ((rim.pickup-rim.center)/axes).angle()
	for i in range(1,4*hz):
		point = rim.center+Vector2.from_angle(start+3.*i/hz)*axes
		move(point)
		if not game.turning_rim: break
		game._process(dt)
	assert(not game.turning_rim and trial.couplings[key]==2)
	assert(is_equal_approx(trial.progress(id+3),.75))
	button(point,false)
	await capture("seated%d"%id)
	assert(not rim.site and not game.region)
