extends "res://tests/mill.gd"
## Exercise the live roof ratchet through projected pointer events.
## Check each old gear against the arbor and measure hand travel separately.
var peak := 0.0
var trials := 0

func prepare(level: int, first := false):
	game.state = State.new()
	var s = game.state
	s.muted = true
	s.levels = [level,0 if first else level,0,0]
	s.brass = s.cost(site)
	game.island.populate(s)
	game.act("home")
	settle()
	game._process(0.25)
	drag(game.bench_source(),game.mount_point(site))
	assert(s.can_push_roof(site))
	game._process(0.02)

func lead() -> float:
	var s = game.state
	var job: Dictionary = s.jobs[site]
	return job.angle-job.left

func stroke(level: int, hz: int, stride: int):
	prepare(level)
	var s = game.state
	var shaft: float = s.output_angle
	var start := lead()
	var brass: float = s.brass
	var reserve: float = s.reserve
	var old: Array = (s.mill_offsets if site==0 else s.works_offsets).duplicate()
	button(grip(0),true)
	assert(game.pushing_roof and game.seating==site)
	for i in range(1,hz/2+1):
		game._process(1.0/hz)
		if i%stride!=0: continue
		var theta := 5.0*i/hz
		move(grip(theta))
		peak = maxf(peak,absf(lead()-start-theta))
		check_stack(level,false)
		assert(absf(s.roof_share(site)*s.jobs[site].angle-(lead()-start-s.output_angle+shaft))<1e-6)
		assert(is_equal_approx(s.brass,brass+(s.output_angle-shaft)*s.yield_per_turn()/TAU))
		assert(s.reserve==reserve)
		var offsets: Array = s.mill_offsets if site==0 else s.works_offsets
		for k in level-1: assert(old[k]==offsets[k])
	assert(lead()>start+s.output_angle-shaft+1.0)
	assert(game.roof_help_time>0)
	assert(absf(game.roof_rate-5.0)<0.45)
	var held := lead()
	move(grip(2.1))
	move(grip(2.45))
	button(grip(2.45),false)
	assert(held==lead() and game.seating<0)
	var before: float = s.output_angle
	s.shift(true)
	game._process(0.15)
	assert(absf(lead()-held-(s.output_angle-before))<0.00001)
	check_stack(level,false)
	trials += 1

func stop(level: int):
	prepare(level)
	var s = game.state
	assert(s.push_roof(site,NAN)==0 and s.push_roof(site,INF)==0)
	var start := lead()
	for i in 24:
		button(grip(0),true)
		move(grip(0.7))
		button(grip(0.7),false)
	assert(lead()-start<=0.24001)
	button(grip(0),true)
	var point := grip(0)
	for i in 12:
		var prev := lead()
		game._process(1.0/30)
		var shaft_only := lead()
		move(point)
		assert(lead()==shaft_only and lead()>prev)
	button(point,false)
	button(grip(0),true)
	for i in range(1,90):
		var before := lead()
		var input: float = s.output_angle
		game._process(1.0/30)
		if not s.can_push_roof(site):
			# The motor can cross the stop between pointer samples.
			assert(not game.pushing_roof and absf(lead()-before-(s.output_angle-input))<1e-7)
			break
		move(grip(i*0.18))
		if not s.can_push_roof(site): break
	assert(not s.can_push_roof(site))
	if game.pushing_roof: assert(absf(s.progress(site)-s.ROOF_STOP)<0.00001)
	assert(s.push_roof(site,999)==0)
	button(grip(0),false)
	check_stack(level,false)
	game._process(15)
	assert(s.levels[site]==level+1)
	check_stack(level,false)

func check_advice():
	prepare(1)
	var s = game.state
	s.speed = 0
	assert(game.hud.offer_roof(s,site))
	s.speed = 6.1/(s.ratio(s.drive)*s.local_ratio(site))
	assert(not game.hud.offer_roof(s,site))
	s.speed = 1.0/(s.ratio(s.drive)*s.local_ratio(site))
	assert(s.push_roof(site,s.jobs[site].angle*s.ROOF_STOP-0.5)>0)
	assert(s.can_push_roof(site) and not game.hud.offer_roof(s,site))
	button(grip(0),true)
	assert(game.pushing_roof and game.hud.offer_roof(s,site))
	button(grip(0),false)

