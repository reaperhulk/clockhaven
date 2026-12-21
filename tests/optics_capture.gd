extends "res://tests/industrial_route.gd"
## A matched start for comparing polishing choices without replaying Highlift.
func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,8)
	assert(s.Optics.open(s) and not s.Optics.count(s))
	set_meta("chapter",[8,s,""])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	key(KEY_ESCAPE)
	settle()
	if "--exchange" in OS.get_cmdline_user_args(): await exchange()
	else: await chapter(preload("res://tests/optics.gd"))
	if "--links" in OS.get_cmdline_user_args(): await links()
	report_captures()
	for player in game.sounds: player.stop()
	game.queue_free()
	await process_frame
	await create_timer(.35).timeout
	await process_frame
	quit()

const O = preload("res://optics.gd")

func exchange():
	var s = game.state
	key(KEY_S)
	settle()
	var v = map.gallery
	var o: Dictionary = s.fleet.optics
	var rack: Vector2 = v.RACK.get_center()
	var a: Vector2 = v.point(game,0)
	var b: Vector2 = v.point(game,1)
	# Teach 2 → 1 → 3. Then occupy 1 while the second copy is grinding.
	pull(rack,b)
	pull(b,a)
	for tick in 180:
		if o.jobs.has(0): break
		wait_for_drive(.25)
	pull(a,v.point(game,2))
	for tick in 360:
		if o.done: break
		wait_for_drive(.25)
	assert(o.paths[1]==[1,0,2])
	pull(rack,b)
	pull(rack,a)
	var blocked := false
	for tick in 400:
		if O.exchangeable(o,0,1): break
		assert(not O.exchange(s,0,1))
		if not blocked and o.jobs[1].ready:
			blocked = true
			await capture("blocked")
		wait_for_drive(.1)
	assert(blocked and O.exchangeable(o,0,1) and not O.active(s))
	var expected: Vector3 = s.Rain.forecast(s,O.torque(s,0,1)+O.torque(s,1,1))
	assert(game.survey.goal(s,27,-1)[0].contains("swap"))
	await capture("ready")
	var funds: float = s.brass
	var old: Dictionary = o.jobs.duplicate(true)
	pull(a,Vector2(540,540))
	assert(o.jobs==old and not o.has("carriage"))
	click(a,true,false)
	move_to(b)
	await capture("preview")
	click(b,false,false)
	assert(o.has("carriage") and not o.carriage.auto and s.brass==funds)
	assert(not O.exchange(s,0,1) and not O.transfer(s,1,3))
	var first := O.phase(s,0)
	var second := O.phase(s,1)
	var entered := elapsed
	var sampled := 0
	var distance := INF
	for tick in 800:
		if not o.has("carriage"): break
		var f := O.exchange_fraction(s)
		assert(is_equal_approx(first,O.phase(s,0)) and is_equal_approx(second,O.phase(s,1)))
		var p: Vector3 = v.stations[0].blank.global_position
		distance = minf(distance,p.distance_to(v.stations[1].blank.global_position))
		if sampled<3 and f>=[.29,.49,.73][sampled]:
			await capture(["pickup","passing","landing"][sampled])
			sampled += 1
			if sampled==2:
				var copy = s.simulation_copy()
				if OS.get_environment("NORTH_SAVE_TEST")=="1":
					assert(s.save_game()==OK)
					copy = s.get_script().new()
					copy.restore(0.)
				assert(is_equal_approx(f,O.exchange_fraction(copy)))
				var link: int = copy.couplings[4]
				copy.couplings[4] = 0
				copy.advance_offline(300.)
				assert(is_equal_approx(f,O.exchange_fraction(copy)))
				copy.couplings[4] = link
				copy.advance_offline(300.)
				assert(copy.Optics.count(copy)==2 and copy.fleet.optics.jobs[1].ready)
		wait_for_drive(.025)
	assert(sampled==3 and distance>1.8 and not o.has("carriage"))
	print("Exchange | ",elapsed-entered," seconds | min separation ",distance)
	assert(o.jobs[0].id==old[1].id and o.jobs[1].id==old[0].id and o.jobs[0].route==[1,0,2])
	assert(o.jobs[1].path==[0,1] and o.jobs[0].path==[1,0])
	assert(expected.is_equal_approx(s.Rain.forecast(s,0.)))
	await capture("swapped")
	pull(b,v.point(game,3))
	for tick in 400:
		if o.done==3: break
		wait_for_drive(.25)
	assert(o.done==3 and o.paths[0]==[0,1,3] and o.paths[1]==[1,0,2])
	assert(O.lesson(s)[0].contains("1 and 2"))
	await capture("learned-pair")
	pull(rack,a)
	click(rack,true,false)
	move_to(b)
	await capture("matched")
	click(b,false,false)
	var off = s.simulation_copy()
	assert(O.toggle(off))
	off.advance_offline(300.)
	assert(O.exchangeable(off.fleet.optics,0,1) and not O.active(off))
	assert(O.toggle(off))
	assert(off.fleet.optics.carriage.auto)
	var routed: int = o.routed
	var idle = s.simulation_copy()
	idle.advance_offline(300.)
	var seen := false
	for tick in 400:
		if o.done==5: break
		wait_for_drive(.25)
		if not seen and o.has("carriage") and O.exchange_fraction(s)>=.4:
			assert(o.carriage.auto)
			seen = true
			await capture("automatic")
	assert(seen and o.done==5 and o.routed==routed+4)
	assert(idle.fleet.optics.paths==o.paths and idle.fleet.optics.routed==o.routed)
	await capture("paired")
	# Sweep the actual rigs, including the longest throw over four tools.
	var closest := INF
	for i in 6:
		for j in 6:
			if i==j: continue
			for frame in 201:
				var t := frame/200.
				v.carry(s,i,j,0,t)
				v.carry(s,j,i,1,t)
				var p: Vector3 = v.stations[i].blank.global_position
				var q: Vector3 = v.stations[j].blank.global_position
				closest = minf(closest,p.distance_to(q))
				if frame in [0,200]:
					var at: Vector3 = v.stations[i if frame==0 else j].home
					assert(p.distance_to(v.root.to_global(at+Vector3.UP*.712))<.001)
				if frame>=70 and frame<=130:
					assert(v.root.to_local(p).y>v.stations[i].home.y+2.8)
	assert(closest>1.8)
	print("Exchange | 30 throws × 201 poses | min separation ",closest)
	print("PASS: Luminarium exchange | ",o.done," lenses | ",o.routed-routed," automatic transfers")

