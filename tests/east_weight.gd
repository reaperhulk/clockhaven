extends "res://tests/north_input.gd"

const E = preload("res://eastworks.gd")
var layout = preload("res://tests/eastworks.gd").new()

func prepare(s,n: int):
	var goals := E.targets(n)
	goals.insert(2,E.cache(n))
	for goal in goals:
		for i in layout.route(s,n,goal).slice(1):
			for step in 300:
				if E.allowed(s,i): break
				s.advance(.5)
			assert(E.fit(s,i))
	for step in 300:
		if s.fleet.east.queue[0]==E.EXIT: return
		s.advance(.5)
	assert(false,"Bridge never engaged")

# Compare the three lifts from identical bridge starts. Only the mixed
# route carries its governor state and earnings into the next street.
func compare(s):
	var totals := [0.,0.,0.]
	var worst := 0.
	for n in E.SIZE:
		prepare(s,n)
		for policy in 3:
			var a = s if policy==2 else s.simulation_copy()
			var before := E.reward(a)
			if policy!=1: assert(E.balance(a))
			var rpm := 0.
			for step in 400:
				if E.count(a)>n: break
				if policy==2 and not E.caught(a,n) and E.progress(a)>=.5:
					assert(E.recoverable(a)==7)
					rpm = E.catch_rpm(a)
					assert(E.catch_weight(a))
				a.advance(.25)
				totals[policy] += .25
				if rpm>0. and E.progress(a)>.85:
					var actual: float = a.Honey.rpm(a)*a.Rime.ratio(a)
					worst = maxf(worst,absf(actual-rpm))
			assert(E.count(a)==n+1 and E.reward(a)-before==[9,24,16][policy])
	print("40 bridges in seconds, assisted / unassisted / halfway: ",totals," | peak settled RPM error ",worst)
	assert(totals[0]<totals[2] and totals[2]<totals[1])
	assert(E.reward(s)==1360 and worst<.1)

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,10)
	set_meta("chapter",[10,s,""])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	var v = map.sunline
	var e = v.east
	assert(v.inside and v.close==-3)
	var replay = s.simulation_copy()
	prepare(s,0)
	game._process(0.)
	var weight: Vector2 = e.at(game,E.cache(0))
	var bridge: Vector2 = e.at(game,E.EXIT)
	pull(weight,bridge)
	assert(E.balanced(s))
	for step in 600:
		if E.progress(s)>=.47: break
		s.advance(.1)
	game._process(0.)
	layout.check(v)
	await capture("falling")
	var travel: float = s.Honey.travel(s)
	var load_before := E.load_at(s)
	var trade := E.recoverable(s)
	assert(trade==7,str([trade,E.progress(s)]))
	var idle = s.simulation_copy()
	idle.couplings[4] = 0
	idle.advance_offline(200.)
	assert(E.recoverable(idle)==trade and E.progress(idle)==E.progress(s))
	var expected := E.catch_rpm(s)
	pull(bridge,bridge)
	assert(E.balanced(s))
	pull(bridge,weight)
	assert(E.caught(s,0) and not E.balance(s) and not E.catch_weight(s))
	assert(s.Honey.travel(s)==travel and is_equal_approx(E.load_at(s),4.*load_before))
	assert(E.reward(s)==18)
	layout.continuity(s)
	s.advance(4.)
	var actual: float = s.Honey.rpm(s)*s.Rime.ratio(s)
	print("Bridge forecast %.2f rpm, actual %.2f rpm"%[expected,actual])
	assert(absf(expected-actual)<.1)
	game._process(0.)
	await capture("caught")
	s.advance_offline(210.)
	assert(E.reward(s)==27+trade and E.count(s)==1)
	report_captures()
	compare(replay)
	print("PASS: Eastworks counterweight")
	quit()
