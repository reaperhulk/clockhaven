extends "res://tests/cut_cam.gd"

func run():
	var folder := OS.get_environment("BRANCH_SHOTS")
	if folder: DirAccess.make_dir_recursive_absolute(folder)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game.automatic = false
	var s := State.new()
	s.levels = [2,2,0,0]
	s.projects[0] = 2
	s.brass = 800.
	s.muted = true
	s.shift(true)
	assert(s.invest(1,2,2))
	game.state = s
	game.island.populate(s)
	game.act("home")
	settle()
	var menu = game.hud.cut_cam
	assert(menu.live(game) and s.overloaded())
	await capture("tower")
	var cell: Vector2 = menu.live_cell(1,menu.live_panel(s).position.x).get_center()
	await capture("hover",cell)
	var cam := Vector2(menu.live_panel(s).position.x+160.,331.)
	assert(is_same(game.hud.target(cam),menu.live_key(s,5)))
	assert(menu.drum_preview(s,1,1,menu.live_paths[0].finish)=="Tap to restart   •   3.3 → 15.0 N·m")
	var origin: Vector3 = game.focus
	var fresh = s.simulation_copy()
	var line = game.island.districts.lines[1]
	var gear: Vector2 = game.screen_point(line.wheels[0][0].global_position)
	var center: Vector2 = game.hud.selector_center()
	assert(game.hud.recovery_origin(1)==gear)
	button(gear,true)
	move(center)
	await capture("recover",center)
	assert(game.swap_at_selector(center))
	button(Vector2(77,270),false)
	assert(s.drive and s.overloaded())
	var hub: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	button(gear,true)
	move(hub)
	button(hub,false)
	assert(s.drive and s.couplings[0]==1 and not s.overloaded())
	assert(s.fit(1,2) and s.overloaded())
	button(gear,true)
	move(center)
	button(center,false)
	assert(not s.drive and s.couplings[0]==1 and not s.overloaded())
	assert(game.focus==origin and not game.region and s.brass==fresh.brass)
	s = fresh.simulation_copy()
	game.state = s
	game.island.populate(s)
	await capture("restored")
	torque_click(cell)
	assert(not s.drive and s.couplings[0]==1 and not s.overloaded())
	await capture("restart")
	await timed_shift(fresh,1,1,origin)
	var dome := State.new()
	dome.levels = [2,2,1,0]
	dome.projects = [3,1,0,0,0]
	dome.brass = 5000.
	dome.muted = true
	dome.shift(true)
	assert(dome.invest(2,1,2))
	dome.advance(1.)
	assert(not dome.overloaded())
	await timed_shift(dome,2,2,origin)
	print("PASS: torque overview")
	quit()

func timed_shift(s,site: int,slot: int,origin: Vector3):
	game.state = s
	game.hud.timer = 0.
	game.island.populate(s)
	var menu = game.hud.cut_cam
	var cam := Vector2(menu.live_panel(s).position.x+160.,331.)
	var name_tag := "mill" if site==1 else "dome"
	await capture(name_tag+"-offer",cam)
	assert(is_same(game.hud.target(cam),menu.live_key(s,slot+4)))
	var route: Dictionary = menu.live_paths[slot-1]
	assert(is_finite(route.timed) and route.timed<route.finish)
	assert(is_inf(menu.live_paths[3].finish))
	button(cam,true)
	button(Vector2(630,510),false)
	assert(s.drive and not s.cam_slot(site))
	torque_click(cam)
	assert(not s.drive and s.output_slot(site)==slot and s.cam_slot(site)==3-slot)
	assert(not s.overloaded() and game.region==0 and game.focus==origin)
	await capture(name_tag+"-armed",Vector2(630,510))
	var trial = restore(s)
	var path = trial.lift_path(trial.simulation_copy(),site+3)
	trial.advance_offline(path.seconds+.00001)
	var nm: float = trial.drum_capacity(site,3-slot)
	assert(trial.output_slot(site)==3-slot and is_equal_approx(nm,route.change_torque))
	trial.advance_offline(route.timed-path.seconds-.001)
	assert(trial.jobs.has(site+3))
	trial.advance(.002)
	assert(not trial.jobs.has(site+3))
	print(name_tag," | chime ",nm," N·m | finish ",route.timed)
