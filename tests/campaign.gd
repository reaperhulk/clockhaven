extends SceneTree
const State = preload("res://kingdom.gd")

# Use the same commands and shaft integrator as the game. No cash injections.
const DIRECT = [0,0,1,0,1,4,4,4,2,2,2,5,5,5,3,6,6,6,6,7,7,7,7,8,8,8,8]
const TRADE = [0,0,1,0,1,0,1,0,1,1,4,4,4,2,2,2,2,2,5,5,5,3,7,7,7,7,6,6,6,6,8,8,8,8]

static func campaign(route: Array, cadence: int, assist: bool, s = State.new(), savings := false, bearings := false, cam := -1, cargo := false, forge := 0, bank := -1) -> int:
	var elapsed := 0
	var next_wind := 0
	var fitted := false
	for step in route.size():
		var task: int = route[step]
		var budget := 0
		var paid := false
		while elapsed < 1800:
			if forge and s.early_press():
				if not s.bridge_gears:
					if not s.strike_at: s.load_sector()
				elif forge==s.WINDMILL_CLUTCH and s.clutch_available(0):
					if not s.clutch_fitted(): assert(s.fit_bridge_gear(0,forge))
				elif not s.bridge_gears[0]: assert(s.fit_bridge_gear(0,4 if forge==s.WINDMILL_CLUTCH else forge))
			if elapsed >= next_wind and (not paid or assist):
				s.wind()
				next_wind = elapsed+(1 if elapsed<5 else cadence)
			if not paid:
				paid = s.buy(task) if task<4 else s.invest(task-3,s.projects[task-4])
				if paid and savings and step+1<route.size():
					var next: int = route[step+1]
					if next>=4:
						budget = s.PROJECT_COSTS[next-4][s.projects[next-4]+int(next==task)]
					else:
						var plan = s.simulation_copy()
						if next==task: plan.levels[next] += 1
						budget = plan.cost(next)
			if paid and bearings and task>=6 and s.bearing_site!=task-3 and (s.bearing_site or s.brass>=s.race_price()):
				assert(s.fit_race(task-3))
			if cargo and paid and task>=6: s.airlift(task-3)
			if (cam>=0 or bank>=0) and not fitted and s.levels[1]:
				fitted = true
				if bank>=0: assert(s.set_bank(bank))
				elif cam: assert(s.set_press_cam(cam))
				else: s.twin_press = true
			if savings and s.levels[0]: s.twin_press = not paid or s.brass<budget
			s.advance(1.0)
			elapsed += 1
			if paid and s.jobs.is_empty(): break
		assert(paid and s.jobs.is_empty() and s.brass >= 0)
	assert((route.back()==3 or s.complete(5)) and s.levels[3])
	return elapsed

func lift(fast: bool, heavy: bool) -> float:
	var s := State.new()
	s.levels = [3,2,0,0] if heavy else [1,0,0,0]
	s.brass = 5000
	s.shift(fast)
	if heavy:
		s.projects[0] = 3
		assert(s.buy(2))
	else:
		assert(s.buy(0))
	s.advance(3.0)
	return s.progress(2 if heavy else 0)

func transmission():
	assert(lift(true,false)>lift(false,false))
	assert(lift(true,true)<lift(false,true))
	var a := State.new()
	var b := State.new()
	for s in [a,b]:
		s.brass = 500
		s.levels = [2,0,0,0]
		assert(s.buy(0) and s.buy(1))
		assert(not s.buy(0) and not s.buy(1))
		s.advance(2.0)
		s.shift(true)
		s.wind()
	# One offline jump must reproduce two completion events and a change in load.
	a.advance(36)
	for i in 2160: b.advance(1.0/60)
	assert(a.levels == [3,1,0,0] and a.levels == b.levels)
	assert(a.jobs.is_empty() and b.jobs.is_empty())
	assert(absf(a.brass-b.brass)<0.00001)
	assert(absf(a.output_angle-b.output_angle)<0.00001)

# Rapid tapping used to pay on every input and could finish in five minutes.
func hammer(hz: int) -> float:
	var s := State.new()
	var ticks := 0
	for id in DIRECT:
		var paid := false
		while not paid or not s.jobs.is_empty():
			s.wind()
			s.advance(1.0/hz)
			ticks += 1
			assert(ticks < 1300*hz)
			if not paid:
				paid = s.buy(id) if id<4 else s.invest(id-3,s.projects[id-4])
	return float(ticks)/hz

func orders():
	var a := State.new()
	var b := State.new()
	for s in [a,b]:
		assert(not s.stage(1,1))
		s.levels = [3,2,0,0]
		assert(s.stage(1,1) and s.stage(1,2))
		assert(s.order_price()==175 and s.brass==0)
		s.cancel_order()
		s.wind()
		s.advance(1)
		assert(not s.order and s.jobs.is_empty())
		assert(s.hoist_speed(1,2)>s.hoist_speed(1,1))
		assert(s.stage(1,2))
		assert(is_equal_approx(s.turn_rim(1,2.0),2.0))
	# Resolve the purchase inside the tick, with a spring running out
	# and the new lift completing before a single offline jump ends.
	a.advance(75)
	for i in 4500: b.advance(1.0/60)
	assert(a.projects==b.projects and a.projects[0]==1 and not a.order)
	assert(absf(a.brass-b.brass)<0.00001)
	assert(absf(a.turns[0][1]-b.turns[0][1])<0.00001)
	a.projects[0]=2
	assert(a.hoist_speed(1,1)>a.hoist_speed(1,2))
	a.projects[0]=3
	assert(a.wind() and a.reserve==4)
	a.levels = [5,5,5,1]
	a.projects = [3,3,4,4,4]
	a.rewind()
	assert(a.work_factor()<1 and not a.order and not a.turns[0][1])

