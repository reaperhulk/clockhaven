extends RefCounted
const A = preload("res://aerostat.gd")
const N = preload("res://north.gd")

var audit := "--check-arrivals" in OS.get_cmdline_user_args()
var checked := 0
var worst := 0.
var peak_us := 0

func capture(t,title: String):
	var y = t.map.yard
	if t.output and y.inside and not y.overlook:
		# The replay pauses processing between gestures. Resolve the same
		# forecast the HUD would normally pick up on a later frame.
		y.finish_request()
		y.refresh_at = 0
		y.update_times(t.game.state,t.game)
		y.finish_request()
	await t.capture(title)

# Track one rigging guide from outside the carrier, so the slider
# and both end clearances remain visible at the same scale.
func inspect_weight(t,percent: int):
	var game = t.game
	var y = t.map.yard
	var view := [game.focus,game.yaw,game.pitch,game.zoom,game.hud.visible]
	var arm: Vector3 = y.carrier.global_transform.basis.z
	game.hud.hide()
	game.focus = y.docks[0].global_position+Vector3.UP*1.50
	game.yaw = atan2(arm.x,arm.z)+PI/8
	game.pitch = .14
	game.zoom = 2.55
	# Place the inspection lens just outside this ship. A distant
	# camera can put other districts in front of the guide.
	var near: float = game.camera.near
	game.camera.near = 30.5
	game.update_camera()
	await RenderingServer.frame_post_draw
	var img = t.root.get_texture().get_image()
	assert(img.save_png(OS.get_environment("NORTH_SHOTS").path_join("weight-%d.png"%percent))==OK)
	game.camera.near = near
	game.focus = view[0]
	game.yaw = view[1]
	game.pitch = view[2]
	game.zoom = view[3]
	game.hud.visible = view[4]
	game.update_camera()

func check_worker(s):
	var y = preload("res://planetary.gd").new()
	var before := A.angles(s)
	var balance: float = s.brass
	var start := Time.get_ticks_usec()
	y.update_times(s)
	var submit := Time.get_ticks_usec()-start
	assert(y.request>=0 and not y.times)
	for i in 3:
		y.held = i+3
		y.rig[i] = 3
		y.update_times(s)
		assert(not y.times)
		y.finish_request()
		y.update_times(s)
		y.finish_request()
		assert(y.times.assisted==A.arrivals(s,y.rig))
	y.held = -1
	y.rig.clear()
	y.update_times(s)
	assert(not y.times)
	y.finish_request()
	assert(y.times.arrivals==A.arrivals(s))
	assert(y.times.assisted==A.arrivals(s,{0:3,1:3,2:3}))
	assert(A.angles(s)==before and A.weight(s)==36. and s.brass==balance)
	print("Dock arrivals | first submission ",submit," us | changed and cancelled rig verified")

func check_arrivals(s,run := {},dock := -1,role := -1,tied := false):
	var before := A.angles(s)
	var balance: float = s.brass
	var start := Time.get_ticks_usec()
	var predicted := A.arrivals(s,run,dock,role,tied)
	peak_us = maxi(peak_us,Time.get_ticks_usec()-start)
	if "--time-docks" in OS.get_cmdline_user_args():
		var times := []
		for sample in 48:
			var begin := Time.get_ticks_usec()
			assert(A.arrivals(s,run,dock,role,tied)==predicted)
			times.append(Time.get_ticks_usec()-begin)
		times.sort()
		print("Quote ",predicted," median ",times[24]," p95 ",times[45])
	assert(A.angles(s)==before and balance==s.brass)
	var trial = s.simulation_copy()
	if run: assert(A.tie_all(trial,run))
	if dock>=0:
		if A.active(trial,dock): assert(A.stage_next(trial,dock,role,A.count(trial,dock)))
		else: assert(A.fit(trial,dock,role,A.count(trial,dock) if tied else -1))
	var pending := []
	for i in 3:
		if A.active(trial,i): pending.append(i)
		else: assert(predicted[i]==0.)
	for tick in range(1,2401):
		trial.advance(.1)
		for i in pending.duplicate():
			if A.active(trial,i): continue
			checked += 1
			pending.erase(i)
			worst = maxf(worst,absf(predicted[i]-tick*.1))
			assert(worst<.11,str([tick,i,predicted,worst]))
		if not pending: return
	assert(false,"A forecast lift never finished")

var train = preload("res://tests/silk.gd").new()

func check(t):
	var s = t.game.state
	var y = t.map.yard
	var previous = t.map.mill.fixed.back()
	for wheel in y.fixed:
		train.mesh(previous,wheel,32,32)
		previous = wheel
	var angle := A.angles(s)
	assert(absf(angle_difference(y.carrier.rotation.y,angle[2]))<.00001)
	assert(absf(angle_difference(y.sun.rotation.y,angle[0]))<.00001)
	assert(absf(angle_difference(y.ring.rotation.y,angle[1]))<.00001)
	for i in 3:
		var planet: Node3D = y.planets[i]
		var delta: Vector3 = planet.global_position-y.sun.global_position
		assert(absf(delta.length()-2.1)<.00001)
		var length: float = y.coils[i].scale.z
		assert(absf(length-y.stays[i].position.z)<.00001)
		assert(length/y.WINDINGS>.052 and length<=y.TRAVEL+.0001)
		if not A.active(s,i) or A.can_tie(s,i): assert(is_equal_approx(length,y.TRAVEL))
		var slider: MeshInstance3D = y.weights[i]
		var box := slider.get_aabb()
		assert(slider.position.y+box.position.y>0. and slider.position.y+box.end.y<.732)
		if A.active(s,i) and A.count(s,i)==2:
			assert(is_equal_approx(slider.position.y,.62-.50*A.fraction(s,i)))
			var size: Vector3 = y.fittings[i][2].scale
			assert(size.is_equal_approx(Vector3.ONE*size.x))
			assert(absf(size.x*size.y*size.z-smoothstep(0.,1.,A.fraction(s,i)))<.00001)
		var theta := atan2(delta.x,delta.z)
		var spin: float = y.carrier.rotation.y+planet.rotation.y
		var outside: float = A.SUN*(theta-y.sun.rotation.y)+A.PLANET*(theta+PI-spin)
		var inside: float = A.PLANET*(theta-spin)-A.RING*(theta-y.ring.rotation.y)
		assert(absf(angle_difference(outside,PI))<.00025)
		assert(absf(angle_difference(inside,PI))<.00025)
		var p: Vector2 = y.socket(t.game,i)
		assert(Rect2(48,108,692,555).has_point(p) and y.hit(t.game,p)==i,str([p,i]))

