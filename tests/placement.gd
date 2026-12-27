extends "res://tests/bench.gd"
## Verify price text and reward estimates against completed production,
## including existing guild bonuses and rewinds.
func rewards():
	var widest := 0.0
	for levels in [[0,0,0,0,0],[3,3,4,4,4],[2,1,2,3,3]]:
		for k in State.PROJECTS.size():
			for step in State.PROJECTS[k].size():
				var s := State.new()
				s.levels = [4,3,3,1]
				s.suns = 1
				s.rewinds = 2
				s.projects = levels.duplicate()
				s.projects[k] = step
				var before := s.yield_per_turn()
				var bonus := s.yield_bonus(k+1)
				var line: String = game.hud.project_summary(s,k+1)
				assert(line.contains("%d brass"%s.PROJECT_COSTS[k][step]))
				widest = maxf(widest,ThemeDB.fallback_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)
				assert(s.projects[k]==step)
				s.projects[k] += 1
				assert(is_equal_approx(before*(1+bonus/100),s.yield_per_turn()))
	assert(widest<=475)
	print("54 project rewards | widest title ",widest," px")

# Play the opening in both orders. Compare the idle pins with settled
# production after payment and construction, without another wind.
func check_previews():
	var count := 0
	var bench_count := 0
	var opening := {}
	var bridge_count := 0
	var bridge_error := 0.0
	var bridge := {}
	var worst := 0.0
	for levels in [[1,0,0,0],[1,1,0,0],[2,0,0,0],[2,1,0,0]]:
		for id in 2:
			var s := State.new()
			s.levels = levels.duplicate()
			if not s.available(id): continue
			for drive in [false,true]:
				s.shift(drive)
				for charge in [0.0,0.5,State.CAPACITY]:
					s.reserve = charge
					for paid in [false,true]:
						s.brass = s.cost(id) if paid else 0
						var rows := s.workshop_preview(id,bridge,null,opening)
						assert(opening.is_empty()==(levels[0]!=1))
						var routes: Array = game.hud.sunwheel_times(s)
						var rewards := s.sunwheel_outcomes()
						assert(rewards.size()==(2 if levels[0]==2 else 0))
						var fork: bool = levels[0]==2 and levels[1]==0
						assert(bridge.size()==(1+id if fork else 0))
						assert(s.drive==drive and s.reserve==charge and s.levels==levels)
						assert(s.jobs.is_empty() and s.planned_job()<0 and s.brass==(s.cost(id) if paid else 0))
						for gear in 2:
							var actual = s.simulation_copy()
							actual.shift(bool(gear))
							if paid: assert(actual.buy(id,true))
							else: assert(actual.plan_workshop(id))
							var funded := 0.0
							var elapsed := 0.0
							while elapsed<90 and actual.levels[id]==levels[id]:
								actual.advance(0.02)
								elapsed += 0.02
								if actual.planned_job()>=0: funded = elapsed
							assert(actual.levels[id]>levels[id])
							var error := maxf(absf(rows[gear].x-funded),absf(rows[gear].y-elapsed))
							assert(error<0.05,"%s %s %s %s" % [levels,rows[gear],funded,elapsed])
							if levels[1] and levels[0]==2:
								assert(absf(routes[id][gear]-elapsed)<.05)
								if actual.drive==drive:
									check_outcome(rewards[id],actual,s.cost(id))
							worst = maxf(worst,error)
							count += 1
							if levels[0]==1:
								var leg = actual.simulation_copy()
								actual.reserve = 0
								var forecast := s.bench_output(id,bool(gear))
								assert(forecast.is_equal_approx(Vector2(actual.forecast(bool(gear)),actual.shaft_capacity(bool(gear)))))
								assert(opening.price==s.cost(id)+leg.cost(1-id))
								assert(leg.buy(1-id,true) or leg.plan_workshop(1-id))
								var time := elapsed
								while time<180 and (leg.jobs or leg.planned_job()>=0):
									leg.advance(.02)
									time += .02
								assert(leg.levels==[2,1+levels[1],0,0] and leg.spring_unlocked()==(id==0 and not levels[1]))
								assert(absf(time-opening.times[gear])<.08,str([id,drive,gear,charge,time,opening]))
								bench_count += 1
							for next in bridge:
								var leg = actual.simulation_copy()
								assert(not leg.region_open(1))
								assert(leg.buy(next,true) or leg.plan_workshop(next))
								var time := elapsed
								while time<180 and not leg.region_open(1):
									leg.advance(0.02)
									time += 0.02
								assert(leg.region_open(1))
								if leg.drive==drive:
									check_outcome(rewards[mini(id,next)],leg,s.cost(id)+actual.cost(next))
								var delta := absf(time-bridge[next][gear])
								assert(absf(routes[0 if id==0 else 1+next][gear]-time)<.08)
								bridge_error = maxf(bridge_error,delta)
								assert(delta<0.08,str([drive,charge,paid,id,next,gear,time,bridge[next]]))
								bridge_count += 1
	assert(bench_count==96)
	print("Bench | ",bench_count," income, torque and pair times")
	assert(bridge_count==72)
	print("Sunwheel | ",bridge_count," two-lift runs | worst error ",bridge_error)
	print("PASS: workshop previews | %d purchases | worst error %.4f s" % [count,worst])

