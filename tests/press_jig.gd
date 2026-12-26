extends "res://tests/north_input.gd"

const State = preload("res://kingdom.gd")

func restore(s):
	var cfg := ConfigFile.new()
	for k in s.SAVE_KEYS: cfg.set_value("town",k,s.get(k))
	var loaded := State.new()
	var saved := ConfigFile.new()
	assert(saved.parse(cfg.encode_to_text())==OK)
	loaded.restore_config(saved,0.)
	return loaded

func check_orders():
	var s := State.new()
	s.brass = 5000
	s.levels = [3,1,0,0]
	assert(not s.load_sector())
	s.levels[1] = 2
	s.projects[0] = 2
	s.shift(true)
	assert(s.invest(1,2,2))
	s.advance(5.)
	assert(s.speed==0 and s.load_sector())
	var target := s.strike_at
	s.advance_offline(60.)
	assert(s.strike_at==target and not s.sectors())
	s.shift(false)
	var loaded = restore(s)
	loaded.advance_offline(60.)
	for i in 1200: s.advance(.05)
	assert(s.sectors()==1 and loaded.sectors()==1 and not loaded.strike_at)
	assert(absf(s.brass-loaded.brass)<.0001,str([s.brass,loaded.brass]))
	assert(not s.fit_bridge_gear(0,4))
	s.advance_offline(180.)
	s.levels[2] = 3
	s.projects[1] = 3
	s.brass = 10000
	assert(s.buy(3))
	s.jobs[3].left = .01
	assert(s.load_sector())
	var control = s.simulation_copy()
	control.strike_at = 0.
	control.brass += s.SECTOR_PRICE
	for trial in [s,control]: trial.advance(.5)
	assert(s.levels[3] and not s.strike_at and not s.early_press())
	assert(absf(s.brass-control.brass)<.00001 and s.bridge_price(0)==8000)
	print("PASS: stalled press, partial blank survives Bell, unstruck brass refunded")