func staged_lift(region: int, step: int, mode: int) -> float:
	var s := State.new()
	s.levels = [3,2,0,0] if region==1 else ([3,2,1,0] if region==2 else [3,2,3,1])
	s.projects = [3,3,4,4,0] if region==5 else [0,0,0,0,0]
	s.projects[region-1] = step
	s.brass = 1000000
	var first := 1 if s.hoist_speed(region,1)>s.hoist_speed(region,2) else 2
	var id := region+3
	assert(s.invest(region,step,mode if mode else first))
	var forecast = s.compare_pairs(region).paths[0][first-1]
	if not mode: check_cam(s,region,first,forecast)
	var ticks := 0
	var changed := false
	while s.jobs.has(id):
		s.advance(1.0/60)
		ticks += 1
		assert(ticks<120*60)
		if s.phase_index(id)==1 and not changed:
			changed = true
			var spec: Array = s.LIFTS[region-1][step]
			assert(absf(s.progress(id)-spec[2])<0.01)
			assert(s.hoist_speed(region,3-first)>s.hoist_speed(region,first))
			if not mode:
				var angle: float = s.shafts[region-1]
				var balance := s.brass
				assert(s.fit(region,3-first))
				assert(s.shafts[region-1]==angle and s.brass==balance)
	assert(changed)
	if not mode:
		print("Chime ",region,"/",step," from ",first," saves ",forecast.finish-forecast.change_finish," error ",absf(float(ticks)/60-forecast.change_finish))
		assert(absf(float(ticks)/60-forecast.change_finish)<0.05)
	return float(ticks)/60

# Compare a scheduled shift to manually selecting the new pair at the
# exact cam angle. A single offline stroke must split at the same tooth.
func check_cam(s, region: int, first: int, path):
	var k := region-1
	var id := region+3
	var trial = s.simulation_copy()
	var next := 3-first
	assert(trial.toggle_cam(region) and trial.cam_slot(region)==next)
	var armed = trial.compare_pairs(region).paths[0][first-1]
	assert(absf(armed.finish-path.change_finish)<0.00001)
	assert(absf(armed.change_finish-path.finish)<0.00001)
	var manual = s.simulation_copy()
	manual.advance(path.seconds+1e-8)
	assert(manual.fit(region,next))
	manual.advance(0.125)
	var offline = trial.simulation_copy()
	offline.advance_offline(path.seconds+0.125)
	trial.advance(path.seconds-0.001)
	assert(trial.couplings[k]==first and trial.cam_slot(region)==next)
	trial.advance(0.126)
	for actual in [trial,offline]:
		assert(actual.couplings[k]==next and not actual.cam_slot(region))
		assert(not actual.toggle_cam(region))
		assert(absf(actual.brass-manual.brass)<0.0001)
		assert(absf(actual.speed-manual.speed)<0.000001)
		assert(absf(actual.shafts[k]-manual.shafts[k])<0.000001)
		for i in 2: assert(absf(actual.turns[k][i]-manual.turns[k][i])<0.000001)
		actual.advance(path.change_finish-path.seconds-0.126)
		assert(actual.jobs.has(id))
		actual.advance(0.002)
		assert(not actual.jobs.has(id))
	var held = s.simulation_copy()
	assert(held.toggle_cam(region))
	held.grip_rim(region)
	assert(absf(held.compare_pairs(region).paths[0][first-1].finish-path.change_finish)<0.00001)
	var stroke: float = held.jobs[id].left-held.jobs[id].handoff
	held._hand_travel(region,stroke,stroke)
	assert(held.couplings[k]==next and held.cam_slot(region)==0)
	assert(held.turns[k][next-1]==s.turns[k][next-1])
	assert(absf(held.shafts[k]-s.shafts[k]-stroke)<0.000001)
	for manual_action in [0,1,2]:
		var reset = s.simulation_copy()
		assert(reset.toggle_cam(region))
		if manual_action==0: assert(reset.uncouple(region))
		if manual_action==1: assert(reset.fit(region,next))
		if manual_action==2: assert(reset.toggle_cam(region))
		assert(not reset.cam_slot(region))

# The remaining lift mints fewer pieces when the drum speeds up.
# Cross the funding boundary of the neighboring trade fleet by one brass.
func check_cam_budget():
	var s := State.new()
	s.levels = [2,2,3,1]
	s.projects = [3,3,2,3,0]
	s.brass = s.PROJECT_COSTS[2][2]
	assert(s.invest(3,2,1) and s.toggle_cam(3))
	var live = s.simulation_copy()
	var end: float = live.compare_pairs(3).paths[0][0].finish
	assert(is_finite(end))
	live.advance(end)
	var shortfall: float = s.PROJECT_COSTS[3][3]-live.brass
	assert(shortfall>1)
	s.brass = shortfall-1
	assert(not s.can_fund_in_parallel(4))
	s.brass += 2
	assert(s.can_fund_in_parallel(4))
	assert(s.stage(4,1))
	s.advance(end-0.0001)
	assert(s.jobs.has(6) and s.jobs.has(7))

func cam_tests():
	check_cam_budget()
	for pair in [[1,2],[2,1],[3,2],[4,3],[5,1],[5,3]]:
		var fixed := minf(staged_lift(pair[0],pair[1],1),staged_lift(pair[0],pair[1],2))
		var active := staged_lift(pair[0],pair[1],0)
		print(State.PROJECTS[pair[0]-1][pair[1]]," | best fixed %.2f | shifting %.2f" % [fixed,active])
		assert(active<fixed)
	var a := State.new()
	var b := State.new()
	for s in [a,b]:
		s.levels = [3,2,3,1]
		s.projects = [2,1,2,0,0]
		s.brass = 20000
		for i in [1,2,3]: assert(s.invest(i,s.projects[i-1],1))
		s.wind()
		s.advance(1.1)
		assert(s.uncouple(2))
	a.advance(18)
	for i in 1080: b.advance(1.0/60)
	for s in [a,b]:
		assert(s.fit(2,2))
		s.shift(true)
	a.advance(150)
	for i in 4500: b.advance(1.0/30)
	print("Concurrent overload ",a.speed," ",a.gravity()," ",a.jobs.keys())
	assert(a.overloaded() and a.speed<0.000001 and b.speed<0.000001)
	a.shift(false)
	b.shift(false)
	a.advance(150)
	for i in 4500: b.advance(1.0/30)
	assert(a.jobs.is_empty() and a.projects==[3,2,3,0,0] and b.projects==a.projects)
	assert(absf(a.brass-b.brass)<1e-6 and absf(a.speed-b.speed)<1e-7)
	for i in 3: assert(absf(a.shafts[i]-b.shafts[i])<1e-6)

