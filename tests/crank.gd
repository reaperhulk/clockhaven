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
	assert(game.hud.stroke_tip(s).contains("60° clockwise"))
	for i in taps: press(Vector3(0,0.24,4.34),"wind")
	assert(s.brass==taps*2)
	var previous := forward
	for j in fps:
		game._process(1.0/fps)
		var angle: float = -city.handwheel.rotation.y
		assert(angle>=previous-0.00002,"Ratchet drove the wheel backwards during take-up")
		assert(absf(angle-maxf(forward,city.crank_angle))<0.00002)
		assert(absf(game.hud.starter_travel(s).x-angle)<0.00002)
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
		assert(game.hud.visible_brass(s)==minf(s.cost(0),teeth*s.starter_value()))
		assert(absf(city.starter_credit(s)-angle/s.CLICK)<0.00001)
		if not suns: assert(absf(city.last_charge-angle/TAU)<0.00001)
		elif teeth<count: assert(city.last_charge<1)
		last = angle
	assert(city.crank_angle==s.crank and city.last_charge==1 and game.ratchet-start==count)

# Change gear during take-up, cruise and braking. Compare the actual
# output shaft against the forward handle travel at each selected ratio.
func check_tap_shifts(fps: int):
	var s = preload("res://kingdom.gd").new()
	s.muted = true
	game.state = s
	var city = game.island
	city.crank_angle = 0
	game._process(0)
	if not game.inspecting: game.act("inspect")
	var slack: float = s.PAWL_PITCH*0.8
	s.turn_crank(-slack)
	game._process(0)
	for j in 6: game.act("wind")
	var output := 0.0
	var forward := 0.0
	var peak := 0.0
	var changes := 0
	for frame in fps:
		if frame in [0,roundi(fps*0.16),roundi(fps*0.35),roundi(fps*0.67)]:
			assert(city.taps_pending())
			game.act(["drive","shift","shift","hand"][changes])
			changes += 1
			game._process(0)
			assert(absf(city.motion-output)<0.00001)
			assert(s.drive==(changes%2==1))
			var area: Rect2 = game.hud.notice_area()
			assert(area.has_area())
			for wheel in city.pairs[int(s.drive)].slice(1):
				assert(not area.grow(800/game.zoom).has_point(game.screen_point(wheel.global_position)))
		var before: float = city.motion
		game._process(1.0/fps)
		var travel := maxf(0,city.crank_angle)
		output += (travel-forward)*2*s.ratio(s.drive)
		var readout: Vector3 = game.hud.starter_travel(s)
		assert(readout.is_equal_approx(Vector3(travel,2*travel,output)))
		assert(city.motion>=before-1e-8 and absf(city.motion-output)<0.00001)
		var pair: Array = city.pairs[int(s.drive)]
		var teeth: Vector2i = s.PAIRS[int(s.drive)]
		var phase: float = (PI-pair[1].rotation.y)*teeth.x+(TAU-pair[2].rotation.y)*teeth.y
		peak = maxf(peak,absf(wrapf(phase-PI,-PI,PI)))
		forward = travel
	assert(peak<0.0001 and changes==4 and not city.taps_pending())
	assert(is_equal_approx(output,s.output_angle) and s.brass==s.cost(0))
	game.act("home")
	print("Queued shifts | ",fps," fps | peak tooth phase error ",peak," rad")

