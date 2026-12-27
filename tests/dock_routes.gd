extends "res://tests/north_input.gd"

func replay(s, site: int, fast: bool) -> float:
	var trial = s.simulation_copy()
	trial.shift(fast)
	var elapsed := 0.
	for id in [site,2]:
		assert(trial.buy(id) or trial.plan_workshop(id))
		while trial.planned_job()>=0 or trial.jobs:
			trial.advance(.05)
			elapsed += .05
			assert(elapsed<120.)
	assert(trial.region_open(2))
	return elapsed

func quotes(s):
	assert(s.dock_routes() and not s.available(2))
	var worst := 0.
	for bank in [0,76,104,410]:
		for cam in [-1,0,1,2,3]:
			var trial = s.simulation_copy()
			trial.brass = bank
			if cam<=0: trial.twin_press = cam==-1
			else:
				assert(trial.set_press_cam(cam))
				trial.queued_winds = 2
			for fast in [false,true]:
				var pair := Vector2.ZERO
				for site in 2:
					pair[site] = trial.dock_quote(site,fast)
					var actual := replay(trial,site,fast)
					worst = maxf(worst,absf(pair[site]-actual))
				if cam==0 and bank in [0,410]:
					print("Dock seconds | brass ",bank," speed ",fast," mill / press ",pair)
					assert((pair.x<pair.y)==(fast or bank==410))
	assert(worst<.11,str(worst))
	print("80 dock routes | worst error ",worst)

func payment(s):
	# A parallel press can still supply a planned dock. Once paid,
	# the purchase price stays fixed for the reserve cam and saves.
	for paid in [false,true]:
		var trial = s.simulation_copy()
		trial.levels[0] = 4
		trial.brass = 494 if paid else 104
		assert(trial.buy(1))
		if paid: assert(trial.buy(2))
		else: assert(trial.plan_workshop(2))
		var cfg := ConfigFile.new()
		for k in trial.SAVE_KEYS: cfg.set_value("town",k,trial.get(k))
		var loaded = trial.get_script().new()
		loaded.restore_config(cfg,0.)
		if paid:
			assert(loaded.jobs[2].price==390)
		else:
			loaded.advance_offline(12.)
			assert(loaded.levels[1]==2 and loaded.order_price()==300)
		loaded.advance_offline(90.)
		assert(loaded.region_open(2) and not loaded.separate_bearing())

func opening_paths():
	for fast in [false,true]:
		for route in [[0,0],[0,1],[1,0]]:
			var s = preload("res://kingdom.gd").new()
			s.levels = [1,1,0,0]
			s.brass = 0.
			s.shift(fast)
			var elapsed := 0.
			var sun := INF
			for site in route:
				assert(s.buy(site,true) or s.plan_workshop(site))
				elapsed += s.workshop_elapsed(site).y
				if s.region_open(1): sun = minf(sun,elapsed)
			assert(is_finite(sun))
			for step in 3:
				assert(s.stage(1,1))
				while s.projects[0]<=step:
					s.advance(.05)
					elapsed += .05
					assert(elapsed<600)
			for site in ([0,1] if s.dock_routes() else [-1]):
				var trial = s.simulation_copy()
				if site>=0: assert(trial.link_dock(site))
				else: assert(trial.buy(2,true) or trial.plan_workshop(2))
				var end := elapsed
				while not trial.region_open(2):
					trial.advance(.05)
					end += .05
					assert(end<800)
				print("Opening ",route," fast ",fast," supplier ",site," | Sunwheel %.1f Windmill %.1f Skyport %.1f shaft %.1f brass/s %.1f"%[sun,elapsed,end,trial.base_shaft_capacity(),trial.branch_rate()])

func check_dock_angles():
	var angle: float = game.yaw
	var pitch: float = game.pitch
	var clear := 0
	for tilt in [.3,.55,.85,1.2]:
		game.pitch = tilt
		for step in 24:
			game.yaw = step*TAU/24
			game.update_camera()
			game.start = game.screen_point(game.bench_source())
			var dock: Vector2 = game.screen_point(game.mount_point(2))
			for site in 2:
				game.dock_via = site
				if not game.dock_target().is_finite(): continue
				clear += 1
				var roof: Vector2 = game.screen_point(game.mount_point(site))
				for edge in 12:
					var to: Vector2 = dock+Vector2.from_angle(edge*TAU/12)*game.bearing_radius()
					assert(Geometry2D.get_closest_point_to_segment(roof,game.start,to).distance_to(roof)>game.bearing_radius()*.85)
	game.pitch = pitch
	game.yaw = angle
	game.update_camera()
	game.start = game.screen_point(game.bench_source())
	game.dock_via = -1
	print("Dock | ",clear," clear routes across 96 camera angles")
	assert(clear>0 and clear<192)