func timing_tests():
	for slot in [1,2]:
		var s := State.new()
		s.levels = [3,2,3,1]
		s.projects = [2,1,2,0,0]
		s.brass = 20000
		assert(s.invest(2,1,1))
		s.advance(2.4)
		assert(s.wind())
		var initial := s.stage_seconds(1,slot)
		assert(s.invest(1,2,slot))
		assert(is_equal_approx(initial,s.stage_seconds(1,slot)))
		s.advance(0.3)
		assert(s.uncouple(1))
		assert(s.lift_rpm(4)==0)
		s.brass = s.PROJECT_COSTS[3][0]-20
		assert(s.stage(4,2))
		var snapshot := []
		for key in s.SAVE_KEYS: snapshot.append(s.get(key))
		var before := var_to_bytes(snapshot)
		var quote := s.stage_quote(1,slot)
		var after := []
		for key in s.SAVE_KEYS: after.append(s.get(key))
		assert(before==var_to_bytes(after))
		assert(s.fit(1,slot))
		var elapsed := 0.0
		var dt := 1.0/120
		for phase in 2:
			var gross := 0.0
			assert(s.phase_index(4)==phase)
			while s.jobs.has(4) and s.phase_index(4)==phase:
				var angle: float = s.shafts[0]
				var first := s.lift_rpm(4)
				gross += s.advance(dt)
				var last := s.lift_rpm(4)
				var measured: float = (s.shafts[0]-angle)*60/(TAU*dt)
				assert(absf(measured-(first+last)*0.5)<0.1)
				elapsed += dt
				assert(elapsed<100)
			assert(elapsed>=quote.seconds-1e-7 and elapsed<=quote.seconds+dt)
			assert(gross>=quote.minted-1e-6 and gross-quote.minted<=s.rate()*dt*1.01)
			if phase==0:
				assert(s.reserve==0 and not s.order)
				quote = s.stage_quote(1,3-slot)
				assert(s.fit(1,3-slot))
				elapsed = 0
	print("PASS: stage forecasts within one 120 Hz tick through spring expiry, auto-funding and competing loads")

# Choose consecutive projects on the same route with identical assistance.
# Record saving time separately so an earlier finish for the current lift
# cannot hide a longer wait for the next purchase.
func stage_route(quick: bool, manual := false, scheduled := false):
	var s := State.new()
	var elapsed := 0
	var saving := 0
	var longest := 0
	var longest_name := ""
	var waiting := {}
	for i in 6:
		s.wind()
		s.advance(1)
		elapsed += 1
	for id in DIRECT:
		var start := elapsed
		var price: int = s.cost(id) if id<4 else s.PROJECT_COSTS[id-4][s.projects[id-4]]
		var region: int = id-3
		var title := s.job_name(id)
		if manual and id<4 and s.brass<price:
			assert(s.plan_workshop(id))
			if s.can_seat(id): s.seat(id,TAU)
		if manual and region>0 and s.brass<price:
			assert(s.stage(region,1))
			s.turn_rim(region,TAU*2)
		while not s.jobs.has(id) and s.brass<price:
			if elapsed%5==0: s.wind()
			s.advance(1)
			elapsed += 1
			assert(elapsed<1500)
		if elapsed-start>longest:
			longest_name = title
			longest = elapsed-start
		waiting[title] = waiting.get(title,0)+elapsed-start
		saving += elapsed-start
		if s.jobs.has(id):
			assert(manual and (id<4 or s.progress(id)>=s.HAND_LIMIT-1e-7))
		elif id<4:
			assert(s.buy(id))
		else:
			var low := s.stage_quote(region,1)
			var high := s.stage_quote(region,2)
			assert(low.minted>high.minted and high.minted>0)
			assert(s.invest(region,s.projects[id-4],2 if quick and high.seconds<low.seconds else 1))
		if scheduled and s.can_set_cam(region):
			var path = s.compare_pairs(region).paths[0][s.couplings[region-1]-1]
			if path.change_finish<path.finish: assert(s.toggle_cam(region))
		while s.jobs.has(id):
			if elapsed%5==0: s.wind()
			var phase := s.phase_index(id)
			s.advance(1)
			elapsed += 1
			assert(elapsed<1500)
			if manual and id==8 and s.hand_start(region)>0 and phase==0:
				assert(s.uncouple(region))
				for second in 5:
					s.turn_rim(region,2.0)
					s.advance(1)
					elapsed += 1
				assert(is_equal_approx(s.progress(id),0.75))
				assert(s.fit(region,1))
			if quick and not scheduled and phase==0 and s.phase_index(id)==1:
				assert(s.fit(region,1 if s.stage_seconds(region,1)<s.stage_seconds(region,2) else 2))
	assert(s.complete(5))
	if not quick and not manual: print("Saving seconds by project ",JSON.stringify(waiting))
	print("Route %s | %ds total | %ds saving | longest wait %ds at %s" % ["timed shifts" if scheduled else "hand lift" if manual else ("quick stages" if quick else "reduction"),elapsed,saving,longest,longest_name])

# Audit purchase quotes at every workshop level with either main pair.
# No temporary load or spring boost can mask a loss in steady production.
func check_upgrades():
	var s := State.new()
	var count := 0
	var smallest := INF
	for mill in range(1,6):
		for works in range(6):
			for sky in range(6 if works>=2 or (mill>=4 and works==1) else 1):
				for bell in range(2 if sky>=3 or (sky and works>=4) else 1):
					s.levels = [mill,works,sky,bell]
					s.projects = [3 if works>=2 or (mill>=3 and works) else 0,3 if sky else 0,0,0,0]
					for fast in [false,true]:
						s.drive = fast
						for id in 4:
							if not s.available(id): continue
							var gain := s.gain(id)
							assert(gain>0,"Lost output at %s upgrading %s, fast=%s" % [s.levels,s.NAMES[id],fast])
							if id==1: smallest = minf(smallest,gain)
							count += 1
	assert(count==1214,str(count))
	print("PASS: ",count," steady workshop quotes, minimum Brassworks gain ",smallest)

