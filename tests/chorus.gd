extends RefCounted
const C = preload("res://chorus.gd")
const H = preload("res://hours.gd")
var gauge = preload("res://tests/ember.gd").new()

func continuity(s):
	var idle = s.simulation_copy()
	idle.couplings[4] = 0
	idle.advance_offline(120.)
	assert(C.progress(idle)==C.progress(s))
	var a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a.restore(0.)
		assert(is_equal_approx(C.progress(a),C.progress(s)))
	var b = s.simulation_copy()
	a.advance_offline(180.)
	for i in 360: b.advance(.5)
	assert(C.count(a)==C.count(s)+1 and C.count(a)==C.count(b))
	assert(C.reward(a)==C.reward(b) and is_equal_approx(a.brass,b.brass))
	assert(is_equal_approx(a.Honey.travel(a),b.Honey.travel(b)))
	for i in 3: assert(is_equal_approx(C.tick(a,i),C.tick(b,i)))

func motion(t,dt: float):
	var v = t.map.hours
	var s = t.game.state
	var travel: float = s.Honey.travel(s)
	var hands := []
	var gears := []
	for d in v.clocks:
		hands.append(d.hand.rotation.y)
		gears.append(d.b.rotation.y)
	t.wait_for_drive(dt)
	for i in 3:
		var k := H.fitted(s,i)
		var d: Dictionary = v.clocks[i]
		gauge.mesh(d.a,d.b,H.TEETH[k],60-H.TEETH[k])
		var delta: float = (travel-s.Honey.travel(s))*H.feed(s,i)*H.gain(k)
		assert(absf(angle_difference(d.b.rotation.y-gears[i],delta))<.00002)
		assert(absf(angle_difference(d.hand.rotation.y-hands[i],delta))<.00002)

func routes(s):
	for rank in 3:
		var state = s.simulation_copy()
		state.fleet.delta.links[35].rank = rank
		assert(is_equal_approx(state.Rime.ratio(state),state.Delta.ratio(rank)))
		for n in C.SIZE:
			for i in 3:
				var k := C.part(n,i)
				var j: int = state.fleet.hours.pairs.find(k)
				if i!=j: assert(C.swap(state,i,j))
				C.hang(state,i,C.accent(n,i))
			assert(C.play(state))
			state.advance_offline(120.)
			assert(C.count(state)==n+1 and C.reward(state)==30*(n+1))

func play(t):
	var g = t.game
	var s = g.state
	var v = t.map.hours
	var a = v.chorus
	var start: float = t.elapsed
	var perfect: bool = t.decision==1. or t.fieldwork
	assert(C.open(s) and not C.ready(s))
	assert(C.strikes(0.,12.,0)==1 and C.strikes(0.,-12.,0)==1)
	assert(C.strikes(0.,-1.,11)==1 and C.strikes(0.,11.99,0)==0)
	if t.fieldwork:
		t.key(KEY_9)
		assert(g.survey.opened and g.survey.access(s).rfind(true)==34)
		t.key(KEY_ENTER)
	else:
		t.key(KEY_0)
		t.settle()
		t.key(KEY_V)
	t.settle()
	assert(C.ready(s) and not C.begin(s))
	routes(s)
	await t.capture("chorus")
	t.key(KEY_F1)
	assert(g.controls_open)
	await t.capture("chorus-help")
	t.key(KEY_ESCAPE)
	for n in C.SIZE:
		assert(C.count(s)==n and not C.active(s))
		for i in 3:
			var j: int = s.fleet.hours.pairs.find(C.part(n,i))
			if i==j: continue
			t.wait_for_drive(t.decision)
			t.click(a.home(i),true,false)
			t.move_to(a.home(j))
			if not n and not i: await t.capture("chorus-swap")
			t.click(a.home(j),false,false)
			assert(H.fitted(s,i)==C.part(n,i))
		for i in 3:
			var bell: int = s.fleet.chorus.bells[i]
			var chosen := C.accent(n,i)
			if not perfect:
				for k in 12:
					if C.forecast(s,i,k)==C.target(s,i):
						chosen = k
						break
			if chosen==bell: continue
			if i!=v.focus:
				t.wait_for_drive(t.decision)
				t.pull(a.home(i),a.home(i))
				t.settle()
				assert(v.focus==i)
			t.wait_for_drive(t.decision)
			t.pull(v.hub(g,bell),v.hub(g,chosen))
			assert(s.fleet.chorus.bells[i]==chosen)
		assert(C.matched(s))
		t.settle()
		if n in [0,8]: await t.capture("chorus-tuned-%d"%n)
		t.wait_for_drive(t.decision)
		var cash: float = s.brass
		var wanted := []
		for i in 3: wanted.append(C.target(s,i))
		t.pull(v.hub(g),v.hub(g,s.fleet.chorus.bells[v.focus]))
		assert(C.active(s) and is_equal_approx(cash-C.PRICE,s.brass))
		assert(not C.swap(s,1,2) and not C.hang(s,0,2))
		if not n: s.muted = false
		t.wait_for_drive(.1)
		motion(t,.1)
		if not n: continuity(s)
		if n in [1,6,13,22]: await t.capture("chorus-live-%d"%n)
		var before: float = t.elapsed
		while C.active(s) and t.elapsed-before<100.:
			t.wait_for_drive(.1 if not n else .5)
		if not n:
			s.muted = true
			assert(a.hits==wanted,str([a.hits,wanted]))
		assert(C.count(s)==n+1,str([n,C.progress(s)]))
		if perfect: assert(C.reward(s)==30*(n+1))
		for i in 3:
			assert(absf(angle_difference(v.clocks[i].hand.rotation.y,PI-s.fleet.hours.hand[i]*v.STEP))<.00001)
	t.settle()
	await t.capture("chorus-complete")
	if OS.get_environment("CHORUS_FRAMES"):
		await preload("res://tests/chorus_film.gd").shoot(t,OS.get_environment("CHORUS_FRAMES"))
	var copy = s.simulation_copy()
	var cash: float = copy.brass
	assert(C.play(copy) and cash==copy.brass)
	copy.advance_offline(180.)
	assert(not C.active(copy) and C.count(copy)==C.SIZE and C.reward(copy)==C.reward(s))
	copy.rewind()
	assert(not C.open(copy) and not C.ready(copy))
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Grand Chime | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.crown+t.elapsed])
