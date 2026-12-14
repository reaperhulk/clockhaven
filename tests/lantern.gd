extends "res://tests/rim.gd"
## Pick the actual turquoise inlay and follow the visible socket under load.
const DT := 1.0/30
var folder := OS.get_environment("LANTERN_FILM")
var frame := 0
var wheel: Node3D
var pins := []
var mark := Vector3.ZERO
var peak := 0.0

func pick() -> Vector2:
	return game.screen_point(wheel.to_global(mark))

func sample():
	game._process(DT)
	assert(wheel.is_visible_in_tree())
	assert(not game.island.cranks[5].get_node("Posts").visible)
	var shaft: float = game.state.shafts[1]
	assert(absf(angle_difference(-shaft,wheel.rotation.y))<0.0001)
	for pin in pins:
		var azimuth: float = pin.get_parent().position.signed_angle_to(Vector3.BACK,Vector3.UP)
		var phase: float = 32*wheel.rotation.y+12*pin.rotation.y+44*azimuth
		assert(absf(angle_difference(PI,phase))<0.0001)
	if game.dial_ready(): peak = maxf(peak,pick().distance_to(game.dial_mark()))
	if folder:
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(folder.path_join("%03d.png"%frame))==OK)
		frame += 1

# A player arriving with enough brass can miss the unfunded rim stroke.
# In this case the motor must reach the same seat before a grip is legal.
func check_paid_start(s):
	for slot in [1,2]:
		var trial = s.simulation_copy()
		trial.brass = trial.PROJECT_COSTS[1][0]
		assert(trial.invest(2,0,slot))
		while trial.progress(5)<trial.HAND_LIMIT-1e-8:
			assert(trial.turn_dial(1,2)==0)
			trial.advance(DT)
			assert(trial.speed>0)
		assert(trial.turn_dial(0.3,2)>0 and not trial.couplings[1])
		trial.release_rim(2)
		assert(trial.couplings[1]==slot)
		trial.uncouple(2)
		var limit: float = trial.dial_remaining(2)
		assert(is_equal_approx(trial.turn_dial(TAU,2),limit))
		trial.release_rim(2)
		assert(not trial.couplings[1] and is_equal_approx(trial.progress(5),0.5))

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	if folder: DirAccess.make_dir_recursive_absolute(folder)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,0]
	s.projects = [3,0,0,0,0]
	s.couplings = [1,0,0,0,0]
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(2)
	settle()
	var map = game.island.districts
	var line = map.lines[2]
	wheel = map.docks[2].find_child("SocketWheel",true,false)
	for item in game.island.gears:
		if item[0].get_parent().get_parent()==wheel.get_parent().get_parent() and item[0]!=wheel:
			pins.append(item[0])
	assert(pins.size()==3)
	# Recover the center of the upper face of the enamel bar from its vertices.
	var top := []
	for v in wheel.get_child(0).mesh.get_faces():
		if v.y>0.166 and v.z>0.4 and not top.has(v): top.append(v)
	assert(top.size()==4)
	for v in top: mark += v/4
	check_paid_start(s)
	s.brass = 0
	drag(line.origin,line.ports[0])
	assert(s.order==2 and s.turn_rim(2,10)==4.75)
	assert(not game.dial_ready() and s.turn_dial(1,2)==0)
	var plan = s.simulation_copy()
	plan.brass = 1727
	assert(plan.turn_dial(1,2)==0)
	plan.brass = 1728
	assert(is_equal_approx(plan.turn_dial(TAU,2),2.85))
	assert(plan.brass==1728 and is_equal_approx(plan.progress(5),0.4))
	plan.brass = plan.order_price()
	plan.advance(DT,2)
	assert(is_equal_approx(plan.dial_remaining(2),1.9))
	plan.release_rim(2)
	assert(plan.couplings[1]==1)
	s.brass = s.order_price()
	for i in 18: await sample()
	assert(game.dial_ready() and game.on_dial_handle(pick()))
	# Check the inlay at shallow and steep pitches, across all
	# azimuths at three zoom settings.
	var view := Vector3(game.yaw,game.pitch,game.zoom)
	for angle in 24:
		game.yaw = angle*TAU/24
		for pitch in [0.28,0.7,1.35]:
			game.pitch = pitch
			for zoom in [4.5,13.0,20.0]:
				game.zoom = zoom
				game.update_camera()
				assert(game.on_dial_handle(pick()) and game.on_dial(pick()))
				peak = maxf(peak,pick().distance_to(game.dial_mark()))
	game.yaw = view.x
	game.pitch = view.y
	game.zoom = view.z
	game.update_camera()
	var start: float = s.shafts[1]
	var goal: Vector2 = game.dial_mark(s.dial_remaining(2))
	var idle: float = s.turns[1][1]
	var driven: float = s.turns[1][0]
	button(pick(),true)
	assert(game.turning_dial and not s.couplings[1])
	var angle := 0.0
	for i in 100:
		angle += -0.06 if i>=14 and i<20 else 0.06
		var travel: float = s.shafts[1]-start
		var p: Vector2 = game.dial_mark(angle-travel)
		move(p)
		if not game.dial_ready(): break
		await sample()
		var advance: float = s.shafts[1]-start
		assert(absf(advance-0.06*(i+1 if i<14 else maxi(14,i-11)))<0.0001)
		assert(s.turns[1][1]==idle and not s.couplings[1])
		assert(absf(s.turns[1][0]-driven-advance/s.gearing(1))<0.0001)
		assert(goal.distance_to(game.dial_mark(s.dial_remaining(2)))<0.01)
		if i<14 or i>=25: peak = maxf(peak,pick().distance_to(p))
	assert(s.couplings[1]==1 and is_equal_approx(s.progress(5),0.5))
	assert(not game.turning_dial and s.turn_dial(1,2)==0 and peak<0.01)
	button(goal,false)
	for i in 24: await sample()
	assert(s.progress(5)>0.5)
	game._process(60)
	settle()
	assert(s.projects[1]==1)
	if folder:
		game.zoom = 7.2
		game.focus = map.docks[2].to_global(Vector3.UP*0.83)
		game.pitch = 0.61
		game.yaw = -0.21
		game.update_camera()
		await portrait("row")
	s.brass = s.PROJECT_COSTS[1][1]
	assert(s.invest(2,1))
	game._process(80)
	assert(s.projects[1]==2 and not wheel.is_visible_in_tree())
	if folder:
		settle()
		game.zoom = 7.2
		game.focus = map.docks[2].to_global(Vector3.UP*0.83)
		game.pitch = 0.61
		game.yaw = -0.21
		game.update_camera()
		await portrait("observatory")
	print("PASS: Lantern row | 3 mesh contacts, reverse stroke and powered return | peak ",peak," px")
	quit()

func portrait(label: String):
	game.hud.visible = false
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(folder.path_join(label+".png"))==OK)
