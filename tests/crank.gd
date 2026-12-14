extends "res://tests/rim.gd"
## Project the actual crank orbit into the window and drive it with
## pointer events. Returning the handle must leave the train stationary.
func grip(angle: float) -> Vector2:
	var city = game.island
	return game.screen_point(city.handle.global_position+city.GRIP.rotated(Vector3.UP,-angle))

func check_alignment(angle: float, travel: float):
	game._process(1.0/60)
	var city = game.island
	var actual: Vector2 = game.screen_point(city.handle.to_global(city.GRIP))
	assert(actual.distance_to(grip(angle))<0.01,"Knob drifted off the pointer")
	assert(absf(angle_difference(city.handwheel.rotation.y,-travel))<0.00002)
	assert(absf(game.state.input_angle-2*travel)<0.00002)
	assert(absf(city.last_charge-travel/TAU)<0.00002)
	assert(city.lamps.visible_instance_count==ceili(travel/game.state.CLICK-0.00001))

# A tap after reversing must carry the handle back to contact before
# advancing the wheel. Check each intermediate pose, including queued taps.
func check_return(taps: int, fps: int):
	var s = preload("res://kingdom.gd").new()
	s.muted = true
	game.state = s
	var city = game.island
	city.crank_angle = 0
	game._process(0)
	var forward: float = s.CLICK*0.4
	var reverse: float = s.PAWL_PITCH*0.8
	button(grip(0),true)
	move(grip(forward))
	move(grip(forward-reverse))
	button(grip(forward-reverse),false)
	check_alignment(forward-reverse,forward)
	assert(is_equal_approx(s.crank_slack,reverse))
	for i in taps: press(Vector3(0,0.24,4.34),"wind")
	assert(s.brass==taps*2)
	var previous := forward
	for j in fps:
		game._process(1.0/fps)
		var angle: float = -city.handwheel.rotation.y
		assert(angle>=previous-0.00002,"Ratchet drove the wheel backwards during take-up")
		assert(absf(angle-maxf(forward,city.crank_angle))<0.00002)
		assert(absf(city.last_charge-angle/TAU)<0.00002)
		previous = angle
	assert(is_equal_approx(previous,taps*s.CLICK))

# Queue a complete opening revolution with no intervening render.
# The model banks commands for saving, but the wheel, sound and lamps
# should cross each ratchet tooth together at every display rate.
func check_taps(fps: int, suns: int):
	var s = preload("res://kingdom.gd").new()
	s.suns = suns
	s.muted = true
	game.state = s
	var city = game.island
	city.crank_angle = 0
	game._process(0)
	var start: int = game.ratchet
	var count := ceili(s.cost(0)/s.wind_value())
	for i in count: game.act("wind")
	assert(s.brass==s.cost(0) and game.ratchet==start)
	var last := 0.0
	for i in fps:
		game._process(1.0/fps)
		var angle: float = -city.handwheel.rotation.y
		angle = last+angle_difference(last,angle)
		assert(angle>=last-0.00001 and angle-last<=TAU*1.5/fps+0.00001)
		assert(absf(angle-city.crank_angle)<0.00001)
		var teeth := floori(angle/s.CLICK+0.00001)
		assert(game.ratchet-start==teeth)
		assert(absf(city.starter_credit(s)-angle/s.CLICK)<0.00001)
		if not suns: assert(absf(city.last_charge-angle/TAU)<0.00001)
		elif teeth<count: assert(city.last_charge<1)
		last = angle
	assert(city.crank_angle==s.crank and city.last_charge==1 and game.ratchet-start==count)

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	game._process(0)
	# A subpixel return stroke with no motion event used to award a
	# whole forward click on release. Take up the slack one sample at a time.
	var tiny := 0.006
	assert(grip(0).distance_to(grip(-tiny))<1)
	button(grip(0),true)
	button(grip(-tiny),false)
	check_alignment(-tiny,0)
	assert(s.brass==0 and is_equal_approx(s.crank_slack,tiny))
	button(grip(-tiny),true)
	move(grip(0))
	check_alignment(0,0)
	move(grip(tiny))
	check_alignment(tiny,tiny)
	button(grip(tiny),false)
	assert(s.brass==0)
	var half: float = s.CLICK/2
	button(grip(tiny),true)
	assert(game.holding_knob and game.winding)
	move(grip(half))
	check_alignment(half,half)
	button(grip(half),false)
	game._process(2)
	check_alignment(half,half)
	assert(s.brass==0)
	# Regrab and reverse, then finish the first click with just a
	# release event, as on a device coalescing fast pointer samples.
	button(grip(half),true)
	move(grip(0))
	check_alignment(0,half)
	button(grip(half),false)
	check_alignment(half,2*half)
	assert(s.brass==2)
	button(grip(half),true)
	move(grip(half+PI))
	move(game.screen_point(game.island.handle.global_position+Vector3.UP*game.island.GRIP.y))
	button(grip(half),false)
	check_alignment(half,2*half)
	assert(s.brass==2)
	game.act("inspect")
	game.yaw = 1.85
	game.pitch = 0.61
	game.update_camera()
	button(grip(half),true)
	for i in range(1,51):
		var delta: float = s.CLICK*i/10
		move(grip(half+delta))
		check_alignment(half+delta,2*half+delta)
		assert(s.brass==2+2*floori(i/10.0))
	button(grip(half+s.CLICK*5),false)
	assert(s.brass==12 and is_zero_approx(s.stroke))
	# Four quarter-turn samples still describe a complete circle.
	# Check both sides of the signed angle wrap at different tilts.
	for yaw in [0.0,-1.42,2.1]:
		s = preload("res://kingdom.gd").new()
		s.muted = true
		game.state = s
		game.island.crank_angle = 0
		game.yaw = yaw
		game.pitch = 0.5 if yaw<0 else 1.05
		game._process(0)
		game.update_camera()
		button(grip(0),true)
		for j in range(1,5):
			move(grip(PI/2*j))
			check_alignment(PI/2*j,PI/2*j)
		button(grip(TAU),false)
		assert(s.brass==12,"A fast quarter turn was dropped")
	# Once coupled, the handle charges the spring without stepping
	# the input shaft or banking turns past the governor's stop.
	assert(s.buy(0))
	var input: float = s.input_angle
	for i in 18: s.turn_crank(s.CLICK)
	assert(s.reserve==s.CAPACITY and s.stroke==0 and s.input_angle==input)
	assert(s.turn_crank(-TAU)==0 and s.brass==0)
	for fps in [30,60,120]:
		for taps in [1,2]: check_return(taps,fps)
	# A true stationary tap still drives exactly one click.
	var tap := grip(game.island.crank_angle)
	button(tap,true)
	assert(game.holding_knob)
	move(tap)
	button(tap,false)
	assert(game.state.brass==6)
	for fps in [24,30,60,144]:
		for suns in [0,1,4]: check_taps(fps,suns)
	print("PASS: crank alignment, partial strokes, reversal, coalesced release and hub crossings")
	quit()
