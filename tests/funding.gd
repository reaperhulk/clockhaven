extends SceneTree
## Verify the estimate against actual funding on either drive, with
## moving loads, a winding boost and the motor still accelerating.
const State = preload("res://kingdom.gd")
func _initialize():
	var trials := 0
	var worst := 0.0
	for wind in [0.0,2.0,10.0]:
		for concurrent in [false,true]:
			for start in [false,true]:
				for fast in [false,true]:
					for fraction in [0.0,0.4,0.95]:
						var s := State.new()
						assert(is_inf(s.funding_seconds(fast)))
						s.levels = [3,2,3,1] if concurrent else [3,2,0,0]
						s.projects = [3,3,2,3,0] if concurrent else [2,0,0,0,0]
						var region := 4 if concurrent else 1
						s.drive = start
						s.reserve = wind
						s.speed = 0.2
						if concurrent:
							s.brass = 100000
							assert(s.invest(3,2,2))
							s.advance(4)
						assert(s.stage(region,1))
						s.brass = fraction*s.order_price()
						var before := var_to_bytes([s.jobs,s.order,s.brass,s.drive,s.reserve,s.speed,s.shafts])
						var eta: float = s.funding_seconds(fast)
						var plans := s.compare_plan()
						var column := int(start!=fast)
						var path = plans.paths[column][0]
						if is_inf(eta):
							assert(is_inf(plans.funding[column]) and is_inf(path.finish))
							assert(path.stop_percent==-1)
						else:
							assert(is_equal_approx(eta,plans.funding[column]))
							var live = s.simulation_copy()
							live.shift(fast)
							if is_finite(path.finish):
								live.advance(path.finish-0.001)
								assert(live.jobs.has(region+3))
								live.advance(0.002)
								assert(live.complete(region))
							else:
								live.advance(28800)
								assert(live.overloaded() and live.speed==0)
								assert(floori(live.progress(region+3)*100+0.000001)==path.stop_percent)
						assert(var_to_bytes([s.jobs,s.order,s.brass,s.drive,s.reserve,s.speed,s.shafts])==before)
						if is_inf(eta):
							assert(concurrent and fast)
							var blocked = s.simulation_copy()
							blocked.shift(true)
							blocked.advance(300)
							assert(blocked.order==region and blocked.overloaded() and blocked.speed==0)
							blocked.shift(false)
							assert(is_finite(blocked.funding_seconds(false)))
							trials += 1
							continue
						# The charged waterwheel can crawl just above stall in
						# Speed. Check that long forecast against real ticks too.
						if eta>=300:
							assert(concurrent and fast and wind>0)
							assert(s.funding_seconds(false)<eta/2)
						assert(eta>0 and eta<1200)
						s.shift(fast)
						var t := 0.0
						while s.order and t<eta+1:
							s.advance(1.0/60)
							t += 1.0/60
						assert(s.jobs.has(region+3))
						worst = maxf(worst,absf(t-eta))
						assert(worst<1.0/60+0.00001)
						trials += 1
	check_grip_times()
	check_district_tools()
	check_windmill_tools()
	check_advice()
	check_workshops()
	check_workshops(true)
	check_plans()
	check_rim_savings()
	print("PASS: ",trials," funding forecasts, peak error ",worst," s")
	quit()

