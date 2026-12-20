extends "res://tests/pacing.gd"
## Matched runs use identical purchases, travel delays and hand rates.
# Use the stage forecast to find the quarter-second sample on which the
# drive finishes. Advance the live simulation, including any final coast.
func build(s, site: int, delay: float) -> float:
	var elapsed := 0.
	for stage in 3:
		s.advance(delay)
		assert(Kingdom.North.start(s,site))
		var seconds: float = s.north_seconds(s.couplings[4])
		assert(is_finite(seconds) and seconds>0. and seconds<300.,str([site,stage,seconds]))
		var duration := ceilf(seconds/DT)*DT
		s.advance(duration)
		assert(s.north[site]==stage+1 and s.north_site<0)
		elapsed += delay+duration
	return elapsed

func crown(s, now: float, delay: float, automatic: bool) -> float:
	assert(s.north[3]==3 and s.north[4]==3 and not s.governor)
	if automatic:
		# Allow a separate decision for enabling automatic shifts.
		s.advance(delay)
		now += delay
		s.governor = true
		Kingdom.North.govern(s)
	for site in [5,6,7,8,9]:
		now += build(s,site,delay)
	assert(s.north.count(3)==10 and not s.rewinds)
	return now

# Preserve the actual Sun balance, spring and shaft state. Only branch
# after the Exchange beacon has enabled both governor ratios.
func north(run: Timing, delay: float) -> Array:
	var s = run.at_sun
	s.advance(delay) # select the Sun
	var dawn := run.sun+delay+build(s,0,delay)
	assert(Kingdom.North.ready(s,1) and Kingdom.North.ready(s,2))
	var exchange := dawn
	for site in [1,3,2,4]:
		exchange += build(s,site,delay)
	var auto := crown(s.simulation_copy(),exchange,delay,true)
	var fixed := crown(s,exchange,delay,false)
	return [dawn,exchange,fixed,auto]

func _initialize():
	var folder := OS.get_environment("CAPTURE_DIR")
	assert(folder)
	DirAccess.make_dir_recursive_absolute(folder)
	var out := FileAccess.open(folder.path_join("active-fork.csv"),FileAccess.WRITE)
	assert(out)
	out.store_csv_line(["Route","First","Policy","Delay","Gearing","Bell","Serial fork","Overlap fork","Seconds with two funded lifts (quarter-second samples)","Serial hand radians","Overlap hand radians","Serial sun","Overlap sun","Serial Dawn Gate","Overlap Dawn Gate",
		"Serial Exchange","Overlap Exchange","Serial Crown","Overlap Crown","Serial governed","Overlap governed"])
	var routes := {"Direct":Start.DIRECT,"Trade":Start.TRADE,"Early mill":Mill.MILL_FIRST}
	var count := 0
	var concurrent := 0
	var fastest := INF
	for name in routes:
		for first in [6,7]:
			var path: Array = routes[name].duplicate()
			for i in 8: path[path.find(3)+1+i] = first if i%2==0 else 13-first
			for policy in ["Hand only","Workshop advice"]:
				for delay in [1.0,2.0,4.0]:
					for gears in ["Hold","Lift"]:
						var solo := replay(path,name,policy,delay,gears)
						var pair := replay(path,name,policy,delay,gears,true)
						assert(solo.bell==pair.bell and solo.concurrent==0)
						assert(pair.concurrent<=pair.fork and pair.hand>0 and solo.hand>0)
						if pair.concurrent>0: concurrent += 1
						fastest = minf(fastest,pair.sun)
						var a := north(solo,delay)
						var b := north(pair,delay)
						var row := [name,Kingdom.REGIONS[first-3],policy,delay,gears,solo.bell,solo.fork,pair.fork,pair.concurrent,solo.hand,pair.hand,solo.sun,pair.sun]
						for stage in a.size(): row.append_array([a[stage],b[stage]])
						out.store_csv_line(row)
						count += 1
	out.close()
	assert(count==72 and concurrent>0 and concurrent<count)
	print("Overlapping lifts in ",concurrent," routes, fastest alternating run ",fastest," seconds")
	print("PASS: 72 paired hands-on routes")
	quit()