func shift(t,mode: int):
	var y = t.map.yard
	var s = t.game.state
	var initial := A.angles(s)
	var start: int = 2 if A.automatic(s) else int(A.high(s))
	t.pull(y.handle(t.game,start),y.handle(t.game,mode))
	assert((2 if A.automatic(s) else int(A.high(s)))==mode)
	for i in 3: assert(absf(initial[i]-A.angles(s)[i])<1e-7)

func remaining(s) -> float:
	var sample = s.simulation_copy()
	for j in 800:
		if A.total(sample)==12: return j*.25
		sample.advance(.25)
	return INF

# Replay the same beacon lift with and without the continuous gesture.
# Keep the timing and inputs of the two campaign routes independent.
func rigging(t):
	var game = t.game
	var y = t.map.yard
	var original = game.state
	var s = original.simulation_copy()
	var released: float = t.released
	var gestures: int = t.gaps.size()
	game.state = s
	var baseline := remaining(s)

	for cancel in [true,false]:
		t.click(y.spring(game,0),true,false)
		var initial := A.angles(s)
		for i in 3:
			if cancel:
				s.advance(.4)
				y.sync(t.map,s)
			if i: t.move_to(y.spring(game,i))
			assert(y.held==3+i and y.rig.size()==i+1)
			t.move_to(y.socket(game,i) if i!=1 else y.row(i).get_center())
			assert(y.reached and A.weight(s)==36.)
			if not cancel and i==1: await capture(t,"fleet-chain")
			if not cancel and i==2: await capture(t,"fleet-all")
		if audit and not cancel: check_arrivals(s,y.rig)
		var quote := A.preview(s,y.rig)
		assert(quote.z>0.)
		if cancel:
			assert(A.angles(s)!=initial)
			t.click(y.row(0).get_center(),false,false)
			assert(A.weight(s)==36. and y.rig.is_empty())
			s = original.simulation_copy()
			game.state = s
			y.sync(t.map,s)
			continue
		var expired = s.simulation_copy()
		expired.shafts[4] = A.limit(expired)+.0001
		var stays: Array = expired.fleet.stays.duplicate()
		assert(not A.tie_all(expired,y.rig) and expired.fleet.stays==stays)
		t.click(y.socket(game,2),false,false)
		assert(is_equal_approx(A.weight(s),27.) and A.angles(s)==initial and s.brass==original.brass)
		assert(A.forecast(s,A.high(s)).is_equal_approx(quote))
		assert(not A.tie_all(s,{0:3,1:3,2:3}))
	var tied := remaining(s)
	print("Beacon lift | unchanged %.2f s | three stays %.2f s"%[baseline,tied])
	assert(tied<baseline and is_finite(baseline))
	game.state = original
	t.released = released
	t.gaps.resize(gestures)

func thread_test(t):
	var game = t.game
	var y = t.map.yard
	var original = game.state
	var released: float = t.released
	var gestures: int = t.gaps.size()
	for target in [-1,1,0]:
		var s = original.simulation_copy()
		game.state = s
		assert(not A.fit(s,0,0,1))
		t.click(y.spool(0).get_center(),true,false)
		t.move_to(y.row(0).get_center() if target==1 else y.socket(game,0))
		if target==1: t.move_to(y.socket(game,1))
		assert(y.threaded==0 and s.fleet.is_empty())
		if target==0: await capture(t,"fleet-thread")
		s.advance(.6)
		y.sync(t.map,s)
		var point: Vector2 = y.spring(game,target) if target>=0 else Vector2(92,392)
		t.move_to(point)
		if target==0 and "--fleet-roles" in OS.get_cmdline_user_args():
			y.finish_request()
			y.refresh_at = 0
			y.update_times(s,game)
			y.finish_request()
			var tied := A.role_outlook(s,0,true)
			assert(y.times.outlook==tied and tied!=A.role_outlook(s,0))
			t.move_to(y.row(0).get_center())
			y.update_times(s,game)
			assert(not y.times)
			y.finish_request()
			assert(y.times.outlook==A.role_outlook(s,0))
			t.move_to(point)
		assert(s.fleet.is_empty())
		var before := A.angles(s)
		var price: float = s.brass
		t.click(point,false,false)
		assert(y.threaded==-1 and before==A.angles(s))
		if target==0:
			assert(A.active(s,0) and not A.can_tie(s,0))
			assert(is_equal_approx(price-s.brass,A.PRICE[0]))
			assert(is_equal_approx(A.weight(s),.3*A.WEIGHT[0]))
		else: assert(s.fleet.is_empty() and s.brass==price)
	game.state = original
	y.sync(t.map,original)
	t.released = released
	t.gaps.resize(gestures)

