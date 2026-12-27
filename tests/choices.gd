extends "res://tests/rim.gd"
## Exercise the clutch from the spare pair as well as from the hub.
var gallery := OS.get_environment("CAPTURE_DIR")

func photo(name: String):
	if not gallery: return
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(gallery.path_join(name+".png"))==OK)

# Compare both forks at the faster fork's handoff, stepping the live
# motor through reserve expiry and another lift on the same shaft.
func compare():
	var checked := 0
	var worst := 0.0
	for site in range(1,6):
		for project in game.state.LIFTS[site-1].size():
			for fast in [false,true]:
				var s = preload("res://kingdom.gd").new()
				s.levels = [3,2,3,1]
				s.projects = [3,3,4,4,0]
				s.projects[site-1] = project
				s.brass = 150000
				s.shift(fast)
				if site==3:
					s.projects[3] = 0
					assert(s.invest(4,0,1))
				s.reserve = 1.8
				assert(s.invest(site,project,1))
				var estimates = s.compare_pairs(site)
				assert(s.reserve==1.8 and s.couplings[site-1]==1)
				var window := minf(estimates.times.x,estimates.times.y)
				assert(is_finite(window))
				for i in 2:
					var fork = s.simulation_copy()
					assert(fork.fit(site,i+1))
					var gross := 0.0
					var remaining := window
					while remaining>0:
						var dt := minf(remaining,1.0/60)
						gross += fork.advance(dt)
						remaining -= dt
					worst = maxf(worst,absf(gross-estimates.common[i]))
					checked += 1
	print("Equal-time mint comparisons ",checked," | worst brass deviation ",worst)
	assert(checked==72 and worst<0.02)

# A spring click can change the outcome without changing the instantaneous
# torque. Check that the on-screen forecast updates on the very next frame.
func check_restart(site: int):
	var original = game.state
	var grip: Vector2 = game.screen_point(game.island.districts.lines[site].ports[0])
	assert(original.can_tap_reduction(site))
	assert(game.hud.stall_warning(original,site)[1].contains("Tap Reduction"))
	var points := [grip]
	if gallery: points.append(game.hud.hits.restart.get_center())
	for point in points:
		var trial = original.simulation_copy()
		game.state = trial
		if trial.can_set_cam(site): assert(trial.toggle_cam(site))
		button(point,true)
		assert(game.restart_pick==site)
		button(point,false)
		assert(not game.restart_pick and trial.couplings[site-1]==1 and not trial.cam_slot(site))
		assert(trial.shafts==original.shafts and trial.turns==original.turns and trial.brass==original.brass)
		game._process(0.1)
		assert(trial.speed>0 and trial.shafts[site-1]>original.shafts[site-1])
		assert(not trial.can_tap_reduction(site))
	await photo("restart-%d" % site)
	if original.can_set_cam(site):
		var trial = original.simulation_copy()
		game.state = trial
		game._process(0)
		button(grip,true)
		assert(game.restart_pick==site)
		trial.shift(false)
		assert(not trial.overloaded())
		button(grip,false)
		assert(not trial.cam_slot(site) and trial.couplings[site-1]==2)
	game.state = original
	game._process(0)

func check_boost(by_hand: bool):
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,0,0]
	s.projects[0] = 2
	s.brass = 1000
	s.shift(true)
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(1)
	settle()
	s.reserve = 0.55
	assert(s.invest(1,2,2))
	game.island.populate(s)
	game._process(0.1)
	var hud = game.hud
	hud.lift_times(s,1)
	assert(hud.winds[1]==1 and hud.lift_paths[0][1].stop_percent==11)
	assert(hud.lift_paths[0][1].stop_capacity<s.holding(s.jobs[4].drag))
	assert(hud.lift_paths[1][1].finish<60)
	if by_hand:
		game._process(120)
		assert(s.speed==0 and s.overloaded())
		await photo("spring-stopped")
		await check_restart(1)
		var line = game.island.districts.lines[1]
		var center: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
		var radius: Vector2 = Vector2(1,game.view_sine)*490/game.zoom
		button(center+radius*Vector2.from_angle(-1.15),true)
		assert(game.winding_hub==1)
		move(center+radius*Vector2.from_angle(-1.15+s.CLICK*0.505))
		game._process(1.0/60)
		assert(s.overloaded() and hud.winding_hint(s).contains("50%"))
		await photo("spring-grip")
		var end := center+radius*Vector2.from_angle(-0.05)
		move(end)
		button(end,false)
		assert(not game.winding_hub and s.reserve>0)
		assert(hud.key_result(s,1).contains("Enough to finish"))
	else:
		await photo("spring-limit")
		var before: float = s.drum_capacity(1,2)
		var press := InputEventKey.new()
		press.pressed = true
		press.keycode = KEY_SPACE
		game._input(press)
		assert(s.drum_capacity(1,2)==before)
	game._process(1.0/120)
	hud.lift_times(s,1)
	assert(not s.overloaded() and hud.winds[1]==0)
	var quoted: float = hud.lift_paths[0][1].finish
	assert(is_finite(quoted) and hud.lift_paths[0][1].stop_percent==-1)
	await photo("spring-restarted" if by_hand else "spring-cleared")
	game._process(quoted+0.01)
	assert(s.complete(1))
	game.free()

# Returning to the pickup after a real pull is not a tap on the cam.
# A released fork must reopen both faces without driving the spare pair.
func check_cancel_shift():
	var s = game.state
	var line = game.island.districts.lines[1]
	var spare: Vector2 = game.screen_point(line.ports[1])
	var hub: Vector2 = game.screen_point(line.origin)
	var angle: float = line.wheels[1][0].rotation.y
	var driven: float = line.wheels[1][1].rotation.y
	var before: float = line.wheels[0][0].rotation.y
	for fps in [30,60,144]:
		button(spare,true)
		move(hub)
		game._process(0.0)
		assert(game.hub_drop(hub))
		move(spare)
		button(spare,false)
		assert(not s.cam_slot(1) and not game.connected_drag)
		var gap := 0.035
		var rear := 0.018
		for tick in ceili(fps*line.RETRACT_SECONDS):
			game._process(1.0/fps)
			var current: float = -line.shafts[1].position.z
			var back: float = line.drums[1].global_position.distance_to(line.plates[1].global_position)
			assert(current>gap and current-gap<=1.51*(line.GAP-0.035)/(fps*line.RETRACT_SECONDS))
			assert(back>rear and back<=line.RETURN_GAP+0.00001)
			assert(s.couplings[0]==1 and not s.cam_slot(1))
			assert(line.wheels[1][0].rotation.y==angle and line.wheels[1][1].rotation.y==driven)
			gap = current
			rear = back
		assert(is_equal_approx(gap,line.GAP) and is_equal_approx(rear,line.RETURN_GAP))
	assert(before!=line.wheels[0][0].rotation.y)