func trace_dock():
	opening_paths()
	for site in 2:
		for fast in [false,true]:
			for bank in [0,500]:
				var s = preload("res://kingdom.gd").new()
				game.state = s
				s.muted = true
				s.levels = [3,1,0,0]
				s.projects[0] = 3
				s.shift(fast)
				game.island.populate(s)
				game.fly_to(0)
				settle()
				s.brass = bank
				game.hud.timer = 0.
				await capture("dock-start")
				var start: Vector2 = game.screen_point(game.bench_source())
				var stop: Vector2 = game.screen_point(game.mount_point(site))
				var dock: Vector2 = game.screen_point(game.mount_point(2))
				var eta: float = s.dock_quote(site,fast)
				var total: int = s.cost(site)+s.COSTS[2]+(s.JACK_PRICE if not site else 0)
				click(start,true,false)
				if not bank and not site and not fast: check_dock_angles()
				roll_to(stop)
				assert(game.dock_via==site and game.dock_target().is_finite(),str([site,stop,dock,game.dock_via]))
				roll_to(dock)
				key(KEY_ESCAPE)
				click(dock,false)
				assert(s.dock_after<0 and not s.jobs and s.planned_job()<0)
				click(start,true,false)
				roll_to(stop)
				if not fast and not bank: await capture("dock-roof-%d"%site)
				roll_to(dock)
				assert(game.dock_drop(dock))
				if not fast and not bank: await capture("dock-drop-%d"%site)
				click(dock,false)
				assert(s.dock_after==site and s.brass==maxi(0,bank-s.cost(site)))
				var cfg := ConfigFile.new()
				var copy = s.simulation_copy()
				for k in s.SAVE_KEYS: cfg.set_value("town",k,copy.get(k))
				var loaded = s.get_script().new()
				loaded.restore_config(cfg,0.)
				assert(loaded.dock_after==site)
				loaded.advance_offline(eta-.025)
				assert(loaded.jobs.has(2) and loaded.dock_after<0)
				loaded.advance(.05)
				assert(loaded.region_open(2))
				game.state = s.simulation_copy()
				game.uncouple()
				assert(game.state.dock_after<0 and game.state.planned_job()<0)
				assert(game.state.jobs.has(site)==bool(bank))
				game.state = s
				if bank and not fast:
					game.state = s.simulation_copy()
					var roof_time: float = s.simulation_copy().workshop_elapsed(site).y
					game._process(roof_time+.05)
					assert(game.state.jobs.has(2) and game.state.dock_after<0)
					await capture("dock-handoff-%d"%site)
					game._process(eta-roof_time)
					assert(game.state.region_open(2) and game.island.jack_bearing.visible==(site==0))
					game.stop_flight()
					game.state = s
				var minted := 0.
				var elapsed := 0.
				while not s.region_open(2) and elapsed<eta+.1:
					minted += s.advance(.05)
					elapsed += .05
				assert(absf(elapsed-eta)<.051 and absf(bank+minted-total-s.brass)<.01)
	print("PASS: linked docks")

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	map = game.north
	if "--heavy" in OS.get_cmdline_user_args():
		await heavy_replay()
		await stalled_replay()
		report_captures()
		print("PASS: dock routes for heavy drum")
		quit()
		return
	await trace_dock()
	if "--linked" in OS.get_cmdline_user_args():
		quit()
		return
	await heavy_replay()
	await stalled_replay()
	await start_tools()
	if "--feed" in OS.get_cmdline_user_args():
		print("PASS: dock routes for Sunwheel tools")
		quit()
		return
	await roller_replay()
	await sun_replay()
	for site in 2:
		var s = preload("res://kingdom.gd").new()
		game.state = s
		s.muted = true
		s.levels = [3,1,0,0]
		s.projects[0] = 3
		s.brass = 0.
		if not site:
			quotes(s)
			payment(s)
		game.island.populate(s)
		game.fly_to(0)
		settle()
		await capture("choice"+str(site))
		if output:
			assert(game.hud.pins.has(0) and game.hud.pins.has(1))
			assert(game.hud.workshop_area.has_area())
			for i in 2: assert(not game.hud.workshop_area.intersects(game.hud.pins[i]))
		var start: Vector2 = game.screen_point(game.bench_source())
		var stop: Vector2 = game.screen_point(game.mount_point(site))
		pull(start,stop)
		assert(s.workshop_order==site)
		game._process(25.)
		assert(s.return_site()==2 and s.available(2))
		assert(s.cost(2)==(390 if not site else 300))
		await capture("ready"+str(site))
		assert(s.buy(2) or s.plan_workshop(2))
		game._process(45.)
		assert(s.region_open(2) and s.cost(2)==555)
		assert(s.next_goal().contains("Starwatch"))
		assert(game.island.jack_bearing.visible==(site==0))
		await capture("dock"+str(site))
		if not site:
			var before: float = s.branch_rate()
			assert(s.buy(1) or s.plan_workshop(1))
			game._process(30.)
			assert(not game.island.jack_bearing.visible and s.branch_rate()>before)
	report_captures()
	print("PASS: dock routes, projected costs and both physical sockets")
	quit()

func roll_to(p: Vector2):
	var move := InputEventMouseMotion.new()
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	move.position = p
	game._input(move)

func loaded_drive(original,r,region: int,wheel: Vector2):
	var id := region+3
	var start: Vector2 = r.JACK_TRAY.get_center()
	var hub: Vector2 = r.jack_hub(game)
	var fast: bool = original.drive
	var prefix := "wind" if region==1 else "dome"
	click(start,true,false)
	roll_to(wheel)
	assert(r.drive_preview(game) and r.jack_target(game,wheel)==2 and not r.plan_shift(game,wheel))
	r.compare_jack(original)
	if region==1:
		var stall: Dictionary = r.drive_quotes[2][0]
		assert(is_inf(stall.times.y) and stall.need>stall.cap)
		await capture("wind-stall")
	key(KEY_X)
	assert(r.plan_shift(game,wheel) and original.drive==fast)
	key(KEY_X)
	assert(not r.plan_shift(game,wheel))
	key(KEY_ESCAPE)
	click(wheel,false)
	assert(original.drive==fast and not original.borrowed(region))
	for slot in [1,2]:
		var s = original.simulation_copy()
		game.state = s
		var target: Vector2 = wheel if slot==2 else r.jack_card(1).get_center()
		click(start,true,false)
		if slot==2:
			roll_to(hub)
			await capture(prefix+"-via")
		else: key(KEY_X)
		roll_to(target)
		assert(r.plan_shift(game,target) and r.jack_target(game,target)==slot,str([region,hub,target,slot]))
		r.compare_jack(s)
		var q: Dictionary = r.drive_quotes[slot][1]
		assert(is_finite(q.times.y),str(q))
		if slot==2:
			if region==2:
				assert(q.times.y>900 and r.faster_drive(2,true)==Vector2i(1,0))
			await capture(prefix+"-shift")
		var before := [s.brass,s.shafts[region-1],s.jobs[id].left]
		assert(s.drive==fast and not s.borrowed(region))
		click(target,false)
		assert(s.drive!=fast and s.borrowed(region) and s.couplings[region-1]==slot)
		assert(before==[s.brass,s.shafts[region-1],s.jobs[id].left])
		assert(is_equal_approx(s.drum_capacity(region,slot),q.drum))
		s.advance_offline(q.times.y-.002)
		assert(s.jobs.has(id))
		s.advance(.004)
		assert(not s.jobs.has(id))
		print(prefix," shifted pair ",slot," drum ",q.drum," finish ",q.times.y)
	if region==2:
		var recovered = original.simulation_copy()
		game.state = recovered
		click(start,true,false)
		roll_to(hub)
		roll_to(wheel)
		r.compare_jack(recovered)
		var best: Vector2i = r.faster_drive(2,true)
		assert(best==Vector2i(1,0))
		var eta: float = r.drive_quotes[1][0].times.y
		var gold: Vector2 = r.jack_card(1).get_center()+Vector2(0,30)
		roll_to(gold)
		assert(not r.plan_shift(game,gold))
		await capture("dome-recovery")
		click(gold,false)
		assert(not recovered.drive and recovered.couplings[1]==1 and recovered.star_rollers)
		recovered.advance_offline(eta-.002)
		assert(recovered.jobs.has(5))
		recovered.advance(.004)
		assert(not recovered.jobs.has(5))
		print("PASS: Observatory recovery in ",eta," s")
	# Lower row selects the other drive directly. Keep the game running
	# during the gesture, and reject a lift that has finished meanwhile.
	var row: Vector2 = r.jack_card(1).get_center()+Vector2(0,30)
	var via = original.simulation_copy()
	game.state = via
	click(start,true,false)
	roll_to(row)
	assert(r.plan_shift(game,row))
	click(row,false)
	assert(via.drive!=fast and via.borrowed(region) and via.couplings[region-1]==1)
	click(start,true,false)
	roll_to(hub)
	click(hub,false)
	assert(via.drive!=fast and not via.borrowed(region))
	click(start,true,false)
	roll_to(row)
	via.advance_offline(4000.)
	click(row,false)
	assert(via.drive!=fast and not via.borrowed(region) and not via.jobs.has(id))
	game.state = original

