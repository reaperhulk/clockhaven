extends "res://tests/parallel.gd"
## Reuse a freshly cut gear across the two bridges without moving the camera.
const TRAY_POINT := Vector2(52,60)

func earned():
	var s = matching_lifts()
	s.advance(2.)
	assert(s.fit_shared(3,1,4))
	s.advance(38.)
	assert(s.bridge_gears==[s.WINDMILL_CLUTCH,0] and not s.jobs)
	return s

func quotes(gears):
	var n := 0
	var s = earned()
	gears.slot = 1
	for fine in [false,true]:
		s.precision_mask = 2 if fine else 0
		for fast in [false,true]:
			s.shift(fast)
			for bank in [0.,50000.]:
				s.brass = bank
				for site in [3,4]:
					for id in [3,4]:
						for pair in [1,2]:
							var path: Dictionary = gears.next_path(s,id,pair,site)
							assert(s.bridge_gears[1]==0 and not s.jobs and not s.order and s.brass==bank)
							var copy = s.simulation_copy()
							assert(copy.fit_bridge_gear(1,site))
							if bank: assert(copy.invest(id,copy.projects[id-1],pair))
							else: assert(copy.stage(id,pair))
							copy = priority_save(copy)
							assert(is_finite(path.finish))
							copy.advance_offline(path.finish+.000001)
							assert(copy.projects[id-1]==s.projects[id-1]+1 and not copy.order and copy.jobs.is_empty())
							assert(absf(path.brass-copy.brass)<.01 and path.price==s.project_price(id))
							n += 1
	gears.slot = -1
	print("PASS: ",n," bridge gear forecasts through payment and reload")

func run():
	var folder := OS.get_environment("BRANCH_SHOTS")
	if folder: DirAccess.make_dir_recursive_absolute(folder)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var gears = game.hud.production.gears
	quotes(gears)
	check_meridian(gears)
	var s = earned()
	game.state = s
	game.island.populate(s)
	game.act("home")
	settle()
	await capture("free",TRAY_POINT)
	var pose: Transform3D = game.camera.transform
	var tide: Vector2 = gears.reward_hub(game,3)
	var cloud: Vector2 = gears.reward_hub(game,4)
	var wheel: Vector2 = game.screen_point(game.island.districts.lines[4].wheels[1][0].global_position)
	var bank: float = s.brass
	button(TRAY_POINT,true)
	move(wheel)
	button(wheel,false)
	assert(not s.jobs and not s.order and s.bridge_gears[1]==0)
	button(TRAY_POINT,true)
	move(tide)
	assert(gears.via_site==3)
	move(cloud)
	move(wheel)
	await capture("build",wheel)
	assert(gears.via_site==3 and gears.next_pair(game,wheel)==Vector2i(4,2))
	var cancel := InputEventKey.new()
	cancel.keycode = KEY_ESCAPE
	cancel.pressed = true
	game._input(cancel)
	button(wheel,false)
	assert(s.bridge_gears[1]==0 and not s.jobs and not s.order and s.brass==bank)
	button(TRAY_POINT,true)
	move(cloud)
	button(cloud,false)
	assert(s.bridge_gears[1]==4 and s.brass==bank and not s.jobs and not s.order)
	await capture("transfer",TRAY_POINT)
	assert(gears.tray_site(game,TRAY_POINT)==4)
	button(TRAY_POINT,true)
	move(tide)
	move(wheel)
	await capture("refit",wheel)
	button(wheel,false)
	assert(s.bridge_gears[1]==3 and s.jobs.has(7) and s.couplings[3]==2)
	assert(s.brass==bank-s.PROJECT_COSTS[3][1] and game.camera.transform==pose)
	await capture("working")
	s = earned()
	s.brass = 0.
	game.state = s
	game.island.populate(s)
	await capture("empty")
	button(TRAY_POINT,true)
	move(cloud)
	move(wheel)
	await capture("queue",wheel)
	button(wheel,false)
	assert(s.order==4 and s.ordered_slot==2 and s.bridge_gears[1]==4 and not s.brass)
	await capture("saving")
	button(TRAY_POINT,true)
	move(tide)
	await capture("unpaid",tide)
	button(tide,false)
	assert(s.order==4 and s.ordered_slot==2 and s.bridge_gears[1]==3 and not s.brass)
	s.cut_gears(TAU*s.GEAR_TURNS[2])
	assert(s.fit_bridge_gear(2,4))
	s.precision_mask = 4
	await capture("rack")
	if DisplayServer.get_name()!="headless":
		var live: Dictionary = game.hud.cut_cam.live_paths[s.ordered_slot-1+2*int(s.drive)]
		assert(is_equal_approx(live.finish,s.district_alternative(s.ordered_slot).finish))
	assert(gears.tray_site(game,TRAY_POINT)==3)
	var right := Vector2(185,60)
	button(right,true)
	assert(gears.slot==2 and gears.source_site==4)
	move(tide)
	button(tide,false)
	assert(s.bridge_gears.slice(1)==[3,3] and s.order==4 and s.precision_gear(2))
	await build_meridian(gears)
	print("PASS: bridge gear transfers, cross-town lift, cancellation and unpaid order")
	quit()