# Predict the complete lift, including the second cam, then replay it
# without a forecast stop. The two jobs can reach their cams in the
# same stroke. Their insertion order must not affect either outcome.
func check_paths():
	var checked := 0
	var worst := 0.0
	for reverse in [false,true]:
		for charge in [0.0,0.55,2.0,7.0,12.0]:
			for level in [3,4,5]:
				for other in [1,2]:
					var s := State.new()
					s.levels = [level,3,3,1]
					s.projects = [2,3,2,4,0]
					s.brass = 1000000
					s.drive = true
					for site in ([1,3] if reverse else [3,1]):
						assert(s.invest(site,2,other if site==1 else 2))
					s.reserve = charge
					var quote := s.compare_pairs(3)
					assert(quote.paths[0][1].followup.is_empty())
					assert(s.drive and s.reserve==charge and s.progress(6)==0 and s.couplings[2]==2)
					for shift in 2:
						for i in 2:
							var forecast = quote.paths[shift][i]
							var actual = s.simulation_copy()
							if shift: actual.shift(false)
							assert(actual.fit(3,i+1))
							if is_finite(forecast.finish):
								# Check the final instant after an uninterrupted run.
								assert(forecast.stop_percent==-1)
								var end: float = forecast.finish
								actual.advance(end-0.01)
								assert(actual.jobs.has(6))
								actual.advance(0.02)
								assert(not actual.jobs.has(6))
								worst = maxf(worst,end)
							else:
								actual.advance(28800)
								assert(actual.jobs.has(6) and actual.speed==0 and actual.overloaded())
								assert(forecast.stop_percent==floori(actual.progress(6)*100+0.000001))
							checked += 1
	assert(worst>90)
	print("Full lift forecasts ",checked," | longest moving lift ",worst," s")

# Replay to the actual purchase threshold, including the production
# increase from completing the district. No extra winds or other orders.
func check_followup():
	var checked := 0
	for pair in [[1,2],[2,1],[3,2],[4,3],[5,1],[5,3]]:
		var region: int = pair[0]
		var step: int = pair[1]
		for extra in [0,100,100000]:
			var s := State.new()
			s.levels = [3,2,0,0] if region==1 else ([3,2,1,0] if region==2 else [3,2,3,1])
			s.projects = [3,3,4,4,0] if region==5 else [0,0,0,0,0]
			s.projects[region-1] = step
			s.brass = s.PROJECT_COSTS[region-1][step]+extra
			var slot := 1 if s.hoist_speed(region,1)>s.hoist_speed(region,2) else 2
			assert(s.invest(region,step,slot))
			var p = s.compare_pairs(region).paths[0][slot-1]
			assert(s.brass==extra and s.planned_job()==-1 and s.progress(region+3)==0)
			if region==5 and step==3:
				assert(p.followup.is_empty() and is_inf(p.ready))
				continue
			if region==1:
				assert(p.followup=="Skyport" and p.change_finish<p.finish)
				assert(p.change_ready<p.ready-2.0)
			for change in [false,true]:
				var actual = s.simulation_copy()
				var ready: float = p.change_ready if change else p.ready
				var end: float = p.change_finish if change else p.finish
				assert(is_finite(ready) and ready>=end)
				actual.advance(p.seconds)
				assert(actual.phase_index(region+3)==1)
				if change: assert(actual.fit(region,3-slot))
				actual.advance(end-p.seconds+0.0001)
				assert(not actual.jobs.has(region+3),str(pair," ",extra," ",change," ",actual.jobs))
				var id: int = actual.followup_job(region)
				assert(actual.job_name(id)==p.followup)
				var cost: float = actual.cost(id) if id<4 else actual.PROJECT_COSTS[id-4][actual.projects[id-4]]
				if ready>end:
					actual.advance(ready-end-0.001)
					assert(actual.brass<cost)
					actual.advance(0.002)
				assert(actual.brass>=cost)
				checked += 1
	# A pending workshop can spend the next brass before this lift ends.
	# Do not propose another purchase or touch the existing order.
	var busy := State.new()
	busy.levels = [3,2,0,0]
	busy.projects[0] = 2
	busy.brass = busy.PROJECT_COSTS[0][2]
	assert(busy.invest(1,2,1) and busy.plan_workshop(0))
	var planned = busy.compare_pairs(1).paths[0][0]
	assert(planned.followup.is_empty() and is_inf(planned.ready))
	assert(busy.planned_job()==0 and busy.jobs.size()==1 and busy.brass==0)
	assert(checked==30)
	print("PASS: ",checked," next purchases with timed shifts and fixed gearing")

func check_wind_advice():
	var s := State.new()
	s.levels = [3,2,0,0]
	s.projects[0] = 2
	s.brass = 10000
	s.drive = true
	s.reserve = 0.55
	assert(s.invest(1,2,2))
	var quote := s.compare_pairs(1)
	assert(quote.winds==[0,1] and quote.paths[0][1].stop_percent==11)
	var resting = s.simulation_copy()
	resting.advance(300)
	assert(resting.speed==0 and resting.overloaded() and resting.reserve==0)
	assert(floori(resting.progress(4)*100)==11)
	assert(s.wind())
	var finish: float = s.compare_pairs(1).paths[0][1].finish
	assert(is_finite(finish))
	s.advance(finish+0.01)
	assert(s.complete(1))
	print("PASS: one wind clears the projected 11% Tower stall")

func check_roller():
	for pair in [[1,2],[4,3],[5,1]]:
		var site: int = pair[0]
		var step: int = pair[1]
		var s := State.new()
		s.levels = [3,2,3,1]
		s.projects = [3,3,4,4,0]
		s.projects[site-1] = step
		s.brass = s.PROJECT_COSTS[site-1][step]
		assert(s.invest(site,step,1) and s.toggle_cam(site))
		var batch := s.yield_per_turn()
		var path = s.compare_pairs(site).paths[0][0]
		var offline = s.simulation_copy()
		var full_bonus: float = s.jobs[site+3].handoff*s.roller_batch()/TAU
		assert(not s.roller_region())
		s.advance(path.seconds+0.01)
		assert(s.roller_region()==site and is_equal_approx(s.yield_per_turn(),batch*2))
		var before: float = s.shafts[site-1]
		var cash := s.brass
		s.advance(0.5)
		var delta: float = s.shafts[site-1]-before
		assert(is_equal_approx(s.brass-cash,delta*batch*4/(3*TAU)))
		offline.advance_offline(path.seconds+0.51)
		assert(is_equal_approx(offline.brass,s.brass))
		var paid: float = s.jobs[site+3].stamped
		assert(is_equal_approx(paid,offline.jobs[site+3].stamped))
		assert(is_equal_approx(paid,full_bonus-s.jobs[site+3].left*s.roller_batch()/TAU))
		var cfg := ConfigFile.new()
		for key in s.SAVE_KEYS: cfg.set_value("town",key,s.get(key))
		var copy := ConfigFile.new()
		assert(copy.parse(cfg.encode_to_text())==OK)
		var resumed := State.new()
		resumed.restore_config(copy,0.)
		assert(is_equal_approx(resumed.jobs[site+3].stamped,paid))
		assert(resumed.fit(site,1))
		resumed.advance(60)
		assert(is_equal_approx(resumed.finished_stamps[site+3],paid))
		s.grip_rim(site)
		assert(s.roller_region()==0 and s.yield_per_turn()==batch)
		before = s.shafts[site-1]
		s.advance(0.5)
		assert(s.shafts[site-1]==before and s.jobs[site+3].stamped==paid)
		s.release_rim(site)
		while s.jobs.has(site+3):
			var moved := 0.0
			cash = s.brass
			before = s.shafts[site-1]
			if site==1: moved = s.turn_sail(100)
			elif site==5: moved = s.turn_pinion(100,site)
			else: moved = s.turn_dial(100,site)
			if moved>0:
				delta = s.shafts[site-1]-before
				assert(is_equal_approx(s.brass-cash,delta*batch*2/(3*TAU)))
				cash = s.brass
				if site==1: assert(s.turn_sail(100)==0)
				elif site==5: assert(s.turn_pinion(100,site)==0)
				else: assert(s.turn_dial(100,site)==0)
				assert(s.brass==cash)
				break
			s.advance(0.05)
		assert(s.jobs.has(site+3))
		s.advance(60)
		assert(not s.roller_region() and not s.jobs.has(site+3))
		assert(is_equal_approx(s.finished_stamps[site+3],full_bonus))
	print("PASS: three rollers under motor and hand drive, cam timing, clutch and offline brass")