func check_takeover(fps: int):
	var s = preload("res://kingdom.gd").new()
	s.muted = true
	game.state = s
	var city = game.island
	city.crank_angle = 0
	game._process(0)
	var count: int = game.ratchet
	for i in 3: game.act("wind")
	game._process(1.0/fps)
	var held: float = city.crank_angle
	button(grip(held),true)
	assert(game.winding)
	game._process(0.35)
	assert(city.crank_angle==held)
	# Reverse across one whole pawl and a further quarter tooth. Only
	# that final quarter needs taking up when the player changes direction.
	var pitch: float = s.PAWL_PITCH
	for pair in [[0.01,0.01],[-1.25*pitch,0.01],[-pitch,0.01],[0.0,pitch],[pitch,2*pitch]]:
		var offset: float = pair[0]
		var pos: float = held+offset
		move(grip(pos))
		game._process(1.0/fps)
		assert(absf(city.crank_angle-pos)<0.00001)
		var driven: float = held+pair[1]
		assert(absf(angle_difference(-city.handwheel.rotation.y,driven))<0.00001)
		assert(s.brass==6 and is_equal_approx(s.input_angle,TAU))
		assert(game.ratchet-count==floori(driven/s.CLICK))
	# Cross the last prepaid tooth and push another quarter click.
	var end: float = city.tap_target+s.CLICK/4
	move(grip(end-1.0))
	button(grip(end),false)
	game._process(0)
	assert(not city.taps_pending() and is_equal_approx(s.stroke,s.CLICK/4))
	assert(s.brass==6 and game.ratchet-count==3)
	assert(is_equal_approx(city.last_charge,3.25/6.0))

func check_early_fit():
	game.act("home")
	var s = preload("res://kingdom.gd").new()
	s.muted = true
	game.state = s
	var city = game.island
	city.crank_angle = 0
	game._process(0)
	var count: int = game.ratchet
	for i in 6: game.act("wind")
	var dt := 1.0/30
	game._process(dt)
	drag(game.bench_source(),game.mount_point(0))
	assert(s.jobs.has(0) and city.taps_pending())
	# Six clicks at 90 rpm plus the half-click braking allowance.
	var stop := 6.5/9.0
	var elapsed := dt
	while elapsed+dt<stop:
		game._process(dt)
		elapsed += dt
		assert(s.progress(0)==0.0 and s.speed==0.0)
		assert(game.hud.visible_brass(s)==(game.ratchet-count)*s.starter_value())
		assert(absf(angle_difference(-city.handwheel.rotation.y,city.crank_angle))<0.00001)
		assert(absf(city.last_charge-city.crank_angle/TAU)<0.00001)
	var reference = preload("res://kingdom.gd").new()
	for i in 6: reference.wind()
	assert(reference.buy(0))
	reference.advance(elapsed+dt-stop)
	game._process(dt)
	assert(not city.taps_pending() and game.ratchet-count==6)
	assert(s.speed>0 and absf(s.speed-reference.speed)<0.00001)
	assert(absf(s.progress(0)-reference.progress(0))<0.00001)

func check_book():
	var s = preload("res://kingdom.gd").new()
	s.rewinds = 3
	s.suns = 1
	s.muted = true
	game.state = s
	game.island.crank_angle = 0
	game.act("home")
	game._process(0)
	game.act("ledger")
	# Cap the final payout when the era multiplier leaves a partial click.
	assert(game.hud.starter_payout(s)==8)
	game.act("wind")
	assert(game.hud.starter_payout(s)==4)
	game.act("wind")
	game._process(0.13)
	assert(game.hud.visible_brass(s)==8 and s.brass==12)
	game.hud.queue_redraw()
	await process_frame
	await process_frame
	assert(not game.hud.hits.has("wind") and game.hud.hits.has(0))
	var point: Vector2 = game.hud.hits[0].get_center()
	button(point,true)
	button(point,false)
	assert(s.jobs.has(0) and s.progress(0)==0 and game.hud.visible_brass(s)==8)
	game._process(0.2)
	assert(s.progress(0)>0 and game.hud.visible_brass(s)==0)
	print("Book | 8 earned, 4 queued, prepaid lift starts on last click")

