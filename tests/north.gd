extends SceneTree

const State = preload("res://kingdom.gd")
const N = State.North

func run(route: Array, assisted := false, invest := false):
	var s := State.new()
	assert(not N.start(s,0))
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings = [1,1,1,1,1]
	assert(not N.start(s,1) and not N.start(s,9))
	var elapsed := 0.0
	var funded := 0
	var waiting := 0.0
	var spent := 0.0
	for i in route:
		var start := elapsed
		for stage in 3:
			s.advance(2)
			elapsed += 2
			s.governor = assisted and (s.north[3]==3 or s.north[4]==3)
			var weight := invest and N.can_balance(s,i) and s.brass>=N.price(s,i)+N.weight_cost(i)
			spent += N.price(s,i)+(N.weight_cost(i) if weight else 0)
			assert(N.start(s,i,weight) and not N.start(s,i))
			if s.north_left>0: funded += 1
			if assisted: s.wind()
			var bulk = s.simulation_copy()
			bulk.advance(180)
			for k in 720:
				if assisted and k>0 and k%24==0: s.wind()
				if s.north_left==0: waiting += 0.25
				s.advance(0.25)
				elapsed += 0.25
				if s.north_site<0:
					if assisted: break
					var rest = s.simulation_copy()
					rest.advance(180-(k+1)*0.25)
					assert(absf(rest.brass-bulk.brass)<0.01)
					assert(absf(rest.shafts[4]-bulk.shafts[4])<0.00001)
					break
			assert(s.north[i]==stage+1 and s.north_left==0)
		print(N.NAMES[i]," ",elapsed-start," s, ",int(s.brass)," brass")
	assert(s.stall_torque()==40 and s.north[9]==3 and not N.start(s,9))
	print("Northreach ",elapsed," seconds")
	print("Trade audit | ",funded,"/30 paid immediately | funding wait ≤ ",waiting," s | spent ",spent," | surplus ",int(s.brass))
	if invest:
		for i in [1,3,5,7,9]: assert(N.balanced(s,i))
	s.rewind()
	assert(s.north_weights==0)
	assert(not s.governor and s.north.count(0)==10 and s.north_seats.is_empty() and not N.start(s,0))

func check_governor():
	var s := State.new()
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings = [1,1,1,1,2]
	s.north = [3,3,3,3,0,1,0,0,0,0]
	s.brass = 400000
	s.governor = true
	assert(N.start(s,5) and s.couplings[4]==1)
	s.advance(180)
	assert(s.couplings[4]==1 and s.north[5]==2)
	s.north[4] = 3
	assert(N.start(s,5) and s.couplings[4]==2)
	var bulk = s.simulation_copy()
	bulk.advance(90)
	for i in 900: s.advance(0.1)
	assert(s.couplings[4]==1 and s.north[5]==3)
	assert(absf(s.brass-bulk.brass)<0.01 and absf(s.shafts[4]-bulk.shafts[4])<0.00001)
	assert(N.start(s,6))
	s.advance(0.5)
	assert(s.north_left>0)
	# Use a disposable save directory when exercising persistence.
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		var loaded := State.new()
		loaded.restore()
		assert(loaded.north==s.north and loaded.north_site==6 and loaded.governor)
		assert(absf(loaded.north_left-s.north_left)<0.5)
		loaded.advance(180)
		assert(loaded.north[6]==1)