func roller_replay():
	var s = game.state.get_script().new()
	game.state = s
	s.muted = true
	s.levels = [4,1,1,0]
	s.projects = [3,1,0,0,0]
	assert(s.stage(2,2))
	game.island.populate(s)
	game.fly_to(2)
	settle()
	game._process(4.)
	settle()
	var r = game.hud.production.rollers
	roller_sweep(s,r)
	assert(r.jack_ready(game),str([game.region,s.order,game.bridge_connecting(),s.levels,game.inspecting,game.north.browsing]))
	var start: Vector2 = r.JACK_TRAY.get_center()
	var line = game.island.districts.lines[2]
	var hub: Vector2 = r.jack_hub(game)
	var a: Vector2 = game.screen_point(line.wheels[0][1].global_position)
	var b: Vector2 = game.screen_point(line.wheels[1][1].global_position)
	var focus: Vector3 = game.focus
	var cash: float = s.brass
	print("Roller targets ",hub,a,b)
	await capture("roller-offer")
	click(start,true,false)
	roll_to(a)
	assert(r.jack_target(game,a)==1)
	r.compare_jack(s)
	assert(r.jack_quotes[0].x<r.jack_quotes[1].x)
	await capture("roller-plan")
	key(KEY_ESCAPE)
	click(a,false)
	assert(not s.star_rollers and s.ordered_slot==2)
	pull(start,a)
	assert(s.star_rollers and s.ordered_slot==1)
	var cancelled = s.simulation_copy()
	cancelled.cancel_order()
	assert(not cancelled.star_rollers)
	var transfer = s.simulation_copy()
	click(start,true,false)
	roll_to(r.RECUT.get_center())
	await capture("roller-buy")
	click(r.RECUT.get_center(),false)
	assert(s.jobs.has(1) and s.brass==cash-s.cost(1) and s.order==2)
	assert(game.focus==focus and game.region==2)
	await capture("roller-recut")
	game._process(28.)
	assert(s.levels[1]==2 and s.star_rollers and not s.separate_bearing())
	game.state = transfer
	s = transfer
	game.island.populate(s)
	var local = s.simulation_copy()
	assert(local.place_rollers(0) and local.buy(1))
	local.advance_offline(30.)
	assert(local.levels[1]==2 and not local.star_rollers)
	var recut = s.simulation_copy()
	recut.brass = recut.cost(1)
	var forecast: Vector2 = r.recut_times(recut)
	assert(forecast.is_finite() and forecast.x<forecast.y)
	assert(recut.buy(1))
	recut.advance_offline(30.)
	assert(recut.star_rollers and not recut.separate_bearing() and not recut.place_rollers(0))
	recut.advance_offline(forecast.y-30.+.25)
	assert(recut.projects[1]==2 and recut.star_rollers)
	pull(start,hub)
	assert(not s.star_rollers and s.ordered_slot==1 and s.brass==cash)
	game._process(s.funding_seconds(false)+.1)
	assert(s.jobs.has(5))
	await loaded_drive(s,r,2,b)
	var before := [s.speed,s.brass,s.shafts[1],s.output_angle]
	click(start,true,false)
	roll_to(b)
	await capture("roller-paid")
	click(b,false)
	assert(s.star_rollers and s.couplings[1]==2 and game.focus==focus)
	assert(before==[s.speed,s.brass,s.shafts[1],s.output_angle])
	game._process(.12)
	assert(game.island.jack_bushing.visible and not game.island.jack_bearing.visible)
	assert(game.island.districts.collar_site==2)
	await capture("roller-drum")
	var cfg := ConfigFile.new()
	for k in s.SAVE_KEYS: cfg.set_value("town",k,s.get(k))
	var disk := ConfigFile.new()
	assert(disk.parse(cfg.encode_to_text())==OK)
	var saved = s.get_script().new()
	saved.restore_config(disk,0.)
	assert(saved.star_rollers)
	var t: float = saved.winding_finish(2)
	saved.advance_offline(t+.001)
	game._process(t-.04)
	var last: float = s.brass
	click(start,true,false)
	roll_to(r.RECUT.get_center())
	await capture("roller-late")
	click(r.RECUT.get_center(),false)
	assert(not s.jobs.has(1) and s.brass==last)
	click(start,true,false)
	roll_to(hub)
	game._process(.041)
	click(hub,false)
	assert(s.projects[1]==2 and not s.star_rollers and not s.jobs)
	assert(absf(saved.brass-s.brass)<.01)
	assert(s.stage(2,1) and s.place_rollers(1))
	s.advance_offline(300.)
	assert(s.complete(2) and not s.star_rollers)
	print("PASS: Skyport roller pickup, transfer, paid shift, cancellation and offline")

