extends SceneTree
const B = preload("res://skybridge.gd")
const Policy = preload("res://tests/line_model.gd")

static func setup():
	var s = preload("res://chapters.gd").new().load_start(preload("res://survey.gd").new(),19)
	assert(not B.launch(s,Vector2i(1,1)))
	for i in 126:
		assert(s.Line.fit(s,Policy.choice(s,false)))
		s.advance(65.)
	return s

static func pick(i: int,freight: bool) -> Vector2i:
	var pair := B.ends(i/2)
	for k in 3:
		var left := k if freight and i%2==0 else 2-k
		var trial := Vector2i(left,left+B.L.target(pair.x)-B.L.target(pair.y))
		if B.match_pair(pair,trial): return trial
	return Vector2i(-1,-1)

func forecasts(s):
	var learned := {}
	var checked := 0
	var peak := 0.
	for i in 66:
		var pair := B.ends(i/2)
		var plans := B.options(pair)
		var steps := absi(B.L.target(pair.x)-B.L.target(pair.y))
		assert(B.learned(s,pair)==learned.has(steps))
		assert(B.learned(s,Vector2i(pair.y,pair.x))==learned.has(steps))
		assert(plans.size()==3-steps)
		for plan in plans:
			var estimate := B.forecast(s,pair,plan)
			var payout := B.bonus(plan,i%2==1)
			var quoted: float = s.North.overdrive_unit(s)*payout
			var trial = s.simulation_copy()
			assert(B.launch(trial,plan))
			var drive: Vector3 = trial.Honey.forecast(trial,trial.Honey.gear(trial))
			assert(is_equal_approx(estimate.x,drive.x) and is_equal_approx(estimate.y,drive.y))
			var elapsed := 0.
			while B.active(trial) and elapsed<120.:
				trial.advance(.25)
				elapsed += .25
			peak = maxf(peak,absf(elapsed-estimate.w))
			assert(absf(elapsed-estimate.w)<.6,str([i,plan,elapsed,estimate]))
			assert(B.reward(trial)-B.reward(s)==payout)
			# Isolate the new reward at the reference gear shown on the card.
			trial.couplings[4] = 2
			var after: float = trial.yield_per_turn()
			trial.fleet.skybridge.trade -= payout
			assert(quoted>0 and is_equal_approx(quoted,after-trial.yield_per_turn()))
			checked += 1
		assert(B.launch(s,plans[0]))
		s.advance(120.)
		learned[steps] = true
	print("Skybridge forecasts | ",checked," options | peak time error ",peak)

func returns(s):
	var payouts := 0
	var automatic := 0
	var seconds := 0.
	for i in range(0,66,2):
		var drums := pick(i,false)
		var funds: float = s.brass
		assert(B.launch(s,drums))
		if i==0:
			assert(not B.book(s,0,true) and not B.toggle(s))
			s.advance_offline(120.)
			assert(B.launch(s,drums))
			s.advance_offline(120.)
			payouts += B.bonus(drums,false)+B.bonus(drums,true)
			continue
		if i==2:
			var poor = s.simulation_copy()
			poor.brass = B.COST-1
			assert(not B.book(poor,i,true))
			assert(not B.book(s,0,true) and B.book(s,i,true))
			assert(not B.book(s,i,true) and B.book(s,i,false))
			assert(s.brass==funds-B.COST and not B.book(s,i,false))
			assert(B.book(s,i,true) and s.save_game()==OK)
			s.restore(0.)
		else:
			assert(B.automatic(s))
			automatic += 1
		assert(absf(s.brass-(funds-2*B.COST))<1. and B.booked(s),str([i,s.brass-funds,B.booked(s)]))
		var copy = s.simulation_copy()
		copy.advance_offline(120.)
		var duration := 0.
		while B.count(s)==i and duration<90.:
			s.advance(.25)
			duration += .25
		assert(B.wrapping(s)>0. and B.distance(s)==0. and not B.book(s,i,false))
		if i==2:
			var left := B.wrapping(s)
			assert(s.save_game()==OK)
			s.restore(0.)
			assert(is_equal_approx(left,B.wrapping(s)))
			var idle = s.simulation_copy()
			idle.couplings[4] = 0
			idle.advance_offline(120.)
			assert(B.wrapping(idle)==left and B.count(idle)==i+1)
		while B.active(s) and duration<120.:
			s.advance(.25)
			duration += .25
		seconds += duration
		payouts += B.bonus(drums,false)+B.bonus(drums,true)+B.THROUGH
		assert(B.count(s)==i+2 and B.count(copy)==i+2 and B.trained(s))
		assert(B.reward(s)==payouts and B.reward(copy)==payouts)
		if i==2:
			assert(B.toggle(s) and s.save_game()==OK)
			s.restore(0.)
			assert(B.automatic(s))
			var poor = s.simulation_copy()
			poor.brass = 2*B.COST-1
			assert(B.launch(poor,pick(4,false)) and not B.booked(poor))
			assert(poor.brass==B.COST-1)
			var changed = s.simulation_copy()
			assert(B.launch(changed,pick(4,false)) and B.booked(changed))
			assert(B.toggle(changed) and B.booked(changed))
			assert(B.book(changed,4,false) and not B.booked(changed))
		if i<64 and pick(i+2,true)!=pick(i+2,false):
			var freight = s.simulation_copy()
			assert(B.launch(freight,pick(i+2,true)) and not B.booked(freight))
	assert(automatic==31)
	print("Continuous hauls | 32 spans | ",seconds," seconds | ",payouts," trade")

func _initialize():
	var state = setup()
	returns(state.simulation_copy())
	forecasts(state.simulation_copy())
	var disconnected = state.simulation_copy()
	disconnected.couplings[4] = 0
	assert(is_inf(B.forecast(disconnected,B.ends(0),pick(0,true)).w))
	var pairs := []
	for i in B.LINKS:
		var pair := B.ends(i)
		assert(pair.x>=0 and pair.y<42 and not pairs.has(pair))
		pairs.append(pair)
	assert(B.ends(B.LINKS).x==-1)
	for heavy in [true,false]:
		var s = state.simulation_copy()
		var total := 0.
		var worst := 0.
		var reward := 0
		for i in 66:
			var drums := pick(i,heavy)
			var pair := B.ends(i/2)
			var bad := Vector2i(drums.x,(drums.y+1)%3)
			assert(not B.launch(s,bad))
			assert(B.launch(s,drums) and not B.launch(s,drums))
			assert(absf(B.speed(pair,drums)-B.factor(pair.y)*B.RADII[drums.y])<.00001)
			var start := total
			if i==3:
				s.advance(.5)
				total += .5
				var x := B.distance(s)
				assert(x>0. and s.save_game()==OK)
				var copy = preload("res://kingdom.gd").new()
				copy.restore(0.)
				assert(is_equal_approx(x,B.distance(copy)) and copy.fleet.skybridge.drums==drums)
				var slot = copy.couplings[4]
				copy.couplings[4] = 0
				copy.advance_offline(90.)
				assert(is_equal_approx(x,B.distance(copy)))
				copy.couplings[4] = slot
				copy.advance_offline(120.)
				assert(B.count(copy)==4)
			for j in 300:
				if not B.active(s): break
				s.advance(.5)
				total += .5
			reward += B.bonus(drums,i%2==1)
			assert(B.count(s)==i+1 and B.reward(s)==reward)
			worst = maxf(worst,total-start)
		assert(not B.launch(s,Vector2i(1,1)))
		print("Skybridges | ",total," s | longest ",worst," | trade ",reward)
	print("PASS: bridge model")
	quit()
