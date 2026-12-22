extends "res://tests/north_input.gd"

var film := OS.get_environment("DAWN_FILM")
var cursor
var frame := 0

func point_at(angle: float) -> Vector2:
	var wheel: Node3D = map.sites[0].chain[2]
	var axis := wheel.global_position+Vector3.UP*0.075
	var dir := Vector3(cos(angle),0,sin(angle)).rotated(Vector3.UP,game.yaw)
	return game.screen_point(axis+dir*0.63)

func move_to(p: Vector2):
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._input(motion)

func sample(p: Vector2):
	if not film: return
	cursor.show_at(p,map.assist.held or map.held>=0 or map.polish.down or map.primer.down)
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg(film.path_join("%03d.jpg"%frame),0.97)==OK)
	frame += 1

func open_gate():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings.fill(1)
	s.brass = 200000
	s.north[0] = 1
	game.island.populate(s)
	game._process(4)
	map = game.north
	map.enter(game)
	settle()
	var start: Vector2 = map.grip_point(game,0)
	pull(start,start+Vector2(112,0))
	settle()
	assert(map.assist.available(game))
	if film:
		DirAccess.make_dir_recursive_absolute(film)
		cursor = preload("res://tests/pointer.gd").new()
		game.hud.add_child(cursor)

func visit_workshop(i: int):
	var s = game.state
	map.frame(game,false)
	settle()
	var p: Vector2 = map.tool_point(game,i)
	for k in 36:
		var edge: Vector2 = p+Vector2.from_angle(TAU*k/36)*map.TOOL_RING
		assert(map.pick(game,edge)==Vector2i(i,-1),str(i," ",edge," ",map.pick(game,edge)))
	for source in map.Tram.ROUTES:
		var cap: Vector2 = map.freight_point(game,source,true)
		assert(p.distance_to(cap)>map.TOOL_RING+27,str(i," vs ",source," ",p.distance_to(cap)))
	game.hud.mouse = p
	map.hint_age = 0
	await capture(N.NAMES[i]+"-map")
	var funds: float = s.brass
	click(p,true,false)
	click(p,false,false)
	assert(s.brass==funds and s.north_site==-1 and map.selected==i and map.detail and not map.following)
	settle()

func check_collar():
	var band: MeshInstance3D = map.collar
	assert(band.get_parent()==map.sites[0].tower)
	var box := band.get_aabb()
	# The lower casting ends at 0.93. The upper starts at 2.47.
	assert(map.LOWER+box.position.y>0.93 and map.UPPER+box.end.y<2.47)
	check_slide(map.sites[0],band,12)

# Feed two seconds of the same stroke through input, projection, and the
# motor. A 30 Hz mouse on a 144 Hz display alternates 4 and 5 frame gaps.
func cadence():
	var saved = game.state
	var passive = saved.simulation_copy()
	passive.advance(2.)
	var passive_time: float = passive.north_seconds(1)
	var reference := Vector2.ZERO
	for pixels in [false,true]:
		for hz in [30,60,120,144,165,240]:
			for mouse in [30,60,120,240]:
				if mouse>hz: continue
				game.state = saved.simulation_copy()
				var s = game.state
				var first: float = s.shafts[4]
				var work := 0.0
				var p := point_at(-2.6)
				click(p.round() if pixels else p,true,false)
				assert(map.assist.held)
				for j in 2*hz:
					var packet: int = (j+1)*mouse/hz
					if packet!=j*mouse/hz:
						p = point_at(-2.6+packet*3.0/mouse)
						move_to(p.round() if pixels else p)
					game._process(1.0/hz)
					work += s.hand_work
					# No credit before the first sample, no flicker after.
					assert((s.hand_work>0)==(packet>0))
					assert(work<=s.HAND_TORQUE*(3.*packet/mouse+.05))
				var travel: float = s.shafts[4]-first
				print("Dawn | %d Hz mouse, %d Hz display, pixels=%s | %.3f J, %.5f rad"%[mouse,hz,pixels,work,travel])
				if reference==Vector2.ZERO: reference = Vector2(work,travel)
				assert(work>0 and absf(work/reference.x-1)<.03)
				assert(absf(travel/reference.y-1)<.01)
				click(p,false,false)
				assert(absf(map.assist.timing.saved-(passive_time-s.north_seconds(1)))<.0001)
				game._process(1.0/hz)
				assert(s.hand_work==0 and not map.assist.held)
	# One packet can span four 120 Hz frames. Moving backward or off
	# the wheel must immediately uncouple the remaining part of the push.
	for stop in ["rest","reverse","leave"]:
		game.state = saved.simulation_copy()
		var s = game.state
		click(point_at(0),true,false)
		move_to(point_at(.06))
		game._process(1./120)
		assert(s.hand_work>0)
		if stop=="reverse": move_to(point_at(0))
		if stop=="leave": move_to(map.assist.center(game))
		for i in 5:
			game._process(1./120)
			assert((s.hand_work>0)==(stop=="rest" and i<3))
		click(point_at(0),false,false)
	game.state = saved
	game._process(0)