func check_alignment():
	var s := State.new()
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings.fill(1)
	s.shafts[4] = 1.003
	assert(N.start(s,0) and s.north_left==0 and s.north_seats.is_empty())
	# An unfunded order owns no tooth. Use the position at payment.
	s.shafts[4] = 1.19
	s.brass = N.price(s,0)
	N.fund(s)
	var stop: float = 7*N.PITCH
	assert(absf(s.north_seats[0]-stop)<1e-9)
	var before := s.north_left
	s.advance(0.001)
	assert(s.north_left<before and N.fraction(s,0)==0.0)
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		var cfg := ConfigFile.new()
		assert(cfg.load(State.SAVE)==OK)
		cfg.set_value("town","time",Time.get_unix_time_from_system()+120)
		assert(cfg.save(State.SAVE)==OK)
		var loaded := State.new()
		loaded.restore()
		assert(absf(loaded.north_seats[0]-stop)<1e-8 and N.fraction(loaded,0)==0.0)
		assert(is_equal_approx(loaded.north_left,s.north_left))
		s = loaded
	var offline = s.simulation_copy()
	offline.advance_offline(2)
	for i in 120: s.advance(1.0/60)
	assert(N.fraction(s,0)>0)
	assert(absf(N.fraction(s,0)*N.work(s,0)-(s.shafts[4]-stop))<1e-7)
	assert(absf(s.north_left-offline.north_left)<1e-7)

func check_lenses():
	var cases := 0
	var combined := 0
	var automatic := 0
	var predictions := [0,0,0,0]
	for west in [false,true]:
		var s := State.new()
		s.levels = [3,2,3,1]
		s.projects = [3,3,4,4,4]
		s.couplings.fill(1)
		s.brass = 10000000
		for i in ([0,1,3,5,7,2,4,6,8,9] if west else [0,2,4,8,6,1,3,7,5,9]):
			s.north[i] = 2
			if i>=3:
				for fast in [false,true]:
					for slot in [1,2]:
						for auto in [false,true]:
							var trial = s.simulation_copy()
							trial.drive = fast
							trial.couplings[4] = slot
							trial.governor = auto and (s.north[3]==3 or s.north[4]==3)
							var quote = trial.beacon_quote(i)
							predictions[quote.north_shift] += 1
							assert(N.start(trial,i))
							var unshifted = trial.simulation_copy()
							unshifted.advance(180)
							if is_inf(quote.seconds):
								assert(unshifted.north[i]==2 and N.stalled(unshifted))
								assert(quote.north_shift==N.recovery(unshifted))
							else:
								assert(quote.north_shift==N.Shift.NONE and unshifted.north[i]==3)
							var tip := N.lens_advice(trial,i)
							if tip.contains("then"): combined += 1
							if tip.contains("Governor"): automatic += 1
							if tip.contains("X for Torque"): trial.shift(false)
							if tip.contains("1 for Reduction"): trial.couplings[4] = 1
							var handoff := N.change_at(trial,i)
							while trial.north_left>handoff+1e-8:
								var before: float = trial.north_left
								trial.advance(0.25)
								assert(trial.north_left<before)
							assert(is_equal_approx(N.force(trial,i),N.lens_load(i)))
							if tip.contains("Governor"): assert(trial.couplings[4]==1)
							assert(trial.steady_speed(trial.drive)>0,tip)
							trial.advance(180)
							assert(trial.north[i]==3)
							cases += 1
			s.north[i] = 3
	assert(combined>0 and automatic>0)
	assert(predictions.min()>0)
	print("Lens forecasts | no shift, reduction, torque, both ",predictions)
	print("Lens pickups | ",cases," lifts | ",combined," double shifts | ",automatic," automatic reductions")

