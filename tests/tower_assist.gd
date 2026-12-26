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
		var motor = trial.simulation_copy()
		var meter = preload("res://tower_assist.gd").HandTiming.new()
		for step in hz:
			meter.measure(trial,4.8/hz)
			trial.advance(1./hz,0,false,4.8/hz)
			meter.record(trial,1./hz)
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
		motor.advance(1.)
		var lead_time: float = motor.north_seconds(motor.couplings[4])-trial.north_seconds(2)
		assert(lead_time>0 and absf(meter.saved-lead_time)<.0001)

var workshop_checks := 0

func check_workshop(i: int):
	var site = map.sites[i]
	var work = site.works
	var axis: Vector3 = (work.root.global_position-site.hub.global_position).normalized()
	var tangent := axis.rotated(Vector3.UP,PI/2)
	# Follow the pitch point and its neighboring teeth across a full
	# lift. A clear grip alone doesn't guarantee a visible power path.
	var joint: Vector3 = site.hub.global_position+axis*1.60+Vector3.UP*.12
	for offset in [-.18,0.,.18]:
		var end: Vector3 = joint+tangent*offset
		assert(not preload("res://tests/inspection.gd").obscured(map,end+game.camera.basis.z*24,end),str([N.NAMES[i],offset,N.fraction(game.state,i)]))
		workshop_checks += 1

func check_framing(i: int):
	var site = map.sites[i]
	var work = site.works
	var safe := Rect2(24,100,1232,588)
	for wheel in site.chain+[site.hub,work.rotor]:
		var radius: float = work.radius if wheel==work.rotor else (1.6 if wheel==site.hub else .8)
		for step in 32:
			var tip: Vector3 = wheel.global_position+Vector3.BACK.rotated(Vector3.UP,step*TAU/32)*(radius+.1)
			assert(safe.has_point(game.screen_point(tip)),str([i,game.screen_point(tip)]))
	check_workshop(i)

# Replay rounded coordinates at the Forge speed limit and above it.
# An overspeed first packet is a flick. A second confirms a steady turn.
func fast_rim(origin: Vector2, scale: Vector2):
	var saved = game.state
	for rate in [2.,3.]:
		var reference := 0.
		for hz in [30,60,120,144,240]:
			for mouse in [30,60]:
				if mouse>hz: continue
				game.state = saved.simulation_copy()
				var s = game.state
				var energy := 0.
				var p := (origin+Vector2.from_angle(.46)*scale).round()
				click(p,true,false)
				assert(map.assist.held and map.assist.axle==map.assist.TABLE)
				for j in 2*hz:
					var packet: int = (j+1)*mouse/hz
					if packet!=j*mouse/hz:
						p = (origin+Vector2.from_angle(.46+packet*rate/mouse)*scale).round()
						move_to(p)
					game._process(1./hz)
					energy += s.hand_work
					if packet>=2: assert(s.hand_work>0)
					assert(s.hand_work<=s.HAND_TORQUE*2*s.HAND_HUB_SPEED/hz+.00001)
				click(p,false,false)
				if not reference: reference = energy
				print("Forge %.1f rad/s at %d Hz with %d Hz input | %.3f J"%[rate,hz,mouse,energy])
				assert(reference>0 and absf(energy/reference-1)<.035)
	game.state = saved
	game._process(0)