# Integer pointer coordinates can turn a physical quarter turn into
# slightly more than 90 degrees. Include the last sample on release.
func check_pixel_turns():
	var original = game.state
	var yaw: float = game.yaw
	var city = game.island
	game.act("home")
	game._process(2)
	for frames in [3,4,15,60]:
		for view in 16:
			var s = preload("res://kingdom.gd").new()
			s.muted = true
			game.state = s
			city.crank_angle = 0
			game.yaw = TAU*view/16
			game._process(0)
			game.update_camera()
			var start: int = game.ratchet
			button(grip(0).round(),true)
			for i in range(1,frames):
				move(grip(TAU*i/frames).round())
				game._process(1.0/60)
				assert(absf(s.crank-TAU*i/frames)<0.025)
			button(grip(0).round(),false)
			check_alignment(TAU,TAU)
			assert(s.brass==12 and game.ratchet-start==6)
	var elevation: float = game.pitch
	for view in 12:
		for pitch in [0.6,0.86,1.2]:
			var s = preload("res://kingdom.gd").new()
			game.state = s
			s.muted = true
			city.crank_angle = 0
			game.yaw = TAU*view/12
			game.pitch = pitch
			game._process(0)
			game.update_camera()
			var ticks: int = game.ratchet
			for click in range(1,7):
				var angle: float = s.crank
				var turn: float = s.next_click_travel()
				button(grip(angle).round(),true)
				assert(game.holding_knob)
				move(grip(angle+turn*0.5).round())
				button(grip(angle+turn).round(),false)
				assert(s.brass==2*click and game.ratchet==ticks+click)
				assert(is_equal_approx(s.input_angle,2*s.CLICK*click+2*s.stroke))
				assert(absf(s.crank-s.CLICK*click)<0.025)
				game._process(0)
	# A near miss outside the marker or a reversal inside it must
	# preserve the fractional stroke without awarding any brass.
	for trial in ["short","outside","reverse"]:
		var s = preload("res://kingdom.gd").new()
		game.state = s
		s.muted = true
		game.yaw = 0
		game.pitch = 0.86
		city.crank_angle = 0
		game._process(0)
		game.update_camera()
		button(grip(0),true)
		var angle := deg_to_rad(57 if trial=="short" else 59)
		var end := grip(angle)
		if trial=="outside":
			var center: Vector2 = game.screen_point(city.handle.global_position+Vector3.UP*city.GRIP.y)
			end += (end-center).normalized()*7
		if trial=="reverse": move(grip(deg_to_rad(59.5)))
		button(end,false)
		assert(s.brass==0 and s.stroke>0 and absf(s.crank-angle)<0.00001)
	print("PASS: 216 rounded releases at six winding stops")
	game.pitch = elevation
	game.state = original
	city.crank_angle = 0
	game.yaw = yaw
	game._process(0)
	game.update_camera()
	var center: Vector2 = game.screen_point(city.handle.global_position+Vector3.UP*city.GRIP.y)
	button(grip(0),true)
	move(center+2*(grip(0)-center))
	button(center+2*(grip(0.84*PI)-center),false)
	check_alignment(0,0)

# Repeat a partial stroke at three funding stops. The click stays put
# through the reverse stroke, including on the wider city camera.
func check_powered_grip():
	for id in [1,2,3]:
		var s = preload("res://kingdom.gd").new()
		s.muted = true
		s.levels = [[2,0,0,0],[3,2,0,0],[3,2,3,0]][id-1]
		s.projects = [[0,0,0,0,0],[3,0,0,0,0],[3,3,0,0,0]][id-1]
		game.state = s
		s.brass = s.workshop_grip_price(id)
		assert(s.plan_workshop(id))
		s.seat(id,100)
		if id==3: s.turn_bell_ring(100)
		else: s.turn_bearing(id,100)
		s.shift(true)
		s.speed = s.steady_speed(true)
		game.island.populate(s)
		game.act("home")
		game._process(0)
		var hud = game.hud
		var tip: String = hud.workshop_wait(s,id)
		assert(tip.begins_with("Blue handle in" if id==3 else "Shutter in"))
		assert(hud.workshop_clicks==(6 if id==1 else 3))
		if id<3: assert(tip.contains("Space ×%d" % hud.workshop_clicks))
		var forecast: Vector2 = hud.workshop_rows[1]
		var queued = s.simulation_copy()
		for i in hud.workshop_clicks: assert(queued.queue_wind())
		queued.advance(forecast.x-0.002)
		assert(queued.workshop_order==id)
		queued.advance(0.004)
		assert(queued.jobs.has(id))
		queued.advance(forecast.y-forecast.x)
		assert(queued.levels[id]==1)
		button(grip(0),true)
		assert(game.winding and game.holding_knob)
		move(grip(deg_to_rad(15)))
		assert(hud.winding_hint(s).contains("25% complete") and hud.click_degrees(s)==45)
		move(grip(deg_to_rad(5)))
		assert(hud.winding_hint(s).contains("slack") and hud.click_degrees(s)==55)
		move(grip(deg_to_rad(59)))
		assert(s.reserve==0)
		move(grip(deg_to_rad(61)))
		button(grip(deg_to_rad(61)),false)
		assert(s.reserve==s.winding_charge() and hud.click_degrees(s)==59)
		s.reserve = s.CAPACITY
		assert(hud.winding_hint(s)=="Spring full")
	print("Powered crank | three workshop stops, travel including slack and queued payment")

