extends "res://tests/rim.gd"
## Follow both Starwatch tools through the funding boundary.
const State = preload("res://kingdom.gd")
const DT := 1.0/30
var film := OS.get_environment("STARWATCH_FILM")
var frame := 0
var peak := 0.0
var tool: Node3D
var tip: Vector3

func mark() -> Vector2:
	return game.screen_point(tool.to_global(tip))

func sample(delta := DT):
	game._process(delta)
	if game.dial_ready():
		assert(tool.is_visible_in_tree())
		peak = maxf(peak,mark().distance_to(game.dial_mark()))
	if film:
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(film.path_join("%03d.png"%frame))==OK)
		frame += 1

func sweep(map):
	var s = game.state
	var trial = s.simulation_copy()
	trial.brass = 4000
	assert(trial.invest(2,1))
	var key: Node3D = map.finial_key
	var deck: Node3D = map.lifts[2][1][0].get_node("Footing")
	var job: Dictionary = trial.jobs[5]
	for i in 501:
		job.left = job.angle*(1-i*0.001)
		map.sample_builds(trial)
		if i<160 or i>380: assert(not key.visible)
		if i>=250 and i<=360: assert(key.visible and is_equal_approx(key.scale.y,1))
		if i==250:
			var hub: Node3D = map.docks[2].get_node("Socket")
			var shaft: MeshInstance3D = map.lifts[2][1][0].get_node("KeyJournal").get_child(0)
			var axle := -INF
			for mesh in hub.get_children():
				if mesh is MeshInstance3D:
					axle = maxf(axle,(mesh.global_transform*mesh.get_aabb()).end.y)
			var journal: AABB = shaft.global_transform*shaft.get_aabb()
			assert(absf(journal.position.y-axle)<0.0001)
			assert(absf(journal.end.y-key.global_position.y)<0.0001)
		assert(not (key.visible and deck.visible))
	map.sample_builds(s)

func check_funding(s):
	var paid = s.simulation_copy()
	paid.brass = paid.order_price()-0.1
	var start: float = paid.shafts[1]
	var price: int = paid.order_price()
	var before: float = paid.brass
	var gross: float = paid.advance(0.5,2)
	assert(paid.jobs.has(5) and paid.couplings[1]==0 and paid.shafts[1]==start)
	assert(absf(before+gross-price-paid.brass)<0.00001)
	paid.release_rim(2)
	assert(paid.couplings[1]==s.ordered_slot)
	paid.advance(0.1)
	assert(paid.shafts[1]>start)

func stroke(step: int):
	var s = game.state
	var map = game.island.districts
	var line = map.lines[2]
	s.brass = 0
	drag(line.origin,line.ports[0])
	assert(s.order==2 and s.turn_rim(2,TAU*2)>0)
	game._process(0)
	tool = map.finial_key if step==1 else map.docks[2].find_child("Dome",true,false)
	# Read the top center of the handle from the rotating mesh.
	var points := []
	var height := 0.32 if step==1 else 2.17
	for mesh in tool.get_children():
		for v in mesh.transform*mesh.mesh.get_faces():
			if absf(v.y-height)<0.0001 and v.z>0.7 and not points.has(v): points.append(v)
	assert(points.size()==(17 if step==1 else 4),str(points.size()))
	tip = Vector3.ZERO
	for point in points: tip += point/points.size()
	var threshold: int = s.tooling_price(2)
	s.brass = threshold-35.0
	assert(not game.dial_ready() and s.turn_dial(1,2)==0)
	for i in 26: await sample()
	assert(game.hud.message.ends_with("ready"))
	assert(not game.island.cranks[5].get_node("Posts").visible)
	assert(game.dial_ready() and game.on_dial(mark()))
	check_funding(s)
	var start: float = s.shafts[1]
	var driven: float = s.turns[1][0]
	var ratio := 1.0 if step==1 else 1.0/3
	var goal: Vector2 = game.dial_mark(s.dial_remaining(2)*ratio)
	button(mark(),true)
	assert(game.turning_dial)
	var angle := 0.0
	for i in 85:
		var initial: float = s.shafts[1]-start
		angle += -0.045 if i>=12 and i<17 else 0.045
		move(game.dial_mark(angle-initial*ratio))
		if not game.dial_ready(): break
		await sample()
		var travel: float = s.shafts[1]-start
		assert(absf(travel*ratio-0.045*(i+1 if i<12 else maxi(12,i-9)))<0.0001)
		assert(absf(s.turns[1][0]-driven-travel/s.gearing(1))<0.0001)
		assert(goal.distance_to(game.dial_mark(s.dial_remaining(2)*ratio))<0.01)
		if i==17:
			var copy = s.simulation_copy()
			copy.cancel_order()
			assert(copy.turn_dial(1,2)==0 and copy.stage(2,2))
			assert(copy.progress(5)==s.progress(5) and copy.dial_remaining(2)==s.dial_remaining(2))
	button(goal,false)
	assert(s.order==2 and is_equal_approx(s.progress(5),s.tooling_stop(2)))
	for i in 12: await sample()
	assert(goal.distance_to(mark())<0.01 and s.turn_dial(1,2)==0)
	s.brass = s.order_price()-0.1
	game._process(DT)
	assert(s.jobs.has(5) and s.couplings[1]==1 and not game.dial_ready())
	assert(s.progress(5)>=s.tooling_stop(2) and s.progress(5)<s.tooling_stop(2)+0.005)
	game._process(100)
	settle()
	assert(s.projects[1]==step+1)

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	if film: DirAccess.make_dir_recursive_absolute(film)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,0]
	s.projects = [3,1,0,0,0]
	s.couplings = [1,1,0,0,0]
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(2)
	settle()
	sweep(game.island.districts)
	for step in [1,2]: await stroke(step)
	assert(peak<0.01)
	print("PASS: Starwatch | 501 key poses, 2 funding handoffs and peak grip error ",peak," px")
	quit()