func table_stroke(i: int):
	var s = game.state
	var assist = map.assist
	var work = map.sites[i].works
	assert(assist.table_ready(game))
	var origin: Vector2 = game.screen_point(work.rotor.global_position+Vector3.UP*.075)
	var scale: Vector2 = Vector2(1,game.view_sine)*work.radius*800/game.zoom
	var sign_y := N.direction_at(i)
	var start := PI/2-sign_y*.63
	var p := origin+Vector2.from_angle(start)*scale
	var left: float = s.north_left
	s.north_left = N.work(s,i)-N.PITCH*.5
	assert(assist.pin_at(game,p)!=assist.TABLE)
	s.north_left = left
	assert(assist.pin_at(game,p)==assist.TABLE and assist.pin_at(game,origin)!=assist.TABLE)
	if i==1: fast_rim(origin,scale)
	move_to(Vector2(20,20))
	if i in [1,2,9]: await capture("grips-"+N.NAMES[i])
	move_to(p)
	await capture("rim-"+N.NAMES[i])
	click(p,true,false)
	assert(assist.held and assist.axle==assist.TABLE and assist.sense(game)==sign_y)
	var base = s.simulation_copy()
	var idler = s.simulation_copy()
	var control = preload("res://tower_assist.gd").new()
	control.held = true
	control.axle = 2
	var energy := 0.
	# The same stroke length at the tooth tips should do the same work
	# on the workshop wheel as on a 16T idler, including acceleration.
	for tick in 36:
		var step := .03
		var a: float = work.rotor.rotation.y
		var shaft: float = s.shafts[4]
		p = origin+Vector2.from_angle(start+sign_y*step*(tick+1))*scale
		move_to(p)
		game._process(1./60)
		control.sweep = step*work.teeth/16.
		idler.advance(1./60,0,false,control.consume(game,1./60))
		energy += s.hand_work
		assert(absf(idler.shafts[4]-s.shafts[4])<.0001)
		assert(absf(angle_difference(a,work.rotor.rotation.y)+sign_y*(s.shafts[4]-shaft)*32/work.teeth)<.00001)
		if tick==20 and i in [1,2,9]: await capture("push-rim-"+N.NAMES[i])
	base.advance(.6)
	assert(energy>0 and energy<=s.HAND_TORQUE*1.08*work.teeth/16.+.001 and s.shafts[4]>base.shafts[4])
	move_to(origin+Vector2.from_angle(start+sign_y*.91)*scale)
	game._process(1./60)
	assert(s.hand_work==0 and assist.slack>.16)
	click(p,false,false)
	assert(not assist.held)
	print("Workshop rim ",N.NAMES[i]," | ",work.teeth,"T | ",energy," J")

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
	var bearing: float = game.yaw
	map.begin(game,i,weight)
	var initial: float = game.yaw
	assert(absf(angle_difference(bearing,initial))<.00001)
	settle()
	assert(absf(game.yaw-initial)<=PI+.00001)
	game._process(1.)
	check_framing(i)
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
		var work = map.sites[i].works
		var prior: float = work.rotor.rotation.y
		var shaft: float = s.shafts[4]
		p = game.screen_point(contact(i,start-sign_y*(k+1)*.045))
		move_to(p)
		game._process(1./60)
		var turn: float = s.shafts[4]-shaft
		assert(turn>0 and s.hand_work>0 and s.hand_work<=s.HAND_TORQUE*.04501)
		total += s.hand_work
		assert(absf(angle_difference(a,wheel.rotation.y)-2*sign_y*turn)<.00001)
		assert(absf(angle_difference(b,hub.rotation.y)-sign_y*turn)<.00001)
		var driven := angle_difference(prior,work.rotor.rotation.y)
		assert(absf(driven+sign_y*turn*32/work.teeth)<.00001)
		var rise := N.fraction(s,i)
		if weight: rise = 1.-clampf(rise/.55,0,1)
		assert(absf(ring.position.y-lerpf(map.LOWER,map.sites[i].height-.87,rise))<.00001)
		check_meshes()
		if k==30 and i in [1,4,9]: await capture(id+"-pushing")
	base.advance(1.)
	var lead_time: float = base.north_seconds(1)-s.north_seconds(1)
	assert(lead_time>0 and absf(map.assist.timing.saved-lead_time)<.0001)
	var gain: float = (s.shafts[4]-first)/(base.shafts[4]-first)
	print("Push ",id," | ",total," J | travel ",gain)
	assert(gain>1 and s.reserve==0)
	click(p,false,false)
	game._process(.01)
	assert(not map.assist.held and s.hand_work==0)
	if not weight: await table_stroke(i)
	for tick in 600:
		if N.fraction(s,i)>=.52: break
		game._process(.1)
		if tick%8==0: check_workshop(i)
	assert(N.fraction(s,i)>=.52)
	await capture(id+"-mid")
	await survey_pinions(i,true)
	for extra in 600:
		if N.fraction(s,i)>=.94: break
		game._process(.1)
		if extra%8==0: check_workshop(i)
	await survey_pinions(i,false)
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
	await rescue_drag(s)