# Drag from eight points around the knob to the highlighted payout
# with integer pointer positions. Compare six regrips with a full turn.
func check_offset_grips():
	var original = game.state
	var yaw: float = game.yaw
	var pitch: float = game.pitch
	var count := 0
	var peak := 0.0
	for view in 12:
		game.yaw = TAU*view/12
		for elevation in [0.28,0.6,0.86,1.2]:
			game.pitch = elevation
			game.update_camera()
			for direction in 8:
				for steps in [12,60,0]:
					var s = preload("res://kingdom.gd").new()
					game.state = s
					s.muted = true
					game.island.crank_angle = 0
					game._process(0)
					var ticks: int = game.ratchet
					var offset := Vector2.from_angle(direction*TAU/8)*(13 if steps==60 else 8)
					var samples: int = steps if steps else 12
					for click in (6 if steps else 1):
						var a: float = s.crank
						var arc: float = s.next_click_travel() if steps else TAU
						var p := (grip(a)+offset).round()
						button(p,true)
						assert(game.winding and game.holding_knob)
						if steps==12 and not click:
							# Reverse less than a tooth. The same forward
							# stroke must only take up the slack.
							var short := (grip(a+arc/6)+offset*5/6).round()
							move(short)
							var before: float = s.input_angle
							move(p)
							move(short)
							assert(before>0 and is_equal_approx(s.input_angle,before) and not s.brass)
						for i in range(1,samples+1):
							var t := float(i)/samples
							p = (grip(a+arc*t)+offset*(1-t)).round()
							move(p)
						var held: float = s.crank
						move(p)
						assert(s.crank==held)
						button(p,false)
						var clicks: int = click+1 if steps else 6
						assert(s.brass==2*clicks and game.ratchet==ticks+clicks)
						assert(is_equal_approx(s.input_angle,2*(clicks*s.CLICK+s.stroke)))
						game._process(0)
						peak = maxf(peak,p.distance_to(grip(s.crank)))
						count += 1
	assert(count==4992 and peak<1)
	print("Off-center crank | ",count," strokes | peak error ",peak," px")
	game.state = original
	game.yaw = yaw
	game.pitch = pitch
	game.island.crank_angle = 0
	game._process(0)
	game.update_camera()

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	check_pixel_turns()
	check_offset_grips()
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
	assert(game.hud.bench_cues(s)[0].detail.contains("slack"))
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
	assert(game.hud.stroke_tip(s).contains("30° clockwise for +2 brass"))
	assert(game.hud.bench_cues(s)[0].detail.contains("30°"))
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
		check_takeover(fps)
		check_tap_shifts(fps)
	check_early_fit()
	await check_book()
	check_powered_grip()
	print("PASS: crank alignment, partial strokes, reversal, coalesced release and hub crossings")
	quit()