func _initialize():
	check_spare()
	check_bridge()
	check_roller()
	check_paths()
	check_wind_advice()
	check_followup()
	check_upgrades()
	stage_route(false)
	stage_route(true)
	stage_route(true,false,true)
	stage_route(false,true)
	timing_tests()
	cam_tests()
	orders()
	var repeated := State.new()
	for j in 1000: repeated.wind()
	assert(repeated.brass == 12 and repeated.buy(0))
	for j in 1000: repeated.wind()
	assert(repeated.brass == 0 and repeated.speed == 0 and repeated.reserve == repeated.CAPACITY)
	var rapid := hammer(5)
	var extreme := hammer(60)
	print("Winding stress | 5 Hz ",rapid," | 60 Hz ",extreme)
	assert(extreme > 780 and absf(rapid-extreme) < 5)
	transmission()
	check_press_cam()
	check_borrowed_die()
	check_dock_routes()
	check_press_supply()
	check_windmill_clutch()
	check_bell_routes()
	check_airlift()
	check_late_freight()
	for route in [DIRECT,TRADE]:
		var runs := []
		for cam in 4: runs.append(campaign(route,5,false,State.new(),false,false,cam))
		print("Press after Brassworks | ",route.size()," lifts | Twin / Lift / Bank / Extra ",runs)
		var tuned := []
		for step in 7:
			var trial := State.new()
			tuned.append(campaign(route,5,false,trial,false,false,-1,false,0,step))
			assert(trial.bank_stop()==step)
		assert(tuned[0]==runs[1] and tuned[4]==runs[2] and tuned[6]==runs[3])
		print("Reserve 0 to 150% | ",route.size()," lifts | ",tuned)
		assert(runs.min()>=720)
		if route==DIRECT: assert(runs[3]<runs[0] and runs[3]<runs[2])
		else: assert(runs[2]<runs[0] and runs[2]<runs[3])
	var direct := campaign(DIRECT,5,false)
	var trade := campaign(TRADE,5,false)
	var mixed := campaign(DIRECT,5,false,State.new(),true)
	var mixed_trade := campaign(TRADE,5,false,State.new(),true)
	print("Twin until next order funded | direct ",mixed," | trade ",mixed_trade)
	assert(mixed<direct and mixed_trade<trade and mixed>=720)
	var equipped := campaign(DIRECT,5,false,State.new(),false,true)
	var combined := campaign(DIRECT,5,false,State.new(),true,true)
	print("Bearings after payment | direct ",equipped," | switching ",combined)
	assert(equipped<direct and combined<mixed)
	var idle := campaign(DIRECT,1800,false)
	var active := campaign(DIRECT,3,true)
	print("Campaign seconds | direct ",direct," | trade ",trade," | hands-off ",idle," | assisted ",active)
	assert(direct in range(810,991) and trade in range(720,1000))
	assert(active < direct and idle > direct and idle < 1100)
	print("PASS: shaft load, concurrent construction, offline integration and opening campaigns")
	quit()

func check_press_cam():
	var s := State.new()
	s.levels = [2,1,0,0]
	s.brass = 27
	assert(s.set_press_cam(2) and s.buy(0) and s.twin_press)
	# Measure the switch against a fixed Twin run through the mark.
	var fixed = s.simulation_copy()
	fixed.twin_press = true
	var seconds: float = fixed._wait_for_price(27)
	assert(is_finite(seconds))
	s.advance(seconds-.001)
	assert(s.twin_press and s.brass<27)
	s.advance(.001)
	assert(not s.twin_press and absf(s.brass-27)<1e-6)
	assert(is_equal_approx(s.output_angle,fixed.output_angle) and is_equal_approx(s.speed,fixed.speed))
	var cfg := ConfigFile.new()
	for key in s.SAVE_KEYS: cfg.set_value("town",key,s.get(key))
	var loaded := State.new()
	var disk := ConfigFile.new()
	assert(disk.parse(cfg.encode_to_text())==OK)
	loaded.restore_config(disk,0.)
	assert(loaded.press_cam==2 and not loaded.twin_press)
	loaded.advance_offline(10)
	for j in 600: s.advance(1./60.)
	assert(s.twin_press and not s.jobs and is_equal_approx(s.brass,loaded.brass))
	cfg.erase_section_key("town","press_cam")
	loaded.restore_config(cfg,0.)
	assert(not loaded.press_cam and not loaded.twin_press)
	s.levels[3] = 1
	s.rewind()
	assert(not s.press_cam and not s.twin_press)
	# Competing lifts, a queued order, northern work and a change of load
	# all need the same stops in the offline and interactive solvers.
	for row in 4:
		for cam in range(1,4):
			s = State.new()
			s.levels = [3,2,3,1]
			s.projects = [3,3,0,0,0]
			assert(s.set_press_cam(cam))
			match row:
				0:
					s.brass = s.cost(0)+s.cost(1)
					assert(s.buy(0) and s.buy(1))
					assert(s.press_cost()==maxi(s.cost(0),s.cost(1)))
				1:
					assert(s.stage(3,1))
				2:
					s.projects[2] = 2
					s.brass = s.PROJECT_COSTS[2][2]
					assert(s.invest(3,2))
				3:
					s.projects = [3,3,4,4,4]
					s.couplings = [1,1,1,1,1]
					assert(s.North.start(s,0))
			s.wind()
			var bulk = s.simulation_copy()
			bulk.advance_offline(150.)
			for j in 1500: s.advance(.1)
			assert(s.twin_press and bulk.twin_press and s.jobs.is_empty() and s.north_site<0)
			assert(absf(s.brass-bulk.brass)<1e-4 and absf(s.output_angle-bulk.output_angle)<1e-6)
	print("PASS: press cam payment, cancellation, save and 12 offline paths")