func compare_lift(s, grip: Vector2):
	var a = map.assist
	var plan = map.running_plan(s,1,true)
	var original: float = s.brass
	var angle: float = s.shafts[4]
	for cell in [1,3,2,0]:
		var p: Vector2 = a.cell_box(cell).get_center()
		assert(a.cell_at(p)==cell)
		click(grip,true,false)
		move_to(p)
		assert(a.held and a.offer_shift(game))
		var valid: bool = a.viable(s,plan,cell)
		assert(valid==(cell%2==0))
		if cell==1: await capture("forge-limit")
		if cell==2: await capture("forge-alternate")
		click(p,false,false)
		assert(not a.held and s.brass==original and s.shafts[4]==angle)
		assert(a.current_cell(s)==(cell if valid else 3))
		if valid:
			var trial = s.simulation_copy()
			var elapsed: float = trial.north_elapsed()
			assert(absf(elapsed-plan.times[cell])<.001)
			assert(plan.loaded[cell].y>0.)
			assert(a.showing_result(game))
			s.shift(true)
			s.couplings[4] = 2
			assert(not a.showing_result(game))

func rescue_drag(s):
	var assist = map.assist
	var dest: Vector2 = assist.RESCUE.get_center()
	# Below the hand limit, then barely moving with Speed + Reduction.
	for slot in [2,1]:
		s.shift(true)
		s.couplings[4] = slot
		s.speed = 0.
		game._process(.12)
		assert(N.stalled(s)==(slot==2))
		assert(assist.offer_shift(game))
		var current: float = s.north_seconds(slot)
		var best: float = s.north_seconds(1,false)
		assert(best+2.<current and is_finite(best))
		await capture("forge-stopped" if slot==2 else "forge-heavy")
		var p: Vector2 = game.screen_point(contact(1,-.5))
		if slot==2: await compare_lift(s,p)
		click(p,true,false)
		move_to(dest)
		assert(assist.shift_target(game))
		var gap := Vector2(dest.x,assist.RESCUE.position.y-3)
		move_to(gap)
		click(gap,false,false)
		assert(s.drive and s.couplings[4]==slot and not assist.held)
		# A ratio change while holding cannot commit a stale proposal.
		click(p,true,false)
		move_to(dest)
		key(KEY_X)
		key(KEY_1)
		click(dest,false,false)
		assert(not s.drive and s.couplings[4]==1 and not assist.held)
		if slot==1:
			s.latch_work = s.LATCH_WORK
			assert(s.latch(1))
		s.shift(true)
		s.couplings[4] = slot
		var angle: float = s.shafts[4]
		var remaining: float = s.north_left
		var balance: float = s.brass
		var work: float = s.latch_work
		var pending: int = s.latched_slot
		click(p,true,false)
		if slot==2:
			move_to(dest)
			await capture("forge-shift")
		click(dest,false,false)
		assert(not s.drive and s.couplings[4]==1 and not assist.held)
		assert(s.shafts[4]==angle and s.north_left==remaining and s.brass==balance)
		assert(s.latch_work==work and s.latched_slot==pending and not assist.offer_shift(game))
		print("Forge shift ",slot," | ",current," → ",s.north_seconds(1)," s")
		game._process(.35)
		assert(s.shafts[4]>angle and s.north_left<remaining)
		await capture("forge-moving-%d"%slot)
	var eta: float = s.north_seconds(1)
	game._process(eta+.001)
	assert(s.north[1]==2 and s.north_site==1 and s.couplings[4]==1 and not s.latched_slot)

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	if "--link" in OS.get_cmdline_user_args():
		assert(film)
		open_gate()
		game._process(90)
		settle()
		await record_link()
		quit()
		return
	open_gate()
	await survey_pinions(0,true)
	game._process(90)
	settle()
	for i in 10:
		last_angles.clear()
		await bridge(i)
	last_angles.clear()
	for i in range(1,10):
		await tower(i,false)
		if i%2: await tower(i,true)
	print("Workshop sight lines | ",workshop_checks," clear rays")
	await test_limit()
	print("PASS: tower assists | ",contacts," contacts | phase error ",worst)
	quit()

