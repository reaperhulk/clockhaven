extends "res://tests/map_parallel.gd"
const State = preload("res://kingdom.gd")

func setup(s):
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,0,0,0]
	s.couplings = [1,1,0,0,0]
	s.bridge_gears = [State.WINDMILL_CLUTCH]
	s.brass = 10050.

func restore(s):
	var cfg := ConfigFile.new()
	for name in s.SAVE_KEYS: cfg.set_value("town",name,s.get(name))
	var disk := ConfigFile.new()
	assert(disk.parse(cfg.encode_to_text())==OK)
	var loaded := State.new()
	loaded.restore_config(disk,0.)
	return loaded

func check_precision():
	var s := State.new()
	setup(s)
	assert(s.invest(3,0,1))
	var now := s.bridge_route(4,1,0)
	var timed := s.bridge_route(4,1,1)
	var queue := s.bridge_route(4,1,2)
	assert(now.finish<timed.finish and timed.finish<queue.finish)
	assert(not now.fine and timed.fine and not queue.gears)
	assert(not s.bridge_route(4,2,1).fine)
	assert(s.stage_cut(4,1))
	var loaded = restore(s)
	assert(loaded.cut_order())
	var copy = loaded.simulation_copy()
	copy.cancel_order()
	assert(not copy.order and not copy.jobs[6].has("cut_index"))
	assert(copy.stage_after(4,1) and not copy.cut_order())
	var delay: float = loaded.funding_seconds(false)
	assert(delay>1 and delay<timed.finish)
	var paused = loaded.simulation_copy()
	assert(paused.uncouple(3))
	paused.advance_offline(60.)
	assert(paused.cut_order() and not paused.jobs.has(7))
	assert(paused.fit(3,1))
	paused.advance_offline(60.)
	assert(paused.precision_gear(1))
	loaded.advance_offline(delay-.001)
	assert(loaded.cut_order() and loaded.brass>=5150)
	loaded.advance_offline(.002)
	assert(not loaded.order and loaded.jobs.size()==2)
	loaded.advance_offline(timed.finish-delay-.001+.00001)
	assert(not loaded.jobs and loaded.precision_gear(1))
	assert(absf(loaded.brass-timed.brass)<.01)
	var step := .017
	for i in ceili(60./step): s.advance(step)
	assert(s.precision_gear(1) and s.bridge_gears.size()==2)
	var gear = restore(s)
	assert(gear.precision_gear(1))
	var base: float = gear.stall_torque()
	assert(gear.fit_bridge_gear(1,3) and gear.stall_torque()==base+3)
	assert(gear.fit_bridge_gear(1,4) and gear.stall_torque()==base and is_equal_approx(gear.bridge_yield(),.35))
	print("PASS: precision at %.3fs, %.2f brass, manual transfer and offline"%[timed.finish,timed.brass])

func check_districts():
	var checked := 0
	for id in [3,4]:
		for step in 3:
			for slot in [1,2]:
				for cash in [0,50000]:
					for fast in [false,true]:
						var s := State.new()
						setup(s)
						s.brass = cash
						s.projects[id-1] = step
						s.shift(fast)
						var path := s.district_path(id,slot)
						assert(not s.order and s.brass==cash and not s.district_run)
						assert(s.start_district(id,slot))
						var active = s.simulation_copy()
						active.advance(path.stops[0]*.5)
						var same = active.district_alternative(slot)
						assert(absf(same.finish+path.stops[0]*.5-path.finish)<.001)
						var other = active.district_alternative(3-slot,not fast)
						assert(active.output_slot(id)==slot)
						active.shift(not fast)
						if active.order: active.ordered_slot = 3-slot
						else: assert(active.fit(id,3-slot))
						active.advance_offline(other.finish+.000001)
						assert(active.complete(id) and absf(active.brass-other.brass)<.01)
						var saved = restore(s)
						assert(saved.district_run==id and saved.ordered_slot==slot)
						if not is_finite(path.finish):
							s.advance_offline(3000.)
							assert(not s.complete(id) and s.overloaded())
							continue
						saved.advance_offline(path.finish+.000001)
						assert(saved.complete(id) and not saved.district_run and not saved.order and not saved.jobs)
						assert(absf(saved.brass-path.brass)<.01)
						var t := 0.
						for at in path.stops:
							var index: int = s.projects[id-1]
							while s.projects[id-1]==index and t<at+.5:
								s.advance(.25)
								t += .25
							assert(s.projects[id-1]==index+1 and absf(t-at)<.251,str([id,slot,cash,step,t,path]))
						assert(not s.district_run and not s.jobs and not s.order and s.complete(id))
						assert(s.stall_torque()==path.torque and is_equal_approx(s.branch_rate(),path.rate))
						checked += 1
	assert(checked==48)
	var sample := State.new()
	setup(sample)
	assert(sample.start_district(3,1))
	sample.advance(.01)
	sample = restore(sample)
	assert(sample.district_run==3 and sample.jobs.has(6))
	assert(sample.stage(4,1) and not sample.district_run)
	sample.advance_offline(500.)
	assert(sample.projects==[3,3,1,1,0])
	print("PASS: ",checked," district runs with release times, handoffs and offline costs")

func run():
	if "--mill" in OS.get_cmdline_user_args():
		var shots := OS.get_environment("BRANCH_SHOTS")
		if shots: DirAccess.make_dir_recursive_absolute(shots)
		game = preload("res://main.tscn").instantiate()
		game.benchmarking = true
		root.add_child(game)
		game.set_process(false)
		await mill_comparison()
		quit()
		return
	if "--record-returns" in OS.get_cmdline_user_args():
		await record_returns(OS.get_environment("BRANCH_SHOTS"))
		quit()
		return
	if "--returns" in OS.get_cmdline_user_args():
		var path := OS.get_environment("BRANCH_SHOTS")
		if path: DirAccess.make_dir_recursive_absolute(path)
		await return_signals()
		quit()
		return
	if "--hub" in OS.get_cmdline_user_args() or "--sails" in OS.get_cmdline_user_args():
		game = preload("res://main.tscn").instantiate()
		game.benchmarking = true
		root.add_child(game)
		game.set_process(false)
		await torque_steps()
		quit()
		return
	if "--suppliers" in OS.get_cmdline_user_args():
		check_suppliers()
		game = preload("res://main.tscn").instantiate()
		game.benchmarking = true
		root.add_child(game)
		game.set_process(false)
		await supply_drag()
		quit()
		return
	check_districts()
	check_suppliers()
	if "--district-logic" in OS.get_cmdline_user_args():
		quit()
		return
	check_plans()
	check_payoff()
	check_precision()
	sweep()
	check_handoff()
	if "--logic" in OS.get_cmdline_user_args():
		quit()
		return
	var folder := OS.get_environment("BRANCH_SHOTS")
	if folder: DirAccess.make_dir_recursive_absolute(folder)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	await torque_steps()
	await supply_drag()
	if "--torque" in OS.get_cmdline_user_args():
		quit()
		return
	var s = game.state
	setup(s)
	s.brass = 1795.
	game.island.populate(s)
	game.act("home")
	game._process(1.)
	await capture("invitation")
	var tab: Vector2 = game.hud.cut_cam.district_tab(3).get_center()
	pull(3,1,true)
	move(tab)
	await capture("priority-tide",tab)
	assert(game.hud.cut_cam.district_drop(game,tab))
	var stop: Vector2 = game.hud.cut_cam.stop_box(1,0).get_center()
	move(stop)
	await capture("priority-towers",stop)
	button(stop,false)
	assert(s.district_limit==2)
	assert(s.district_run==3 and s.order==3 and not s.jobs)
	var partial = restore(s)
	partial.advance_offline(600.)
	assert(partial.projects==[3,3,2,0,0] and not partial.district_run and not partial.order)
	game.uncouple()
	assert(not s.district_run and not s.order)
	pull(3,1,true)
	move(tab)
	move(Vector2(505,312))
	button(Vector2(505,312),false)
	assert(not s.order and not s.district_run and not game.hud.cut_cam.district_menu)
	var east: Vector2 = game.hud.cut_cam.district_tab(4).get_center()
	pull(4,1,true)
	move(east)
	await capture("priority-trade",east)
	button(east,false)
	assert(s.district_run==4 and s.order==4)
	var saved = s.simulation_copy()
	game._process(s.funding_seconds(false)+.1)
	assert(s.jobs.has(7))
	await capture("priority-building")
	game.uncouple()
	assert(not s.district_run and s.jobs.has(7))
	saved.cancel_order()
	game.state = saved
	s = saved
	game.island.populate(s)
	game.act("home")
	game._process(.01)
	pull(3,1,true)
	var mill: Vector2 = game.hud.cut_cam.hub(game)
	assert(mill.is_finite())
	move(mill)
	await capture("plan",mill)
	button(mill,false)
	assert(s.pair_mode==1 and not s.jobs)
	game._process(3.)
	await capture("saving-pair")
	game._process(s.funding_seconds(s.drive)+.001)
	assert(s.cut_order() and s.jobs.has(6))
	await capture("first-paid")
	game.state = State.new()
	s = game.state
	setup(s)
	assert(s.invest(3,0,1))
	game.island.populate(s)
	game.act("home")
	game._process(1.)
	var cam = game.hud.cut_cam
	var cash: float = s.brass
	pull(4,2,true)
	var card: Vector2 = cam.card(1).get_center()
	move(card)
	await capture("wrong-pair",card)
	assert(cam.hint=="Try Reduction")
	button(card,false)
	assert(not s.order and s.brass==cash)
	pull(4,1,true)
	var hub: Vector2 = cam.hub(game)
	print("Windmill ",hub)
	assert(hub.is_finite())
	move(hub)
	await capture("windmill",hub)
	assert(cam.rows[1].fine)
	button(hub,false)
	assert(s.cut_order() and s.brass==cash)
	await capture("armed")
	var delay: float = s.funding_seconds(s.drive)
	game._process(delay+.1)
	assert(s.jobs.size()==2)
	await capture("engaged")
	game._process(8.)
	await capture("cutting")
	var finish: float = s.lift_path(s.simulation_copy(),6).finish
	print("Until final tooth ",finish)
	game._process(finish-.01)
	game._process(.011)
	assert("Precision" in game.hud.message)
	await capture("reward")
	game._process(60.)
	assert(s.precision_gear(1) and s.jobs.is_empty())
	game.hud.production.opened = true
	await capture("earned")
	var gear = game.hud.production.gears
	var start: Vector2 = gear.box(game.hud.production,game).position+Vector2(76,29)
	button(start,true)
	move(gear.socket(game,3))
	await capture("fit")
	button(gear.socket(game,3),false)
	assert(s.bridge_gears[1]==3 and s.bridge_torque()==3)
	# A funded handoff can complete one level and start the next under
	# the same job id, without any idle frame for the renderer to observe.
	game.hud.production.opened = false
	s.brass = 50000.
	var route: Dictionary = s.district_path(3,1)
	assert(s.start_district(3,1))
	game._process(.1)
	assert(s.jobs.has(6))
	game._process(route.stops[0]-.11)
	game._process(.02)
	assert(s.projects[2]==2 and s.jobs.has(6) and s.district_run==3)
	await capture("priority-handoff")
	game._process(route.finish-route.stops[0])
	assert(s.complete(3) and not s.district_run and not s.order)
	await capture("priority-complete")
	game.free()
	await return_signals()
	print("PASS: Windmill precision cam")
	quit()