func check_outcome(reward: Vector3, actual, price: int):
	actual.reserve = 0
	assert(reward.is_equal_approx(Vector3(price,actual.shaft_capacity(actual.drive),actual.forecast(actual.drive))))

func skyport_quotes():
	var worst := 0.
	var runs := 0
	for press in 2:
		for fast in [false,true]:
			var s := State.new()
			s.levels = [2,press,0,0]
			s.shift(fast)
			s.brass = 3.5
			s.reserve = .5 if fast else 0.
			var onward: Array[Vector2] = []
			var at := Time.get_ticks_usec()
			var routes: Array = game.hud.sunwheel_times(s,onward)
			print("Skyport forecast | ",onward," | ",Time.get_ticks_usec()-at," us")
			assert(onward.size()==routes.size() and onward.size()==3-press)
			assert(s.brass==3.5 and s.jobs.is_empty() and s.levels==[2,press,0,0])
			game.hud.route_times.assign(routes)
			game.hud.onward_times.assign(onward)
			var observed: Array[Vector2] = []
			for row in onward.size():
				var trial = s.simulation_copy()
				var plan: Array = [[0,1],[1,0],[1,1]][row] if not press else [row]
				var elapsed := 0.
				for id in plan:
					assert(trial.buy(id,true) or trial.plan_workshop(id))
					while trial.planned_job()>=0 or trial.jobs:
						trial.advance(.05)
						elapsed += .05
						assert(elapsed<200.)
				var bridge := elapsed
				var mill := 0.
				assert(trial.region_open(1))
				for step in 3:
					assert(trial.stage(1,1))
					while trial.projects[0]<=step:
						trial.advance(.05)
						elapsed += .05
						if step==2 and trial.jobs.has(4): mill += .05
						assert(elapsed<500.)
				for id in [1,2]:
					if id==1 and trial.levels[1]==2: continue
					assert(trial.buy(id,true) or trial.plan_workshop(id))
					while trial.planned_job()>=0 or trial.jobs:
						trial.advance(.05)
						elapsed += .05
						assert(elapsed<600.)
				assert(trial.region_open(2))
				observed.append(Vector2(bridge,elapsed))
				if press:
					var arrival: Vector2 = game.hud.roof_arrivals(s,row)
					for k in 2:
						assert(absf(arrival[k]-observed.back()[k])<.4)
						var text: String = game.hud.arrival_text(k,arrival[k])
						assert(text.ends_with(game.hud.duration_text(arrival[k]).replace(" ","")))
						assert(ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x<=110)
				var error := maxf(absf(onward[row].x-mill),absf(onward[row].y-elapsed))
				assert(error<.4,str([row,onward[row],mill,elapsed]))
				worst = maxf(worst,error)
				runs += 1
			for k in 2:
				var mixed := INF
				for row in observed.size()-1: mixed = minf(mixed,observed[row][k])
				var difference: float = observed.back()[k]-mixed
				var text: String = game.hud.route_lead(s,k==1)
				var expected := ("Gearmill 3" if press else "Both sites") if difference>0 else ("Brassworks 2" if press else "Brassworks twice")
				assert(text.begins_with(expected),str([text,difference]))
				var delta := int(text.get_slice("~",1).get_slice(" ",0))
				assert(absf(delta-absf(difference))<1.)
				text += " in Torque" if not k else "   •   No extra winding"
				assert(ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,17 if not k else 14).x<475.)
	print("Skyport quotes | ",runs," runs | worst error ",worst)