# Reach the load change, follow the cue using a real spare-pair drag,
# and verify that the quoted finishing instant survives the handoff.
func check_shift_cue(scheduled := false, late := false):
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,0,0]
	s.projects[0] = 2
	s.brass = s.PROJECT_COSTS[0][2]
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(1)
	settle()
	assert(s.invest(1,2,1))
	game.island.sync_sections(s)
	game._process(1)
	check_cancel_shift()
	var hud = game.hud
	hud.lift_times(s,1)
	var cue: String = hud.shift_cue(s,1)
	print("Cued shift ",cue)
	assert(cue.begins_with("At 40%") and cue.contains("Overdrive [C] saves "))
	assert(hud.purchase_gain(s,1)>1)
	assert(hud.purchase_cue(hud.lift_paths[0][0].followup,hud.purchase_gain(s,1)).begins_with("Skyport ready "))
	var path = hud.lift_paths[0][0]
	game._process(path.seconds-2)
	assert(hud.roller_reward(s,1,"Sails")=="Sails   ·   Overdrive stamps ~62 brass")
	await photo("shift-coming")
	var spare: Vector2 = game.screen_point(game.island.districts.lines[1].ports[1])
	if gallery:
		var badge: Vector2 = hud.hits.cam2.get_center()
		button(badge,true)
		button(badge+Vector2.DOWN*18,false)
		assert(not s.cam_slot(1))
		button(badge,true)
		button(badge,false)
		assert(s.cam_slot(1)==2)
		button(badge,true)
		button(badge,false)
		assert(not s.cam_slot(1))
	if late:
		# Press before the cam trips, release just after it. The
		# original pair must drive the shaft all the way to release.
		game._process(1.96)
		button(spare.round(),true)
		assert(game.spare_pair==2 and not s.phase_index(4))
		game._process(.08)
		assert(s.phase_index(4)==1 and s.couplings[0]==1)
		var shaft: float = s.shafts[0]
		button(spare.round(),false)
		assert(s.couplings[0]==2 and not s.cam_slot(1) and shaft==s.shafts[0])
		game.free()
		return
	button(spare,true)
	button(spare,false)
	assert(s.cam_slot(1)==2 and s.couplings[0]==1)
	hud.lift_times(s,1)
	assert(hud.shift_cue(s,1).contains("Overdrive at 40%"))
	assert(hud.purchase_gain(s,1)>1)
	await photo("shift-set")
	if scheduled:
		var pinion: Node3D = game.island.districts.drives[1].pinion
		var worst := 0.0
		for frame in 75:
			var before: float = s.shafts[0]
			var axis := pinion.basis.z
			game._process(1.0/30)
			var angle := axis.signed_angle_to(pinion.basis.z,Vector3.UP)
			worst = maxf(worst,absf(angle-(s.shafts[0]-before)))
			if frame==56: assert(s.couplings[0]==1)
			if frame>=61:
				assert(s.roller_engaged(1))
				var drive = game.island.districts.lines[1]
				var die = drive.positioners[1]
				assert(die.visible and die.mesh==drive.selector_castings[2])
				assert(die.basis.is_equal_approx(drive.wheels[1][1].basis))
		assert(not s.cam_slot(1) and worst<0.00001)
		print("Timed shift | peak pinion step error ",worst," rad")
		assert(hud.roller_reward(s,1,"Sails").contains("Roller +"))
		await photo("shift-fired")
		# Inspect the same die through powered travel, a hand stroke
		# and the return to the motor. Zoom into the actual bridge.
		var fork = game.island.districts.lines[1]
		var cap = fork.positioners[1]
		game.stop_flight()
		game.focus = cap.global_position
		game.pitch = 1.06
		game.zoom = 3.2
		game.update_camera()
		if OS.get_environment("ROLLER_FILM"):
			await record_roller(fork)
			game.free()
			return
		for j in 300:
			if s.sail_remaining()>0: break
			game._process(1.0/30)
		assert(s.sail_remaining()>0)
		await photo("roller")
		var cash: float = s.brass
		var stroke: float = s.turn_sail(0.45)
		game._process(0)
		assert(cap.mesh==fork.selector_castings[3])
		assert(cap.basis.is_equal_approx(fork.wheels[1][1].basis))
		assert(is_equal_approx(s.brass-cash,s.roller_batch()*stroke/TAU))
		assert(hud.roller_reward(s,1,"Sails").begins_with("Hand roller"))
		await photo("roller-hand")
		s.release_rim(1)
		game._process(0)
		assert(cap.mesh==fork.selector_castings[2])
		game.free()
		return
	var key := InputEventKey.new()
	key.keycode = KEY_C
	key.pressed = true
	game._input(key)
	assert(not s.cam_slot(1) and s.couplings[0]==1)
	game._input(key)
	assert(s.cam_slot(1)==2)
	button(spare,true)
	button(spare,false)
	assert(not s.cam_slot(1))
	game._process(2.001)
	hud.lift_times(s,1)
	assert(s.phase_index(4) and hud.shift_cue(s,1).begins_with("Now"))
	assert(hud.purchase_gain(s,1)>1)
	await photo("shift-ready")
	assert(hud.tap_after_cam(s,1)==2)
	if gallery:
		var test = s.simulation_copy()
		game.state = test
		var badge: Vector2 = hud.hits.cam2.get_center()
		button(badge,true)
		button(badge,false)
		assert(test.couplings[0]==2 and test.shafts==s.shafts)
		game.state = s
	var bridge = game.island.districts.lines[1]
	var hub: Vector2 = game.screen_point(bridge.origin)
	button(game.screen_point(bridge.ports[1]),true)
	move(hub)
	assert(game.spare_pair==2 and s.couplings[0]==1)
	button(hub,false)
	assert(s.couplings[0]==2)
	game._process(0.01)
	hud.lift_times(s,1)
	assert(hud.shift_cue(s,1).is_empty())
	await photo("shift-done")
	game._process(path.change_finish-path.seconds-0.03)
	assert(s.jobs.has(4))
	game._process(0.04)
	assert(s.complete(1))
	assert(hud.message=="Windmill complete   •   Roller +%s brass"%hud.amount(s.finished_stamps[4]))
	assert(roundi(s.finished_stamps[4])==62)
	await photo("roller-receipt")
	game.free()

# Record only the live joint. Leave the motor on during the hand
# stroke to catch any animation driven from the wrong side of the clutch.
func record_roller(fork):
	var s = game.state
	var output := OS.get_environment("ROLLER_FILM")
	DirAccess.make_dir_recursive_absolute(output)
	game.hud.hide()
	game.pitch = .69
	game.zoom = 1.68
	game.update_camera()
	var trace := FileAccess.open(output.path_join("roller.csv"),FileAccess.WRITE)
	var hub: Vector3 = fork.wheels[1][1].global_position
	var start: float = fork.wheels[1][2]
	var scale: float = 800/game.zoom
	var held := -1
	for i in 240:
		if held<0 and i>=116 and s.sail_remaining()>0:
			held = i
			s.grip_rim(1)
		if held>=0:
			var tick := i-held
			if tick==50: s.release_rim(1)
			elif tick>=12 and tick<44: assert(s.turn_sail(.08)>0)
			if tick==85: break
		game._process(1./30)
		assert(fork.punch.is_visible_in_tree())
		# Project the design position from input travel, independently
		# of the rendered punch and the mesh's actual rotation.
		var phase: float = start-1.5*s.turns[0][1]
		var face := hub+Vector3.UP*(.212+.024*(1.-cos(phase)))
		var mark := face+Vector3.BACK.rotated(Vector3.UP,phase)*.014
		var center: Vector2 = game.screen_point(face)
		var tip: Vector2 = game.screen_point(mark)
		trace.store_csv_line([i,s.couplings[0],phase,center.x,center.y,tip.x,tip.y,scale,game.view_sine])
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(output.path_join("%03d.jpg"%i),.92)==OK)
	assert(held>=0)
	print("Roller film | held at ",held," | released at ",held+50)

# Time both gear choices until the following purchase is possible.
# The quicker lift can leave the next project waiting longer for brass.
func check_next_purchase():
	var checked := 0
	var widest := 0.0
	var original = game.state
	var s = preload("res://kingdom.gd").new()
	game.state = s
	for site in range(1,6):
		s.levels = [[3,1,0,0],[3,2,1,0],[3,2,3,1],[3,2,3,1],[3,2,3,1]][site-1]
		game.region = site
		game.connected_drag = site
		for step in s.PROJECTS[site-1].size()-1:
			if s.LIFTS[site-1][step].size()!=2: continue
			s.projects[site-1] = step
			for fast in [false,true]:
				s.drive = fast
				for funded in [false,true]:
					s.reserve = s.CAPACITY if funded else 0.0
					s.speed = s.steady_speed(false)
					var price: int = s.PROJECT_COSTS[site-1][step]
					var target: int = s.PROJECT_COSTS[site-1][step+1]
					s.brass = price if funded else price*0.3
					game.hud.lift_times(s,site)
					var name: String = s.PROJECTS[site-1][step+1]
					assert(game.hud.next_build(s,site)==name)
					assert(game.hud.torque_panel().size.y==213)
					for i in 2:
						var shifted = s.simulation_copy()
						shifted.shift(not fast)
						if funded: assert(shifted.invest(site,step,i+1))
						else: assert(shifted.stage(site,i+1))
						var route = game.hud.lift_paths[1][i]
						assert(route.followup==name and is_finite(route.ready))
						shifted.advance(route.ready-.001)
						assert(shifted.projects[site-1]==step or shifted.brass<target)
						shifted.advance(.002)
						assert(shifted.invest(site,step+1,1))
						var live = s.simulation_copy()
						if funded: assert(live.invest(site,step,i+1))
						else: assert(live.stage(site,i+1))
						var path = game.hud.lift_paths[0][i]
						assert(path.followup==s.PROJECTS[site-1][step+1] and is_finite(path.ready))
						var tip: String = game.hud.tradeoff(i+1)
						widest = maxf(widest,ThemeDB.fallback_font.get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)
						if site==1 and not step and not fast and not funded:
							assert(tip.contains("Roof spires ready") and tip.ends_with("later" if i else "sooner"))
						live.advance(path.ready-0.001)
						assert(live.projects[site-1]==step or live.brass<target)
						live.advance(0.002)
						assert(live.invest(site,step+1,1))
						checked += 1
		s.projects[site-1] = s.PROJECTS[site-1].size()
	# Finish the Orrery with a low or upgraded Skyport, and couple
	# Tideforge before or after Cloudspire. Revisit a queued pair too.
	for route in [[2,1,0,2],[2,3,0,3],[3,3,0,7],[3,3,4,8]]:
		var site: int = route[0]
		var id: int = route[3]
		var step: int = s.PROJECTS[site-1].size()-1
		game.region = site
		game.connected_drag = site
		for fast in [false,true]:
			for funding in 4:
				s = preload("res://kingdom.gd").new()
				game.state = s
				s.levels = [3,2,route[1],int(site==3)]
				s.projects = [3,step,0,0,0] if site==2 else [3,3,step,route[2],0]
				s.drive = fast
				s.brass = s.PROJECT_COSTS[site-1][step]*(1.0 if funding in [0,3] else 0.3)
				if funding==2: assert(s.stage(site,1))
				if funding==3:
					assert(s.invest(site,step,1))
					s.advance(3)
				game.hud.lift_times(s,site)
				for i in 2:
					var live = s.simulation_copy()
					if funding==3: assert(live.fit(site,i+1))
					elif funding: assert(live.stage(site,i+1))
					else: assert(live.invest(site,step,i+1))
					var path = game.hud.lift_paths[0][i]
					assert(path.followup==live.job_name(id) and is_finite(path.ready))
					var tip: String = game.hud.tradeoff(i+1)
					widest = maxf(widest,ThemeDB.fallback_font.get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)
					if path.ready>path.finish: assert(tip.contains(path.followup+" ready"),tip)
					var cost: int = live.cost(id) if id<4 else live.PROJECT_COSTS[id-4][0]
					live.advance(path.ready-0.001)
					assert(not live.complete(site) or live.brass<cost)
					live.advance(0.002)
					assert(live.complete(site))
					assert(live.buy(id) if id<4 else live.invest(id-3,0))
					checked += 1
	game.state = original
	game.region = 0
	game.connected_drag = 0
	print("Next purchase forecasts ",checked," | widest cue ",widest," px")
	assert(checked==144 and widest<=480)