func sweep():
	var tested := 0
	var matched := 0
	var staged := 0
	for region in [3,4]:
		var active: int = 7-region
		for pair in [1,2]:
			for slot in [1,2]:
				for step in 4:
					for cash in [0,1]:
						for cam in [false,true]:
							var s := State.new()
							setup(s)
							s.projects[active-1] = step
							s.projects[region-1] = 3-step
							s.matching_angle = .73*TAU
							s.brass = s.lift_price(active+3)+s.lift_price(region+3)-cash*750
							assert(s.invest(active,step,pair))
							if cam and not s.toggle_cam(active): continue
							var quote := s.bridge_route(region,slot,1)
							if not quote.get("fine",false): continue
							assert(s.stage_cut(region,slot))
							if cam: staged += 1
							var offline = restore(s)
							offline.advance_offline(quote.finish+.000001)
							assert(offline.precision_gear(1) and not offline.jobs and not offline.order)
							assert(absf(offline.brass-quote.brass)<.01)
							var before: float = quote.finish-.00001
							while before>0:
								s.advance(minf(before,.071))
								before -= .071
							assert(not s.jobs.is_empty())
							s.advance(.000011)
							assert(not s.jobs and s.precision_gear(1))
							assert(absf(s.brass-quote.brass)<.01)
							tested += 1
							if pair!=slot: matched += 1
	print("Timed cuts ",tested," including mixed ",matched," and cam shifts ",staged)
	assert(tested>30 and matched and staged)

func check_handoff():
	var s := State.new()
	setup(s)
	s.bridge_gears.append(3)
	s.matching_angle = .5*TAU
	s.brass = 20000.
	assert(s.invest(4,0,1))
	assert(s.stage_cut(3,1))
	var manual = s.simulation_copy()
	assert(manual.fit_bridge_gear(0,4))
	manual.shift(true)
	manual.wind()
	manual.advance_offline(120.)
	assert(manual.precision_gear(2))
	s.advance(1.)
	s.shift(true)
	s.wind()
	s.advance_offline(120.)
	assert(s.precision_gear(2) and not s.precision_gear(1))
	assert(s.fit_bridge_gear(2,3) and s.bridge_torque()==5)
	s.rewind()
	assert(not s.precision_mask)
	# A late drop or a new purchase must never create a free gear.
	var late := State.new()
	setup(late)
	assert(late.invest(3,0,1))
	late.advance(10.)
	assert(not late.stage_cut(4,1) and not late.order)
	var spent := State.new()
	setup(spent)
	assert(spent.invest(3,0,1) and spent.stage_cut(4,1))
	spent.brass = 0.
	spent.advance_offline(120.)
	assert(not spent.jobs and spent.projects[3]==1 and not spent.precision_mask)
	print("PASS: third gear, winding, speed, late drop and missed payment")

func check_plans():
	for first in [3,4]:
		for mode in 3:
			for cash in [1795.,10050.]:
				var s := State.new()
				setup(s)
				s.brass = cash
				var q := s.pair_route(first,1,mode)
				assert(q and is_finite(q.finish) and q.fine==(mode==1),str([first,mode,cash,q]))
				assert(s.brass==cash and not s.order and not s.jobs)
				assert(s.plan_pair(first,1,mode))
				var disk = restore(s)
				assert(disk.pair_mode==mode)
				disk.advance_offline(q.finish+.000001)
				assert(not disk.jobs and not disk.order and disk.projects.slice(2,4)==[1,1])
				assert(absf(disk.brass-q.brass)<.01)
				var cancel = s.simulation_copy()
				cancel.cancel_order()
				cancel.advance(120.)
				assert(not cancel.jobs and not cancel.projects[2] and cancel.pair_mode==-1)
				if q.wait>.01:
					s.advance(q.wait-.01)
					assert(not s.jobs and s.order==first)
				s.advance(.011)
				assert(s.jobs.has(first+3) and s.pair_mode==-1)
				s.advance(q.finish-q.wait-(.001 if q.wait>.01 else .011)+.000001)
				assert(not s.jobs and s.precision_gear(1)==q.fine and absf(s.brass-q.brass)<.01)
	print("PASS: funded and unfunded pairs, both directions, cancellation and reload")

func sun_time(s,mode: int,seat: int) -> float:
	var trial = s.simulation_copy()
	var quote: Dictionary = trial.pair_route(3,1,mode)
	assert(trial.plan_pair(3,1,mode))
	var elapsed: float = quote.finish+.0001
	trial.advance(elapsed)
	if mode==1: assert(trial.precision_gear(1) and trial.fit_bridge_gear(1,seat))
	for site in [3,3,3,4,4,4,5,5,5,5]:
		elapsed += trial._wait_for_price(trial.lift_price(site+3))
		assert(trial.invest(site,trial.projects[site-1],1))
		elapsed += trial.lift_path(trial,site+3).finish
	assert(trial.complete(5))
	return elapsed

# Compare whole districts, a two-lift head start, and the shared
# precision route above from the exact same Bell checkpoint.
func district_sun(s,first: int,limit: int) -> float:
	var trial = s.simulation_copy()
	var elapsed := 0.
	for id in [first,7-first,first]:
		if trial.complete(id): continue
		var to: int = limit if id==first and not trial.projects[id-1] else 4
		var path: Dictionary = trial.district_path(id,1,to)
		assert(is_finite(path.finish) and trial.start_district(id,1,to))
		elapsed += path.finish+.00001
		trial.advance(path.finish+.00001)
		assert(trial.projects[id-1]==to and not trial.district_run and not trial.order and not trial.jobs)
		assert(absf(trial.brass-path.brass)<.02)
	assert(trial.region_open(5) and trial.bridge_gears==s.bridge_gears)
	for step in 4:
		elapsed += trial._wait_for_price(trial.lift_price(8))
		assert(trial.invest(5,step,1))
		elapsed += trial.lift_path(trial,8).finish
	assert(trial.complete(5))
	return elapsed

func check_payoff():
	const Campaign = preload("res://tests/campaign.gd")
	for cam in [-1,0]:
		var s := State.new()
		var bell := Campaign.campaign(Campaign.DIRECT.slice(0,15),5,false,s,false,false,cam,false,State.WINDMILL_CLUTCH)
		var quick := sun_time(s,0,0)
		var torque := sun_time(s,1,3)
		var brass := sun_time(s,1,4)
		var runs := []
		for id in [3,4]:
			for limit in [2,4]:
				runs.append(district_sun(s,id,limit))
		# With the standard press, two trade stops beat committing
		# to the fleet. Twin makes the whole torque route faster.
		assert(runs[2]<runs[1] and runs[2]<runs[3] if cam<0 else runs[1]<runs[2] and runs[1]<runs[0])
		print("Districts to Sun ",runs," cam ",cam)
		print("Bell ",bell," cam ",cam," then Sun ",[quick,torque,brass])
		assert(brass<torque and torque<quick if cam<0 else torque<quick and quick<brass)

func return_signals():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	setup(s)
	game.island.populate(s)
	game.act("home")
	game._process(1.)
	assert(s.invest(3,0,1) and s.invest(4,0,2))
	# Two clutches seat in a single frame. Their different reductions
	# require different remaining drum travel for the same shaft angle.
	for id in [6,7]: s.jobs[id].left = .1*s.local_ratio(id)
	game.island.sync_sections(s)
	var docks = game.island.districts
	var start: float = s.output_angle
	game._process(.23)
	assert(s.projects==[3,3,1,1,0])
	assert(docks.returning==Vector2i(1,2))
	for mark in s.branch_stop: assert(absf(mark-start-.1)<.000001)
	assert(game.hud.branch_bonus(s,4)=="+35% brass/turn")
	var trial = s.simulation_copy()
	for step in 4:
		trial.projects[3] = step
		var prior: float = trial.yield_per_turn()
		trial.projects[3] += 1
		var gain: float = (trial.yield_per_turn()/prior-1.)*100.
		var quoted: String = game.hud.branch_bonus(trial,4)
		assert(absf(quoted.split("%")[0].to_float()-gain)<.051)
		var message: String = trial.PROJECTS[3][step]+" complete   •   "+quoted
		var width := ThemeDB.fallback_font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
		assert(width<=390.,str([message,width]))
	var count := 0
	for phase in [.22,.42,.61,.82]:
		while s.branch_travel(3)<docks.RETURN_ANGLE*phase: game._process(.02)
		var pose: Vector2 = docks.fronts
		await capture("return-%d"%count)
		assert(pose==docks.fronts)
		if count in [0,2] and DisplayServer.get_name()!="headless":
			await check_return_pixels(count==2)
		count += 1
	game._process(8.)
	assert(docks.returning==Vector2i.ZERO and docks.trace_originals.is_empty())
	print("PASS: bridge returns follow shaft motion")

# Compare the same frozen pose with and without the material override.
# Count a change at the real projected wheel centers, not a UI marker.
func check_return_pixels(hub: bool):
	var docks = game.island.districts
	var count := RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
	var glowing := root.get_texture().get_image()
	var calls := RenderingServer.get_rendering_info(count)
	docks.trace_bridge(0)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var plain := root.get_texture().get_image()
	var delta := calls-RenderingServer.get_rendering_info(count)
	docks.trace_bridge(0,game.state)
	for site in [3,4]:
		var line = docks.lines[site]
		var counts := [0,0]
		for fork in (1 if hub else 2):
			for j in (1 if hub else 2):
				var center: Vector3 = line.origin if hub else line.wheels[fork][j].global_position
				var pt := Vector2i(game.screen_point(center))
				var r := 18 if hub else 9
				for y in range(pt.y-r,pt.y+r):
					for x in range(pt.x-r,pt.x+r):
						var a := plain.get_pixel(x,y)
						var b := glowing.get_pixel(x,y)
						if (b.b-a.b if site==3 else b.g-a.g)>.17: counts[fork] += 1
		print("Return ",site," hub ",hub," pixels ",counts," draw delta ",delta)
		assert(delta==0)
		if hub: assert(counts[0]>20)
		else: assert(counts[site-3]>30 and counts[4-site]<5)