func roller_sweep(original,r):
	r.jack_region = 2
	var count := 0
	var savings := 0.
	for step in 3:
		for fast in [false,true]:
			for funded in [false,true]:
				for cam in [false,true]:
					var s = original.simulation_copy()
					s.projects[1] = step
					s.brass = 0.
					s.shift(fast)
					if cam:
						assert(s.set_bank(2))
						s.queue_wind()
					if funded:
						s.brass = s.lift_price(5)
						assert(s.invest(2,step,2))
						s.advance(.25)
					r.jack_until = 0
					r.compare_jack(s)
					if not funded: assert(r.jack_quotes[0].x<r.jack_quotes[2].x)
					if funded and not fast and step==1 and not cam:
						savings = r.jack_quotes[0].y-r.jack_quotes[2].y
						assert(savings>15.)
					for slot in 3:
						var trial = s.simulation_copy()
						var torque: float = trial.stall_torque()
						assert(trial.place_rollers(slot))
						assert(trial.stall_torque()==torque)
						var q: Vector2 = r.jack_quotes[slot]
						assert(q.is_finite())
						if not funded:
							trial.advance(q.x-.001)
							assert(trial.order==2)
							trial.advance(.002)
							assert(trial.jobs.has(5) and trial.star_rollers==(slot!=0))
						trial.advance_offline(q.y-q.x-(.001 if funded else .002))
						assert(trial.jobs.has(5),str([step,fast,funded,cam,slot,q]))
						trial.advance(.002)
						assert(trial.projects[1]==step+1 and not trial.star_rollers)
						count += 1
	print("PASS: ",count," imported roller forecasts, Observatory saved ",savings," s")

func sun_replay():
	var s = game.state.get_script().new()
	game.state = s
	s.muted = true
	s.levels = [3,1,0,0]
	assert(s.stage(1,1))
	game.island.populate(s)
	game.fly_to(1)
	settle()
	game._process(4.)
	settle()
	var r = game.hud.production.rollers
	assert(r.jack_ready(game))
	var start: Vector2 = r.JACK_TRAY.get_center()
	var line = game.island.districts.lines[1]
	var a: Vector2 = game.screen_point(line.wheels[0][1].global_position)
	var hub: Vector2 = r.jack_hub(game)
	assert(game.island.press.race.visible)
	await capture("sun-offer")
	click(start,true,false)
	roll_to(a)
	assert(r.jack_target(game,a)==1)
	await capture("sun-plan")
	click(a,false)
	assert(s.sun_rollers and s.ordered_slot==1)
	var cancel = s.simulation_copy()
	cancel.cancel_order()
	assert(not cancel.sun_rollers)
	game._process(.1)
	assert(game.island.districts.collar_site==1)
	assert(not game.island.press.race.visible)
	await capture("sun-drum")
	pull(start,hub)
	assert(not s.sun_rollers and s.ordered_slot==1)
	var resting = s.simulation_copy()
	var die: Vector2 = game.screen_point(line.wheels[1][1].global_position)
	var drive: Vector2 = game.screen_point(line.wheels[1][0].global_position)
	click(start,true,false)
	roll_to(die)
	assert(r.jack_target(game,die)==3 and r.jack_target(game,drive)==2)
	for j in 2:
		var tag: Rect2 = r.die_tag(game,j)
		assert(tag.has_area() and r.jack_target(game,tag.get_center())==j+2)
	await capture("die-order")
	r.compare_jack(s)
	var fixed: float = r.jack_quotes[3].y
	key(KEY_C)
	assert(s.payment_shift and s.drive)
	r.compare_jack(s)
	assert(r.jack_quotes[3].y<fixed-5.)
	await capture("die-catch")
	key(KEY_C)
	assert(not s.payment_shift and not s.drive)
	click(die,false)
	assert(s.sun_die and s.ordered_slot==2 and not s.sun_rollers)
	var cancelled = s.simulation_copy()
	cancelled.cancel_order()
	assert(not cancelled.sun_die)
	assert(s.yield_per_turn()==s.main_batch())
	game._process(s.funding_seconds(s.drive)+.2)
	assert(s.jobs.has(4))
	assert(s.roller_engaged(1) and line.punch.is_visible_in_tree())
	assert(is_equal_approx(s.yield_per_turn(),5.*s.main_batch()))
	await capture("die-run")
	await stamp_choice(s)
	assert(line.punch.mesh==line.feed_castings[1])
	var camera: Dictionary = game.current_view()
	game.focus = line.punch.global_position
	game.zoom = 1.8
	game.pitch = 1.08
	game.automatic = false
	game.update_camera()
	await capture("four-dies")
	game.focus = camera.focus
	game.zoom = camera.zoom
	game.pitch = camera.pitch
	game.automatic = camera.auto
	game.update_camera()
	await cross_wheels(s,r)
	click(start,true,false)
	roll_to(r.jack_card(3).get_center())
	r.compare_jack(s)
	assert(r.next_funds[3]<r.next_funds[0]-7.)
	await capture("die-torque")
	key(KEY_X)
	assert(s.drive and s.sun_die)
	r.compare_jack(s)
	assert(r.next_funds[3]>r.next_funds[0])
	await capture("die-speed")
	key(KEY_X)
	key(KEY_ESCAPE)
	click(die,false)
	assert(not s.drive and s.sun_die)
	var hand = s.simulation_copy()
	assert(hand.uncouple(1))
	var receipt: float = hand.jobs[4].stamped
	hand.advance(1.)
	assert(hand.jobs[4].stamped==receipt and not hand.roller_engaged(1))
	assert(is_equal_approx(hand.turn_rim(1,.3),.3))
	assert(is_equal_approx(hand.jobs[4].stamped-receipt,.3*hand.roller_batch(1)/TAU))
	assert(hand.fit(1,1))
	receipt = hand.jobs[4].stamped
	hand.advance(.2)
	assert(hand.jobs[4].stamped==receipt)
	assert(hand.fit(1,2))
	hand.advance(.2)
	assert(hand.jobs[4].stamped>receipt)
	click(start,true,false)
	roll_to(r.jack_card(2).get_center())
	await capture("sun-paid")
	key(KEY_ESCAPE)
	click(r.jack_card(2).get_center(),false)
	await check_stock(s,r)
	s = resting
	game.state = s
	var count := 0
	for step in 3:
		for fast in [false,true]:
			for paid in [false,true]:
				var trial = s.simulation_copy()
				trial.projects[0] = step
				trial.shift(fast)
				trial.brass = trial.lift_price(4) if paid else 0.
				if paid: assert(trial.invest(1,step,1))
				r.jack_until = 0
				r.compare_jack(trial)
				if paid and not fast and step<2:
					# A quick handoff and a quick next purchase reward different choices.
					assert(r.jack_quotes[0].y-r.jack_quotes[2].y>5.)
					assert(r.next_funds[2]-r.next_funds[0]>.5)
					print("Lift ",step," times ",r.jack_quotes," next ",r.next_funds," stock ",r.jack_stock)
				if step==2 and fast and paid:
					assert(r.jack_quotes[0].y-r.jack_quotes[1].y>10.)
					assert(not is_finite(r.jack_quotes[2].y))
					print("Windmill, Speed, paid ",r.jack_quotes)
				if not paid: assert(r.jack_quotes[0].x<r.jack_quotes[1].x)
				for slot in (4 if step<2 else 3):
					var copy = trial.simulation_copy()
					assert(copy.place_rollers(slot,1))
					assert(is_equal_approx(copy.main_batch(),trial.main_batch()*(.75 if slot in [1,2] else 1.)))
					var cfg := ConfigFile.new()
					for k in copy.SAVE_KEYS: cfg.set_value("town",k,copy.get(k))
					var saved = copy.get_script().new()
					saved.restore_config(cfg,0.)
					assert(saved.sun_rollers==(slot in [1,2]) and saved.sun_die==(slot==3))
					var end: float = r.jack_quotes[slot].y
					if not is_finite(end):
						saved.advance_offline(300.)
						assert(saved.jobs.has(4) and not saved.speed)
						continue
					saved.advance_offline(end-.001)
					assert(saved.jobs.has(4) and saved.sun_rollers==(slot in [1,2]) and saved.sun_die==(slot==3))
					saved.advance(.002)
					assert(not saved.sun_die and not saved.sun_rollers and saved.projects[0]==step+1)
					assert(absf(saved.brass-r.jack_stock[slot])<.05)
					if step<2:
						assert(is_finite(r.next_funds[slot]))
						saved.advance_offline(r.next_funds[slot]-end-.002)
						assert(saved.brass<saved.lift_price(4))
						saved.advance(.002)
						assert(saved.brass>=saved.lift_price(4))
					count += 1
	assert(count==42)
	stamp_routes(resting)
	s.projects[0] = 2
	s.shift(true)
	s.brass = s.lift_price(4)+s.cost(1)
	assert(s.invest(1,2,1))
	game._process(.2)
	await loaded_drive(s,r,1,die)
	click(start,true,false)
	roll_to(r.jack_card(1).get_center())
	await capture("sun-windmill")
	click(r.jack_card(1).get_center(),false)
	assert(s.sun_rollers)
	assert(s.buy(1))
	click(start,true,false)
	roll_to(r.jack_card(2).get_center())
	game._process(s.simulation_copy().workshop_elapsed(1).y+.01)
	click(r.jack_card(2).get_center(),false)
	assert(s.levels[1]==2 and not s.sun_rollers and s.jobs.has(4) and s.couplings[0]==1)
	assert(not r.jack_ready(game))
	print("PASS: ",count," Sunwheel finishes, two stalls, cancellation and press replacement")

