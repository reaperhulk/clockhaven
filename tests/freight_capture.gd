extends "res://tests/industrial_route.gd"
const R = preload("res://sunline.gd")
var gauge = preload("res://tests/sunline.gd").new()
var singles := 0
var rows := 0

func load_row(v,a: int,b: int):
	var s = game.state
	var stops := R.section(s,a,b)
	if stops:
		wait_for_drive(decision)
		var cost := stops.size()*R.PRICE
		var cash: float = s.brass
		if not rows:
			assert(stops==[0,1,2,3] and R.fitted(s)>=8)
			var poor = s.simulation_copy()
			poor.brass = cost-1
			assert(not R.book(poor,a,b) and not R.manifest(poor) and poor.brass==cost-1)
			assert(not R.book(s,3,4) and not R.book(s,0,0))
			await capture("connected")
		click(v.tag(game,a),true,false)
		move_to(v.tag(game,b))
		if not rows: await capture("preview")
		if R.next_level(s,a)==11: await capture("market%d"%a)
		click(v.tag(game,b),false,false)
		assert(R.manifest(s)==stops and is_equal_approx(cash-s.brass,cost))
		if not rows:
			await capture("packed")
			for i in stops: pull(v.UNDO.get_center(),v.UNDO.get_center())
			assert(is_equal_approx(cash,s.brass) and not R.manifest(s))
			pull(v.CHANGE.get_center(),v.CHANGE.get_center())
			assert(R.capacity(s)==3 and not R.book(s,a,b))
			assert(R.book(s,a,a+2) and R.earnings(s,R.manifest(s),false)==36)
			for i in 3: assert(R.undo(s))
			pull(v.CHANGE.get_center(),v.CHANGE.get_center())
			pull(v.tag(game,a),v.tag(game,b))
			assert(R.manifest(s)==stops and is_equal_approx(cash-s.brass,cost))
		rows += 1
	else:
		for i in range(a,b+1):
			wait_for_drive(decision)
			var k := R.material(i,R.next_level(s,i))
			var p: Vector2 = v.tag(game,i)
			click(v.tray(k).get_center(),true,false)
			move_to(p)
			if not singles: await capture("timber")
			click(p,false,false)
			assert(R.manifest(s).back()==i)
			singles += 1
	return R.earnings(s,R.manifest(s),R.capacity(s)==4)

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.sunburst_start(game.survey,10)
	s.fleet.erase("rail")
	s.brass += R.PRICE*R.SIZE
	set_meta("playtest",true)
	game.state = s
	root.add_child(game)
	game.set_process(false)
	map = game.north
	map.browsing = true
	map.frame(game,false)
	settle()
	key(KEY_T)
	settle()
	var v = map.sunline
	assert(v.inside and R.open(s) and not R.count(s))
	var start := elapsed
	await capture("start")
	key(KEY_F1)
	await capture("help")
	check_controls("Sunline   [T]")
	key(KEY_ESCAPE)
	var trips := [[0,1],[2,3],[0,3],[4,7],[4,7]]
	for level in 10: trips.append_array([[0,3],[7,4]])
	var total := 0
	for lap in trips.size():
		if lap==2:
			move_to(v.CHANGE.get_center())
			await capture("chassis")
			pull(v.CHANGE.get_center(),v.CHANGE.get_center())
			assert(R.capacity(s)==4)
		if not R.active(s):
			total += await load_row(v,trips[lap][0],trips[lap][1])
			wait_for_drive(decision)
			var load := R.load_for(s,R.manifest(s),R.capacity(s)==4,true)
			var predicted: float = s.Rain.forecast(s,load).z
			pull(v.hub(game,0),v.hub(game,1))
			assert(is_equal_approx(load,R.load_at(s)))
			var steady: float = s.equilibrium_speed(s.drive,s.stall_torque(),1.)*s.ratio(s.drive)*s.gearing(s.couplings[4])*s.Honey.ratio(s.Honey.gear(s))*60./TAU
			assert(is_equal_approx(predicted,steady),str([lap,predicted,steady]))
		assert(R.active(s) and s.fleet.rail.laps==lap)
		if lap==14:
			var dual = s.simulation_copy()
			assert(R.book(dual,0,1) and R.book(dual,1,0))
			assert(dual.fleet.rail.next==[0,1,1,0] and R.dispatch(dual))
			var load := R.load_for(dual,R.manifest(dual),true,true)
			for tick in 1800:
				if dual.fleet.rail.laps>lap: break
				dual.advance(.05)
			assert(dual.fleet.rail.laps==lap+1 and is_equal_approx(load,R.load_at(dual)))
		var due := total
		if R.count(s)>=24 and lap+1<trips.size():
			total += await load_row(v,trips[lap+1][0],trips[lap+1][1])
			wait_for_drive(decision)
			pull(v.hub(game,0),v.hub(game,1))
			assert(s.fleet.rail.armed and not R.book(s,0,1))
			if lap==7:
				await capture("armed")
				gauge.continuity(s)
				pull(v.UNDO.get_center(),v.UNDO.get_center())
				assert(not s.fleet.rail.armed and R.manifest(s).size()==4)
				pull(v.hub(game,0),v.hub(game,1))
		for tick in 240:
			if s.fleet.rail.laps!=lap: break
			var angle: float = v.guides[0].rotation.y
			var dist := R.distance(s)
			wait_for_drive(.5)
			var travel := R.distance(s)-dist+(R.LAP if s.fleet.rail.laps!=lap else 0.)
			assert(absf(angle_difference(v.guides[0].rotation.y-angle,travel/R.GUIDE_RADIUS))<.00001)
			for i in 8:
				if not R.available(s,i): continue
				if not R.fitted(s): await capture("bearing")
				pull(v.tag(game,i)-Vector2(57,0),v.guide(game,R.lane(i)))
				assert(not R.available(s,i))
		assert(s.fleet.rail.laps==lap+1 and R.reward(s)==due,str([lap,due,R.reward(s)]))
		gauge.check(self)
	assert(R.count(s)==96 and R.reward(s)==856 and rows==20 and singles==16)
	assert(R.fitted(s)==48 and v.markets.size()==6)
	gauge.clearance(v)
	await capture("done")
	pull(v.mosaic.VIEW.get_center(),v.mosaic.VIEW.get_center())
	settle()
	assert(s.Mosaic.ready(s))
	await capture("sunburst")
	print("PASS: Sunline rows | ",rows," rows | ",singles," singles | ",total," trade | ",elapsed-start," s")
	report_captures()
	for player in game.sounds: player.stop()
	game.queue_free()
	await process_frame
	await create_timer(.35).timeout
	await process_frame
	quit()