func try_landing(t,tow := false):
	var g = t.game
	var s = g.state
	var b = t.map.bridge
	assert(not s.Skyway.ready(s) and not s.Skyway.place(s,0))
	await capture(t,"trial-link")
	t.visit(b.LINK.get_center())
	assert(b.inside and not b.decks)
	# The final beacon can seat between mouse down and mouse up.
	var late = s.simulation_copy()
	assert(b.press(g,b.fleet_grip(1).get_center()) and b.testing and not b.dispatch)
	late.advance_offline(90.)
	var before: float = late.brass
	g.state = late
	b.release(g,b.point(g,1))
	g.state = s
	assert(late.Skyway.ready(late) and late.Skyway.trial(late)==1)
	assert(late.brass==before and not late.Skyway.spans(late))
	assert(late.Skyway.trial_tow(late))
	assert(late.Skyway.fit(late,2) and not late.Skyway.trial_tow(late))
	for k in [2,0]:
		t.wait_for_drive(t.decision)
		var hub: Vector2 = b.point(g,k)
		var load := A.load_at(s)
		var funds: float = s.brass
		var plan: bool = tow and k==0
		t.pull(b.fleet_grip(k).get_center() if plan else b.card(k).get_center(),hub)
		assert(s.Skyway.trial_tow(s)==plan)
		assert(s.Skyway.trial(s)==k and s.brass==funds and load==A.load_at(s))
		t.wait_for_drive(.1)
		var wheel: Node3D = b.samples[k]
		assert(wheel.visible and not s.Skyway.working(s))
		var angle := wheel.rotation.y
		var shaft: float = s.shafts[4]
		t.wait_for_drive(.6)
		var delta: float = (s.shafts[4]-shaft)*s.Skyway.ratio(k)
		assert(delta>0. and absf(angle_difference(angle-delta,wheel.rotation.y))<.00001)
		train.mesh(b.inlet.back(),wheel,32,s.Skyway.TEETH[k])
		t.pull(hub,hub)
		assert(not s.Skyway.spans(s))
		await capture(t,"trial%d"%k)
	var copy = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		copy = s.get_script().new()
		copy.restore(0.)
	assert(copy.Skyway.trial(copy)==0 and not copy.Skyway.ready(copy))
	copy.advance_offline(90.)
	assert(copy.Skyway.ready(copy) and not copy.Skyway.spans(copy))
	var fee: int = copy.Skyway.price(copy,0)
	var balance: float = copy.brass
	assert(copy.Skyway.trial_tow(copy)==tow)
	if tow:
		g.state = copy
		g._process(0.)
		var button: Vector2 = b.lift_button(b.point(g,0)).get_center()
		await capture(t,"tow-ready")
		var phase: float = b.samples[0].rotation.y
		copy.brass = fee-1
		t.pull(button,button)
		assert(not copy.Skyway.spans(copy) and copy.Skyway.trial_tow(copy) and copy.brass==fee-1)
		copy.brass = balance
		t.pull(button,button)
		assert(copy.Skyway.working(copy) and copy.Skyway.spans(copy)[0].mask==7)
		assert(copy.Skyway.spans(copy)[0].harness and not copy.Skyway.trial_tow(copy))
		b.sync(t.map,copy)
		assert(absf(angle_difference(phase,b.decks[0].drum.rotation.y))<.00001)
		g.state = s
		g._process(0.)
	else:
		assert(copy.Skyway.place(copy,0))
	assert(copy.brass==balance-fee)
	assert(copy.Skyway.trial(copy)==-1 and not copy.Skyway.fit(copy,1))
	t.visit(b.LINK.get_center())
	assert(t.map.yard.inside)
	print("PASS: two free Skyway trials during beacon lift")

func check_crew(original):
	var untrained = original.simulation_copy()
	for dock in 3:
		assert(not A.shift(untrained,2))
		assert(A.fit(untrained,dock,0))
		untrained.advance_offline(120.)
	assert(A.total(untrained)==3 and A.shift(untrained,2))
	assert(A.fit(untrained,0,0) and A.can_tie(untrained,0))
	var s = original.simulation_copy()
	for i in 3: assert(A.fit(s,i,i%2,0 if i==0 else -1))
	s.advance_offline(200.)
	assert(A.total(s)==3)
	for i in 3: assert(A.fit(s,i,i%2))
	s.advance(1.)
	var initial := A.angles(s)
	var at := A.fraction(s,0)
	assert(at>0. and A.shift(s,2))
	for i in 3: assert(absf(initial[i]-A.angles(s)[i])<1e-7)
	assert(s.fleet.tie_start[0]==at and not A.can_tie(s,0))
	assert(A.can_tie(s,1) and A.can_tie(s,2))
	assert(not A.tie_all(s,{1:1,2:0}) and not A.trained(s,1))
	if audit: check_arrivals(s)
	assert(A.shift(s,0) and not A.can_tie(s,0))
	s.advance_offline(200.)
	var trial = s.simulation_copy()
	assert(A.shift(trial,2))
	if audit: check_arrivals(trial,{},0,1)
	var before: float = trial.yield_per_turn()
	var expected: float = N.trade_gain(trial,2*A.TRADE)
	assert(A.fit(trial,0,1) and not A.can_tie(trial,0))
	assert(is_equal_approx(trial.yield_per_turn()-before,expected))
	assert(A.fit(s,0,0) and A.trained(s,0) and A.can_tie(s,0))
	assert(A.shift(s,2) and not A.can_tie(s,0))
	if audit: check_arrivals(s,{},1,1)

