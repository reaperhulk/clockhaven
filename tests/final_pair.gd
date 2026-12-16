extends "res://tests/roof_view.gd"

func check_pair(id: int):
	site = id
	game.state = State.new()
	var s = game.state
	s.muted = true
	s.levels = [5,4,0,0] if id==1 else [5,5,4,0]
	s.projects[0] = 3
	var city = game.island
	city.populate(s)
	game.act("home")
	settle()
	game._process(.1)
	assert(s.plan_workshop(id))
	s.seat(id,100)
	s.brass = ceili(s.cost(id)*.44)
	game._process(.01)
	focus_key()
	settle()
	game._process(.01)
	assert(game.roof_focused and game.band_ready())
	var label: String = s.NAMES[id]
	await photo(label+"-gold")
	var gold: Vector2 = game.follower_handle()[1]
	button(gold,true)
	assert(game.turning_band and game.seating==id)
	var center: Vector2 = game.band_center()
	var radius: Vector2 = Vector2(1,game.view_sine)*game.band_radius()
	var stop: float = game.follower_stop_angle()
	var travel: float = s.follower_remaining()
	for k in range(1,49):
		game._process(1./60)
		gold = center+radius*Vector2.from_angle(stop+travel*(1-k/48.))
		move(gold)
	button(gold,false)
	game._process(.01)
	assert(s.final_stroke(id) and not s.can_seat(id))
	assert(game.hud.workshop_wait(s,id).begins_with("Copper wheel"))
	var price := ceili(s.cost(id)*.76)
	s.brass = price-.01
	assert(s.seat(id,1)==0)
	s.brass = price
	game.hud.timer = 0
	game._process(.01)
	assert(s.can_seat(id))
	await photo(label+"-copper")
	var pair: Array = city.works_pairs[3] if id==1 else [city.jack_driver,city.jack_nut]
	var a: float = pair[0].rotation.y
	var b: float = pair[1].rotation.y
	var start: float = s.seated[id]
	var span: float = s.WORK[id][0]*.08
	# Press the displayed arrow's start and follow its elliptical arc.
	var axis: Vector3 = pair[0].global_position-pair[1].global_position
	var origin: float = PI/2+game.yaw-atan2(axis.x,axis.z)-span/2
	center = game.screen_point(game.socket_face(id))
	radius = Vector2(1,game.view_sine)*game.guide_radius()
	var pointer := center+radius*Vector2.from_angle(origin)
	button(pointer,true)
	assert(game.seating==id and not game.turning_band)
	for j in range(1,25):
		game._process(1./60)
		var angle := j*span/24
		pointer = center+radius*Vector2.from_angle(origin+angle)
		move(pointer)
		assert(absf(s.seated[id]-start-angle)<.00002)
		assert(absf(angle_difference(a-angle,pair[0].rotation.y))<.00002)
		assert(absf(angle_difference(b+angle*s.follower_ratio(id),pair[1].rotation.y))<.00002)
		if j==12:
			await photo(label+"-half")
			button(pointer,false)
			game.uncouple()
			assert(not s.can_seat(id) and s.plan_workshop(id))
			if OS.get_environment("PAIR_TEST_SAVES")=="1":
				assert(s.save_game()==OK)
				var restored := State.new()
				restored.restore(0)
				assert(restored.can_seat(id) and is_equal_approx(restored.seated[id],s.seated[id]))
			button(pointer,true)
	assert(not s.can_seat(id) and s.seat(id,1)==0)
	await photo(label+"-stop")
	var before: float = pair[0].rotation.y
	s.brass = s.cost(id)-.00001
	game._process(.001)
	assert(s.jobs.has(id) and game.seating==-1)
	var driver: Node3D = city.works_pairs[3][0] if id==1 else city.jack_driver
	assert(absf(angle_difference(before,driver.rotation.y))<.004)
	assert(is_equal_approx(s.roof_share(id),.4))
	button(pointer,false)
	focus_key()
	settle()
	game._process(30)
	assert(s.levels[id]==5 and not game.roof_focused)

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	for id in [1,2]: await check_pair(id)
	print("PASS: final pairs, hand travel, tooth ratios, regrip and takeover")
	quit()
