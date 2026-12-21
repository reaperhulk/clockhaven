extends SceneTree
const L = preload("res://lantern.gd")
const Bridge = preload("res://tests/bridge_model.gd")

static func setup():
	var s = preload("res://chapters.gd").new().load_start(preload("res://survey.gd").new(),20)
	assert(not L.send(s,0))
	for i in 66:
		assert(s.Skybridge.launch(s,Bridge.pick(i,false)))
		s.advance(75.)
	return s

static func pick(s,n: int,premium: bool) -> int:
	var best := INF
	var car := -1
	for k in 4:
		var job := L.offer(s,n,k)
		var cost: float = job.drop-(job.bonus*.85 if premium else 0.)
		if cost<best:
			car = k
			best = cost
	return car

func _initialize():
	var state = setup()
	for premium in [false,true]:
		var s = state.simulation_copy()
		var elapsed := 0.
		var worst := 0.
		var trade := 0
		var previous := 0.
		for n in L.SIZE:
			assert(L.count(s)==n and not L.send(s,4))
			if not L.active(s): assert(L.send(s,pick(s,n,premium)))
			assert(s.Post.busy(s))
			var d: Dictionary = s.fleet.lantern
			var job: Dictionary = d.live
			trade += job.bonus
			var unit: float = s.North.overdrive_unit(s)
			var trip: Dictionary = s.fleet.skybridge.journeys[L.link(n)*2+1]
			var b := L.loop_for(trip.drums)
			var origin: float = b.back if L.west(n) else 0.
			var phase := L.phase(b,trip,job.car,job.pickup)
			assert(absf(wrapf(phase-origin,-b.loop*.5,b.loop*.5))<.00001)
			assert(absf((job.drop-job.pickup)*job.rate-b.run)<.00001)
			if L.can_book(s):
				var before: float = s.brass
				assert(L.send(s,0) and not L.send(s,1) and L.cancel(s) and not L.cancel(s))
				assert(is_equal_approx(before,s.brass))
				assert(L.send(s,pick(s,n+1,premium)))
				assert(d.queue.pickup>=job.drop)
				# Compare the prediction against a loaded dispatch on an
				# second drive after letting the automatic gearbox engage.
				var test = s.simulation_copy()
				test.fleet.lantern.live = test.fleet.lantern.queue
				test.fleet.lantern.live.aboard = true
				test.Honey.tune(test)
				assert(is_equal_approx(L.line_load(s,d.queue),test.North.cam_load(test)))
			if n==0:
				assert(s.save_game()==OK)
				var copy = preload("res://kingdom.gd").new()
				copy.restore(0.)
				var before_shift: float = copy.Honey.travel(copy)
				var gear: int = copy.Honey.gear(copy)
				assert(copy.Honey.shift(copy,(gear+1)%3))
				assert(absf(copy.Honey.travel(copy)-before_shift)<.000001)
				assert(copy.Honey.shift(copy,gear))
				var slot = copy.couplings[4]
				copy.couplings[4] = 0
				copy.advance_offline(120.)
				assert(L.active(copy) and not L.count(copy))
				copy.couplings[4] = slot
				copy.advance_offline(240.)
				assert(L.count(copy)==2 and L.reward(copy)==trade+d.queue.bonus)
			for step in 300:
				if L.count(s)>n: break
				assert((L.load_at(s)>0.)==job.aboard)
				if job.aboard: assert(is_equal_approx(L.line_load(s,job),s.North.cam_load(s)))
				if n==33 and not premium and L.aligned(s) and not job.sealed:
					assert(L.stamp(s) and s.save_game()==OK)
					trade += 25
					var resume = preload("res://kingdom.gd").new()
					resume.restore(0.)
					assert(not L.stamp(resume) and L.load_at(resume)>0.)
					var x := L.progress(resume)
					resume.couplings[4] = 0
					resume.advance_offline(120.)
					assert(is_equal_approx(L.progress(resume),x))
				s.advance(.5)
				elapsed += .5
			assert(L.count(s)==n+1 and L.reward(s)==trade)
			var settled = s.simulation_copy()
			settled.couplings[4] = 2
			var after: float = settled.yield_per_turn()
			settled.fleet.lantern.trade -= job.bonus
			assert(is_equal_approx(unit*job.bonus,after-settled.yield_per_turn()))
			worst = maxf(worst,elapsed-previous)
			previous = elapsed
		assert(not L.send(s,1))
		print("Lantern Freight | ",elapsed," s | longest ",worst," | trade ",trade)
	print("PASS: lantern model")
	quit()