# Rebuild each lift with the same drive, no hand assistance or idle
# delay. All paths use Reduction and the borrowed rollers at Windmill.
func stamp_routes(start):
	for fast in [false,true]:
		for twin in [false,true]:
			var paths := []
			for route in ([0,2,3] if fast else [0,2,3,4]):
				var s = start.simulation_copy()
				s.twin_press = twin
				s.shift(fast)
				var elapsed := 0.
				var marks := []
				for step in 3:
					if step: assert(s.stage(1,1))
					if route==4:
						if step<2: assert(s.place_rollers(3,1))
						assert(s.toggle_payment(1))
					while s.order and elapsed<500.:
						s.advance(.05)
						elapsed += .05
					marks.append(snappedf(elapsed,.05))
					if route==4:
						assert(not s.drive and not s.payment_shift)
						if step==2: assert(s.place_rollers(1,1))
					else: assert(s.place_rollers(route if step<2 else 1,1))
					while s.jobs.has(4) and elapsed<500.:
						s.advance(.05)
						elapsed += .05
					assert(s.projects[0]==step+1 and not s.sun_die)
					marks.append(snappedf(elapsed,.05))
				paths.append(marks)
			print("Sunwheel Speed ",fast," Twin ",twin," press / lift / stamp / optional catch ",paths)
			assert(paths[2][1]>paths[1][1]+5.)
			if not fast:
				assert(paths[1][5]-paths[2][5]>19.)
				# Twin already fills most of the next order during each lift.
				assert(paths[2][5]-paths[3][5]>(4. if twin else 25.))
			else: assert(paths[2][5]>paths[0][5]+3.)

func stamp_choice(s):
	var h = game.hud
	h.lift_times(s,1)
	assert(h.next_build(s,1)==s.PROJECTS[0][1])
	for shift in 2:
		for i in 2:
			var path = h.lift_paths[shift][i]
			assert(is_finite(path.ready) and path.ready>path.finish)
			var trial = s.simulation_copy()
			if shift: trial.shift(not trial.drive)
			assert(trial.fit(1,i+1))
			trial.advance_offline(path.finish-.002)
			assert(trial.jobs.has(4))
			trial.advance(.004)
			assert(not trial.jobs.has(4))
			trial.advance_offline(path.ready-path.finish-.004)
			assert(trial.brass<trial.lift_price(4))
			trial.advance(.004)
			assert(trial.brass>=trial.lift_price(4))
			print("Stamp shift ",shift," pair ",i+1," finish ",path.finish," next ",path.ready)
	assert(h.lift_paths[0][0].finish<h.lift_paths[0][1].finish)
	assert(h.lift_paths[0][0].ready>h.lift_paths[0][1].ready)
	if not output: return
	var before := [s.speed,s.output_angle,s.brass,s.jobs[4].left,s.jobs[4].stamped]
	var first: Vector2 = h.hits[h.stamp_target(s)].get_center()
	click(first,true,false)
	roll_to(first+Vector2(25,0))
	click(first,false)
	assert(s.couplings[0]==2)
	click(first,true,false)
	click(first,false)
	assert(s.couplings[0]==1 and s.sun_die and not s.roller_engaged(1))
	assert(is_equal_approx(s.yield_per_turn(),s.main_batch()))
	await capture("stamp-paused")
	var second: Vector2 = h.hits[h.stamp_target(s)].get_center()
	click(second,true,false)
	click(second,false)
	assert(s.couplings[0]==2 and s.roller_engaged(1))
	assert(before==[s.speed,s.output_angle,s.brass,s.jobs[4].left,s.jobs[4].stamped])
	await capture("stamp-return")
	# A stale caption must never refit the next project.
	click(first,true,false)
	var other = s.simulation_copy()
	other.advance_offline(h.lift_paths[0][1].finish+.1)
	game.state = other
	click(first,false)
	assert(other.can_start_feed() and other.projects[0]==1)
	game.state = s
	var trial = s.simulation_copy()
	game.state = trial
	var cell: Vector2 = h.hits[h.stamp_setting(trial,1,true)].get_center()
	click(cell,true,false)
	click(cell,false)
	assert(trial.drive and trial.couplings[0]==1 and not trial.roller_engaged(1))
	assert(trial.jobs[4].left==s.jobs[4].left and trial.brass==s.brass)
	await capture("stamp-speed")
	cell = h.hits[h.stamp_setting(trial,2,true)].get_center()
	click(cell,true,false)
	key(KEY_X)
	click(cell,false)
	assert(not trial.drive and trial.couplings[0]==1)
	game.state = s
	game.hud.quote_age = INF
	await capture("stamp-restore")
	print("PASS: stamp gear captions, release guards and four live forecasts")