func check_guides():
	prepare(1)
	game.automatic = false
	for pitch in [0.33,0.68,1.24]:
		game.pitch = pitch
		game.update_camera()
		var center: Vector2 = game.screen_point(game.socket_face(site))
		for j in 48:
			var v := Vector2.from_angle(TAU*j/48)
			var point: Vector2 = center+v*game.guide_radius()*Vector2(1,game.view_sine)
			assert(game.hud.target(point)=="roof")
			assert(game.hud.target(point+v*5)=="roof")
			assert(game.hud.target(game.screen_point(game.bench_source()))=="driver")
	game.automatic = true

func check_funding():
	game.state = State.new()
	var s = game.state
	s.levels = [2,1,0,0]
	s.muted = true
	game.island.populate(s)
	game.act("home")
	settle()
	game._process(0.3)
	drag(game.bench_source(),game.mount_point(site))
	assert(s.workshop_order==site)
	button(grip(0),true)
	move(grip(0.4))
	assert(is_equal_approx(s.seated[site],0.4))
	check_stack(s.levels[site],true)
	var before: float = game.island.roof_height(s,site)
	s.brass = s.cost(site)-0.00001
	game._process(0.001)
	assert(game.pushing_roof and game.seating==site and absf(lead()-0.4)<0.004)
	check_stack(s.levels[site],false)
	assert(absf(game.island.roof_height(s,site)-before)<0.002)
	move(grip(0.54))
	assert(absf(lead()-0.54)<0.004)
	button(grip(0.54),false)
	check_stack(s.levels[site],false)
	var hand: float = s.roof_share(site)
	# Rebuild the roof from saved job data while only partly seated.
	var height: float = game.island.roof_height(s,site)
	game.island.populate(s.simulation_copy(),site)
	check_spindles(height)
	check_stack(s.levels[site],false)
	assert(absf(hand*s.jobs[site].angle-0.54)<0.004)
	# A slower hand should not add its motion on top of the motor.
	game._process(0.2)
	button(grip(0),true)
	var phase: float = lead()-s.output_angle
	for i in range(1,31):
		game._process(1.0/60)
		move(grip(i*0.002))
		assert(s.roof_share(site)==hand and absf(lead()-s.output_angle-phase)<0.00001)
		assert(game.roof_help_time==0)
	assert(absf(game.roof_rate-0.12)<0.01)
	button(grip(0.06),false)

# Replay a 600 ms drag with frame lengths in 120 Hz ticks. Split the
# same motion between one and eight device events on each frame.
func trace(ticks: Array, splits: int, velocity: float) -> float:
	prepare(1)
	button(grip(0),true)
	var before := lead()
	var motor: float = game.state.output_angle
	var t := 0.0
	var j := 0
	while t<0.599999:
		var dt := minf(ticks[j%ticks.size()]/120.0,0.6-t)
		game._process(dt)
		for i in range(1,splits+1):
			move(grip(velocity*(t+dt*i/splits)))
		t += dt
		j += 1
	var work := lead()-before
	var gain: float = work-(game.state.output_angle-motor)
	assert(absf(work-maxf(velocity*t,game.state.output_angle-motor))<0.00002)
	assert(absf(gain-game.state.roof_share(site)*game.state.jobs[site].angle)<0.00002)
	button(grip(t*velocity),false)
	return gain

func check_packets():
	var drift := 0.0
	for ticks in [[1],[2],[4],[6],[8],[2,8,3,3,2,6]]:
		for rate in [0.25,4.5]:
			var single := trace(ticks,1,rate)
			var burst := trace(ticks,8,rate)
			drift = maxf(drift,absf(single-burst))
	assert(drift<0.00001)
	print("Roof %d | 24 packet replays | peak %.8f rad" % [site,drift])

func record():
	assert(output and DirAccess.make_dir_recursive_absolute(output)==OK)
	var cursor = preload("res://tests/pointer.gd").new()
	game.hud.add_child(cursor)
	for id in 2:
		site = id
		prepare(1,id==0)
		var pointer := grip(0)
		for i in 90:
			game._process(1.0/30)
			if i==8:
				button(pointer,true)
				assert(game.pushing_roof)
			if i>=8 and i<=50:
				pointer = grip((i-8)*0.15)
				move(pointer)
			if i==50: button(pointer,false)
			cursor.show_at(pointer,i>=8 and i<50)
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			assert(frame.save_jpg(output.path_join("%03d.jpg"%(i+90*id)),0.987)==OK)
	print("PASS: 180 powered roof frames")