func bridge(i: int):
	var s = game.state
	s.north.fill(3)
	s.north[9] = 0
	s.north[i] = 0
	for j in range(1,9):
		if s.north[N.PARENT[j]]!=3: s.north[j] = 0
	s.north_seats.clear()
	s.brass = 1000000
	s.couplings[4] = 1
	s.speed = 0.
	s.governor = false
	map.frame(game,false)
	settle()
	map.begin(game,i)
	settle()
	assert(not map.assist.available(game))
	game._process(1.)
	var site = map.sites[i]
	var driver: Node3D = site.chain[1 if i==0 else 0]
	var relay: Node3D = site.chain[2]
	var hub: Node3D = site.hub
	assert(map.assist.available(game))
	var center: Vector2 = map.assist.center(game)
	assert(Rect2(90,180,1100,450).has_point(center),str(i,center))
	var radius: float = map.assist.radius(game)
	for k in 12:
		var dir := Vector3(cos(TAU*k/12),0,sin(TAU*k/12)).rotated(Vector3.UP,game.yaw)
		var end := driver.global_position+Vector3.UP*.185+dir*.624
		for scene in [map,game.island]:
			assert(not preload("res://tests/inspection.gd").obscured(scene,end+game.camera.basis.z*24,end),N.NAMES[i])
	await capture("link%d"%i)
	# The parked pair is visible but cannot drive the shaft yet.
	for j in [2,3]:
		var idle: Vector2 = map.assist.pin_center(game,j)+Vector2.UP*radius*.7
		assert(not map.assist.press(game,idle))
	var at_rest := hub.rotation.y
	var parked_phase := relay.rotation.y
	var old_driver := driver.rotation.y
	var start: float = s.shafts[4]
	var sign_y := N.direction_at(i)
	var driver_sign := -sign_y if i==0 else sign_y
	var p := center+Vector2.RIGHT*radius*.78
	click(p,true,false)
	assert(map.assist.held)
	var hz: int = [30,60,120][i%3]
	var hand := 0.
	var motor = s.simulation_copy()
	for step in hz:
		p = center+Vector2.from_angle(-driver_sign*(step+1)*4.8/hz)*Vector2(1.,game.view_sine)*radius*.78
		move_to(p)
		game._process(1./hz)
		hand += s.hand_work
		assert(absf(wrapf(hub.rotation.y-at_rest,-PI,PI))<.00001)
		assert(absf(wrapf(driver.rotation.y-old_driver-2*driver_sign*(s.shafts[4]-start),-PI,PI))<.00001)
	motor.advance(1.)
	var lead_time: float = motor.north_seconds(1)-s.north_seconds(1)
	assert(lead_time>0 and absf(map.assist.timing.saved-lead_time)<.0001)
	assert(hand>0 and hand<=s.HAND_TORQUE*4.8+.0001)
	click(p,false,false)
	var lift: MeshInstance3D = relay.get_child(0)
	var parked := tooth_faces(lift,relay.global_position,16)
	var near: Node3D = site.chain[1]
	var teeth := tooth_faces(near.get_child(0),near.global_position,16)
	assert(parked.x-teeth.y>.0019)
	var last_z: float = site.slider.position.z
	assert(last_z>map.JOURNALS[1] and last_z<map.SLIDER_START)
	var steps := 0
	while s.north[i]==0 and steps<1800:
		game._process(1./60)
		steps += 1
		if s.north[i]>0: break
		var travel := N.link_travel(s,i)-N.relay_angle(i)
		var z: float = site.slider.position.z
		assert(z<=last_z and z>=map.SLIDER_END-.00001)
		assert(z>=map.JOURNALS[1] if travel<0 else z<=map.JOURNALS[1])
		last_z = z
		assert(absf(wrapf(hub.rotation.y-at_rest-sign_y*maxf(0.,travel),-PI,PI))<.00001)
		if travel<=0:
			assert(lift.position.y>N.FACE)
			assert(absf(wrapf(relay.rotation.y-parked_phase,-PI,PI))<.00001)
			assert(lift.get_instance_shader_parameter("gear_finish")==0.)
		else:
			assert(lift.position.y<N.FACE)
			if travel<N.PITCH:
				var face := tooth_faces(lift,relay.global_position,16)
				assert(face.x<teeth.y and face.x>=teeth.x-.00001)
			check_meshes()
		assert(absf(lift.position.y-N.pin_height(travel))<.00001)
		if travel>1.: break
	assert(lift.position.y==0 and steps<1800)
	assert(lift.get_instance_shader_parameter("gear_finish")>.8)
	await capture("meshed%d"%i)
	await survey_pinions(i,true)
	print("Bridge ",i," | ",hz," Hz | hand work ",hand," J")
	game._process(90)
	settle()
	assert(s.north[i]==1 and not map.assist.held)
	assert(is_equal_approx(site.slider.position.z,map.SLIDER_END))