func check_latches():
	var checked := 0
	var stalls := 0
	var weights := 0
	var lit := 0
	var shifts := 0
	for site in 10:
		for stage in 2:
			for fast in [false,true]:
				var s := State.new()
				s.levels = [3,2,3,1]
				s.projects = [3,3,4,4,4]
				s.couplings.fill(1)
				s.north.fill(3)
				s.north[9] = 0
				s.north[site] = stage
				s.brass = 1e6
				assert(N.start(s,site))
				s.advance(2.)
				assert(not s.latch_work and not s.latch(1))
				for tick in 300:
					if s.latch_ready(): break
					s.advance(1./60,0,false,4.8/60)
				assert(s.latch_ready())
				s.shift(fast)
				var plan := s.latch_plan()
				var times := plan.times
				var weighted := site>0 and stage==(0 if site%2 else 1) and site!=2
				assert((plan.weight>=0)==weighted)
				if not weighted: assert(not s.latch(3) and not s.latch(4))
				for slot in range(1,5 if weighted else 3):
					var trial = s.simulation_copy()
					var eta := times[slot-1]
					assert(trial.latch(slot)==is_finite(eta))
					if not is_finite(eta):
						assert(not trial.latched_slot)
						stalls += 1
						continue
					trial.advance_offline(eta-.002)
					assert(trial.north_site==site and trial.north[site]==stage+1)
					assert(N.balanced(trial,site)==(slot>2))
					if slot>2: weights += 1
					trial.advance(.004)
					assert(trial.north_site<0 and trial.north[site]==stage+2)
					checked += 1
					var light := plan.lit[slot-1]
					if not stage:
						assert(N.start(trial,site))
						if not is_finite(light):
							trial.advance_offline(600.)
							assert(trial.north_site==site and N.recovery(trial)==plan.shift[slot-1] and plan.shift[slot-1])
							shifts += 1
							continue
						trial.advance_offline(light-eta-.004)
						assert(trial.north_site==site and trial.north[site]==2)
						trial.advance(.004)
					assert(trial.north[site]==3)
					assert(absf(trial.brass-plan.balance[slot-1])<100.,str([site,slot,trial.brass,plan.balance[slot-1]]))
					lit += 1
				if site==5 and not stage and not fast:
					var ship = s.simulation_copy()
					ship.freight[3] = {"cart":0,"departure":s.shafts[4],"arrival":s.shafts[4]+.05}
					assert(not ship.delivered(3) and ship.latch_plan().weight==0)
					assert(ship.latch(3) and s.latch(3))
					var dt := s.north_seconds(1)+.01
					ship.advance_offline(dt)
					s.advance_offline(dt)
					assert(ship.delivered(3) and N.balanced(ship,5) and N.balanced(s,5))
					assert(absf(ship.brass-s.brass-N.weight_cost(5))<.01)
				if site==1 and not stage and not fast:
					s.north_left = .1
					s.brass = N.stage_price(1,1)
					assert(s.latch_plan().shortfall>0 and s.latch(1) and not s.latch(4) and s.latched_slot==1)
					s.brass += 50000
					assert(s.latch(4))
					s.brass -= 50000
					s.advance(.5)
					assert(s.north[1]==1 and s.north_site<0 and not N.balanced(s,1) and s.brass>=N.stage_price(1,1))
				if site==0 and not stage and not fast:
					s.north_left = .1
					s.brass = 0.
					var eta := s.latch_plan().times.x
					assert(s.latch(1))
					s.advance(.5)
					assert(s.north_site==0 and s.north[0]==1 and s.north_left==0 and not s.latched_slot)
					s.advance_offline(eta-.502)
					assert(s.north_left>0)
					s.advance(.004)
					assert(s.north[0]==2)
	assert(stalls and checked and weights)
	assert(lit+shifts==checked and shifts>0)
	print("Beacon projections ",lit," lit and ",shifts," need a shift")
	print("Weighted handoffs ",weights)
	print("Latch routes ",checked," complete, ",stalls," blocked")