func sunwheel_routes():
	var times := {}
	for first in [0,1]:
		for fast in [false,true]:
			var s := State.new()
			for j in 6: assert(s.wind())
			for j in 2:
				if j==0: assert(s.buy(0))
				else: assert(s.plan_workshop(0))
				for tick in 600:
					s.advance(0.05)
					if s.levels[0]==j+1: break
			assert(s.sunwheel_choice() and not s.region_open(1))
			s.shift(fast)
			var income := s.forecast(fast)
			var torque := s.stall_torque()
			var pin: String = game.hud.workshop_pin(s,first)
			var quote: String = game.hud.workshop_return(s,first)[0]
			var capacity: float = s.shaft_capacity(fast)
			assert(pin.contains(str(s.cost(first))))
			assert(pin.contains("N·m")==(first==0))
			assert(s.plan_workshop(first) and not s.sunwheel_choice())
			var seconds := 0.0
			for tick in 1200:
				s.advance(0.05)
				seconds += 0.05
				if s.jobs.is_empty() and s.planned_job()<0: break
			assert(not s.region_open(1) and s.sunwheel_choice()==(first==1))
			if first==1:
				assert(s.next_goal().contains("Gearmill 3 or Brassworks 2"))
				assert(game.hud.choice_tip(s).contains("Either opens"))
				var press = s.simulation_copy()
				assert(press.plan_workshop(1))
				assert(not press.region_open(1) and not press.stage(1,1))
				press.advance(60)
				assert(press.levels==[2,2,0,0] and press.region_open(1))
				assert(press.stage(1,1) and not press.region_open(2))
			var gain: String = game.hud.amount(s.forecast(fast)-income)
			assert(quote.contains("+%s/s"%gain))
			if first==1: assert(pin.contains("+%s brass/s"%gain))
			else: assert(pin.contains("+%s N·m max"%game.hud.amount(s.shaft_capacity(fast)-capacity)))
			assert(s.stall_torque()-torque==(s.MILL_TORQUE if first==0 else 0.0))
			if s.brass>=s.cost(1-first): assert(s.buy(1-first))
			else: assert(s.plan_workshop(1-first))
			for tick in 1200:
				s.advance(0.05)
				seconds += 0.05
				if s.region_open(1): break
			assert(s.region_open(1))
			times[[first,fast]] = seconds
			print(pin," first | speed ",fast," | Sunwheel in %.2f s"%seconds)

	# Keep both orders competitive. Torque favors the press while
	# Speed lets the cheaper mill bring its torque online earlier.
	assert(times[[0,false]]-times[[1,false]]>0.5)
	assert(times[[1,true]]-times[[0,true]]>0.5)