func check_dock_routes():
	# Identical openings up through the windmill. Keep the extra mill
	# or press through the Eternal Sun, even after the carrier sails.
	var start := DIRECT.slice(0,4)+[4,4,4]
	for cam in [-1,0,1,2,3]:
		var times := []
		for site in 2:
			var s := State.new()
			var elapsed := campaign(start+[site]+DIRECT.slice(8),5,false,s,false,false,cam)
			assert(elapsed>=720 and elapsed<1100)
			times.append(elapsed)
			assert(s.levels[0]==4-site and s.levels[1]==1+site)
		print("Skyport supply | cam ",cam," | mill / press ",times)
		# Play both orders with the same transferable bearing policy.
		# Restoring the missing workshop after launch flips the winner.
		var paths := []
		for site in 2:
			var at_dock := start+[site,2]
			for other in [[],[1-site]]:
				var route: Array = at_dock+other+DIRECT.slice(9)
				var town := State.new()
				paths.append(campaign(route,5,false,town,false,true,cam))
				assert(town.jack_loan==(site==0 and other.is_empty()))
				if town.jack_loan:
					assert(town.complete(5) and town.bearing_site==5)
					town.north[1] = 3
					town.north[2] = 3
					var cash: float = town.brass
					assert(town.fit_race(1) and town.fit_race(2) and town.return_race())
					assert(not town.bearing_site and not town.jack_loan and town.brass==cash)
		print("Skyport to Sun | cam ",cam," | mill, mill + press, press, press + mill ",paths)
		assert(paths[0]<paths[2] and paths[3]<paths[1])

func check_bell_routes():
	var s := State.new()
	s.levels = [3,3,1,0]
	s.projects = [3,2,0,0,0]
	s.brass = 10000
	assert(not s.available(3) and not s.bell_routes())
	s.projects[1] = 3
	assert(s.bell_routes() and s.return_site()==1 and not s.available(3))
	assert(s.buy(1) and not s.available(3))
	s.advance_offline(100)
	assert(s.available(3) and not s.deployment_ready(0) and s.return_site()==3)
	assert(s.buy(3))
	var cfg := ConfigFile.new()
	for key in s.SAVE_KEYS: cfg.set_value("town",key,s.get(key))
	var loaded := State.new()
	loaded.restore_config(cfg,0.)
	loaded.advance_offline(100)
	assert(loaded.region_open(3) and loaded.region_open(4) and not loaded.deployment_ready(0))
	loaded.brass = 0
	assert(loaded.fit_race(4) and loaded.fit_race(3) and loaded.brass==0)
	assert(not loaded.fit_race(3) and not loaded.fit_race(5))
	# The two extra press lifts can replace the last Skyport lift.
	# Compare exactly the same winding, die and bearing policy.
	var cast := DIRECT.slice(0,8)+[1,1,2,2]+DIRECT.slice(11)
	for cam in [-1,0]:
		var air := campaign(DIRECT,5,false,State.new(),false,true,cam)
		var foundry := State.new()
		var local := campaign(cast,5,false,foundry,false,true,cam)
		print("Bell supply | cam ",cam," | air ",air," | cast ",local)
		assert(foundry.bearing_site==5 and not foundry.deployment_ready(0))
		assert(local>=720 and (local>air if cam<0 else local<air))

func check_airlift():
	var rescued := 0
	for pair in [[3,2],[4,3],[5,1],[5,3]]:
		for fast in [false,true]:
			for slot in [1,2]:
				var s := State.new()
				var region: int = pair[0]
				var id := region+3
				s.levels = [3,2,3,1]
				s.projects = [3,3,0,0,0] if region<5 else [3,3,4,4,0]
				s.projects[region-1] = pair[1]
				s.brass = 200000
				s.shift(fast)
				assert(s.invest(region,pair[1],slot))
				var cost := s.airlift_cost(region)
				assert(cost*5==s.lift_price(id))
				s.levels[2] = 2
				assert(not s.airlift(region))
				s.levels[2] = 3
				s.brass = cost-1
				assert(not s.airlift(region))
				s.brass = cost
				var before := s.lift_path(s.simulation_copy(),id)
				if not is_finite(before.finish):
					s.advance(100)
					assert(s.overloaded() and s.speed==0)
					rescued += 1
				var force := s.peak_weight(id)
				var friction := s.drag()
				var angle := s.output_angle
				var speed := s.speed
				var cash := s.brass
				assert(s.airlift(region) and not s.airlift(region))
				assert(s.brass==cash-cost and s.speed==speed and s.output_angle==angle)
				assert(s.peak_weight(id)==force and s.drag()==friction)
				var contact = s.simulation_copy()
				contact.advance(s.FLIGHT_TIME-.01)
				assert(contact.peak_weight(id)==force and contact.jobs[id].has("flight"))
				if not is_finite(before.finish): assert(contact.speed==0 and contact.output_angle==angle)
				contact.advance(.01)
				assert(contact.peak_weight(id)==force*.5 and not contact.overloaded())
				assert(contact.drag()==friction)
				assert(s.lift_torque(id,false)==s.lift_weight(id))
				var finish := s.lift_path(s.simulation_copy(),id).finish
				assert(is_finite(finish) and finish<before.finish)
				var cfg := ConfigFile.new()
				for key in s.SAVE_KEYS: cfg.set_value("town",key,s.get(key))
				var disk := ConfigFile.new()
				assert(disk.parse(cfg.encode_to_text())==OK)
				var restored := State.new()
				restored.restore_config(disk,0.)
				assert(not restored.airlift(region) and restored.peak_weight(id)==force)
				restored.advance_offline(finish+.01)
				for tick in ceili(finish*10)-1: s.advance(.1)
				assert(s.jobs.has(id))
				s.advance(finish+.01-(ceili(finish*10)-1)*.1)
				assert(not s.jobs and not restored.jobs and not s.airlift(region))
				assert(is_equal_approx(s.brass,restored.brass) and is_equal_approx(s.output_angle,restored.output_angle))
	assert(rescued==2)
	for mode in [-1,0]:
		var base := State.new()
		var carried := State.new()
		var plain := campaign(DIRECT,5,false,base,false,true,mode)
		var shipped := campaign(DIRECT,5,false,carried,false,true,mode,true)
		print("Counterweights | press ",mode," | regular ",plain," | shipping ",shipped)
		assert(carried.brass<base.brass and (shipped<plain if mode==0 else shipped>plain))
	print("PASS: 16 airlift paths, including two stalled restarts")