# Compare the stop-to-stop motion and beacon quote with actual handoffs.
func check_tower_cam():
	var cam := preload("res://tower_cam.gd").new()
	var cases := 0
	var worst := 0.
	for i in range(1,10):
		for weighted in [false,true]:
			if weighted and i%2==0: continue
			var s := State.new()
			s.levels = [3,2,3,1]
			s.projects = [3,3,4,4,4]
			s.couplings.fill(1)
			s.north.fill(3)
			s.north[i] = 1
			s.brass = 500000
			assert(N.start(s,i,weighted))
			assert(not s.can_set_tower_cam())
			s.latch_work = s.LATCH_WORK
			assert(s.can_set_tower_cam())
			var scale := N.work(s,i)
			var change := N.change_at(s,i)
			var rail = preload("res://northreach.gd")
			for tick in 101:
				s.north_left = scale*(1.-tick*.01)
				var z: float = rail.tower_position(s,i)
				assert(z>=rail.SLIDER_END-.00001 and z<=rail.SLIDER_START+.00001)
				if tick==55: assert(is_equal_approx(z,rail.SLIDER_START))
				if tick==0 or tick==100: assert(is_equal_approx(z,rail.SLIDER_END))
			s.north_left = scale*.76
			for funds in [0,250000]:
				var run = s.simulation_copy()
				run.brass = funds
				assert(run.latch(1))
				var q := cam.route(run,true)
				assert(is_finite(q.y) and not run.tower_cam and run.brass==funds)
				run.set_tower_cam()
				var start: float = run.shafts[4]
				var elapsed := 0.
				var step := .1
				var tripped := false
				while run.north[i]==1 and elapsed<90:
					run.advance(step)
					elapsed += step
					if run.north[i]==1:
						var after: bool = run.north_left<=change+1e-8
						assert(run.couplings[4]==(2 if after else 1))
						assert(absf((run.shafts[4]-start)-(s.north_left-run.north_left))<.00001)
						tripped = tripped or after
				assert(tripped and absf(elapsed-q.x)<.101)
				assert(not run.tower_cam and run.couplings[4]==1 and run.north_site==i)
				while run.north[i]==2 and elapsed<240:
					run.advance(step)
					elapsed += step
				worst = maxf(worst,absf(q.y-elapsed))
				assert(run.north[i]==3 and worst<.101)
				cases += 1
			if i==4:
				# A weighted beacon needs the full price on the handoff tooth.
				s.north_left = change
				s.brass = 0.
				var normal := cam.route(s,false)
				var fast := cam.route(s,true)
				assert(normal.z>fast.z)
				s.brass = N.stage_price(i,2)+N.weight_cost(i)-(normal.z+fast.z)/2
				assert(s.latch(3))
				assert(not cam.can_apply(s,cam.route(s,true)))
				assert(cam.can_apply(s,cam.route(s,false)))
	print("Tower cams | ",cases," handoffs | peak time error ",worst)

func check_lens_cam():
	var selector := preload("res://lens_selector.gd").new()
	var cases := 0
	for i in range(3,10):
		for full in [false,true]:
			if i==9 and not full: continue
			var s := State.new()
			s.levels = [3,2,3,1]
			s.projects = [3,3,4,4,4]
			s.couplings.fill(1)
			if full: s.north.fill(3)
			var parent: int = N.PARENT[i]
			while parent>=0:
				s.north[parent] = 3
				parent = N.PARENT[parent]
			s.north[i] = 2
			s.brass = 1000000
			if N.can_balance(s,i):
				var weighted = s.simulation_copy()
				weighted.drive = true
				assert(N.start(weighted,i,true) and not selector.visible(weighted))
			assert(N.start(s,i))
			for gear in [[true,1],[true,2],[false,2]]:
				var trial = s.simulation_copy()
				trial.drive = gear[0]
				trial.couplings[4] = gear[1]
				trial.governor = true
				assert(not selector.visible(trial))
				trial.governor = false
				var old: float = trial.north_seconds(gear[1])
				if not selector.visible(trial): continue
				assert(selector.keep==old and selector.fit+1.<old)
				trial.set_lens_cam()
				assert(trial.shafts==s.shafts and trial.north_left==s.north_left and trial.brass==s.brass)
				assert(not trial.drive and trial.lens_cam==(gear[1]==2))
				trial.advance_offline(selector.fit-.002)
				assert(trial.north[i]==2 and not trial.lens_cam and trial.couplings[4]==1)
				trial.advance_offline(.004)
				assert(trial.north[i]==3)
				cases += 1
	assert(cases>=7)
	print("Lens forecasts checked ",cases)

func _initialize():
	check_lens_cam()
	check_tower_cam()
	check_mint_weights()
	check_mint_weights(true)
	check_foundry_choice()
	check_latches()
	check_planned_towers()
	check_relays()
	check_relays(true)
	check_lenses()
	check_restarts()
	check_alignment()
	check_previews()
	check_workshops()
	run([0,1,3,5,7,2,4,6,8,9])
	run([0,2,4,6,8,1,3,5,7,9])
	run([0,2,4,6,8,1,3,5,7,9],false,true)
	check_governor()
	run([0,1,3,2,4,5,6,7,8,9],true)
	print("PASS: Northreach")
	quit()