# A faster purchase can make the total wait much worse. Change
# the planned gears through real drags, without losing hand work.
func check_plan():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,3]
	s.muted = true
	s.brass = 34600
	s.speed = s.steady_speed(false)
	game.island.populate(s)
	game.fly_to(5)
	settle()
	var line = game.island.districts.lines[5]
	var hud = game.hud
	var preview: Vector2 = hud.lift_times(s,5)
	var tip: String = hud.tradeoff(1)
	assert(tip.begins_with("Wait ") and tip.contains("Lift "))
	assert(ThemeDB.fallback_font.get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=480)
	drag(line.origin,line.ports[0])
	assert(hud.lift_times(s,5)==preview)
	assert(s.order==5 and s.ordered_slot==1)
	hud.lift_times(s,5)
	var potential: float = hud.rim_gain
	assert(potential>0 and hud.rim_tip(false).contains("Up to"))
	assert(ThemeDB.fallback_font.get_string_size(hud.rim_tip(false),HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=480)
	await photo("plan-rim")
	var seated: float = s.turn_rim(5,s.hand_stop(5)*0.5)
	hud.lift_times(s,5)
	assert(hud.rim_gain>0 and hud.rim_gain<potential and hud.rim_tip(true).contains("saved"))
	game.island.sample_builds(s)
	await photo("plan-held")
	seated += s.turn_rim(5,40)
	game.island.sample_builds(s)
	hud.lift_times(s,5)
	assert(is_equal_approx(hud.rim_gain,potential))
	assert(hud.funding.y<hud.funding.x and hud.plan_tip(s).begins_with("Speed delays"))
	assert(hud.lift_paths[1][0].finish>hud.lift_paths[0][0].finish+45)
	await photo("plan-delay")
	if not gallery:
		# Payment hit boxes are populated by the HUD draw, even headless.
		hud.queue_redraw()
		await process_frame
		await process_frame
	assert(hud.payment_gain>1 and hud.hits.has("payment"))
	var gain: float = hud.payment_gain
	var original: float = hud.lift_paths[0][0].finish
	var trigger: Vector2 = hud.hits.payment.get_center()
	button(trigger,true)
	button(trigger,false)
	assert(s.drive and s.payment_shift)
	hud.lift_times(s,5)
	assert(absf(original-hud.lift_paths[0][0].finish-gain)<0.001)
	await photo("payment-clutch")
	var wait: float = hud.funding.x
	var offline = s.simulation_copy()
	var live = s.simulation_copy()
	live.advance(wait-0.001)
	assert(live.drive and live.payment_shift and not live.jobs.has(8))
	live.advance(0.0011)
	assert(not live.drive and not live.payment_shift and live.jobs.has(8))
	live.advance(3.0)
	offline.advance_offline(wait+3.0001)
	assert(is_equal_approx(live.output_angle,offline.output_angle))
	assert(is_equal_approx(live.jobs[8].left,offline.jobs[8].left))
	assert(is_equal_approx(live.brass,offline.brass))
	var key := InputEventKey.new()
	key.keycode = KEY_C
	key.pressed = true
	game._input(key)
	assert(not s.drive and not s.payment_shift)
	game._input(key)
	assert(s.drive and s.payment_shift)
	game.act("shift")
	assert(not s.drive and not s.payment_shift)
	game.act("shift")
	drag(line.ports[1],line.origin)
	hud.lift_times(s,5)
	assert(s.ordered_slot==2 and hud.next_stall[1])
	assert(hud.plan_tip(s)=="Reduction [1] avoids stall")
	await photo("plan-stall")
	drag(line.ports[0],line.origin)
	hud.lift_times(s,5)
	assert(s.ordered_slot==1 and s.prepared[4]==seated and s.brass==34600)
	assert(hud.plan_tip(s).begins_with("X for Torque"))
	game.act("shift")
	hud.lift_times(s,5)
	var eta: float = hud.lift_paths[0][0].finish
	var elapsed: float = hud.funding.x+0.1
	game._process(elapsed)
	hud.lift_times(s,5)
	assert(hud.rim_gain==0.0)
	assert(not s.order and s.jobs.has(8) and s.couplings[4]==1)
	assert(absf(game.state.progress(8)-0.25)<0.01)
	assert(absf(eta-hud.lift_paths[0][0].finish-elapsed)<0.001)
	game.free()

# Compare the full lift and the next actual purchase on either side
# of the cam. Keep existing shifts in place on the fitted route.
func staged_purchases():
	var count := 0
	var stalls := 0
	var width := 0.
	var hud = game.hud
	var original = game.state
	for pair in [[1,2],[2,1],[3,2],[4,3],[5,1]]:
		var site: int = pair[0]
		var step: int = pair[1]
		game.region = site
		game.connected_drag = site
		for fast in [false,true]:
			for phase in 6:
				var s := preload("res://kingdom.gd").new()
				game.state = s
				s.levels = [3,2,0,0] if site==1 else ([3,2,1,0] if site==2 else [3,2,3,1])
				s.projects = [3,3,4,4,0] if site>=4 else [3,3,0,0,0]
				if site==1: s.projects[1] = 0
				s.projects[site-1] = step
				s.drive = fast
				s.brass = s.PROJECT_COSTS[site-1][step]*(.6 if phase<2 else 1.)
				if phase==1:
					assert(s.stage(site,1) and s.turn_rim(site,.5)>0)
				if phase>=3:
					assert(s.invest(site,step,1))
					if phase==4: assert(s.toggle_cam(site))
					s.advance(s.stage_seconds(site,1)+.01 if phase==5 else .5)
				hud.quote_age = INF
				hud.lift_times(s,site)
				for i in 2:
					var path = hud.lift_paths[0][i]
					var tip: String = hud.tradeoff(i+1)
					width = maxf(width,ThemeDB.fallback_font.get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)
					var live = s.simulation_copy()
					if phase<2: assert(live.stage(site,i+1))
					elif phase==2: assert(live.invest(site,step,i+1))
					else: assert(live.fit(site,i+1))
					if not is_finite(path.finish):
						live.advance(28800)
						assert(live.overloaded() and is_inf(path.ready))
						stalls += 1
						continue
					assert(is_finite(path.ready))
					live.advance(path.finish-.001)
					assert(live.jobs.has(site+3))
					live.advance(.002)
					assert(live.projects[site-1]==step+1)
					var id: int = live.followup_job(site)
					assert(path.followup==live.job_name(id))
					if path.ready>path.finish and is_finite(hud.lift_paths[0][1-i].ready):
						assert(tip.contains(path.followup+" ready"),tip)
					if path.ready>path.finish+.002:
						var price: int = live.cost(id) if id<4 else live.PROJECT_COSTS[id-4][live.projects[id-4]]
						live.advance(path.ready-path.finish-.002)
						assert(live.brass<price)
						live.advance(.002)
					assert(live.buy(id) if id<4 else live.invest(id-3,live.projects[id-4]))
					count += 1
	print("Staged purchases ",count," | stalls ",stalls," | widest ",width)
	assert(count+stalls==120 and stalls and width<=480)
	game.state = original
	game.region = 0
	game.connected_drag = 0

func roller_choice():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,0,0]
	s.projects[0] = 2
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.fly_to(1)
	settle()
	s.drive = true
	s.speed = 0
	s.brass = s.PROJECT_COSTS[0][2]
	assert(s.invest(1,2,1))
	game.island.sync_sections(s)
	game._process(s.stage_seconds(1,1)+.01)
	assert(s.phase_index(4)==1)
	var line = game.island.districts.lines[1]
	var spare: Vector2 = game.screen_point(line.ports[1]).round()
	var hub: Vector2 = game.screen_point(line.origin).round()
	button(spare,true)
	move(hub)
	game._process(0)
	assert(game.hub_drop(hub))
	game.hud.lift_times(s,1)
	var tip: String = game.hud.tradeoff(2)
	print("Sails | ",tip)
	assert(tip.contains("faster") and tip.contains("Skyport ready in ") and tip.ends_with("later"))
	await photo("sails-speed")
	var key := InputEventKey.new()
	key.keycode = KEY_X
	key.pressed = true
	game._input(key)
	game._process(0)
	game.hud.lift_times(s,1)
	tip = game.hud.tradeoff(2)
	print("Sails | ",tip)
	assert(tip.contains("faster") and tip.contains("Skyport ready in ") and tip.ends_with("sooner"))
	await photo("sails-torque")
	var ready: float = game.hud.lift_paths[0][1].ready
	button(hub,false)
	assert(s.roller_engaged(1))
	s.advance(ready-.001)
	assert(not s.buy(2))
	s.advance(.002)
	assert(s.buy(2))
	staged_purchases()
	game.free()

