extends "res://tests/industrial_route.gd"
const E = preload("res://eastworks.gd")

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,10)
	set_meta("playtest",true)
	game.state = s
	root.add_child(game)
	game.set_process(false)
	map = game.north
	map.browsing = true
	map.frame(game,false)
	settle()
	key(KEY_G)
	settle()
	var v = map.sunline
	var e = v.east
	var gauge = preload("res://tests/eastworks.gd").new()
	assert(v.close==-3 and not E.count(s))
	var start := elapsed
	var gears := 0
	var builds := 0
	var links := 0
	var tandem := "--serial" not in OS.get_cmdline_user_args()
	await capture("first")
	key(KEY_F1)
	await capture("help")
	check_controls("Eastworks   [G]")
	key(KEY_ESCAPE)
	var cash: float = s.brass
	# One motion sample across five pitches, then a full refund.
	click(e.at(game,14),true,false)
	move_to(e.at(game,19))
	click(e.at(game,19),false,false)
	assert(E.path(s)==[14,15,16,17,18,19])
	wait_for_drive(.1)
	cash = s.brass
	for i in 5: pull(e.UNDO.get_center(),e.UNDO.get_center())
	assert(E.path(s)==[14] and is_equal_approx(s.brass-cash,E.COST*5))
	wait_for_drive(.1)
	for n in E.SIZE:
		assert(E.count(s)==n)
		var goals := E.targets(n)
		if n%2:
			goals.reverse()
			goals.append(goals.pop_front())
		goals.insert(2,E.cache(n))
		if n==8: await capture("choice")
		for goal in goals:
			if goal in E.path(s): continue
			var route := E.branch(s,goal)
			assert(route.size()>=2,str([n,goal,E.path(s)]))
			var a: Vector2 = e.at(game,goal)
			var b: Vector2 = e.at(game,route[0])
			if goal==E.EXIT:
				if not n:
					var before := E.path(s).duplicate()
					pull(a,b)
					assert(before==E.path(s))
				for tick in 240:
					if s.fleet.east.queue.size()<2: break
					wait_for_drive(.5)
			wait_for_drive(decision)
			cash = s.brass
			var before := E.path(s).duplicate()
			var load := E.quote(s,route)
			if not n and goal==goals[0]:
				var poor = s.simulation_copy()
				poor.brass = E.COST*(route.size()-1)-1
				assert(not E.build(poor,route) and E.path(poor)==before)
				pull(a,Vector2(35,265))
				assert(before==E.path(s) and cash==s.brass)
			click(a,true,false)
			assert(v.held==26 and e.proposal==route,str([n,goal,v.held,e.proposal]))
			if not n and goal==goals[0]: await capture("plan")
			move_to(b)
			if n==0 and goal==goals[0]: await capture("join")
			if goal==E.cache(n) and not has_meta("weight"):
				set_meta("weight",true)
				await capture("weight")
			if n==0 and goal==E.EXIT: await capture("bridge")
			if n==9 and goal==goals[1]: await capture("turn")
			assert(cash==s.brass and E.path(s)==before)
			click(b,false,false)
			var added := route.size()-1
			assert(E.path(s)==before+route.slice(1) and is_equal_approx(cash-s.brass,E.COST*added))
			assert(not E.build(s,route))
			if E.active(s): assert(is_equal_approx(E.load_at(s),load))
			gears += added
			builds += 1
			wait_for_drive(.1)
			if goal==goals[1] and n<8: assert(E.second(s)<0 and not E.toggle(s))
			if goal==goals[1] and n>=8 and tandem:
				assert(E.second(s)==goal)
				if n==8:
					await capture("unlock")
					var simultaneous = s.simulation_copy()
					simultaneous.fleet.east.start = s.Honey.travel(s)
					assert(E.toggle(simultaneous))
					simultaneous.advance_offline(90.)
					assert(not E.active(simultaneous) and E.reward(simultaneous)==E.reward(s)+18)
					assert(E.banked(simultaneous)==E.banked(s))
				var extra := E.extra_load(s)
				var base := E.load_at(s)
				var first := E.progress(s)
				var start_second := e.at(game,goal) as Vector2
				pull(start_second,start_second)
				links += 1
				assert(E.paired(s) and is_equal_approx(E.load_at(s),base+extra))
				wait_for_drive(3.)
				assert(E.second_height(s)>0. and absf(E.progress(s)-first-E.second_height(s))<1e-7)
				if n==8:
					await capture("paired")
					gauge.continuity(s)
					var idle = s.simulation_copy()
					idle.couplings[4] = 0
					idle.advance_offline(180.)
					assert(E.second_height(s)==E.second_height(idle))
					pull(start_second,start_second)
					assert(not E.paired(s) and is_equal_approx(E.load_at(s),base))
					var height := E.second_height(s)
					wait_for_drive(2.)
					assert(height==E.second_height(s))
					await capture("pause")
					assert(is_equal_approx(e.bays[n].towers[goal].scale.y,height))
					gauge.continuity(s)
					pull(start_second,start_second)
					assert(E.paired(s) and E.second_height(s)==height)
				if n in [16,24,32]: await capture("pair%d"%n)
			if n==0 and goal==goals[0]:
				assert(not E.undo(s))
				await capture("built")
		assert(E.can_balance(s) and not E.paired(s) and not s.fleet.east.has("credit"))
		assert(E.banked(s)==7*n and not E.surplus(s))
		if not n: gauge.continuity(s)
		wait_for_drive(decision)
		pull(e.at(game,E.cache(n)),e.at(game,E.EXIT))
		assert(E.balanced(s))
		if not n: await capture("balanced")
		for tick in 360:
			if E.count(s)>n: break
			if E.recoverable(s) and E.progress(s)>=.5:
				assert(E.recoverable(s)==7)
				if not n: await capture("catch")
				pull(e.lift_center(game,n,E.EXIT),e.at(game,E.cache(n)))
				assert(E.caught(s,n))
			wait_for_drive(.5)
		settle()
		assert(E.count(s)==n+1 and E.reward(s)==34*(n+1))
		assert(E.banked(s)==7*(n+1))
		gauge.check(v)
	key(KEY_V)
	settle()
	await capture("city")
	key(KEY_V)
	settle()
	await capture("done")
	visit(v.falls.ENTRY.get_center())
	assert(v.close==-5)
	await capture("falls")
	assert(links==(32 if tandem else 0))
	print("Twin hoists ",links)
	print("PASS: Traced streets | ",builds," branches | ",gears," gears | ",E.reward(s)," trade | ",elapsed-start," s")
	report_captures()
	for player in game.sounds: player.stop()
	game.queue_free()
	await process_frame
	await create_timer(.35).timeout
	await process_frame
	quit()