const Sync = preload("res://synchronizer.gd")

func links():
	var s = game.state
	var v = map.span
	var suite = preload("res://tests/synchronizer.gd").new()
	key(KEY_S)
	settle()
	await capture("lit")
	visit(v.LINK.get_center())
	settle()
	assert(v.inside)
	var entered := elapsed
	for link in 25:
		settle()
		var n := link*2
		var k: int = suite.choose(s,true)
		var output := Sync.matching(s,k)
		var a: Vector2 = v.point(game,n,0)
		var b: Vector2 = v.point(game,n,1)
		var q: Vector2 = v.output_box(game,n).get_center()
		assert(Rect2(90,211,1100,340).has_point(q))
		if not link: await capture("link")
		click(a,true,false)
		move_to(v.port(game,n,k))
		wait_for_drive(.2)
		if not link: await capture("cost")
		click(v.port(game,n,k),false,false)
		wait_for_drive(.25)
		assert(Sync.active(s) and not Sync.queued(s))
		var quote := Sync.output_quote(s)
		if not link:
			assert(game.survey.goal(s,28,-1)[0].contains("middle"))
			var poor = s.simulation_copy()
			poor.brass = 0
			assert(not Sync.book(poor))
			pull(b,b+Vector2.DOWN*110)
			assert(not Sync.queued(s))
			await capture("queue")
		click(b,true,false)
		assert(v.held==3)
		move_to(q)
		if not link: await capture("aim")
		if link==1:
			for tick in 600:
				if not Sync.active(s): break
				wait_for_drive(.25)
			assert(not Sync.active(s))
		var funds: float = s.brass
		var phase := Sync.fraction(s)
		click(q,false,false)
		assert(is_equal_approx(funds-s.brass,Sync.PRICE[output]))
		assert(not Sync.book(s))
		if link!=1:
			assert(Sync.queued(s) and Sync.fraction(s)==phase and s.fleet.sync.kits.size()==n+1)
		if not link:
			for tick in 60:
				if Sync.can_assist(s): break
				wait_for_drive(.25)
			assert(Sync.can_assist(s))
			phase = Sync.fraction(s)
			await capture("paid")
			var other = s.simulation_copy()
			if OS.get_environment("NORTH_SAVE_TEST")=="1":
				assert(s.save_game()==OK)
				other = s.get_script().new()
				other.restore(0.)
			assert(Sync.queued(other))
			other.couplings[4] = 0
			other.advance_offline(300.)
			assert(Sync.queued(other) and is_equal_approx(phase,Sync.fraction(other)))
			other.couplings[4] = s.couplings[4]
			other.advance_offline(300.)
			assert(Sync.count(other)==2 and other.fleet.sync.kits==[k,output])
		var seen := false
		for tick in 600:
			if Sync.count(s)==n+2: break
			wait_for_drive(.25)
			if not seen and Sync.count(s)==n+1:
				seen = true
				assert(Sync.active(s) and not Sync.queued(s))
				assert(s.fleet.sync.kits[n+1]==output and quote.is_equal_approx(s.Rain.forecast(s,0.)))
				suite.check(self)
				if not link: await capture("automatic-link")
			if Sync.can_assist(s):
				pull(v.point(game,Sync.count(s),0),v.pin(game,Sync.count(s)))
		assert(seen and Sync.count(s)==n+2)
		if not link:
			settle()
			await capture("reward")
	assert(s.Peal.open(s) and s.fleet.sync.assists==49)
	await capture("belfry-open")
	print("PASS: Linked outputs | 25 links | ",elapsed-entered," seconds | ",s.fleet.sync.assists," assists")
