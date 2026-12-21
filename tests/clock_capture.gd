extends "res://tests/industrial_route.gd"
const H = preload("res://hours.gd")

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,9)
	s.brass += H.SIZE*H.COST
	set_meta("playtest",true)
	game.state = s
	root.add_child(game)
	game.set_process(false)
	map = game.north
	map.browsing = true
	map.frame(game,false)
	settle()
	key(KEY_0)
	settle()
	var v = map.hours
	var gauge = preload("res://tests/hours.gd").new()
	assert(v.inside and not H.count(s))
	var start := elapsed
	var parked := 0
	var early := 0
	var eased := 0
	for n in H.SIZE:
		settle()
		assert(v.focus==n%3 and H.count(s)==n and H.towns(s)==mini(n,3))
		var hub: Vector2 = v.hub(game)
		var rim: Vector2 = v.hub(game,H.target(n))
		var k: int = gauge.best(n)
		if not n:
			await capture("start")
			for pair in [(k+1)%3,k]:
				click(v.tray(pair).get_center(),true,false)
				move_to(hub)
				await capture("gold" if pair==k else "miss")
				click(hub,false,false)
			click(hub,true,false)
			move_to(v.hub(game,H.gold(n)))
			await capture("send")
			click(v.hub(game,H.gold(n)),false,false)
		assert(H.active(s) and H.fitted(s,n%3)==k)
		wait_for_drive(.2)
		gauge.motion(self,n%3,k)
		if H.return_slot(s)>=0:
			pull(hub,v.tray(H.return_slot(s)).get_center())
			assert(H.released(s))
			parked += 1
		if n+1==H.SIZE: break
		var other: int = gauge.best(n+1)
		var card: Vector2 = v.tray(other).get_center()
		var cash: float = s.brass
		if n<3:
			assert(not H.direct(s) and not H.send(s,H.target(n),other))
			pull(card,hub)
			assert(H.aligned(s))
			for step in 180:
				if H.progress(s)>=.5: break
				wait_for_drive(.5)
			assert(H.progress(s)>=.5)
			cash = s.brass
			pull(rim,hub)
		else:
			assert(H.direct(s) and H.progress(s)<.5)
			if n==3:
				await capture("unlock")
				var poor = s.simulation_copy()
				poor.brass = H.COST-1
				assert(not H.send(poor,H.target(n),other))
				var repeat = s.simulation_copy()
				repeat.fleet.hours.log[1][1] = false
				assert(H.towns(repeat)==2 and not H.direct(repeat))
				pull(card,v.hub(game,(H.target(n)+1)%12))
				assert(not H.linked(s))
			var previous := H.fitted(s,(n+1)%3)
			pull(v.tray((other+1)%3).get_center(),rim)
			assert(not H.linked(s) and previous==H.fitted(s,(n+1)%3) and cash==s.brass)
			click(card,true,false)
			move_to(rim)
			if n==3: await capture("preview")
			click(rim,false,false)
			assert(H.linked(s) and H.progress(s)<.5)
			early += 1
			if n==3:
				await capture("linked")
				pull(hub,rim)
				assert(not H.linked(s) and cash==s.brass)
				pull(card,rim)
				var paused = s.simulation_copy()
				if OS.get_environment("NORTH_SAVE_TEST")=="1":
					assert(s.save_game()==OK)
					paused.restore(0.)
				assert(H.linked(paused) and paused.fleet.hours.early)
				var before := H.progress(paused)
				paused.couplings[4] = 0
				paused.advance_offline(180.)
				assert(H.progress(paused)==before and H.linked(paused))
				var offline = s.simulation_copy()
				offline.advance_offline(180.)
				assert(H.count(offline)==5 and H.reward(offline)==70 and not H.linked(offline))
		assert(H.linked(s) and is_equal_approx(cash-s.brass,H.COST))
		if n>=3 and not H.released(s):
			assert(H.return_slot(s)<0)
			for step in 180:
				if H.progress(s)>=.5: break
				wait_for_drive(.5)
			assert(H.progress(s)>=.5)
			assert(H.return_slot(s)==other)
			var load := H.load_at(s)
			if n==3:
				await capture("park")
				var cancelled = s.simulation_copy()
				assert(H.unlink(cancelled) and not cancelled.fleet.hours.has("early"))
			pull(hub,card)
			assert(H.linked(s) and H.released(s) and is_equal_approx(H.load_at(s),.6*load))
			eased += 1
		for step in 180:
			if H.count(s)>n: break
			wait_for_drive(.5)
		assert(H.count(s)==n+1)
		if n==3:
			await capture("flight")
			settle()
			await capture("reverse")
	for step in 180:
		if H.count(s)==H.SIZE: break
		wait_for_drive(.5)
	assert(early==32 and eased==28 and parked==6 and H.reward(s)==504,str([early,eased,parked,H.reward(s)]))
	await capture("complete")
	visit(v.CHIME.get_center())
	assert(s.Chorus.ready(s))
	await capture("dawn")
	print("PASS: Clock relays | ",early," early | ",parked," reused | ",eased," eased | ",H.reward(s)," trade | ",elapsed-start," s")
	report_captures()
	for player in game.sounds: player.stop()
	game.queue_free()
	await process_frame
	await create_timer(.35).timeout
	await process_frame
	quit()