# Drive the real queue across the quoted payment and completion instants.
# The amount saved, remaining hand work and spring life vary independently.
func check_plans():
	var finishes := 0
	var stalls := 0
	for region in range(1,6):
		var s := State.new()
		s.levels = [[3,2,0,0],[3,2,3,0],[3,2,3,1],[3,2,3,1],[3,2,3,1]][region-1]
		s.projects = [[0,0,0,0,0],[3,0,0,0,0],[3,3,0,0,0],[3,3,0,0,0],[3,3,4,4,0]][region-1]
		for step in s.PROJECTS[region-1].size():
			s.projects[region-1] = step
			for charged in [false,true]:
				s.prepared.fill(0.0)
				s.reserve = s.CAPACITY if charged else 0.0
				s.drive = charged
				s.speed = 0.35
				assert(s.stage(region,1))
				s.brass = s.order_price()*(0.97 if charged else 0.4)
				s.turn_rim(region,1.5 if charged else 30.0)
				s.cancel_order()
				var preview = s.compare_drop(region)
				assert(not s.order and not s.ordered_slot and s.jobs.is_empty())
				assert(s.stage(region,1))
				var before := var_to_bytes([s.order,s.brass,s.speed,s.drive,s.reserve,s.prepared,s.jobs,s.shafts])
				var options := s.compare_plan()
				assert(preview.funding==options.funding and preview.times==options.times)
				assert(before==var_to_bytes([s.order,s.brass,s.speed,s.drive,s.reserve,s.prepared,s.jobs,s.shafts]))
				for main in 2:
					for i in 2:
						var live = s.simulation_copy()
						live.shift(not s.drive if main else s.drive)
						assert(live.stage(region,i+1))
						var path = options.paths[main][i]
						var proposed = preview.paths[main][i]
						assert(proposed.finish==path.finish and proposed.stop_percent==path.stop_percent)
						assert(proposed.start_torque==path.start_torque and proposed.minted==path.minted)
						var wait: float = options.funding[main]
						live.advance(wait-0.001)
						assert(live.order==region)
						live.advance(0.002)
						assert(not live.order and live.couplings[region-1]==i+1)
						assert(is_equal_approx(path.start_torque,live.drum_capacity(region,i+1)))
						if not is_finite(path.finish):
							live.advance(28800)
							assert(live.speed==0 and live.overloaded())
							assert(path.stop_percent==floori(100*live.progress(region+3)+0.000001))
							stalls += 1
						else:
							live.advance(path.finish-wait-0.002)
							assert(live.jobs.has(region+3))
							live.advance(0.002)
							assert(live.projects[region-1]==step+1)
							finishes += 1
	assert(stalls>0 and finishes+stalls==144)
	print("PASS: planned lifts | ",finishes," finishes and ",stalls," stalls")

# Cross payment and finish in small real simulation ticks. Include an
# expiring spring, seated teeth, competing lifts, shifts and stalled loads.
func check_advice():
	var rows: Array[Vector2] = [Vector2(8,18),Vector2(7,17.01),Vector2(9,17.1)]
	assert(State.workshop_advice(rows)==0)
	assert(State.workshop_advice(rows,0.15)==1)
	rows[1].y = 17
	assert(State.workshop_advice(rows)==1)
	rows[1] = Vector2(-1,-1)
	rows[0].y = INF
	assert(State.workshop_advice(rows)==2)
	rows[2].y = INF
	assert(State.workshop_advice(rows)==0)

func check_workshops(fill := false):
	var tested := 0
	var blocked := 0
	var limit := 0
	var peak := 0.0
	for id in 4:
		for paid in [false,true]:
			for load in [false,true]:
				for fast in [false,true]:
					for charge in [0.0,2.0,12.0]:
						var s := State.new()
						s.levels = [3,2,3,0]
						s.projects = [3,3,0,0,0]
						s.drive = fast
						s.speed = 0.5
						if load and id==3:
							# The Bell can share the drive with a Skyport upgrade
							# before either outer district opens.
							s.engage(2,s.WORK[2])
						elif load:
							# A changing cam can stop the input during the quote.
							s.levels[3] = 1
							s.engage(6,s.LIFTS[2][2])
							s.projects[2] = 2
							s.couplings[2] = 2
							s.jobs[6].left = s.jobs[6].angle*0.52
						s.reserve = charge
						s.brass = s.cost(id)*0.65
						assert(s.plan_workshop(id))
						s.seat(id,s.seat_limit(id)*0.7)
						if paid:
							s.brass = s.cost(id)
							assert(s.buy(id))
						if fill and charge<s.CAPACITY:
							s.turn_crank(s.CLICK*0.35)
							s.turn_crank(-s.CLICK*0.10)
							if fast: assert(s.queue_wind())
						var clicks := s.wind_slots() if fill else 1
						var before := var_to_bytes([s.brass,s.seated,s.workshop_order,s.drive,s.jobs,s.reserve,s.speed,s.shafts,s.queued_winds,s.crank])
						var rows := s.workshop_times(id,clicks)
						assert(before==var_to_bytes([s.brass,s.seated,s.workshop_order,s.drive,s.jobs,s.reserve,s.speed,s.shafts,s.queued_winds,s.crank]))
						for action in 3:
							var live = s.simulation_copy()
							var row := rows[action]
							if action==1 and not live.wind_slots():
								assert(row==Vector2(-1,-1))
								limit += 1
								continue
							if action==1:
								for i in clicks: assert(live.queue_wind())
								if fill: assert(not live.queue_wind())
							if action==2: live.shift(not live.drive)
							var elapsed := 0.0
							var power := 0.0 if paid else INF
							for boundary in [row.x,row.y]:
								if not is_finite(boundary):
									live.advance(28800)
									break
								var jump := maxf(0,boundary-elapsed-0.2)
								live.advance(jump)
								elapsed += jump
								assert(live.levels[id]==s.levels[id])
								if jump>0 and boundary==row.x: assert(not live.jobs.has(id))
								while elapsed<=boundary+0.05:
									if live.levels[id]>s.levels[id]: break
									if boundary==row.x and live.jobs.has(id): break
									live.advance(1.0/60)
									elapsed += 1.0/60
									if live.jobs.has(id) and not is_finite(power): power = elapsed
							if is_finite(row.x): peak = maxf(peak,absf(power-row.x))
							else: assert(is_inf(power))
							if is_finite(row.y):
								assert(live.levels[id]==s.levels[id]+1)
								peak = maxf(peak,absf(elapsed-row.y))
							else:
								assert(live.speed==0 and live.overloaded() and live.levels[id]==s.levels[id])
								blocked += 1
							assert(peak<1.0/60+0.0001)
							tested += 1
	assert(tested==256 and blocked>0 and limit==32)
	print("Workshop estimates | ",tested," timings | ",blocked," stalls | ",limit," full springs | peak ",peak," s")

