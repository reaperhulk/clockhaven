extends SceneTree
## Serial purchases starting in Reduction. Budget time for placement, hand
## travel and reacting to a cam change. No free instant fitting.
const Start = preload("res://tests/campaign.gd")
const Kingdom = preload("res://kingdom.gd")
const Mill = preload("res://tests/strategies.gd")
const DT := 0.25
var file: FileAccess

const GEARS = ["Hold","Lift","Next"]

class Timing:
	var bell := 0.0
	var fork := 0.0
	var concurrent := 0.0
	var hand := 0.0
	var sun := 0.0
	var at_sun: RefCounted

func replay(route: Array, name: String, policy: String, delay: float, gears: String, overlap := false) -> Timing:
	var s := Kingdom.new()
	var now := 0.0
	for j in 6:
		s.wind()
		s.advance(1)
		now += 1
	var previous := -1
	var longest := 0.0
	var peak := ""
	var spring := 0.0
	var advice := policy in ["Workshop advice","Small gains","Combined"]
	var cutoff := 0.15 if policy=="Small gains" else Kingdom.WORKSHOP_SAVING
	var timing := Timing.new()
	var remaining := 8
	for id in route:
		var branch: bool = id in [6,7]
		if branch:
			if remaining==8: timing.bell = now
			remaining -= 1
		var job := s.job_name(id)
		if id<4: job += " "+str(s.levels[id]+1)
		var approach := delay if previous==id else delay*2
		previous = id
		# Only the foreground site receives input. Let the other motor
		# run during travel, then wait for the destination's previous lift.
		if not overlap:
			s.advance(approach)
			now += approach
			approach = 0
		while approach>0 or s.jobs.has(id):
			assert(now<2000)
			if s.jobs.size()==2: timing.concurrent += DT
			s.advance(DT)
			now += DT
			approach -= DT
		var placed := now
		var region: int = id-3
		var price: float = s.cost(id) if id<4 else s.PROJECT_COSTS[id-4][s.projects[id-4]]
		var funded := now if price<=s.brass else -1.0
		# Restore Torque at the district entrance so workshops can be
		# compared without changing the district gearing strategy.
		var changes := 0
		var bursts := 0
		var clicks := 0
		if id>=4 and s.drive:
			s.shift(false)
			changes += 1
		if funded<0:
			assert(s.plan_workshop(id) if id<4 else s.stage(region,1))
		else:
			assert(s.buy(id) if id<4 else s.invest(region,s.projects[id-4]))
		var check_payment: bool = policy in ["Payment clutch","Combined"] and id>=4 and funded<0
		var reaction := 0.0
		var shift_due := INF
		var shifted := false
		var continuing := false
		var last := placed
		var rested := 0.0
		var hand := 0.0
		var gold_due := INF
		var carriage_due := INF
		var pull := 0.0
		var roof := 0.0
		var ring_target := 0.0
		var grips := {}
		var activity := []
		var first_tool := -1.0
		var second_tool := -1.0
		var pinion_used := false
		while s.jobs.has(id) or s.planned_job()==id:
			assert(now<2000)
			if funded<0 and s.jobs.has(id): funded = now
			# A plan is a single shared slot. Leave only after payment,
			# release any manual drive and let the clutch take over.
			if overlap and branch and remaining and funded>=0 and now>=placed+2 and not continuing:
				s.release_rim(region)
				break
			if s.jobs.size()==2:
				assert(overlap and branch and s.jobs.has(6) and s.jobs.has(7))
				timing.concurrent += DT
			if s.can_push_carriage(id) and is_inf(carriage_due): carriage_due = now+1
			var gold := s.can_push_gold(id)
			if gold and is_inf(gold_due): gold_due = now+1
			var bearing := s.bearing_ready(id)
			var shutter := s.shutter_ready(id)
			var follower := s.follower_ready()
			var opening_rail: bool = id==7 and s.seating_quay() and s.progress(7)<s.HAND_LIMIT-1e-8
			var before_mast: bool = id==7 and s.projects[3]==3 and s.seating_quay()
			var copper := s.final_stroke(id) and s.can_seat(id)
			var ring := s.bell_ring_ready()
			if not ring: ring_target = 0.0
			var lift := s.raising_bell()
			var phase := s.phase_index(id)
			# Give the player one second to react. Finish a hand stroke
			# before touching the clutch, and spend this tick on the shift.
			var prior_hand := hand
			var prior_bursts := bursts
			var prior_changes := changes
			var shifting := false
			var pushing := false
			if check_payment and now>=placed+1:
				check_payment = false
				if s.order==region and s.compare_plan().payment_gain>=1.0:
					assert(s.toggle_payment(region))
					changes += 2
					shifting = true
					last = now
			if now>=shift_due and s.couplings[id-4] and not continuing:
				shift_due = INF
				var options = s.compare_pairs(region).paths[0]
				var saving: float = options[0].finish-options[1].finish
				var later: bool = options[1].ready>options[0].ready
				if saving>=2 and (gears=="Lift" or not later):
					assert(s.fit(region,2))
					shifted = true
					shifting = true
					rested = maxf(rested,now-last)
					last = now
			if not shifting and (continuing or now>=last+1 or (id==6 and s.paddle_remaining()>1e-7 and now>=reaction)) and policy!="Automatic":
				continuing = false
				var active := false
				# Match the live clutch cutoff. A larger dead zone can strand an open fork.
				if id==4 and s.sail_remaining()>1e-7 and now>=reaction:
					if not grips.has("Sail tip"): grips["Sail tip"] = now-placed
					hand += s.turn_sail(DT*2.0)
					active = true
					continuing = true
				elif id==4 and s.pier_remaining()>1e-7 and now>=reaction:
					if s.tooling_price(region) and first_tool<0: first_tool = now-placed
					var crown := "Crown" if s.order==region else "Powered crown"
					if not grips.has(crown): grips[crown] = now-placed
					hand += s.raise_pier(s.progress(4)+DT*0.175)
					active = true
					continuing = true
				elif id==5 and s.globe_remaining()>1e-7 and now>=reaction:
					hand += s.lift_globe(s.progress(5)+DT*0.175)
					active = true
					continuing = true
				elif id==6 and s.axle_remaining()>1e-7 and now>=reaction:
					if s.order==3 and s.progress(6)>=s.AXLE_ALIGN-1e-8 and first_tool>=0 and second_tool<0:
						second_tool = now-placed
					if s.tooling_price(region) and first_tool<0: first_tool = now-placed
					hand += s.slide_axle(s.progress(6)+DT*0.175)
					active = true
					continuing = true
				elif id==6 and s.gate_remaining()>1e-7 and now>=reaction:
					if s.order==3 and s.tower_pull(3) and second_tool<0: second_tool = now-placed
					if s.tooling_price(region) and first_tool<0: first_tool = now-placed
					# A finial shares the crank's 4 rad/s travel budget.
					var lift_rate := 0.175
					if s.tower_pull(3): lift_rate = minf(lift_rate,4.*s.HAND_LIMIT/s.hand_stop(3))
					hand += s.pull_gate(s.progress(6)+DT*lift_rate)
					active = true
					continuing = true
				elif follower and now>=reaction:
					if first_tool<0: first_tool = now-placed
					hand += s.turn_follower(DT*2)
					active = true
					continuing = true
				elif shutter and now>=reaction:
					if second_tool<0: second_tool = now-placed
					hand += s.close_shutter(id,DT*2)
					active = true
					continuing = true
				elif bearing and now>=reaction:
					if first_tool<0: first_tool = now-placed
					hand += s.turn_bearing(id,DT*2)
					active = true
					continuing = true
				elif id==3 and s.bell_ring_ready() and now>=reaction:
					if s.workshop_order==3 and first_tool<0: first_tool = now-placed
					# Hand and motor share one arbor. Carry the absolute
					# grip angle across frames, including the funding tick.
					if not ring_target: ring_target = s.bell_work()
					ring_target += 2*DT
					hand += s.turn_bell_ring(ring_target)
					active = true
					continuing = true
				elif id==3 and s.raising_bell() and now>=reaction:
					hand += s.raise_yoke(s.frame_extension(s.bell_fraction())+DT)
					active = true
					continuing = true
				elif id==6 and s.paddle_remaining()>1e-7 and now>=reaction:
					if s.tooling_price(region) and first_tool<0: first_tool = now-placed
					if s.order==3 and s.projects[2]==3 and s.journals_seated() and second_tool<0: second_tool = now-placed
					var travel := s.pull_paddle(1.66*DT)
					hand += travel/s.PADDLE_RATIO
					pull += travel
					if pull>=1.66-1e-7 or s.paddle_remaining()<1e-7:
						s.release_rim(region)
						pull = 0.0
						reaction = now+DT+0.5
					active = true
					continuing = true
				elif id in [4,5,8] and s.pinion_remaining(region)>1e-7 and now>=reaction:
					if s.order==region and first_tool<0: first_tool = now-placed
					if s.dial_pinion_stage(region) and second_tool<0: second_tool = now-placed
					if s.spire_pinion(region) and not grips.has("Copper gear"): grips["Copper gear"] = now-placed
					if id==4:
						var part := "Sail shaft" if s.sail_shaft_stage(region) else "Copper gear"
						if not grips.has(part): grips[part] = now-placed
					pinion_used = true
					hand += s.turn_pinion(2*DT,region)
					active = true
					continuing = true
				elif id in [4,5,6,7,8] and s.dial_remaining(region)>1e-7 and now>=reaction:
					if id==4 and s.projects[0]==2 and not grips.has("Collar"):
						grips["Collar"] = now-placed
					# Turn the collar, roof or zodiac dial at one radian per second.
					# Report equivalent shaft work with the rim strokes.
					if s.tooling_price(region) and first_tool<0: first_tool = now-placed
					if id==8 and s.spire_stage(region) and second_tool<0: second_tool = now-placed
					if id==8 and s.order==5 and s.projects[4]==3 and not s.spire_stage(5) and not grips.has("Zodiac dial"):
						grips["Zodiac dial"] = now-placed
					if id==5 and s.order==2 and s.projects[1]==2 and pinion_used and second_tool<0: second_tool = now-placed
					var rate := 2.0 if s.socket_drive(region) else 1.0
					if region==4: rate = 3.0*s.dial_ratio(region)
					var ratio := s.dial_ratio(region)
					hand += s.turn_dial(DT*rate,region)/ratio
					active = true
					continuing = true
				elif id>=4 and s.hand_remaining(region,true)>1e-7 and now>=reaction:
					if s.footing_stage(region) and second_tool<0: second_tool = now-placed
					hand += s.turn_rim(region,DT*2,true)
					active = true
					continuing = true
				elif id<4 and s.workshop_order==id and s.can_seat(id) and (not copper or now>=reaction):
					if copper and second_tool<0: second_tool = now-placed
					hand += s.seat(id,DT*2)
					active = true
					continuing = true
				elif policy!="No roof" and ((s.can_push_roof(id) and now>=funded+1) or (s.can_push_carriage(id) and now>=carriage_due) or (gold and now>=gold_due)):
					pushing = true
					active = true
					continuing = true
				elif advice and id<4:
					var slots := s.wind_slots()
					var action := Kingdom.workshop_advice(s.workshop_times(id,slots),cutoff)
					if action==1:
						for i in slots: assert(s.queue_wind())
						bursts += 1
						clicks += slots
						active = true
					elif action==2:
						s.shift(not s.drive)
						changes += 1
						active = true
				elif policy=="Wind every 6s" and now>=spring and s.queue_wind():
					active = true
					spring = now+6
					bursts += 1
					clicks += 1
				if active:
					rested = maxf(rested,now-last)
					last = now
			var footing := s.footing_stage(region) and s.hand_remaining(region)>1e-7
			var dial_before := s.dial_remaining(region)+s.pinion_remaining(region)
			var dial_pin_before := s.dial_pinion_stage(region) or s.spire_pinion(region)
			var paddle_before := s.paddle_remaining()
			var gate := s.gate_remaining()+s.globe_remaining()+s.axle_remaining()+s.pier_remaining()+s.sail_remaining()
			if pushing:
				# Follow the projected 60 Hz grip. Only the lead over motor
				# travel advances the lift. Apply the same 4.5 rad/s input
				# through the geared follower or the copper driver.
				for sample in 15:
					var target: float = s.jobs[id].angle-s.jobs[id].left+4.5/60.0
					s.advance(1.0/60)
					var lead := s.push_roof(id,target,gold)
					roof += lead
					hand += lead
				continuing = s.can_assist(id,gold)
				last = now+DT
			else:
				s.advance(DT)
			if file:
				# Record actual progress, not attempts to turn a slipping
				# wheel. Commands are instants, hand motion spans a tick.
				var t := now-placed
				if hand>prior_hand:
					if not activity.is_empty() and activity[-1][2]=="hand" and activity[-1][1]==t:
						activity[-1][1] += DT
					else:
						activity.append([t,t+DT,"hand"])
				elif bursts>prior_bursts:
					activity.append([t,t,"wind"])
				elif shifting or changes>prior_changes:
					activity.append([t,t,"shift"])
			now += DT
			if gears!="Hold" and s.jobs.has(id) and s.phase_index(id)==1 and (phase==0 or funded<0):
				shift_due = now+1
			# Allow time to switch from the winch to the rail and from the rail to the mast.
			if (opening_rail and s.dial_remaining(4)>1e-7) or (before_mast and not s.seating_quay()):
				reaction = now+1
				continuing = false
			# Allow a fresh grip when either the footing or the paid dome opens.
			if not dial_pin_before and (s.dial_pinion_stage(region) or s.spire_pinion(region)): reaction = now+1
			if (not footing and s.footing_stage(region) and s.hand_remaining(region)>1e-7) or (id==5 and funded<0 and s.jobs.has(id) and s.hand_remaining(region,true)>1e-7):
				reaction = now+1
			if not copper and s.final_stroke(id) and s.can_seat(id): reaction = now+1
			if not shutter and s.shutter_ready(id):
				reaction = now+1
				continuing = false
			if (not follower and s.follower_ready()) or (not bearing and s.bearing_ready(id)) or (not ring and s.bell_ring_ready()) or (gate==0 and s.gate_remaining()+s.globe_remaining()+s.axle_remaining()+s.pier_remaining()+s.sail_remaining()>0) or (not lift and s.raising_bell()) or (phase==0 and s.phase_index(id)==1) or (dial_before==0 and s.dial_remaining(region)+s.pinion_remaining(region)>0) or (paddle_before==0 and s.paddle_remaining()>0):
				reaction = now+1
		if branch:
			timing.hand += hand
			if not remaining:
				while not s.jobs.is_empty():
					assert(now<2000)
					s.advance(DT)
					now += DT
				timing.fork = now-timing.bell
		rested = maxf(rested,now-last)
		if rested>longest:
			longest = rested
			peak = job
		assert(funded>=0)
		if file: file.store_csv_line([name,policy,delay,job,placed,funded-placed,now-funded,now,hand,rested,roof,first_tool,gears,int(shifted),clicks,bursts,changes,second_tool,JSON.stringify(grips) if grips else "",JSON.stringify(activity)])
	assert(s.complete(5))
	if file: print(gears," ",name," ",policy," ",delay," ",int(now/60),":%02d"%int(fmod(now,60))," max %.1f "%longest,peak)
	assert(not remaining and s.jobs.is_empty() and s.planned_job()<0)
	timing.sun = now
	timing.at_sun = s
	return timing

