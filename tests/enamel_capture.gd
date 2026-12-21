extends "res://tests/industrial_route.gd"
const P = preload("res://mosaic.gd")
const R = P.R

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.sunburst_start(game.survey,10)
	s.brass += P.PRICE*P.SIZE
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
	key(KEY_V)
	settle()
	var v = map.sunline
	var m = v.mosaic
	var gauge = preload("res://tests/mosaic.gd").new()
	assert(v.inside and P.ready(s) and not P.matched(s))
	var w: Dictionary = s.fleet.mosaic
	var start := elapsed
	var initial := R.reward(s)
	assert(P.earned(s)==0)
	var expected := 0
	var choices := 0
	var design: Vector2 = m.DESIGN.get_center()
	var refund: Vector2 = m.HELP.get_center()
	await capture("start")
	key(KEY_F1)
	await capture("help")
	check_controls("Sunburst   [T]")
	key(KEY_ESCAPE)
	gauge.registration(v)
	for n in P.SIZE:
		assert(P.index(s)==n and not w.queued)
		var basic := 0
		for k in 64:
			if P.stamp(k)==P.PANELS[n]:
				basic = k
				break
		assert(basic and not P.exchange(s,6))
		for i in 6:
			if basic&(1<<i):
				wait_for_drive(decision)
				pull(v.tag(game,i),v.tag(game,i))
		assert(w.draft==basic and P.matched(s))
		assert(P.lesson(s).size()==2)
		if not n: await capture("send")
		if n<28: assert(not P.exchange(s,7))
		else:
			var before: float = s.brass
			var load := R.load_at(s)
			var travel := R.distance(s)
			var plans := [basic]
			if n==28:
				await capture("light")
				pull(design,v.tag(game,3))
				assert(w.draft==basic)
			for i in [6,7,6,7]:
				var dst: Vector2 = v.tag(game,i)
				click(m.SWITCH.get_center() if i==7 else design,true,false)
				move_to(dst)
				if n==28 and i==6 and plans.size()==1: await capture("compare")
				if n==28 and plans.size()==2: await capture("both")
				click(dst,false,false)
				assert(P.matched(s) and P.stamp(w.draft)==P.PANELS[n])
				if plans.size()<4:
					assert(w.draft not in plans)
					plans.append(w.draft)
				else: assert(w.draft==basic)
			assert(P.bonus(plans[2])==30 and P.bonus(plans[1])==24 and P.bonus(plans[0])==18)
			assert(before==s.brass and load==R.load_at(s) and travel==R.distance(s))
			choices += plans.size()
			for i in [6,7]:
				wait_for_drive(decision)
				pull(design,v.tag(game,i))
			assert(w.draft==plans[2])
		var order: int = w.draft
		var quote: float = s.North.trade_gain(s,P.bonus(order))
		var check = s.simulation_copy()
		check.fleet.rail.reward += P.bonus(order)
		assert(is_equal_approx(check.yield_per_turn()-s.yield_per_turn(),quote))
		expected += P.bonus(order)
		wait_for_drive(decision)
		var cash: float = s.brass
		pull(v.hub(game,0),v.hub(game,1))
		assert(R.active(s) and is_equal_approx(cash-s.brass,P.PRICE))
		if n in [1,28]:
			assert(w.queued==order and not P.refund(s,n+1))
			var load := R.load_at(s)
			var travel := R.distance(s)
			var aboard: int = w.aboard
			if n==1: await capture("queued")
			if n==28:
				var copy = s.simulation_copy()
				if OS.get_environment("NORTH_SAVE_TEST")=="1":
					assert(s.save_game()==OK)
					copy.restore(0.)
				assert(copy.fleet.mosaic.queued==order)
				copy.couplings[4] = 0
				copy.advance_offline(180.)
				assert(is_equal_approx(R.distance(copy),travel) and P.refund(copy,n))
				assert(copy.fleet.mosaic.draft==order and not P.refund(copy,n))
			pull(refund,refund)
			assert(is_equal_approx(cash,s.brass) and not w.queued and w.draft==order)
			assert(w.aboard==aboard and R.load_at(s)==load and R.distance(s)==travel)
			if n==28: await capture("restored")
			pull(v.hub(game,0),v.hub(game,1))
			assert(w.queued==order and is_equal_approx(cash-s.brass,P.PRICE))
		for tick in 300:
			if not w.queued: break
			if n==1 and P.releasable(s): await capture("teach")
			gauge.unload(self)
		assert(not w.queued and w.aboard==order and not P.refund(s,n))
		if n==28: await capture("travel")
	for tick in 300:
		if not R.active(s): break
		gauge.unload(self)
	assert(P.count(s)==P.SIZE and choices==80 and expected==1104)
	var crowns: int = w.get("crowns",[]).size()
	assert(R.reward(s)-initial==expected+6*crowns)
	for i in 8:
		if P.releasable(s)&(1<<i): pull(v.guide(game,R.lane(i)),v.tag(game,i))
	assert(R.reward(s)-initial==expected+6*P.SIZE and P.earned(s)==R.reward(s)-initial)
	key(KEY_V)
	settle()
	await capture("halo")
	key(KEY_V)
	settle()
	await capture("complete")
	visit(v.east.ENTRY.get_center())
	assert(v.close==-3)
	await capture("east")
	print("PASS: Enamel | ",choices," plans | ",crowns," direct crowns | ",R.reward(s)-initial," trade | ",elapsed-start," s")
	report_captures()
	for player in game.sounds: player.stop()
	game.queue_free()
	await process_frame
	await create_timer(.35).timeout
	await process_frame
	quit()