func pull_stay(t,i: int):
	var game = t.game
	var s = game.state
	var y = t.map.yard
	var source: Vector2 = y.pull_grip(i).get_center()
	var stop: Vector2 = y.pull_stop(i).get_center()
	assert(A.can_tie(s,i) and not A.trained(s,i))
	if i==0:
		assert("unlock Auto" in game.survey.goal(s,6,-1)[1])
		await capture(t,"grips")
		var trial = s.simulation_copy()
		game.state = trial
		t.click(source,true,false)
		trial.advance_offline(200.)
		assert(A.count(trial,i)==1 and A.fit(trial,i,0))
		t.click(stop,false,false)
		assert(A.can_tie(trial,i) and not A.trained(trial,i))
		assert(not A.auto_unlocked(trial) and not A.shift(trial,2))
		game.state = s
		y.sync(t.map,s)
		for miss in [source,y.row(i).get_center(),y.pull_stop(1).get_center()]:
			t.pull(source,miss)
			assert(not A.trained(s,i) and A.can_tie(s,i))
	t.wait_for_drive(t.decision)
	t.click(source,true,false)
	assert(y.held==3+i and y.pulling)
	for j in 10:
		t.move_to(source.lerp(stop,(j+1)/10.))
		t.wait_for_drive(.075)
		if i==0 and j==3: await capture(t,"grip-pull")
	assert(A.can_tie(s,i) and not A.trained(s,i))
	if i==0: await capture(t,"grip-seat")
	if audit: check_arrivals(s,y.rig)
	var initial := A.angles(s)
	var before := A.weight(s)
	var at := A.fraction(s,i)
	t.click(stop,false,false)
	assert(not y.pulling and y.held<0 and A.trained(s,i))
	assert(is_equal_approx(before-A.weight(s),.70*A.WEIGHT[0]))
	assert(s.fleet.tie_start[i]==at and A.angles(s)==initial)

# Recover after discovering Auto with three landed parts but no crew.
func pull_hub(t,stage: int):
	var g = t.game
	var s = g.state
	var y = t.map.yard
	var released: float = t.released
	var gestures: int = t.gaps.size()
	var center: Vector2 = y.handle(g,0)
	var loose := {0:stage,1:stage,2:stage}
	assert(g.survey.goal(s,6,-1)[0]=="Pull a ship to the center")
	assert(A.valid_run(s,loose))
	for i in 3:
		var start: Vector2 = y.socket(g,i)
		var eye: Vector2 = y.spring(g,i)
		var trial = s.simulation_copy()
		g.state = trial
		t.pull(start,start)
		t.pull(start,y.spring(g,(i+1)%3))
		t.pull(start,Vector2(742,410))
		assert(A.valid_run(trial,loose))
		t.click(start,true,false)
		assert(y.held==3+i and y.inward)
		t.move_to(center)
		assert(y.hub_drop and y.rig==loose)
		t.move_to(eye)
		assert(y.pin_drop and y.rig=={i:stage})
		if i==0: await capture(t,"hub-single")
		t.click(eye,false,false)
		assert(A.trained(trial,i) and not A.can_tie(trial,i))
		for other in 3:
			if other!=i: assert(A.can_tie(trial,other))
		g.state = s
	var late = s.simulation_copy()
	g.state = late
	t.click(y.socket(g,2),true,false)
	t.move_to(center)
	late.shafts[4] = A.limit(late)+.0001
	assert(not A.valid_run(late,loose))
	t.click(center,false,false)
	assert(late.fleet.stays==s.fleet.stays)
	g.state = s
	t.released = released
	t.gaps.resize(gestures)
	y.sync(t.map,s)
	await capture(t,"hub-offer")
	t.wait_for_drive(t.decision)
	var start: Vector2 = y.socket(g,2)
	t.click(start,true,false)
	assert(y.inward)
	for j in 12:
		t.wait_for_drive(.06)
		t.move_to(start.lerp(center,(j+1)/12.))
		if j==3: await capture(t,"hub-pull")
	assert(y.hub_drop and y.rig==loose and A.valid_run(s,loose))
	var before := A.arrivals(s)
	var after := A.arrivals(s,loose)
	if audit: check_arrivals(s,loose)
	await capture(t,"hub-preview")
	var angle := A.angles(s)
	var funds: float = s.brass
	t.click(center,false,false)
	assert(A.angles(s)==angle and funds==s.brass and not y.inward)
	assert(A.arrivals(s).is_equal_approx(after))
	for i in 3: assert(A.trained(s,i) and not A.can_tie(s,i))
	assert(is_equal_approx(A.weight(s),.9*A.WEIGHT[stage]))
	print("Hub pull | ",stage," | remaining ",before[before.max_axis_index()]," -> ",after[after.max_axis_index()])
	await capture(t,"hub-trained")

