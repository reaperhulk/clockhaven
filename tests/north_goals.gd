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
	for i in range(1,10):
		for j in 3:
			assert(N.start(s,i))
			s.advance_offline(160)
			assert(s.north[i]==j+1)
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
	report_captures()
	print("PASS: north goals")
	quit()