func cross_wheels(s,r):
	var focus: Vector3 = game.focus
	var before := [s.brass,s.speed,s.output_angle,s.jobs[4].left,s.jobs[4].stamped]
	var a: Vector2 = r.wheel_center(game,0)
	var b: Vector2 = r.wheel_center(game,1)
	assert(r.wheel_at(game,a)==0 and r.wheel_at(game,b)==1)
	game.hud.mouse = b
	await capture("cross-hover")
	click(b,true,false)
	assert(r.cross_from==1 and game.connected_drag==1)
	roll_to(a)
	assert(r.cross_drop(game,a)==0 and s.sun_die)
	await capture("cross-lift")
	key(KEY_ESCAPE)
	click(a,false)
	assert(game.region==1 and s.sun_die and not s.sun_rollers)
	pull(b,a)
	assert(s.sun_rollers and not s.sun_die and s.couplings[0]==2)
	await capture("cross-fitted")
	click(a,true,false)
	roll_to(b)
	assert(r.cross_from==0 and r.cross_drop(game,b)==1)
	await capture("cross-stamp")
	click(b,false)
	assert(s.sun_die and not s.sun_rollers and s.couplings[0]==2)
	assert(game.focus==focus and before==[s.brass,s.speed,s.output_angle,s.jobs[4].left,s.jobs[4].stamped])
	var hub: Vector2 = r.jack_hub(game)
	pull(b,hub)
	assert(s.sun_die and not s.couplings[0])
	pull(b,hub)
	assert(s.sun_die and s.couplings[0]==2)
	print("PASS: direct Sunwheel transfer, escape and both clutch strokes")

func check_stock(s,r):
	for step in 2:
		assert(s.projects[0]==step and s.jobs.has(4))
		var trial = s.simulation_copy()
		var finish: float = trial.lift_path(trial,4).finish
		game._process(finish*.62)
		game.hud.mouse = Vector2.ZERO
		game.hud.lift_times(s,1)
		assert(absf(game.hud.sun_stock-trial.brass)<.001)
		assert(s.brass<game.hud.sun_stock and s.brass>0.)
		await capture("fund-"+str(step))
		var a: Vector2 = r.wheel_center(game,0)
		var b: Vector2 = r.wheel_center(game,1)
		click(b,true,false)
		roll_to(a)
		assert(r.cross_drop(game,a)==0)
		assert(r.cross_drop(game,r.die_tag(game,0).get_center())==0)
		await capture("change-"+str(step))
		# Finishing under the pointer must retire the gesture, even if
		# the same pair can immediately start the next project.
		game._process(finish*.38+.02)
		click(a,false)
		assert(s.projects[0]==step+1 and not s.jobs and not s.order)
		assert(r.cross_from==-1 and not s.sun_die and not s.sun_rollers)
		if not step:
			assert(s.stage(1,1) and s.place_rollers(3,1))
			game._process(s.funding_seconds(s.drive)+.05)
	print("PASS: two live funding gauges and stale wheel releases")