# Starting from zero brass, use the same delays as the direct pacing
# scenario. These are actual pickups, including a return from Sunwheel.
func opening():
	var s = game.state
	s.muted = true
	var time := 0.0
	for i in 6:
		press(Vector3(0,0.24,4.34),"wind")
		game._process(1)
		time += 1
	var prior := -1
	for id in [0,0,1,0,1]:
		site = id
		var delay := 2 if prior==id else 4
		prior = id
		game._process(delay)
		time += delay
		if game.region: game.act("home")
		var placed := time
		drag(game.bench_source(),game.mount_point(id))
		assert(s.planned_job()==id or s.jobs.has(id))
		var funded := time if s.jobs.has(id) else -1.0
		var held := false
		var angle := 0.0
		var assisted := false
		while s.jobs.has(id) or s.planned_job()==id:
			if s.jobs.has(id) and funded<0: funded = time
			var active: bool = time>=placed+0.9999 and s.can_seat(id)
			if funded>=0 and time>=funded+0.9999: active = s.can_push_roof(id)
			if active!=held:
				if active: angle = 0
				button(grip(angle),active)
				held = active
				if active: assert(game.seating==id)
			var dt := 1.0/60 if held else 1.0/15
			game._process(dt)
			time += dt
			if held:
				angle += dt*(4.5 if game.pushing_roof else 2.0)
				move(grip(angle))
				if game.pushing_roof and game.roof_help_time>0: assisted = true
			assert(time<120)
		assert(assisted==(s.levels[id]>1))
	print("Opening with powered roofs | five purchases in %.3f s" % time)
	assert(absf(time-85.2)<1.0)
	game.act("home")

func gold_mark(advance := 0.0) -> Vector2:
	var wheel: Node3D = game.follower_wheel()
	return game.screen_point(wheel.to_global(Vector3(0,0.575*0.21*1.13,0.575*0.67).rotated(Vector3.UP,advance)))

func gold_test(level: int):
	site = 1
	game.state = State.new()
	var s = game.state
	s.muted = true
	s.levels = [3,level,0,0]
	if level==3: s.suns = 2
	game.island.populate(s)
	game.act("home")
	settle()
	game._process(0.3)
	game.automatic = false
	game.yaw = [0,0,0.0,0.7,-0.45][level]
	game.update_camera()
	drag(game.bench_source(),game.mount_point(1))
	assert(s.workshop_order==1)
	var price := ceili(s.cost(1)*(0.44 if level==4 else 0.5))
	s.brass = price
	assert(not s.follower_ready() and s.turn_follower(1)==0)
	s.seat(1,s.seat_limit(1))
	s.brass = price-0.01
	assert(not s.follower_ready())
	s.brass = price
	game._process(0)
	assert(game.band_ready() and s.turn_follower(-1)==0 and s.turn_follower(NAN)==0)
	await photo("gold-"+str(level))
	var handle: Vector2 = game.band_center()+Vector2.from_angle(game.follower_stop_angle()+s.follower_remaining())*Vector2(1,game.view_sine)*game.band_radius()
	assert(game.hud.target(handle)=="band")
	var stem: PackedVector2Array = game.follower_handle()
	assert(handle.distance_to(stem[1])<0.001)
	for step in 21:
		assert(game.hud.target(stem[0].lerp(stem[1],step/20.0))=="band")
	var point := gold_mark()
	assert(game.hud.target(point)=="band")
	button(point,true)
	assert(game.turning_band and game.seating==1)
	var start: float = s.seated[1]
	# Project an absolute arc from the initial pose, independent of
	# wheel motion. Never feed last frame's rounding back into input.
	var pose: Transform3D = game.follower_wheel().global_transform
	for i in 8:
		game._process(1.0/60)
		point = game.screen_point(pose*Vector3(0,0.575*0.21*1.13,0.575*0.67).rotated(Vector3.UP,0.05*(i+1)))
		move(point)
		assert(gold_mark().distance_to(point)<0.01)
		assert(absf(s.seated[1]-start-(i+1)*0.05*20/16)<0.00001)
		check_stack(level,true)
	var held: float = s.seated[1]
	move(gold_mark(-0.2))
	move(point)
	assert(absf(s.seated[1]-held)<0.00001)
	held = s.seated[1]
	button(point,false)
	game.uncouple()
	assert(not s.follower_ready() and s.seated[1]==held)
	assert(s.plan_workshop(1))
	game._process(0)
	button(gold_mark(),true)
	assert(game.turning_band)
	if level==4:
		for i in 40:
			game._process(1.0/60)
			move(gold_mark(0.05))
			if not s.follower_ready(): break
		assert(is_equal_approx(s.seated[1],s.WORK[1][0]*s.FOLLOWER_STOP))
		await photo("gold-stop")
	var before: float = s.seated[1]
	point = gold_mark()
	s.brass = s.cost(1)-0.00001
	game._process(0.001)
	assert(s.jobs.has(1) and not game.turning_band and not game.pushing_roof and game.seating==-1)
	assert(gold_mark().distance_to(point)<0.2)
	assert(absf(lead()-before)<0.004 and is_equal_approx(s.roof_share(1)*s.jobs[1].angle,before))
	button(point,false)
	check_stack(level,false)
	game._process(30)
	assert(s.levels[1]==level+1)
	game.automatic = true

