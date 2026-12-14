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
	check_plans()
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
				var before := var_to_bytes([s.order,s.brass,s.speed,s.drive,s.reserve,s.prepared,s.jobs,s.shafts])
				var options := s.compare_plan()
				assert(before==var_to_bytes([s.order,s.brass,s.speed,s.drive,s.reserve,s.prepared,s.jobs,s.shafts]))
				for main in 2:
					for i in 2:
						var live = s.simulation_copy()
						live.shift(not s.drive if main else s.drive)
						assert(live.stage(region,i+1))
						var path = options.paths[main][i]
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