func start_tools():
	var s = game.state.get_script().new()
	game.state = s
	s.muted = true
	s.levels = [3,1,0,0]
	game.island.populate(s)
	game.fly_to(1)
	settle()
	game._process(4.)
	settle()
	var r = game.hud.production.rollers
	assert(r.can_cross(game))
	var idle = s.simulation_copy()
	var focus: Vector3 = game.focus
	game.hud.mouse = Vector2.ZERO
	await capture("tools")
	var tray: Vector2 = r.JACK_TRAY.get_center()
	var stamp_target: Vector2 = r.wheel_center(game,1)
	pull(tray,r.jack_hub(game))
	assert(s.can_start_feed())
	click(tray,true,false)
	roll_to(stamp_target)
	assert(r.jack_target(game,stamp_target)==3 and r.jack_target(game,r.wheel_center(game,0))==2)
	await capture("tool-drop")
	click(stamp_target,false,false)
	assert(s.order==1 and s.sun_die)
	s.cancel_order()
	pull(tray,r.wheel_center(game,0))
	assert(s.order==1 and s.rollers_at_payment)
	assert(s.place_rollers(0,1) and not s.rollers_at_payment)
	s.cancel_order()
	pull(r.wheel_center(game,0),r.jack_hub(game))
	assert(s.order==1 and not s.rollers_at_payment and not s.sun_die)
	s.cancel_order()
	for step in 2:
		for stamp in [false,true]:
			for paid in [false,true]:
				s = idle.simulation_copy()
				game.state = s
				s.projects[0] = step
				var cost: int = s.lift_price(4)
				s.brass = cost+45 if paid else 30
				game.island.populate(s)
				var cash: float = s.brass
				var batch: float = s.yield_per_turn()
				var start: Vector2 = r.wheel_center(game,int(not stamp))
				var stop: Vector2 = r.wheel_center(game,int(stamp))
				click(start,true,false)
				roll_to(stop)
				assert(r.cross_new and r.cross_drop(game,stop)==int(stamp),str([step,stamp,paid,game.region,r.cross_from,game.connected_drag,start,stop,r.wheel_at(game,start)]))
				key(KEY_ESCAPE)
				click(stop,false)
				assert(s.can_start_feed() and s.brass==cash)
				click(start,true,false)
				roll_to(stop)
				r.compare_jack(s)
				var index := 2+int(stamp)
				var times: Vector2 = r.jack_quotes[index]
				var stock: float = r.jack_stock[index]
				var ready: float = r.next_funds[index]
				assert(times.is_finite() and times.y>times.x)
				if not step and not paid: await capture("order-"+str(index))
				click(stop,false)
				assert(game.focus==focus and s.sun_die==stamp and not s.can_start_feed())
				if paid:
					assert(s.jobs.has(4) and s.brass==cash-cost and not s.rollers_at_payment)
				else:
					assert(s.order==1 and s.ordered_slot==2 and s.brass==cash)
					assert(s.rollers_at_payment!=stamp and not s.sun_rollers and is_equal_approx(s.yield_per_turn(),batch))
					var cancelled = s.simulation_copy()
					cancelled.cancel_order()
					assert(cancelled.can_start_feed() and not cancelled.rollers_at_payment and not cancelled.sun_die)
					var cfg := ConfigFile.new()
					var saved = s.simulation_copy()
					for k in s.SAVE_KEYS: cfg.set_value("town",k,saved.get(k))
					var loaded = s.get_script().new()
					loaded.restore_config(cfg,0.)
					loaded.advance_offline(times.x+.01)
					assert(loaded.jobs.has(4) and loaded.sun_rollers!=stamp and loaded.sun_die==stamp and not loaded.rollers_at_payment)
					if not step and not stamp: await capture("await-payment")
				game._process(times.x+.01)
				assert(s.jobs.has(4) and s.sun_rollers!=stamp and s.sun_die==stamp and not s.rollers_at_payment)
				assert(game.island.press.race.visible==stamp)
				# Finish offscreen so the renderer can reuse the unbaked
				# construction geometry for the other branch of this test.
				s.advance_offline(times.y-times.x-.011)
				assert(s.jobs.has(4))
				s.advance(.002)
				assert(s.projects[0]==step+1 and absf(s.brass-stock)<.05,str([s.brass,stock,times,s.projects,r.feed_catch]))
				assert(is_finite(ready) and ready>times.y)
				s.advance_offline(ready-times.y-.002)
				assert(s.brass<s.lift_price(4))
				s.advance(.002)
				assert(s.brass>=s.lift_price(4))
				print("Tool order ",index," step ",step," payment and finish ",times," stock ",stock)
	print("PASS: eight Sunwheel tool orders from the wheels")
	for i in 8:
		s = idle.simulation_copy()
		game.state = s
		s.projects[0] = (i >> 1)%2
		s.shift(i>=4)
		var paid := i>=6
		s.brass = s.lift_price(4)+30 if paid else 30
		game.island.populate(s)
		var stamp := i%2
		var start: Vector2 = tray if i>=4 else r.wheel_center(game,1-stamp)
		var stop: Vector2 = r.wheel_center(game,stamp)
		click(start,true,false)
		if i>=4: key(KEY_C)
		else: roll_to(r.jack_hub(game))
		roll_to(stop)
		assert(r.feed_catch,str([i,start,stop,r.jack_hub(game),r.cross_from]))
		key(KEY_C)
		assert(not r.feed_catch)
		key(KEY_ESCAPE)
		click(stop,false)
		assert(s.drive==(i>=4) and s.can_start_feed())
		click(start,true,false)
		if i>=4: key(KEY_C)
		else: roll_to(r.jack_hub(game))
		roll_to(stop)
		r.compare_jack(s)
		var times: Vector2 = r.jack_quotes[2+stamp]
		var alt: Vector2 = r.alternate_feed[2+stamp].times
		if i==1: await capture("feed-shift")
		assert(times.y<alt.y)
		if i==6: await capture("feed-paid")
		assert(s.can_start_feed() and s.drive==(i>=4))
		click(stop,false)
		assert(s.drive==(not paid) and s.payment_shift==(not paid))
		if not paid:
			var cfg := ConfigFile.new()
			var snapshot = s.simulation_copy()
			for k in s.SAVE_KEYS: cfg.set_value("town",k,snapshot.get(k))
			var loaded = s.get_script().new()
			loaded.restore_config(cfg,0.)
			loaded.advance_offline(times.x+.01)
			assert(loaded.jobs.has(4) and not loaded.drive and loaded.sun_die==bool(stamp))
			s.advance_offline(times.x-.01)
			assert(s.drive and s.payment_shift and s.order==1)
			s.advance(.02)
		assert(not s.drive and not s.payment_shift and s.jobs.has(4),str([i,s.drive,s.payment_shift,s.order,s.brass,times]))
		s.advance_offline(times.y-times.x-(.001 if paid else .011))
		assert(s.jobs.has(4))
		s.advance(.002)
		assert(not s.jobs.has(4))
		print("Tool catch ",i," payment/finish ",times," direct ",alt)


