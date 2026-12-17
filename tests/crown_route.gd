extends "res://tests/north_input.gd"
## Time the optional Crown route from an idle first-era city with the
## standard campaign upgrades, enough brass and four unbooked cables.
var elapsed := 0.
var decision := 1.
var chart

func wait_for_drive(dt: float):
	game._process(dt)
	elapsed += dt

# Include travel and decision time even in a headless simulation.
func visit(p: Vector2):
	wait_for_drive(decision)
	pull(p,p)
	assert(game.flight.is_running())
	game.flight.custom_step(1.)
	game.update_camera()
	wait_for_drive(.8)

func ship(town: int, back: bool):
	var line = map.sites[town].tram
	assert(map.following and map.selected==town)
	var s = game.state
	wait_for_drive(decision)
	var head: Vector2 = map.freight_point(game,town,back)
	var tail: Vector2 = map.freight_point(game,town,not back)
	pull(head,tail)
	if back:
		assert(s.returning(town) and not line.recall(s))
	else:
		assert(s.freight.has(town) and not line.dispatch(s))
	visit(map.freight_sign(game,9).get_center())
	assert(chart.visible(map,s))

func prepare(s):
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings = [1,1,1,1,1]
	s.north.fill(3)
	s.brass = 200000
	s.speed = s.steady_speed(false)

func run():
	await route()
	print("PASS: Crown route, four cable visits and safe docking")
	quit()

func route():
	if "--explore" in OS.get_cmdline_user_args(): decision = 4.
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	map = game.north
	chart = map.chart
	var s = game.state
	s.muted = true
	prepare(s)
	game.island.populate(s)
	map.enter(game)
	settle()
	visit(map.site_tag(game,9).get_center())
	assert(chart.visible(map,s))
	for i in 4:
		visit(chart.slot(i).get_center())
		ship(chart.ROUTES[i],false)
	for j in 300:
		if s.deliveries()==4: break
		wait_for_drive(.1)
	assert(s.deliveries()==4)
	var shipped := elapsed
	for i in 4:
		wait_for_drive(decision)
		var pos: Vector2 = chart.slot(i).get_center()
		pull(pos,pos)
		assert(chart.active(s)==i)
		click(chart.globe(game),true,false)
		for p in chart.PATHS[i]:
			wait_for_drive(.3)
			var motion := InputEventMouseMotion.new()
			motion.position = p
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			game._input(motion)
		assert(chart.count==6)
		click(chart.PATHS[i][-1],false,false)
		for j in 300:
			if chart.lit(s,i)==6: break
			wait_for_drive(.05)
		assert(chart.lit(s,i)==6)
		wait_for_drive(1.3)
	assert(s.chart_choices()==15)
	var traced := elapsed
	var gain: float = s.rewind_gain()
	var first: Vector2 = chart.cable_slot(0).get_center()
	game.hud.mouse = first
	await capture("cables")
	pull(first,first+Vector2(10,0))
	assert(chart.visible(map,s) and not game.hud.confirm)
	key(KEY_X)
	key(KEY_2)
	for i in 4:
		var town: int = chart.ROUTES[i]
		var p: Vector2 = chart.cable_slot(i).get_center()
		assert(chart.slot_at(game,p)==chart.CABLE+i)
		visit(p)
		assert(map.sites[town].tram.rpm(s)>=map.Tram.RETURN_RPM)
		ship(town,true)
		if i==0 and s.returning(town):
			game.hud.mouse = p
			await capture("returning")
	# Docking removes the route while the button is down. Releasing over
	# the newly exposed star slot must not open the rewind confirmation.
	var last: Vector2 = chart.cable_slot(3).get_center()
	var docking: bool = s.returning(chart.ROUTES[3])
	assert(docking or decision>1.)
	if docking:
		click(last,true,false)
		assert(chart.pressed_slot==chart.CABLE+3)
	for j in 300:
		if s.completed_returns()==4: break
		wait_for_drive(.1)
	if docking: click(last,false,false)
	assert(not game.hud.confirm and chart.visible(map,s))
	assert(s.completed_returns()==4 and is_equal_approx(s.rewind_gain(),gain+.4))
	assert(s.pending_trips()==0 and chart.complete(s)==4)
	assert(elapsed<90 if decision==1. else elapsed<180)
	game.hud.mouse = Vector2.ZERO
	await capture("home")
	print("Crown seconds | %.1f s decisions | shipments %.2f | charts %.2f | returns %.2f | total %.2f"%[decision,shipped,traced-shipped,elapsed-traced,elapsed])
