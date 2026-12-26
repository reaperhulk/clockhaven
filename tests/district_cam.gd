extends "res://tests/cut_cam.gd"

func rig(site: int,step: int,chain: bool):
	var s := State.new()
	setup(s)
	s.brass = 100000.
	if site==5:
		s.projects[2] = 4
		s.projects[3] = 4
	s.projects[site-1] = step
	s.shift(true)
	if chain: assert(s.start_district(site,2))
	else: assert(s.invest(site,step,2))
	s.advance(1.)
	assert(s.can_set_cam(site))
	return s

func run():
	var folder := OS.get_environment("BRANCH_SHOTS")
	if folder: DirAccess.make_dir_recursive_absolute(folder)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game.automatic = false
	for example in [[3,2,false],[3,2,true],[4,3,false],[5,1,false],[5,3,false]]:
		var site: int = example[0]
		var s = rig(site,example[1],example[2])
		game.state = s
		game.hud.timer = 0.
		game.island.populate(s)
		game.act("home")
		settle()
		var menu = game.hud.cut_cam
		var label: String = "cam-%d-%d-%d"%[site,example[1],int(example[2])]
		await capture(label)
		var cam := Vector2(menu.live_panel(s).position.x+160.,331.)
		var hit = game.hud.target(cam)
		var slot := 2 if site==3 or (site==5 and example[1]==3) else 1
		assert(is_same(hit,menu.live_key(s,slot+4)))
		var initial: float = menu.live_paths[3].finish
		var route: Dictionary = menu.live_paths[slot-1]
		for path in menu.live_paths:
			assert(route.timed<=path.timed and route.timed+.5<path.finish)
		var pose: Transform3D = game.camera.transform
		var cash: float = s.brass
		var at: float = s.progress(site+3)
		button(cam,true)
		button(Vector2(642,500),false)
		assert(s.drive and not s.cam_slot(site))
		torque_click(cam)
		assert(not s.drive and s.output_slot(site)==slot and s.cam_slot(site)==3-slot)
		assert(game.camera.transform==pose and not game.region and s.brass==cash and s.progress(site+3)==at)
		await capture(label+"-armed",Vector2(642,500))
		var copy = restore(s)
		var fork = copy.lift_path(copy.simulation_copy(),site+3)
		copy.advance_offline(fork.seconds+.00001)
		assert(copy.output_slot(site)==3-slot and not copy.cam_slot(site))
		assert(is_equal_approx(copy.drum_capacity(site,3-slot),route.change_torque))
		copy.advance_offline(route.timed-fork.seconds-.001)
		assert(copy.jobs.has(site+3))
		copy.advance(.002)
		assert(not copy.jobs and not copy.order and copy.projects[site-1]==(4 if example[2] else example[1]+1))
		print(label," | initial ",initial," | fixed ",route.finish," | timed ",route.timed," | chime ",route.change_torque)
		torque_click(cam)
		assert(not s.cam_slot(site) and s.output_slot(site)==slot)
		# A press spanning the handoff cannot arm a new fork on release.
		await capture(label+"-cancelled",cam)
		button(cam,true)
		s.advance_offline(fork.seconds+.01)
		button(cam,false)
		assert(s.phase_index(site+3)==1 and not s.cam_slot(site) and s.output_slot(site)==slot)
		check_paths(site,example[1],example[2])
	print("PASS: district cams")
	quit()

# Check slow, stalled and assisted paths independently of the best offer.
func check_paths(site: int,step: int,chain: bool):
	for wind in [false,true]:
		var s = rig(site,step,chain)
		if wind:
			s.levels[0] = 4
			assert(s.spring_pull(true))
		if chain: s.brass = 0.
		for fast in [false,true]:
			for slot in [1,2]:
				var path: Dictionary = s.district_alternative(slot,fast)
				var trial = s.simulation_copy()
				trial.shift(fast)
				assert(trial.fit(site,slot) and trial.toggle_cam(site))
				trial = restore(trial)
				if is_finite(path.timed):
					trial.advance_offline(path.timed-.001)
					assert(trial.jobs.has(site+3))
					trial.advance(.002)
					assert(not trial.jobs and not trial.order and trial.projects[site-1]==(4 if chain else step+1))
				else:
					trial.advance_offline(3600.)
					assert(trial.overloaded())