# Compare a held fork to an untouched motor. Cover both drag directions,
# a drive change during the test, and cancellation even with enough brass.
# A trial pull holds the input dog closed, but neither gear selection
# nor payment can change until release. Check both workshop routes.
func check_shift_stage(original,step: int,tier: int) -> int:
	var h = game.hud
	var count := 0
	for fast in [false,true]:
		for slot in [1,2]:
			for paid in [false,true]:
				var s = original.simulation_copy()
				s.projects[0] = step
				var mill: int = tier if tier else (3 if slot==1 else 2)
				s.levels = [mill,4-mill,0,0]
				s.brass = 750 if paid else 20
				s.shift(fast)
				if step: s.speed = s.steady_speed(fast)
				game.state = s
				game.island.populate(s)
				game.fly_to(1)
				settle()
				h.quote_age = INF
				game._process(0)
				var line = game.island.districts.lines[1]
				var hub: Vector2 = game.screen_point(line.origin)
				var pickup: Vector2 = game.screen_point(line.ports[slot-1])
				button(pickup,true)
				move(hub)
				game._process(0)
				assert(not game.test_shift_end().is_finite())
				game._process(.55)
				var end: Vector2 = game.test_shift_end()
				if step==2 and not fast and slot==2:
					assert(s.test_input()==slot and not end.is_finite())
					var miss := hub+Vector2(maxf(32,445/game.zoom)+74,0)
					move(miss)
					game._process(.02)
					button(miss,false)
					assert(not s.drive and not s.test_slot and s.jobs.is_empty() and not s.order)
					continue
				if step==2 and fast and paid and slot==2 and tier==2: await photo("tower-shortfall")
				assert(end.is_finite() and (end.x<hub.x)==fast and not game.hub_drop(end),str([step,tier,fast,slot,paid,end]))
				var trial = s.simulation_copy()
				var before: float = s.turns[0][slot-1]
				var phase: float = s.output_angle
				for j in range(1,11):
					move(hub.lerp(end,j*.1).round())
					game._process(1./60.)
					trial.advance(1./60.)
					assert(s.test_input()==slot and s.drive==fast and s.jobs.is_empty() and not s.order)
					assert(absf(s.turns[0][slot-1]-before-(s.output_angle-phase))<.00001)
				assert(game.test_shift_drop(end) and absf(trial.brass-s.brass)<.00001)
				assert(not game.test_shift_drop(end+Vector2.UP*26))
				if step and tier==2 and paid and fast and slot==2:
					await photo("tower-torque" if step==2 else "spires-torque")
				if not step and slot==2 and not paid: await photo("pull-torque" if fast else "pull-speed")
				h.quote_age = INF
				h.lift_times(s,1)
				var deadline: float = h.lift_paths[1][slot-1].finish
				var cash: float = s.brass
				var angle: float = line.wheels[slot-1][0].rotation.y
				button(end.round(),false)
				assert(not s.test_slot and s.drive!=fast and line.wheels[slot-1][0].rotation.y==angle)
				if paid: assert(s.couplings[0]==slot and s.jobs.has(4) and s.brass==cash-s.project_price(1))
				else: assert(s.order==1 and s.ordered_slot==slot and s.brass==cash)
				var sim = s.simulation_copy()
				sim.advance(deadline-.005)
				assert(sim.projects[0]==step)
				sim.advance(.01)
				assert(sim.projects[0]==step+1)
				count += 1
	return count

func check_test_shift(original,line,hub: Vector2):
	var h = game.hud
	var count := 0
	for step in [2,1,0]:
		for tier in ([2,3] if step else [0]):
			count += await check_shift_stage(original,step,tier)
			await process_frame
	assert(count==36)
	line = game.island.districts.lines[1]
	for cancel in ["miss","escape","key","back"]:
		var s = original.simulation_copy()
		game.state = s
		game.island.populate(s)
		game._process(0)
		button(game.screen_point(line.ports[0]),true)
		move(hub)
		game._process(.55)
		var end: Vector2 = game.test_shift_end()
		assert(end.is_finite(),str([cancel,game.region,game.connected_drag,s.test_slot,s.test_input()]))
		move(end)
		game._process(.02)
		if cancel in ["escape","key"]:
			var key := InputEventKey.new()
			key.keycode = KEY_ESCAPE if cancel=="escape" else KEY_X
			key.pressed = true
			game._input(key)
		var drop := hub if cancel=="back" else end+Vector2.UP*32 if cancel=="miss" else end
		move(drop)
		game._process(.02)
		button(drop,false)
		assert(not s.test_slot and s.drive==(cancel=="key") and s.order==int(cancel=="back") and s.jobs.is_empty() and game.region==1,cancel)
	print("Test clutch | ",count," shifts on release and four alternate releases")
	game.state = original
	game.island.populate(original)
	h.quote_age = INF
	game._process(0)

