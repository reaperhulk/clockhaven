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

func cams(s):
	assert(not L.available(s) and not L.fit(s))
	# A depot from an older save has no cam field. Reach the first
	# unlock with actual stamped deliveries, then reserve the same car.
	var elapsed := 0.
	var manual := 0
	var auto := 0
	var last := -1
	var planned := -1
	for n in L.SIZE:
		var car := mini(3,last+1) if L.available(s) else maxi(0,last)
		if not L.active(s): assert(L.send(s,car))
		var d: Dictionary = s.fleet.lantern
		var job: Dictionary = d.live
		var before := L.reward(s)
		var bonus: int = job.bonus
		var machine := L.fitted(s,job.car)
		if machine:
			assert(L.payout(s,job)==bonus+25)
			auto += 1
		elif L.available(s) and L.can_book(s):
			assert(L.send(s,job.car))
			planned = n+1
		assert(not L.fit(s))
		if n==planned:
			assert(machine and last==job.car)
			assert(s.save_game()==OK)
			var saved = preload("res://kingdom.gd").new()
			saved.restore(0.)
			assert(L.fitted(saved,job.car))
			var copy = saved.simulation_copy()
			copy.couplings[4] = 0
			copy.advance_offline(240.)
			assert(not copy.fleet.lantern.live.sealed and L.count(copy)==n)
			saved.advance_offline(240.)
			assert(L.count(saved)==n+1 and L.reward(saved)==before+bonus+25)
		for j in 600:
			if L.count(s)>n: break
			if machine:
				assert(job.sealed==(L.progress(s)>=.5))
				assert(not L.stamp(s) and not L.fit(s))
			elif L.aligned(s) and not job.sealed:
				assert(L.stamp(s))
				manual += 1
				var eligible := L.available(s)
				assert(L.fit(s)==eligible and not L.fit(s))
				if eligible:
					last = job.car
					assert(L.fitted(s,last) and L.payout(s,job)==bonus+25)
					print("Fitted ",last," after ",n," deliveries at ",before," trade")
			assert(L.reward(s)==before)
			s.advance(.25)
			elapsed += .25
		assert(L.count(s)==n+1 and L.reward(s)==before+bonus+25)
	assert(L.next_mark(s)==0 and not L.available(s) and auto>85 and manual+auto==99)
	print("Cam route | ",elapsed," s | ",manual," hand stamps | ",auto," automatic | ",L.reward(s)," trade")

# Match the earliest-pickup policy. Only hand stamp to fit a new cam.
func dispatch(s,install: bool) -> Vector3i:
	var ticks := 0
	var manual := 0
	var automated := 0
	for n in L.SIZE:
		if not L.active(s): assert(L.send(s,pick(s,n,false)))
		if L.can_book(s): assert(L.send(s,pick(s,n+1,false)))
		var job: Dictionary = s.fleet.lantern.live
		if L.automatic(s,job): automated += 1
		for j in 300:
			if L.count(s)>n: break
			if install and L.available(s) and not L.fitted(s,job.car) and L.aligned(s):
				assert(L.stamp(s) and L.fit(s))
				manual += 1
			s.advance(.5)
			ticks += 1
		assert(L.count(s)==n+1)
	if install: assert(manual==4)
	print("Earliest pickup | ",ticks*.5," s | ",manual," hand | ",automated," auto | ",L.reward(s)," trade")
	return Vector3i(ticks,L.reward(s),manual+automated)

func express(s,collect: bool) -> Vector3i:
	var start := L.reward(s)
	var ticks := 0
	var cards := 0
	var route := []
	var peak := 0.
	for n in range(L.EXPRESS,L.SIZE):
		var car := pick(s,n,false)
		if n%3==0: route.clear()
		assert(L.previous(s,n)==route)
		if collect:
			for k in 4:
				if route.has(k): continue
				if route.has(car) or L.offer(s,n,k).pickup<L.offer(s,n,car).pickup: car = k
		var offer := L.offer(s,n,car)
		var span := L.times(s,offer,L.velocity(s,0.),L.velocity(s,L.tension_load(offer)))
		var probe = s.simulation_copy()
		assert(L.send(probe,car))
		var elapsed := 0.
		while L.count(probe)<=n and elapsed<200.:
			if L.count(probe)==n: elapsed += .25
			probe.advance(.25)
		peak = maxf(peak,absf(elapsed-span.y))
		assert(absf(elapsed-span.y)<.6,str([n,car,elapsed,span]))
		var wins: bool = route.size()==2 and route[0]!=route[1] and not route.has(car)
		var base := 45+int(n>L.EXPRESS)*32+int(car==pick(s,n,false))*24
		assert(offer.bonus==base+int(wins)*90)
		route.append(car)
		if wins: cards += 1
		if wins and L.can_book(s):
			var before: float = s.brass
			var held := L.cards(s)
			assert(L.send(s,car) and L.cancel(s) and L.cards(s)==held and is_equal_approx(s.brass,before))
		assert(L.send(s,car))
		if n==68 and collect:
			assert(L.cards(s)==0 and s.save_game()==OK)
			var saved = preload("res://kingdom.gd").new()
			saved.restore(0.)
			saved.advance_offline(300.)
			assert(L.count(saved)==69 and L.cards(saved)==1)
		var stop := n+int(n==L.SIZE-1)
		for j in 600:
			if L.count(s)>=stop: break
			s.advance(.5)
			ticks += 1
		assert(L.count(s)==stop)
	assert(L.cards(s)==cards and (not collect or cards==11))
	print("Express | ",ticks*.5," s | ",L.reward(s)-start," trade | ",cards," cards | max error ",peak)
	return Vector3i(ticks,L.reward(s)-start,cards)

func _initialize():
	var state = setup()
	var depot = state.simulation_copy()
	for i in L.EXPRESS:
		assert(L.send(depot,pick(depot,i,false)))
		depot.advance(120.)
	depot.fleet.lantern.cams = [0,1,2,3]
	var rush := express(depot.simulation_copy(),false)
	var collect := express(depot,true)
	assert(collect.z>rush.z and collect.y>rush.y)
	cams(state.simulation_copy())
	var baseline := dispatch(state.simulation_copy(),false)
	var equipped := dispatch(state.simulation_copy(),true)
	assert(baseline.x==equipped.x and equipped.y==baseline.y+25*equipped.z)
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
