extends SceneTree
## Exhaust all 70 legal interleavings of the two four-step districts.
## Compare identical orderings with and without overlapping construction.
const State = preload("res://kingdom.gd")
const Campaign = preload("res://tests/campaign.gd")
const Mill = preload("res://tests/strategies.gd")
const DT := 0.25
var report: FileAccess

func play(order: String, overlap: bool, route: Array, slot: int, site := 0, buy := false) -> Array:
	var s := State.new()
	var elapsed := 0.0
	var previous := -1
	var fork := 0.0
	var finish := 0.0
	var together := 0.0
	var n := 0
	for j in 6:
		assert(s.wind())
		s.advance(1)
		elapsed += 1
	for work in route:
		var id: int = work
		var branch := id in [6,7]
		if branch:
			if n==0: fork = elapsed
			id = 6 if order[n]=="T" else 7
			n += 1
		var delay := 2.0 if previous==id else 4.0
		previous = id
		# A player can travel while a lift is running. Budget the full
		# placement delay and wait for the target to become available.
		for j in int(delay/DT):
			if s.jobs.size()>1: together += DT
			tick(s,site,buy)
			elapsed += DT
		while s.jobs.has(id):
			assert(elapsed<1800)
			if s.jobs.size()>1: together += DT
			tick(s,site,buy)
			elapsed += DT
		if id<4:
			assert(s.buy(id) or s.plan_workshop(id))
		else:
			var pair := slot if branch else 1
			assert(s.invest(id-3,s.projects[id-4],pair) or s.stage(id-3,pair))
		# Never replace an unfunded plan. Finish both lifts before
		# leaving for Meridian. A repeated site still requires a free slot.
		var can_leave := overlap and branch and n<8 and order[n]!=order[n-1]
		var need_both := not overlap or not branch or n==8
		while true:
			var busy := not s.jobs.is_empty() if need_both else s.jobs.has(id)
			if s.planned_job()==-1 and (can_leave or not busy): break
			assert(elapsed<1800)
			if s.jobs.size()>1: together += DT
			tick(s,site,buy)
			elapsed += DT
		if branch and n==8: finish = elapsed
	assert(s.complete(5) and n==8 and finish>fork)
	assert(overlap or together==0)
	return [elapsed,finish-fork,together,s.bridge_gears.size(),roundi(s.brass)]

func tick(s,site: int,buy: bool):
	s.advance(DT)
	if not site: return
	var i: int = s.bridge_gears.find(0)
	if i>=0: assert(s.fit_bridge_gear(i,site))
	elif buy and s.jobs: s.fit_bridge_gear(s.bridge_gears.size(),site)

func _initialize():
	var order_name := "CTCTCTCT"
	var separate := play(order_name,false,Campaign.TRADE,1)
	var loose := play(order_name,true,Campaign.TRADE,1)
	var torque := play(order_name,true,Campaign.TRADE,1,3)
	var mint := play(order_name,true,Campaign.TRADE,1,4)
	var bought := play(order_name,true,Campaign.TRADE,1,3,true)
	assert(separate[3]==0 and loose[3]==3 and torque[3]==3 and mint[3]==3)
	assert(torque[0]<mint[0] and mint[0]<loose[0] and mint[4]>torque[4])
	assert(bought[0]>torque[0] and bought[3]==3)
	print("Alternating lifts | loose ",loose," torque ",torque," mint ",mint," paid ",bought)
	print("PASS: bridge gears")
	if "--gears" in OS.get_cmdline_user_args():
		quit()
		return
	var folder := OS.get_environment("CAPTURE_DIR")
	assert(folder)
	DirAccess.make_dir_recursive_absolute(folder)
	report = FileAccess.open(folder.path_join("branches.csv"),FileAccess.WRITE)
	assert(report)
	report.store_csv_line(["Route","Pair","Order","Serial era","Parallel era","Serial fork","Parallel fork","Simultaneous"])
	var routes := {"Direct":Campaign.DIRECT,"Trade":Campaign.TRADE,"Early mill":Mill.MILL_FIRST}
	var count := 0
	for route in routes:
		for slot in [1,2]:
			var cases := []
			for mask in 256:
				var order := ""
				for bit in 8: order += "C" if (mask>>bit)&1 else "T"
				if order.count("C")!=4: continue
				var serial := play(order,false,routes[route],slot)
				var parallel := play(order,true,routes[route],slot)
				report.store_csv_line(PackedStringArray([route,"Reduction" if slot==1 else "Overdrive",order,serial[0],parallel[0],serial[1],parallel[1],parallel[2]]))
				cases.append([parallel[0],order,serial[0],parallel[2]])
				count += 2
			assert(cases.size()==70)
			cases.sort()
			print(route," ",slot," fastest ",cases[0]," slowest ",cases[-1])
	report.close()
	assert(count==840)
	print("PASS: 840 branch schedules")
	quit()