func gold_errors(image: Image, turn: float) -> Vector2:
	var pair: Array = game.island.works_pairs[game.state.levels[1]-1]
	var axis: float = game.island.sites[1].rotation.y+PI/2
	var rest := axis+PI+(16*axis-PI)/20
	var errors := Vector2.ZERO
	for j in 2:
		var r := 0.575 if j else 0.46
		var face: Vector3 = pair[j].global_position+Vector3.UP*r*0.21*1.13
		var angle := preload("res://tests/motion.gd").enamel_angle(game,image,face,r*0.52,r*0.81,true,true)
		var expected := -rest-turn*16/20 if j else turn
		errors[j] = absf(rad_to_deg(angle_difference(angle,expected))) if is_finite(angle) else INF
	return errors

func record_gold(replay: bool, sample: bool):
	var capture := not replay and DisplayServer.get_name()!="headless"
	if sample: assert(capture)
	if capture: assert(output and DirAccess.make_dir_recursive_absolute(output)==OK)
	var cursor = preload("res://tests/pointer.gd").new()
	game.hud.add_child(cursor)
	site = 1
	var s = game.state
	s.muted = true
	var level := 1 if "--first-pair" in OS.get_cmdline_user_args() else 2
	s.levels = [3,level,0,0]
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.automatic = false
	game.pitch = 0.82
	game.zoom = 7.5
	game.focus = Vector3(1.7,1.9,0.96)
	game.yaw = 0
	game.update_camera()
	s.brass = s.cost(1)-s.rate()*4.3
	var funded_at: float = s.output_angle+(s.cost(1)-s.brass)*TAU/s.yield_per_turn()
	var pixels := Vector2.ZERO
	var measured := 0
	var src: Vector2 = game.screen_point(game.bench_source())
	var dest: Vector2 = game.screen_point(game.mount_point(1))
	var stop := 0.0
	var travel: float = (s.FOLLOWER_STOP/s.SEAT_LIMIT-1)*s.seat_limit(1)*s.FOLLOWER_RATIO
	var peak_error := 0.0
	for i in 144:
		var p := src.lerp(dest,smoothstep(2,15,i))
		if i>15: p = dest.lerp(grip(0),smoothstep(15,23,i))
		if i>=23: p = grip(s.seat_limit(1)*smoothstep(23,48,i))
		if i==50: stop = game.follower_stop_angle()
		if i>49 and i<=90:
			var a := stop+travel*(1.0-smoothstep(64,90,i))
			var target: Vector2 = game.band_center()+Vector2.from_angle(a)*Vector2(1,game.view_sine)*game.band_radius()
			p = p.lerp(target,smoothstep(49,63,i))
		if i>=91: p = cursor.position.lerp(Vector2(1160,620),smoothstep(91,109,i))
		if i in [2,23,64]: button(p,true)
		var down := i in range(2,16) or i in range(23,50) or i in range(64,92)
		if down: move(p)
		if i in [15,49,91]: button(p,false)
		game._process(1.0/24)
		if i==49: assert(s.follower_ready())
		if i in range(64,91):
			var expected: float = s.seat_limit(1)+travel*smoothstep(64,90,i)/s.FOLLOWER_RATIO
			peak_error = maxf(peak_error,absf(expected-s.seated[1]))
			assert(peak_error<0.0001)
		if i>=15: check_stack(level,not s.jobs.has(1))
		# Include both sides of the clutch change and the older index
		# crossing the gaps in the upper wheel at frames 107–111.
		if sample and i not in [64,71,77,84,89,90,97,102,103,104,107,108,111,123,135,143]: continue
		var path := output.path_join("%03d.jpg"%i)
		if capture:
			cursor.show_at(p,down)
			game.hud.queue_redraw()
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(path,0.98)==OK)
		if (replay or sample) and i>=64:
			var image := Image.load_from_file(path)
			measured += 1
			assert(image and image.get_size()==Vector2i(1280,800))
			var turn: float = s.seat_limit(1)+travel*smoothstep(64,90,i)*1.25+maxf(0,s.output_angle-funded_at)
			var errors := gold_errors(image,turn)
			assert(errors.x<3 and errors.y<3,"Enamel phase error %s degrees on frame %d"%[errors,i])
			pixels = pixels.max(errors)
	assert(s.jobs.has(1) and is_equal_approx(s.roof_share(1),s.FOLLOWER_STOP))
	assert(measured==(16 if sample else 80 if replay else 0))
	if measured: print("Peak copper and gold errors over ",measured," frames ",pixels," degrees")
	print("PASS: 144 frames, gold wheel input peak error ",peak_error," rad")

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var replay := "--replay-gold" in OS.get_cmdline_user_args()
	var sample := "--sample-gold" in OS.get_cmdline_user_args()
	if replay or sample or "--record-gold" in OS.get_cmdline_user_args():
		await record_gold(replay,sample)
		quit()
		return
	if "--record-roof" in OS.get_cmdline_user_args():
		await record()
		quit()
		return
	opening()
	for id in 2:
		site = id
		check_packets()
		check_advice()
		check_guides()
		check_funding()
		for level in range(1,5):
			for hz in [30,60,120]:
				stroke(level,hz,hz/30)
			stroke(level,120,1)
			stop(level)
	for level in range(1,5):
		await gold_test(level)
		for hz in [30,60,120]: await powered_gold(level,hz)
	print("Roof stroke peak deviation ",peak," rad")
	assert(peak<0.00002 and trials==32)
	print("PASS: 32 powered roof strokes, rate cap, reversal, clutch handoff, gear phase, four planned and twelve powered gold strokes")
	quit()

