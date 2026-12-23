extends "res://tests/north_input.gd"

func resume_at(title: String,focus: int,shot := ""):
	var a = game.survey
	key(KEY_9)
	assert(a.opened)
	var task: Array = a.goal(game.state,1,-1)
	print(task)
	assert(task[0].contains(title))
	assert(game.hud.TITLE.get_string_size(task[0],HORIZONTAL_ALIGNMENT_LEFT,-1,19).x<=530)
	assert(ThemeDB.fallback_font.get_string_size(task[1],HORIZONTAL_ALIGNMENT_LEFT,-1,16).x<=530)
	if shot: await capture(shot)
	key(KEY_ENTER)
	settle()
	assert(map.browsing and not a.opened)
	assert(map.detail==(focus>=0) and (focus<0 or map.selected==focus))

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	map = game.north
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings = [1,1,1,1,1]
	game.island.populate(s)
	game._process(5)
	await resume_at("Sun",-1)
	s.brass = 0
	pull(map.grip_point(game,-1),map.point(game,0))
	settle()
	assert(s.north_site==0)
	await resume_at("queued",0)
	s.brass = 100000000
	game._process(.5)
	await resume_at("link",0)
	assert(game.survey.goal(s,1,-1)[1]==map.assist.instruction(game))
	game._process(160)
	await resume_at("Slide right",0,"raise")
	var pin: Vector2 = map.grip_point(game,0)
	pull(pin,pin+Vector2(112,0))
	settle()
	key(KEY_2)
	key(KEY_X)
	game._process(15)
	assert(N.stalled(s))
	await resume_at("Enter, then 1 for Reduction",0,"stall")
	key(KEY_1)
	game._process(160)
	await resume_at("Pull up",0)
	pin = map.grip_point(game,0)
	pull(pin,pin+Vector2(0,-112))
	game._process(160)
	await resume_at("Forge or Mint",-1,"branch")
	s.bearing_site = 5
	var r = game.hud.production.rollers
	assert(not r.unlocked(s))
	for i in range(1,10):
		for j in range(s.north[i],3):
			assert(N.start(s,i))
			s.advance_offline(160)
			assert(s.north[i]==j+1)
		if i>2: continue
		game._process(.1)
		settle()
		var start: Vector2 = r.TRAY.get_center()
		if i==1:
			assert(r.visible_on_map(game) and not s.fit_race(2))
			var cash: float = s.brass
			pull(start,r.socket(game,1))
			assert(s.bearing_site==1 and cash==s.brass)
			game._process(.1)
			assert(map.sites[1].works.race.visible)
		else:
			s.brass = N.price(s,3)+40000
			await capture("bearing-tray")
			assert(N.start(s,3))
			game._process(.5)
			click(start,true,false)
			assert(r.held)
			await capture("bearing-north")
			var speed: float = s.speed
			var angle: float = s.shafts[4]
			var forge = s.simulation_copy()
			click(r.socket(game,2),false)
			assert(s.bearing_site==2 and s.speed==speed and s.shafts[4]==angle)
			var mint = s.simulation_copy()
			assert(mint.branch_rate()>forge.branch_rate())
			var t1 = forge.north_elapsed()
			var t2 = mint.north_elapsed()
			print("Foundry link Forge / Mint ",[t1,t2,forge.brass,mint.brass])
			assert(t1<t2 and forge.brass<mint.brass)
			var balance_price := N.price(mint,3)+N.weight_price(mint,3)
			assert(forge.brass<balance_price and mint.brass>=balance_price)
			var saved := ConfigFile.new()
			for field in s.SAVE_KEYS: saved.set_value("town",field,s.get(field))
			var loaded = s.get_script().new()
			loaded.restore_config(saved,0.)
			assert(loaded.bearing_site==2 and is_equal_approx(loaded.north_elapsed(),t2))
			s.brass = 100000000
			game._process(.1)
			assert(map.sites[2].works.race.visible and not map.sites[1].works.race.visible)
			s.advance_offline(160)
	game._process(.1)
	await resume_at("crank",1,"forge")
	assert(map.primer.active(game))
	await capture("valve")
	s.primed = (1<<N.valves(1))-1
	await resume_at("blank",2)
	assert(map.polish.active(game))
	s.burnished[2] = (1<<N.PLAN[2][3])-1
	await resume_at("between",-1)
	pull(map.tool_point(game,2),map.tool_point(game,1))
	assert(s.die_orders[1].source==2)
	s.advance_offline(160)
	await resume_at("Forge gear",-1,"route")
	pull(map.tool_point(game,1),map.tool_point(game,2))
	assert(s.die_orders[1].source==1)
	s.advance_offline(160)
	await resume_at("Mint gear",-1)
	pull(map.tool_point(game,2),map.tool_point(game,9))
	assert(s.quadrants.has(1))
	await resume_at("Foundry",3)
	key(KEY_9)
	game.survey.visit(game,1)
	settle()
	assert(not map.detail)
	for press in [3,5,7]:
		s.primed |= ((1<<N.valves(press))-1)<<((press-1)*4)
		s.burnished[press+1] = (1<<N.PLAN[press+1][3])-1
		assert(N.cut_die(s,press))
		if press==7: await resume_at("Cutting tools",-1)
		s.advance_offline(160)
		if press==7:
			s.brass = 0
			await resume_at("Save",-1)
			s.brass = 1000000
		assert(N.route_quadrant(s,press+1))
	await resume_at("Fit the Crown",9)
	s.shafts[4] = lerpf(s.shafts[4],s.quadrants[7].finish,.125)
	await resume_at("gold pin",9)
	s.advance_offline(600)
	assert(N.ring_complete(s))
	assert(game.survey.recommended(s,game.survey.access(s))==2)
	await plate_queue(s)
	report_captures()
	print("PASS: north goals")
	quit()