# Use the stationary grips on the first simultaneous untrained lifts.
func sweep_stays(t):
	var s = t.game.state
	var y = t.map.yard
	var a: Vector2 = y.pull_grip(0).get_center()
	var top: Vector2 = y.pull_stop(0).get_center()
	var bottom: Vector2 = y.pull_stop(2).get_center()
	assert(A.automatic(s) and A.total(s)==3)
	var loose := {0:1,1:1,2:1}
	assert(A.valid_run(s,loose))
	var released: float = t.released
	var gestures: int = t.gaps.size()
	for stale in [false,true]:
		var trial = s.simulation_copy()
		t.game.state = trial
		t.click(y.pull_grip(2).get_center(),true,false)
		t.move_to(bottom)
		for step in range(1,23): t.move_to(bottom.lerp(top,step/22.))
		assert(y.held==3 and y.rig==loose)
		t.move_to(bottom)
		assert(y.held==5 and y.rig==loose and A.valid_run(trial,y.rig))
		if stale:
			trial.shafts[4] = A.limit(trial)+.0001
			assert(not A.valid_run(trial,y.rig))
		t.click(bottom if stale else Vector2(740,335),false,false)
		assert(y.held==-1 and not y.pulling and not y.rig)
		assert(trial.fleet.stays==[-1,-1,-1] and trial.brass==s.brass)
	t.game.state = s
	t.released = released
	t.gaps.resize(gestures)
	y.sync(t.map,s)
	await capture(t,"sweep-offer")
	t.wait_for_drive(t.decision)
	t.click(a,true,false)
	for step in 10:
		t.move_to(a.lerp(top,(step+1)/10.))
		t.wait_for_drive(.075)
	assert(y.reached and y.rig.size()==1)
	await capture(t,"sweep-start")
	t.move_to(bottom)
	t.wait_for_drive(.5)
	assert(y.held==5 and y.rig==loose and A.valid_run(s,loose))
	var before := A.arrivals(s)
	var after := A.arrivals(s,y.rig)
	if audit: check_arrivals(s,y.rig)
	await capture(t,"sweep-preview")
	var angles := A.angles(s)
	t.click(bottom,false,false)
	assert(not y.pulling and not y.rig and angles==A.angles(s))
	assert(A.arrivals(s).is_equal_approx(after))
	assert(after[after.max_axis_index()]+20.<before[before.max_axis_index()])
	for i in 3: assert(A.crew(s,i) and not A.can_tie(s,i))
	print("Fleet sweep | ",before," -> ",after)
	await capture(t,"sweep-done")

func simultaneous(original):
	var s = original.simulation_copy()
	for i in 3: assert(A.fit(s,i,0,0))
	assert(not A.stage_next(s,0,1,0) and A.shift(s,2))
	var poor = s.simulation_copy()
	poor.brass = A.PRICE[1]-1
	assert(not A.stage_next(poor,0,1,0) and not poor.fleet.has("next_parts"))
	var cash: float = s.brass
	for i in 3:
		assert(not A.stage_next(s,i,1,1))
		assert(A.stage_next(s,i,1,0))
	assert(s.brass==cash-3*A.PRICE[1] and s.fleet.roles==[0,0,0])
	var stuck = s.simulation_copy()
	stuck.couplings[4] = 0
	stuck.advance_offline(180.)
	assert(A.total(stuck)==0 and stuck.fleet.next_parts==s.fleet.next_parts)
	assert(A.shift(s,0))
	var offline = s.simulation_copy()
	offline.advance_offline(180.)
	assert(is_finite(s.advance_to_dock()) and A.total(s)==3)
	assert(s.fleet.roles==[1,1,1] and not s.fleet.has("next_parts"))
	for i in 3:
		assert(not A.can_tie(s,i) and A.active(s,i) and absf(A.fraction(s,i))<.00001)
		assert(not A.unstage(s,i))
	assert(is_equal_approx(A.weight(s),.9*A.WEIGHT[1]))
	assert(is_finite(s.advance_to_dock()) and A.total(s)==6 and A.total(offline)==6)
	assert(offline.fleet.docks==s.fleet.docks)
	print("PASS: simultaneous pre-tied handoffs")

func queue_parts(t,teach := false):
	var game = t.game
	var s = game.state
	var y = t.map.yard
	var booked := 0
	for step in 1400:
		if A.total(s)==12: break
		var i := -1
		for dock in 3:
			if A.count(s,dock)<4 and not A.active(s,dock):
				i = dock
				break
			if i<0 and A.can_stage(s,dock): i = dock
		if i<0:
			if s.Skyway.accessible(s) and s.Skyway.trial(s)<0:
				assert(s.fleet.has("lead_beacon"))
				if not teach: assert(s.fleet.has("next_parts"))
				assert(not s.Skyway.ready(s))
				await try_landing(t,true)
				continue
			t.wait_for_drive(.2)
			continue
		t.wait_for_drive(t.decision)
		if A.count(s,i)==4: continue
		var role := int(i!=2)
		var start: Vector2 = y.spool(role).get_center()
		var pos: Vector2 = y.row(i).get_center()
		var live := A.active(s,i)
		if live and not A.can_stage(s,i): continue
		var stage := A.count(s,i)
		t.click(start,true,false)
		t.wait_for_drive(.5)
		if live and A.count(s,i)!=stage:
			t.move_to(pos)
			t.click(pos,false,false)
			assert(not A.active(s,i))
			continue
		if live and not booked: pos = y.socket(game,i)
		t.move_to(pos)
		var loose := live and A.can_tie(s,i)
		if loose:
			assert(teach and not A.trained(s,i))
			var poor = s.simulation_copy()
			poor.brass = A.PRICE[stage+1]-1.
			assert(not A.stage_next(poor,i,role,stage) and not A.trained(poor,i))
			assert(not A.stage_next(s,i,role,stage-1) and A.can_tie(s,i))
			var changed = s.simulation_copy()
			assert(A.stage_next(changed,i,1-role,stage) and changed.fleet.roles[i]==role)
			assert(A.crew(changed,i) and A.queued(changed,i)==1-role)
			changed.advance_offline(240.)
			assert(changed.fleet.roles[i]==1-role and A.count(changed,i)==stage+2)
			if audit: check_arrivals(s,{},i,role)
		if live and not booked: await capture(t,"queue-offer")
		if loose and not booked and t.output:
			assert(y.times.assisted==A.arrivals(s,{i:stage}))
			assert(y.times.direct==A.arrivals(s,{},i,role))
		var funds: float = s.brass
		var angle := A.angles(s)
		var weight := A.weight(s)
		t.click(pos,false,false)
		assert(is_equal_approx(funds-s.brass,A.PRICE[stage+int(live)]),str([i,stage,live,s.fleet]))
		if not live: continue
		assert(A.queued(s,i)==role and A.crew(s,i) and not A.can_tie(s,i))
		assert(is_equal_approx(A.weight(s),weight-((.7-A.SUPPORT[stage])*A.WEIGHT[stage] if loose else 0.)))
		for j in 3: assert(is_equal_approx(A.angles(s)[j],angle[j]))
		assert(not A.stage_next(s,i,1-role,stage))
		booked += 1
		if booked==1:
			await capture(t,"queue-paid")
			var undo: Vector2 = y.pull_grip(i).get_center()
			t.pull(undo,undo)
			assert(A.queued(s,i)<0 and is_equal_approx(funds,s.brass))
			assert(A.crew(s,i) and not A.can_tie(s,i))
			# Landing during a drag must not turn a reservation into
			# an immediate purchase. Let a copy finish before release.
			t.click(start,true,false)
			var late = s.simulation_copy()
			late.advance_offline(180.)
			var saved: float = late.brass
			game.state = late
			y.release(game,y.row(i).get_center())
			game.state = s
			t.click(Vector2(43,375),false,false)
			assert(late.brass==saved and not A.active(late,i))
			t.pull(start,y.row(i).get_center())
			assert(A.queued(s,i)==role)
			if OS.get_environment("NORTH_SAVE_TEST")=="1":
				assert(s.save_game()==OK)
				var restored = s.get_script().new()
				restored.restore(0.)
				assert(A.queued(restored,i)==role)
				restored.advance_offline(240.)
				assert(A.count(restored,i)==stage+2 and not restored.fleet.has("next_parts"))
		if booked<=3: check_arrivals(s)
		if booked==3: await capture(t,"queue-three")
	print("Paid fleet handoffs | ",booked)
	assert(booked>=3 and not s.fleet.has("next_parts") and s.Skyway.trial_tow(s))