func _initialize():
	var mill_opening := Start.DIRECT.duplicate()
	mill_opening[2] = 0
	mill_opening[3] = 1
	var press := Start.DIRECT.duplicate()
	press.remove_at(3)
	var return_mill := press.duplicate()
	return_mill.insert(6,0)
	var folder := OS.get_environment("CAPTURE_DIR")
	assert(folder)
	DirAccess.make_dir_recursive_absolute(folder)
	file = FileAccess.open(folder.path_join("pacing.csv"),FileAccess.WRITE)
	assert(file)
	file.store_csv_line(["Route","Policy","Delay","Project","Placement","Funding time","Lift time","Completion","Hand travel","Longest time without input","Powered roof lead","First tool after rim during funding","Gearing","Shifted","Spring clicks","Wind actions","Main shifts","Second grip during funding","Named grips","Effective input intervals"])
	for gears in GEARS:
		for delay in [1.0,2.0,4.0]:
			for policy in ["Automatic","No roof","Hand only","Payment clutch","Wind every 6s","Workshop advice","Small gains","Combined"]:
				replay(Start.DIRECT,"Direct",policy,delay,gears)
				replay(mill_opening,"Mill before Works",policy,delay,gears)
				replay(press,"Second press",policy,delay,gears)
				replay(return_mill,"Mill before Windmill",policy,delay,gears)
				replay(Start.TRADE,"Trade",policy,delay,gears)
				replay(Mill.MILL_FIRST,"Early mill",policy,delay,gears)
	file.close()
	print("PASS: 432 timed routes through the Eternal Sun")
	quit()
