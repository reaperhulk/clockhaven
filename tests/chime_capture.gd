extends "res://tests/industrial_route.gd"
const C = preload("res://chorus.gd")
const H = preload("res://hours.gd")

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,9)
	s.brass += H.SIZE*H.COST+C.SIZE*C.PRICE
	for n in H.SIZE:
		var k: int = preload("res://tests/hours.gd").new().best(n)
		H.fit(s,n,k)
		assert(H.engage(s,H.gold(n)))
		s.advance_offline(100.)
	assert(C.open(s) and not C.ready(s))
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
	key(KEY_F1)
	await capture("gates-help")
	check_controls("Crown Weir   [8]")
	key(KEY_ESCAPE)
	key(KEY_0)
	settle()
	key(KEY_F1)
	await capture("clock-help")
	check_controls("Kingdom Clocks   [0]")
	key(KEY_ESCAPE)
	key(KEY_V)
	settle()
	var v = map.hours
	var a = v.chorus
	var gauge = preload("res://tests/chorus.gd").new()
	var start := elapsed
	var marks := 0
	assert(v.inside and C.ready(s))
	await capture("start")
	key(KEY_F1)
	await capture("help")
	check_controls("Grand Chime   [0]")
	key(KEY_ESCAPE)
	for n in C.SIZE:
		assert(C.count(s)==n and not C.active(s) and not C.echoes(s))
		for i in 3:
			var other: int = s.fleet.hours.pairs.find(C.part(n,i))
			if other==i: continue
			wait_for_drive(decision)
			click(a.home(i),true,false)
			move_to(a.home(other))
			if not n and not i: await capture("swap")
			click(a.home(other),false,false)
			assert(H.fitted(s,i)==C.part(n,i))
		for i in 3:
			var bell: int = s.fleet.chorus.bells[i]
			if bell==C.accent(n,i): continue
			assert(not n)
			if v.focus!=i: visit(a.home(i))
			click(v.hub(game,bell),true,false)
			move_to(v.hub(game,C.accent(n,i)))
			if not i: await capture("gold")
			click(v.hub(game,C.accent(n,i)),false,false)
		assert(C.matched(s))
		settle()
		if not n:
			await capture("ready")
			var plain = s.simulation_copy()
			for j in 12:
				if j!=C.accent(0,0) and C.forecast(plain,0,j)==C.target(plain,0):
					assert(C.hang(plain,0,j))
					break
			assert(not C.gold(plain,0) and C.play(plain))
			plain.advance(8.)
			assert(not C.can_mark(plain,0) and not C.mark(plain,0,C.accent(1,0)))
		var bells: Array = s.fleet.chorus.bells.duplicate()
		var expected := []
		for i in 3: expected.append(C.target(s,i))
		wait_for_drive(decision)
		pull(v.hub(game),v.hub(game,bells[v.focus]))
		assert(C.active(s) and not C.mark(s,0,C.accent(n+1,0)))
		s.muted = n!=0
		wait_for_drive(.05)
		gauge.motion(self,.1)
		if n+1<C.SIZE:
			for i in 3:
				if v.focus!=i:
					if n: visit(a.home(i))
					else:
						pull(a.home(i),a.home(i))
						settle()
				assert(v.focus==i)
				for t in 300:
					if C.can_mark(s,i): break
					wait_for_drive(.1)
				assert(C.can_mark(s,i))
				var src: Vector2 = v.hub(game,bells[i])
				var dst: Vector2 = v.hub(game,C.accent(n+1,i))
				if not n and not i:
					await capture("strike")
					pull(src,v.hub(game,(C.accent(n+1,i)+1)%12))
					assert(not C.echoes(s))
					pull(src,dst)
					assert(C.echoes(s)==1)
					pull(dst,dst)
					assert(not C.echoes(s))
				if n: wait_for_drive(decision)
				var angle := C.tick(s,i)
				var load := C.load_at(s)
				click(src,true,false)
				move_to(dst)
				if not n and not i: await capture("aim")
				click(dst,false,false)
				assert(C.echoes(s)&(1<<i) and not C.can_mark(s,i))
				assert(C.tick(s,i)==angle and C.load_at(s)==load and s.fleet.chorus.bells==bells)
				marks += 1
				if not n: wait_for_drive(.1)
			if not n:
				await capture("marked")
				var copy = s.simulation_copy()
				if OS.get_environment("NORTH_SAVE_TEST")=="1":
					assert(s.save_game()==OK)
					copy.restore(0.)
				assert(C.echoes(copy)==7)
				var link: int = copy.couplings[4]
				copy.couplings[4] = 0
				var before := C.progress(copy)
				copy.advance_offline(180.)
				assert(C.progress(copy)==before and C.echoes(copy)==7)
				copy.couplings[4] = link
				copy.advance_offline(180.)
				assert(C.reward(copy)==30 and copy.fleet.chorus.log[0][1]==bells)
				for i in 3: assert(copy.fleet.chorus.bells[i]==C.accent(1,i))
		for t in 900:
			if not C.active(s): break
			wait_for_drive(.1 if not n else .5)
		assert(C.count(s)==n+1 and C.reward(s)==30*(n+1))
		assert(s.fleet.chorus.log[n][1]==bells)
		if not n:
			assert(a.hits==expected,str([a.hits,expected]))
			await capture("handoff")
	await capture("finish")
	visit(a.RAIL.get_center())
	assert(map.sunline.inside and marks==69)
	await capture("sunline")
	print("PASS: Chime echoes | ",marks," marked | ",C.reward(s)," trade | ",elapsed-start," s")
	report_captures()
	for player in game.sounds: player.stop()
	game.queue_free()
	await process_frame
	await create_timer(.35).timeout
	await process_frame
	quit()