# Turn at the limit through a short saving window, then release at
# payment. A full foundation would take longer than the wait.
func short_window(source, site: int) -> float:
	var live = source.simulation_copy()
	var slot: int = live.ordered_slot
	var rate := 4.2 if site==2 and live.projects[1]==2 else 4.
	var probe = live.simulation_copy()
	probe.cancel_order()
	var window := .273
	var cost: float = probe.advance(window)
	live.brass = live.order_price()-cost
	var plan = live.compare_plan()
	assert(absf(plan.funding.x-window)<.00001)
	var untouched: float = plan.paths[0][slot-1].finish
	var elapsed := 0.
	while elapsed<window:
		var dt := minf(1./60,window-elapsed)
		assert(is_equal_approx(live.turn_rim(site,rate*dt),rate*dt))
		live.advance(dt)
		elapsed += dt
	assert(live.progress(site+3)<.25)
	var actual: float = window+live.winding_finish(site)
	if not is_finite(untouched):
		assert(is_inf(plan.rim_gain) if is_finite(actual) else plan.rim_gain==0)
		return 0.
	var predicted: float = untouched-plan.rim_gain
	return absf(predicted-actual)

# Compare two real queues to the displayed gain. Pay midway through a
# winding charge or after it runs out, with either pair and main ratio.
func check_rim_savings():
	var short_error := 0.
	var count := 0
	var stalls := 0
	var worst := 0.0
	for region in range(1,6):
		for step in State.PROJECTS[region-1].size():
			for slot in [1,2]:
				for fast in [false,true]:
					var s := State.new()
					s.levels = [3,2,3,1]
					s.projects = [3,3,4,4,0]
					s.projects[region-1] = step
					s.drive = fast
					s.reserve = s.CAPACITY if slot==1 else 0.0
					s.speed = 0.2
					assert(s.stage(region,slot))
					short_error = maxf(short_error,short_window(s,region))
					s.brass = s.order_price()*(0.98 if fast else 0.55)
					var base := s.compare_plan()
					var unassisted: float = base.times[slot-1]
					for fraction in [0.5,1.0]:
						var live = s.simulation_copy()
						var travel: float = live.hand_stop(region)*fraction
						assert(is_equal_approx(live.turn_rim(region,travel),travel))
						var plan = live.compare_plan()
						assert(is_equal_approx(live.prepared[region-1],travel))
						assert(plan.funding==base.funding)
						if fraction==1.0 and base.funding.x*s.rim_speed_limit(region)>=travel:
							assert(plan.rim_gain==base.rim_gain)
						var finish: float = plan.paths[0][slot-1].finish
						if not is_finite(finish):
							assert(plan.rim_gain==0.0)
							live.advance(28800)
							assert(live.overloaded())
							stalls += 1
						elif is_finite(unassisted):
							var expected: float = unassisted-plan.rim_gain
							worst = maxf(worst,absf(finish-expected))
							live.advance(expected-0.002)
							assert(live.jobs.has(region+3))
							live.advance(0.004)
							assert(live.projects[region-1]==step+1)
						else:
							assert(is_inf(plan.rim_gain))
						count += 1
	print("Short windows | 72 plans | peak error ",short_error," s")
	assert(count==144 and stalls>0 and worst<0.001 and short_error<.001)
	print("Rim forecasts | ",count," plans | ",stalls," stalls | peak error ",worst," s")

func ready(s, id: int) -> bool:
	if id==3: return s.bell_ring_ready()
	return s.follower_ready() if s.has_follower(id) else s.bearing_ready(id)