var compared := 0
var max_error := 0.

func compare_roles(t,i: int,role: int,shot := ""):
	var g = t.game
	var s = g.state
	var y = t.map.yard
	var n := A.count(s,i)
	var live := A.active(s,i)
	var from: Vector2 = y.row(i).get_center() if live or i==1 else y.socket(g,i)
	var end: Vector2 = y.spool(role).get_center()
	var balance: float = s.brass
	var fleet: Dictionary = s.fleet.duplicate(true)
	if not compared:
		t.pull(from,Vector2(790,695))
		assert(not s.fleet and s.brass==balance)
	t.click(from,true,false)
	assert(y.held==y.COMPARE and y.choice==i and y.booking==live,str([i,n,y.held,y.choice]))
	y.finish_request()
	y.refresh_at = 0
	y.update_times(s,g)
	y.finish_request()
	assert(y.times and y.times.outlook.size()==2)
	if not compared: await capture(t,"roles")
	var outlook: Array = y.times.outlook
	for k in 2:
		var trial = s.simulation_copy()
		if live: assert(A.stage_next(trial,i,k,n))
		elif n<4 or s.fleet.roles[i]!=k: assert(A.fit(trial,i,k))
		var gross := 0.
		for step in 120: gross += trial.advance(.5)
		var quote: Dictionary = outlook[k]
		assert(quote.parts==A.count(trial,i) and is_equal_approx(quote.motor,trial.stall_torque()))
		max_error = maxf(max_error,absf(quote.brass-gross))
		assert(absf(quote.brass-gross)<1.,str([i,n,k,quote,gross]))
		compared += 1
	t.move_to(end)
	if shot: await capture(t,shot)
	assert(s.brass==balance and s.fleet==fleet)
	t.click(end,false,false)
	if live:
		assert(A.queued(s,i)==role)
		assert(s.brass==balance-A.PRICE[n+1])
	else:
		assert(s.fleet.roles[i]==role)
		assert(s.brass==(balance if n==4 else balance-A.PRICE[n]))

func booking_choice(t):
	var g = t.game
	var s = g.state
	var y = t.map.yard
	var trial = s.simulation_copy()
	assert(A.shift(trial,2))
	g.state = trial
	g._process(0.)
	var from: Vector2 = y.row(0).get_center()
	var end: Vector2 = y.spool(0).get_center()
	t.click(from,true,false)
	assert(y.held==y.COMPARE and y.booking)
	trial.advance(120.)
	g._process(0.)
	var balance: float = trial.brass
	t.click(end,false,false)
	assert(not A.active(trial,0) and trial.brass==balance and A.queued(trial,0)<0)
	g.state = s.simulation_copy()
	assert(A.shift(g.state,2))
	g._process(0.)
	await compare_roles(t,0,0,"book-role")
	g.state = s
	g._process(0.)