# Normal-speed replay. Engage Cloudspire as the incoming shaft closes
# the gap between the two remaining rotations. No changes to job travel.
func record_returns(folder: String):
	assert(folder and DisplayServer.get_name()!="headless")
	DirAccess.make_dir_recursive_absolute(folder)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	setup(s)
	game.island.populate(s)
	game.act("home")
	game._process(1.)
	assert(s.invest(3,0,1))
	var other: float = s.LIFTS[3][0][0]*s.work_factor()/s.gearing(2)
	while s.jobs[6].left/s.local_ratio(6)>other-2.5: game._process(.05)
	assert(s.invest(4,0,2))
	game.island.sync_sections(s)
	var delay: float = s.lift_path(s.simulation_copy(),6).finish
	game._process(delay-2.)
	game.hud.mouse = Vector2.ZERO
	for i in 240:
		game._process(1./30.)
		game.hud.queue_redraw()
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		assert(frame.save_png(folder.path_join("%03d.png"%i))==OK)
	assert(s.projects==[3,3,1,1,0] and game.island.districts.returning==Vector2i.ZERO)
	print("PASS: two live lifts at 30 frames/s")

func torque_click(p: Vector2):
	button(p,true)
	button(p,false)

func torque_forge(original):
	var tool = game.hud.production.torque
	var tab: Vector2 = tool.TAB.get_center()
	var view: Vector3 = game.focus
	var row: Vector2 = tool.forge_card(4).get_center()
	var paid: Vector2 = tool.forge_card(tool.STOCK).get_center()
	var balance: float = original.brass
	assert(tool.opened and original.overloaded() and original.drive)
	button(row,true)
	button(paid,false)
	assert(not original.forge_site and original.drive and original.brass==balance)
	for i in [4,tool.STOCK]:
		var s = original.simulation_copy()
		game.state = s
		torque_click(tab)
		var offer: Array = tool.action(game,i)
		assert(offer and offer[0]=="forge" and offer[1],str(offer))
		var eta: float = tool.forecasts[i].x
		var finish: float = tool.forecasts[i].y
		torque_click(tool.forge_card(i).get_center())
		assert(not tool.opened and not s.drive and not s.overloaded())
		assert(s.brass==balance-(90 if i==tool.STOCK else 0) and s.milling_scrap==(i==4) and s.forge_site==3)
		assert(s.base_shaft_capacity()==10. and s.output_angle==original.output_angle)
		assert(game.focus==view and s.couplings[0]==1)
		assert((eta<finish)==(i==tool.STOCK))
		var copy = restore(s)
		assert(copy.forge_stock==(2 if i==tool.STOCK else 0))
		copy.advance_offline(eta-.01)
		assert(not copy.bridge_gears and copy.sectors()==2 and copy.base_shaft_capacity()==10.)
		copy.advance(.02)
		assert(copy.bridge_gears==[3] and copy.base_shaft_capacity()==12.)
		if i==tool.STOCK:
			torque_click(tab)
			await capture("torque-stock",row)
			torque_click(tab)
			var stopped = restore(s)
			assert(stopped.route_scrap(4) and stopped.forge_stock==2)
			assert(stopped.route_scrap(0) and stopped.brass==balance-30 and not stopped.forge_stock)
			var t: float = stopped.strike_seconds()
			stopped.advance(t+.01)
			assert(stopped.sectors()==1 and not stopped.strike_at)
			assert(stopped.forge_price()==60 and stopped.order_brass_gear())
			assert(stopped.forge_stock==1)
		s.advance_offline(finish-.01)
		assert(s.jobs.has(4))
		s.advance(.02)
		assert(not s.jobs.has(4))
		print("Forge rescue | ",i," gear ",eta," | Windmill ",finish)
	game.state = original
	torque_click(tab)
	await capture("torque-forge",paid)

func check_drum_hub(s):
	var h = game.hud
	var hub: Vector2 = h.torque_hub(s,1)
	assert(hub.is_finite())
	assert(h.drum_equation(s,1)=="Shaft 5.0 × 24/16 ≈ 7.5 N·m drum")
	var old: int = game.shifts
	var view: Vector3 = game.focus
	var key: Vector2 = hub+Vector2.RIGHT*.61*800/game.zoom
	button(key,true)
	assert(game.winding_hub==1 and game.drum_pick.is_empty())
	button(key,false)
	button(hub,true)
	assert(game.connected_drag==1 and not game.drum_pick.is_empty())
	button(hub+Vector2.RIGHT*13,false)
	assert(s.drive and game.shifts==old)
	var trial = s.simulation_copy()
	game.state = trial
	var before: float = trial.drum_capacity(1,1)
	button(hub,true)
	game._process(.12)
	await capture("drum-hub-held",hub)
	var shaft: float = trial.shafts[0]
	var wallet: float = trial.brass
	button(hub,false)
	assert(not trial.drive and game.shifts==old+1 and trial.couplings[0]==1)
	assert(is_equal_approx(trial.drum_capacity(1,1),2*before))
	assert(trial.shafts[0]==shaft and trial.brass==wallet and game.focus==view)
	assert(h.drum_equation(trial,1)=="Shaft 10.0 × 24/16 ≈ 15.0 N·m drum")
	await capture("drum-hub-shift",hub)
	game.state = s
	await capture("drum-hub-ready",hub)
	var yaw: float = game.yaw
	var pitch: float = game.pitch
	var shown := 0
	for tilt in [.35,.7,1.2]:
		game.pitch = tilt
		for i in 12:
			game.yaw = yaw+i*TAU/12
			game.update_camera()
			var center: Vector2 = h.torque_hub(s,1)
			if not center.is_finite(): continue
			shown += 1
			button(center,true)
			assert(not game.drum_pick.is_empty())
			game.abort_drag()
	game.yaw = yaw
	game.pitch = pitch
	game.update_camera()
	assert(shown>=24)
	button(hub,true)
	assert(not game.drum_pick.is_empty())
	var changed = s.simulation_copy()
	game.state = changed
	button(hub,false)
	assert(changed.drive and game.shifts==old+1)
	# A drag must still select a local pair, even from the marked center.
	button(hub,true)
	var spare: Vector2 = game.screen_point(game.island.districts.lines[1].ports[1])
	move(spare)
	assert(game.pair_drop(spare)==2 and not game.holding_drum())
	button(spare,false)
	assert(changed.drive and changed.couplings[0]==2)
	game.state = s
	h.lift_times(s,1)
	var cancel := InputEventKey.new()
	cancel.keycode = KEY_ESCAPE
	cancel.pressed = true
	button(hub,true)
	assert(game.holding_drum())
	game._input(cancel)
	button(hub,false)
	assert(not game.connected_drag and s.drive and s.couplings[0]==1)
	var override = s.simulation_copy()
	game.state = override
	button(hub,true)
	assert(game.holding_drum())
	var event := InputEventKey.new()
	event.keycode = KEY_X
	event.pressed = true
	var count: int = game.shifts
	game._input(event)
	button(hub,false)
	assert(not override.drive and game.shifts==count+1)
	game.state = s
	h.lift_times(s,1)
	print("PASS: drum hub doubles torque, ",shown," of 36 views, winding and stale taps")

func verify_sail_wallets(s):
	var h = game.hud
	var table = h.sails
	assert(table.showing(h))
	for i in 4:
		var trial = s.simulation_copy()
		if i>=2: trial.shift(not trial.drive)
		assert(trial.fit(1,1+i%2))
		var finish: float = h.lift_paths[int(i>=2)][i%2].finish
		trial.advance_offline(finish-.005)
		assert(trial.jobs.has(4))
		trial.advance(.005001)
		assert(trial.complete(1))
		trial.advance(maxf(0,table.horizon-finish))
		assert(absf(trial.brass-table.wallets[i])<.002)

func sail_sweep(original):
	var h = game.hud
	var n := 0
	for speed in [false,true]:
		for winds in [0,2]:
			for funds in [0.,250.]:
				for slot in [1,2]:
					var s = original.simulation_copy()
					s.brass = funds
					s.shift(speed)
					assert(s.fit(1,slot))
					for click in winds: assert(s.queue_wind())
					game.state = s
					h.quote_age = INF
					h.lift_times(s,1)
					verify_sail_wallets(s)
					var with_order = s.compare_drop(1,true,true)
					assert(with_order.wallets.size()==4)
					for i in 4:
						assert(absf(with_order.wallets[i]-h.sails.wallets[i])<.002)
					n += 4
	game.state = original
	h.quote_age = INF
	h.lift_times(original,1)
	print("PASS: ",n," sail balances with winding and Skyport funding")

func try_sail_shift(fast):
	var h = game.hud
	var table = h.sails
	assert(table.offer(h) and h.hits.has("sail_shift"))
	var line = game.island.districts.lines[1]
	var gear: Vector2 = h.production.torque.lift.anchor(game,2,true)
	var hub: Vector2 = game.screen_point(line.origin)
	var badge: Vector2 = h.hits.sail_shift.get_center()
	var eta: float = h.lift_paths[1][1].finish
	var horizon: float = table.horizon
	var balance: float = table.wallets[3]
	var samples := PackedInt64Array()
	var baseline := PackedInt64Array()
	for i in 241:
		var start := Time.get_ticks_usec()
		fast.compare_drop(1,false)
		baseline.append(Time.get_ticks_usec()-start)
		start = Time.get_ticks_usec()
		table.refresh(fast.compare_drop(1,false,true))
		samples.append(Time.get_ticks_usec()-start)
	samples.sort()
	baseline.sort()
	print("Sail quote (us) median ",baseline[120]," → ",samples[120]," p95 ",baseline[228]," → ",samples[228])
	for p in [badge,gear]:
		var trial = fast.simulation_copy()
		game.state = trial
		var old: int = game.shifts
		button(p,true)
		assert(game.sail_pick and (p==badge or game.spare_pair==2))
		button(p,false)
		assert(not trial.drive and trial.couplings[0]==2 and game.shifts==old+1)
		assert(trial.brass==fast.brass and trial.shafts==fast.shafts)
		trial.advance(eta-.005)
		assert(trial.jobs.has(4))
		trial.advance(horizon-eta+.005)
		assert(trial.complete(1) and absf(trial.brass-balance)<.005)
		var expired = fast.simulation_copy()
		game.state = expired
		button(p,true)
		assert(game.sail_pick)
		expired.shift(false)
		button(p,false)
		assert(not expired.drive and expired.couplings[0]==1 and game.shifts==old+1)
		game.state = fast
		h.lift_times(fast,1)
	var dragged = fast.simulation_copy()
	game.state = dragged
	button(gear,true)
	move(hub)
	assert(game.hub_drop(hub))
	button(hub,false)
	assert(dragged.drive and dragged.couplings[0]==2)
	game.state = fast
	button(gear,true)
	game._process(.12)
	await capture("sails-held",gear)
	button(gear,false)
	assert(not fast.drive and fast.couplings[0]==2)
	await capture("sails-chosen")