func check_grip_times():
	var hud := preload("res://hud.gd").new()
	var count := 0
	var peak_width := 0.0
	for spec in [[0,1],[0,2],[0,3],[0,4],[1,0],[1,1],[1,2],[1,3],[1,4],[2,0],[2,1],[2,2],[2,3],[2,4],[3,0]]:
		for fast in [false,true]:
			for clicks in [0,1,3]:
				for load in [false,true]:
					var id: int = spec[0]
					var s := State.new()
					s.levels = [3,3,3,0]
					s.levels[id] = spec[1]
					s.projects = [3,3,0,0,0]
					s.speed = 0.3
					s.drive = fast
					if load: s.engage(0 if id else 1,s.WORK[0 if id else 1])
					assert(s.plan_workshop(id))
					s.seat(id,s.seat_limit(id))
					for i in clicks: assert(s.queue_wind())
					var target := s.workshop_grip_price(id)
					s.brass = 0.31*(target if target else s.cost(id))
					var before := var_to_bytes([s.jobs,s.seated,s.brass,s.speed,s.queued_winds])
					hud.workshop_age = INF
					var hint := hud.workshop_wait(s,id)
					var width := ThemeDB.fallback_font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
					peak_width = maxf(peak_width,width)
					assert(width<480,hint)
					assert(before==var_to_bytes([s.jobs,s.seated,s.brass,s.speed,s.queued_winds]))
					assert(hint.begins_with(("Gold wheel" if s.has_follower(id) else "Outer ring") if target else "Power"))
					if not target: continue
					var t: float = hud.grip_wait
					assert(t>0 and t<hud.workshop_rows[0].x)
					s.advance(t-0.001)
					assert(not ready(s,id))
					s.advance(0.002)
					assert(ready(s,id) and s.workshop_order==id)
					count += 1
	hud.free()
	print("Grip forecasts ",count," | widest hint ",peak_width," px")

# Use the actual next grip as the oracle, including phase changes that
# occur before payment while the player is still on the district screen.
func check_district_tools():
	var hud := preload("res://hud.gd").new()
	hud.game = {"connected_drag":0}
	var count := 0
	var widest := 0.0
	for region in range(1,6):
		for step in State.PROJECTS[region-1].size():
			for fast in [false,true]:
				for slot in [1,2]:
					var s := State.new()
					s.levels = [3,2,3,1]
					s.projects = [3,3,4,4,0]
					s.projects[region-1] = step
					s.speed = 0.2
					s.drive = fast
					assert(s.stage(region,slot))
					assert(hud.plan_milestone(s,region).is_empty())
					assert(s.turn_rim(region,100)>0)
					if slot==2: assert(s.queue_wind())
					var price := s.next_tool_price(region)
					assert(price>0 and price<s.order_price())
					s.brass = price*0.31
					hud.quote_age = INF
					hud.lift_times(s,region)
					var hint := hud.tool_hint(s,region,price)
					widest = maxf(widest,ThemeDB.fallback_font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)
					var wait: float = hud.tool_wait
					assert(wait>0 and wait<hud.funding.x,hint)
					s.advance(wait-0.001)
					assert(not s.tool_ready(region),hint)
					s.advance(0.002)
					assert(s.tool_ready(region) and s.order==region,hint)
					hud.lift_times(s,region)
					assert(is_inf(hud.tool_wait))
					count += 1
	assert(count==72 and widest<480)
	print("District tool forecasts ",count," | widest hint ",widest," px")
	hud.free()

# Follow a single fitting without resetting the forecast cache. The
# second copper grip acts on the shaft after the collar seats.
func check_windmill_tools():
	var hud := preload("res://hud.gd").new()
	hud.game = {"connected_drag":0}
	for slot in [1,2]:
		for fast in [false,true]:
			var s := State.new()
			s.levels = [3,2,0,0]
			s.projects[0] = 2
			s.drive = fast
			assert(s.stage(1,slot) and s.turn_rim(1,100)>0)
			for i in 3:
				var price := s.next_tool_price(1)
				assert(price==[210,320,430][i])
				assert(hud.tool_name(s,1)==["Copper gear","Teal collar","Copper gear for shaft"][i])
				hud.lift_times(s,1)
				var wait: float = hud.tool_wait
				assert(wait>0 and wait<hud.funding.x)
				s.advance(wait-0.001)
				assert(not s.tool_ready(1))
				s.advance(0.002)
				assert(s.tool_ready(1))
				if i==1: assert(s.turn_dial(100,1)>0)
				else: assert(s.turn_pinion(100,1)>0)
				assert(not s.tool_ready(1))
			assert(is_equal_approx(s.progress(4),s.SAIL_SEAT))
			assert(s.order_price()==540 and int(s.brass)==430)
	hud.free()
