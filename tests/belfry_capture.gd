extends "res://tests/industrial_route.gd"
## Start at the last gallery link using the installed shafts in the Hours fixture.
const P = preload("res://peal.gd")
func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,9)
	for key_name in ["peal","road","weir"]: s.fleet.erase(key_name)
	assert(P.open(s) and not P.count(s))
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
	var b = map.choir
	assert(b.inside)
	var reward := 0
	var suite = preload("res://tests/peal.gd").new()
	for n in P.SIZE:
		settle()
		assert(b.focus==n%5 and P.count(s)==n)
		if n<P.ROWS:
			pull(b.handle(game),b.card(1-P.input(s,n)).get_center())
			settle()
		assert(not P.arrange(s,3) and not P.arrange(s,4096))
		if not n:
			s.muted = false
			await capture("first")
			click(b.cell(0),true,false)
			move_to(b.cell(6))
			assert(b.players[0].playing and b.players[10].playing)
			assert(b.draft==65 and not P.active(s))
			await capture("gold")
			var high := P.quote(s,b.draft)
			click(Vector2(704,540),false,false)
			assert(not P.active(s) and not P.voice(s,0))
			click(b.cell(1),true,false)
			move_to(b.cell(7))
			assert(b.players[5].playing and is_equal_approx(b.players[0].pitch_scale,b.players[5].pitch_scale))
			assert(is_equal_approx(b.players[0].volume_db-b.players[5].volume_db,6.))
			assert(b.draft==130 and high.x>P.quote(s,b.draft).x)
			await capture("light")
			click(Vector2(704,540),false,false)
			pull(b.cell(0),b.cell(0))
			assert(P.voice(s,0)==1)
			pull(b.hole(game,0),b.hole(game,0))
			assert(P.voice(s,0)==0)
		var mask := P.pairs(n)&(0x555 if n%2 else 0xaaa)
		var first := 0
		while not mask&(1<<first): first += 1
		var last := 11
		while not mask&(1<<last): last -= 1
		click(b.cell(first),true,false)
		wait_for_drive(.35)
		move_to(b.cell(last))
		assert(b.held==b.SWEEP and b.draft==mask and not P.active(s))
		if n==34:
			move_to(b.cell(last-1))
			mask = (mask^(1<<last)) | (1<<(last-1))
			assert(b.draft==mask)
			last -= 1
			await capture("mixed")
		var predicted := P.quote(s,mask)
		click(b.cell(last),false,false)
		assert(P.active(s) and P.voice(s,b.focus)==mask)
		assert(predicted.is_equal_approx(s.Rain.forecast(s,0.)))
		assert(not P.arrange(s,0))
		wait_for_drive(.25)
		suite.check(self)
		if n==34:
			await capture("play")
			suite.continuity(s)
		for tick in 600:
			if not P.active(s): break
			if P.contact(s):
				var h: Vector2 = b.hammer(game)
				pull(h,h)
				if n==34: await capture("caught")
			wait_for_drive(.75 if s.fleet.peal.assisted else .125)
		reward += 2+P.accents(mask)
		assert(P.count(s)==n+1 and P.reward(s)==reward and s.fleet.peal.scores[n]==mask)
	await capture("finished")
	print("PASS: Belfry sweep | ",P.count(s)," voices | ",reward," trade | ",elapsed," s")
	if "--listen" in OS.get_cmdline_user_args():
		for player in b.players: player.stop()
		for player in game.sounds: player.stop()
		for frame in 30: await process_frame
		var card: Vector2 = b.score_card(6).get_center()
		pull(card,card)
		assert(P.active(s))
		var frames := 0
		for frame in 1200:
			if not P.active(s): break
			wait_for_drive(1./30.)
			await process_frame
			frames += 1
		assert(frames and not P.active(s) and P.reward(s)==reward)
		for frame in 90: await process_frame
		print("PASS: High tide | ",frames," frames")
	report_captures()
	for player in game.sounds: player.stop()
	game.queue_free()
	await process_frame
	await create_timer(.35).timeout
	await process_frame
	quit()