func check_late_freight():
	# A player can wind or change gears during delivery. If a drum
	# reaches its light cam or finishes first, return the fare once.
	for site in [3,4]:
		var s := State.new()
		s.levels = [3,2,3,1]
		s.projects = [3,3,2,3,0]
		s.brass = 50000
		var id: int = site+3
		assert(s.invest(site,s.projects[site-1]))
		var job: Dictionary = s.jobs[id]
		job.left = .01 if site==3 else job.handoff+.01
		s.change_cam(id)
		var regular = s.simulation_copy()
		assert(s.airlift(site))
		regular.advance_offline(3.)
		s.advance_offline(3.)
		assert(is_equal_approx(s.brass,regular.brass) and is_equal_approx(s.output_angle,regular.output_angle))
		assert(not s.airlift(site))
		if site==4: assert(not job.has("flight") and not job.has("airlift"))
	# Two simultaneous loads can stop the common shaft. The deliveries
	# must arrive in their original order even on a single offline step.
	var both := State.new()
	both.levels = [3,2,3,1]
	both.projects = [3,3,2,3,0]
	both.brass = 60000
	both.shift(true)
	assert(both.invest(3,2,2) and both.invest(4,3,2))
	both.jobs[6].left = both.jobs[6].handoff
	both.change_cam(6)
	assert(both.overloaded() and both.airlift(3))
	both.advance(.4)
	assert(both.airlift(4))
	var offline = both.simulation_copy()
	both.advance(1.2)
	assert(both.jobs[6].airlift and both.jobs[7].has("flight"))
	both.advance(.4)
	assert(both.jobs[7].airlift)
	for tick in 240: both.advance(1./60.)
	offline.advance_offline(5.6)
	assert(is_equal_approx(both.brass,offline.brass))
	assert(is_equal_approx(both.output_angle,offline.output_angle))
	assert(not offline.jobs[7].has("departure"))
	print("PASS: missed airlifts refunded, staggered arrivals under shared load")

func check_bridge():
	var s := State.new()
	assert(not s.fit_bridge_gear(0,3))
	s.levels = [5,5,5,1]
	s.projects = [3,3,0,0,0]
	s.brass = 100000
	assert(s.invest(3,0,1))
	s.advance(2.)
	assert(not s.matching_angle)
	assert(s.invest(4,0,2))
	var start := s.output_angle
	s.advance(1.)
	assert(s.matching_angle>0 and is_equal_approx(s.matching_angle,(s.output_angle-start)*s.local_ratio(6)))
	var paused = s.simulation_copy()
	assert(paused.uncouple(3))
	paused.advance(1.)
	assert(paused.matching_angle==s.matching_angle)
	var long_step = s.simulation_copy()
	long_step.advance_offline(150.)
	for j in 1500: s.advance(.1)
	assert(not s.jobs and long_step.bridge_gears==s.bridge_gears)
	assert(is_equal_approx(long_step.matching_angle,s.matching_angle))
	s = State.new()
	s.levels = [3,2,3,1]
	s.cut_gears(PI)
	s.brass = 5999
	assert(not s.fit_bridge_gear(0,3) and s.bridge_price(0)==6000)
	s.brass += 1
	assert(not s.fit_bridge_gear(1,3) and not s.fit_bridge_gear(0,5))
	var base := s.main_batch()
	var torque := s.stall_torque()
	assert(s.fit_bridge_gear(0,3) and s.stall_torque()==torque+2 and not s.brass)
	assert(s.fit_bridge_gear(0,4) and s.stall_torque()==torque and is_equal_approx(s.main_batch(),base*1.15))
	s.cut_gears(2.5*TAU)
	var cfg := ConfigFile.new()
	for key in s.SAVE_KEYS: cfg.set_value("town",key,s.get(key))
	var disk := ConfigFile.new()
	assert(disk.parse(cfg.encode_to_text())==OK)
	var loaded := State.new()
	loaded.restore_config(disk,0.)
	assert(loaded.bridge_gears==[4,0] and is_equal_approx(loaded.matching_angle,PI))
	loaded.cut_gears(5*TAU)
	assert(loaded.bridge_gears==[4,0,0] and not loaded.matching_angle)
	loaded.rewind()
	assert(loaded.bridge_gears.is_empty())
	cfg.erase_section_key("town","matching_angle")
	cfg.erase_section_key("town","bridge_gears")
	s.restore_config(cfg,0.)
	assert(s.bridge_gears.is_empty() and not s.matching_angle)

# Start from the six real ratchet clicks and hold one gear ratio after
# fitting the first mill. Include two seconds to move each spare.
func spare_route(order: String,fast: bool) -> Array:
	var s := State.new()
	for i in 6:
		assert(s.wind())
		s.advance(1.)
	var seconds := 6.
	var automation := 0.
	var bridge := 0.
	for letter in order+"444":
		var site := int(letter)
		s.advance(2.)
		seconds += 2.
		if site==4:
			assert(s.invest(1,s.projects[0],1) or s.stage(1,1))
		else:
			assert(s.buy(site) or s.plan_workshop(site))
		while s.jobs or s.planned_job()>=0:
			assert(seconds<360)
			s.advance(.25)
			seconds += .25
		if not automation and s.levels[1]: automation = seconds
		if not bridge and s.region_open(1): bridge = seconds
		s.shift(fast)
	assert(s.complete(1))
	return [automation,bridge,seconds]