func check_free_gears(s,line,hub: Vector2):
	var trial = s.simulation_copy()
	game.state = trial
	for j in 2:
		if j: trial.brass = 1000.
		var idle = trial.simulation_copy()
		game._process(0)
		var tip: Vector2 = game.screen_point(line.ports[j])
		var start := hub if j else tip
		button(start,true)
		move(start.lerp(tip if j else hub,.18))
		game._process(.1)
		idle.advance(.1)
		assert(not trial.test_slot)
		move(tip if j else hub)
		game._process(0)
		assert(trial.test_slot==j+1 and not trial.test_input())
		var base: float = trial.output_angle
		var teeth: Vector2i = trial.LOCAL[j]
		var home: Vector2 = game.hud.test_angles(line.wheels[j])
		var strip := Image.create(5*224,134,false,Image.FORMAT_RGB8) if gallery else null
		var samples := [0,15,31,52,71]
		var gap: float = -line.shafts[j].position.z
		for frame in 72:
			if frame in [16,32]:
				var key := InputEventKey.new()
				key.keycode = KEY_X
				key.pressed = true
				game._input(key)
				idle.shift(not idle.drive)
				assert(trial.drive==idle.drive)
				var cap: float = trial.drum_capacity(1,j+1)
				assert(is_equal_approx(cap*teeth.x/teeth.y,trial.shaft_capacity(trial.drive)))
				var tower = trial.simulation_copy()
				tower.projects[0] = 2
				tower.brass = 1000.
				assert(tower.invest(1,2,j+1))
				assert(is_equal_approx(game.hud.test_load(trial),tower.lift_weight(4)))
				assert((cap>game.hud.test_load(trial))==not tower.overloaded())
				assert(tower.overloaded()==(j==1 and trial.drive))
			var dt := 1./60. if frame%2 else 1./48.
			game._process(dt)
			idle.advance(dt)
			var travel := maxf(0.,trial.output_angle-base-TAU/teeth.x)
			assert(absf(trial.turns[0][j]-travel)<.00001)
			assert(absf(angle_difference(travel,line.wheels[j][0].rotation.y))<.00001)
			var follower: float = line.wheels[j][2]-travel*teeth.x/teeth.y
			assert(absf(angle_difference(follower,line.wheels[j][1].rotation.y))<.00001)
			assert(trial.turns[0][1-j]==idle.turns[0][1-j])
			var angles: Vector2 = game.hud.test_angles(line.wheels[j])
			# A tooth at the pitch point must face the other wheel's gap.
			assert(absf(angle_difference(PI,angles.dot(Vector2(teeth))))<.0001)
			assert(absf(angle_difference(home.x-travel,angles.x))<.00001)
			assert(absf(angle_difference(home.y+travel*teeth.x/teeth.y,angles.y))<.00001)
			assert(-line.shafts[j].position.z<=gap)
			gap = -line.shafts[j].position.z
			assert((gap==0)==(travel>0))
			assert(line.drums[j].global_position.distance_to(line.plates[j].global_position)>.0179)
			assert(trial.shafts==idle.shafts and not trial.order and trial.jobs.is_empty())
			if gallery and frame in samples:
				game.hud.queue_redraw()
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var image := root.get_texture().get_image()
				if image.get_size()!=Vector2i(1280,800): image.resize(1280,800)
				image.convert(Image.FORMAT_RGB8)
				if frame==31: assert(image.save_png(gallery.path_join("speed-test-%d.png"%j))==OK)
				strip.blit_rect(image,Rect2i(61,140,224,134),Vector2i(samples.find(frame)*224,0))
				for i in 2:
					var unit: float = game.hud.DIAL_UNIT
					var center := Vector2(173+(1 if i else -1)*unit*teeth[1-i],207)
					var mark := center+Vector2.from_angle(angles[i])*(unit*teeth[i]-12)
					var pixel := image.get_pixelv(Vector2i(mark))
					assert(pixel.r>.9 and pixel.g>.85 and pixel.b>.75,str([j,frame,i,pixel]))
		if gallery: assert(strip.save_png(gallery.path_join("dial-motion-%d.png"%j))==OK)
		assert(trial.test_input()==j+1 and trial.simulation_copy().test_slot==0)
		game.hud.lift_times(trial,1)
		for slot in [1,2]:
			var build = trial.simulation_copy()
			var path = game.hud.lift_paths[0][slot-1]
			if build.waiting_for_brass(1):
				assert(build.stage(1,slot))
			else:
				assert(build.invest(1,0,slot))
			var paid: float = maxf(0.,trial.brass-trial.project_price(1))
			build.advance_offline(path.finish+.0001)
			assert(build.projects[0]==1 and absf(build.brass-paid-path.minted)<.01)
		await photo("test-overdrive" if j else "test-reduction")
		assert(game.hud.torque_panel().size.y==(402 if j else 424))
		if gallery: assert(game.hud.dial_meshes.size()==2)
		if not j:
			var paths: Array = game.hud.lift_paths[0]
			assert(paths[0].ready<paths[1].ready and paths[0].finish>paths[1].finish)
		var stopped: float = trial.turns[0][j]
		move(start)
		game._process(.15)
		idle.advance(.15)
		button(start,false)
		assert(trial.turns[0][j]==stopped and not trial.test_slot)
		assert(trial.brass==idle.brass and not trial.order and trial.jobs.is_empty())
	# Re-engage from the stopped angle and drop under power.
	button(game.screen_point(line.ports[1]),true)
	move(hub)
	game._process(.8)
	assert(trial.test_input()==2)
	var before: float = line.wheels[1][1].rotation.y
	var price: float = trial.brass
	button(hub,false)
	game._process(0)
	assert(trial.test_slot==0 and trial.jobs.has(4) and trial.couplings[0]==2)
	assert(trial.brass==price-trial.PROJECT_COSTS[0][0])
	assert(line.wheels[1][1].rotation.y==before)
	game._process(.2)
	assert(trial.shafts[0]>0.)
	game.state = s
	game.island.populate(s)
	game._process(0)

# Start at the actual two-press fork, inspect both drives, then fit
# Reduction and let the motor run up to the predicted purchase.
func check_terraces():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [2,2,0,0]
	game.island.populate(s)
	game.fly_to(1)
	settle()
	s.brass = 70
	s.speed = s.steady_speed(false)
	game._process(0)
	var hud = game.hud
	hud.lift_times(s,1)
	assert(hud.pair_reward(0,1,1)=="Spires sooner" and hud.pair_reward(1,1,1)=="Faster lift")
	var shifted: float = hud.lift_paths[1][0].ready
	assert(hud.next_build(s,1)=="Roof spires")
	await photo("terraces")
	for fast in [true,false]:
		var shift := InputEventKey.new()
		shift.keycode = KEY_X
		shift.pressed = true
		game._input(shift)
		assert(s.drive==fast)
		game._process(0)
		hud.lift_times(s,1)
		if fast:
			assert(absf(shifted-hud.lift_paths[0][0].ready)<.001)
			assert(hud.pair_reward(0,1,1).begins_with("Lift"))
			await photo("terraces-speed")
	var line = game.island.districts.lines[1]
	var hub: Vector2 = game.screen_point(line.origin)
	await check_test_shift(s,line,hub)
	line = game.island.districts.lines[1]
	await check_free_gears(s,line,hub)
	button(game.screen_point(line.ports[0]),true)
	move(hub)
	game._process(0)
	assert(game.connected_drag==1)
	await photo("terraces-fit")
	button(hub,false)
	game._process(0)
	assert(s.order==1 and s.ordered_slot==1)
	s.test_clutch(2)
	assert(not s.test_slot)
	hud.lift_times(s,1)
	var deadline: float = hud.lift_paths[0][0].ready
	await photo("terraces-plan")
	for tick in floori((deadline-.05)*24): game._process(1./24.)
	assert(s.projects[0]==1 and s.brass<s.PROJECT_COSTS[0][1])
	game._process(.15)
	assert(s.brass>=s.PROJECT_COSTS[0][1])
	await photo("terraces-spires")
	s.brass = 10000
	hud.quote_age = 1
	hud.lift_times(s,1)
	assert(hud.next_build(s,1).is_empty() and hud.torque_panel().size.y==173)
	game.free()

# Follow the actual guide in whole pixels. Drop the ratchet halfway,
# then resume from the new grip without unwinding the first stroke.
func check_sunwheel_rim():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [2,2,0,0]
	game.island.populate(s)
	game.fly_to(1)
	settle()
	var hud = game.hud
	for step in 3:
		s.brass = 0
		game.build_project(step,1)
		settle()
		game._process(0)
		hud.lift_times(s,1)
		var path: PackedVector2Array = hud.fitting_path()
		assert(path.size()>32 and game.on_rim(path[0].round()))
		var stop := path[-1]
		var origin: float = s.shafts[0]
		await photo("stroke-%d-start"%step)
		if not step:
			button(path[0],true)
			game._process(1./30)
			move(path[14])
			assert(game.dial_slip>.5 and s.shafts[0]-origin<=s.rim_speed_limit(1)/30+.00001)
			await photo("stroke-slip")
			button(path[14],false)
			path = hud.fitting_path()
			assert(path[-1].distance_to(stop)<.01 and game.dial_slip==0)
		for grip in 2:
			var grab := path[0].round()
			button(grab,true)
			assert(game.turning_rim==1 and is_finite(game.rim_pickup))
			var end := path.size()-1 if grip else floori(path.size()*.5)
			for j in range(1,end+1):
				game._process(1./30)
				move(path[j].round())
				if j==8:
					var held: float = s.shafts[0]
					move(path[4].round())
					move(path[j].round())
					assert(absf(s.shafts[0]-held)<.0001)
				if j<end-1:
					var arc: PackedVector2Array = hud.fitting_path()
					assert(not arc.is_empty() and arc[-1].distance_to(stop)<2)
			assert(game.dial_slip==0)
			button(path[end].round(),false)
			game._process(0)
			if not grip:
				path = hud.fitting_path()
				assert(path[-1].distance_to(stop)<.01 and path[0].distance_to(grab)>50)
				await photo("stroke-%d-regrip"%step)
		assert(not game.rim_ready() and is_equal_approx(s.progress(4),s.HAND_LIMIT),str([step,s.progress(4)]))
		assert(is_equal_approx(s.shafts[0]-origin,s.hand_stop(1)))
		await photo("stroke-%d-stop"%step)
		s.brass = s.PROJECT_COSTS[0][step]
		for tick in 1800:
			game._process(1./24)
			if s.projects[0]>step: break
		assert(s.projects[0]==step+1)
	game.free()

func check_crossing():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,0]
	s.projects = [3,2,0,0,0]
	s.brass = s.PROJECT_COSTS[1][2]
	game.island.populate(s)
	game.fly_to(2)
	settle()
	game._process(0.1)
	var line = game.island.districts.lines[2]
	var hub: Vector2 = game.screen_point(line.origin)
	button(hub,true)
	for i in 2:
		move(game.screen_point(line.ports[i]))
		game._process(0)
		assert(game.connected_drag==2)
		game.hud.lift_times(s,2)
		var tip: String = game.hud.tradeoff(i+1)
		assert(tip.contains("Great Bell ready") and tip.ends_with("later" if i else "sooner"))
		print("Orrery ",tip)
		await photo("orrery-pair-"+str(i+1))
	game.abort_drag()
	game.free()

