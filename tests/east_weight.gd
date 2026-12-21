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
		if n==24: check_brake(s)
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

func check_brake(s):
	var n := E.count(s)
	for remainder in 15:
		var a = s.simulation_copy()
		a.fleet.east.reward += remainder-E.banked(s)%15
		var earned := E.banked(a)
		var keep := 15-remainder if remainder else 8
		assert(E.balance(a) and E.toggle_brake(a))
		assert(E.reserve(a)==keep and E.stop_trade(a)==keep)
		var parked = a.simulation_copy()
		parked.couplings[4] = 0
		parked.advance_offline(180.)
		assert(E.stop_trade(parked)==keep and not E.caught(parked,n))
		var stepped = a.simulation_copy()
		a.advance_offline(180.)
		for tick in 720: stepped.advance(.25)
		assert(E.count(a)==n+1 and E.banked(a)==earned+keep)
		assert(E.caught(a,n) and E.remaining_trade(a.fleet.east.catches[n])==keep)
		assert(a.fleet.east==stepped.fleet.east and is_equal_approx(a.brass,stepped.brass))
	var full = s.simulation_copy()
	full.fleet.east.reward += 360-E.banked(s)
	assert(E.balance(full) and not E.toggle_brake(full) and not E.reserve(full))
	var late = s.simulation_copy()
	late.fleet.east.brake = true
	for tick in 300:
		if E.progress(late)>.95: break
		late.advance(.15)
	assert(E.balance(late) and not E.stop_trade(late))
	var before := E.banked(late)
	late.advance_offline(180.)
	assert(not E.caught(late,n) and E.banked(late)==before)
	print("Weight brake | 15 balances, capped pumps and late attachment")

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