func check_spare():
	var s := State.new()
	assert(not s.available(1))
	s.levels[0] = 1
	s.brass = 13.
	assert(s.bench_choice() and s.cost(1)==26)
	assert(s.plan_workshop(1) and s.buy(0))
	assert(s.order_price()==26 and s.spare_reserved)
	var cfg := ConfigFile.new()
	for key in s.SAVE_KEYS: cfg.set_value("town",key,s.get(key))
	var disk := ConfigFile.new()
	assert(disk.parse(cfg.encode_to_text())==OK)
	var copy := State.new()
	copy.restore_config(disk,0.)
	assert(copy.order_price()==26)
	copy.cancel_order()
	assert(copy.cost(1)==38 and not copy.spare_reserved)
	s.advance_offline(100.)
	assert(s.levels==[2,1,0,0] and not s.spare_reserved)
	for fast in [false,true]:
		var mill := spare_route("0010",fast)
		var press := spare_route("0100",fast)
		var twice := spare_route("011",fast)
		assert(press[0]<mill[0] and twice[0]==press[0])
		assert((mill[1]<press[1])==fast)
		print("Spare | Speed ",fast," | Auto, bridge, windmill | mill ",mill," press ",press," twice ",twice)
	var one := State.new()
	var elapsed := campaign([0,1,1]+DIRECT.slice(5),5,false,one)
	assert(one.levels[0]==1 and one.complete(5))
	print("One mill to Eternal Sun | ",elapsed)

func check_press_supply():
	var start := DIRECT.slice(0,4)+[4,4,4]
	for cam in [-1,0,1,2,3]:
		var times := []
		for choice in [[0,0],[1,0],[1,3],[1,4],[1,State.WINDMILL_CLUTCH]]:
			var s := State.new()
			var elapsed := campaign(start+[choice[0]]+DIRECT.slice(8),5,false,s,false,false,cam,false,choice[1])
			if choice[1]: assert(s.bridge_gears==[choice[1]])
			times.append(elapsed)
		assert(times.min()>=720 and times.max()<1100)
		assert(times[1]>maxi(times[2],times[3]))
		if cam==-1: assert(times[3]<times[2])
		if cam==0: assert(times[2]<times[3])
		print("Forge to Sun | cam ",cam," | mill, press, gear on mill, gear on press, auto ",times)

func check_windmill_clutch():
	var s := State.new()
	s.levels = [3,2,0,0]
	s.projects[0] = 3
	s.bridge_gears = [3]
	assert(s.fit_bridge_gear(0,s.WINDMILL_CLUTCH))
	assert(s.plan_workshop(2))
	assert(s.clutch_output()==4)
	var full = s.simulation_copy()
	var offline = s.simulation_copy()
	var manual = s.simulation_copy()
	assert(manual.fit_bridge_gear(0,4))
	var marks: Vector2 = s.simulation_copy().workshop_elapsed(2)
	assert(marks.y>marks.x and marks.x>0.)
	manual.advance(marks.x)
	assert(manual.fit_bridge_gear(0,3))
	manual.advance(marks.y-marks.x)
	assert(manual.fit_bridge_gear(0,4))
	manual.advance(120.-marks.y)
	offline.advance_offline(120.)
	full.advance(120.)
	for tick in 1200: s.advance(.1)
	for other in [offline,full,manual]:
		assert(other.levels==s.levels and s.levels[2]==1)
		assert(absf(other.brass-s.brass)<.001,str([other.brass,s.brass]))
		assert(absf(other.output_angle-s.output_angle)<.0001)
	s.levels = [3,2,3,1]
	s.projects[1] = 3
	s.brass = 20000.
	assert(s.invest(3,0,1) and s.invest(4,0,1))
	assert(s.clutch_output()==3)
	assert(s.uncouple(3) and s.clutch_output()==3)
	assert(s.uncouple(4) and s.clutch_output()==4)
	var available := s.drum_capacity(3,1)
	assert(s.fit(3,1) and s.clutch_output()==3)
	assert(is_equal_approx(available,s.drum_capacity(3,1)))
	assert(s.fit(4,1))
	s.cut_gears(TAU*2)
	assert(not s.fit_bridge_gear(1,s.WINDMILL_CLUTCH))
	assert(s.fit_bridge_gear(1,4) and s.gear_count(4)==1 and s.gear_count(3)==1)
	var both = s.simulation_copy()
	both.advance_offline(240.)
	var solo := false
	for tick in 2400:
		s.advance(.1)
		if s.jobs.size()==1:
			solo = true
			assert(s.clutch_output()==3)
	assert(solo and not s.jobs and s.gear_count(4)==2 and s.gear_count(3)==0)
	assert(absf(both.brass-s.brass)<.001)
	print("PASS: windmill clutch matches manual shifts at payment, last lift and offline")

func check_borrowed_die():
	for site in [3,4,5]:
		var s := State.new()
		s.levels = [3,2,3,1]
		s.projects = [3,3,4,4,3]
		s.projects[site-1] = 2 if site==3 else 3
		s.brass = 95000
		assert(s.invest(site,s.projects[site-1],1 if site==4 else 2))
		assert(s.borrow_die(site) and not s.borrow_die(site))
		assert(s.toggle_cam(site))
		s.advance(1.)
		var disk := ConfigFile.new()
		for key in s.SAVE_KEYS: disk.set_value("town",key,s.get(key))
		var saved := ConfigFile.new()
		assert(saved.parse(disk.encode_to_text())==OK)
		var loaded := State.new()
		loaded.restore_config(saved,0.)
		assert(loaded.twin_until==site+3 and loaded.twin_press)
		var path := s.lift_path(s.simulation_copy(),site+3)
		assert(is_finite(path.finish))
		loaded.advance_offline(path.finish-.001)
		assert(loaded.twin_press and loaded.twin_until==site+3)
		loaded.advance(.002)
		assert(not loaded.twin_press and not loaded.jobs and loaded.twin_until==-1)
		var manual = s.simulation_copy()
		manual.twin_press = true
		manual.advance_offline(150.)
		assert(not manual.jobs and manual.twin_press and manual.twin_until==-1)
		assert(s.set_bank(4) and s.twin_until==-1)
		s.advance_offline(150.)
		assert(not s.jobs and s.bank_stop()==4)
	print("PASS: one-lift Twin press, offline release, manual and automatic overrides")