# Check the release geometry independently of occlusion by the HUD
# or winding ring. The input test below exercises real pointer events.
func check_pair_projection(line):
	var focus: Vector3 = game.focus
	var yaw: float = game.yaw
	var pitch: float = game.pitch
	var zoom: float = game.zoom
	var checked := 0
	game.focus = line.origin
	for turn in 24:
		game.yaw = TAU*turn/24
		for tilt in [0.28,0.54,0.86,1.3]:
			game.pitch = tilt
			for size in [7,12,18,24,32]:
				game.zoom = size
				game.update_camera()
				var hub: Vector2 = game.screen_point(line.origin).round()
				for j in 2:
					for k in 2:
						var gear: Vector2 = game.screen_point(line.wheels[j][k].global_position).round()
						if not Rect2(0,105,1280,590).has_point(gear): continue
						game.start = hub
						assert(game.pair_drop(gear)==j+1)
						game.start = gear
						game.spare_pair = j+1
						assert(game.hub_drop(hub))
						game.spare_pair = 0
						checked += 1
	game.focus = focus
	game.yaw = yaw
	game.pitch = pitch
	game.zoom = zoom
	game.update_camera()
	assert(checked>1700)
	print("Clutch targets | ",checked," rounded wheel positions in both directions")

func check_pair_edges(site: int, line):
	var s = game.state
	var zoom: float = game.zoom
	var cash: float = s.brass
	if site==1:
		# A tap within the enlarged hub once returned to the city.
		game.change_zoom(12/game.zoom)
		var edge: Vector2 = game.screen_point(line.origin)+Vector2(31,0)
		assert(game.hud.world_hit(edge)=="hub")
		button(edge,true)
		assert(game.connected_drag==site)
		button(edge,false)
		assert(game.region==site)
	game.change_zoom(32/game.zoom)
	var hub: Vector2 = game.screen_point(line.origin)
	for j in 2:
		for k in 2:
			var gear: Vector2 = game.screen_point(line.wheels[j][k].global_position)
			var side := hub.direction_to(gear).orthogonal()
			for reverse in [false,true]:
				var origin := gear if reverse else hub
				var dest := hub if reverse else gear
				var grip := origin.move_toward(dest,18)
				if game.on_key(grip): grip = origin
				button(grip,true)
				assert(game.connected_drag==site and game.spare_pair==(j+1 if reverse else 0),str([site,j,k,reverse,grip,game.spare_pair]))
				var slip := grip+side*10
				move(slip)
				assert(not game.hub_drop(slip) and game.pair_drop(slip)==0)
				button(slip,false)
				assert(game.region==site and s.jobs.is_empty() and not s.order and s.brass==cash)
				button(origin,true)
				move(dest)
				if reverse: assert(game.spare_pair==j+1 and game.hub_drop(dest))
				else: assert(not game.spare_pair and game.pair_drop(dest)==j+1)
				game.abort_drag()
				button(dest,false)
	game.change_zoom(zoom/game.zoom)

func check_hub_pull(line, hub: Vector2):
	for j in 2:
		for k in 2:
			var tip: Vector2 = game.screen_point(line.wheels[j][k].global_position)
			button(hub,true)
			assert(game.connected_drag==game.region and not game.spare_pair)
			var angle: float = line.wheels[j][0].rotation.y
			var gaps := []
			for i in 33:
				move(hub.lerp(tip,1.0-absf(i-16)/16))
				game._process(0)
				var gap: float = -line.shafts[j].position.z
				var back: float = line.drums[j].global_position.distance_to(line.plates[j].global_position)
				assert(gap>0 and back>0 and line.wheels[j][0].rotation.y==angle)
				assert(is_equal_approx(line.shafts[1-j].position.z,-line.GAP))
				if i>0 and i<=16: assert(gap<=gaps.back()+0.00001)
				if i==16: assert(is_equal_approx(gap,0.035) and absf(back-0.018)<0.00001)
				if i>16: assert(is_equal_approx(gap,gaps[32-i]))
				gaps.append(gap)
			game.abort_drag()
			button(hub,false)
			assert(not game.state.jobs.has(game.region+3))

# Wait past payment, let the flywheel settle, then shift the main
# drive while physically carrying the spare pair to the clutch.
func running_shift():
	var s = game.state
	var hud = game.hud
	game._process(6)
	hud.lift_times(s,5)
	assert(s.jobs.has(8) and s.couplings[4]==2 and not s.overloaded())
	assert(hud.running_route(s)==Vector2i(1,1))
	var original: float = hud.lift_paths[0][1].finish
	assert(original>3600)
	assert(s.toggle_cam(5))
	assert(hud.running_route(s)==Vector2i.ZERO)
	assert(s.toggle_cam(5))
	await photo("slow")
	var line = game.island.districts.lines[5]
	var start: Vector2 = game.screen_point(line.ports[0]).round()
	var end: Vector2 = game.screen_point(line.origin).round()
	button(start,true)
	move(start.lerp(end,.55))
	game._process(.15)
	assert(game.spare_pair==1 and s.couplings[4]==2 and s.drive)
	await photo("carry")
	move(end)
	game._process(.1)
	assert(game.hub_drop(end))
	hud.lift_times(s,5)
	var forecast: float = hud.lift_paths[1][0].finish
	var shaft: float = s.shafts[4]
	var key := InputEventKey.new()
	key.keycode = KEY_X
	key.pressed = true
	game._input(key)
	assert(not s.drive and s.couplings[4]==2 and game.spare_pair==1)
	button(end,false)
	assert(s.couplings[4]==1 and s.shafts[4]==shaft)
	hud.lift_times(s,5)
	assert(hud.running_route(s)==Vector2i.ZERO)
	assert(is_equal_approx(hud.lift_paths[0][0].finish,forecast))
	print("Running shift ",original," to ",forecast," s")
	game._process(1.)
	await photo("recovered")
	s.advance(forecast-1.002)
	assert(s.jobs.has(8))
	s.advance(.004)
	assert(s.projects[4]==2)

func check_window(site: int, late := false):
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.levels = [3,2,0,0] if site==1 else [3,2,3,1]
	if site==5: s.projects = [3,3,4,4,1]
	s.muted = true
	game.island.populate(s)
	game._process(3)
	game.fly_to(site)
	settle()
	s.drive = site==5
	s.speed = .2
	s.reserve = 0
	assert(s.stage(site,2 if site==5 else 1))
	var probe = s.simulation_copy()
	probe.cancel_order()
	s.brass = s.order_price()-probe.advance(.73 if site==1 else 1.3)
	game._process(0)
	var hud = game.hud
	hud.lift_times(s,site)
	if late:
		await running_shift()
		game.free()
		return
	var tip: String = hud.opening_tip(s)
	print("Opening ",site," | ",tip)
	assert(hud.funding.x*s.rim_speed_limit(site)<s.hand_remaining(site))
	assert(ThemeDB.fallback_font.get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=480)
	await photo("window-"+str(site))
	if site==1:
		assert(tip.contains("Up to") and hud.rim_gain>0)
	else:
		assert(tip.begins_with("Torque [X] + Reduction [1]"))
		var forecast: float = hud.lift_paths[1][0].finish
		for code in [KEY_X,KEY_1]:
			var key := InputEventKey.new()
			key.keycode = code
			key.pressed = true
			game._input(key)
		assert(not s.drive and s.ordered_slot==1)
		hud.lift_times(s,site)
		assert(is_equal_approx(hud.lift_paths[0][0].finish,forecast))
		await photo("window-shift")
		s.advance(forecast-.002)
		assert(s.jobs.has(8))
		s.advance(.004)
		assert(s.projects[4]==2)
	game.free()

# The two Windmill routes meet here. Follow the guide at normal
# camera framing, first planning, then funding the same fitting.
func check_bell_links():
	for cash in [2,9000]:
		for levels in [[3,2,1,0],[3,3,2,0],[4,1,1,0]]:
			for fast in [false,true]:
				for site in [1,2]:
					for mill in [false,true]:
						var s = preload("res://kingdom.gd").new()
						s.levels = levels.duplicate()
						s.projects = [3,3,0,0,0]
						s.brass = cash
						s.shift(fast)
						if mill:
							var capped = s.simulation_copy()
							capped.levels[0] = 5
							assert(not capped.link_bell(site,true) and capped.bell_routes() and capped.brass==cash)
							var cancelled = s.simulation_copy()
							assert(cancelled.link_bell(site,true))
							cancelled.cancel_order()
							cancelled.advance_offline(600.)
							assert(not cancelled.levels[3] and cancelled.levels[site]==levels[site] and not cancelled.bell_after_mill)
						var quote: Dictionary = s.bell_quote(site,fast,mill)
						assert(s.brass==cash and s.bell_routes() and s.link_bell(site,mill))
						var cfg := ConfigFile.new()
						for k in s.SAVE_KEYS: cfg.set_value("town",k,s.get(k))
						var saved = preload("res://kingdom.gd").new()
						var disk := ConfigFile.new()
						assert(disk.parse(cfg.encode_to_text())==OK)
						saved.restore_config(disk,0.)
						assert((saved.bell_after_mill if mill else saved.bell_chain)==site)
						var elapsed := 0.
						var income := 0.
						while elapsed<quote.finish+.1 and not s.levels[3]:
							income += s.advance(.1)
							elapsed += .1
							if elapsed<quote.supplier-.001: assert(not s.bell_supplied())
						assert(s.levels[3] and not s.bell_chain and absf(elapsed-quote.finish)<.101,str([levels,cash,fast,site,quote,elapsed]))
						assert(absf(cash+income-quote.cost-s.brass)<.01)
						assert(is_equal_approx(s.forecast(fast),quote.output))
						assert(s.levels[0]==levels[0]+int(mill) and not s.bell_after_mill)
						assert(s.cast_ready() if site==1 else s.deployment_ready(0))
						saved.advance_offline(elapsed)
						assert(saved.levels==s.levels and absf(saved.brass-s.brass)<.01 and not saved.bell_chain,str([levels,cash,site,fast,saved.levels,s.levels,saved.brass,s.brass]))
	print("PASS: 48 Bell chains, total spend, output, funding and offline replay")