const I = preload("res://indexer.gd")

func plate_queue(s):
	s.brass = 30000000
	s.shift(false)
	s.governor = false
	key(KEY_9)
	assert(game.survey.goal(s,2,-1)[1].contains("Reuse oil"))
	key(KEY_ENTER)
	settle()
	var mill = map.cutter
	assert(mill.inside)
	await capture("mill-start")
	for plate in 3:
		for pair in 3:
			for offset in 2: assert(I.fit(s,2*pair+offset,pair))
			assert(I.room(s)==0 and not I.fit(s,4,2))
			s.advance_offline(240)
			assert(I.done(s)==6*plate+2*pair+2)
	settle()
	assert(I.room(s)==3)
	await capture("mill-upgrade")
	# The first pair shares a cutter. The second pair shares an alloy.
	for pair in [[0,1],[1,1],[4,2]]:
		pull(mill.point(game,mill.pins[pair[0]]),mill.point(game,mill.feed[pair[1]]))
		settle()
	assert(I.room(s)==0 and not I.fit(s,2,0))
	pull(Vector2(925,615),Vector2(925,615))
	assert(s.index_cuts.size()==21)
	var funds: float = s.brass
	pull(Vector2(1120,620),Vector2(1120,620))
	assert(s.index_cuts.size()==20 and is_equal_approx(s.brass,funds+I.COST[2]))
	settle()
	pull(mill.point(game,mill.pins[4]),mill.point(game,mill.feed[2]))
	assert(s.index_cuts.size()==21)
	var job := I.active(s)
	s.shafts[4] = lerpf(job.start,job.finish,.3)
	settle()
	assert(game.survey.goal(s,2,-1)[0].contains("teal cup"))
	pull(mill.point(game,mill.cups[0]),mill.point(game,mill.feed[1]))
	settle()
	for j in range(18,21):
		var order: Dictionary = s.index_cuts[j]
		assert(order.has("oiled") and is_equal_approx(order.load,.55*I.load_at(18,order.pin,order.head)))
	var hub: Vector2 = mill.point(game,mill.feed[1])
	pull(hub,hub)
	assert(job.coarse)
	for j in [19,20]:
		var order: Dictionary = s.index_cuts[j]
		assert(order.start==s.index_cuts[j-1].finish)
		assert(is_equal_approx(order.finish-order.start,TAU*I.turns(18,order.pin)*I.TEETH[order.head]/32.))
	settle()
	await capture("mill-queue")
	# Exercise the save format without writing to the player's slot.
	var cfg := ConfigFile.new()
	for field in s.SAVE_KEYS: cfg.set_value("town",field,s.get(field))
	cfg.set_value("town","time",0.)
	var decoded := ConfigFile.new()
	assert(decoded.parse(cfg.encode_to_text())==OK)
	var offline = s.get_script().new()
	offline.restore_config(decoded,240.)
	for step in 960: s.advance(.25)
	assert(I.done(s)==21 and I.done(offline)==21)
	assert(is_equal_approx(s.shafts[4],offline.shafts[4]) and is_equal_approx(s.brass,offline.brass))
	assert(not I.cancel(s))
	for pair in [[2,0],[3,0],[5,2]]: assert(I.fit(s,pair[0],pair[1]))
	assert(I.room(s)==0)
	s.advance_offline(240)
	assert(I.done(s)==24 and I.room(s)==0)
	assert(game.survey.goal(s,2,-1)[0].contains("press"))
	key(KEY_9)
	key(KEY_ENTER)
	settle()
	assert(map.browsing and not map.detail and not mill.inside)
	print("PASS: three-cut carriage")
