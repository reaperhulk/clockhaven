extends "res://tests/windlass.gd"
## Turn the tower while saving, then follow the growing blade at its face.
const Map = preload("res://archipelago.gd")
var tip := Vector3.ZERO
var error := 0.0
var folded_tip := Vector3.ZERO

func blade() -> Vector2:
	var part: MeshInstance3D = sails.get_child(0)
	var weight := part.get_blend_shape_value(0) if part.get_blend_shape_count() else 0.0
	return game.screen_point(sails.to_global(tip.lerp(folded_tip,weight)))

func check_payment(s):
	var copy = s.simulation_copy()
	copy.cancel_order()
	assert(copy.turn_dial(1,1)==0 and copy.stage(1,2))
	assert(copy.progress(4)==s.progress(4))
	copy.brass = copy.order_price()-0.1
	var angle: float = copy.shafts[0]
	copy.advance(0.5,1)
	assert(copy.jobs.has(4) and not copy.couplings[0] and copy.shafts[0]==angle)
	copy.release_rim(1)
	assert(copy.couplings[0]==2 and not copy.phase_index(4))

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	film = OS.get_environment("SAIL_GRIP_FILM")
	if film:
		DirAccess.make_dir_recursive_absolute(film)
		cursor = preload("res://tests/pointer.gd").new()
		game.hud.add_child(cursor)
	var s = game.state
	s.muted = true
	s.levels = [3,2,0,0]
	s.projects[0] = 2
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.fly_to(1)
	settle()
	collar = game.find_child("Windlass",true,false)
	sails = game.find_child("Sails",true,false)
	outlet = game.find_child("SailPinion",true,false)
	post_drive = game.find_child("SailRiser",true,false)
	axle = game.find_child("SailAxle",true,false)
	var top := []
	var mesh: ArrayMesh = sails.get_child(0).mesh
	var installed: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var folded: PackedVector3Array = mesh.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX]
	for j in installed.size():
		var v := installed[j]
		if v.z>1.7 and absf(v.y-0.155)<0.00001 and not top.has(v):
			top.append(v)
			folded_tip += folded[j]/4
	assert(top.size()==4)
	for v in top: tip += v/4
	assert(tip.is_equal_approx(Map.SAIL_TIP))
	s.brass = 317
	assert(s.stage(1,1) and s.turn_rim(1,6)==5.5)
	assert(not game.dial_ready() and s.turn_dial(1,1)==0)
	game._process(0)
	s.brass = 320
	target = game.dial_mark(s.dial_remaining(1)/3)
	for i in 10: await sample(game.dial_mark(),false)
	assert(game.dial_ready())
	button(game.dial_mark(),true)
	assert(game.turning_dial)
	for i in 30:
		var p: Vector2 = game.dial_mark(0.044)
		move(p)
		await sample(p,true)
		if i==10: check_payment(s)
		if not game.dial_ready(): break
	button(target,false)
	assert(s.order==1 and s.phase_index(4)==1 and is_equal_approx(s.progress(4),0.4))
	assert(not s.jobs.has(4) and s.turn_dial(1,1)==0 and worst<0.01)
	for i in 12: await sample(target,false)
	var plan = s.compare_plan()
	for slot in [1,2]:
		var trial = s.simulation_copy()
		assert(trial.stage(1,slot))
		trial.advance(plan.funding.x+0.01)
		assert(trial.phase_index(4)==1 and trial.jobs[4].drag==s.LIFTS[0][2][3])
		trial.advance(plan.times[slot-1]-plan.funding.x-0.011)
		assert(trial.jobs.has(4))
		trial.advance(0.002)
		assert(trial.complete(1))
	s.brass = s.order_price()
	game._process(0.01)
	assert(not s.order and s.phase_index(4)==1 and not s.sail_remaining())
	while s.progress(4)<0.73: game._process(1.0/60)
	var heading: float = game.yaw
	var tilt: float = game.pitch
	var views := 0
	for pitch in [0.3,0.6,0.95]:
		game.pitch = pitch
		for j in range(-180,180,10):
			game.yaw = deg_to_rad(j)
			game.update_camera()
			if not game.sail_ready():
				assert(not game.on_sail(blade()))
				continue
			assert(game.on_sail(blade()) and blade().distance_to(game.sail_mark())<0.002)
			views += 1
	assert(views>35)
	game.yaw = heading
	game.pitch = tilt
	game.update_camera()
	assert(game.sail_ready())
	for i in 12: await sample(blade(),false)
	var p := blade()
	var stop: Vector2 = game.sail_mark(s.sail_remaining())
	assert(game.on_sail(p) and is_same(game.hud.target(p),"rim"))
	button(p,true)
	assert(game.pulling_sail and not s.couplings[0])
	var angle: float = s.shafts[0]
	var mark: float = s.turns[0][0]
	for i in 100:
		p = game.sail_mark(minf(0.058,s.sail_remaining()))
		if i==15:
			move(game.sail_mark(-0.08))
			var held: float = s.shafts[0]
			move(blade())
			assert(is_equal_approx(s.shafts[0],held))
		move(p)
		if not game.sail_ready(): break
		await sample(p,true)
		error = maxf(error,p.distance_to(blade()))
		assert(stop.distance_to(game.sail_mark(s.sail_remaining()))<0.01)
		assert(absf(s.shafts[0]-angle-(s.turns[0][0]-mark)*s.gearing(1))<0.00001)
	assert(not game.pulling_sail and error<0.01 and s.couplings[0]==1)
	assert(is_equal_approx(s.progress(4),s.SAIL_STOP))
	button(p,false)
	for i in 22: await sample(p,false)
	assert(s.progress(4)>s.SAIL_STOP and not s.complete(1))
	print("PASS: Sail grip | early cam and payment | tip error ",error," px | phase ",mesh_error)
	quit()