func check_workshops():
	var s := State.new()
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings.fill(1)
	s.north[0] = 3
	var baseline := s.yield_per_turn()
	var idle := s.drag()
	s.north[2] = 2
	var installed := s.drag()-idle
	assert(installed>0 and s.yield_per_turn()==baseline)
	s.north[2] = 3
	var slow := s.yield_per_turn()-baseline
	assert(is_equal_approx(slow,baseline*0.25))
	s.couplings[4] = 2
	var shift := s.gearing(2)/s.gearing(1)
	assert(is_equal_approx(s.drag()-idle,installed*shift**2))
	assert(is_equal_approx(s.yield_per_turn()-baseline,slow*shift))
	assert(s.rate()==0)
	s.advance(120)
	assert(s.rate()>0)
	var held := s.stall_torque()
	s.north[1] = 3
	assert(s.stall_torque()==held+4)
	print("PASS: workshop drag, torque and mint yield on both ratios")

# Test both possible shifts without changing the source save. Put the
# real integrator at each predicted equilibrium and let it run one tick.
func check_previews():
	var s := State.new()
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings.fill(1)
	s.reserve = s.CAPACITY
	var tested := 0
	var stalls := 0
	for i in s.north.size():
		s.north_site = i
		for stage in 3:
			s.north[i] = stage
			for fraction in [0.25,0.75]:
				s.north_left = N.work(s,i)*fraction
				for fast in [true,false]:
					s.drive = fast
					for old in [1,2]:
						s.couplings[4] = old
						for slot in [1,2]:
							var option := N.forecast(s,slot)
							assert(s.reserve==s.CAPACITY and s.couplings[4]==old)
							var trial = s.simulation_copy()
							trial.couplings[4] = slot
							trial.reserve = 0
							var ratio: float = trial.ratio(fast)*trial.gearing(slot)
							assert(is_equal_approx(option.x,trial.stall_torque()/ratio))
							trial.speed = option.y*TAU/60/ratio
							trial.advance(1.0/60)
							assert(absf(trial.speed*ratio*60/TAU-option.y)<0.00001)
							if option.y==0: stalls += 1
							tested += 1
		s.north[i] = 3
	assert(stalls>0 and stalls<tested)
	print("Gear previews | ",tested," equilibria | ",stalls," stalls")

# Take the eastern route before installing any of the western presses.
# The Vault needs both shifts in Speed + Overdrive. Test every earlier
# cam too, including equality at the torque limit and spring expiry.
func check_restarts():
	var s := State.new()
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings.fill(1)
	s.brass = 10000000
	var counts := [0,0,0,0]
	var gaps = preload("res://playtest_gaps.gd").new()
	for i in [0,2,4,8,6,1,3,7,5,9]:
		for stage in 3:
			assert(N.start(s,i))
			for fraction in [0.75,0.25]:
				s.north_left = N.work(s,i)*fraction
				for fast in [false,true]:
					s.drive = fast
					for slot in [1,2]:
						s.couplings[4] = slot
						var plan := N.recovery(s)
						counts[plan] += 1
						var stopped := plan!=N.Shift.NONE
						assert(stopped==(s.steady_speed(fast)==0))
						assert(gaps.context(s).begins_with("Stalled")==stopped)
						var trial = s.simulation_copy()
						if plan==N.Shift.BOTH:
							assert(trial.steady_speed(false)==0)
							assert(N.forecast(trial,1).y==0)
							assert(N.advice(trial).ends_with("X for Torque, then 1 for Reduction"))
							trial.shift(false)
							assert(N.recovery(trial)==N.Shift.REDUCTION)
						if plan in [N.Shift.BOTH,N.Shift.REDUCTION]: trial.couplings[4] = 1
						if plan in [N.Shift.BOTH,N.Shift.TORQUE]: trial.shift(false)
						trial.advance(0.5)
						assert(trial.north_left<s.north_left and N.recovery(trial)==N.Shift.NONE)
						trial = s.simulation_copy()
						trial.reserve = trial.CAPACITY
						assert(N.recovery(trial)==plan)
						assert(N.stalled(trial)==(trial.steady_speed(fast)==0))
			s.north[i] += 1
			s.north_site = -1
			s.north_left = 0
	assert(counts.min()>0)
	print("Northern recovery | no change, reduction, torque, both ",counts)