func check_returns():
	check_bell_links()
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	for j in 7:
		var s = preload("res://kingdom.gd").new()
		game.state = s
		s.muted = true
		s.levels = [3,1 if j==0 else 2,maxi(0,j-1),0] if j<5 else [3,j-2,1,0]
		s.projects = [3,3 if j>=2 else 0,0,0,0]
		s.brass = 2
		game.hud.timer = 0
		game.island.populate(s)
		game.fly_to(0)
		settle()
		game._process(.1)
		var site: int = [1,2,2,2,3,1,3][j]
		assert(s.return_site()==site and s.available(site))
		var price: int = s.cost(site)
		var title := "%s   •   %d brass"%[s.next_goal(),price]
		assert(ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x<=475,title)
		var start: Vector2 = game.screen_point(game.bench_source()).round()
		var end: Vector2 = game.screen_point(game.mount_point(site)).round()
		assert(game.mount_at(end)==site)
		var path: PackedVector2Array = game.hud.first_fit_path()
		assert(path.size()==2 and path[0].direction_to(path[1]).dot(start.direction_to(end))>.999)
		await photo("return-%d"%j)
		if gallery:
			assert(game.hud.pins.has(site))
			if s.bell_routes():
				assert(game.hud.pins.has(1) and game.hud.pins.has(2))
				assert(not game.hud.pins[1].intersects(game.hud.pins[2]))
			assert(not game.hud.pins[site].grow(5).has_point(end))
		if s.bell_routes():
			button(start,true)
			move(end)
			game._process(0.)
			assert(game.bell_via==site)
			var bell: Vector2 = game.bell_target()
			assert(bell.is_finite(),str([j,end,game.screen_point(game.mount_point(3)),start]))
			await photo("bell-route-%d"%j)
			move(bell)
			game._process(0.)
			assert(game.bell_drop(bell))
			await photo("bell-drop-%d"%j)
			button(bell,false)
			assert(s.bell_chain==site and s.workshop_order==site)
			game.uncouple()
			assert(not s.bell_chain and s.bell_routes())
			button(start,true)
			var mill: Vector2 = game.bell_mill_grip()
			assert(mill.is_finite())
			move(mill)
			assert(game.bell_mill and not game.bell_via)
			await photo("bell-mill-%d"%j)
			move(end)
			move(bell)
			assert(game.bell_drop(bell))
			await photo("bell-mill-drop-%d"%j)
			button(bell,false)
			assert(s.bell_after_mill==site and s.workshop_order==0)
			game.uncouple()
			assert(not s.bell_after_mill and s.bell_routes())
		for paid in [false,true]:
			if paid: s.brass = price
			button(start,true)
			assert(game.placing)
			move(start.lerp(end,.32).round())
			game._process(0.)
			if not paid and j==1: await photo("return-carry")
			move(end)
			game._process(0.)
			if not paid and j in [1,4]: await photo("return-fit-%d"%j)
			button(end,false)
			assert(not s.bell_chain and s.return_site()==-1)
			if paid: assert(s.jobs.has(site))
			else:
				assert(s.workshop_order==site)
				s.cancel_order()
				assert(s.return_site()==site)
		if j==2:
			s.projects[1] = 1
			s.jobs.clear()
			assert(s.return_site()==-1)
	await run_bell_link()
	game.free()

func run_bell_link():
	var s = preload("res://kingdom.gd").new()
	game.state = s
	s.muted = true
	s.levels = [3,2,1,0]
	s.projects = [3,3,0,0,0]
	s.brass = 9000.
	game.island.populate(s)
	game.fly_to(0)
	settle()
	var start: Vector2 = game.screen_point(game.bench_source())
	var fresh = s.simulation_copy()
	button(start,true)
	move(game.bell_mill_grip())
	move(game.screen_point(game.mount_point(1)))
	var target: Vector2 = game.bell_target()
	move(target)
	button(target,false)
	assert(s.bell_after_mill==1 and s.jobs.has(0))
	game._process(s.simulation_copy().workshop_elapsed(0).y+.05)
	assert(s.levels[0]==4 and s.jobs.has(1) and s.bell_chain==1 and game.island.rising.has(1))
	await photo("bell-mill-handoff")
	game.uncouple()
	game._process(s.simulation_copy().workshop_elapsed(1).y+.02)
	assert(s.levels[1]==3 and s.bell_routes())
	s = fresh
	game.state = s
	game.island.populate(s)
	game.fly_to(0)
	settle()
	for site in [1,2]:
		button(start,true)
		move(game.screen_point(game.mount_point(site)))
		var bell: Vector2 = game.bell_target()
		assert(bell.is_finite())
		move(bell)
		var cash: float = s.brass
		var price: int = s.cost(site)
		button(bell,false)
		assert(s.bell_chain==site and s.jobs.has(site) and s.brass==cash-price)
		if site==1:
			game.uncouple()
			assert(not s.bell_chain and s.jobs.has(1))
			game._process(s.simulation_copy().workshop_elapsed(1).y+.02)
			assert(s.bell_routes() and s.levels[1]==3)
	game._process(s.simulation_copy().workshop_elapsed(2).y+.1)
	assert(s.jobs.has(2) and s.levels[2]==2 and s.bell_chain==2 and game.island.rising.has(2))
	await photo("bell-second")
	game._process(s.simulation_copy().workshop_elapsed(2).y+.1)
	assert(s.levels[2]==3 and not s.bell_chain and s.jobs.has(3))
	await photo("bell-start")
	game._process(s.simulation_copy().workshop_elapsed(3).y+.1)
	assert(s.levels[3] and s.region_open(3) and s.region_open(4))
	await photo("bell-open")

func check_meridian_times():
	var count := 0
	for step in [1,3]:
		for mill in [2,3,5]:
			for reserve in [0.,.5,12.]:
				for paid in [0.,.35]:
					var s = preload("res://kingdom.gd").new()
					s.levels = [mill,2,3,1]
					s.projects = [3,3,4,4,step]
					s.brass = 100000
					s.reserve = reserve
					s.prepared[4] = paid*s.LIFTS[4][step][0]
					s.speed = s.steady_speed(false)
					assert(s.can_pair_cam(5))
					var comparison = s.compare_pairs(5)
					for shift in 2:
						for slot in [1,2]:
							var path = comparison.paths[shift][slot-1]
							var actual = s.simulation_copy()
							actual.shift(bool(shift))
							assert(actual.invest(5,step,slot) and actual.toggle_cam(5))
							if is_finite(path.change_finish):
								actual.advance(path.change_finish-.001)
								assert(actual.jobs.has(8) and actual.couplings[4]==3-slot)
								actual.advance(.002)
								assert(actual.projects[4]==step+1)
							else:
								actual.advance(28800.)
								assert(actual.jobs.has(8) and actual.overloaded())
							count += 1
	print("Two-stage Meridian forecasts ",count)