func play(t):
	var roles := "--fleet-roles" in OS.get_cmdline_user_args()
	var game = t.game
	var s = game.state
	var y = t.map.yard
	var start: float = t.elapsed
	assert(A.open(s) and s.fleet.is_empty())
	await capture(t,"fleet-map")
	t.visit(y.mark(game).get_center())
	assert(y.inside)
	train.clearance(game,{"root":y.base,"fixed":y.fixed},t.map.mill.fixed.back())
	await capture(t,"fleet")
	t.key(KEY_F1)
	assert(game.controls_open)
	await capture(t,"fleet-help")
	t.key(KEY_ESCAPE)
	assert(not A.shift(s,2))
	var base: float = s.stall_torque()
	var trade: float = N.trade(s)
	t.pull(y.spool(0).get_center(),Vector2(95,393))
	assert(not s.fleet)
	var frames := OS.get_environment("FLEET_FRAMES")
	if frames: await preload("res://tests/fleet_motion.gd").new().record(t,frames)
	await thread_test(t)
	check_crew(s)
	if "--fleet-queue" in OS.get_cmdline_user_args(): simultaneous(s)
	var fast: bool = t.decision==1.
	var thread := not fast and "--fleet-thread" in OS.get_cmdline_user_args()
	var sweep := "--fleet-sweep" in OS.get_cmdline_user_args()
	var hub := "--fleet-hub" in OS.get_cmdline_user_args()
	var book := "--fleet-book" in OS.get_cmdline_user_args()
	var rescue := "--fleet-rescue" in OS.get_cmdline_user_args()
	var early := "--first-tie" in OS.get_cmdline_user_args()
	var grips := early or "--fleet-grips" in OS.get_cmdline_user_args()
	var learn := grips or "--fleet-crew" in OS.get_cmdline_user_args()
	if fast: shift(t,1)
	var drive = t.map.mill.fixed.back()
	var probe = preload("res://tests/silk.gd").new()
	for g in y.fixed:
		probe.mesh(drive,g,32,32)
		drive = g
	for n in 4:
		if not early and (fast or learn or sweep or hub or book or rescue or "--fleet-auto" in OS.get_cmdline_user_args()) and n==1:
			shift(t,2)
			await capture(t,"fleet-crew")
		if n==1 and "--fleet-queue" in OS.get_cmdline_user_args():
			await queue_parts(t)
			break
		for i in 3:
			var role := i%2 if fast else int(i!=2)
			var handle: Vector2 = y.spool(role).get_center()
			t.wait_for_drive(t.decision)
			if roles:
				t.wait_for_drive(.5)
				var shot := "trade" if n==1 and i==1 else ("lift" if n==2 and i==2 else "")
				await compare_roles(t,i,role,shot)
				if n==1 and i==0: await booking_choice(t)
				continue
			t.click(handle,true,false)
			t.wait_for_drive(.5)
			var p: Vector2 = y.socket(game,i) if i!=1 else y.row(i).get_center()
			t.move_to(p)
			if n==1 and i==1: await capture(t,"fit-silk")
			if n>=2 and i==0 and not A.trained(s,i): await capture(t,"fit-"+A.STAGES[n])
			if audit and i==2 and n in [0,3]:
				check_arrivals(s,{},i,role,false)
				check_arrivals(s,{},i,role,true)
			var manual := thread or (learn and not grips and n==0)
			if manual:
				assert(y.threaded==i)
				t.wait_for_drive(.75)
				var end: Vector2 = y.spring(game,i)
				for step in 12: t.move_to(p.lerp(end,(step+1)/12.))
				p = end
				assert(y.threaded==i,str([y.threaded,i,n,p]))
				if n==3 and i==2: await capture(t,"fleet-tied")
			var price: float = s.brass
			t.click(p,false,false)
			assert(A.can_tie(s,i)==(not manual and not A.crew(s,i)))
			assert(A.active(s,i) and s.fleet.roles[i]==role and is_equal_approx(price-s.brass,A.PRICE[n]))
			if grips and n==0: await pull_stay(t,i)
			if early and n==0 and i==0:
				assert(A.total(s)==0 and A.auto_unlocked(s) and not A.automatic(s))
				assert("Auto" in game.survey.goal(s,6,-1)[0])
				if audit: check_arrivals(s)
				await capture(t,"first-tie")
				t.wait_for_drive(t.decision)
				shift(t,2)
				assert(A.crew(s,0) and not A.crew(s,1))
				if audit:
					check_arrivals(s)
					check_arrivals(s,{},1,1)
					check_arrivals(s,{},1,1,true)
				await capture(t,"first-auto")
				if OS.get_environment("NORTH_SAVE_TEST")=="1":
					assert(s.save_game()==OK)
					var restored = s.get_script().new()
					restored.restore(0.)
					assert(A.crew(restored,0) and not A.crew(restored,1))
			if learn or (fast and n>0) or (sweep and n>1): assert(A.trained(s,i) and not A.can_tie(s,i))
			assert(not A.fit(s,i,1-role))
			assert(is_equal_approx(A.load_at(s)*1.,A.weight(s)*A.ratio(s)))
		if sweep and n==1: await sweep_stays(t)
		if hub and n==0: await pull_hub(t,n)
		if book and n==2:
			assert(A.weight(s)==34.5)
			await capture(t,"book-untrained")
			await queue_parts(t,true)
			break
		if rescue and n==3:
			t.wait_for_drive(16.)
			await pull_hub(t,n)
		print("Fleet ",A.STAGES[n]," | ",snappedf(t.crown+t.elapsed,.1)," | ",A.weight(s)," Nm")
		if n==2:
			var copy = s.simulation_copy()
			if OS.get_environment("NORTH_SAVE_TEST")=="1":
				assert(s.save_game()==OK)
				copy.fleet.clear()
				copy.restore(0.)
				assert(A.automatic(copy)==A.automatic(s))
				assert(copy.fleet.stays==s.fleet.stays and is_equal_approx(A.weight(copy),A.weight(s)))
			var parked = s.simulation_copy()
			parked.couplings[4] = 0
			var pos := A.angles(parked)
			parked.advance_offline(400.)
			assert(A.angles(parked)==pos)
			var sample = s.simulation_copy()
			copy.advance_offline(450.)
			for j in 900: sample.advance(.5)
			assert(A.total(copy)==9 and A.total(sample)==9)
			assert(is_equal_approx(copy.brass,sample.brass) and is_equal_approx(copy.shafts[4],sample.shafts[4]))
			for k in 3: assert(is_equal_approx(A.angles(copy)[k],A.angles(sample)[k]))
		if n==3 and not thread and not A.automatic(s):
			# Deliberately stack Ring and Overdrive to overload the drive.
			var governor: bool = s.governor
			var slot: int = s.couplings[4]
			if governor: t.key(KEY_A)
			t.key(KEY_2)
			assert(not s.governor and s.couplings[4]==2)
			shift(t,1)
			t.wait_for_drive(4.)
			assert(s.speed<.00001)
			var idle := A.angles(s)
			t.wait_for_drive(3.)
			assert(A.angles(s)==idle)
			await capture(t,"fleet-stall")
			if audit:
				assert(not A.arrivals(s).is_finite())
				# Even tied, three beacons exceed this combination's rating.
				assert(not A.arrivals(s,{0:3,1:3,2:3}).is_finite())
				var recovery = s.simulation_copy()
				recovery.couplings[4] = 1
				check_arrivals(recovery,{0:3,1:3,2:3})
				var off = s.simulation_copy()
				off.couplings[4] = 0
				assert(A.arrivals(off)==Vector3.INF)
			shift(t,2 if fast else 0)
			t.key(KEY_1 if slot==1 else KEY_2)
			if governor: t.key(KEY_A)
			if audit: check_worker(s)
			await rigging(t)
		if fast and not A.automatic(s):
			for i in 3:
				t.wait_for_drive(t.decision)
				if not A.can_tie(s,i): continue
				var weight := A.weight(s)
				t.pull(y.spring(game,i),y.row((i+1)%3).get_center())
				assert(A.can_tie(s,i))
				t.click(y.spring(game,i),true,false)
				assert(y.held==3+i)
				t.wait_for_drive(.4)
				var dest: Vector2 = y.row(i).get_center() if i==2 else y.socket(game,i)
				t.move_to(dest)
				if n==0 and i==1: await capture(t,"tie")
				t.click(dest,false,false)
				assert(not A.can_tie(s,i) and not A.tie(s,i,n) and A.weight(s)<weight)
				y.sync(t.map,s)
				assert(is_equal_approx(y.coils[i].scale.z,y.TRAVEL))
		var wait_start: float = t.elapsed
		var samples := [30,60,95] if n==2 and t.output and "--inspect-weight" in OS.get_cmdline_user_args() else []
		for frame in 2000:
			if n==3 and (sweep or rescue) and "--trial-tow" in OS.get_cmdline_user_args() and s.Skyway.trial(s)<0 and s.Skyway.accessible(s):
				await try_landing(t,true)
			if n==3 and fast and s.Skyway.trial(s)<0 and s.Skyway.beacon_progress(s)>=.5 and "--no-trial" not in OS.get_cmdline_user_args():
				await try_landing(t)
			var old := A.angles(s)
			var shaft: float = s.shafts[4]
			var fast_drive := A.high(s)
			t.wait_for_drive(.2)
			check(t)
			var delta: float = s.shafts[4]-shaft
			var turns := A.angles(s)
			assert(absf(turns[0]+turns[1]-old[0]-old[1]-delta)<.00001)
			if fast_drive==A.high(s):
				assert(absf(turns[2]-old[2]-A.ratio(s)*delta)<.00001)
			if samples and A.fraction(s,0)*100>=samples[0]: await inspect_weight(t,samples.pop_front())
			if frame==29: await capture(t,"fleet%d"%n)
			if A.total(s)==3*(n+1): break
		assert(A.total(s)==3*(n+1))
		assert(not samples)
		assert(t.elapsed-wait_start<60.)
		if n in [1,2] and not A.trained(s,0): await capture(t,"ready-"+A.STAGES[n])
	assert(A.total(s)==12 and s.stall_torque()>base and N.trade(s)>trade)
	if A.high(s): shift(t,0)
	t.wait_for_drive(.5)
	await capture(t,"airships")
	t.pull(y.socket(game,0),y.socket(game,0))
	t.settle()
	assert(y.overlook)
	await capture(t,"side")
	t.key(KEY_V)
	t.settle()
	assert(y.inside and not y.overlook)
	var balance: float = s.brass
	var yield_before: float = N.trade(s)
	var motor: float = s.stall_torque()
	var role: int = s.fleet.roles[0]
	var before_turn: float = s.yield_per_turn()
	var expected: float = s.North.trade_gain(s,4.*A.TRADE)*(1-2*role)
	if roles:
		await compare_roles(t,0,1-role,"exchange")
		print("Role forecasts ",compared," | max brass error ",max_error)
		assert(compared==28)
		print("PASS: fleet role comparisons")
	else:
		t.click(y.spool(1-role).get_center(),true,false)
		t.move_to(y.row(0).get_center())
		await capture(t,"fleet-refit")
		t.click(y.row(0).get_center(),false,false)
	assert(is_equal_approx(s.yield_per_turn()-before_turn,expected))
	assert(s.fleet.roles[0]!=role and balance==s.brass)
	assert(is_equal_approx(s.stall_torque()-motor,4*A.LIFT*(2*role-1)))
	assert((N.trade(s)>yield_before)==(role==0))
	var reset = s.simulation_copy()
	reset.rewind()
	assert(reset.fleet.is_empty())
	t.key(KEY_ESCAPE)
	t.settle()
	if audit:
		assert(checked>=18)
		print("Dock arrivals | ",checked," measured | worst error ",worst," s | peak quote ",peak_us," us")
	print("PASS: silk fleet | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.crown+t.elapsed])