func heavy_replay():
	var s = game.state.get_script().new()
	game.state = s
	s.muted = true
	s.levels = [4,1,1,0]
	s.projects = [3,1,0,0,0]
	s.brass = s.lift_price(5)
	s.shift(true)
	assert(s.invest(2,1,2))
	assert(s.place_rollers(2,2))
	game.island.populate(s)
	game.fly_to(2)
	settle()
	game._process(.2)
	settle()
	var h = game.hud
	h.lift_times(s,2)
	var before = h.lift_paths[0][1]
	print("Dome before ",before.seconds," remaining ",before.finish)
	assert(before.finish>900. and h.rescue_shift(s,2).is_empty())
	await capture("lanterns")
	game._process(before.seconds+.3)
	game._process(2.5)
	h.lift_times(s,2)
	print("Dome after ",s.phase_index(5)," speed ",s.speed," remaining ",h.lift_paths[0][1].finish," route ",h.faster_route(2))
	await capture("dome-slow")

	assert(h.rescue_shift(s,2)==[2,1,true,1])
	await cross_recovery(s,2)
	var forecast: float = h.lift_paths[1][0].finish
	assert(forecast<18.)
	var spare: Vector2 = game.screen_point(game.island.districts.lines[2].ports[0])
	var targets := [spare]
	if output:
		for tag in ["gear_rescue","drum_rescue"]:
			var point: Vector2 = h.hits[tag].get_center()
			assert(h.target(point)==tag)
			targets.append(point)
	var trial
	for point in targets:
		trial = s.simulation_copy()
		game.state = trial
		h.lift_times(trial,2)
		var shaft: float = trial.shafts[1]
		var left: float = trial.jobs[5].left
		click(point,true,false)
		assert(game.rescue_pick and trial.drive and trial.couplings[1]==2,str([point,h.target(point),game.connected_drag]))
		key(KEY_X)
		click(point,false)
		assert(not trial.drive and trial.couplings[1]==2)
		trial = s.simulation_copy()
		game.state = trial
		h.lift_times(trial,2)
		click(point,true,false)
		click(point,false)
		assert(not trial.drive and trial.couplings[1]==1)
		assert(trial.shafts[1]==shaft and trial.jobs[5].left==left and trial.brass==s.brass)
		var finish = trial.simulation_copy()
		finish.advance_offline(forecast-.002)
		assert(finish.jobs.has(5))
		finish.advance(.004)
		assert(finish.projects[1]==2 and not finish.jobs.has(5))
	game._process(.5)
	h.lift_times(trial,2)
	assert(h.rescue_shift(trial,2).is_empty())
	await capture("dome-running")
	print("PASS: ",targets.size()," dome recovery targets and keyboard overrides, finish ",forecast)
	for site in [3,5]:
		await late_recovery(site)

func late_recovery(site: int):
	var s = game.state.get_script().new()
	game.state = s
	s.muted = true
	s.levels = [4,2,3,1] if site==3 else [5,2,3,1]
	s.projects = [3,3,2,0,0] if site==3 else [3,3,4,4,3]
	s.brass = s.project_price(site)
	s.shift(true)
	assert(s.invest(site,s.projects[site-1],2))
	var id := site+3
	var lead: float = s.lift_path(s.simulation_copy(),id).seconds
	assert(is_finite(lead))
	s.advance_offline(lead+2.)
	game.island.populate(s)
	game.fly_to(site)
	settle()
	game._process(1.)
	var h = game.hud
	h.lift_times(s,site)
	print("Heavy ",site," ",s.phase_index(id)," ",s.drum_capacity(site,2)," vs ",s.lift_weight(id)," finish ",h.lift_paths[0][1].finish," route ",h.running_route(s))
	await capture("heavy-"+str(site))
	assert(h.rescue_shift(s,site)==[site,s.projects[site-1],true,1])
	await cross_recovery(s,site)
	var eta: float = h.lift_paths[1][0].finish
	assert(eta<40 and h.lift_paths[0][1].finish>1500)
	if output:
		assert(h.production.rollers.sling_ready(game))
		var box: Rect2 = h.hits.drum_rescue
		assert(not h.production.rollers.sling_box(game).intersects(box))
		var pick := box.get_center()
		assert(h.target(pick)=="drum_rescue")
		click(pick,true,false)
		key(KEY_ESCAPE)
		click(pick,false)
		assert(s.drive and s.couplings[site-1]==2 and game.region==site)
		var cash: float = s.brass
		click(pick,true,false)
		click(pick,false)
		assert(not s.drive and s.couplings[site-1]==1 and s.brass==cash)
		s.advance_offline(eta-.002)
		assert(s.jobs.has(id))
		s.advance(.004)
		assert(not s.jobs.has(id))
		print("PASS: counterweight separate from free recovery ",site," in ",eta," s")

# Cross the spare wheel over the live pair after the load changes.
# The hub remains a local shift. Compare both with real finish times.
func cross_recovery(original,site: int):
	var h = game.hud
	var id := site+3
	var line = game.island.districts.lines[site]
	var start: Vector2 = h.production.torque.lift.anchor(game,1,true)
	var target: Vector2 = h.production.torque.lift.anchor(game,2,false)
	var hub: Vector2 = game.screen_point(line.origin)
	assert(start.is_finite() and target.is_finite())
	var name := "stall" if original.overloaded() else "slow"+str(site)
	for action in ["cancel","key","hub","both"]:
		var trial = original.simulation_copy()
		game.state = trial
		h.quote_age = INF
		h.lift_times(trial,site)
		assert(h.compound_shift(trial,site),name)
		var eta: float = h.lift_paths[int(action=="both")][0].finish
		var end := hub if action=="hub" else target
		click(start,true,false)
		assert(game.compound_pick,str([name,action,start,h.target(start)]))
		for i in range(1,9):
			var motion := InputEventMouseMotion.new()
			motion.position = start.lerp(end,i/8.)
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			game._input(motion)
			assert(trial.drive and trial.couplings[site-1]==2)
		assert(game.compound_drop(end)==(action!="hub"))
		if action=="both": await capture(name+"-cross")
		if action=="cancel": key(KEY_ESCAPE)
		if action=="key": key(KEY_X)
		click(end,false)
		assert(game.compound_pick.is_empty())
		assert(trial.drive==(action in ["cancel","hub"]))
		assert(trial.brass==original.brass and trial.shafts==original.shafts and trial.jobs[id].left==original.jobs[id].left)
		if action in ["cancel","key"]:
			assert(trial.couplings[site-1]==2)
			continue
		assert(trial.couplings[site-1]==1 and not trial.overloaded())
		trial.advance_offline(eta-.002)
		assert(trial.jobs.has(id))
		trial.advance(.004)
		assert(not trial.jobs.has(id))
	game.state = original
	h.quote_age = INF
	h.lift_times(original,site)
	await capture(name+"-restored")
	print("Cross recovery ",name," | cancel, X, hub and both")

func stalled_replay():
	var s = game.state.get_script().new()
	game.state = s
	s.muted = true
	s.levels = [2,2,1,0]
	s.projects = [3,1,0,0,0]
	s.brass = s.lift_price(5)
	s.shift(true)
	assert(s.invest(2,1,2))
	assert(game.hud.compound_shift(s,2).is_empty())
	s.advance_offline(25.)
	assert(s.can_tap_reduction(2))
	game.island.populate(s)
	game.fly_to(2)
	settle()
	game._process(.2)
	await capture("stall-dome")
	await cross_recovery(s,2)
