extends "res://tests/rim.gd"
## Navigate the footer and fit both branches with actual pointer events.
func visit(i: int):
	var p := Vector2(968 if i==3 else 1144,752)
	assert(game.hud.target(p)=="visit"+str(i))
	button(p,true)
	button(p,false)
	settle()
	assert(game.region==i)

func capture(title: String, cursor := Vector2.INF):
	game._process(0)
	if cursor.is_finite(): game.hud.mouse = cursor
	game.hud.queue_redraw()
	await process_frame
	await process_frame
	var folder := OS.get_environment("BRANCH_SHOTS")
	if folder:
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(folder.path_join(title+".png"))==OK)

func check_rewards(maxed := false):
	var hud = game.hud
	var cases := 0
	var widest := 0.0
	for tide in 5:
		for trade in 5:
			for fast in [false,true]:
				for site in [3,4]:
					var trial = game.state.simulation_copy()
					if maxed:
						trial.levels = [5,5,5,1]
						trial.rewinds = 48
						trial.suns = 38
					trial.projects[2] = tide
					trial.projects[3] = trade
					if trial.complete(site): continue
					trial.shift(fast)
					trial.reserve = trial.CAPACITY
					var step: int = trial.projects[site-1]
					var label: Array = hud.branch_preview(trial,"visit"+str(site))
					var both: Array = hud.branch_preview(trial,null)
					var offer: String = game.north.branch_offer(trial,site)
					var reward: String = game.north.branch_reward(trial,site)
					assert(hud.TITLE.get_string_size(offer,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x<=598)
					assert(ThemeDB.fallback_font.get_string_size(reward,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x<=598)
					var predicted: float = trial.branch_rate(site)
					assert(trial.projects[site-1]==step and trial.reserve==trial.CAPACITY)
					assert(label[0].contains(trial.job_name(site+3)))
					assert(label[0].ends_with("%d brass"%trial.PROJECT_COSTS[site-1][step]))
					assert(ThemeDB.fallback_font.get_string_size(label[0],HORIZONTAL_ALIGNMENT_LEFT,-1,17).x<=475)
					widest = maxf(widest,ThemeDB.fallback_font.get_string_size(label[1],HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)
					if trial.complete(7-site): assert(hud.branch_preview(trial,null)==label)
					trial.reserve = 0.0
					var torque: float = trial.shaft_capacity(fast)
					var income: float = trial.yield_per_turn()
					var rate: float = trial.forecast(fast)
					assert(is_equal_approx(rate,trial.branch_rate()))
					trial.projects[site-1] += 1
					assert(is_equal_approx(predicted,trial.forecast(fast)))
					# Compare the map quote with the actual post-lift shaft in
					# both ratios. The spring was full when the quote was taken.
					var after: float = trial.shaft_capacity(fast)
					assert(reward.contains("+%.1f%%"%[100*(trial.yield_per_turn()/income-1)]))
					if site==3:
						assert(reward.ends_with("%.1f → %.1f N·m"%[torque,after]))
						if not trial.complete(4):
							assert(both[1].contains("(+%s N·m)"%hud.amount(after-torque)))
					else:
						assert(after==torque and reward.ends_with("%.1f N·m unchanged"%after))
					var gain := "+"+str(hud.amount(roundf(trial.forecast(fast)-rate)))
					assert(label[1].ends_with(gain+"/s"))
					if not trial.complete(7-site):
						assert(both[1].contains(trial.REGIONS[site]+" "+gain))
						assert(ThemeDB.fallback_font.get_string_size(both[1],HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=480)
					var capacity: String = hud.amount(torque)
					if site==3: capacity += " → "+hud.amount(trial.shaft_capacity(fast))
					assert(label[1].contains(capacity+" N·m"))
					assert(label[1].contains("%s → %s brass/turn" % [hud.amount(roundf(income)),hud.amount(roundf(trial.yield_per_turn()))]))
					# Compare the quote to brass actually delivered once the
					# shaft settles after the new project changes the load.
					trial.advance(60.0)
					var start: float = trial.brass
					trial.advance(10.0)
					assert(is_equal_approx(predicted,(trial.brass-start)/10.0))
					cases += 1
	assert(cases==80 and widest<=480)
	print("Branch rewards ",cases," | widest cue ",widest," px")

# Cross the completion boundary on the real queue. Include every pair
# of district cams, either direction of travel and both local ratios.
func check_overlap():
	var checked := 0
	var stalls := 0
	var widest := 0.0
	for region in [3,4]:
		var active: int = 7-region
		for step in 16:
			for mode in 8:
				var s = game.state.simulation_copy()
				s.projects[2] = step%4
				s.projects[3] = step>>2
				s.shift(bool(mode&1))
				s.brass = 100000
				assert(s.invest(active,s.projects[active-1],1+((mode>>1)&1)))
				s.advance(0.5)
				var price: int = s.PROJECT_COSTS[region-1][s.projects[region-1]]
				s.brass = price
				if mode&4:
					s.reserve = s.CAPACITY
					s.brass -= 120
				var forecast = s.compare_drop(region,true)
				assert(s.can_fund_in_parallel(region)==(forecast.paths[0][0].overlap!=null))
				assert(not s.order and s.jobs.size()==1)
				for i in 2:
					var path = forecast.paths[0][i]
					var effect = path.overlap
					if not effect: continue
					var tip: String = game.hud.overlap_tip(forecast.paths[0],i)
					widest = maxf(widest,ThemeDB.fallback_font.get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)
					if is_finite(effect.torque_finish):
						var shifted = s.simulation_copy()
						shifted.shift(false)
						if mode&4: assert(shifted.stage(region,i+1))
						else: assert(shifted.invest(region,s.projects[region-1],i+1))
						shifted.advance(effect.torque_finish-0.001)
						assert(not shifted.jobs.is_empty())
						shifted.advance(0.002)
						assert(shifted.jobs.is_empty() and not shifted.order)
					var live = s.simulation_copy()
					if mode&4: assert(live.stage(region,i+1))
					else: assert(live.invest(region,s.projects[region-1],i+1))
					var added = live.simulation_copy()
					if is_finite(path.finish):
						added.advance(path.finish-0.001)
						assert(added.jobs.has(region+3))
						added.advance(0.002)
						assert(added.projects[region-1]==s.projects[region-1]+1)
					else:
						added.advance(28800)
						assert(added.jobs.has(region+3) and added.overloaded())
					if is_finite(effect.together):
						live.advance(effect.together-0.001)
						assert(live.jobs.has(active+3))
						live.advance(0.002)
						assert(not live.jobs.has(active+3))
					else:
						live.advance(28800)
						assert(live.jobs.has(active+3) and live.overloaded() and tip.contains("stall"))
						stalls += 1
					var queued = s.simulation_copy()
					assert(queued.stage_after(region,i+1))
					queued.advance(effect.alone-.001)
					assert(queued.queued_after()==active and queued.jobs.size()==1)
					queued.advance(.002)
					assert(not queued.order and queued.jobs.size()==1 and queued.jobs.has(region+3))
					var serial = s.simulation_copy()
					serial.advance(effect.alone+0.00001)
					assert(serial.jobs.is_empty())
					assert(serial.invest(region,s.projects[region-1],i+1))
					if is_finite(effect.serial):
						queued.advance(effect.serial-effect.alone-0.002)
						assert(queued.jobs.has(region+3))
						queued.advance(.002)
						assert(queued.jobs.is_empty())
						serial.advance(effect.serial-effect.alone-0.001)
						assert(serial.jobs.has(region+3))
						serial.advance(0.002)
						assert(serial.jobs.is_empty())
					else:
						serial.advance(28800)
						assert(serial.overloaded())
					checked += 1
	print("Shared motor forecasts ",checked," | stalls ",stalls," | widest ",widest)
	assert(checked==504 and stalls==10 and widest<=480)

# Find the actual first completion on the purchase queue, then start
# the second order at that instant and straddle the forecast by 1 ms.
func check_sequence(s, first: int, eta: float, a: int, b: int):
	var live = s.simulation_copy()
	assert(live.stage(first,a))
	# An already funded order must not reuse its price as a negative
	# angular stop, even when enough remains to buy the same lift again.
	if s.brass>=2*s.PROJECT_COSTS[first-1][s.projects[first-1]]:
		var paid = live.simulation_copy()
		paid.advance(0.001)
		assert(paid.output_angle>=s.output_angle)
		assert(paid.brass>=s.brass-live.order_price())
	var low := 0.0
	var high := 600.0
	for step in 30:
		var mid := (low+high)/2
		var probe = live.simulation_copy()
		probe.advance(mid)
		if probe.projects[first-1]==s.projects[first-1]: low = mid
		else: high = mid
	live.advance(high)
	if live.jobs.has(first+3):
		assert(is_inf(eta) and live.overloaded())
		return
	assert(live.stage(7-first,b))
	live.advance(eta-high-0.001 if is_finite(eta) else 600.0)
	assert(live.jobs.has(10-first))
	if is_finite(eta):
		live.advance(0.002)
		assert(live.jobs.is_empty() and not live.order)
	else: assert(live.overloaded())

func check_sequences():
	var cases := 0
	var widest := 0.0
	var choices := {}
	for t in 4:
		for c in 4:
			for fast in [false,true]:
				for cash in [0,9200,40000]:
					var s = game.state.simulation_copy()
					s.projects[2] = t
					s.projects[3] = c
					s.brass = cash
					s.shift(fast)
					if cash==40000: assert(s.queue_wind())
					game.hud.branch_age = INF
					var title: String = game.hud.branch_sequence(s)
					widest = maxf(widest,ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)
					for first in [3,4]:
						var times: Array[float] = s.branch_times(first)
						assert(s.brass==cash and not s.order and s.jobs.is_empty())
						assert(s.projects[2]==t and s.projects[3]==c)
						var best: float = times.min()
						if title.contains(s.REGIONS[first]+" first"):
							assert(best<s.branch_times(7-first).min())
							var pair := times.find(best)
							assert(title.contains(game.hud.PAIRS[pair>>1]) and title.contains(game.hud.PAIRS[pair%2]))
							choices[first] = true
						for i in 4:
							check_sequence(s,first,times[i],1+(i>>1),1+i%2)
							cases += 1
	print("Bridge sequences ",cases," | widest ",widest)
	assert(cases==768 and choices.size()==2 and widest<=475)

func check_bridge_grips():
	var s = game.state
	var hud = game.hud
	assert(hud.bell_choice(s))
	var cash: float = s.brass
	for site in [3,4]:
		var line = game.island.districts.lines[site]
		var hub: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y).round()
		await capture("hub-"+str(site),hub)
		assert(hud.branch_grip(site) and hud.branch_hover(hud.target(hub))==Vector2i(site,0))
		var expected = s.compare_drop(site,true)
		for j in 2:
			assert(is_equal_approx(expected.times[j],hud.quote[j]))
			var wheel: Vector2 = game.screen_point(line.wheels[j][0].global_position).round()
			await capture("gear-%d-%d"%[site,j],wheel)
			assert(hud.branch_hover(hud.target(wheel))==Vector2i(site,j+1))
			button(wheel,true)
			move(hub)
			assert(game.map_drop(hub)==j+1)
			move(Vector2(50,170))
			button(Vector2(50,170),false)
			assert(s.brass==cash and s.jobs.is_empty() and not s.order)
	hud.mouse = Vector2.ZERO

func run():
	if "--forks" in OS.get_cmdline_user_args():
		game = preload("res://main.tscn").instantiate()
		game.benchmarking = true
		root.add_child(game)
		game.set_process(false)
		await shared_forks()
		quit()
		return
	replay_priority()
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	await priority_controls()
	if "--priority" in OS.get_cmdline_user_args():
		quit()
		return
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,0]
	s.projects = [3,3,0,0,0]
	s.couplings = [1,1,0,0,0]
	s.brass = 8500
	game.island.populate(s)
	game.act("home")
	game._process(4)
	# The Bell starts both cams. Finishing the camera move or waiting
	# for the announcement to expire cannot seat either bridge.
	s.levels[3] = 1
	game.finish_builds([3])
	settle()
	var docks = game.island.districts
	var origin: float = s.output_angle
	assert(game.hud.message=="Great Bell restored")
	for percent in [0,50,99,100]:
		s.output_angle = origin+docks.DOCK_SEATED*(percent+0.001)/(100*docks.CAM_RATIO)
		game._process(0)
		var preview: Array = game.hud.branch_preview(s,null)
		if percent<100:
			assert(preview[0].ends_with("%d%%" % percent))
			assert(preview[1].contains("N·m") and preview[1].contains("Steady brass/s"))
			if percent==50:
				game.hud.tick(3)
				await capture("crossings",Vector2.ZERO)
				assert(game.hud.branch_preview(s,null)==preview)
				for site in [3,4]:
					visit(site)
					assert(game.bridge_connecting())
					var cash: float = s.brass
					var key := InputEventKey.new()
					key.keycode = KEY_1
					key.pressed = true
					game._input(key)
					assert(s.brass==cash and s.jobs.is_empty() and not s.order)
				game.act("home")
				settle()
		else:
			assert(preview[0].contains("Tideforge first"))
	check_sequences()
	check_rewards()
	check_rewards(true)
	check_overlap()
	var balance: float = s.brass
	s.brass = 0
	game.hud.tick(0.11)
	await capture("low-brass",Vector2.ZERO)
	# With no cash, finishing the first lift faster can leave too
	# little brass for the second. With savings, both can go fast.
	assert(game.hud.branch_preview(s,null)[0].contains("Reduction → Overdrive"))
	s.brass = balance
	game.hud.tick(0.11)
	await capture("fork",Vector2.ZERO)
	assert(game.hud.branch_preview(s,null)[0].contains("Both in Overdrive"))
	await check_bridge_grips()
	var footer := PackedByteArray()
	for site in [3,4]:
		var target := "visit"+str(site)
		game.hud.mouse = game.hud.hits[target].get_center()
		assert(game.hud.target(game.hud.mouse)==target)
		await capture("reward"+str(site),game.hud.mouse)
		if OS.get_environment("BRANCH_SHOTS"):
			var pixels := root.get_texture().get_image().get_region(Rect2i(395,724,470,41)).get_data()
			assert(pixels!=footer,"Both bridges showed the same project")
			footer = pixels
			var pin: Vector2 = game.hud.pins[target].get_center()
			assert(game.hud.target(pin)==target)
			await capture("pin-reward"+str(site),pin)
			assert(root.get_texture().get_image().get_region(Rect2i(395,724,470,41)).get_data()==footer)
	game.hud.mouse = Vector2.ZERO
	var lines = game.island.districts.lines
	visit(3)
	s.brass = 8500
	drag(lines[3].origin,lines[3].ports[0])
	game._process(1)
	var funds: float = s.brass
	s.brass = s.PROJECT_COSTS[3][0]
	assert(game.hud.branch_status(4)=="Build in parallel")
	s.brass = funds
	assert(game.hud.branch_status(4)=="Plan in parallel")
	await capture("offer")
	# At equality payment and completion share one tooth. No overlap.
	var cutoff: float = s.PROJECT_COSTS[3][0]-s.jobs[6].left/s.local_ratio(6)*s.yield_per_turn()/TAU
	assert(cutoff>0)
	for offset in [-1,0,1]:
		s.brass = cutoff+offset
		assert(game.hud.branch_status(4).ends_with("parallel")==(offset>0))
		var trial = s.simulation_copy()
		assert(trial.stage(4,1))
		trial.advance(trial.funding_seconds(trial.drive)+0.00001)
		assert(trial.jobs.has(7) and trial.jobs.has(6)==(offset>0))
	s.brass = 0
	assert(game.hud.branch_status(4)=="Need 5150 brass")
	await capture("later")
	s.brass = funds
	visit(4)
	# If payment would miss the first lift there is no competing load.
	s.brass = 0
	for path in s.compare_drop(4,true).paths[0]: assert(not path.overlap)
	s.brass = funds
	var hub: Vector2 = game.screen_point(lines[4].origin)
	var grip: Vector2 = game.screen_point(lines[4].ports[0])
	button(grip,true)
	move(hub)
	await capture("overlap")
	game.hud.lift_times(s,4)
	assert(game.hud.tradeoff(1).contains("Floodgates"))
	assert(s.jobs.size()==1 and s.order==0)
	button(hub,false)
	assert(s.order==4 and game.hud.branch_status(4).begins_with("Planned"))
	await capture("planned")
	s.brass = s.order_price()
	game._process(1)
	assert(s.jobs.has(6) and s.jobs.has(7))
	await capture("together")
	visit(3)
	drag(lines[3].ports[0],lines[3].origin)
	assert(game.hud.branch_status(3).begins_with("Paused"))
	var single: float = s.steady_speed(s.drive)
	var held: float = s.progress(6)
	var lifting: float = s.progress(7)
	game._process(1)
	assert(s.progress(6)==held and s.progress(7)>lifting)
	await capture("paused")
	game.north.enter(game)
	settle()
	game.update_camera()
	var tide: Vector2 = game.screen_point(game.region_point(3))
	var cloud: Vector2 = game.screen_point(game.region_point(4))
	await capture("kingdom-pair",cloud)
	assert(game.north.lift_at(game,tide)==3 and game.north.lift_at(game,cloud)==4)
	assert(game.north.lift_hint(game.hud,3)[0].contains("Paused"))
	assert(game.north.lift_hint(game.hud,4)[0].contains(game.hud.rpm_text(s.lift_rpm(7))))
	var pinch := InputEventMagnifyGesture.new()
	pinch.position = tide
	pinch.factor = 1.1
	game._input(pinch)
	settle()
	await capture("kingdom-return")
	assert(game.region==3 and not game.north.browsing and s.progress(6)==held)
	drag(lines[3].origin,lines[3].ports[1])
	game._process(1)
	assert(s.progress(6)>held and s.progress(7)>lifting)
	assert(s.steady_speed(s.drive)<single)
	await heavy_pair()
	print("PASS: parallel navigation, planning, funding, pause and restart")
	quit()

func hold_heavy_pair() -> Vector2:
	var s = game.state
	s.jobs.clear()
	s.projects = [3,3,2,3,0]
	s.brass = 150000
	s.speed = 0
	s.shift(true)
	assert(s.invest(4,3,2))
	game.island.populate(s)
	game.fly_to(3)
	settle()
	game._process(0)
	var fork = game.island.districts.lines[3]
	var destination: Vector2 = game.screen_point(fork.origin)
	button(game.screen_point(fork.ports[1]),true)
	move(destination)
	assert(game.connected_drag==3)
	return destination

# At the Waterwheel cam both lifts are just too heavy for either
# local downshift alone. Free one load and the spare pair suffices.
func shared_shift():
	var s = game.state
	var map = game.north
	var funds: float = s.brass
	var slots: Array = s.couplings.duplicate()
	var shafts: Array = s.shafts.duplicate()
	map.enter(game)
	settle()
	game.update_camera()
	var hub: Vector2 = game.hud.selector_center()
	var tag: Rect2 = map.selector_tag(hub)
	assert(map.torque_pick(game.hud,hub) and map.torque_pick(game.hud,tag.get_center()))
	for id in [3,4]:
		var p: Vector2 = game.screen_point(game.region_point(id))
		assert(not tag.intersects(map.lift_tag(p,id)) and not map.lift_at(game,hub))
		assert(not map.torque_pick(game.hud,p))
		var info: Array = map.lift_hint(game.hud,id)
		assert(info[0].contains(s.REGIONS[id]))
		assert(info[0].contains("%.1f N·m available"%s.drum_capacity(id,2)))
		assert(info[0].contains("%.1f needed"%s.holding(s.jobs[id+3].drag)))
		assert(info[1].contains("%.1f N·m restarts"%s.drum_capacity(id,2,false)))
		await capture("shared-stop-"+str(id),p)
	button(hub,true)
	move(hub+Vector2(35,0))
	move(hub)
	button(hub,false)
	assert(s.drive and s.overloaded())
	for p in [hub,tag.get_center()]:
		button(p,true)
		assert(s.drive and s.overloaded())
		button(p,false)
		assert(not s.drive and not s.overloaded() and not map.torque_pick(game.hud,hub))
		assert(s.couplings==slots and s.brass==funds and s.shafts==shafts)
		var trial = s.simulation_copy()
		trial.advance(0.1)
		assert(trial.speed>0 and trial.progress(6)>s.progress(6) and trial.progress(7)>s.progress(7))
		var key := InputEventKey.new()
		key.keycode = KEY_X
		key.pressed = true
		game._input(key)
		assert(s.drive and s.overloaded())
	assert(map.browsing)
	map.action(game,"city")
	settle()
	game._process(0)
	assert(game.region==3 and not map.browsing)

func heavy_pair():
	var s = game.state
	var destination := hold_heavy_pair()
	await capture("overlap-stall")
	game.hud.lift_times(s,3)
	var warning: String = game.hud.tradeoff(2)
	print("Loaded pair guide ",warning)
	assert(warning.begins_with("Trade fleet would stall   •   X Torque → 1 Reduction"))
	var predicted: float = game.hud.lift_paths[0][0].overlap.torque_finish
	assert(s.jobs.size()==1)
	button(destination,false)
	assert(s.jobs.has(6) and s.couplings[2]==2)
	s.jobs[6].left = s.jobs[6].handoff
	assert(s.change_cam(6))
	game.island.populate(s)
	game.fly_to(3)
	settle()
	game._process(1)
	assert(s.speed==0 and s.overloaded())
	for region in [3,4]:
		assert(game.hud.branch_status(region).begins_with("Stalled"))
		var plan = s.recovery(region)
		assert(plan.main and plan.restart)
		assert(not s.can_tap_reduction(region))
	await capture("both-stalled")
	await shared_shift()
	var times = s.compare_pairs(3)
	assert(is_inf(times.times.x) and is_inf(times.times.y))
	var key := InputEventKey.new()
	key.keycode = KEY_X
	key.pressed = true
	game._input(key)
	assert(not s.drive)
	for slot in [1,2]:
		assert(absf(s.stage_seconds(3,slot)-times.torque_time[slot-1])<0.001)
	game._process(0.5)
	assert(s.speed>0 and s.progress(7)>0 and s.progress(6)>0.5)
	game._input(key)
	game._process(2)
	assert(s.speed==0)
	await capture("shift-back")
	visit(4)
	var lines = game.island.districts.lines
	drag(lines[4].ports[1],lines[4].origin)
	assert(s.couplings[3]==0 and s.overloaded())
	var held: float = s.shafts[3]
	await capture("one-stalled")
	visit(3)
	var plan = s.recovery(3)
	assert(not plan.main and not plan.release and plan.restart and plan.region==3)
	assert(s.can_tap_reduction(3))
	await capture("recover")
	var folder := OS.get_environment("BRANCH_SHOTS")
	if folder:
		var image := Image.load_from_file(folder.path_join("recover.png"))
		var source: Vector2 = game.screen_point(lines[3].ports[0])
		var hub: Vector2 = game.screen_point(lines[3].origin)
		var visible := 0
		for i in range(20,61):
			var pixel := image.get_pixelv(Vector2i(source.lerp(hub,i/100.0)))
			if pixel.g>0.75 and pixel.b>0.65 and pixel.r<0.65: visible += 1
		print("Visible reduction guide samples ",visible,"/41")
		assert(visible>=36)
	drag(lines[3].ports[0],lines[3].origin)
	game._process(1)
	assert(s.couplings[2]==1 and s.shafts[3]==held and s.speed>0)
	assert(game.hud.branch_status(3).begins_with("Lifting"))
	await capture("restarted")
	# Repeat the original approach, this time acting on the warning.
	destination = hold_heavy_pair()
	assert(game.connected_drag==3)
	game._input(key)
	assert(not s.drive and game.connected_drag==3)
	await capture("shifted-preview")
	key.keycode = KEY_1
	game._input(key)
	assert(not game.connected_drag and s.couplings[2]==1)
	button(destination,false)
	assert(s.couplings[2]==1 and s.jobs.size()==2)
	await capture("avoided")
	game.hud.lift_times(s,3)
	var tip: String = game.hud.tradeoff(2)
	print("Loaded stage comparison ",tip)
	assert(tip.contains("slower") and tip.ends_with("faster"))
	assert(not game.hud.significant(2) and game.hud.significant(1))
	s.advance(predicted-0.001)
	assert(not s.jobs.is_empty())
	s.advance(0.002)
	assert(s.jobs.is_empty())

func bridge_load(reverse := false, mill := 3, tide := 2, cloud := 2):
	var s = preload("res://kingdom.gd").new()
	s.levels = [mill,2,3,1]
	s.projects = [3,3,2,3,0]
	s.couplings = [1,1,0,0,0]
	s.brass = 30000
	s.muted = true
	for site in ([4,3] if reverse else [3,4]):
		assert(s.invest(site,s.projects[site-1],tide if site==3 else cloud))
	s.jobs[6].left = s.jobs[6].handoff
	assert(s.change_cam(6))
	return s

func priority_save(s):
	var file := ConfigFile.new()
	for k in s.SAVE_KEYS: file.set_value("town",k,s.get(k))
	var disk := ConfigFile.new()
	assert(disk.parse(file.encode_to_text())==OK)
	var loaded = s.get_script().new()
	loaded.restore_config(disk,0.)
	return loaded

func replay_priority():
	var count := 0
	for reverse in [false,true]:
		for tide in [1,2]:
			for cloud in [1,2]:
				for first in [3,4]:
					var s = bridge_load(reverse,3,tide,cloud)
					if cloud==1: assert(s.toggle_cam(4))
					var plan: Dictionary = s.bridge_finish(first)
					var angle: float = s.shafts[6-first]
					var gear: int = s.couplings[6-first]
					assert(s.give_priority(first) and not s.give_priority(7-first))
					s = priority_save(s)
					assert(s.parked_bridge()==7-first and not s.couplings[6-first])
					s.advance_offline(plan.first-.0001)
					assert(s.shafts[6-first]==angle and s.parked_bridge()==7-first)
					var checkpoint = priority_save(s)
					checkpoint.advance_offline(plan.finish-plan.first+.0002)
					assert(not checkpoint.jobs and absf(checkpoint.brass-plan.balance)<.1)
					s.advance(.0002)
					assert(s.couplings[6-first]==gear and not s.parked_bridge())
					assert(absf(s.shafts[6-first]-angle)<.001)
					var t: float = plan.first+.0001
					while t<plan.finish+.5 and s.jobs:
						s.advance(.1)
						t += .1
					assert(not s.jobs and absf(t-plan.finish)<.101)
					count += 1
	var busy = bridge_load()
	var both: Dictionary = busy.bridge_finish()
	var tide_first: Dictionary = busy.bridge_finish(3)
	assert(both.finish>2*tide_first.finish and both.gears==1 and tide_first.gears==0)
	var slow = bridge_load(false,4,2,1)
	slow.shift(true)
	assert(slow.overloaded() and is_finite(slow.bridge_finish(0,true).finish))
	assert(slow.spring_pull(true))
	slow.advance(1.)
	assert(slow.speed>0)
	# A burst already partly spent before the load came on.
	slow.reserve = 4.8
	assert(is_inf(slow.bridge_finish().finish) and is_finite(slow.bridge_finish(0,false,true).finish))
	slow.advance(600.)
	assert(not slow.reserve and slow.overloaded() and slow.speed==0.)
	print("PASS: ",count," bridge handoffs across both job orders, cams and save boundaries, plus temporary restart")

# Verify each free choice against real motion, including the two
# different drum targets and the amount left when both lifts finish.
func check_shared_offers(tool):
	var cases := 0
	for mill in [3,4]:
		for tide in [1,2]:
			for cloud in [1,2]:
				for fast in [false,true]:
					var s = bridge_load(false,mill,tide,cloud)
					s.shift(fast)
					var context := {"state":s,"region":0}
					var pick: int = tool.remedy(context)
					var p = tool.priority
					var options := {2:p.wound,6:p.routes[3],7:p.routes[4]}
					if fast: options[0] = p.shifted
					for id in p.reduced:
						options[tool.reduction_action(s,id)] = p.reduced[id]
					var best: float = p.routes[0].finish
					for plan in options.values(): best = minf(best,plan.finish)
					assert(options.has(pick) and is_finite(best) and options[pick].finish<=best+.25)
					assert(tool.action(context,pick))
					if tide==2 and cloud==2 and not fast:
						assert(pick==tool.REDUCE_TIDE and p.reduced[3].gears==1)
						assert(p.reduced[4].gears==0 and p.reduced[4].balance>p.reduced[3].balance)
					cases += 1
	print("PASS: ",cases," shared torque recommendations")

func test_reduction_cards(tool):
	var p = tool.priority
	for id in [3,4]:
		var s = bridge_load(id==4)
		game.state = s
		game.island.populate(s)
		game._process(.1)
		var tab: Vector2 = tool.TAB.get_center()
		button(tab,true)
		button(tab,false)
		assert(tool.opened)
		p.refresh(s)
		var quote: Dictionary = p.reduced[id]
		var pos: Vector2 = tool.reduction_box(id).get_center()
		var before: float = s.brass
		button(pos,true)
		button(pos,false)
		assert(not tool.opened and s.couplings[id-1]==1 and s.couplings[6-id]==2)
		assert(s.brass==before and s.shared_drive())
		var remaining: float = quote.finish
		while remaining>.1:
			s.advance(.1)
			remaining -= .1
		assert(s.jobs)
		s.advance(remaining+.000001)
		assert(not s.jobs and absf(s.brass-quote.balance)<.01 and s.bridge_gears.size()==quote.gears)

func earned_gear():
	var s = bridge_load()
	game.state = s
	game.island.populate(s)
	game.act("home")
	game._process(.1)
	var gears = game.hud.production.gears
	assert(not gears.reward_ready(game))
	s.matching_angle = TAU*s.GEAR_TURNS[0]-.001
	game._process(.2)
	assert(s.bridge_gears==[0] and gears.reward_ready(game))
	var source := Vector2(52,60)
	await capture("earned",source)
	var cash: float = s.brass
	button(source,true)
	assert(gears.slot==0 and gears.ceiling==0)
	var hub: Vector2 = gears.reward_hub(game,3)
	move(hub)
	await capture("earned-hub",hub)
	assert(gears.target(game,hub)==3,str([hub,gears.socket(game,3),gears.roof_hits]))
	move(Vector2(640,12))
	button(Vector2(640,12),false)
	assert(s.brass==cash and s.bridge_gears==[0] and gears.reward_ready(game))
	var torque: float = s.stall_torque()
	button(source,true)
	move(hub)
	button(hub,false)
	assert(s.brass==cash and s.bridge_gears==[3] and s.stall_torque()==torque+2)
	assert(not gears.reward_ready(game))
	s.cut_gears(s.GEAR_TURNS[1]*TAU)
	s.precision_mask = 2
	game.fly_to(4)
	settle()
	await capture("precision",source)
	button(source,true)
	assert(gears.slot==1 and gears.ceiling==0)
	var card: Vector2 = gears.card(game,4).get_center()
	move(card)
	await capture("precision-card",card)
	cash = s.brass
	button(card,false)
	assert(s.brass==cash and s.bridge_gears==[3,4] and is_equal_approx(s.bridge_yield(),.2))
	# If another mechanism seats the wheel while held, never pull it back.
	s.cut_gears(s.GEAR_TURNS[2]*TAU)
	button(source,true)
	assert(gears.slot==2)
	assert(s.fit_bridge_gear(2,3))
	button(card,false)
	assert(gears.slot<0 and s.bridge_gears==[3,4,3] and s.brass==cash)
	game.act("home")
	settle()
	print("PASS: fit a free bridge gear at the hub and a precision gear from Cloudspire")

func fitted_gears():
	var s = bridge_load()
	s.bridge_gears = [3,0,0]
	s.precision_mask = 2
	game.state = s
	game.island.populate(s)
	game.act("home")
	settle()
	game._process(.2)
	var map = game.island.districts
	var tide = map.lines[3]
	var cloud = map.lines[4]
	var pose := Vector3(game.pitch,game.zoom,game.yaw)
	var center: Vector3 = game.focus
	var automatic: bool = game.automatic
	game.automatic = false
	game.hud.timer = 0
	game.focus = tide.origin
	game.pitch = .91
	game.zoom = 3.6
	game.update_camera()
	assert(tide.fitted and tide.fitted.is_visible_in_tree())
	var single: ArrayMesh = tide.fitted.mesh
	await capture("one-gear")
	for index in [1,2]:
		assert(s.fit_bridge_gear(index,3))
		game._process(.05)
		var bounds: AABB = tide.fitted.mesh.get_aabb()
		assert(absf(bounds.position.y)<.0001)
		assert(absf(bounds.end.y-(.086+index*.074))<.0001)
		assert(bounds.end.x<.26 and bounds.end.z<.26)
		if index==1: await capture("two-gears")
	await capture("three-gears")
	var held: float = tide.winder.rotation.y
	var start: float = tide.head.rotation.y
	for frame in 90:
		game._process(1./60)
		assert(tide.fitted.global_basis.is_equal_approx(tide.head.global_basis))
		assert(absf(angle_difference(tide.fitted.global_rotation.y,map.pinions[3].global_rotation.y))<.0001)
		assert(tide.winder.rotation.y==held)
	assert(absf(angle_difference(start,tide.head.rotation.y))>.01)
	var gears = game.hud.production.gears
	for index in [2,1,0]:
		var point: Vector2 = gears.face(game,tide.fitted)
		await capture("grip-"+str(index),point)
		assert(gears.top_gear(game,point)==3 and game.hud.coupling_hover)
		assert(not gears.top_gear(game,gears.reward_hub(game,3)))
		assert(not gears.top_gear(game,gears.reward_hub(game,3)+Vector2(320./game.zoom,0)))
		var cash: float = s.brass
		button(point,true)
		assert(gears.slot==index and gears.valid_drag(game))
		assert(gears.target(game,point)==3)
		var dest: Vector2 = gears.card(game,4).get_center()
		move(dest)
		if index==2:
			await capture("transfer",dest)
			var cancel := InputEventKey.new()
			cancel.keycode = KEY_ESCAPE
			cancel.pressed = true
			game._input(cancel)
			button(dest,false)
			assert(gears.slot<0 and s.bridge_gears[index]==3 and s.brass==cash)
			button(point,true)
			move(dest)
		button(dest,false)
		assert(gears.slot<0 and s.bridge_gears[index]==4 and s.brass==cash)
		game._process(.05)
		assert(cloud.fitted.visible and cloud.fitted.get_parent()==cloud.head)
		if index==1: assert(tide.fitted.mesh==single)
	assert(not tide.fitted.visible)
	assert(s.fit_bridge_gear(0,s.WINDMILL_CLUTCH))
	game._process(.1)
	var auto: MeshInstance3D = game.island.windmill_coupling
	var rotor := auto.get_parent_node_3d()
	assert(auto.is_visible_in_tree() and rotor.name=="Sails")
	assert(is_equal_approx(auto.position.y,.216))
	assert(cloud.stack_key==(2<<3|1))
	game.focus = auto.global_position
	game.pitch = .46
	game.yaw = atan2(auto.global_basis.y.x,auto.global_basis.y.z)
	game.zoom = 4.4
	game.update_camera()
	game.hud.timer = 0
	await capture("auto-gear")
	var phase: float = rotor.rotation.y
	game._process(.5)
	assert(absf(angle_difference(phase,rotor.rotation.y))>.001)
	assert(auto.global_basis.is_equal_approx(rotor.global_basis))
	s.shift(true)
	game._process(10.)
	assert(s.overloaded() and s.speed==0)
	var stopped: Transform3D = cloud.fitted.global_transform
	var blades := auto.global_transform
	game._process(.5)
	assert(stopped.is_equal_approx(cloud.fitted.global_transform) and blades.is_equal_approx(auto.global_transform))
	assert(s.fit_bridge_gear(0,3))
	game._process(.1)
	assert(not auto.visible and tide.fitted.visible)
	game.pitch = pose.x
	game.zoom = pose.y
	game.yaw = pose.z
	game.focus = center
	game.automatic = automatic
	game.update_camera()
	print("PASS: three keyed bridge gears and 90 spindle samples")

func priority_controls():
	await shared_forks()
	var original = game.state
	await earned_gear()
	await fitted_gears()
	check_shared_offers(game.hud.production.torque)
	test_reduction_cards(game.hud.production.torque)
	var s = bridge_load()
	game.state = s
	game.island.populate(s)
	game.act("home")
	game._process(.1)
	var torque = game.hud.production.torque
	var p = torque.priority
	var a: Vector2 = p.hub(game,4)
	var b: Vector2 = p.hub(game,3)
	await capture("priority-offer",a)
	button(a,true)
	assert(game.priority_drag,str([a,b,game.hud.target(a),game.hud.bridge_part(a,4)]))
	move(a.lerp(b,.55))
	await capture("priority-pull")
	move(b)
	await capture("priority-drop")
	assert(p.aimed(game,b))
	var cancel := InputEventKey.new()
	cancel.keycode = KEY_ESCAPE
	cancel.pressed = true
	game._input(cancel)
	button(b,false)
	assert(s.shared_drive() and not game.priority_drag)
	button(a,true)
	move(b)
	button(b,false)
	assert(s.parked_bridge()==4)
	var angle: float = s.shafts[3]
	game._process(1.)
	await capture("priority-power")
	assert(s.shafts[3]==angle)
	assert(s.resume_bridge() and s.shared_drive())
	s.shift(true)
	game._process(3.)
	var tab: Vector2 = torque.TAB.get_center()
	button(tab,true)
	button(tab,false)
	await capture("priority-shift")
	assert(torque.opened)
	var shift: Vector2 = torque.row(0).get_center()
	button(shift,true)
	button(shift,false)
	assert(not s.drive)
	button(tab,true)
	button(tab,false)
	var choice: Vector2 = torque.choice(4).get_center()
	await capture("priority-torque",choice)
	button(choice,true)
	button(choice,false)
	assert(s.parked_bridge()==3)
	game._process(1.)
	assert(s.fit(3,1) and not s.parked_bridge() and s.shared_drive())
	s = bridge_load(false,4,2,1)
	s.shift(true)
	assert(s.spring_pull(true))
	s.advance(1.)
	s.reserve = 4.8
	game.state = s
	game.island.populate(s)
	game._process(.1)
	button(tab,true)
	button(tab,false)
	await capture("priority-burst")
	assert(torque.shared_stall(s) and torque.recommended==0)
	assert(torque.opened and is_inf(p.routes[0].finish) and is_finite(p.shifted.finish))
	var reduce: Vector2 = torque.row(1).get_center()
	var estimate: float = p.reduced[3].finish
	button(reduce,true)
	button(reduce,false)
	assert(s.couplings[2]==1 and is_equal_approx(s.bridge_finish().finish,estimate))
	game.state = original
	game.island.populate(original)
	game.act("home")
	game._process(0.)
	print("PASS: prioritize from hub and torque panel, cancel, return to parallel")

func matching_lifts():
	var s = preload("res://kingdom.gd").new()
	s.levels = [3,2,3,1]
	s.projects = [3,3,2,0,0]
	s.brass = 50000
	s.bridge_gears = [s.WINDMILL_CLUTCH]
	s.muted = true
	assert(s.invest(3,2,2) and s.invest(4,0,2))
	return s

func check_spare_quotes():
	var n := 0
	for fast in [false,true]:
		for tide in [1,2]:
			for cloud in [1,2]:
				for site in [3,4]:
					var s = matching_lifts()
					s.shift(fast)
					s.fit(3,tide)
					s.fit(4,cloud)
					s.advance(2.)
					var slot: int = 3-s.couplings[site-1]
					for target in [0,3,4]:
						var plan = s.shared_pair_path(site,slot,target)
						assert(plan and s.couplings.slice(2,4)==[tide,cloud] and s.drive==fast)
						var next = priority_save(s)
						var previous: Array = next.shafts.duplicate()
						var balance: float = next.brass
						assert(next.fit_shared(site,slot,target))
						assert(next.drive==(not fast if target==0 else fast))
						assert(next.couplings[site-1]==slot)
						assert(next.couplings[6-site]==(slot if target==7-site else s.couplings[6-site]))
						assert(next.shafts==previous and next.brass==balance)
						assert(is_equal_approx(next.drum_capacity(site,slot),plan.capacity))
						assert(is_finite(plan.finish))
						next.advance_offline(plan.finish+.000001)
						assert(not next.jobs and absf(plan.balance-next.brass)<.01)
						assert(next.bridge_gears.size()==1+plan.gears)
						n += 1
	print("PASS: ",n," shared spare gear forecasts")

func shared_forks():
	check_spare_quotes()
	var original = game.state
	var s = matching_lifts()
	game.state = s
	game.island.populate(s)
	game.act("home")
	settle()
	game._process(2.)
	var pr = game.hud.production.torque.priority
	var spare: Vector2 = game.screen_point(game.island.districts.lines[3].wheels[0][0].global_position)
	var local: Vector2 = pr.hub(game,3)
	var far: Vector2 = pr.hub(game,4)
	var selector: Vector2 = game.hud.selector_center()
	var pose: Transform3D = game.camera.transform
	var angles: Array = s.shafts.duplicate()
	var cash: float = s.brass
	await capture("shared-ready",spare)
	button(spare,true)
	assert(game.shared_spare and game.connected_drag==3)
	move(local)
	await capture("shared-local",local)
	assert(pr.destination(game,local)==3)
	move(selector)
	await capture("shared-center",selector)
	assert(pr.destination(game,selector)==0)
	move(far)
	await capture("shared-match",far)
	assert(pr.destination(game,far)==4)
	pr.quote_spare(game)
	assert(pr.options[3].gears==0 and pr.options[4].gears==1)
	assert(pr.options[3].balance>pr.options[4].balance and pr.options[4].finish<pr.baseline.finish)
	var cancel := InputEventKey.new()
	cancel.keycode = KEY_ESCAPE
	cancel.pressed = true
	game._input(cancel)
	button(far,false)
	assert(not game.shared_spare and s.couplings.slice(2,4)==[2,2])
	for target in [local,selector,far]:
		game.state = s.simulation_copy()
		button(spare,true)
		move(target)
		button(target,false)
		assert(game.state.shafts==angles and game.state.brass==cash and game.camera.transform==pose)
		assert(game.state.drive==(target==selector))
		assert(game.state.couplings.slice(2,4)==[1,1 if target==far else 2])
	game._process(pr.options[4].finish+.001)
	assert(not game.state.jobs and game.state.bridge_gears==[s.WINDMILL_CLUTCH,0])
	await capture("shared-reward")
	var earned = game.state
	var source := Vector2(52,60)
	for site in [3,4]:
		game.state = priority_save(earned)
		var gears = game.hud.production.gears
		assert(gears.reward_ready(game))
		var dest: Vector2 = gears.reward_hub(game,site)
		var before: float = game.state.brass
		button(source,true)
		move(dest)
		await capture("shared-fit"+str(site),dest)
		button(dest,false)
		assert(game.state.bridge_gears[1]==site and game.state.brass==before)
		if site==3: assert(game.state.stall_torque()==earned.stall_torque()+2.)
		else: assert(is_equal_approx(game.state.bridge_yield(),earned.bridge_yield()+.15))
	# A completing drum must retire the held fork, even if the other
	# bridge remains active when the pointer reaches the selector.
	game.state = s
	game.island.populate(s)
	game.act("home")
	settle()
	await capture("shared-before-finish")
	button(spare,true)
	move(selector)
	assert(game.shared_spare)
	game._process(s.lift_path(s.simulation_copy(),7).finish+.01)
	assert(not game.shared_spare and not s.shared_drive())
	button(selector,false)
	assert(not s.drive and s.couplings[2]==2)
	var heavy = preload("res://kingdom.gd").new()
	heavy.levels = [3,2,3,1]
	heavy.projects = [3,3,2,3,0]
	heavy.muted = true
	heavy.brass = 50000
	heavy.bridge_gears = [heavy.WINDMILL_CLUTCH]
	assert(heavy.invest(3,2,1) and heavy.invest(4,3,1))
	heavy.shift(true)
	game.state = heavy
	game.island.populate(heavy)
	game.act("home")
	settle()
	game._process(2.)
	await capture("shared-loaded")
	var high: Vector2 = game.screen_point(game.island.districts.lines[3].wheels[1][0].global_position)
	button(high,true)
	move(local)
	assert(game.shared_spare and is_inf(heavy.shared_pair_path(3,2,3).finish))
	await capture("shared-stall",local)
	button(local,false)
	assert(heavy.drive and heavy.couplings.slice(2,4)==[1,1])
	game.state = original
	game.island.populate(original)
	game.act("home")
	settle()
	print("PASS: both bridge hubs and selector keep shaft angles, payment and camera")
