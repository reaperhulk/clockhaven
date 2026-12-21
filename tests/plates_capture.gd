extends "res://tests/industrial_route.gd"
const E = preload("res://engraving.gd")

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,9)
	for item in ["road","weir"]: s.fleet.erase(item)
	s.fleet.peal.erase("cuts")
	assert(E.open(s) and not E.count(s))
	set_meta("chapter",[8,s,""])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	key(KEY_ESCAPE)
	settle()
	key(KEY_5)
	settle()
	var e = map.engraver
	await capture("bells")
	visit(e.LINK.get_center())
	settle()
	assert(e.inside)
	var gauge = preload("res://tests/engraving.gd").new()
	var reward := 0
	for n in E.SIZE:
		settle()
		var k := E.index(n)
		assert(e.focus==n/3)
		pull(e.tray(k).get_center(),e.bearing(game,k))
		wait_for_drive(.25)
		assert(E.job(s).tooth==k)
		if n==0: await capture("sockets")
		var funds: float = s.brass
		var bore := n%2
		for b in [1-bore,bore]:
			var samples: PackedVector2Array = e.path(k,b)
			assert(samples.size()==E.turns(k)*e.SAMPLES+1 and samples[0].distance_to(samples[-1])<.00002)
			var q: Vector2 = e.socket(game,k,b) if n%3!=1 else e.option(b).get_center()
			click(e.hub(game),true,false)
			move_to(q)
			if n==0: await capture("bold" if b else "fine")
			if n==11 and b==bore: await capture("complex")
			if b!=bore:
				click(Vector2(465,281),false,false)
				assert(not E.active(s) and s.brass==funds)
				continue
			var forecast := E.quote(s,b)
			click(q,false,false)
			assert(E.active(s) and E.job(s).bore==b)
			assert(forecast.is_equal_approx(s.Rain.forecast(s,0.)))
		for step in 400:
			if not E.active(s): break
			wait_for_drive(.5)
			gauge.check(self)
			if E.capacity(s):
				click(e.hub(game),true,false)
				var p: Vector2
				for j in E.capacity(s):
					p = e.trim_point(game,j)
					move_to(p)
				click(p,false,false)
		var line: MultiMesh = e.lines[n]
		var curve: PackedVector2Array = e.path(k,bore)
		assert(curve.size()==line.instance_count+1)
		for j in line.instance_count:
			var mid := line.get_instance_transform(j).origin
			assert(Vector2(mid.x,mid.z).distance_to((curve[j]+curve[j+1])*.5)<.00002)
		reward += 4+3*bore
		assert(E.count(s)==n+1 and E.reward(s)==reward)
		if n%3==2:
			settle()
			var choice: Vector2 = e.plate(n/3).get_center()
			pull(choice,choice)
			assert(e.exhibit==n/3)
			await capture("plate%d"%(n/3+1))
			for i in 3:
				var pin: Vector2 = e.stroke(i).get_center()
				click(pin,true,false)
				assert(e.held==40+i)
				if n==11 and i==2: await capture("single")
				click(pin,false,false)
				assert(e.exhibit==n/3 and e.held==-1)
			pull(choice,choice)
			assert(e.exhibit==-1)
	await capture("complete")
	var old: Array = E.cuts(s).duplicate()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		var restored = s.get_script().new()
		restored.restore(0.)
		assert(E.cuts(restored)==old and E.reward(restored)==reward)
	for i in 5:
		pull(e.plate(i).get_center(),e.plate(i).get_center())
		assert(e.exhibit==i and E.cuts(s)==old)
	visit(e.ROAD.get_center())
	assert(map.road.inside)
	print("PASS: Engraver collection | ",E.count(s)," cuts | ",reward," trade | ",elapsed,"s")
	report_captures()
	for player in game.sounds: player.stop()
	game.queue_free()
	await process_frame
	await create_timer(.35).timeout
	await process_frame
	quit()
