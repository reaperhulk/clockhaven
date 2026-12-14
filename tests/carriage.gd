extends "res://tests/bench.gd"
## Push a real point on the lifting ring while the motor runs.
var pickup := 0.0
var recording := "--record" in OS.get_cmdline_user_args()
var cursor
var frame := 0

func record(p: Vector2, down: bool):
	if not recording: return
	cursor.show_at(p,down)
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg(output.path_join("%03d.jpg"%frame),0.98)==OK)
	frame += 1

func grip(id: int, turn: float) -> Vector2:
	var local := Vector3.BACK.rotated(Vector3.UP,pickup+turn)
	return game.screen_point(game.state.PLOTS[id]+Vector3.UP*0.73+local*game.island.RADII[id])

func lift(id: int):
	game.state = State.new()
	var s = game.state
	s.muted = true
	s.levels = [2,0,0,0] if id==1 else [3,2,0,0]
	if id==2: s.projects[0] = 3
	game.island.populate(s)
	game.act("home")
	settle()
	game._process(0.2)
	s.brass = s.cost(id)
	drag(game.bench_source(),game.mount_point(id))
	settle()
	assert(s.jobs.has(id) and s.push_roof(id,99)==0)
	for i in 360:
		game._process(1.0/60)
		if s.can_push_carriage(id): break
	assert(s.can_push_carriage(id) and s.progress(id)<0.26)
	var ring: Node3D = game.island.cranks[id]
	if recording:
		for i in 15:
			game._process(1.0/30)
			var mark: Vector2 = game.carriage_center(id)+Vector2.from_angle(game.carriage_arc(id).x)*Vector2(1,game.view_sine)*game.carriage_radius(id)
			await record(mark+Vector2(-60,40)*(1-smoothstep(0,14,i)),false)
	var angles: Vector2 = game.carriage_arc(id)
	pickup = PI/2+game.yaw-angles.x
	var tick: float = (pickup-ring.rotation.y)*game.island.HOOP_MARKS/TAU
	assert(absf(tick-roundf(tick))<0.0001)
	var p := grip(id,0)
	await photo("hoist%d-ready"%id)
	print(id," pickup ",p," center ",game.carriage_center(id)," target ",game.hud.target(p))
	assert(game.hud.target(p)=="roof" and game.roof_at(game.carriage_center(id))!=id)
	button(p,true)
	assert(game.pushing_roof and game.seating==id)
	# Back up and retrace, then let the motor run under a resting hand.
	move(grip(id,-0.3))
	move(p)
	for i in 9:
		game._process(1.0/60)
		move(p)
		if i%2==0: await record(p,true)
	assert(s.roof_share(id)==0)
	var before: float = s.output_angle
	var start: float = ring.rotation.y
	var offset: float = s.feed_phase[id]
	var hand := 0.0
	var peak := 0.0
	for i in range(1,60):
		game._process(1.0/60)
		var balance: float = s.brass
		var shaft: float = s.output_angle
		p = grip(id,i*0.075)
		move(p)
		assert(s.brass==balance and s.output_angle==shaft and s.feed_phase[id]==offset)
		hand = s.roof_share(id)*s.jobs[id].angle
		var error := absf(angle_difference(ring.rotation.y,start+s.output_angle-before+hand))
		peak = maxf(peak,error)
		if s.can_push_carriage(id): assert(absf(game.carriage_arc(id).y-angles.y)<0.00001)
		if i%2==0: await record(p,true)
		if i==14: await photo("hoist%d-moving"%id)
		if not s.can_push_carriage(id): break
	assert(hand>0.25 and peak<0.00002)
	# The motor may cross the stop on the tick immediately before input.
	assert(s.progress(id)>=s.ROOF_STOP and s.progress(id)<0.505 and s.push_roof(id,99)==0)
	button(p,false)
	if recording:
		for i in 34:
			game._process(1.0/30)
			await record(p+Vector2(60,-50)*smoothstep(0,23,i),false)
	else: game._process(0.35)
	assert(absf(angle_difference(ring.rotation.y,start+s.output_angle-before+hand))<0.00002)
	assert(s.save_game()==OK)
	var restored := State.new()
	restored.restore()
	assert(absf(restored.roof_share(id)-s.roof_share(id))<0.00001)
	await photo("hoist%d-return"%id)
	game._process(45)
	assert(s.levels[id]==1 and not game.island.cranks.has(id))
	print(id," lead ",hand," peak ",peak)

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	cursor = preload("res://tests/pointer.gd").new()
	cursor.hide()
	game.hud.add_child(cursor)
	for id in [1,2]: await lift(id)
	print("PASS: lifting ring phase, reversal, save and motor return")
	quit()