func sail_choices(original,quote):
	for armed in [false,true]:
		var s = original.simulation_copy()
		game.state = s
		if armed: assert(s.toggle_cam(1))
		game._process(quote.seconds+.1)
		assert(s.phase_index(4)==1 and s.couplings[0]==1+int(armed))
		await capture("sails-auto" if armed else "sails-slow")
		var h = game.hud
		verify_sail_wallets(s)
		if not armed:
			sail_sweep(s)
			var fast = s.simulation_copy()
			fast.shift(true)
			game.state = fast
			await capture("sails-fast")
			print("Speed start | ",h.sails.horizon," | ",h.sails.wallets)
			verify_sail_wallets(fast)
			await try_sail_shift(fast)
			game.state = s
		game._process(3.)
		await capture("sails-rolling" if armed else "sails-wait")
	game.state = original
	game.island.populate(original)
	game.hud.quote_age = INF
	await capture("return-tower")
	print("PASS: sails comparison")

func torque_steps():
	var original = game.state
	var s := State.new()
	s.levels = [2,2,0,0]
	s.projects[0] = 2
	s.brass = 800.
	s.muted = true
	s.shift(true)
	assert(s.invest(1,2,2))
	game.state = s
	game.island.populate(s)
	game.fly_to(1)
	settle()
	var view: Vector3 = game.focus
	var tool = game.hud.production.torque
	var tab: Vector2 = tool.TAB.get_center()
	assert(s.overloaded() and tool.slow(s))
	assert(tool.margin(s.shaft_capacity(true),s.gravity())=="1.27 N·m short")
	assert(tool.margin(5.,5.)=="At stall limit")
	assert(tool.margin(5.,5.002)=="<0.01 N·m short")
	assert(tool.margin(5.,4.)=="1.00 N·m spare")
	for fast in [true,false]:
		var test = s.simulation_copy()
		test.shift(fast)
		var before: float = test.base_shaft_capacity()
		test.levels[0] += 1
		var gain: float = test.base_shaft_capacity()-before
		assert(tool.shaft_gain(test,test.MILL_TORQUE)=="+%.1f N·m base shaft"%gain)
		assert(tool.shaft_gain(test,test.TIDE_TORQUE)=="+%.1f N·m base shaft"%(test.base_shaft_capacity(3)-test.base_shaft_capacity()))
	torque_click(tab)
	button(tool.row(1).get_center(),true)
	button(tool.row(0).get_center(),false)
	assert(s.drive and s.couplings[0]==2 and not tool.opened)
	await capture("torque-alert")
	assert(tool.remedy(game)==8)
	var times := Vector2(game.hud.lift_paths[0][0].finish,game.hud.lift_paths[1][0].finish)
	assert(times.y+.25<times.x and is_equal_approx(times.y,tool.lift.paths[8].finish))
	var keys = s.simulation_copy()
	game.state = keys
	for i in 2:
		var step := InputEventKey.new()
		step.keycode = [KEY_1,KEY_X][i]
		step.pressed = true
		game._input(step)
		assert(keys.couplings[0]==1 and keys.drive==(i==0) and not keys.overloaded())
		var replay = keys.simulation_copy()
		replay.advance_offline(times[i]-.02)
		assert(replay.jobs.has(4))
		replay.advance(.04)
		assert(not replay.jobs.has(4))
	game.state = s
	print("Tower repair | Reduction then Torque | ",times)
	assert(game.hud.drum_equation(s,1)=="Shaft 5.0 × 16/24 ≈ 3.3 N·m drum")
	assert(game.hud.torque_lesson(s,1))
	var grip: Vector2 = tool.lift.anchor(game,1,true)
	assert(grip.is_finite())
	var trial = s.simulation_copy()
	game.state = trial
	torque_click(grip)
	assert(trial.couplings[0]==1 and trial.drive and trial.brass==s.brass)
	game._process(.25)
	assert(trial.speed>0 and trial.shafts[0]>s.shafts[0])
	await capture("torque-restarted")
	assert(game.hud.torque_lesson(trial,1))
	await check_drum_hub(trial)
	if "--hub" in OS.get_cmdline_user_args(): return
	var finishes := Vector2(game.hud.lift_paths[0][0].finish,game.hud.lift_paths[1][0].finish)
	var unshifted = trial.simulation_copy()
	var drum: float = trial.drum_capacity(1,1)
	var event := InputEventKey.new()
	event.keycode = KEY_X
	event.pressed = true
	game._input(event)
	assert(not trial.drive and trial.couplings[0]==1 and is_equal_approx(trial.drum_capacity(1,1),2*drum))
	var shifted = trial.simulation_copy()
	for i in 2:
		var replay = shifted if i else unshifted
		replay.advance_offline(finishes[i]-.02)
		assert(replay.jobs.has(4))
		replay.advance(.04)
		assert(not replay.jobs.has(4))
	print("Windmill replay | Speed and Torque finish times ",finishes)
	await capture("torque-shifted")
	assert(not game.hud.torque_lesson(trial,1))
	assert(game.hud.roller_lesson(trial,1))
	var quote = game.hud.lift_paths[0][0]
	await sail_choices(trial,quote)
	if "--sails" in OS.get_cmdline_user_args(): return
	var badge: Vector2 = game.hud.hits.cam2.get_center()
	var held_balance := 0.
	for armed in [false,true]:
		if armed:
			torque_click(badge)
			await capture("roller-set")
			assert(trial.cam_slot(1)==2 and game.hud.roller_lesson(trial,1))
			var inverted = game.hud.lift_paths[0][0]
			assert(is_equal_approx(inverted.finish_brass,quote.change_brass))
			assert(is_equal_approx(inverted.change_brass,quote.finish_brass))
			assert(is_equal_approx(inverted.shift_surplus,quote.shift_surplus))
		var route = trial.simulation_copy()
		var eta: float = quote.change_finish if armed else quote.finish
		var wallet: float = quote.change_brass if armed else quote.finish_brass
		route.advance_offline(eta+.00001)
		print("Roller ",armed," | ",eta,"s | ",wallet," brass vs ",route.brass)
		assert(not route.jobs.has(4) and absf(route.brass-wallet)<.01)
		if not armed:
			held_balance = route.brass
		else:
			route.advance(quote.finish-eta)
			print("Shift surplus at equal time ",quote.shift_surplus," vs ",route.brass-held_balance)
			assert(absf(route.brass-held_balance-quote.shift_surplus)<.01)
	torque_click(badge)
	assert(not trial.cam_slot(1))
	game.state = s
	await capture("torque-reset")
	print("PASS: highlighted Reduction restarts the drum without changing the main ratio")
	await trace_cam(1)
	torque_click(tab)
	assert(tool.opened)
	await capture("torque-stalled",tool.row(0).get_center())
	await torque_forge(s)
	# Try both complete rigs from the stalled tower, without visiting the
	# clutch. Playing the forecast out must preserve its chime and brass.
	var base_state = s
	for timed in [false,true]:
		var copy = s.simulation_copy()
		game.state = copy
		var card: Vector2 = tool.lift.CAM.get_center() if timed else tool.lift.BOTH.get_center()
		var path = tool.lift.paths[9 if timed else 8]
		var payout: float = tool.lift.brass if timed else 0.
		assert(is_finite(path.finish) and path.finish<tool.lift.paths[0].finish)
		assert(not timed or payout>0)
		torque_click(card)
		assert(not tool.opened and not copy.drive and copy.couplings[0]==1)
		assert(copy.cam_slot(1)==(2 if timed else 0) and copy.brass==s.brass)
		assert(copy.shafts==s.shafts and game.focus==view)
		copy = restore(copy)
		copy.advance_offline(path.seconds-.001)
		assert(copy.couplings[0]==1)
		copy.advance(.002)
		assert(copy.couplings[0]==(2 if timed else 1))
		copy.advance_offline(path.finish-path.seconds-.002)
		assert(copy.jobs.has(4))
		copy.advance(.002)
		assert(not copy.jobs.has(4) and absf(copy.finished_stamps[4]-payout)<.01)
		game.state = base_state
		torque_click(tab)
	# An old offer must expire if a different fork takes over mid-click.
	var target: Vector2 = tool.lift.CAM.get_center()
	button(target,true)
	assert(s.toggle_cam(1))
	button(target,false)
	assert(s.drive and s.cam_slot(1)==1 and not tool.opened)
	assert(s.toggle_cam(1))
	torque_click(tab)
	print("PASS: stalled Windmill, timed return, stamped brass and stale cam release")
	var cap := s.shaft_capacity(true)
	torque_click(tool.row(0).get_center())
	assert(not tool.opened and not s.drive and s.shaft_capacity(false)>cap)
	game._process(.2)
	assert(s.speed>0 and not s.overloaded())
	torque_click(tab)
	await capture("torque-options",tool.row(1).get_center())
	var before := s.drum_capacity(1,2)
	torque_click(tool.row(1).get_center())
	assert(s.couplings[0]==1 and s.drum_capacity(1,1)>before)
	s.spare_in_mill = true
	torque_click(tab)
	torque_click(tool.row(2).get_center())
	assert(s.spring_burst and s.queued_winds)
	game._process(.55)
	torque_click(tab)
	await capture("torque-boost",tool.row(3).get_center())
	var price := s.cost(0)
	var balance := s.brass
	torque_click(tool.row(3).get_center())
	assert(s.jobs.has(0) and s.jobs.has(4) and s.brass==balance-price)
	assert(game.region==1 and game.focus==view)
	s.bridge_gears = [4]
	var before_gear := s.stall_torque()
	torque_click(tab)
	await capture("torque-transfer",tool.row(4).get_center())
	torque_click(tool.row(4).get_center())
	assert(s.stall_torque()==before_gear+2 and not s.bridge_yield())
	var base := s.stall_torque()
	s.advance_offline(60.)
	assert(s.stall_torque()==base+s.MILL_TORQUE)
	var star := State.new()
	star.levels = [2,2,1,0]
	star.projects = [3,1,0,0,0]
	star.muted = true
	star.brass = 5000.
	star.shift(true)
	assert(star.invest(2,1,2))
	game.state = star
	game.island.populate(star)
	game.fly_to(2)
	settle()
	game._process(1.)
	assert(star.speed>0 and not star.overloaded() and tool.lift.warning(star,tool)==50)
	await capture("torque-ahead")
	await dome_routes(star)
	await trace_cam(2)
	await held_downshift(star)
	await recovery_press(star)
	torque_click(tab)
	await capture("torque-cam",target)
	assert(tool.opened and tool.lift.paths.has(9))
	var planned: float = tool.lift.paths[9].finish
	assert(is_finite(planned) and planned<tool.lift.paths[8].finish)
	torque_click(target)
	assert(star.cam_slot(2)==1 and not star.drive and star.couplings[1]==2)
	assert(tool.lift.warning(star,tool)<0)
	await capture("torque-armed")
	var saved = restore(star)
	saved.advance_offline(planned-.001)
	assert(saved.jobs.has(5) and saved.couplings[1]==1)
	saved.advance(.002)
	assert(not saved.jobs.has(5))
	print("PASS: forecast a moving Observatory stall and prevent it with timed Reduction")
	game.state = original
	game.island.populate(original)
	game.act("home")
	settle()
	print("PASS: remote torque controls, wind, reduction, shaft and mill")