func meridian(step: int):
	var s = earned()
	s.projects = [3,3,4,4,step]
	s.couplings = [1,1,1,1,0]
	return s

func check_meridian(gears):
	gears.slot = 1
	var count := 0
	for step in 4:
		var s = meridian(step)
		for fast in [false,true]:
			s.shift(fast)
			for bank in [0.,200000.]:
				s.brass = bank
				for site in [3,4]:
					for pair in [1,2]:
						var path: Dictionary = gears.next_path(s,5,pair,site)
						var copy = s.simulation_copy()
						assert(copy.fit_bridge_gear(1,site))
						assert(is_equal_approx(path.capacity,copy.drum_capacity(5,pair)))
						if bank: assert(copy.invest(5,step,pair))
						else: assert(copy.stage(5,pair))
						copy = priority_save(copy)
						assert(copy.live_district()==5 and path.price==s.project_price(5))
						assert(is_equal_approx(path.finish,copy.district_alternative(pair).finish))
						if is_finite(path.finish):
							copy.advance_offline(path.finish+.000001)
							assert(copy.projects[4]==step+1 and absf(copy.brass-path.brass)<.01)
						assert(s.bridge_gears[1]==0 and not s.jobs and not s.order and s.brass==bank)
						count += 1
	gears.slot = -1
	print("PASS: ",count," Meridian forecasts through Eternal Sun")

func build_meridian(gears):
	var s = meridian(0)
	game.state = s
	game.island.populate(s)
	await capture("handoff")
	var wheel: Vector2 = game.screen_point(game.island.districts.lines[5].wheels[1][0].global_position)
	button(TRAY_POINT,true)
	move(gears.reward_hub(game,3))
	move(wheel)
	await capture("meridian",wheel)
	assert(gears.next_pair(game,wheel)==Vector2i(5,2))
	button(wheel,false)
	assert(s.bridge_gears[1]==3 and s.jobs.has(8) and s.couplings[4]==2)
	await capture("viaduct")
	var cell: Vector2 = game.hud.cut_cam.live_cell(1).get_center()
	var bank: float = s.brass
	button(cell,true)
	button(cell,false)
	assert(s.couplings[4]==1 and not s.drive and bank==s.brass)
	await capture("reduction")
	s = meridian(3)
	s.brass = 200000.
	s.shift(true)
	game.state = s
	game.island.populate(s)
	await capture("sun")
	var cloud: Vector2 = gears.reward_hub(game,4)
	button(TRAY_POINT,true)
	move(cloud)
	move(wheel)
	await capture("heavy",wheel)
	button(wheel,false)
	assert(not s.jobs and not s.order and not s.bridge_gears[1] and s.brass==200000.)
	button(TRAY_POINT,true)
	move(cloud)
	var low: Vector2 = game.screen_point(game.island.districts.lines[5].wheels[0][0].global_position)
	move(low)
	button(low,false)
	assert(s.jobs.has(8) and s.couplings[4]==1 and s.bridge_gears[1]==4)
	assert(is_equal_approx(s.drum_load(5),9.12))
	await capture("core")
