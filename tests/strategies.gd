extends SceneTree
## Probe how much combining assists can compress a fresh era. Hand work
## is instantaneous at placement, so these are optimistic timings.
const Campaign = preload("res://tests/campaign.gd")
const State = preload("res://kingdom.gd")
# A high-torque route found by sweeping the workshop level caps. Buy
# Brassworks 2 early and stop at Skyport 4 before turning to Starwatch.
const MILL_FIRST = [0,0,1,1,0,0,0,4,4,4,2,2,2,2,5,5,5,3,6,6,6,6,7,7,7,7,8,8,8,8]
# Each branch goes straight to Sunwheel as soon as the bridge opens.
# On the torque routes the press upgrade is deferred until Skyport.
const OPENINGS = {
	"Press twice": [0,0,1,1,4,4,4],
	"Press then mill": [0,0,1,0,4,4,4,1],
	"Mill then press": [0,0,0,1,4,4,4,1],
}
var stages: FileAccess
var report: FileAccess
var campaign_report: FileAccess
const North = State.North

func simulate(route: Array, name: String, mode: int, pause: int):
	var s := State.new()
	var elapsed := 0
	var waiting := 0
	var building := 0
	var shifts := 0
	var strokes := 0
	var last := -1
	for i in 6:
		s.wind()
		s.advance(1)
		elapsed += 1
	for id in route:
		var start := elapsed
		var saved := waiting
		var work := building
		var title := s.job_name(id)
		if id<4: title += " "+str(s.levels[id]+1)
		var delay := pause if last==id else pause*2
		last = id
		s.advance(delay)
		elapsed += delay
		var price: int = s.cost(id) if id<4 else s.PROJECT_COSTS[id-4][s.projects[id-4]]
		if mode and s.brass<price:
			if id<4:
				assert(s.plan_workshop(id))
				if s.can_seat(id):
					strokes += 1
					s.seat(id,TAU)
			else:
				assert(s.stage(id-3,1))
				s.turn_rim(id-3,TAU*2)
				strokes += 1
		var paid := false
		while true:
			if mode and elapsed%3==0: s.wind()
			if not paid:
				paid = s.jobs.has(id) or (s.buy(id) if id<4 else s.invest(id-3,s.projects[id-4]))
			if mode==3 and paid and id>=4:
				var slot := 1 if s.hoist_speed(id-3,1)>s.hoist_speed(id-3,2) else 2
				if slot!=s.couplings[id-4]:
					assert(s.fit(id-3,slot))
					shifts += 1
			if mode>=2 and s.drive!=(s.forecast(true)>s.forecast(false)):
				s.shift(not s.drive)
				shifts += 1
			if paid: building += 1
			else: waiting += 1
			s.advance(1)
			elapsed += 1
			assert(elapsed<2000)
			if paid and not s.jobs.has(id): break
		if stages:
			stages.store_csv_line(PackedStringArray([name,mode,pause,title,delay,waiting-saved,building-work,elapsed-start,elapsed]))
	assert(s.complete(5))
	var strategy: String = ["Unassisted","Hand and spring","Also shift main","Also shift local"][mode]
	var row := PackedStringArray([name,strategy,pause,elapsed,waiting,building,shifts,strokes])
	print(", ".join(row))
	if report: report.store_csv_line(row)

	# Carry the actual wallet, speed, phase and spring through Meridian.
	# Compare identical starts with and without discretionary purchases.
	if pause==2 and mode<=1 and not OPENINGS.has(name):
		var standard := reach_crown(s.simulation_copy(),name,strategy,elapsed,mode==1,0)
		for policy in [1,2,3]:
			var invested := reach_crown(s.simulation_copy(),name,strategy,elapsed,mode==1,policy)
			assert(invested<standard,"Counterweights failed to help "+name+" / "+strategy)

func reach_crown(s: State, route: String, strategy: String, first: int, assisted: bool, policy: int) -> float:
	var elapsed := 0.0
	var wallet := int(s.brass)
	var waiting := 0.0
	var rings := PackedStringArray()
	# Restore both branches before tackling the outer towers.
	for i in [0,1,3,2,4,5,6,7,8,9]:
		for stage in 3:
			s.advance(2)
			elapsed += 2
			s.governor = assisted and (s.north[3]==3 or s.north[4]==3)
			var budget := 1 if stage==1 else 2
			var buy := (policy & budget)!=0 and North.can_balance(s,i) and s.brass>=North.price(s,i)+North.weight_cost(i)
			if buy: rings.append(North.NAMES[i])
			assert(North.start(s,i,buy))
			for tick in 720:
				if assisted and tick%24==0: s.wind()
				if s.north_left==0: waiting += 0.25
				s.advance(0.25)
				elapsed += 0.25
				if s.north_site<0: break
			assert(s.north[i]==stage+1)
	assert(s.north[9]==3)
	if policy: assert(not rings.is_empty())
	var row := PackedStringArray([route,strategy,first,wallet,["Standard","Towers","Lenses","Both"][policy]," / ".join(rings),elapsed,waiting,first+elapsed,int(s.brass)])
	print("Crown | ",", ".join(row))
	if campaign_report: campaign_report.store_csv_line(row)
	return elapsed

func _initialize():
	var output := OS.get_environment("CAPTURE_DIR")
	if output:
		DirAccess.make_dir_recursive_absolute(output)
		campaign_report = FileAccess.open(output.path_join("campaign.csv"),FileAccess.WRITE)
		assert(campaign_report)
		campaign_report.store_csv_line(["Route","Strategy","Seconds to Sun","Brass at Sun","Policy","Counterweights","Northreach seconds","Funding wait upper bound (s)","Total seconds","Final brass"])
		stages = FileAccess.open(output.path_join("stages.csv"),FileAccess.WRITE)
		assert(stages)
		stages.store_csv_line(["Route","Assistance (0-3)","Pause setting","Project","Decision seconds","Saving seconds","Construction seconds","Stage seconds","Elapsed seconds"])
		report = FileAccess.open(output.path_join("strategies.csv"),FileAccess.WRITE)
		assert(report)
		report.store_csv_line(["Route","Strategy","Pause seconds (double on site change)","Total seconds","Saving seconds","Construction seconds","Shifts","Hand fittings"])
	for pause in [0,2]:
		for mode in 4:
			simulate(Campaign.DIRECT,"Direct",mode,pause)
			simulate(Campaign.TRADE,"Trade",mode,pause)
			simulate(MILL_FIRST,"Mill 5 Works 2 Skyport 4",mode,pause)
			for name in OPENINGS:
				simulate(OPENINGS[name]+Campaign.DIRECT.slice(8),name,mode,pause)
	if stages: stages.close()
	if report: report.close()
	if campaign_report: campaign_report.close()
	print("PASS: forty-eight first eras and twenty-four continuous campaigns")
	quit()
