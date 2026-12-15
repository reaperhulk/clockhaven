extends "res://tests/pacing.gd"
## Matched runs use identical purchases, travel delays and hand rates.
# Carry the exact Sun balance, flywheel and gearing through the first
# northern beacon. Allow one extra gesture for selecting the Sun.
func dawn(run: Timing, delay: float) -> float:
	var s = run.at_sun
	var now := run.sun
	for step in 3:
		var approach := delay*2 if step==0 else delay
		s.advance(approach)
		now += approach
		assert(Kingdom.North.start(s,0))
		while s.north_site==0:
			assert(now<run.sun+300)
			s.advance(DT)
			now += DT
		assert(s.north[0]==step+1)
	assert(Kingdom.North.ready(s,1) and Kingdom.North.ready(s,2))
	return now

func _initialize():
	var folder := OS.get_environment("CAPTURE_DIR")
	assert(folder)
	DirAccess.make_dir_recursive_absolute(folder)
	var out := FileAccess.open(folder.path_join("active-fork.csv"),FileAccess.WRITE)
	assert(out)
	out.store_csv_line(["Route","First","Policy","Delay","Gearing","Bell","Serial fork","Overlap fork","Seconds with two funded lifts (quarter-second samples)","Serial hand radians","Overlap hand radians","Serial sun","Overlap sun","Serial Dawn Gate","Overlap Dawn Gate"])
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
						out.store_csv_line([name,Kingdom.REGIONS[first-3],policy,delay,gears,solo.bell,solo.fork,pair.fork,pair.concurrent,solo.hand,pair.hand,solo.sun,pair.sun,dawn(solo,delay),dawn(pair,delay)])
						count += 1
	out.close()
	assert(count==72 and concurrent>0 and concurrent<count)
	print("Overlapping lifts in ",concurrent," routes, fastest alternating run ",fastest," seconds")
	print("PASS: 72 paired hands-on routes")
	quit()