func check_contact(press,s):
	var jig = press.jig
	var trial = s.simulation_copy()
	var tip = jig.punch
	var vertices = jig.sectors[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var ratio: float = s.trains[0][0].speeds[game.island.Train.PRESS]
	assert(is_equal_approx(absf(ratio),1.))
	for i in 720:
		trial.output_angle = trial.last_strike+i*TAU/720.
		press.sample(trial.output_angle*ratio,0.)
		jig.sample(trial)
		var bottom: float = press.ram.position.y+tip.position.y-tip.mesh.size.y*.5
		var top := -INF
		for piece in jig.sectors:
			for v in vertices:
				top = maxf(top,(piece.transform*v).y+jig.bed.position.y)
		assert(bottom>=top-.000001)
		if not i: assert(is_equal_approx(bottom,top))
	jig.sample(s)
	game._process(0.)
	print("PASS: punch contacts the gear at bottom dead center, 720 clear poses")

func check_scrap():
	var runs := 0
	for step in 3:
		for fast in [false,true]:
			for cash in [60.,700.]:
				for phase in [0.,.74,.76]:
					var s := State.new()
					s.levels = [1,2,0,0]
					s.projects[0] = step
					s.shift(fast)
					s.output_angle = phase*TAU
					s.brass = cash
					assert(s.stage(1,1) or s.invest(1,step,1))
					var paid = s.simulation_copy()
					var balance := s.brass
					var drag := s.drag()
					assert(paid.load_sector() and s.load_sector(true))
					assert(s.brass==balance and s.milling_scrap and not s.load_sector())
					assert(is_equal_approx(s.strike_at-paid.strike_at,TAU*3.))
					assert(is_equal_approx(s.drag()-drag,s.SCRAP_DRAG))
					var eta := s.strike_seconds()
					assert(is_finite(eta) and eta>paid.strike_seconds())
					var cost: float = paid.lift_path(paid,4).finish
					var working = s.simulation_copy()
					var finish: float = working.lift_path(working,4).finish
					if phase==0. and cash==60. and not step:
						assert((finish<cost)==(not fast))
					var saved = restore(s)
					assert(saved.milling_scrap)
					var stop := s.strike_at
					saved.advance_offline(eta+5.)
					s.advance(eta-.001)
					assert(s.milling_scrap and s.sectors()==0 and s.output_angle<stop)
					for i in 101: s.advance(5.001/101.)
					assert(s.sectors()==1 and not s.milling_scrap and not s.strike_at)
					assert(is_equal_approx(s.last_strike,stop))
					assert(absf(s.brass-saved.brass)<.001 and absf(s.output_angle-saved.output_angle)<.0001)
					runs += 1
	var stalled := State.new()
	stalled.levels = [3,2,0,0]
	stalled.projects[0] = 2
	stalled.brass = 540
	stalled.shift(true)
	assert(stalled.invest(1,2,2) and stalled.load_sector(true))
	assert(is_inf(stalled.strike_seconds()))
	stalled.advance_offline(300.)
	assert(stalled.output_angle==0. and not stalled.sectors() and stalled.milling_scrap)
	stalled.shift(false)
	assert(is_finite(stalled.strike_seconds()))
	var bell := State.new()
	bell.levels = [3,2,3,0]
	bell.projects = [3,3,0,0,0]
	bell.brass = bell.cost(3)
	assert(bell.buy(3) and bell.load_sector(true))
	bell.jobs[3].left = .01
	var minted := bell.advance(.5)
	assert(bell.levels[3] and not bell.strike_at and not bell.milling_scrap)
	assert(absf(bell.brass-minted)<.0001)
	print("PASS: ",runs," scrap strikes, phase, reload, stall and Bell changeover")

# Compare all eight ways to make one gear. Keep the same drive and
# Reduction throughout, refitting between saving and powered lifts.
func check_feeds():
	for fast in [false,true]:
		var routes := []
		for mask in 8:
			var s := State.new()
			s.levels = [1,2,0,0]
			s.brass = 100.
			s.shift(fast)
			var times := Vector3.ZERO
			for tick in 2400:
				if s.complete(1):
					times.z = tick*.1
					break
				if s.projects[0] and not times.y: times.y = tick*.1
				if not s.order and not s.jobs: assert(s.stage(1,1) or s.invest(1,s.projects[0],1))
				if not s.bridge_gears:
					if not s.strike_at: s.load_sector(bool(mask & (1<<s.sectors())))
				else:
					if not times.x: times.x = tick*.1
					s.fit_bridge_gear(0,3 if s.jobs else 4)
				s.advance(.1)
			assert(times.x>0 and times.y>0 and times.z>0 and s.sectors()==3)
			routes.append(times)
		assert(routes[0].x<routes[1].x and routes[1].y<routes[0].y)
		assert((routes[1].z<routes[0].z)==(not fast))
		print("Sunwheel Speed ",fast," | gear, Terraces, Windmill | brass ",routes[0]," mixed ",routes[1]," scrap ",routes[7])

func run():
	check_sun_queue()
	check_cut_lifts(false)
	check_cut_lifts(true)
	check_supply_orders()
	check_star_priority()
	check_star_orders()
	check_star_shifts()
	check_pair_quotes()
	check_prepaid()
	check_routed_scrap()
	check_feeds()
	check_scrap()
	check_orders()
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	map = game.north
	if "--supplier-only" in OS.get_cmdline_user_args():
		game.state = star_start(20)
		game.state.muted = true
		game.island.populate(game.state)
		game.reset_view()
		settle()
		await supply_roofs(game.state)
		report_captures()
		quit()
		return
	if "--star-only" in OS.get_cmdline_user_args():
		game.state = star_start(10000)
		game.state.muted = true
		game.island.populate(game.state)
		game.reset_view()
		settle()
		await run_star(game.state)
		report_captures()
		quit()
		return
	await tower_transfer()
	if "--tower-only" in OS.get_cmdline_user_args():
		report_captures()
		quit()
		return
	await mid_cut_stock()
	if "--feed-only" in OS.get_cmdline_user_args():
		report_captures()
		quit()
		return
	await auto_forge()
	if "--auto-only" in OS.get_cmdline_user_args():
		report_captures()
		quit()
		return
	await queue_lift()
	if "--queue-only" in OS.get_cmdline_user_args():
		report_captures()
		quit()
		return
	await feed_from_sunwheel()
	await route_blank()
	await check_pairs()
	await cut_lift()
	if "--cut-only" in OS.get_cmdline_user_args():
		report_captures()
		quit()
		return
	var s = game.state
	var view = game.hud.production.press_view
	s.levels = [2,2,0,0]
	s.muted = true
	s.brass = 5.
	game.island.populate(s)
	game.reset_view()
	settle()
	key(KEY_D)
	settle()
	var src: Vector2 = view.LEFT.get_center()
	var p: Vector2 = view.jig(game)
	var press = game.island.press
	assert(press.jig.bed.is_visible_in_tree())
	pull(src,p)
	assert(not s.strike_at)
	s.brass = 100.
	click(src,true,false)
	key(KEY_ESCAPE)
	click(p,false)
	assert(not s.strike_at and view.active)
	await capture("empty")
	var trial = s.simulation_copy()
	game.state = trial
	trial.brass = 0.
	pull(view.RIGHT.get_center(),p)
	assert(trial.milling_scrap and not trial.brass)
	var jig = press.jig
	game._process(trial.strike_seconds()*.56)
	await capture("scrap-stack")
	assert(jig.shims[0].is_visible_in_tree() and not jig.blank.visible)
	for i in 720:
		var left := 4.25*(1.-i/720.)
		trial.output_angle = trial.strike_at-left*TAU
		jig.sample(trial)
		if left<.62:
			assert(not jig.shims[0].visible and jig.blank.visible)
			continue
		var front: float = press.ram.position.z+jig.punch.position.z+jig.punch.mesh.size.z*.5
		for sheet in jig.shims:
			var center: float = jig.bed.position.z+sheet.position.z
			assert(sheet.visible and center-.014/3.>=front-.000001)
			front = center+.014/3.
	game.state = s
	game._process(0.)
	for i in 3:
		var before: float = s.brass
		pull(src,p)
		assert(s.strike_at>0 and s.brass==before-s.SECTOR_PRICE)
		assert(not s.load_sector())
		var stop: float = s.strike_at
		for frame in 480:
			game._process(1./60)
			if s.output_angle>=stop: break
			assert(s.sectors()==i)
		assert(s.sectors()==i+1 and not s.strike_at)
		assert(press.jig.sectors[i].visible)
		await capture("strike"+str(i+1))
		game._process(1.25)
	check_contact(press,s)
	assert(restore(s).bridge_gears==[0] and not s.load_sector())
	var torque: float = s.stall_torque()
	var rate: float = s.yield_per_turn()
	pull(p,src)
	assert(s.stall_torque()==torque+2 and s.bridge_gears==[3])
	game._process(.1)
	assert(not press.jig.bed.visible)
	await capture("mill")
	pull(src,view.RIGHT.get_center())
	assert(s.stall_torque()==torque and is_equal_approx(s.yield_per_turn(),rate*1.15))
	assert(restore(s).bridge_gears==[4] and not s.fit_bridge_gear(1,3))
	await remote_gear(s)
	await windmill(s)
	await supply_roofs(s)
	await run_star(s)
	s.projects[0] = 3
	s.projects[1] = 3
	s.levels[2] = 3
	s.brass = 5000
	assert(s.buy(3))
	var gear = game.hud.production.gears
	click(gear.CREST.get_center(),true,false)
	assert(gear.slot==0)
	s.advance_offline(90.)
	click(gear.socket(game,3),false)
	assert(gear.slot<0)
	assert(s.levels[3] and s.clutch_fitted() and s.clutch_output()==4)
	game.island.populate(s)
	key(KEY_K)
	settle()
	assert(map.browsing)
	var slot: Vector2 = gear.TRAY.position+Vector2(29,31)
	click(slot,true,false)
	assert(gear.slot==0)
	await capture("clutch-map")
	click(gear.socket(game,3),false)
	assert(s.bridge_gears==[3])
	pull(slot,gear.AUTO.get_center())
	assert(s.clutch_fitted())
	assert(s.bridge_price(1)==s.GEAR_PRICES[1])
	report_captures()
	print("PASS: press jig, three real downstrokes and one transferable bridge gear")
	quit()

func remote_gear(s):
	key(KEY_D)
	settle()
	var panel = game.hud.production
	var gear = panel.gears
	assert(not panel.press_view.active)
	var grip: Vector2 = gear.CREST.get_center()
	var balance: float = s.brass
	var focus: Vector3 = game.focus
	var camera: Dictionary = game.current_view()
	for site in [3,4]:
		click(grip if site==3 else gear.projected(game,3),true,false)
		assert(gear.slot==0)
		var point: Vector2 = gear.projected(game,site)
		drag_stock(point)
		assert(gear.socket(game,site).is_equal_approx(point))
		await capture("roof-"+str(site))
		gear.compare(game.hud,0,true)
		for offer in [3,4]:
			var sim = s.simulation_copy()
			sim.fit_bridge_gear(0,offer)
			assert(sim.stage(1,1))
			var bid: Array = gear.comparisons[offer][4]
			assert("Terraces funded" in bid[0] and "Reduction" in bid[2])
			var duration: float = sim.lift_path(sim,4).finish
			assert(game.hud.duration_text(duration) in bid[2])
		assert(gear.target(game,point)==site)
		click(point,false)
		assert(s.bridge_gears==[site] and game.focus==focus and s.brass==balance)
		var part = game.island.roof_coupling
		assert(part.is_visible_in_tree())
		var before: float = part.global_rotation.y
		var motion: float = game.island.motion
		game._process(.15)
		var arc: float = (game.island.motion-motion)*s.local_ratio(site-3)
		assert(arc>0 and absf(angle_difference(part.global_rotation.y,before)-arc)<.00001)
		game.focus = part.global_position
		game.automatic = false
		game.zoom = 1.85
		game.pitch = 1.02
		game.update_camera()
		var live: Vector2 = gear.projected(game,site)
		game.hud.mouse = live
		await capture("socket-"+str(site))
		if output: assert(game.hud.coupling_hover)
		click(live,true,false)
		assert(gear.slot==0 and not gear.roof(game,7-site).is_finite())
		var fallback: Vector2 = gear.socket(game,7-site)
		assert(gear.target(game,fallback)==7-site)
		key(KEY_ESCAPE)
		click(fallback,false)
		assert(s.bridge_gears==[site])
		game.focus = focus
		game.automatic = camera.auto
		game.zoom = camera.zoom
		game.pitch = camera.pitch
		game.update_camera()
		await capture("return-"+str(site))
		balance = s.brass
	await compare_funding(s,gear)
	s.projects[0] = 2
	s.brass = 676
	assert(s.invest(1,2,2))
	game.island.populate(s)
	game.fly_to(1)
	settle()
	assert(game.region==1 and s.jobs.has(4))
	assert(not s.fit_bridge_gear(0,s.WINDMILL_CLUTCH))
	var pos: Vector3 = game.focus
	var src: Vector2 = gear.box(panel,game).get_center()
	var mill: Vector2 = gear.socket(game,3)
	await capture("sunwheel")
	click(src,true,false)
	assert(gear.slot==0)
	gear.compare(game.hud,0,true)
	for site in [3,4]:
		var trial = s.simulation_copy()
		trial.fit_bridge_gear(0,site)
		var t: float = panel.completion(trial,4,trial.twin_press,trial.drive)
		assert(is_finite(t))
		trial.advance_offline(t)
		var text: Array = gear.comparisons[site][4]
		print("Sunwheel ",site," ",text)
		assert(game.hud.duration_text(t) in text[0] and game.hud.balance(trial.brass) in text[1])
		var wait: float = trial.simulation_copy()._wait_for_price(trial.cost(2))
		assert(game.hud.duration_text(t+wait) in text[2])
		assert(trial.available(2) and trial.buy(2)==(site==4))
	await capture("compare")
	key(KEY_ESCAPE)
	click(mill,false)
	assert(s.bridge_gears==[4])
	var cash: float = s.brass
	pull(src,mill)
	assert(s.bridge_gears==[3] and s.brass==cash and game.focus==pos and game.region==1)
	click(panel.CITY.get_center(),true,false)
	click(panel.CITY.get_center(),false)
	assert(panel.opened)
	await capture("card")
	pull(gear.box(panel,game).get_center(),gear.socket(game,4))
	assert(s.bridge_gears==[4] and panel.opened)
	key(KEY_ESCAPE)
	pull(src,mill)
	assert(s.bridge_gears==[3])
	key(KEY_K)
	settle()
	assert(map.browsing)
	await capture("map")
	pull(gear.box(panel,game).get_center(),gear.socket(game,4))
	assert(map.browsing and s.bridge_gears==[4])
	key(KEY_K)
	settle()
	s.advance_offline(180.)
	assert(s.complete(1))

# The mill wins the first race, the press wins the second. Replay
# the full interval without winding and actually buy the roof spires.
func compare_funding(s,gear):
	var original = game.state
	var trial := State.new()
	trial.levels = [2,2,0,0]
	trial.muted = true
	trial.bridge_gears = s.bridge_gears.duplicate()
	trial.brass = trial.PROJECT_COSTS[0][0]
	assert(trial.invest(1,0,1))
	game.state = trial
	game.island.populate(trial)
	game.fly_to(1)
	settle()
	click(gear.CREST.get_center(),true,false)
	assert(gear.slot==0)
	gear.compare(game.hud,0,true)
	var done := []
	var paid := []
	for site in [3,4]:
		var run = trial.simulation_copy()
		run.fit_bridge_gear(0,site)
		var t := 0.
		while run.jobs and t<40.:
			run.advance(.01)
			t += .01
		done.append(t)
		while run.brass<run.PROJECT_COSTS[0][1] and t<60.:
			run.advance(.01)
			t += .01
		paid.append(t)
		assert(run.invest(1,1,1))
		var line: String = gear.comparisons[site][4][2]
		assert("Roof spires funded" in line and absf(float(line.split(" ")[-2])-t)<.065)
	assert(done[0]<done[1] and paid[0]>paid[1])
	print("Terraces done / roof spires funded ",done,paid)
	await capture("funding")
	key(KEY_ESCAPE)
	click(gear.CREST.get_center(),false)
	game.state = original

func windmill(s):
	var gear = game.hud.production.gears
	game.island.populate(s)
	game.fly_to(0)
	settle()
	assert(s.clutch_available(0) and not s.clutch_available(1))
	var source: Vector2 = gear.CREST.get_center()
	var socket: Vector2 = gear.AUTO.get_center()
	s.brass = s.cost(2)
	var cash: float = s.brass
	click(source,true,false)
	assert(gear.windmill(game).is_finite())
	await capture("overview")
	key(KEY_ESCAPE)
	click(source,false)
	game.fly_to(1)
	settle()
	key(KEY_F)
	settle()
	assert(game.roof_focused)
	click(source,true,false)
	var hub: Vector2 = gear.windmill(game)
	assert(hub.is_finite(),str([hub,gear.hub_point]))
	await capture("hub")
	var saved: float = game.yaw
	game.yaw += PI
	game.update_camera()
	assert(not gear.windmill(game).is_finite())
	game.yaw = saved
	game.update_camera()
	cash = s.brass
	click(hub,false)
	assert(s.clutch_fitted() and s.brass==cash and "Auto" in game.hud.message)
	settle()
	assert(game.island.districts.clutch_seat==4)
	await capture("brass")
	key(KEY_F)
	settle()
	game.fly_to(0)
	settle()
	assert(s.clutch_fitted() and s.brass>=cash and s.clutch_output()==4)
	assert(restore(s).clutch_fitted())
	assert(s.buy(2))
	game.island.populate(s,2)
	settle()
	assert(s.clutch_output()==3 and game.island.districts.clutch_seat==3)
	click(source,true,false)
	assert(gear.slot==0)
	await capture("clutch")
	var manual = s.simulation_copy()
	assert(manual.fit_bridge_gear(0,3))
	assert(manual.stall_torque()==s.stall_torque() and manual.main_batch()==s.main_batch())
	click(gear.socket(game,4),false)
	assert(s.bridge_gears==[4])
	pull(source,socket)
	assert(restore(s).clutch_output()==3)
	game._process(30.)
	settle()
	assert(s.levels[2]==1 and s.clutch_output()==4)
	await capture("idle")

func drag_stock(p: Vector2):
	var e := InputEventMouseMotion.new()
	e.position = p
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._input(e)

func manual_restart(base,site: int):
	var s = base.simulation_copy()
	game.state = s
	game.hud.timer = 0.
	game.island.populate(s)
	game.fly_to(0)
	settle()
	assert(game.restart_site()==site and not s.indexing_star())
	var start: Vector2 = game.screen_point(game.bench_source())
	var hub: Vector2 = game.restart_hub()
	assert(hub.is_finite(),str([site,start,hub]))
	var cash: float = s.brass
	var shafts: Array = s.shafts.duplicate()
	var remaining: float = s.jobs[site+3].left
	var gears: Array = s.bridge_gears.duplicate()
	await capture("manual-stop-%d"%site)
	var heading: float = game.yaw
	var reachable := 0
	for i in 16:
		game.yaw = heading+TAU*i/16.
		game.update_camera()
		var source: Vector2 = game.screen_point(game.bench_source())
		var target: Vector2 = game.restart_hub()
		if not target.is_finite(): continue
		game.start = source
		game.pointer = source
		game.placing = true
		game.begin_hub_restart()
		game.update_drag(target)
		assert(not game.restart_torque,str([site,i,source,target,game.hud.selector_center()]))
		reachable += 1
		game.abort_drag()
	assert(reachable>=8)
	game.yaw = heading
	game.update_camera()
	click(start,true,false)
	await capture("manual-choices-%d"%site)
	var selector: Vector2 = game.restart_selector()
	assert(selector.is_finite(),str([start,game.hud.selector_center(),hub,game.pickup_radius()]))
	drag_stock(selector)
	await capture("manual-selector-%d"%site)
	assert(game.restart_torque and s.drive and s.couplings[site-1]==2)
	key(KEY_ESCAPE)
	click(hub,false)
	assert(s.drive and s.overloaded() and not game.restart_torque)
	var both = s.simulation_copy()
	game.state = both
	click(start,true,false)
	var times: Vector2 = game.restart_times
	assert(times.y<times.x and is_finite(times.x))
	drag_stock(selector)
	drag_stock(hub)
	await capture("manual-both-%d"%site)
	click(hub,false)
	assert(not both.drive and both.couplings[site-1]==1 and both.brass==cash and both.shafts==shafts)
	var replay = restore(both)
	replay.advance_offline(times.y-.02)
	assert(replay.jobs.has(site+3))
	replay.advance(.04)
	assert(not replay.jobs.has(site+3))
	game.state = s
	click(start,true,false)
	drag_stock(hub)
	assert(game.restart_drag_site==site)
	await capture("manual-drag-%d"%site)
	click(hub,false)
	assert(s.brass==cash and s.shafts==shafts and s.jobs[site+3].left==remaining)
	assert(s.couplings[site-1]==1 and s.drive and s.bridge_gears==gears)
	assert(not game.restart_site() and not s.indexing_star())
	game._process(.4)
	assert(s.speed>0 and s.jobs[site+3].left<remaining)
	await capture("manual-turn-%d"%site)
	var saved = restore(s)
	saved.advance_offline(times.x-.42)
	assert(saved.jobs.has(site+3))
	saved.advance(.04)
	assert(not saved.jobs.has(site+3) and not saved.order and saved.projects[site-1]==base.projects[site-1]+1)

func tower_transfer():
	var original = game.state
	var gear = game.hud.production.gears
	var src: Vector2 = gear.CREST.get_center()
	var base := State.new()
	base.levels = [2,2,0,0]
	base.projects[0] = 2
	base.bridge_gears = [4]
	base.brass = 800
	base.muted = true
	base.shift(true)
	assert(base.invest(1,2,2) and base.overloaded())
	await manual_restart(base,1)
	var manual = star_start(10000)
	manual.shift(true)
	manual.projects[1] = 1
	assert(manual.fit_bridge_gear(0,4) and manual.invest(2,1,2))
	manual.advance_offline(300.)
	await manual_restart(manual,2)
	game.state = base
	game.island.populate(base)
	game.fly_to(1)
	settle()
	var line = game.island.districts.lines[1]
	var pose: Vector3 = game.focus
	for site in [3,4]:
		for pair in [1,2]:
			var s = base.simulation_copy()
			game.state = s
			var dest: Vector2 = game.screen_point(line.wheels[pair-1][0].global_position)
			var cash: float = s.brass
			click(src,true,false)
			assert(gear.tower_drag)
			drag_stock(dest)
			assert(not gear.pair_drop(game,dest))
			drag_stock(gear.socket(game,site))
			if site==3 and pair==1: await capture("tower-short")
			drag_stock(dest)
			assert(gear.pair_drop(game,dest)==pair)
			var q: Dictionary = gear.tower_route(game,site,pair)
			assert(is_finite(q.finish))
			if site==3 and pair==1:
				await capture("tower-transfer")
				key(KEY_ESCAPE)
				click(dest,false)
				assert(s.overloaded() and s.drive and s.bridge_gears==[4])
				click(src,true,false)
				drag_stock(gear.socket(game,site))
				drag_stock(dest)
			click(dest,false)
			assert(s.bridge_gears==[site] and not s.drive and s.output_slot(1)==pair)
			assert(s.brass==cash and not s.overloaded() and game.focus==pose)
			assert(is_equal_approx(s.drum_capacity(1,pair),q.capacity))
			if site==3 and pair==1:
				game._process(.1)
				await capture("tower-fitted")
				q.finish -= .1
			var saved = restore(s)
			saved.advance_offline(q.finish-.001)
			assert(saved.jobs.has(4))
			saved.advance(.002)
			assert(saved.projects[0]==3 and absf(saved.brass-q.brass)<.05)
	var live = base.simulation_copy()
	game.state = live
	click(src,true,false)
	var roof: Vector2 = gear.socket(game,3)
	drag_stock(roof)
	click(roof,false)
	assert(live.bridge_gears==[3] and live.drive and live.overloaded())
	live.shift(false)
	click(src,true,false)
	drag_stock(gear.socket(game,4))
	game._process(live.lift_path(live.simulation_copy(),4).seconds+.02)
	click(game.screen_point(line.ports[0]),false)
	assert(live.bridge_gears==[3] and live.output_slot(1)==2)
	game.state = original
	game.island.populate(original)
	game.fly_to(0)
	settle()
	print("PASS: Windmill workshop and pair transfers")

func mid_cut_stock():
	var original = game.state
	var panel = game.hud.production
	var gear = panel.gears
	var src: Vector2 = panel.CITY.get_center()
	var one: Vector2 = gear.CREST.get_center()
	var two: Vector2 = gear.SCRAP.get_center()
	var base := State.new()
	base.levels = [2,2,0,0]
	base.brass = 260.
	base.muted = true
	assert(base.route_scrap(3) and base.invest(1,0,1))
	base.advance(1.)
	game.state = base
	game.island.populate(base)
	game.fly_to(1)
	settle()
	var focus: Vector3 = game.focus
	var price := base.brass
	var hit := base.strike_at
	assert(base.spare_feeds()==2 and base.milling_scrap)
	await capture("stock-before")
	for n in 3:
		var s = base.simulation_copy()
		game.state = s
		var dst := two if n==2 else one
		click(src,true,false)
		drag_stock(dst)
		assert(panel.pressed==panel.FEED and gear.feed_stroke==hit)
		if n==2: await capture("stock-compare")
		var quote: Vector3 = gear.feed_times(s,4,n)
		if not n: key(KEY_ESCAPE)
		click(dst,false)
		assert(s.forge_stock==n and s.brass==price-n*s.SECTOR_PRICE)
		assert(s.strike_at==hit and s.milling_scrap and game.focus==focus)
		var saved = restore(s)
		assert(saved.forge_stock==n and saved.strike_at==hit and saved.milling_scrap)
		var cancel = restore(s)
		assert(cancel.route_scrap(0) and cancel.brass==price and cancel.strike_at==hit)
		assert(not cancel.prepay_feeds(1))
		saved.advance_offline(quote.x-.002)
		assert(not saved.bridge_gears)
		saved.advance(.004)
		assert(saved.bridge_gears==[3] and not saved.forge_stock)
		s.advance_offline(quote.y-.002)
		assert(s.jobs.has(4))
		s.advance(.004)
		assert(s.projects[0]==1)
		s.advance_offline(quote.z-quote.y-.004)
		assert(s.brass<s.project_price(1))
		s.advance(.005)
		assert(s.brass>=s.project_price(1))
		print("Mid-cut stock ",n," | gear, Terraces, Spires funded ",quote)
	var stale = base.simulation_copy()
	game.state = stale
	click(src,true,false)
	drag_stock(one)
	game._process(stale.strike_seconds()+.01)
	var cash: float = stale.brass
	click(one,false)
	assert(stale.brass==cash and stale.spare_feeds()==1)
	stale.brass = 29.
	pull(src,one)
	assert(stale.brass==29. and not stale.forge_stock)
	stale.brass = 60.
	pull(src,two)
	assert(stale.brass==60. and not stale.forge_stock)
	pull(src,one)
	assert(stale.brass==30. and stale.forge_stock==1)
	game.state = original
	game.island.populate(original)
	game.fly_to(0)
	settle()
	print("PASS: mid-cut brass stock")

func feed_from_sunwheel():
	var original = game.state
	var s := State.new()
	game.state = s
	s.muted = true
	s.levels = [2,2,0,0]
	s.brass = 5.
	assert(s.stage(1,1))
	game.island.populate(s)
	game.fly_to(1)
	settle()
	var panel = game.hud.production
	var src: Vector2 = panel.CITY.get_center()
	var dst: Vector2 = panel.gears.CREST.get_center()
	var focus: Vector3 = game.focus
	pull(src,dst)
	assert(not s.strike_at)
	s.brass = 100.
	await capture("remote-invite")
	var scrap: Vector2 = panel.gears.SCRAP.get_center()
	var milled = s.simulation_copy()
	game.state = milled
	click(src,true,false)
	drag_stock(scrap)
	await capture("remote-scrap")
	if output:
		var bids: Array = panel.gears.feed_quotes
		assert(bids[0].x<bids[1].x and bids[0].y>bids[1].y)
	key(KEY_ESCAPE)
	click(scrap,false)
	assert(not milled.milling_scrap and milled.brass==100.)
	pull(src,scrap)
	assert(milled.milling_scrap and milled.brass==100. and game.focus==focus)
	game._process(1.)
	await capture("remote-milling")
	game._process(milled.strike_seconds()+.001)
	assert(milled.sectors()==1 and not milled.milling_scrap)
	game.state = s
	game._process(0.)
	click(src,true,false)
	drag_stock(dst)
	assert(panel.pressed==panel.FEED)
	await capture("remote-cost")
	if output:
		var trial = s.simulation_copy()
		assert(trial.load_sector())
		var quote: String = panel.gears.feed_note
		assert(game.hud.duration_text(s.funding_seconds(s.drive)) in quote)
		assert(game.hud.duration_text(trial.funding_seconds(s.drive)) in quote)
	key(KEY_ESCAPE)
	click(dst,false)
	assert(s.brass==100. and not s.strike_at)
	click(src,true,false)
	drag_stock(src+Vector2.DOWN*40)
	assert(panel.selecting())
	key(KEY_ESCAPE)
	click(dst,false)
	assert(not panel.opened and not s.strike_at)
	for i in 3:
		var cash := s.brass
		pull(src,dst)
		assert(s.strike_at and s.brass==cash-s.SECTOR_PRICE)
		pull(src,dst)
		assert(s.brass==cash-s.SECTOR_PRICE)
		if not i: await capture("remote-stroke")
		var target := s.strike_at
		for frame in 600:
			game._process(1./60.)
			if s.output_angle>=target: break
			assert(s.sectors()==i)
		assert(s.sectors()==i+1 and not s.strike_at)
		assert(game.region==1 and game.focus==focus)
	await capture("remote-ready")
	pull(dst,panel.gears.socket(game,4))
	assert(s.bridge_gears==[4] and game.region==1)
	game.state = original
	game.island.populate(original)
	game.fly_to(0)
	settle()
	print("PASS: remote feed, die selector, cancellation and three shaft strikes")

func check_prepaid():
	var runs := 0
	for first in 3:
		for fast in [false,true]:
			for turn in [.0,.74,.76]:
				for site in [3,4]:
					var s := State.new()
					s.levels = [2,2,0,0]
					s.shift(fast)
					s.output_angle = turn*TAU
					s.matching_angle = first*s.SECTOR_ANGLE
					s.brass = (3-first)*30-1
					assert(not s.order_brass_gear() and not s.strike_at)
					s.brass += 1
					var manual = s.simulation_copy()
					assert(s.order_brass_gear() and not s.brass)
					if site==4: assert(s.route_scrap(4))
					var eta := s.forge_seconds()
					var idle = restore(s)
					idle.advance_offline(eta+.001)
					assert(idle.bridge_gears==[site] and idle.forge_stock==0)
					for n in range(first,3):
						s = restore(s)
						assert(s.forge_stock==2-n and manual.load_sector())
						assert(is_equal_approx(s.strike_at,manual.strike_at))
						var dt: float = manual.strike_seconds()+.000001
						s.advance(dt)
						manual.advance(dt)
						assert(s.sectors()==n+1)
					assert(manual.fit_bridge_gear(0,site))
					assert(s.bridge_gears==manual.bridge_gears and not s.forge_stock)
					assert(absf(s.brass-manual.brass)<.001 and absf(s.speed-manual.speed)<.0001)
					runs += 1
	var bell := State.new()
	bell.levels = [3,2,3,0]
	bell.projects = [3,3,0,0,0]
	bell.brass = 20000
	assert(bell.buy(3))
	bell.jobs[3].left = .01
	var plain = bell.simulation_copy()
	assert(bell.order_brass_gear())
	bell.advance_offline(.5)
	plain.advance_offline(.5)
	assert(bell.levels[3] and not bell.forge_stock and not bell.strike_at)
	assert(is_equal_approx(plain.brass,bell.brass))
	print("PASS: ",runs," prepaid gears, partial blanks, reloads and Bell refund")

func check_routed_scrap():
	var paths := 0
	for first in 3:
		for fast in [false,true]:
			for site in [3,4]:
				for funded in [false,true]:
					var s := State.new()
					s.levels = [2,2,0,0]
					s.shift(fast)
					s.brass = 1100. if funded else 50.
					s.output_angle = (.76 if fast else .74)*TAU
					s.matching_angle = first*s.SECTOR_ANGLE
					assert(s.invest(1,0) if funded else s.stage(1,1))
					var manual = s.simulation_copy()
					var balance := s.brass
					assert(s.route_scrap(site) and s.milling_scrap and s.brass==balance)
					var eta := s.forge_seconds()
					assert(is_finite(eta))
					var saved = restore(s)
					saved.advance_offline(eta-.001)
					assert(saved.bridge_gears.is_empty() and saved.forge_site==site)
					saved.advance_offline(.002)
					assert(saved.bridge_gears==[site] and not saved.forge_site and not saved.milling_scrap)
					for n in range(first,3):
						assert(manual.load_sector(true))
						var t: float = manual.strike_seconds()
						assert(absf(s.strike_seconds()-t)<.00001,str([n,fast,first,site,funded,t,s.strike_seconds(),s.speed,manual.speed,s.output_angle,manual.output_angle]))
						for j in 10: s.advance((t+.00000001)*.1)
						manual.advance(t+.00000001)
						assert(s.sectors()==n+1 and s.sectors()==manual.sectors())
						if n<2: s = restore(s)
					assert(manual.fit_bridge_gear(0,site))
					assert(absf(s.speed-manual.speed)<.0001 and absf(s.brass-manual.brass)<.001)
					assert(s.drag()==manual.drag() and s.yield_per_turn()==manual.yield_per_turn())
					paths += 1
	var stall := State.new()
	stall.levels = [3,2,0,0]
	stall.projects[0] = 2
	stall.brass = 540
	stall.shift(true)
	assert(stall.invest(1,2,2) and stall.route_scrap(4))
	assert(not is_finite(stall.forge_seconds()))
	stall.advance_offline(100)
	assert(stall.forge_site==4 and not stall.sectors())
	stall.shift(false)
	stall.advance_offline(200)
	assert(stall.bridge_gears==[4])
	var bell := State.new()
	bell.levels = [3,2,3,0]
	bell.projects = [3,3,0,0,0]
	bell.brass = 20000
	assert(bell.buy(3) and bell.route_scrap(3))
	bell.jobs[3].left = .01
	assert(not is_finite(bell.forge_seconds()))
	bell.advance_offline(30)
	assert(not bell.forge_site and not bell.milling_scrap and not bell.strike_at)
	print("PASS: ",paths," routed gears match manual cuts, plus stall and Bell")

func stamp_to_roof(base):
	var panel = game.hud.production
	var gear = panel.gears
	var src: Vector2 = panel.CITY.get_center()
	var via: Vector2 = gear.CREST.get_center()
	var dest: Vector2 = gear.roof(game,3,true)
	assert(dest.is_finite())
	for mode in ["short","escape","stop","finish"]:
		var s = base.simulation_copy()
		game.state = s
		s.brass = 89. if mode=="short" else 90.
		click(src,true,false)
		drag_stock(via)
		drag_stock(dest)
		assert(panel.pressed==panel.FEED)
		if mode=="escape": key(KEY_ESCAPE)
		if mode=="finish": await capture("stamp-roof")
		click(dest,false)
		if mode in ["short","escape"]:
			assert(not s.forge_site and not s.strike_at and s.brass>=89.)
			continue
		assert(s.forge_stock==2 and not s.brass and not s.milling_scrap and s.forge_site==3)
		if mode=="stop":
			click(via,true,false)
			drag_stock(gear.STOP.get_center())
			await capture("stamp-stop")
			click(gear.STOP.get_center(),false)
			assert(not s.forge_site and not s.forge_stock and s.brass==60.)
		else:
			var eta: float = s.forge_seconds()
			var loaded = restore(s)
			loaded.advance_offline(eta+.01)
			assert(loaded.bridge_gears==[3] and not loaded.forge_stock)
	game.state = base
	print("PASS: drag brass through Stamp to Gearmill, save, refund and cancel")

func route_blank():
	var original = game.state
	var s := State.new()
	game.state = s
	s.muted = true
	s.levels = [2,2,0,0]
	s.brass = 70
	game.island.populate(s)
	game.reset_view()
	settle()
	await stamp_to_roof(s)
	var gear = game.hud.production.gears
	var src: Vector2 = gear.CREST.get_center()
	click(src,true,false)
	assert(gear.routing() and gear.city(game))
	var roof: Vector2 = gear.projected(game,3)
	assert(gear.target(game,roof)==3)
	drag_stock(roof)
	await capture("forge-roof")
	key(KEY_ESCAPE)
	click(roof,false)
	assert(not s.strike_at and not s.forge_site)
	pull(src,roof)
	assert(s.forge_site==3 and s.milling_scrap)
	var hit := s.strike_at
	game.fly_to(1)
	settle()
	var focus: Vector3 = game.focus
	assert(s.stage(1,1))
	click(src,true,false)
	var target: Vector2 = gear.socket(game,4)
	drag_stock(target)
	await capture("forge-options")
	gear.compare(game.hud,0,true)
	assert(is_equal_approx(gear.forge_eta,s.forge_seconds()))
	click(target,false)
	assert(s.forge_site==4 and s.strike_at==hit)
	click(src,true,false)
	drag_stock(gear.STOP.get_center())
	await capture("forge-stop")
	click(gear.STOP.get_center(),false)
	assert(not s.forge_site and s.strike_at==hit)
	game._process(s.strike_seconds()+.001)
	assert(s.sectors()==1 and not s.strike_at)
	s.brass += s.SECTOR_PRICE
	assert(s.load_sector())
	hit = s.strike_at
	pull(src,target)
	assert(s.forge_site==4 and not s.milling_scrap and s.strike_at==hit)
	game._process(s.strike_seconds()+.001)
	assert(s.sectors()==2 and s.milling_scrap)
	await capture("forge-pending")
	click(src,true,false)
	drag_stock(gear.socket(game,3))
	game._process(s.strike_seconds()+.001)
	click(gear.socket(game,3),false)
	assert(s.bridge_gears==[4] and not s.forge_site and game.focus==focus)
	assert(game.island.roof_coupling.visible)
	await capture("forge-done")
	game.state = original
	game.island.populate(original)
	game.fly_to(0)
	settle()
	print("PASS: route from roof, retarget, pause, resume, stale release")

func check_pairs():
	var original = game.state
	var s := State.new()
	game.state = s
	s.muted = true
	s.levels = [1,2,0,0]
	s.bridge_gears = [4]
	game.island.populate(s)
	game.fly_to(1)
	settle()
	s.speed = 0
	s.brass = s.lift_price(4)
	var gear = game.hud.production.gears
	var src: Vector2 = gear.CREST.get_center()
	var wheels = game.island.districts.lines[1].wheels
	var p: Vector2 = game.screen_point(wheels[1][0].global_position)
	pull(src,p)
	assert(not s.jobs and not s.order and s.bridge_gears==[4])
	click(src,true,false)
	assert(gear.pairing(game))
	drag_stock(gear.socket(game,3))
	var start_yaw: float = game.yaw
	var line = game.island.districts.lines[1]
	for i in 72:
		game.yaw = start_yaw+TAU*i/72.
		game.update_camera()
		var outlines := [game.hud.pair_outline(line,0),game.hud.pair_outline(line,1)]
		var tags = gear.pair_tags(game,outlines)
		assert(not tags[0].intersects(tags[1]))
		for j in 2: assert(gear.pair_drop(game,tags[j].get_center())==j+1)
		for tag in tags:
			assert(tag.has_area() and not tag.intersects(gear.card(game,3)) and not tag.intersects(gear.card(game,4)))
			for outline in outlines:
				for point in outline: assert(not tag.has_point(point))
	game.yaw = start_yaw
	game.update_camera()
	key(KEY_ESCAPE)
	click(src,false)
	click(src,true,false)
	await capture("sun-choice")
	drag_stock(gear.socket(game,3))
	drag_stock(p)
	assert(gear.pair_drop(game,p)==2)
	await capture("sun-order")
	gear.compare_pairs(s)
	var mill = gear.sun_paths[Vector2i(3,2)]
	var press = gear.sun_paths[Vector2i(4,1)]
	assert(mill.finish<press.finish and press.ready<mill.ready)
	key(KEY_ESCAPE)
	click(p,false)
	assert(not s.jobs and s.bridge_gears==[4] and s.brass==s.lift_price(4))
	var empty = s.simulation_copy()
	click(src,true,false)
	drag_stock(gear.socket(game,3))
	click(p,false)
	assert(s.bridge_gears==[3] and s.jobs.has(4) and s.couplings[0]==2 and not s.brass)
	game.state = empty
	empty.brass = 0
	game.island.populate(empty)
	var yaw: float = game.yaw
	game.yaw += 1.6
	game.update_camera()
	p = game.screen_point(wheels[0][0].global_position)
	click(src,true,false)
	drag_stock(gear.socket(game,4))
	drag_stock(p)
	await capture("sun-saving")
	click(p,false)
	assert(empty.order==1 and empty.ordered_slot==1 and not empty.jobs)
	game.yaw = yaw
	game.state = original
	game.island.populate(original)
	game.fly_to(0)
	settle()
	print("PASS: route to an actual pair, cancel, pay, or save")

func check_pair_quotes():
	var gear = preload("res://bridge_gears.gd").new()
	for step in 3:
		for paid in [false,true]:
			var s := State.new()
			s.levels = [1,2,0,0]
			s.projects[0] = step
			s.bridge_gears = [0]
			s.brass = s.lift_price(4) if paid else 0
			gear.sun_step = step
			gear.refresh = 0
			gear.compare_pairs(s)
			assert(not s.jobs and not s.order and s.bridge_gears==[0])
			for key in gear.sun_paths:
				var path = gear.sun_paths[key]
				var trial = s.simulation_copy()
				assert(trial.fit_bridge_gear(0,key.x))
				if paid: assert(trial.invest(1,step,key.y))
				else: assert(trial.stage(1,key.y))
				var t := 0.
				while trial.projects[0]==step and t<200:
					trial.advance(.1)
					t += .1
				assert(absf(path.finish-t)<.101,str([key,step,paid,t,path.finish]))
				var next: int = trial.followup_job(1)
				while trial.brass<trial.lift_price(next) and t<200:
					trial.advance(.1)
					t += .1
				assert(absf(path.ready-t)<.101,str([key,step,paid,t,path.ready]))
	print("PASS: all 24 roof and pair quotes match replay through next purchase")

func run_star(s):
	var gear = game.hud.production.gears
	game.fly_to(2)
	settle()
	if game.bridge_connecting(): assert(not gear.star_view(game))
	game._process(8.)
	settle()
	var src: Vector2 = gear.CREST.get_center()
	s.brass = 10000
	var edge: Vector2 = gear.CREST.end-Vector2(4,4)
	click(edge,true,false)
	click(edge,false)
	assert(not s.order and not s.jobs and s.brass==10000)
	var mixed: Vector2 = gear.star_card(gear.DOME_PLAN).get_center()
	var plan = s.simulation_copy()
	game.state = plan
	plan.shift(true)
	plan.brass = 430
	click(src,true,false)
	drag_stock(mixed)
	gear.refresh_star(plan)
	var saving: Array = gear.star_paths
	assert(gear.star_preview==gear.DOME_PLAN and is_finite(saving.back()))
	await capture("star-saving")
	click(mixed,false)
	assert(plan.star_pair()==1 and plan.ordered_slot==2 and plan.brass==430 and not plan.jobs)
	assert(plan.star_times()==saving)
	assert(plan.star_times(true)==gear.windmill_paths)
	click(src,true,false)
	drag_stock(gear.star_card(1).get_center())
	gear.refresh_star(plan)
	assert(is_finite(gear.windmill_paths.back()))
	await capture("star-reserved")
	key(KEY_ESCAPE)
	click(gear.star_card(1).get_center(),false)
	click(src,true,false)
	drag_stock(gear.star_card(2).get_center())
	gear.refresh_star(plan)
	assert(not is_finite(gear.windmill_paths.back()))
	await capture("star-revise")
	click(gear.star_card(2).get_center(),false)
	assert(plan.star_pair()==2 and plan.ordered_slot==2)
	pull(src,gear.STAR_TRACK.get_center())
	assert(not plan.star_pair() and plan.order==2)
	pull(src,gear.star_card(1).get_center())
	assert(plan.star_pair()==1 and plan.brass==430)
	plan.cancel_order()
	assert(not plan.star_pair() and plan.clutch_fitted())
	plan.brass = 10000
	click(src,true,false)
	drag_stock(mixed)
	gear.refresh_star(plan)
	var quote: Array = gear.star_paths
	assert(gear.star_preview==gear.DOME_PLAN and quote.size()==3)
	assert(quote[0]==gear.star_quotes[2][0] and quote[2]<gear.star_quotes[1].back())
	await capture("star-mixed")
	key(KEY_ESCAPE)
	click(mixed,false)
	assert(plan.brass==10000 and plan.clutch_fitted() and not plan.jobs)
	pull(src,mixed)
	assert(plan.brass==8000 and plan.couplings[1]==2 and plan.star_pair()==1)
	var replay = restore(plan)
	replay.advance_offline(quote[0]+.01)
	assert(replay.projects[1]==1 and replay.couplings[1]==1 and not replay.star_pair())
	replay.advance_offline(quote[2]-quote[0]-.1)
	assert(replay.projects[1]==2)
	replay.advance_offline(.2)
	assert(replay.complete(2) and replay.clutch_fitted())
	game.state = s
	game.island.populate(s)
	settle()
	for fast in [true,false]:
		var trial = s.simulation_copy()
		game.state = trial
		trial.shift(fast)
		var over: Vector2 = gear.star_card(2).get_center()
		click(src,true,false)
		drag_stock(over)
		gear.refresh_star(trial)
		gear.compare(game.hud,0,true)
		for site in [3,4]:
			assert("Overdrive" in gear.comparisons[site][4].back())
		await capture("star-warning" if fast else "star-speed")
		assert(gear.star_preview==2 and gear.target(game,over)==s.STAR_INDEX)
		assert(gear.star_paths==trial.star_times(false,2))
		assert(gear.windmill_paths==trial.star_times(true,2))
		assert(is_finite(gear.star_paths.back())!=fast)
		if fast:
			key(KEY_ESCAPE)
			click(over,false)
			assert(not trial.jobs and trial.clutch_fitted())
			pull(src,over)
			assert(trial.can_queue_star() and trial.couplings[1]==2)
			var down: Vector2 = gear.star_card(1).get_center()
			var brass: float = trial.brass
			var angle: float = trial.shafts[1]
			click(src,true,false)
			drag_stock(down)
			gear.refresh_star(trial)
			assert(is_finite(gear.star_paths.back()) and not is_finite(gear.star_quotes[2].back()))
			await capture("star-downshift")
			click(down,false)
			assert(trial.star_pair()==1 and trial.brass==brass and trial.shafts[1]==angle)
			pull(src,gear.STAR_TRACK.get_center())
			assert(not trial.star_pair() and trial.couplings[1]==2)
			pull(src,down)
			game._process(.1)
			await capture("star-armed")
			game._process(trial.star_times()[0]+.01)
			assert(trial.projects[1]==1 and trial.couplings[1]==1 and trial.indexing_star())
			assert(not trial.star_pair())
			await capture("star-engaged")
			# A late manual change can still stall the dome. Recover
			# without cancelling the next order or buying it twice.
			key(KEY_2)
			assert(trial.couplings[1]==2)
			trial.advance_offline(300.)
			settle()
			assert(trial.overloaded() and trial.projects[1]==1)
			await capture("star-stopped")
			brass = trial.brass
			key(KEY_1)
			assert(trial.indexing_star() and trial.couplings[1]==1 and not trial.overloaded())
			assert(trial.brass==brass and is_finite(trial.star_times().back()))
			pull(src,down)
			assert(trial.star_pair()==1)
			var saved = restore(trial)
			saved.advance_offline(saved.star_times()[0]+.01)
			assert(saved.projects[1]==2 and saved.couplings[1]==1 and not saved.star_pair())
			game.state = s
			game.island.populate(s)
			assert(game.island.districts.lifts[2][0][1]!=null)
			settle()
		else:
			click(over,false)
			assert(trial.indexing_star() and trial.jobs.has(5) and trial.couplings[1]==2)
			assert(is_equal_approx(trial.drum_capacity(2,2),gear.star_drums[2]))
			assert(restore(trial).couplings[1]==2)
	game.state = s
	game.island.populate(s)
	settle()
	s.brass = 10000
	click(src,true,false)
	assert(gear.star_offer(game),str([s.levels,s.projects,s.planned_job(),s.bridge_gears,game.region,game.bridge_connecting(),gear.star_step,gear.slot,game.inspecting]))
	var drum: Vector2 = gear.star_drum(game)
	assert(drum.is_finite())
	drag_stock(drum)
	await capture("star-offer")
	key(KEY_ESCAPE)
	click(drum,false)
	assert(s.brass==10000 and s.clutch_fitted() and not s.order)
	pull(src,drum)
	assert(s.jobs.has(5) and s.indexing_star() and s.brass==8000)
	var wheel = game.island.star_coupling
	var head = game.island.districts.lines[2].head
	assert(wheel.visible and wheel.get_parent()==head)
	assert(is_equal_approx(wheel.position.y+wheel.mesh.get_aabb().position.y,.18))
	var prior = wheel.global_basis
	game._process(.25)
	assert(wheel.global_basis.is_equal_approx(head.global_basis) and not prior.is_equal_approx(wheel.global_basis))
	await capture("star-start")
	var t: Array = s.star_times()
	click(src,true,false)
	var stale: Vector2 = gear.socket(game,3)
	game._process(t[0]+.01)
	click(stale,false)
	assert(s.projects[1]==1 and s.jobs.has(5) and s.indexing_star())
	click(src,true,false)
	await capture("star-dome")
	click(gear.AUTO.get_center(),false)
	assert(s.clutch_fitted() and s.jobs.has(5) and not wheel.visible)
	pull(src,gear.STAR_TRACK.get_center())
	assert(s.indexing_star())
	game._process(s.star_times()[0]+.01)
	assert(s.projects[1]==2 and s.indexing_star() and s.jobs.has(5))
	await capture("star-orrery")
	game._process(s.star_times()[0]+.01)
	settle()
	assert(s.complete(2) and s.clutch_fitted() and not wheel.visible)
	print("PASS: route gear through Starwatch, stop, reattach and return to Windmill")

func star_start(amount: int):
	var s := State.new()
	s.levels = [2,2,1,0]
	s.projects[0] = 3
	s.bridge_gears = [s.WINDMILL_CLUTCH]
	s.brass = amount
	return s

func check_star_shifts():
	for speed in [true,false]:
		for amount in [0,430,2000,10000]:
			for supplier in [0,1,2]:
				var s = star_start(amount)
				s.shift(speed)
				assert(not s.queue_star(1))
				assert(s.index_star(2))
				assert(not s.queue_star(3) and s.queue_star(1))
				if supplier: assert(s.supply_star(supplier))
				var times: Array = s.star_times()
				assert(times.size()==3 and is_finite(times.back()))
				s = restore(s)
				assert(s.star_pair()==1 and (s.star_resume if s.star_resume else (s.ordered_slot if s.order else s.couplings[1]))==2)
				var moved = s.simulation_copy()
				assert(moved.fit_bridge_gear(0,4) and not moved.star_pair())
				var offline = s.simulation_copy()
				offline.advance_offline(times.back()+.01)
				assert(offline.complete(2) and offline.clutch_fitted())
				s.advance(times[0]-.01)
				assert(s.couplings[1]==2 and s.star_pair()==1)
				s.advance(.02)
				assert(not s.star_pair() and s.projects[1]==1)
				assert((s.star_resume if s.star_resume else (s.ordered_slot if s.order else s.couplings[1]))==1)
				s = restore(s)
				s.advance(times.back()-times[0]-.02)
				assert(not s.complete(2))
				s.advance(.02)
				assert(s.complete(2) and s.clutch_fitted())
				assert(absf(s.brass-offline.brass)<.01)
	print("PASS: Starwatch queued shifts, supplier payments, reload and offline completion")

func check_star_orders():
	for cash in [0,2000,10000]:
		for pair in [1,2]:
			for speed in [false,true]:
				var s = star_start(cash)
				s.shift(speed)
				var direct = s.simulation_copy()
				assert(not direct.index_star(0) and not direct.index_star(3))
				var forecast: Array = direct.star_times(false,pair)
				assert(direct.index_star(pair))
				assert((direct.ordered_slot if direct.order else direct.couplings[1])==pair)
				assert(direct.star_times()==forecast)
				assert(s.stage(2,pair))
				var quote: Array = s.star_times()
				assert(forecast.size()==quote.size())
				for k in quote.size():
					assert(forecast[k]==quote[k] or is_equal_approx(forecast[k],quote[k]))
				var hands: Array = s.star_times(true)
				if cash==2000 and pair==1 and not speed:
					assert(absf(hands.back()-195.9)<.1 and absf(quote.back()-222.4)<.1)
				assert(s.brass==cash and s.clutch_fitted() and s.index_star())
				assert(not s.index_star() and not s.bridge_torque() and not s.bridge_yield())
				var total: int = 0
				var elapsed := 0.
				var income := 0.
				var offline = s.simulation_copy()
				for i in quote.size():
					if not is_finite(quote[i]):
						s.advance(1000.)
						assert(s.projects[1]==i and s.indexing_star())
						break
					while s.projects[1]==i and elapsed<quote[i]+.3:
						income += s.advance(.25)
						elapsed += .25
					assert(s.projects[1]==i+1 and absf(elapsed-quote[i])<.251)
					if i<2:
						s = restore(s)
						assert(s.indexing_star() and (s.order==2 or s.jobs.has(5)))
						assert((s.ordered_slot if s.order else s.couplings[1])==pair)
				if s.complete(2):
					for cost in s.PROJECT_COSTS[1]: total += cost
					assert(s.clutch_fitted() and not s.jobs and not s.order)
					assert(absf(cash+income-total-s.brass)<.01)
					offline.advance_offline(elapsed)
					assert(offline.complete(2) and offline.clutch_fitted())
					assert(absf(offline.brass-s.brass)<.01 and absf(offline.shafts[1]-s.shafts[1])<.001)
	var queued = star_start(0)
	assert(queued.index_star() and queued.order==2)
	queued.cancel_order()
	assert(queued.clutch_fitted() and not queued.order)
	assert(queued.index_star() and queued.fit_bridge_gear(0,4))
	queued.advance_offline(1000.)
	assert(queued.projects[1]==1 and not queued.order)
	var busy = star_start(2000)
	busy.prepared[1] = busy.LIFTS[1][0][0]*.6
	assert(busy.index_star() and busy.plan_workshop(2))
	busy.advance_offline(1000.)
	assert(busy.projects[1]==1 and busy.levels[2]==2 and busy.clutch_fitted())
	print("PASS: Starwatch handoffs, costs, ratios, saves, cancel and manual orders")

# Optional 24 fps inspection clip using the actual Overview input path.
# Run --supplier-only --restart-clip with NORTH_SHOTS set to write frames.
func restart_clip(s,start: Vector2,hub: Vector2):
	var angle: float = s.shafts[1]
	var work: float = s.jobs[5].left
	var cash: float = s.brass
	for frame in 144:
		if frame==24: click(start,true,false)
		if frame>=24 and frame<72:
			drag_stock(start.lerp(hub,smoothstep(24.,60.,frame)))
		if frame==72: click(hub,false)
		game._process(1./24)
		if frame<72:
			assert(s.shafts[1]==angle and s.jobs[5].left==work and s.brass==cash)
		else:
			assert(s.speed>0 and s.jobs[5].left<work and s.couplings[1]==1)
			assert(not is_equal_approx(angle,s.shafts[1]))
			angle = s.shafts[1]
			work = s.jobs[5].left
		await capture("restart-%03d"%frame)
	print("PASS: stopped shaft and 72 powered frames after free restart")

func supply_roofs(original):
	var s = original.simulation_copy()
	game.state = s
	game._process(8.)
	game.fly_to(0)
	settle()
	s.brass = 20
	assert(s.index_star() and s.order==2)
	game._process(.01)
	assert(game.offer_driver())
	await capture("supply-city")
	var start: Vector2 = game.screen_point(game.bench_source())
	var press: Vector2 = game.screen_point(game.mount_point(1))
	var sky: Vector2 = game.screen_point(game.mount_point(2))
	var bank: float = s.brass
	var mill: Vector2 = game.screen_point(game.mount_point(0))
	var heavy = star_start(20)
	heavy.shift(true)
	assert(heavy.index_star(2))
	game.state = heavy
	click(start,true,false)
	drag_stock(mill)
	await capture("supply-rescue")
	if output: assert("Gearmill 4" in game.hud.mill_rescue and "Reduction" in game.hud.mill_rescue)
	key(KEY_ESCAPE)
	click(mill,false)
	assert(heavy.order==2 and heavy.brass==20)
	heavy.brass = 10000
	heavy.advance_offline(300.)
	assert(heavy.can_tap_reduction(2))
	game.island.populate(heavy)
	game._process(.1)
	settle()
	await capture("supply-stop")
	var line = game.island.districts.lines[2]
	var hub: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	assert(game.restart_site() and hub==game.restart_hub())
	if "--restart-clip" in OS.get_cmdline_user_args():
		await restart_clip(heavy,start,hub)
		return
	var held: float = heavy.brass
	var left: float = heavy.jobs[5].left
	assert(heavy.queue_star(2))
	click(start,true,false)
	drag_stock(mill)
	assert(game.restart_drag_site)
	await capture("supply-blocked")
	click(mill,false)
	assert(heavy.brass==held and not heavy.jobs.has(0) and heavy.can_tap_reduction(2))
	click(start,true,false)
	drag_stock(hub)
	await capture("supply-low")
	key(KEY_ESCAPE)
	click(hub,false)
	assert(heavy.can_tap_reduction(2) and heavy.brass==held)
	click(start,true,false)
	drag_stock(hub)
	key(KEY_1)
	click(hub,false)
	assert(not game.placing and heavy.couplings[1]==1 and heavy.star_pair()==2)
	assert(heavy.fit(2,2))
	click(start,true,false)
	drag_stock(hub)
	heavy.shift(false)
	click(hub,false)
	assert(heavy.couplings[1]==2 and heavy.brass==held and not game.placing)
	heavy.shift(true)
	pull(start,hub)
	assert(heavy.couplings[1]==1 and heavy.brass==held and heavy.jobs[5].left==left)
	assert(heavy.star_pair()==2 and not heavy.overloaded())
	game._process(.5)
	assert(heavy.speed>0 and heavy.jobs[5].left<left)
	await capture("supply-restarted")
	game.state = s
	game.island.populate(s)
	settle()
	bank = s.brass
	var test = s.simulation_copy()
	game.state = test
	assert(test.queue_star(2) and not test.defer_supplier(0))
	click(start,true,false)
	drag_stock(mill)
	assert(game.mount_at(mill)==0)
	await capture("supply-mill")
	key(KEY_Q)
	assert(game.supplier_step<0)
	click(mill,false)
	assert(test.workshop_order==0 and test.star_resume==1 and test.star_pair()==2)
	assert(test.brass==bank and test.indexing_star())
	var resumed = restore(test)
	assert(resumed.star_resume==1 and resumed.workshop_order==0 and resumed.star_pair()==2)
	resumed.advance_offline(5.)
	assert(resumed.order==2 and resumed.star_pair()==2 and resumed.indexing_star())
	test.cancel_order()
	assert(test.order==2 and test.star_pair()==2 and test.indexing_star())
	game.state = s
	click(start,true,false)
	assert(game.placing)
	drag_stock(sky)
	await capture("supply-sky")
	key(KEY_Q)
	assert(game.supplier_step==0)
	await capture("supply-priority")
	click(sky,false)
	assert(s.supplier_after_star==2 and s.order==2 and s.workshop_order<0 and s.brass==bank)
	assert("Queued" in game.hud.workshop_pin(s,2))
	game.act(0)
	assert(s.supplier_after_star==2 and s.order==2 and s.indexing_star())
	await capture("supply-queued")
	key(KEY_0)
	assert(not s.supplier_after_star and s.order==2 and s.indexing_star())
	var late = s.simulation_copy()
	game.state = late
	click(start,true,false)
	drag_stock(press)
	key(KEY_Q)
	assert(game.supplier_step==0)
	late.brass = late.order_price()
	late.advance(.01)
	click(press,false)
	assert(late.jobs.has(5) and not late.supplier_after_star and late.workshop_order<0 and not late.jobs.has(1))
	assert(game.supplier_step<0)
	game.state = s
	click(start,true,false)
	drag_stock(press)
	await capture("supply-press")
	assert(game.mount_at(press)==1)
	click(press,false)
	assert(s.workshop_order==1 and s.star_resume==1 and s.indexing_star())
	await capture("supply-saving")
	var center: Vector2 = game.screen_point(game.socket_face(1))
	var radius: float = game.guide_radius()*.8
	var p := center+Vector2.LEFT*radius
	click(p,true,false)
	assert(game.seating==1)
	for n in 22:
		p = center+Vector2.LEFT.rotated(.1*(n+1))*Vector2(1,game.view_sine)*radius
		drag_stock(p)
		game._process(.05)
	click(p,false)
	assert(is_equal_approx(s.seated[1],s.seat_limit(1)) and s.star_resume==1)
	await capture("supply-crank")
	game.uncouple()
	assert(s.order==2 and s.indexing_star() and s.workshop_order<0 and not s.star_resume)
	pull(start,sky)
	assert(s.workshop_order==2 and s.star_resume==1)
	var t: float = s.simulation_copy().workshop_elapsed(2).x
	game._process(t+.05)
	assert(s.jobs.has(2) and s.indexing_star() and s.order==2)
	await capture("supply-build")
	game.state = original
	game.island.populate(original)
	settle()
	print("PASS: supply a Bell roof without losing Starwatch")

func check_star_priority():
	for site in [1,2]:
		for amount in [20,1900]:
			for step in 3:
				for pair in [1,2]:
					var s = star_start(amount)
					s.projects[1] = step
					assert(s.stage(2,pair))
					if step==2: s.bridge_gears[0] = s.STAR_INDEX # Carried over from Observatory.
					else: assert(s.index_star())
					var times: Vector3 = s.supply_schedule(site,true)
					assert(times.is_finite() and s.brass==amount and not s.supplier_after_star)
					assert(s.defer_supplier(site) and not s.defer_supplier(3-site))
					var paused = restore(s)
					assert(paused.supplier_after_star==site)
					paused.cancel_order()
					assert(not paused.supplier_after_star and paused.clutch_fitted())
					paused = s.simulation_copy()
					assert(paused.fit_bridge_gear(0,3) and not paused.supplier_after_star)
					var saved = restore(s)
					var level: int = s.levels[site]
					var elapsed := 0.
					var actual := Vector3.INF
					while elapsed<maxf(times.x,times.z)+.2:
						s.advance(.1)
						elapsed += .1
						if s.order==2 and s.projects[1]==step: assert(not s.jobs.has(site))
						if s.levels[site]>level: actual.x = minf(actual.x,elapsed)
						if s.projects[1]>step: actual.y = minf(actual.y,elapsed)
						if s.complete(2): actual.z = minf(actual.z,elapsed)
					for j in 3: assert(absf(actual[j]-times[j])<.101,str([step,site,pair,times,actual]))
					saved.advance_offline(elapsed)
					assert(saved.complete(2) and saved.levels[site]>level and saved.clutch_fitted())
					assert(absf(saved.brass-s.brass)<.01 and not saved.supplier_after_star)
	print("PASS: 24 Starwatch-first schedules, funding, removal and offline replay")

func check_supply_orders():
	var heavy = star_start(0)
	heavy.shift(true)
	assert(heavy.index_star(2) and not heavy.defer_supplier(0))
	assert(not is_finite(heavy.supply_schedule(0).z))
	assert(heavy.supply_star(0))
	heavy.advance(20.)
	assert(heavy.levels[0]==3 and heavy.indexing_star())
	var upgraded: Vector3 = heavy.supply_schedule(0)
	assert(is_finite(upgraded.z) and heavy.supply_star(0))
	heavy.advance_offline(upgraded.z+.1)
	assert(heavy.complete(2) and heavy.levels[0]==4)
	for site in [0,1,2]:
		for amount in [0,300,2000,10000]:
			for ratio in [1,2]:
				var s = star_start(amount)
				if ratio==2: assert(s.stage(2,2))
				assert(s.index_star())
				s.advance(.05)
				var start: float = s.brass
				var price: int = s.cost(site)
				var times: Vector3 = s.supply_schedule(site)
				assert(s.brass==start and s.workshop_order<0 and not s.star_resume)
				assert(s.supply_star(site))
				if start<price:
					assert(s.workshop_order==site and s.star_resume==ratio)
					s = restore(s)
					assert(s.indexing_star() and s.star_resume==ratio)
				assert(times.is_finite())
				var saved = s.simulation_copy()
				var elapsed := 0.
				var level: int = s.levels[site]
				var roof := INF
				var orrery := INF
				while elapsed<maxf(times.x,times.z)+.2:
					s.advance(.1)
					elapsed += .1
					if s.jobs.has(5): assert(s.couplings[1]==ratio)
					if s.levels[site]>level: roof = minf(elapsed,roof)
					if s.complete(2): orrery = minf(elapsed,orrery)
				assert(absf(times.x-roof)<.101 and absf(times.z-orrery)<.101,str([site,amount,ratio,times,roof,orrery]))
				saved.advance_offline(elapsed)
				assert(saved.complete(2) and saved.clutch_fitted() and not saved.star_resume)
				assert(absf(s.brass-saved.brass)<.01)
	var held = star_start(2000)
	held.prepared[1] = held.LIFTS[1][0][0]*.6
	assert(held.index_star() and held.supply_star(2))
	held.advance(9.)
	assert(held.projects[1]==1 and held.workshop_order==2 and held.star_resume==1)
	held = restore(held)
	held.cancel_order()
	assert(held.order==2 and held.indexing_star())
	assert(held.supply_star(2) and held.fit_bridge_gear(0,4))
	held.advance_offline(500.)
	assert(not held.star_resume and held.projects[1]==1 and held.levels[2]==2)
	print("PASS: 24 mill and supplier routes plus interrupted lifts, cancellation and gear removal")

func check_cut_lifts(stamped: bool):
	var gear = preload("res://bridge_gears.gd").new()
	gear.slot = 0
	gear.from_blank = true
	var paths := 0
	for step in 3:
		for paid in [false,true]:
			for fast in [false,true]:
				var s := State.new()
				s.levels = [2,2,0,0]
				s.projects[0] = step
				s.shift(fast)
				s.brass = s.lift_price(4) if paid else 70
				gear.stamp_cost = s.forge_price() if stamped else 0
				if stamped: s.brass += gear.stamp_cost if paid else 100
				gear.sun_step = step
				gear.refresh = 0
				gear.compare_pairs(s)
				assert(not s.strike_at and not s.order and not s.jobs and gear.fit_times.size()==4)
				if not stamped and not paid and not fast:
					var mill := Vector2i(3,2)
					var press := Vector2i(4,2)
					if step==0:
						assert(gear.balances[press]>gear.balances[Vector2i(0,2)] and gear.balances[mill]<gear.balances[Vector2i(0,2)])
					if step==2:
						assert(gear.sun_paths[mill].finish+9.<gear.sun_paths[press].finish)
				for key in gear.fit_times:
					var trial = s.simulation_copy()
					if stamped:
						assert(trial.order_brass_gear())
						if key.x==4: assert(trial.route_scrap(4))
					else: assert(trial.route_scrap(key.x))
					if paid: assert(trial.invest(1,step,key.y))
					else: assert(trial.stage(1,key.y))
					var fit: float = gear.fit_times[key]
					var path = gear.sun_paths[key]
					var t := 0.
					var strike := INF
					var finish := INF
					var funded := INF
					while t<220 and (t<119.95 or not is_finite(funded) or not is_finite(strike)):
						trial.advance(.1)
						t += .1
						if absf(t-120.)<.01 and trial.projects[0]>step:
							assert(absf(gear.balances[key]-trial.brass)<.01)
						if not is_finite(strike) and trial.bridge_gears:
							assert(trial.bridge_gears==[key.x])
							strike = t
						if trial.projects[0]>step:
							finish = minf(finish,t)
							if trial.brass>=trial.lift_price(trial.followup_job(1)): funded = minf(funded,t)
						if not trial.speed and trial.overloaded(): break
					for check in [[strike,fit],[finish,path.finish],[funded,path.ready]]:
						assert(check[0]==check[1] or absf(check[0]-check[1])<.101,str([key,step,paid,fast,check,strike,finish,funded]))
					paths += 1
	print("PASS: ",paths," concurrent cutting and Sunwheel quotes", " (prepaid)" if stamped else "")

func stamp_key(down: bool):
	var event := InputEventKey.new()
	event.keycode = KEY_SHIFT
	event.pressed = down
	game._input(event)

func release_stamp(p: Vector2):
	var event := InputEventMouseButton.new()
	event.position = p
	event.button_index = MOUSE_BUTTON_LEFT
	event.shift_pressed = true
	game._input(event)
	stamp_key(false)

func cut_lift():
	var original = game.state
	var s := State.new()
	s.levels = [2,2,0,0]
	s.muted = true
	s.brass = 70
	game.state = s
	game.island.populate(s)
	game.fly_to(1)
	settle()
	var focus: Vector3 = game.focus
	var gear = game.hud.production.gears
	var src: Vector2 = gear.CREST.get_center()
	var wheels = game.island.districts.lines[1].wheels
	var p: Vector2 = game.screen_point(wheels[1][0].global_position)
	for mode in ["escape","free","stale","missing","roof","queued","now"]:
		var trial := State.new()
		trial.levels = [2,2,0,0]
		trial.muted = true
		trial.brass = 175 if mode=="queued" else 265
		game.state = trial
		game.island.populate(trial)
		click(src,true,false)
		drag_stock(gear.socket(game,4 if mode=="roof" else 3))
		if mode!="roof": drag_stock(p)
		stamp_key(true)
		assert(gear.stamp_cost==90 and not trial.strike_at and not trial.order)
		gear.compare_pairs(trial)
		assert(gear.sun_paid==(mode!="queued"))
		if mode in ["now","queued"]:
			var route := Vector2i(3,2)
			var finish: float = gear.sun_paths[route].finish
			assert((finish>gear.scrap_finish[route])==(mode=="queued"))
			assert((gear.fit_times[route]<finish)==(mode=="queued"))
			var cue: String = gear.cutting_hint(game.hud,2)
			assert(("slower than scrap" in cue)==(mode=="queued"))
			assert(("after lift" in cue)==(mode=="now"))
			await capture("stamp-"+mode)
		match mode:
			"escape": key(KEY_ESCAPE)
			"free": stamp_key(false)
			"stale": trial.brass = 89
		if mode in ["free","missing"]: click(p,false)
		else: release_stamp(gear.socket(game,4) if mode=="roof" else p)
		assert(gear.slot<0)
		match mode:
			"escape","stale","missing": assert(not trial.strike_at and not trial.order and not trial.jobs)
			"roof": assert(trial.brass==175 and trial.forge_site==4 and not trial.order and not trial.jobs)
			"free": assert(trial.brass==90 and trial.milling_scrap and trial.jobs.has(4))
			"queued": assert(trial.brass==85 and trial.order==1 and trial.forge_stock==2)
			"now": assert(not trial.brass and trial.jobs.has(4) and trial.forge_stock==2)
	game.state = s
	game.island.populate(s)
	s.brass = 70
	click(src,true,false)
	assert(gear.pairing(game) and gear.routing())
	drag_stock(gear.socket(game,4))
	await capture("cut-alone")
	drag_stock(p)
	await capture("cut-lift")
	assert(gear.pair_drop(game,p)==2)
	key(KEY_ESCAPE)
	click(p,false)
	assert(not s.strike_at and not s.jobs and not s.order)
	pull(src,p)
	assert(not s.strike_at and not s.order)
	click(src,true,false)
	drag_stock(gear.socket(game,3))
	drag_stock(p)
	await capture("cut-mill")
	click(p,false)
	assert(s.order==1 and s.ordered_slot==2 and s.forge_site==3 and s.brass==70)
	game._process(s.strike_seconds()+.001)
	assert(s.sectors()==1 and s.milling_scrap)
	await capture("cut-progress")
	var saved = restore(s)
	saved.advance_offline(saved.forge_seconds()+.01)
	assert(saved.bridge_gears==[3])
	s = State.new()
	game.state = s
	s.levels = [2,2,0,0]
	s.muted = true
	s.brass = s.lift_price(4)
	game.island.populate(s)
	assert(s.load_sector(true))
	var at := s.strike_at
	click(src,true,false)
	drag_stock(gear.socket(game,4))
	drag_stock(p)
	await capture("cut-paid")
	click(p,false)
	assert(s.jobs.has(4) and s.couplings[0]==2 and not s.brass and s.forge_site==4 and s.strike_at==at)
	assert(game.focus==focus)
	s = State.new()
	game.state = s
	s.levels = [2,2,0,0]
	s.projects[0] = 2
	s.muted = true
	s.brass = 70
	game.island.populate(s)
	click(src,true,false)
	drag_stock(gear.socket(game,3))
	drag_stock(p)
	await capture("cut-windmill")
	gear.compare_pairs(s)
	assert(not gear.sun_paid)
	s.brass = s.lift_price(4)
	gear.compare_pairs(s)
	assert(gear.sun_paid)
	assert(s.invest(1,2,1))
	click(p,false)
	assert(not s.forge_site and not s.strike_at and s.couplings[0]==1)
	game.state = original
	game.island.populate(original)
	game.fly_to(0)
	settle()
	print("PASS: order while cutting in Sunwheel")

func sun_start(step: int,seat: int,bank: float):
	var s := State.new()
	s.levels = [2,2,0,0]
	s.muted = true
	s.projects[0] = step
	s.bridge_gears = [seat]
	s.brass = s.lift_price(4)+bank
	assert(s.invest(1,step,1))
	return s

func check_sun_queue():
	var runs := 0
	for step in 2:
		for seat in [0,3,4]:
			for bank in [0.,650.]:
				for pair in [1,2]:
					var s = sun_start(step,seat,bank)
					var eta: Vector2 = s.sun_times(pair)
					assert(not s.sun_pair() and s.brass==bank and s.queue_sun(pair))
					assert(not s.bridge_torque() and not s.bridge_yield())
					var saved = restore(s)
					assert(saved.sun_pair()==pair)
					assert(s.fit_bridge_gear(0,seat if seat else 3) and not s.sun_pair())
					var live = saved.simulation_copy()
					var elapsed := 0.
					while elapsed<260. and live.projects[0]<step+2:
						live.advance(.05)
						elapsed += .05
						if not live.speed and live.overloaded(): break
					assert(not live.sun_pair() and live.bridge_gears==[seat])
					assert(live.projects[0]>=step+1 and live.couplings[0]==pair)
					if is_finite(eta.y): assert(absf(eta.y-elapsed)<.06,str([step,seat,bank,pair,eta,elapsed]))
					else: assert(live.overloaded())
					saved.advance_offline(elapsed)
					assert(saved.projects==live.projects and absf(saved.brass-live.brass)<.01)
					assert(not saved.sun_pair() and not saved.order and saved.bridge_gears==[seat])
					if seat==4 and not bank: print("Sunwheel step ",step," pair ",pair," finishes ",eta)
					runs += 1
	var diverted = sun_start(0,4,0.)
	assert(diverted.queue_sun(2) and diverted.plan_workshop(0))
	assert(not diverted.sun_pair() and diverted.workshop_order==0 and diverted.bridge_yield()>0)
	var mill = sun_start(1,3,650.)
	assert(mill.queue_sun(1) and mill.queue_sun(2))
	for site in [3,4]:
		for pair in [1,2]:
			var quote: Vector2 = mill.sun_times(pair,site)
			var manual = mill.simulation_copy()
			assert(manual.fit_bridge_gear(0,site))
			manual.advance_offline(quote.x+.001)
			assert(manual.projects[0]==2 and not manual.order and manual.invest(1,2,pair))
			manual.advance_offline(quote.y-quote.x-.05)
			assert(manual.projects[0]==2)
			manual.advance_offline(.1)
			assert(manual.projects[0]==3)
	assert(mill.sun_pair()==2)
	mill.shift(true)
	var fast: Vector2 = mill.sun_times(2)
	mill.advance_offline(300.)
	assert(not is_finite(fast.y) and mill.overloaded() and mill.jobs.has(4))
	assert(mill.fit(1,1))
	mill.advance_offline(300.)
	assert(mill.complete(1))
	print("Windmill Speed + Overdrive ",fast)
	print("PASS: ",runs," Sunwheel gear queues, saved and live")

func queue_lift():
	var original = game.state
	var s = sun_start(0,4,0.)
	game.state = s
	game.island.populate(s)
	game.fly_to(1)
	settle()
	var gear = game.hud.production.gears
	var src: Vector2 = gear.CREST.get_center()
	var line = game.island.districts.lines[1]
	var p: Vector2 = game.screen_point(line.wheels[1][0].global_position)
	await capture("queue-offer")
	click(src,true,false)
	assert(gear.queueing(game))
	drag_stock(p)
	await capture("queue-pair")
	assert(gear.pair_drop(game,p)==2)
	key(KEY_ESCAPE)
	click(p,false)
	assert(not s.sun_pair())
	pull(src,p)
	assert(s.sun_pair()==2 and not s.bridge_yield() and s.couplings[0]==1)
	game._process(.2)
	await capture("queue-live")
	var part = game.island.star_coupling
	assert(part.visible and part.get_parent()==line.head and not game.island.roof_coupling.visible)
	var hub: Vector2 = gear.pickup_center(game)
	assert(gear.pickup(game,hub))
	click(hub,true,false)
	assert(gear.queueing(game))
	var roof: Vector2 = gear.socket(game,4)
	drag_stock(roof)
	click(roof,false)
	assert(not s.sun_pair() and s.bridge_yield()>0 and not part.visible)
	pull(src,p)
	assert(s.sun_pair()==2)
	click(src,true,false)
	var t: float = s.sun_times(2).x
	game._process(t+.001)
	click(p,false)
	assert(s.projects[0]==1 and not s.sun_pair() and s.bridge_yield()>0)
	assert((s.order==1 and s.ordered_slot==2) or (s.jobs.has(4) and s.couplings[0]==2))
	await capture("queue-release")
	s = sun_start(1,3,0.)
	game.state = s
	game.island.populate(s)
	game._process(.02)
	click(src,true,false)
	drag_stock(p)
	await capture("queue-windmill")
	key(KEY_ESCAPE)
	click(p,false)
	s.shift(true)
	click(src,true,false)
	drag_stock(p)
	await capture("queue-stall")
	click(p,false)
	assert(s.sun_pair()==2)
	game.state = original
	game.island.populate(original)
	game.reset_view()
	settle()
	print("PASS: Sunwheel queue pickup, cancellation and release")

func auto_forge():
	var original = game.state
	var s := State.new()
	game.state = s
	s.muted = true
	s.levels = [2,2,0,0]
	s.projects[0] = 2
	s.brass = 800
	assert(not s.route_scrap(s.WINDMILL_CLUTCH))
	assert(s.invest(1,2,1))
	s.advance_offline(120)
	assert(s.can_forge_auto())
	var paid = s.simulation_copy()
	assert(paid.order_brass_gear())
	var stroke: float = paid.strike_at
	var cash: float = paid.brass
	assert(paid.route_scrap(s.WINDMILL_CLUTCH))
	assert(paid.strike_at==stroke and paid.brass==cash and paid.forge_stock==2)
	assert(paid.route_scrap(0) and paid.brass==cash+2*s.SECTOR_PRICE)
	game.island.populate(s)
	game.reset_view()
	settle()
	var gear = game.hud.production.gears
	var src: Vector2 = gear.CREST.get_center()
	var dst: Vector2 = gear.FORGE_AUTO.get_center()
	var panel = game.hud.production.torque
	var tab: Vector2 = panel.TAB.get_center()
	for i in [4,panel.STOCK]:
		var trial = s.simulation_copy()
		trial.matching_angle = trial.SECTOR_ANGLE
		assert(trial.buy(2))
		game.state = trial
		game.island.populate(trial,2)
		settle()
		click(tab,true,false)
		click(tab,false)
		assert(panel.opened and panel.action(game,i))
		var choice: Vector2 = panel.forge_card(i).get_center()
		var fit: float = panel.forecasts[i].x
		var finish: float = panel.forecasts[i].y
		assert(finish>0 and (fit<finish)==(i==panel.STOCK))
		if i==4: await capture("auto-torque")
		cash = trial.brass
		click(choice,true,false)
		click(choice,false)
		assert(not panel.opened and trial.forge_site==s.WINDMILL_CLUTCH)
		assert(trial.brass==cash-(60 if i==panel.STOCK else 0))
		assert(is_equal_approx(fit,trial.forge_seconds()))
		var replay = trial.simulation_copy()
		replay.advance_offline(finish-.01)
		assert(replay.jobs.has(2))
		replay.advance_offline(.02)
		assert(not replay.jobs.has(2))
		trial.advance_offline(fit+.01)
		assert(trial.clutch_fitted() and trial.clutch_output()==(3 if fit<finish else 4))
	game.state = s
	game.island.populate(s)
	settle()
	await capture("auto-ready")
	click(src,true,false)
	drag_stock(dst)
	assert(gear.target(game,dst)==s.WINDMILL_CLUTCH)
	await capture("auto-offer")
	key(KEY_ESCAPE)
	click(dst,false)
	assert(not s.strike_at)
	pull(src,dst)
	assert(s.forge_site==s.WINDMILL_CLUTCH and s.milling_scrap)
	assert(s.route_scrap(3))
	game.fly_to(1)
	settle()
	key(KEY_F)
	settle()
	assert(game.roof_focused)
	click(src,true,false)
	var hub: Vector2 = gear.windmill(game)
	assert(hub.is_finite())
	drag_stock(hub)
	await capture("auto-hub")
	stroke = s.strike_at
	click(hub,false)
	assert(s.forge_site==s.WINDMILL_CLUTCH and s.strike_at==stroke)
	assert(game.hud.production.torque.action(game,4).is_empty())
	var loaded = restore(s)
	assert(loaded.forge_site==s.WINDMILL_CLUTCH and loaded.strike_at==stroke)
	var eta := s.forge_seconds()
	assert(is_finite(eta))
	loaded.advance_offline(eta-.01)
	assert(loaded.sectors()==2 and not loaded.clutch_fitted())
	loaded.advance_offline(.02)
	assert(loaded.clutch_fitted())
	s.advance_offline(eta-.01)
	game._process(.02)
	assert(s.clutch_fitted() and s.clutch_output()==4 and "Auto" in game.hud.message)
	var base := s.base_shaft_capacity()
	click(tab,true,false)
	click(tab,false)
	await capture("auto-idle")
	key(KEY_ESCAPE)
	assert(s.buy(2))
	assert(is_equal_approx(s.base_shaft_capacity(),base+s.GEAR_TORQUE/s.ratio(s.drive)))
	game.island.populate(s,2)
	settle()
	assert(s.clutch_output()==3 and game.island.districts.clutch_seat==3)
	assert(game.island.windmill_coupling.visible)
	click(tab,true,false)
	click(tab,false)
	await capture("auto-lift")
	key(KEY_ESCAPE)
	game.state = original
	game.island.populate(original)
	game.reset_view()
	settle()
	print("PASS: Windmill Auto forge")
