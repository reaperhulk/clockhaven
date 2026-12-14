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
	s.brass = s.cost(site)-0.00001
	game._process(0.001)
	assert(game.pushing_roof and game.seating==site and absf(lead()-0.4)<0.004)
	move(grip(0.54))
	assert(absf(lead()-0.54)<0.004)
	button(grip(0.54),false)
	check_stack(s.levels[site],false)
	var hand: float = s.roof_share(site)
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
	assert(absf(time-87.5)<1.0)
	game.act("home")

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	if "--record-roof" in OS.get_cmdline_user_args():
		await record()
		quit()
		return
	opening()
	for id in 2:
		site = id
		check_packets()
		check_guides()
		check_funding()
		for level in range(1,5):
			for hz in [30,60,120]:
				stroke(level,hz,hz/30)
			stroke(level,120,1)
			stop(level)
	print("Roof stroke peak deviation ",peak," rad")
	assert(peak<0.00002 and trials==32)
	print("PASS: 32 powered roof strokes, rate cap, reversal, clutch handoff and gear phase")
	quit()
