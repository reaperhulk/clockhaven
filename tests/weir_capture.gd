extends "res://tests/industrial_route.gd"
## Pair all spillways and carry the drive across each prepaid handoff.
func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	# Reopen the weir from the Kingdom Clocks chapter checkpoint.
	var s = game.chapters.load_start(game.survey,9)
	s.fleet.erase("weir")
	s.brass += 64*s.Weir.COST
	set_meta("playtest",true)
	game.state = s
	root.add_child(game)
	game.set_process(false)
	map = game.north
	map.browsing = true
	map.frame(game,false)
	settle()
	key(KEY_8)
	settle()
	var view = map.weir
	assert(view.inside)
	var gauge = preload("res://tests/weir.gd").new()
	var started := elapsed
	var primed := 0
	var drift := 0.
	for n in W.SIZE:
		settle()
		assert(view.focus==n and W.count(s)==n)
		var lower := W.target(s,n,false)
		var upper := W.target(s,n,true)
		if W.active(s):
			assert(n>0 and n%2==0 and s.fleet.weir.mass==lower and not W.order(s))
			assert(W.progress(s)<.08)
			primed += 1
			if n==2: await capture("started")
		else:
			if not n: await capture("gate")
			pull(view.hub(game,1),view.hub(game,0))
			pull(view.tray(lower).get_center(),view.hub(game,0))
			pull(view.hub(game,2),view.hub(game,0))
		assert(W.active(s) and not W.prime(s,1))
		if n==9:
			while W.progress(s)<.46: wait_for_drive(.25)
			click(view.tray(upper).get_center(),true,false)
			move_to(view.stop(game))
		elif W.can_stage(s):
			pull(view.tray(upper).get_center(),view.stop(game))
			assert(s.fleet.weir.reserve==upper and W.lesson(s)[0].ends_with("staged"))
			if n==8: await capture("staged")
		for tick in 200:
			if s.fleet.weir.upper: break
			wait_for_drive(.5)
		assert(s.fleet.weir.lower)
		if n==9:
			click(view.stop(game),false,false)
			assert(s.fleet.weir.mass==upper)
		if s.fleet.weir.mass!=upper:
			pull(view.tray(upper).get_center(),view.hub(game,0))
		gauge.check(self,n)
		var side := 2-n%2
		var dst: Vector2 = view.hub(game,side)
		click(view.hub(game,0),true,false)
		move_to(dst)
		if n<2: await capture("join" if n else "send")
		click(dst,false,false)
		assert(W.outlet(s,n)==side)
		wait_for_drive(1.)
		if n==1:
			while W.flow(s,n)<1.: wait_for_drive(.25)
		if n%2 and n+1<W.SIZE:
			var mass := W.target(s,n+1,false)
			var card: Vector2 = view.tray(mass).get_center()
			var cost := 2*W.COST
			var cash: float = s.brass
			var progress := W.progress(s)
			var load := W.load_at(s)
			assert(W.can_prime(s) and not W.cancel(s))
			if n==1:
				await capture("joined")
				var poor = s.simulation_copy()
				poor.brass = cost-1
				assert(not W.prime(poor,mass))
				pull(card,dst+Vector2.UP*81)
				assert(not W.order(s) and cash==s.brass)
				pull(view.tray(mass%3+1).get_center(),dst)
				assert(W.order(s)!=mass and W.order(s)>0)
				pull(card,dst)
				assert(W.order(s)==mass and is_equal_approx(cash-s.brass,cost))
				pull(dst,dst)
				assert(is_equal_approx(cash,s.brass) and not W.order(s))
			click(card,true,false)
			move_to(dst)
			if n==1: await capture("preview")
			click(dst,false,false)
			assert(W.order(s)==mass and not W.prime(s,mass))
			assert(is_equal_approx(cash-s.brass,cost) and W.progress(s)==progress and W.load_at(s)==load)
			if n==1:
				await capture("paid")
				var copy = s.simulation_copy()
				if OS.get_environment("NORTH_SAVE_TEST")=="1":
					assert(s.save_game()==OK)
					copy = s.get_script().new()
					copy.restore(0.)
				assert(W.order(copy)==mass)
				var link: int = copy.couplings[4]
				copy.couplings[4] = 0
				var before := W.progress(copy)
				copy.advance_offline(300.)
				assert(W.progress(copy)==before and W.order(copy)==mass)
				copy.couplings[4] = link
				var live = copy.simulation_copy()
				copy.advance_offline(180.)
				for i in 720: live.advance(.25)
				assert(W.count(copy)==3 and not W.order(copy) and W.reward(copy)==36)
				assert(live.fleet.weir.finished==copy.fleet.weir.finished and is_equal_approx(copy.brass,live.brass))
		else: assert(not W.can_prime(s))
		for tick in 200:
			if W.count(s)>n: break
			var angle := W.progress(s)*W.turns(n)*TAU
			var start: float = s.Honey.travel(s)
			wait_for_drive(.5)
			if W.count(s)>n and W.active(s):
				var move: float = (s.Honey.travel(s)-start)*s.Rime.ratio(s)
				drift = maxf(drift,absf(move+angle-TAU*(W.turns(n)+W.progress(s)*W.turns(n+1))))
		assert(W.count(s)==n+1 and W.reward(s)==10*(n+1)+6*((n+1)/2))
		gauge.check(self,n)
	assert(primed==15 and drift<.00001 and not W.active(s))
	gauge.clearance(view)
	await capture("finished")
	visit(view.CLOCKS.get_center())
	assert(map.hours.inside)
	print("PASS: Primed gates | ",primed," handoffs | ",drift," rad error | ",W.reward(s)," trade | ",elapsed-started," s")
	report_captures()
	for player in game.sounds: player.stop()
	game.queue_free()
	await process_frame
	await create_timer(.35).timeout
	await process_frame
	quit()

const W = preload("res://weir.gd")
