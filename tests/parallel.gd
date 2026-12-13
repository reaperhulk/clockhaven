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
	print("PASS: parallel navigation, planning, funding, pause and restart")
	quit()
