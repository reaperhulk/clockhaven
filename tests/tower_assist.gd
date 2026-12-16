extends "res://tests/dawn_assist.gd"

func contact(i: int, angle: float) -> Vector3:
	var wheel: Node3D = map.sites[i].chain[2]
	var dir := Vector3(cos(angle),0,sin(angle)).rotated(Vector3.UP,game.yaw)
	return wheel.global_position+Vector3.UP*.075+dir*.624

# Replay the heavy-to-light transition under continuous hand power.
# The governor can change reduction in the middle of a single push.
func transition(s):
	var previous := Vector3.ZERO
	for hz in [30,60,120]:
		var trial = s.simulation_copy()
		trial.governor = true
		trial.couplings[4] = 1
		trial.north_left = N.change_at(trial,trial.north_site)+.15
		var energy := 0.
		for step in hz:
			trial.advance(1./hz,0,false,4.8/hz)
			energy += trial.hand_work
			assert(trial.hand_work<=trial.HAND_TORQUE*4.8/hz+.00001)
		var result := Vector3(trial.speed,trial.north_left,energy)
		print("Crown cam | ",hz," Hz | motor rad/s, lift rad remaining, joules ",result)
		# Above hand speed the pawl can disengage partway through a
		# sample. Compare every replay to 30 Hz within 0.01 motor rpm,
		# 0.0001 hub radians and one millijoule respectively.
		if hz==30: previous = result
		else:
			assert(absf(result.x-previous.x)*60/TAU<.01)
			assert(absf(result.y-previous.y)<.0001)
			assert(absf(result.z-previous.z)<.001)
		assert(trial.couplings[4]==2)

func tower(i: int, weight: bool):
	var s = game.state
	s.north.fill(3)
	# Keep the busiest legal background around this link.
	s.north[9] = 0
	s.north[i] = 1
	for town in range(1,9):
		if s.north[N.PARENT[town]]!=3: s.north[town] = 0
	s.north_weights = 0
	s.brass = 1000000
	s.couplings[4] = 1
	s.governor = false
	s.speed = 0.
	map.begin(game,i,weight)
	settle()
	game._process(1.)
	assert(map.assist.available(game))
	if i==9: transition(s)
	var center: Vector2 = map.assist.center(game)
	var wheel: Node3D = map.sites[i].chain[2]
	var hub: Node3D = map.sites[i].hub
	var id: String = N.NAMES[i]+("-weight" if weight else "")
	var ring: MeshInstance3D = map.sites[i].weight
	check_slide(map.sites[i],ring,8 if i%2 else 12)
	assert(ring.is_visible_in_tree() and map.restoration.originals.has(ring))
	assert(Rect2(90,180,1100,450).has_point(center))
	for k in 12:
		var end := contact(i,TAU*k/12)+Vector3.UP*.11
		assert(not preload("res://tests/inspection.gd").obscured(map,end+game.camera.basis.z*24,end),id)

	await capture(id)
	var sign_y := -1. if i in [0,3,4,5,6] else 1.
	var start := -2.65 if sign_y<0 else -.5
	var p: Vector2 = game.screen_point(contact(i,start))
	click(p,true,false)
	assert(map.assist.held)
	# The wrong turn must do no work, even when reversed to the original tooth.
	move_to(game.screen_point(contact(i,start+sign_y*.3)))
	game._process(1./60)
	assert(s.hand_work==0 and map.assist.slack>.29)
	move_to(p)
	game._process(1./60)
	assert(s.hand_work<.0001)
	var base = s.simulation_copy()
	var first: float = s.shafts[4]
	last_angles.clear()
	var total := 0.
	for k in 60:
		var a := wheel.rotation.y
		var b := hub.rotation.y
		var shaft: float = s.shafts[4]
		p = game.screen_point(contact(i,start-sign_y*(k+1)*.045))
		move_to(p)
		game._process(1./60)
		var turn: float = s.shafts[4]-shaft
		assert(turn>0 and s.hand_work>0 and s.hand_work<=s.HAND_TORQUE*.04501)
		total += s.hand_work
		assert(absf(angle_difference(a,wheel.rotation.y)-2*sign_y*turn)<.00001)
		assert(absf(angle_difference(b,hub.rotation.y)-sign_y*turn)<.00001)
		var rise := N.fraction(s,i)
		if weight: rise = 1.-clampf(rise/.55,0,1)
		assert(absf(ring.position.y-lerpf(map.LOWER,map.sites[i].height-.87,rise))<.00001)
		check_meshes()
		if k==30 and i in [1,4,9]: await capture(id+"-pushing")
	base.advance(1.)
	var gain: float = (s.shafts[4]-first)/(base.shafts[4]-first)
	print("Push ",id," | ",total," J | travel ",gain)
	assert(gain>1 and s.reserve==0)
	click(p,false,false)
	game._process(.01)
	assert(not map.assist.held and s.hand_work==0)
	for tick in 600:
		if N.fraction(s,i)>=.52: break
		game._process(.1)
	assert(N.fraction(s,i)>=.52)
	await capture(id+"-mid")
	game._process(90)
	settle()
	assert(is_equal_approx(ring.position.y,map.LOWER if weight else map.sites[i].height-.87))
	assert(s.north[i]==2 and not map.assist.available(game))

# At the Forge, Overdrive exactly balances the 16 N·m tower.
# Only an external push starts it. Adding Speed defeats even that push.
func test_limit():
	var s = game.state
	s.north = [3,1,3,0,3,0,3,0,3,0]
	s.north_weights = 0
	s.brass = 1000000
	s.couplings[4] = 2
	s.speed = 0.
	map.begin(game,1)
	settle()
	assert(N.stalled(s) and map.assist.available(game))
	assert(is_equal_approx(s.shaft_capacity(false)/s.gearing(2),N.force(s,1)))
	for fast in [true,false]:
		s.shift(fast)
		var p: Vector2 = game.screen_point(contact(1,-.5))
		click(p,true,false)
		assert(map.assist.held)
		for step in 48:
			p = game.screen_point(contact(1,-.5-(step+1)*.045))
			move_to(p)
			game._process(1./60)
			if fast: assert(s.speed==0 and s.hand_work==0)
			else: assert(s.speed>0 and is_equal_approx(map.assist.torque(s),6.))
		await capture("blocked" if fast else "rescue")
		click(p,false,false)
		assert(map.assist.torque(s)==0)

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	open_gate()
	game._process(90)
	settle()
	for i in range(1,10):
		await tower(i,false)
		if i%2: await tower(i,true)
	await test_limit()
	print("PASS: tower assists | ",contacts," contacts | phase error ",worst)
	quit()