func run():
	open_gate()
	check_collar()
	var s = game.state
	var grip := point_at(-2.6)
	var off := point_at(-2.6+PI)
	var hub: Node3D = map.sites[0].hub
	var gear: Node3D = map.sites[0].chain[2]
	# Settle the incoming load before comparing the same two shafts.
	game._process(2)
	if not film: cadence()
	for j in 12:
		game._process(1.0/30)
		await sample(grip)
	click(grip,true,false)
	assert(map.assist.held)
	var initial_speed: float = s.speed
	var lift_start: float = map.collar.position.y
	var lead: float = (map.UPPER-map.LOWER)/N.work(s,0)
	var first: float = s.shafts[4]
	var base = s.simulation_copy()
	var energy := 0.0
	for j in 90:
		var p := point_at(-2.6+(j+1)*0.065)
		var a := gear.rotation.y
		var b := hub.rotation.y
		var shaft: float = s.shafts[4]
		move_to(p)
		game._process(1.0/30)
		var travel: float = s.shafts[4]-shaft
		assert(absf(map.collar.position.y-lift_start-lead*(s.shafts[4]-first))<0.00001)
		assert(absf(angle_difference(a,gear.rotation.y)+travel*2)<0.00001)
		assert(absf(angle_difference(b,hub.rotation.y)+travel)<0.00001)
		assert(s.hand_work>0 and s.hand_work<=0.065*s.HAND_TORQUE+0.0001)
		energy += s.hand_work
		await sample(p)
		grip = p
	base.advance(3)
	var saved: float = base.north_seconds(1)-s.north_seconds(1)
	print("Hand drive ",map.assist.timing.saved," saved, actual ",saved)
	assert(saved>.1 and absf(map.assist.timing.saved-saved)<.0001)
	await capture("tower-gain")
	var gain: float = (s.shafts[4]-first)/(base.shafts[4]-first)
	print("Dawn Gate | 3 seconds, ",energy," J | angular gain ",gain)
	assert(gain>1.1 and s.speed>base.speed and s.speed>initial_speed)
	for j in 6:
		game._process(1.0/30)
		assert(s.hand_work==0)
		await sample(grip)
	for j in 24:
		var p := point_at(-2.6+90*0.065-0.04*mini(j+1,23-j))
		move_to(p)
		game._process(1.0/30)
		assert(s.hand_work<0.0001)
		await sample(p)
	click(grip,false,false)
	assert(not map.assist.held)
	assert(absf(map.assist.timing.saved-saved)<.0001)
	await capture("tower-released")
	for j in 10:
		game._process(1.0/30)
		await sample(grip)
	click(off,true,false)
	move_to(point_at(-2.6))
	game._process(1.0/30)
	assert(s.hand_work==0)
	game.abort_drag()
	assert(not map.assist.held)
	# A burst of packets cannot move the state directly, build up
	# future assists or fill the spring. Releasing loses unspent input.
	for packets in [1,16,128]:
		click(point_at(0),true,false)
		var before: float = s.shafts[4]
		var cash: float = s.brass
		for j in packets: move_to(point_at((j+1)*0.1))
		assert(s.shafts[4]==before and s.brass==cash and s.reserve==0)
		game._process(1.0/120)
		assert(s.hand_work>0 and s.hand_work<=5.0/120*s.HAND_TORQUE)
		game._process(1.0/120)
		assert(s.hand_work==0)
		move_to(point_at(packets*0.1+0.1))
		click(point_at(0),false,false)
		game._process(1.0/120)
		assert(not map.assist.held and s.hand_work==0)
	# A short stroke ends within a tick. The motor carries on alone.
	var short = s.simulation_copy()
	var start_angle: float = short.shafts[4]
	short.advance(1.0/30,0,false,0.002)
	assert(absf(short.hand_work-0.002*short.HAND_TORQUE)<1e-8)
	assert(short.shafts[4]-start_angle>0.001)
	short.advance(1.0/30)
	assert(short.hand_work==0)
	var speed := -1.0
	for hz in [30,60,120]:
		var trial = s.simulation_copy()
		for j in hz*2: trial.advance(1.0/hz,0,false,2.0/hz)
		if speed>0: assert(absf(trial.speed-speed)<0.00001)
		speed = trial.speed
	# Speed and Overdrive together deliver 8 N·m at the hub. Even
	# a full push cannot turn a 15 N·m tower under that load.
	key(KEY_X)
	key(KEY_2)
	game._process(3)
	assert(s.speed==0 and s.north_site==0)
	click(grip,true,false)
	var stalled: float = map.collar.position.y
	var credit: float = map.assist.timing.saved
	for i in 24:
		move_to(point_at(3.25+0.1*(i+1)))
		game._process(1.0/30)
		assert(s.speed==0 and s.hand_work==0 and map.collar.position.y==stalled)
		assert(map.assist.timing.saved==credit)
	key(KEY_1)
	assert(not map.assist.held)
	game._process(0.2)
	assert(s.speed>0)
	click(grip,true,false)
	assert(map.assist.held)
	game._process(180)
	assert(is_equal_approx(map.collar.position.y,map.UPPER))
	assert(s.north[0]==2 and not map.assist.held)
	assert(not map.assist.timing.same_stage(s))
	settle()
	assert(not map.assist.available(game))
	print("PASS: Dawn Gate assist")
	quit()