# An individual project has no next order. Quotes must end at its
# completion whether we start during saving or with the drum moving.
func check_single_bridges():
	var checked := 0
	for site in [3,4]:
		for step in 4:
			for paid in [false,true]:
				var s := State.new()
				setup(s)
				s.projects[site-1] = step
				s.brass = 50000. if paid else 0.
				assert(s.stage(site,2))
				s.advance(.5)
				assert(s.live_district()==site and not s.district_run)
				for fast in [false,true]:
					for pair in [1,2]:
						var path := s.district_alternative(pair,fast)
						var copy = restore(s)
						copy.shift(fast)
						if paid: assert(copy.fit(site,pair))
						else: copy.ordered_slot = pair
						assert(path.price==(0 if paid else s.order_price()) and path.stops.size()==1)
						copy.advance_offline(path.finish+.000001)
						assert(copy.projects[site-1]==step+1 and not copy.order and not copy.jobs)
						assert(absf(path.brass-copy.brass)<.01 and s.output_slot(site)==2)
						checked += 1
				if paid:
					assert(s.stage(7-site,1))
					assert(not s.live_district() and not s.district_alternative(1))
	print("PASS: ",checked," one-lift forecasts including funding and shifts")

func swap_spare():
	var original = game.state
	var s := State.new()
	setup(s)
	s.projects[2] = 2
	s.shift(true)
	game.state = s
	game.island.populate(s)
	game.act("home")
	settle()
	var hub := pull(3,2,true)
	button(hub,false)
	game._process(4.)
	await capture("single-heavy")
	var line = game.island.districts.lines[3]
	var spare: Vector2 = game.screen_point(line.wheels[0][0].global_position)
	var loaded: Vector2 = game.screen_point(line.wheels[1][0].global_position)
	var selector: Vector2 = game.hud.selector_center()
	var at: float = s.progress(6)
	var cash: float = s.brass
	var pose: Transform3D = game.camera.transform
	assert(not game.map_pickup("visit3",loaded) and not game.map_pickup("visit3",hub))
	assert(s.speed>0 and not s.overloaded() and not s.district_run)
	button(spare,true)
	assert(game.swap_step==2 and game.spare_pair==1)
	move(hub)
	assert(game.map_drop(hub)==1)
	await capture("single-pair",hub)
	move(selector)
	assert(game.swap_at_selector(selector))
	await capture("single-both",selector)
	var off := Vector2(77,270)
	move(off)
	button(off,false)
	assert(s.drive and s.couplings[2]==2 and not game.region)
	button(spare,true)
	move(hub)
	button(hub,false)
	assert(s.drive and s.couplings[2]==1 and s.progress(6)==at)
	game.fit_pair(3,2)
	var eta := s.district_alternative(1,false)
	button(spare,true)
	move(selector)
	button(selector,false)
	assert(not s.drive and s.couplings[2]==1 and s.brass==cash and s.progress(6)==at)
	assert(game.camera.transform==pose and not game.region)
	await capture("single-recovered")
	# A stale release must not change the main drive or start a new lift.
	button(loaded,true)
	assert(game.swap_step==2)
	move(selector)
	game._process(eta.finish+.01)
	button(selector,false)
	assert(not s.jobs and not s.order and not s.drive and s.projects[2]==3)
	assert(game.swap_step<0 and not game.region)
	game.state = original
	game.island.populate(original)
	game.act("home")
	settle()
	print("PASS: running bridge spare, local and combined drops, cancellation and late release")

func check_suppliers():
	check_single_bridges()
	var checks := 0
	for id in [3,4]:
		for supply in [State.Supply.BEARINGS,State.Supply.AIRSHIP,State.Supply.BOTH]:
			for slot in [1,2]:
				for fast in [false,true]:
					for bank in [0.,50000.]:
						var s := State.new()
						setup(s)
						s.levels[1] = 4
						s.brass = bank
						s.shift(fast)
						var path := s.district_path(id,slot,4,supply)
						assert(not s.order and not s.bearing_site and s.district_delivery<0)
						assert(s.start_district(id,slot,4,supply))
						assert(s.brass==bank)
						assert(s.bearing_site==(id if supply!=State.Supply.AIRSHIP else 0))
						assert(s.district_delivery==(id-1 if supply!=State.Supply.BEARINGS else -1))
						var saved = restore(s)
						var elapsed := 0.
						assert(is_finite(path.finish))
						while elapsed<path.finish+.2 and not s.complete(id):
							s.advance(.25)
							elapsed += .25
						assert(s.complete(id) and absf(elapsed-path.finish)<.251)
						saved.advance_offline(elapsed)
						assert(saved.complete(id) and absf(saved.brass-s.brass)<.05)
						assert(saved.bearing_site==s.bearing_site)
						if supply==State.Supply.BOTH:
							assert(saved.bearing_site==id)
							var total := 0
							for price in s.PROJECT_COSTS[id-1]: total += price
							assert(path.price==total+s.freight_price(s.PROJECT_COSTS[id-1][id-1]))
						assert(not saved.district_run and saved.district_delivery<0)
						checks += 1
	var t := State.new()
	setup(t)
	t.projects[2] = 2
	t.brass = 8500.
	assert(not t.start_district(3,1,4,State.Supply.BEARINGS))
	assert(not t.start_district(3,1,4,State.Supply.BOTH))
	assert(not t.order and not t.bearing_site and t.brass==8500.)
	assert(t.start_district(3,1,4,State.Supply.AIRSHIP))
	assert(t.order_price()==10200 and not t.invest(3,2))
	var unpaid = restore(t)
	var hypothetical = t.stage_trial(3,2)
	assert(hypothetical.jobs[6].has("flight") and not hypothetical.brass)
	var path := t.compare_plan()
	assert(path.funding[0]>0 and is_finite(path.times[0]))
	t.cancel_order()
	assert(t.brass==8500. and not t.order and t.district_delivery<0)
	unpaid.brass = 10200.
	unpaid.advance(.01)
	assert(unpaid.jobs[6].has("flight") and unpaid.brass<10)
	var flight = restore(unpaid)
	flight.stop_district()
	flight.advance_offline(2.)
	assert(flight.jobs[6].airlift and not flight.airlift(3))
	flight.advance_offline(300.)
	assert(flight.projects[2]==3 and not flight.order)
	print("PASS: ",checks," district supply forecasts, paid flights and cancellation")

func supply_drag():
	await swap_spare()
	var original = game.state
	var s := State.new()
	setup(s)
	s.levels[1] = 4
	s.brass = 40000
	game.state = s
	game.island.populate(s)
	game.act("home")
	game._process(1.)
	var menu = game.hud.cut_cam
	var tab: Vector2 = menu.district_tab(3).get_center()
	var air: Vector2 = menu.supply_box(s.Supply.AIRSHIP).get_center()
	var bearing: Vector2 = menu.supply_box(s.Supply.BEARINGS).get_center()
	var both: Vector2 = menu.supply_box(s.Supply.BOTH).get_center()
	var trial = s.simulation_copy()
	trial.brass = 0
	game.state = trial
	pull(3,1,true)
	move(tab)
	move(air)
	await capture("district-freight",air)
	if DisplayServer.get_name()!="headless": assert(menu.forecast.finish>menu.baseline)
	var outside := Vector2(80,210)
	move(outside)
	button(outside,false)
	assert(not trial.order and trial.district_delivery<0 and not trial.bearing_site)
	trial.shift(true)
	pull(3,2,true)
	move(tab)
	await capture("district-slow",tab)
	move(both)
	assert(menu.supply_at(game,both)==s.Supply.BOTH)
	await capture("district-combined",both)
	var event := InputEventKey.new()
	event.keycode = KEY_1
	event.pressed = true
	game._input(event)
	assert(game.spare_pair==1 and not trial.order and not trial.bearing_site)
	await capture("district-switch",both)
	if DisplayServer.get_name()!="headless":
		assert(is_equal_approx(menu.forecast.finish,trial.district_path(3,1,4,s.Supply.BOTH).finish))
		assert(is_equal_approx(menu.alternatives[s.Supply.BOTH].finish,trial.district_path(3,2,4,s.Supply.BOTH).finish))
	button(both,false)
	assert(trial.ordered_slot==1 and trial.bearing_site==3 and trial.district_delivery==2 and not trial.brass)
	game._process(.01)
	assert(game.island.districts.collar_site==3)
	await capture("district-loaded")
	event.keycode = KEY_2
	game._input(event)
	assert(trial.ordered_slot==2 and trial.district_delivery==2)
	trial.brass = 50000
	trial.advance(4.)
	var at: float = trial.progress(6)
	var cash: float = trial.brass
	assert(at>0 and trial.couplings[2]==2)
	await capture("district-live")
	if DisplayServer.get_name()!="headless":
		var reduce: Vector2 = menu.live_cell(1).get_center()
		assert(is_same(game.hud.target(reduce),menu.live_key(trial,1)))
		button(reduce,true)
		button(reduce,false)
	else: game.change_district_pair(1)
	assert(not trial.drive and trial.couplings[2]==1 and trial.district_delivery==2 and trial.bearing_site==3)
	assert(trial.brass==cash and trial.progress(6)==at and not game.region)
	await capture("district-live-shift")
	if DisplayServer.get_name()!="headless":
		var fastest: Vector2 = menu.live_cell(2).get_center()
		button(fastest,true)
		button(fastest,false)
		assert(not trial.drive and trial.couplings[2]==2)
		await capture("district-fastest")
		var old: Vector2 = menu.live_cell(4).get_center()
		button(old,true)
		trial.advance(menu.live_paths[1].stops[0]+.01)
		button(old,false)
		assert(trial.projects[2]==1 and not trial.drive)
	var future = trial.district_alternative(trial.output_slot(3))
	var copy = restore(trial)
	copy.advance_offline(future.finish+.000001)
	assert(copy.complete(3) and absf(copy.brass-future.brass)<.01)
	print("PASS: live district shifts preserve progress, freight, bearings and camera")
	game.uncouple()
	assert(trial.bearing_site==3 and trial.district_delivery<0 and not trial.order)
	game.state = s
	game.island.populate(s)
	settle()
	pull(3,2,true)
	move(tab)
	move(air)
	await capture("district-air",air)
	button(air,false)
	assert(s.district_delivery==2 and not s.bearing_site and s.order==3)
	game.fit_project(3,0,1)
	assert(s.ordered_slot==1 and s.district_delivery==2 and s.district_run==3)
	game.uncouple()
	assert(not s.order and s.district_delivery<0)
	pull(3,2,true)
	move(tab)
	move(bearing)
	await capture("district-bearings",bearing)
	button(bearing,false)
	assert(s.order==3 and s.bearing_site==3 and s.district_delivery<0)
	game._process(.1)
	assert(game.island.districts.collar_site==3)
	torque_click(game.hud.production.torque.TAB.get_center())
	await capture("district-torque")
	torque_click(game.hud.production.torque.row(5).get_center())
	settle()
	assert(game.region==3 and s.district_run==3)
	game.state = original
	game.island.populate(original)
	game.act("home")
	settle()
	print("PASS: district supplier drops and Tideforge torque shortcut")