# Approach the relay at equilibrium, then compare the fully loaded
# trajectory with one large offline tick and three interactive rates.
func check_relays(early_rim := false):
	var cases := 0
	var peak := 0.
	var sites := 3 if early_rim else N.NAMES.size()
	for i in sites:
		for fast in [false,true]:
			for slot in [1,2]:
				var s := State.new()
				s.levels = [3,2,3,1]
				s.projects = [3,3,4,4,4]
				s.couplings = [1,1,1,1,slot]
				s.north.fill(3)
				s.north[i] = 2 if early_rim else 0
				s.drive = fast
				s.brass = 1000000
				assert(N.start(s,i))
				var ratio := s.ratio(fast)*s.gearing(slot)
				var before := s.steady_speed(fast)
				var span := .1*before*ratio
				var pickup := N.work(s,i)*.25 if early_rim else N.relay_angle(i)
				var travel := pickup-span
				s.shafts[4] = travel
				s.north_left = N.work(s,i)-travel
				s.speed = before
				assert(N.force(s,i)==(3. if early_rim else 1.) and not N.engaged(s,i))
				var offline = s.simulation_copy()
				offline.advance_offline(.6)
				for hz in [30,60,120]:
					var step = s.simulation_copy()
					for k in hz/10:
						assert(not N.engaged(step,i))
						step.advance(1./hz)
					assert(N.engaged(step,i) and N.force(step,i)==(6. if early_rim else 4.))
					assert(absf(step.shafts[4]-pickup)<1e-8)
					assert(absf(step.speed-before)<1e-8)
					var after: float = step.steady_speed(fast)
					assert(after>0 and after<before)
					for k in hz/2:
						var previous: float = step.speed
						step.advance(1./hz)
						assert(step.speed<=previous and step.speed>=after-1e-8)
					assert(step.speed<before)
					peak = maxf(peak,absf(step.shafts[4]-offline.shafts[4]))
					assert(absf(step.brass-offline.brass)<.001)
					cases += 1
	assert(peak<1e-7 and cases==sites*12)
	print("PASS: ", "early rim loads" if early_rim else "relay loads"," | ",cases," trajectories | peak shaft drift ",peak)

# An unpaid tower has a live approach train but no seated workshop.
func check_planned_towers():
	var count := 0
	for i in 10:
		var s := State.new()
		s.levels = [3,2,3,1]
		s.projects = [3,3,4,4,4]
		s.couplings.fill(1)
		s.north.fill(3)
		s.north[i] = 1
		s.speed = 1.
		assert(N.start(s,i) and not s.north_left and N.can_push(s))
		var disconnected = s.simulation_copy()
		disconnected.couplings[4] = 0
		disconnected.advance(.1,0,false,2.)
		assert(disconnected.hand_work==0 and disconnected.shafts[4]==0)
		for slot in [1,2]:
			s.couplings[4] = slot
			for hz in [30,60,120,240]:
				var trial = s.simulation_copy()
				var dt: float = 1./hz
				trial.advance(dt,0,false,.00001)
				assert(absf(trial.hand_work-.00001*s.HAND_TORQUE)<1e-9)
				assert(trial.north_seats.is_empty() and trial.north_left==0)
				trial.advance(dt,0,false,500.)
				assert(trial.hand_work>0 and trial.hand_work<=6*dt*s.HAND_HUB_SPEED+1e-9)
				trial.advance(dt)
				assert(trial.hand_work==0)
				# Pay within the first half-stroke and seat at the next tooth.
				trial.brass = N.price(trial,i)-.01
				var before: float = trial.shafts[4]
				trial.advance(dt,0,false,dt*4)
				assert(trial.north_left>0 and trial.north_seats.has(i*3+1))
				assert(trial.hand_work>0 and trial.hand_work<=s.HAND_TORQUE*dt*4+1e-8)
				var engage: float = absf(trial.north_seats[i*3+1])
				assert(engage>before and engage-before<=N.PITCH+.0001)
				assert(absf(trial.north_left-N.work(trial,i)+trial.shafts[4]-engage)<1e-7)
				count += 1
		s.north[i] = 0
		assert(not N.can_push(s))
		s.north[i] = 2
		assert(not N.can_push(s))
	print("PASS: ",count," planned tower handoffs")

