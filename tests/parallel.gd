extends "res://tests/rim.gd"
## Navigate the footer and fit both branches with actual pointer events.
func visit(i: int):
	var p := Vector2(968 if i==3 else 1144,752)
	assert(game.hud.target(p)=="visit"+str(i))
	button(p,true)
	button(p,false)
	settle()
	assert(game.region==i)

func capture(title: String):
	game._process(0)
	game.hud.queue_redraw()
	await process_frame
	await process_frame
	var folder := OS.get_environment("BRANCH_SHOTS")
	if folder:
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(folder.path_join(title+".png"))==OK)

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,0,0,0]
	s.couplings = [1,1,0,0,0]
	s.brass = 8500
	game.island.populate(s)
	game.act("home")
	game._process(4)
	await capture("fork")
	var lines = game.island.districts.lines
	visit(3)
	s.brass = 8500
	drag(lines[3].origin,lines[3].ports[0])
	game._process(1)
	var funds: float = s.brass
	s.brass = s.PROJECT_COSTS[3][0]
	assert(game.hud.branch_status(4)=="Build in parallel")
	s.brass = funds
	assert(game.hud.branch_status(4)=="Plan in parallel")
	await capture("offer")
	visit(4)
	drag(lines[4].origin,lines[4].ports[0])
	assert(s.order==4 and game.hud.branch_status(4).begins_with("Planned"))
	await capture("planned")
	s.brass = s.order_price()
	game._process(1)
	assert(s.jobs.has(6) and s.jobs.has(7))
	await capture("together")
	visit(3)
	drag(lines[3].ports[0],lines[3].origin)
	assert(game.hud.branch_status(3).begins_with("Paused"))
	var single: float = s.steady_speed(s.drive)
	var held: float = s.progress(6)
	var lifting: float = s.progress(7)
	game._process(1)
	assert(s.progress(6)==held and s.progress(7)>lifting)
	await capture("paused")
	drag(lines[3].origin,lines[3].ports[1])
	game._process(1)
	assert(s.progress(6)>held and s.progress(7)>lifting)
	assert(s.steady_speed(s.drive)<single)
	await heavy_pair()
	print("PASS: parallel navigation, planning, funding, pause and restart")
	quit()

# At the Waterwheel cam both lifts are just too heavy for either
# local downshift alone. Free one load and the spare pair suffices.
func heavy_pair():
	var s = game.state
	s.jobs.clear()
	s.projects = [3,3,2,3,0]
	s.brass = 150000
	s.speed = 0
	s.shift(true)
	assert(s.invest(3,2,2) and s.invest(4,3,2))
	s.jobs[6].left = s.jobs[6].handoff
	assert(s.change_cam(s.jobs[6]))
	game.island.populate(s)
	game.fly_to(3)
	settle()
	game._process(1)
	assert(s.speed==0 and s.overloaded())
	for region in [3,4]:
		assert(game.hud.branch_status(region).begins_with("Stalled"))
		var plan = s.recovery(region)
		assert(plan.main and plan.restart)
	await capture("both-stalled")
	var times = s.compare_pairs(3)
	assert(is_inf(times.times.x) and is_inf(times.times.y))
	var key := InputEventKey.new()
	key.keycode = KEY_X
	key.pressed = true
	game._input(key)
	assert(not s.drive)
	for slot in [1,2]:
		assert(absf(s.stage_seconds(3,slot)-times.torque_time[slot-1])<0.001)
	game._process(0.5)
	assert(s.speed>0 and s.progress(7)>0 and s.progress(6)>0.5)
	game._input(key)
	game._process(2)
	assert(s.speed==0)
	await capture("shift-back")
	visit(4)
	var lines = game.island.districts.lines
	drag(lines[4].ports[1],lines[4].origin)
	assert(s.couplings[3]==0 and s.overloaded())
	var held: float = s.shafts[3]
	await capture("one-stalled")
	visit(3)
	var plan = s.recovery(3)
	assert(not plan.main and not plan.release and plan.restart and plan.region==3)
	await capture("recover")
	var folder := OS.get_environment("BRANCH_SHOTS")
	if folder:
		var image := Image.load_from_file(folder.path_join("recover.png"))
		var source: Vector2 = game.screen_point(lines[3].ports[0])
		var hub: Vector2 = game.screen_point(lines[3].origin)
		var visible := 0
		for i in range(20,61):
			var pixel := image.get_pixelv(Vector2i(source.lerp(hub,i/100.0)))
			if pixel.g>0.75 and pixel.b>0.65 and pixel.r<0.65: visible += 1
		print("Visible reduction guide samples ",visible,"/41")
		assert(visible>=36)
	drag(lines[3].ports[0],lines[3].origin)
	game._process(1)
	assert(s.couplings[2]==1 and s.shafts[3]==held and s.speed>0)
	assert(game.hud.branch_status(3).begins_with("Lifting"))
	await capture("restarted")