func dome_routes(star):
	var lift = game.hud.production.torque.lift
	assert(lift.dome_offer(game.hud))
	var plan = game.hud.lift_paths[0][1]
	var routes: Array = lift.routes.duplicate()
	var hub: Vector2 = game.screen_point(game.island.districts.lines[2].origin)
	var pick: Vector2 = lift.anchor(game,1,true)
	var drop: Vector2 = lift.anchor(game,2,false)
	for i in 3:
		var trial = star.simulation_copy()
		game.state = trial
		await capture("dome-start"+str(i))
		button(pick,true)
		if i==1:
			move(hub)
			move(drop)
			assert(lift.via_hub)
			move(pick)
			assert(not lift.via_hub and lift.held and not trial.twin_press)
		if i==2:
			move(hub)
			assert(lift.via_hub and not trial.twin_press)
			move(drop)
			await capture("dome-twin")
			game.abort_drag()
			button(drop,false)
			assert(not trial.twin_press and trial.drive and not trial.cam_slot(2))
			button(pick,true)
			move(hub)
		if i: move(drop)
		button(drop if i else pick,false)
		assert(trial.cam_slot(2)==1 and trial.drive==(i==0) and trial.twin_press==(i==2))
		assert(trial.brass==star.brass and trial.shafts==star.shafts)
		var eta: float = routes[i-1].finish if i else plan.change_finish
		var cash: float = routes[i-1].balance if i else plan.change_brass
		var replay = restore(trial)
		replay.advance_offline(eta-.001)
		assert(replay.jobs.has(5) and replay.twin_press==(i==2) and replay.couplings[1]==1)
		replay.advance(.00101)
		assert(not replay.jobs.has(5) and not replay.twin_press and replay.twin_until==-1)
		assert(absf(replay.brass-cash)<.01,str([cash,replay.brass]))
		print("Dome ",i," | ",eta," s | ",cash," brass")
		if i==2: await dome_press(trial,hub)
	assert(routes[1].balance>routes[0].balance and routes[1].finish>routes[0].finish and routes[1].ready<routes[0].ready)
	game.state = star
	await capture("dome-reset")

func dome_press(s,hub: Vector2):
	var lift = game.hud.production.torque.lift
	await capture("fund-twin")
	assert(lift.press_offer(game.hud) and lift.press_center(game).is_equal_approx(hub))
	var wallet: float = s.brass
	var angle: float = s.shafts[1]
	var speed: float = s.speed
	torque_click(hub)
	assert(not s.twin_press and s.twin_until==-1 and s.cam_slot(2)==1)
	assert(s.brass==wallet and s.shafts[1]==angle and s.speed==speed)
	await capture("fund-single")
	var split: float = lift.presses[0].seconds
	button(hub,true)
	assert(lift.press_pick and lift.press_offer(game.hud))
	s.advance(split+.01)
	button(hub,false)
	assert(s.phase_index(5)==1 and not s.twin_press and s.couplings[1]==1)
	await capture("fund-dome")
	torque_click(hub)
	assert(s.twin_press and s.twin_until==5)
	await capture("fund-return")
	var path = lift.presses[1]
	var loaded = restore(s)
	loaded.advance_offline(path.finish+.0001)
	assert(not loaded.twin_press and loaded.projects[1]==2 and absf(loaded.brass-path.balance)<.01)
	assert(loaded.stage(2,1))
	loaded.advance_offline(path.ready-path.finish-.001)
	assert(not loaded.jobs.has(5))
	loaded.advance(.002)
	assert(loaded.jobs.has(5))
	assert(not loaded.swap_dome_press())
	print("PASS: live press swap, chime guard and Orrery payment at ",path.ready)
	for funded in [false,true]:
		var auto = s.simulation_copy()
		auto.bridge_gears = [s.STAR_INDEX]
		if funded: auto.brass = s.PROJECT_COSTS[1][2]
		var route = lift.cost_route(auto.simulation_copy(),5)
		assert(is_finite(route.ready) and route.ready>=route.finish)
		assert((route.ready==route.finish)==funded)
		auto.advance_offline(route.ready-.0001)
		assert(auto.projects[1]==1 if funded else auto.order==2)
		auto.advance(.0002)
		assert(auto.projects[1]==2 and auto.jobs.has(5) and not auto.twin_press)
	var manual = s.simulation_copy()
	manual.twin_press = true
	assert(not manual.swap_dome_press())
	assert(manual.set_bank(4) and not manual.swap_dome_press())
	var press = game.island.press
	for twin in [false,true]:
		if s.twin_press!=twin: torque_click(hub)
		assert(s.twin_press==twin)
		for tick in 28:
			game._process(.02)
			var faces: Vector2 = lift.die_heights(press)
			var phase: float = game.island.motion*s.trains[0][0].speeds[s.Train.PRESS]
			assert(absf(faces.x-48*press.THROW*(1.-cos(phase)))<.0001)
			if tick>10: assert(absf(faces.y-faces.x-(0. if twin else 48.*press.RECESS))<.0001)
		await capture("fund-moving-"+str(int(twin)))
	print("PASS: automatic Orrery payment, press overrides and 56 die samples")
	var yaw: float = game.yaw
	var pitch: float = game.pitch
	var shown := 0
	for tilt in [.35,.7,1.2]:
		game.pitch = tilt
		for i in 12:
			game.yaw = yaw+i*TAU/12
			game.update_camera()
			game.hud.queue_redraw()
			await process_frame
			await process_frame
			var point: Vector2 = lift.press_center(game)
			if point.is_finite(): shown += 1
			else:
				if tilt==1.2 and i==9: await capture("fund-offscreen")
				point = game.hud.hits.dome_die.get_center()
			var mode: bool = s.twin_press
			torque_click(point)
			assert(s.twin_press!=mode,str([tilt,i,point,game.hud.target(point)]))
	game.yaw = yaw
	game.pitch = pitch
	game.update_camera()
	print("Orrery press | ",shown," hub taps, ",36-shown," die taps")
	assert(shown>=30)

func trace_cam(site: int):
	var s = game.state
	var lift = game.hud.production.torque.lift
	var line = game.island.districts.lines[site]
	var yaw: float = game.yaw
	var pitch: float = game.pitch
	var clear := 0
	for tilt in [.35,.7,1.2]:
		game.pitch = tilt
		for i in 12:
			game.yaw = yaw+i*TAU/12
			game.update_camera()
			var pick: Vector2 = lift.anchor(game,1,true)
			var drop: Vector2 = lift.anchor(game,2,false)
			if not pick.is_finite() or not drop.is_finite() or pick.distance_to(drop)<44: continue
			button(pick,true)
			assert(lift.aimed(game,drop),str([tilt,i,pick,drop,game.hud.target(pick)]))
			if site==2:
				for segment in 8: move(pick.lerp(drop,(segment+1)/8.))
				assert(not lift.via_hub,str(["Accidental hub",tilt,i]))
				var hub: Vector2 = game.screen_point(line.origin)
				move(hub)
				# Shallow views can route this leg across the edge of
				# the spare pair. Only the original grip clears Twin.
				for j in range(1,21): move(hub.lerp(drop,j/20.).round())
				assert(lift.via_hub and lift.aimed(game,drop),str(["Missed hub",tilt,i]))
				move(pick)
				assert(not lift.via_hub)
				move(drop)
				assert(not lift.via_hub and lift.aimed(game,drop))
			game.abort_drag()
			button(pick,false)
			clear += 1
	game.yaw = yaw
	game.pitch = pitch
	game.update_camera()
	assert(clear>=35,str(clear))
	print("Cam gesture views ",site," ",clear,"/36")
	var a: Vector2 = lift.anchor(game,1,true)
	var b: Vector2 = lift.anchor(game,2,false)
	var key := "trace-"+str(site)
	var step: int = s.projects[site-1]
	var copy = s.simulation_copy()
	game.state = copy
	await capture(key+"-offer",a)
	button(a,true)
	assert(lift.held,str([a,b,game.hud.target(a),game.port_at(a),game.spare_pair,game.connected_drag]))
	move(a.lerp(b,.5))
	await capture(key+"-pull")
	move(b)
	await capture(key+"-drop")
	assert(lift.aimed(game,b),str([a,b,game.port_at(b),game.hub_hit(b,2,true)]))
	var path = lift.paths[9]
	var quoted: float = lift.chime_torque
	var leave := InputEventKey.new()
	leave.keycode = KEY_ESCAPE
	leave.pressed = true
	game._input(leave)
	button(b,false)
	assert(copy.drive and copy.couplings[site-1]==2 and not copy.cam_slot(site))
	button(a,true)
	move(b)
	button(b,false)
	assert(not copy.drive and copy.cam_slot(site)==(2 if site==1 else 1))
	assert(copy.brass==s.brass and copy.projects[site-1]==step)
	await capture(key+"-armed")
	var motor: float = copy.output_angle
	copy.advance(path.seconds-.05)
	game._process(0.)
	assert(copy.output_angle>motor)
	var k := site-1
	assert(copy.couplings[k]==site)
	var idle: float = copy.turns[k][1-k]
	for frame in 16:
		var from: float = copy.shafts[k]
		var first: float = line.wheels[k][0].rotation.y
		var second: float = line.wheels[1-k][0].rotation.y
		game._process(.01)
		var before := angle_difference(first,line.wheels[k][0].rotation.y)
		var after := angle_difference(second,line.wheels[1-k][0].rotation.y)
		var motion: float = copy.shafts[k]-from
		assert(motion>0 and absf(before*copy.gearing(site)+after*copy.gearing(3-site)-motion)<.00001,str([frame,before,after,motion]))
		assert(absf(angle_difference(line.drums[0].rotation.z,-copy.shafts[k]))<.00001)
		if frame<4: assert(after==0 and copy.turns[k][1-k]==idle)
		if frame>6: assert(before==0 and after>0)
	assert(copy.couplings[k]==3-site and not copy.cam_slot(site))
	assert(absf(quoted-copy.drum_capacity(site,3-site))<.001)
	await capture(key+"-handoff")
	# A chime passed while holding the spare invalidates the old offer.
	if site==2:
		var late = s.simulation_copy()
		game.state = late
		game._process(0.)
		button(a,true)
		assert(lift.held)
		move(b)
		late.advance(12.)
		assert(late.phase_index(5)==1 and not lift.aimed(game,b))
		button(b,false)
		assert(late.drive and not late.cam_slot(2) and late.couplings[1]==2)
	game.state = s
	await capture(key+"-reset")
	print("PASS: physical cam drag ",site)