# Start with no brass and the original Meridian set. No wind or grants.
# Spend the first link earning a counterweight, then move the race again.
func check_foundry_choice():
	var start := State.new()
	start.levels = [3,2,3,1]
	start.projects = [3,3,4,4,4]
	start.couplings = [1,1,1,1,1]
	start.bearing_site = 5
	for i in [0,1,2]:
		for stage in 3:
			start.advance(1.5)
			assert(N.start(start,i))
			assert(is_finite(start.north_elapsed()))
	var times := []
	for path in [[1,1],[2,2],[2,1]]:
		var s = start.simulation_copy()
		var elapsed := 0.
		for stage in 2:
			s.advance(1.5)
			if path[stage]!=s.bearing_site: assert(s.fit_race(path[stage]))
			var weight: bool = N.can_balance(s,3) and s.brass>=N.price(s,3)+N.weight_price(s,3)
			assert(weight==(stage==1 and path[0]==2))
			assert(N.start(s,3,weight))
			elapsed += 1.5+s.north_elapsed()
		assert(is_finite(elapsed) and s.north[3]==2)
		times.append(elapsed)
	assert(times[2]<times[1] and times[1]<times[0])
	print("Foundry link and tower | Forge, Mint, Mint then Forge ",times)

func check_mint_weights(fast := false):
	var source := State.new()
	source.levels = [3,2,3,1]
	source.projects = [3,3,4,4,4]
	source.couplings = [1,1,1,1,1]
	source.north = [3,3,3,1,2,0,0,0,0,0]
	source.brass = 1000000
	source.primed = 3
	source.burnished[2] = 63
	for i in [3,4]:
		var times := []
		var plain := []
		for cutter in [1,2]:
			var s = source.simulation_copy()
			assert(N.cut_die(s,cutter))
			s.shift(fast)
			s.couplings[4] = 2 if fast else 1
			assert(not N.tooled(s,2))
			s.advance_offline(120)
			assert(N.tooled(s,3-cutter))
			plain.append(s.lift_quote(i,false).seconds)
			var quoted: float = s.lift_quote(i,true).seconds
			assert(N.start(s,i,true))
			assert(N.minted(s,i)==(cutter==1))
			if i==3: assert(N.force(s,i)==(2. if cutter==1 else 5.))
			else: assert(N.pickup_load(s,i)==(4. if cutter==1 else 9.))
			var saved := ConfigFile.new()
			for field in s.SAVE_KEYS: saved.set_value("town",field,s.get(field))
			var loaded := State.new()
			loaded.restore_config(saved,0.)
			assert(loaded.minted_weights==s.minted_weights)
			var elapsed := loaded.north_elapsed()
			assert(is_equal_approx(elapsed,quoted))
			times.append(elapsed)
			assert(N.cut_die(loaded,3-cutter))
			loaded.advance_offline(120)
			assert(N.minted(loaded,i)==(cutter==1))
			loaded.rewind()
			assert(loaded.minted_weights==0)
		assert(times[0]<times[1])
		if not fast: assert(plain[1]<plain[0])
		print("Standard ",N.NAMES[i]," with Mint dies / Forge seats ",plain)
		print("Weighted ",N.NAMES[i]," with Mint dies / Forge seats ",times)