func meridian_cam():
	check_meridian_times()
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,1]
	s.couplings = [1,1,1,1,1]
	s.brass = 200000
	game.island.populate(s)
	game.act("home")
	game.fly_to(5)
	settle()
	game._process(1)
	for step in [1,3]:
		if step==3:
			s.projects[4] = 3
			game.island.populate(s)
			s.shift(true)
			game._process(.1)
		await photo("cam-ready"+str(step))
		var line = game.island.districts.lines[5]
		var a: Vector2 = game.screen_point(line.wheels[0 if step==1 else 1][0].global_position)
		var b: Vector2 = game.screen_point(line.wheels[1 if step==1 else 0][0].global_position)
		var cash: float = s.brass
		var slot := 1 if step==1 else 2
		var cost: int = s.PROJECT_COSTS[4][step]
		s.brass = cost-1
		button(a,true)
		move(b)
		s.brass = cash
		assert(not game.cam_drop(b))
		button(b,false)
		assert(s.jobs.is_empty())
		button(b,true)
		move(a)
		await photo("cam-reverse"+str(step))
		assert(game.cam_drop(a))
		if step==3: assert(is_inf(game.hud.lift_paths[0][0].change_finish))
		var outside := Vector2(639,177)
		move(outside)
		button(outside,false)
		assert(s.jobs.is_empty() and s.brass==cash)
		button(a,true)
		move(b)
		await photo("cam-fit"+str(step))
		assert(game.cam_drop(b) and game.spare_pair==slot)
		var path = game.hud.lift_paths[0][slot-1]
		var time: float = path.change_finish
		assert(is_finite(time) and time<path.finish)
		print("Meridian ",step," fixed ",path.finish," with shift ",time)
		if step==3:
			var faster: float = game.hud.lift_paths[1][slot-1].change_finish
			var key := InputEventKey.new()
			key.keycode = KEY_X
			key.pressed = true
			game._input(key)
			game._process(0.)
			await photo("cam-torque")
			assert(not s.drive and game.cam_drop(b) and faster<time)
			game.hud.lift_times(s,5)
			path = game.hud.lift_paths[0][slot-1]
			time = path.change_finish
			assert(absf(time-faster)<.001)
		button(b,false)
		assert(s.brass==cash-cost and s.couplings[4]==slot and s.cam_slot(5)==3-slot)
		var offline = s.simulation_copy()
		offline.advance_offline(time-.001)
		assert(offline.jobs.has(8) and offline.couplings[4]==3-slot)
		offline.advance_offline(.002)
		assert(offline.projects[4]==step+1)
		game._process(path.seconds-.001)
		assert(s.couplings[4]==slot and s.phase_index(8)==0)
		var angle: float = s.shafts[4]
		game._process(.002)
		assert(s.couplings[4]==3-slot and not s.cam_slot(5) and s.phase_index(8)==1)
		assert(absf(s.shafts[4]-angle)<.05)
		await photo("cam-fired"+str(step))
		game._process(time-path.seconds-.002)
		assert(s.jobs.has(8))
		game._process(.002)
		assert(s.projects[4]==step+1)
	game.free()

func run():
	if gallery: DirAccess.make_dir_recursive_absolute(gallery)
	if OS.get_cmdline_user_args().is_empty() or "--meridian" in OS.get_cmdline_user_args():
		await meridian_cam()
	if "--meridian" in OS.get_cmdline_user_args():
		print("PASS: Meridian")
		quit()
		return
	if OS.get_cmdline_user_args().is_empty() or "--returns" in OS.get_cmdline_user_args():
		await check_returns()
	if "--returns" in OS.get_cmdline_user_args():
		print("PASS: returns")
		quit()
		return
	if OS.get_cmdline_user_args().is_empty() or "--terraces" in OS.get_cmdline_user_args():
		await check_terraces()
		await check_sunwheel_rim()
	if "--terraces" in OS.get_cmdline_user_args():
		print("PASS: terraces")
		quit()
		return
	if OS.get_cmdline_user_args().is_empty() or "--purchases" in OS.get_cmdline_user_args():
		await roller_choice()
	if "--purchases" in OS.get_cmdline_user_args():
		print("PASS: purchases")
		quit()
		return
	await check_shift_cue(false,true)
	if "--cam" in OS.get_cmdline_user_args():
		await check_shift_cue(false)
		await check_shift_cue(true)
		print("PASS: cam")
		quit()
		return
	await check_window(5,true)
	if "--running" in OS.get_cmdline_user_args():
		print("PASS: running")
		quit()
		return
	await check_window(1)
	await check_window(5)
	if "--windows" in OS.get_cmdline_user_args():
		print("PASS: windows")
		quit()
		return
	await check_crossing()
	await check_plan()
	await check_shift_cue()
	await check_shift_cue(true)
	await check_boost(false)
	await check_boost(true)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	compare()
	check_next_purchase()
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [0,0,0,0,0]
	s.brass = 90000
	game.island.populate(s)
	game.act("home")
	game._process(3)
	for site in range(1,6):
		if site==5:
			s.projects[2] = 4
			s.projects[3] = 4
			game.island.populate(s)
		game.fly_to(site)
		settle()
		game._process(0.1)
		var line = game.island.districts.lines[site]
		var hub: Vector2 = game.screen_point(line.origin)
		var left: Vector2 = game.screen_point(line.ports[0])
		var right: Vector2 = game.screen_point(line.ports[1])
		var funds: float = s.brass
		assert(game.hud.world_hit(left)=="pair" and game.hud.world_hit(right)=="pair")
		check_pair_projection(line)
		check_pair_edges(site,line)
		check_hub_pull(line,hub)
		button(left,true)
		assert(game.spare_pair==1)
		button(left,false)
		assert(not s.jobs.has(site+3) and game.region==site)
		button(left,true)
		move(Vector2(700,310))
		button(Vector2(700,310),false)
		assert(not s.jobs.has(site+3) and s.brass==funds)
		button(left,true)
		move(left.lerp(hub,0.38))
		game._process(0)
		var halfway: float = line.shafts[0].position.z
		var gap: float = line.drums[0].global_position.distance_to(line.plates[0].global_position)
		assert(gap>0.018 and gap<line.RETURN_GAP)
		assert(halfway>-line.GAP and halfway<-0.035)
		var still: float = line.wheels[0][0].rotation.y
		if site==1: await photo("grab")
		move(hub)
		game._process(0)
		var almost: float = line.drums[0].global_position.distance_to(line.plates[0].global_position)
		assert(almost<gap and almost>0.0179)
		assert(line.shafts[0].position.z>halfway and line.shafts[0].position.z<0)
		assert(line.wheels[0][0].rotation.y==still)
		if site==1: await photo("price")
		assert(s.brass==funds and not s.jobs.has(site+3))
		button(hub,false)
		assert(s.jobs.has(site+3) and s.couplings[site-1]==1)
		game._process(0.5)
		assert(line.shafts[0].position.z==0)
		button(right,true)
		move(hub)
		if site==1: await photo("shift")
		assert(s.couplings[site-1]==1)
		button(hub,false)
		assert(s.couplings[site-1]==2)
		game._process(0.25)
		if site==1: await photo("running")
		button(left,true)
		move(hub)
		game._process(100)
		assert(not game.connected_drag and not game.spare_pair)
		button(hub,false)
		assert(s.projects[site-1]==1 and not s.jobs.has(site+3))
	s.projects[4] = 3
	s.shift(true)
	s.reserve = 0
	game.island.populate(s)
	game.fly_to(5)
	settle()
	game._process(0.1)
	var forecast = s.compare_pairs(5)
	print("Meridian ",forecast.times," next stall ",forecast.next_stall)
	assert(is_finite(forecast.times.y) and forecast.next_stall==[false,true])
	await photo("warning")
	assert(s.invest(5,3,1))
	game.island.sync_sections(s)
	game._process(0.01)
	var active = s.compare_pairs(5).paths[0][0]
	assert(is_finite(active.finish) and is_inf(active.change_finish))
	await photo("cam-risk")
	game.set_cam()
	assert(s.cam_slot(5)==2 and s.compare_pairs(5).next_stall[0])
	await photo("cam-risk-set")
	assert(s.fit(5,2) and not s.cam_slot(5))
	game.island.sync_sections(s)
	game._process(120)
	assert(s.overloaded() and s.speed==0 and s.phase_index(8)==1)
	assert(is_inf(s.compare_pairs(5).times.y))
	assert(game.hud.torque_slot(s,5)==2)
	await photo("stall")
	await check_restart(5)
	game.uncouple()
	game._process(0.1)
	game.hud.lift_times(s,5)
	var hint: String = game.hud.resume_tip(s,0)
	assert(hint.begins_with("Drag Reduction to the hub   •   X for Torque saves "))
	assert(ThemeDB.fallback_font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=480)
	var finishes := []
	for fast in [true,false]:
		var trial = s.simulation_copy()
		trial.shift(fast)
		assert(trial.fit(5,1))
		var finish: float = game.hud.lift_paths[int(not fast)][0].finish
		trial.advance(finish-0.001)
		assert(trial.jobs.has(8))
		trial.advance(0.002)
		assert(trial.complete(5))
		finishes.append(finish)
	assert(hint.ends_with(game.hud.duration_text(finishes[0]-finishes[1])))
	await photo("paused-stall")
	game.fit_pair(5,2)
	game._process(12)
	assert(s.overloaded() and s.speed==0)
	var bridge = game.island.districts.lines[5]
	var grip: Vector2 = game.screen_point(bridge.ports[0])
	var socket: Vector2 = game.screen_point(bridge.origin)
	var held: float = s.shafts[4]
	assert(game.hud.load_preview(s,5,2).begins_with("Overloaded"))
	assert(game.hud.load_preview(s,5,1).begins_with("Restarts"))
	button(grip,true)
	move(socket)
	game._process(0.5)
	assert(game.spare_pair==1 and s.couplings[4]==2 and s.shafts[4]==held)
	assert(game.hud.torque_slot(s,5)==1)
	await photo("restart-preview")
	button(socket,false)
	game._process(0.1)
	assert(s.couplings[4]==1 and s.shafts[4]>held and s.speed>0)
	print("PASS: clutch pickup, cancel, release and finish while held across five districts")
	game.free()
	quit()
