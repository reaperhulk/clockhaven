extends "res://tests/inspection.gd"
## A successful press alone does not prove that the grip is visible.
const Pick = preload("res://orbit_pick.gd")
var eye := Pick.new()

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,3,0]
	s.couplings = [1,1,1,1,0]
	s.brass = 50000
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(4)
	game.flight.custom_step(4)
	assert(s.invest(4,3))
	var origin: float = game.yaw
	var held: float = s.shafts[3]
	var poses := 0
	for t in [0.351,0.47,0.599,0.637,0.73,0.817]:
		s.jobs[7].left = s.jobs[7].angle*(1-t)
		s.change_cam(s.jobs[7])
		for offset in [0.0,0.46,1.14,1.61]:
			s.shafts[3] = held+s.jobs[7].angle*t+offset*6
			game._process(0)
			for elevation in [0.28,0.6,0.87,1.14,1.4]:
				game.pitch = elevation
				for j in 24:
					game.yaw = origin+j*PI/12
					game.update_camera()
					if check_pose(s,game.island.districts):
						poses += 1
					else:
						print("Blocked at ",[t,offset,elevation,j])
	assert(poses==2880)
	print("PASS: Cloudspire sight lines ",poses)
	quit()

func check_pose(s, map) -> bool:
	var rail: bool = s.quay_drive(4)
	var point: Vector3
	var fleet: Node3D = map.lifts[4][3][0]
	if rail:
		var angle: float = (game.quay_key()+0.25)*TAU/6
		var local := Vector3.BACK.rotated(Vector3.UP,angle)*2.43+Vector3.UP*0.411
		assert(game.dial_mark().distance_to(game.screen_point(fleet.to_global(local)))<0.01)
		# The marker lies exactly on the seam of two strips. Probe
		# inside the enamel so the ray cannot slip between triangles.
		point = fleet.to_global(local.rotated(Vector3.UP,0.01))
	else:
		point = fleet.get_child(game.tow_mast()*2+1).get_node("TowGrip").global_position
		assert(game.dial_mark().distance_to(game.screen_point(point))<0.01)
	eye.found = false
	var hit := eye.pick(game.island,game.camera,game.screen_point(point))
	# The furthest point on the mast cap is hypot(0.235,0.15)
	# from the indicated drum center. Rail enamel is flush.
	if not eye.found or hit.distance_to(point)>(0.005 if rail else 0.28):
		print("Grip at ",point," obscured by ",hit," distance ",hit.distance_to(point))
		return false
	var line = map.lines[4]
	var path := PackedVector2Array()
	var travel: float = s.dial_remaining(4)/6
	for j in 17:
		var sample: Vector2 = game.dial_mark(travel*j/16)
		if not Rect2(15,120,1250,575).has_point(sample) or game.hud.torque_panel().grow(14).has_point(sample):
			print("Offscreen ",sample)
			return false
		path.append(sample)
	for i in 2:
		var tip: Vector2 = game.screen_point(line.ports[i])
		var axis: Vector2 = (tip-game.screen_point(line.ports[1-i])).normalized()
		var rect: Rect2 = game.hud.fitting_rect(tip,axis,game.hud.pair_outline(line,i))
		if not rect.has_area(): return false
		for sample in path:
			if rect.grow(14).has_point(sample): return false
	return true