# Take the powered 20-tooth wheel on each new pair. Compare an identical
# motor-only run and inspect every earlier gear throughout the stroke.
func powered_gold(level: int, hz: int):
	site = 1
	prepare(level)
	var s = game.state
	assert(not s.can_push_gold(1) and s.push_roof(1,99,true)==0)
	assert(s.push_roof(1,99)>0 and is_equal_approx(s.progress(1),.5))
	game._process(0)
	var close := hz==60
	if close:
		game.act("focus_roof")
		settle()
	var motor = s.simulation_copy()
	var arc: Vector2 = game.gold_arc(1)
	var start := arc.x
	var half := lead()
	assert(is_equal_approx(arc.x-arc.y,half*.5*16/20))
	var p: Vector2 = game.gold_point(1,start).round()
	assert(game.hud.target(p)=="roof",str([level,hz,p,game.hud.target(p)]))
	if hz==30: await photo("works-city-"+str(level))
	if close: await photo("works-ready-"+str(level))
	button(p,true)
	assert(game.pushing_gold and game.seating==1)
	var initial: float = s.workshop_hand(1)
	var shaft: float = s.output_angle
	var dt := 1./hz
	for tick in hz*2:
		game._process(dt)
		motor.advance(dt)
		p = game.gold_point(1,start-3.6*dt*(tick+1)).round()
		var powered := lead()
		move(p)
		if not game.pushing_gold: assert(lead()==powered)
		assert(absf(game.gold_arc(1).y-arc.y)<.00001)
		check_stack(level,false)
		assert(absf(s.brass-motor.brass)<.00001 and absf(s.output_angle-motor.output_angle)<.00001)
		assert(absf(lead()-half-(s.workshop_hand(1)-initial)-(s.output_angle-shaft))<.00001)
		if close and tick==18:
			assert(game.roof_help_time>0)
			await photo("works-turn-"+str(level))
			if output:
				var image := root.get_texture().get_image()
				var errors := gold_errors(image,s.output_angle+s.works_offsets[level-1])
				assert(errors.is_finite() and errors.x<2 and errors.y<2,str(errors))
		if not s.can_push_gold(1): break
	assert(not s.can_push_gold(1) and motor.progress(1)<.75)
	if game.pushing_gold: assert(is_equal_approx(s.progress(1),.75))
	assert(s.push_roof(1,99,true)==0)
	button(p,false)
	game._process(dt)
	assert(not game.pushing_gold and s.progress(1)>.75)
	if close: await photo("works-stop-"+str(level))
	print("Brassworks ",level+1," | ",hz," Hz | motor ",motor.progress(1)," vs 75%")