func mill_comparison():
	var tool = game.hud.production.torque
	var lift = tool.lift
	var samples := 0
	var longest := 0.
	var changes := Vector2(INF,-INF)
	var future := Vector2(INF,-INF)
	var original = game.state
	tool.opened = true
	for rank in [2,3,4]:
		for step in 3:
			for fast in [false,true]:
				for slot in [1,2]:
					for funded in [false,true]:
						var s := State.new()
						s.levels = [rank,2,0,0]
						s.projects[0] = step
						s.muted = true
						s.shift(fast)
						s.brass = s.PROJECT_COSTS[0][step]+(s.cost(0) if funded else 0)
						assert(s.invest(1,step,slot))
						if s.overloaded(): continue
						game.state = s
						lift.refresh(s,tool)
						assert(lift.paths.has(3) and not s.jobs.has(0) and s.workshop_order<0)
						var times: Vector2 = lift.mill_times
						var projected: float = lift.paths[3].finish
						assert(lift.followups.size()==2)
						var delta: float = lift.followups[0].finish-lift.followups[1].finish
						future.x = minf(future.x,delta)
						future.y = maxf(future.y,delta)
						for fork in 2:
							var route = s.simulation_copy()
							if fork: assert(route.buy(0) if funded else route.plan_workshop(0))
							var quote: Dictionary = lift.followups[fork]
							route.advance_offline(quote.start+.0001)
							assert(not route.jobs.has(4))
							assert(route.invest(1,step+1,1) if step<2 else route.buy(2))
							route.advance_offline(quote.finish-quote.start-.01)
							assert(route.jobs.has(quote.id))
							route.advance(.02)
							assert(not route.jobs.has(quote.id))
						var line: String = lift.mill_detail(game.hud)
						longest = maxf(longest,ThemeDB.fallback_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x)
						assert((times.x==0.)==funded)
						assert(s.buy(0) if funded else s.plan_workshop(0))
						for i in 3:
							var eta: float = [times.x,times.y,projected][i]
							if eta==0. or not is_finite(eta): continue
							var replay = s.simulation_copy()
							replay.advance_offline(eta-.01)
							assert([replay.workshop_order==0,replay.levels[0]==rank,replay.jobs.has(4)][i])
							replay.advance(.02)
							assert([replay.jobs.has(0),replay.levels[0]==rank+1,not replay.jobs.has(4)][i])
						if is_finite(projected) and is_finite(lift.current.finish):
							var gain: float = lift.current.finish-projected
							changes.x = minf(changes.x,gain)
							changes.y = maxf(changes.y,gain)
							if absf(gain)>.05: assert(line.contains("faster" if gain>0 else "slower"))
						samples += 1
	print("Gearmill | ",samples," offers | lift seconds saved ",changes," | longest line ",longest)
	tool.close()
	game.state = original
	print("Next project | seconds saved ",future)
	assert(samples==68 and longest<454 and future.x < -5 and future.y>15)
	var plan := State.new()
	plan.levels = [2,2,0,0]
	plan.projects[0] = 1
	plan.brass = 330
	plan.muted = true
	plan.shift(true)
	assert(plan.invest(1,1,1))
	game.state = plan
	game.island.populate(plan)
	game.fly_to(1)
	settle()
	var row: Vector2 = tool.row(3).get_center()
	await check_motor_pull(plan)
	await check_full_mill(plan)
	torque_click(tool.TAB.get_center())
	await capture("mill-compare",tool.TAB.get_center())
	assert(tool.opened and lift.followups.size()==2)
	var times: Vector2 = lift.mill_times
	torque_click(row)
	assert(plan.workshop_order==0 and not tool.opened)
	torque_click(tool.TAB.get_center())
	await capture("mill-saving",row)
	assert(lift.followups.is_empty() and lift.mill_times.is_equal_approx(times))
	game._process(times.x+.05)
	await capture("mill-building",row)
	assert(plan.jobs.has(0) and lift.mill_times.x==0.)
	tool.close()
	game.state = original
	print("PASS: Gearmill investment comparisons")

func check_motor_pull(plan):
	var h = game.hud
	var t = h.production.torque
	var line = game.island.districts.lines[1]
	var hub: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	var mill: Vector2 = t.MILL_SOCKET.get_center()
	var spring: Vector2 = t.SPRING_SOCKET.get_center()
	var view: Vector3 = game.focus
	await capture("pull-hover",hub)
	assert(is_same(h.target(hub),"hub") and t.pull_hint(h))
	for mode in ["outside","escape","funded","wind","buy","plan"]:
		var s = plan.simulation_copy()
		game.state = s
		if mode=="buy": s.brass = s.cost(0)
		button(hub,true)
		assert(t.pull and game.connected_drag==1)
		move(mill)
		if mode in ["plan","buy"]: await capture("pull-"+mode,mill)
		assert(t.pull_target(game,mill)==3 and not s.jobs.has(0))
		var end := mill
		if mode=="escape":
			var key := InputEventKey.new()
			key.keycode = KEY_ESCAPE
			key.pressed = true
			game._input(key)
			assert(not t.pull and not game.connected_drag)
		if mode=="outside": end = Vector2(270,109)
		if mode=="funded":
			s.brass = s.cost(0)
			assert(not t.pull_action(game,mill))
		if mode=="wind":
			end = spring
			move(end)
			await capture("pull-spring",end)
		var quote := {}
		if mode in ["wind","plan"]:
			assert(t.lift.spring_next and t.lift.followups.size()==2)
			quote = t.lift.spring_next if mode=="wind" else t.lift.followups[1]
			assert(t.lift.paths[2].finish<t.lift.paths[3].finish)
			assert(t.lift.spring_next.finish-t.lift.followups[1].finish>13.)
		var cash: float = s.brass
		var phase: float = s.shafts[0]
		button(end,false)
		assert((s.workshop_order==0)==(mode=="plan") and s.jobs.has(0)==(mode=="buy"))
		assert(s.brass==(0. if mode=="buy" else cash))
		assert((s.queued_winds>0)==(mode=="wind") and s.reserve==0.)
		assert(s.shafts[0]==phase and s.couplings[0]==1 and s.drive)
		assert(not t.pull and not game.connected_drag and game.focus==view and game.region==1)
		if quote:
			var route = s.simulation_copy()
			route.advance_offline(quote.start+.0001)
			assert(route.invest(1,2,1))
			route.advance_offline(quote.finish-quote.start-.01)
			assert(route.jobs.has(4))
			route.advance(.02)
			assert(route.complete(1))
			print("Hub release ",mode," | Windmill ",quote.finish)
	var tower := State.new()
	tower.levels = [2,2,0,0]
	tower.projects[0] = 2
	tower.brass = 800
	tower.muted = true
	assert(tower.invest(1,2,1))
	game.state = tower
	game.island.populate(tower)
	await capture("pull-tower",hub)
	button(hub,true)
	move(mill)
	assert(t.pull_action(game,mill))
	var chime: float = tower.lift_path(tower.simulation_copy(),4).seconds
	tower.advance_offline(chime+.01)
	assert(tower.phase_index(4)==1 and not t.pull_action(game,mill))
	button(mill,false)
	assert(not tower.jobs.has(0) and tower.workshop_order<0)
	game.state = plan
	game.island.populate(plan)
	await capture("pull-return",hub)
	print("PASS: working hub routes to spring or permanent motor")

func check_full_mill(plan):
	var h = game.hud
	var tool = h.production.torque
	var lift = tool.lift
	var line = game.island.districts.lines[1]
	var hub: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	var cases := 0
	var stalls := 0
	var gains := Vector2(INF,-INF)
	for district in range(1,6):
		for step in State.LIFTS[district-1].size():
			for fast in [false,true]:
				for slot in [1,2]:
					var trial := State.new()
					trial.levels = [5,3,3,1]
					trial.projects = [3 if district>1 else 0,3 if district>2 else 0,4 if district==5 else 0,4 if district==5 else 0,0]
					trial.projects[district-1] = step
					trial.brass = 100000.
					trial.shift(fast)
					assert(trial.invest(district,step,slot))
					tool.pull = {"long":true}
					lift.refresh(trial,tool)
					var gap: float = lift.long_pull.finish-lift.paths[2].finish
					if is_finite(gap):
						gains.x = minf(gains.x,gap)
						gains.y = maxf(gains.y,gap)
					for burst in [false,true]:
						var path = lift.paths[2] if burst else lift.long_pull
						var run = trial.simulation_copy()
						assert(run.spring_pull(burst))
						if lift.fork_drum.size()==2:
							var at_cam = run.simulation_copy()
							at_cam.advance_offline(path.seconds+.00001)
							assert(is_equal_approx(at_cam.drum_capacity(district,slot),lift.fork_drum[int(burst)]))
						if is_finite(path.finish):
							run.advance_offline(path.finish-.01)
							assert(run.jobs.has(district+3))
							run.advance(.02)
							assert(not run.jobs.has(district+3))
						else:
							run.advance_offline(900.)
							assert(run.jobs.has(district+3) and run.overloaded())
							stalls += 1
						cases += 1
	tool.pull = {}
	assert(cases==144 and gains.x < -1. and gains.y>1.)
	print("Full mill | ",cases," paths | ",stalls," stalls | Burst gains ",gains)
	for mode in ["burst","long","full","cancel"]:
		var live = plan.simulation_copy()
		live.levels[0] = 5
		if mode=="full": live.reserve = live.CAPACITY
		game.state = live
		game.island.populate(live)
		await capture("fork-hover",hub)
		button(hub,true)
		assert(tool.pull.has("long") and game.connected_drag==1)
		var end: Vector2 = tool.SPRING_SOCKET.get_center() if mode=="burst" else tool.MILL_SOCKET.get_center()
		move(end)
		await capture("fork-"+mode,end)
		var before: float = live.brass
		var power: float = live.reserve
		if mode=="cancel":
			live.shift(not live.drive)
			assert(not tool.pull_action(game,end))
		button(end,false)
		assert(live.spring_burst==(mode=="burst") and (live.queued_winds>0)==(mode in ["burst","long"]))
		assert(live.brass==before and live.reserve==power and not live.jobs.has(0))
	var sun := State.new()
	sun.levels = [5,3,3,1]
	sun.projects = [3,3,4,4,3]
	sun.muted = true
	sun.brass = 100000.
	sun.shift(true)
	assert(sun.invest(5,3,2))
	game.state = sun
	game.island.populate(sun)
	game.fly_to(5)
	settle()
	line = game.island.districts.lines[5]
	hub = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	await capture("sun-motor",hub)
	await reduction_pull(sun,hub)
	print("Meridian ",hub," target ",h.target(hub))
	button(hub,true)
	assert(tool.pull.has("long"))
	var end: Vector2 = tool.MILL_SOCKET.get_center()
	move(end)
	await capture("sun-fork",end)
	assert(lift.fork_drum.size()==2 and lift.fork_drum[0]>lift.fork_drum[1])
	print("Sun core | Drum torque ",lift.fork_drum," vs ",lift.fork_load)
	var predicted: float = lift.shifted_fork[0].finish
	var key := InputEventKey.new()
	key.keycode = KEY_X
	key.pressed = true
	game._input(key)
	assert(not sun.drive and tool.pull_action(game,end)==["fork",false])
	await capture("sun-shift",end)
	assert(is_equal_approx(predicted,lift.long_pull.finish))
	button(end,false)
	assert(sun.queued_winds and not sun.spring_burst)
	sun.advance_offline(predicted-.01)
	assert(sun.jobs.has(8))
	sun.advance(.02)
	assert(sun.complete(5))
	game.state = plan
	game.island.populate(plan)
	game.fly_to(1)
	settle()
	await capture("fork-return",hub)

