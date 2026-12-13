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
	print("PASS: ",trials," funding forecasts, peak error ",worst," s")
	quit()