# Gearmill upgrades increase motor torque, but the reward shown by the
# pin, drag and book is measured at the selected main shaft.
func check_shaft_rewards():
	var s := State.new()
	s.levels = [2,0,0,0]
	for fast in [false,true]:
		s.shift(fast)
		for boosted in [false,true]:
			s.reserve = s.CAPACITY if boosted else 0.0
			var comparison: String = game.hud.selector_tip(s)[1]
			assert(ThemeDB.fallback_font.get_string_size(comparison,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=480)
			if not boosted:
				var speeds := []
				for gear in [fast,not fast]:
					var trial = s.simulation_copy()
					trial.shift(gear)
					trial.advance(15)
					var start: float = trial.output_angle
					trial.advance(1)
					speeds.append(game.hud.rpm_text(absf(trial.output_angle-start)*60/TAU))
				assert(comparison.contains("%s → %s" % speeds),comparison+" vs "+str(speeds))
			var before := s.shaft_capacity(fast)
			var tip: String = game.hud.choice_tip(s)
			var reward: String = game.hud.mill_reward(s)
			assert(game.hud.workshop_pin(s,0).contains(reward))
			assert(ThemeDB.fallback_font.get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=480)
			assert(ThemeDB.fallback_font.get_string_size(reward,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=98)
			assert(tip.contains(game.hud.amount(before)+" N·m"))
			s.shift(not fast)
			assert(tip.contains("("+game.hud.amount(s.motor_torque()/s.ratio(s.drive))+" N·m)"))
			s.shift(fast)
			s.levels[0] += 1
			var actual := s.motor_torque()/s.ratio(fast)-before
			assert(reward=="+%s N·m"%game.hud.amount(actual))
			s.levels[0] -= 1
			print(tip," | mill ",reward)

# Compare the estimate with two real shafts after construction. Give
# both time to settle, then measure the extra brass over one payback.
func workshop_payback():
	var count := 0
	for levels in [[2,0,0,0],[3,2,0,0],[4,4,3,0],[4,4,4,1]]:
		for fast in [false,true]:
			for site in 4:
				var base := State.new()
				var built := State.new()
				for s in [base,built]:
					s.levels = levels.duplicate()
					if levels[1]>=2: s.projects[0] = 3
					if levels[2]>=3: s.projects[1] = 3
					if levels[3]: s.projects = [3,3,4,4,4]
					s.shift(fast)
					s.brass = 5000
				if not built.available(site): continue
				var price := built.cost(site)
				var gain := built.gain(site)
				assert(gain>0)
				var seconds := price/gain
				built.reserve = built.CAPACITY
				var lines: Array = game.hud.workshop_return(built,site)
				assert(lines[1].contains(game.hud.duration_text(seconds)))
				assert(is_equal_approx(built.gain(site),gain))
				assert(built.reserve==built.CAPACITY and built.levels==levels)
				for j in 2:
					assert(ThemeDB.fallback_font.get_string_size(lines[j],HORIZONTAL_ALIGNMENT_LEFT,-1,17 if not j else 14).x<=475,lines[j])
				assert(built.buy(site))
				for s in [base,built]:
					s.advance(120.0)
					assert(s.jobs.is_empty() and not s.reserve)
					s.brass = 0
					s.advance(seconds)
				assert(is_equal_approx(built.brass-base.brass,float(price)))
				count += 1
	print(count," workshop paybacks verified against settled production")

func windmill_choice():
	var s := State.new()
	s.levels = [2,2,0,0]
	s.projects[0] = 2
	assert(game.hud.mill_option(s,1) and not game.hud.mill_option(s,2))
	for fast in [false,true]:
		s.shift(fast)
		for charge in [0.0,s.CAPACITY]:
			s.reserve = charge
			var line: String = game.hud.mill_drum_tip(s)
			assert(s.reserve==charge and line.contains("without spring"))
			s.reserve = 0.
			var before := s.drum_capacity(1,1)
			s.levels[0] += 1
			assert(not game.hud.mill_option(s,1))
			assert(line.contains("%.1f → %.1f N·m"%[before,s.drum_capacity(1,1)]),line)
			s.levels[0] -= 1
	assert(s.stage(1,1) and not game.hud.mill_option(s,1))

# Check the actual rounded guide pixels. Where projected rims cross,
# another site can win only if its spindle is at least as close.
func check_rims():
	var s = game.state
	var samples := 0
	var overlaps := 0
	for stage in 3:
		s.levels = [[2,0,0,0],[3,2,0,0],[4,3,3,0]][stage]
		s.projects = [[0,0,0,0,0],[3,0,0,0,0],[3,3,0,0,0]][stage]
		game.island.populate(s)
		game.act("home")
		game._process(0)
		game.automatic = false
		for pitch in [0.35,0.51,0.82,1.09]:
			for yaw in range(-180,180,15):
				game.pitch = pitch
				game.yaw = deg_to_rad(yaw)
				game.update_camera()
				for id in 4:
					if not s.available(id): continue
					var center: Vector2 = game.screen_point(game.mount_point(id))
					for point in game.hud.placement_outline(id).slice(0,64):
						var pixel: Vector2 = point.round()
						var site: int = game.mount_at(pixel)
						assert(site>=0)
						if site!=id:
							var other: Vector2 = game.screen_point(game.mount_point(site))
							assert(pixel.distance_to(other)<=pixel.distance_to(center))
							overlaps += 1
						samples += 1
	assert(samples==55296 and overlaps>0)
	print("Workshop rims | ",samples," pixels | ",overlaps," closer shafts")

func run():
	root.disable_3d = true
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	rewards()
	check_shaft_rewards()
	check_previews()
	skyport_quotes()
	sunwheel_routes()
	workshop_payback()
	windmill_choice()
	var s = game.state
	s.muted = true
	s.brass = 300
	check_rims()
	game.hud.mouse = Vector2.ZERO
	var frames := 0
	for pitch in [0.35,0.51,0.82,1.09]:
		for yaw in range(-180,180,15):
			game.pitch = pitch
			game.yaw = deg_to_rad(yaw)
			game.update_camera()
			var src: Vector2 = game.screen_point(game.bench_source())
			for site in 4:
				var mount: Vector3 = game.mount_point(site)
				var dst: Vector2 = game.screen_point(mount)
				var ring: PackedVector2Array = game.hud.placement_outline(site)
				assert(Geometry2D.is_point_in_polygon(dst,ring))
				if site<3:
					var edge: Vector3 = mount+game.camera.basis.x*0.71
					assert(game.screen_point(edge).distance_to(ring[0])<0.01)
				button(src,true)
				assert(game.placing)
				for j in 17:
					move(src.lerp(dst,j/16.0))
					game.hud.queue_redraw()
					await process_frame
					assert(game.hud.pins.is_empty(),"A price covered the drag")
					frames += 1
				assert(game.mount_at(dst)==site)
				game.abort_drag()
				game.hud.queue_redraw()
				await process_frame
				assert(not game.hud.pins.is_empty())
	print("PASS: placement | ",frames," drag frames over all four sites")
	quit()