func record_link():
	var s = game.state
	s.north[0] = 3
	s.couplings[4] = 1
	s.brass = 100000
	map.begin(game,1)
	settle()
	game._process(.8)
	var center: Vector2 = map.assist.center(game)
	var radius: float = map.assist.radius(game)
	var angle := -.5
	var p := center+Vector2.from_angle(angle)*Vector2(1.,game.view_sine)*radius*.78
	var departure := p
	for tick in 180:
		if tick==12: click(p,true,false)
		if tick==112:
			click(p,false,false)
			assert(N.link_travel(s,1)>N.relay_angle(1)+N.PITCH)
			center = map.assist.pin_center(game,3)
			angle = -2.65
			departure = p
		if tick>=112 and tick<=123:
			var target := center+Vector2.from_angle(angle)*Vector2(1.,game.view_sine)*radius*.78
			p = departure.lerp(target,smoothstep(112.,121.,tick))
			move_to(p)
		if tick==124:
			click(p,true,false)
			assert(map.assist.axle==3)
		if tick==170: click(p,false,false)
		if map.assist.held:
			angle += map.assist.sense(game)*3.6/24
			p = center+Vector2.from_angle(angle)*Vector2(1.,game.view_sine)*radius*.78
			move_to(p)
		game._process(1./24)
		await sample(p)
	assert(N.link_travel(s,1)>N.relay_angle(1)+N.PITCH)
	print("PASS: bridge handoff ",frame," frames")

# A valve can hide a grip for only part of a revolution. Move the ray
# opposite the stem travel to sample all bank heights without moving
# the actual press or disturbing its phase in the playthrough.
func check_valve_sight_lines(end: Vector3):
	for id in N.PRESSES:
		var work = map.sites[id].works
		if not work.root.is_visible_in_tree(): continue
		for bank in work.banks:
			for step in 9:
				var y: float = -.78+work.VALVE_TRAVEL*step/8.
				var point := end+Vector3.UP*float(bank.position.y-y)
				assert(not preload("res://tests/inspection.gd").obscured(bank,point+game.camera.basis.z*24,point),N.NAMES[id])

func survey_pinions(i: int, push: bool):
	var s = game.state
	var assist = map.assist
	var scale := Vector2(1.,game.view_sine)*float(assist.pin_radius(game))*.78
	for j in 4:
		var wheel: Node3D = map.sites[i].chain[j]
		var center: Vector2 = assist.pin_center(game,j)
		var p := center+Vector2.UP*scale
		if i==0 and j==0:
			assert(not assist.can_grip(game,p))
			continue
		for k in 12:
			var dir := Vector3(cos(TAU*k/12),0,sin(TAU*k/12)).rotated(Vector3.UP,game.yaw)
			var end := wheel.global_position+Vector3.UP*.185+dir*.624
			assert(Rect2(20,100,1240,580).has_point(game.screen_point(end)))
			if push: check_valve_sight_lines(end)
			for scene in [map,game.island]:
				assert(not preload("res://tests/inspection.gd").obscured(scene,end+game.camera.basis.z*24,end),str(i,j))
		if not push: continue
		var sense := N.direction_at(i)*(1. if j%2 else -1.)
		move_to(p)
		if i==1 and s.north[i]==0 and j==3:
			await capture("hover-brass")
		click(p,true,false)
		assert(assist.held and assist.axle==j and assist.sense(game)==sense)
		move_to(center+Vector2.UP.rotated(-sense*.1)*scale)
		game._process(1./60)
		assert(s.hand_work==0)
		move_to(p)
		game._process(1./60)
		assert(s.hand_work<.0001)
		for step in 32:
			var before: float = s.shafts[4]
			var old := wheel.rotation.y
			p = center+Vector2.UP.rotated(sense*.05*(step+1))*scale
			move_to(p)
			game._process(1./60)
			assert(assist.axle==j and s.hand_work>0 and s.hand_work<=s.HAND_TORQUE*.05001)
			assert(absf(angle_difference(old,wheel.rotation.y)+2*sense*(s.shafts[4]-before))<.00001)
		if i==1 and j==3 and s.north[i]==0: await capture("push-brass")
		# A drift onto another pinion must never transfer the active grip.
		p = assist.pin_center(game,2 if j==3 else j+1)+Vector2.UP*scale
		move_to(p)
		game._process(1./60)
		assert(assist.axle==j and s.hand_work==0)
		click(p,false,false)
		assert(not assist.held)