func reduction_pull(sun,hub: Vector2):
	var h = game.hud
	var tool = h.production.torque
	var lift = tool.lift
	var key := InputEventKey.new()
	key.keycode = KEY_X
	key.pressed = true
	var focus: Vector3 = game.focus
	var line = game.island.districts.lines[5]
	for mode in ["long","cancel","stale","hub","cam","burst","shift"]:
		var s = sun.simulation_copy()
		game.state = s
		var start: Vector2 = lift.anchor(game,1,true)
		assert(start.is_finite())
		if mode=="long": await capture("reduce-hover",start)
		button(start,true)
		assert(game.spare_pair==1 and tool.pull.get("reduce",false))
		var end: Vector2 = tool.SPRING_SOCKET.get_center() if mode=="burst" else tool.MILL_SOCKET.get_center()
		if mode=="long":
			var prior: float = -line.GAP
			var idle: float = s.turns[4][0]
			var running: float = s.turns[4][1]
			for tick in 31:
				move(start.lerp(end,tick/30.))
				game._process(1./60)
				var z: float = line.shafts[0].position.z
				assert(z>=prior-.00001 and z<=-.03499)
				assert(line.shafts[1].position.z==0. and s.turns[4][0]==idle)
				prior = z
			assert(is_equal_approx(prior,-.035) and s.turns[4][1]!=running)
			lift.stamp.clear()
		move(end)
		if mode=="shift": game._input(key)
		if mode in ["long","burst","shift"]: await capture("reduce-"+mode,end)
		else: lift.refresh(s,tool)
		var path = lift.burst_pull if mode=="burst" else lift.long_pull
		assert(path.finish<lift.current.finish and lift.fork_drum.size()==2)
		assert(s.couplings[4]==2 and not s.queued_winds and not s.reserve)
		if mode=="stale":
			assert(s.toggle_cam(5))
			assert(not tool.pull_action(game,end))
		if mode=="cancel": end = Vector2(891,125)
		if mode=="hub": end = hub
		if mode=="cam": end = lift.anchor(game,2,false)
		move(end)
		var before: float = s.shafts[4]
		var balance: float = s.brass
		button(end,false)
		assert(s.shafts[4]==before and game.focus==focus and game.region==5)
		assert(not tool.pull and not game.connected_drag and s.brass==balance)
		if mode=="cam":
			assert(s.couplings[4]==2 and s.cam_slot(5)==1 and not s.drive and not s.queued_winds)
			continue
		if mode in ["stale","cancel"]:
			assert(s.couplings[4]==2 and not s.queued_winds)
			continue
		assert(s.couplings[4]==1 and s.drive==(mode!="shift"))
		if mode=="hub":
			assert(not s.queued_winds)
			continue
		assert(s.queued_winds and s.spring_burst==(mode=="burst"))
		var crossing = s.simulation_copy()
		crossing.advance_offline(path.seconds+.00001)
		assert(is_equal_approx(crossing.drum_capacity(5,1),lift.fork_drum[int(mode=="burst")]))
		s.advance_offline(path.finish-.01)
		assert(s.jobs.has(8))
		s.advance(.02)
		assert(s.complete(5))
		print("Reduction pull ",mode," | ",path.finish)
	game.state = sun
	await capture("reduce-return",hub)

# Cross the chime during a real pull. Neither timing nor rendering
# grants a free shift, advances the drum, or consumes a second die.
func held_downshift(original):
	var h = game.hud
	var lift = h.production.torque.lift
	var start: Vector2 = lift.anchor(game,1,true)
	var end: Vector2 = lift.anchor(game,2,false)
	var hub: Vector2 = game.screen_point(game.island.districts.lines[2].origin)
	for rate in [30,60,120]:
		for action in ["drop","cancel","twin","hub","late_twin","twin_cancel"]:
			var s = original.simulation_copy()
			game.state = s
			var dt: float = 1./rate
			var lead: float = s.lift_path(s.simulation_copy(),5).seconds
			s.advance(lead-2.5*dt)
			game._process(0)
			assert(s.phase_index(5)==0)
			button(start,true)
			assert(lift.held and game.spare_pair==1)
			if action in ["twin","hub","twin_cancel"]: move(hub)
			if action!="hub": move(end)
			assert(lift.via_hub==(action in ["twin","hub","twin_cancel"]))
			var direct = s.simulation_copy()
			for i in 3:
				game._process(dt)
				direct.advance(dt)
				assert(s.drive and s.couplings[1]==2 and not s.cam_slot(2))
				assert(s.shafts==direct.shafts and s.brass==direct.brass)
			assert(s.phase_index(5)==1 and not lift.held)
			if action=="late_twin":
				move(hub)
				move(end)
			var target := hub if action=="hub" else end
			if action in ["cancel","twin_cancel"]:
				var escape := InputEventKey.new()
				escape.pressed = true
				escape.keycode = KEY_ESCAPE
				game._input(escape)
			if action=="drop":
				assert(game.compound_drop(end))
				if rate==60: await capture("dome-across-chime",end)
			var twin: bool = action in ["twin","late_twin"]
			var plan = lift.recovery_twin(game) if twin else null
			if action=="twin" and rate==60: await capture("dome-twin-chime",end)
			button(target,false)
			assert(s.twin_press==twin and not s.cam_slot(2))
			var canceled: bool = action in ["cancel","twin_cancel"]
			assert(s.drive==(canceled or action=="hub") and s.couplings[1]==(2 if canceled else 1),str([rate,action,s.drive,s.couplings]))
			assert(s.shafts==direct.shafts and s.brass==direct.brass)
			if twin:
				assert(s.twin_until==5 and plan and plan.balance>h.lift_paths[1][0].finish_brass)
				if rate==60: s = restore(s)
				s.advance_offline(plan.finish-.002)
				assert(s.twin_press and s.jobs.has(5))
				s.advance(.004)
				assert(not s.twin_press and s.projects[1]==2 and absf(s.brass-plan.balance)<.2)
			elif action=="drop":
				assert(not s.overloaded())
				s.advance(40.)
				assert(s.projects[1]==2)
	game.state = original
	game._process(0)
	print("PASS: held Dome downshift across chime at 30, 60 and 120 Hz")

# Re-route a single pull without releasing. The fastest Dome and the
# earliest Orrery need not use the same press. Replay both wallets.
func recovery_press(original):
	var lift = game.hud.production.torque.lift
	var a: Vector2 = lift.anchor(game,1,true)
	var b: Vector2 = lift.anchor(game,2,false)
	var hub: Vector2 = game.screen_point(game.island.districts.lines[2].origin)
	for cash in [1886.,3350.,4500.]:
		for auto in [false,true]:
			for route in 3:
				var s = original.simulation_copy()
				game.state = s
				s.advance(25.)
				s.brass = cash
				if auto: s.bridge_gears = [s.STAR_INDEX]
				game.hud.quote_age = INF
				game._process(0)
				game.hud.lift_times(s,2)
				assert(s.can_tap_reduction(2))
				if cash==1886. and not auto and route==0: recovery_views()
				var shaft: float = s.shafts[1]
				button(a,true)
				move(b)
				assert(game.compound_drop(b) and not lift.via_hub)
				var choices: Array = lift.recovery_routes(game)
				assert(choices.size()==3 and choices[0].finish<choices[1].finish)
				assert((choices[0].ready<choices[1].ready)==(cash==4500.),str([cash,auto,choices[0].ready,choices[1].ready]))
				move(hub)
				move(b)
				assert(lift.via_hub and lift.recovery_twin(game)==choices[1])
				move(a)
				assert(not lift.via_hub and not lift.recovery_twin(game))
				if route: move(hub)
				var end := hub if route==2 else b
				move(end)
				assert(lift.via_hub==bool(route) and not s.twin_press and s.brass==cash and s.shafts[1]==shaft)
				var plan = choices[route]
				if cash==3350. and auto and route==1: await capture("dome-early-orrery",b)
				if cash==4500. and not auto and route==0: await capture("dome-funded-orrery",b)
				if cash==1886. and not auto and route==2: await capture("dome-hub-only",hub)
				button(end,false)
				assert(s.twin_press==(route==1) and s.drive==(route==2) and s.couplings[1]==1)
				var live = restore(s)
				live.advance_offline(plan.finish-.002)
				assert(live.projects[1]==1)
				live.advance(.004)
				assert(live.projects[1]==2 and not live.twin_press)
				if not auto: assert(live.stage(2,1))
				if plan.ready>plan.finish+.01:
					live.advance_offline(plan.ready-plan.finish-.004)
					assert(not live.jobs.has(5))
				live.advance(.004)
				assert(live.jobs.has(5),str([cash,auto,route,plan.ready,live.brass]))
	game.state = original
	game.hud.quote_age = INF
	game._process(0)
	print("PASS: reversible Dome press and 18 Orrery payments")

func recovery_views():
	var lift = game.hud.production.torque.lift
	var yaw: float = game.yaw
	var pitch: float = game.pitch
	var clear := 0
	for tilt in [.28,.35,.7,1.2,1.4]:
		game.pitch = tilt
		for i in 12:
			game.yaw = yaw+i*TAU/12
			game.update_camera()
			var a: Vector2 = lift.anchor(game,1,true)
			var b: Vector2 = lift.anchor(game,2,false)
			if not a.is_finite() or not b.is_finite(): continue
			var hub: Vector2 = game.screen_point(game.island.districts.lines[2].origin)
			button(a,true)
			var stroke := [b,hub,b,a,b]
			for leg in stroke.size():
				var dest: Vector2 = stroke[leg]
				var origin: Vector2 = game.pointer
				for j in range(1,21): move(origin.lerp(dest,j/20.).round())
				if dest==b: assert(game.compound_drop(b),str([tilt,i,a,b]))
				assert(lift.via_hub==(leg in [1,2]),str([tilt,i,leg,a,b,hub]))
			assert(not lift.via_hub)
			game.abort_drag()
			button(b,false)
			clear += 1
	game.yaw = yaw
	game.pitch = pitch
	game.update_camera()
	assert(clear>=58,str(clear))
	print("Recovery press views ",clear,"/60")
