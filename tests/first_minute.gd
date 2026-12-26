extends "res://tests/crank.gd"
## Play the opening entirely by dragging the marked objects. Use the
## first-fit guides with the HUD live, including its projected pins.

var film := OS.get_environment("OPENING_FILM")
var edge := "--edge" in OS.get_cmdline_user_args()
var mix := "--mix" in OS.get_cmdline_user_args()
var recording := mix or not film.is_empty()
var pointer
var frame := 0
const DT := 1.0/24

func record(p: Vector2, held: bool):
	var prior: float = game.island.deck_pinion.rotation.y
	game._process(DT)
	if game.state.levels[0]:
		assert(absf(angle_difference(game.hud.brass_phase(),-game.island.output_arbor.rotation.y))<.00001)
	if not recording: return
	pointer.show_at(p,held)
	if mix:
		var roll: AudioStreamPlayer = game.race_sound.player
		if not game.state.levels[0]:
			var engaged: bool = game.state.jobs.has(0) and game.state.progress(0)>=game.island.STARTER_DEPLOYED
			assert(roll.playing==engaged)
			if engaged:
				var travel := angle_difference(game.island.deck_pinion.rotation.y,prior)
				assert(absf(roll.pitch_scale-travel*roll.stream.get_length()/(TAU*DT))<0.0001)
		await process_frame
		frame += 1
		return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg(film.path_join("%03d.jpg"%frame),0.96)==OK)
	frame += 1

func approach(p: Vector2):
	if not recording: return
	var from: Vector2 = pointer.position
	for i in 24: await record(from.lerp(p,smoothstep(3,22,i)),false)

func capture(name: String):
	if mix: return
	var folder := OS.get_environment("CAPTURE_DIR")
	if not folder: return
	DirAccess.make_dir_recursive_absolute(folder)
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(folder.path_join(name+".png"))==OK)

func check_cues(count: int):
	var h = game.hud
	var cues: Array = h.bench_cues(game.state)
	assert(cues.size()==count,str([count,cues]))
	for cue in cues:
		var box: Rect2 = cue.rect
		assert(Rect2(20,119,1240,568).encloses(box))
		assert(h.TITLE.get_string_size(cue.text,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x<box.size.x)
		assert(ThemeDB.fallback_font.get_string_size(cue.detail,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x<box.size.x)
		assert(not h.workshop_area.intersects(box))
		if game.state.bench_choice():
			var start: Vector2 = game.screen_point(game.bench_source())
			for site in 2:
				var end: Vector2 = game.screen_point(game.mount_point(site))
				for step in 41: assert(not box.has_point(start.lerp(end,step/40.)))
		for pin in h.pins.values(): assert(not pin.intersects(box))
	if count==2: assert(not cues[0].rect.intersects(cues[1].rect))

func check_projection():
	var visible := 0
	var marked := 0
	var full := 0
	var home := 0
	var drive_views := 0
	for yaw in 16:
		game.yaw = yaw*TAU/16
		for pitch in [0.28,0.7,1.3]:
			game.pitch = pitch
			for size in [4.0,8.1,13.35,28.0]:
				game.zoom = size
				game.update_camera()
				var path: PackedVector2Array = game.hud.first_fit_path()
				if game.state.bench_choice():
					var d = game.hud.production.dies
					if d.can_route(game) and d.drive_clear(game):
						drive_views += 1
						for mode in 2:
							var p: Vector2 = d.drive_hub(game,mode)
							var tag := Rect2(p-d.TAG*.5,d.TAG)
							for site in 2:
								assert(not tag.intersects(d.route_box(game,site)))
								var goal: Vector2 = game.screen_point(game.mount_point(site))
								for collar in 2:
									var a: Vector2 = d.hub(game,collar)
									for step in 25:
										var q := a.lerp(goal,step/24.)
										assert(not tag.has_point(q) and q.distance_to(p)>d.REACH)
					game.placing = true
					game.start = game.screen_point(game.bench_source())
					for site in 2:
						var target: Vector2 = game.screen_point(game.mount_point(site))
						for j in 12: assert(game.trace_socket(game.start.lerp(target,j/12.))!=1-site)
					game.placing = false
				var cues: Array = game.hud.bench_cues(game.state)
				var recovery: String = game.hud.bench_return(game.state)
				if path.is_empty():
					assert(not recovery.is_empty(),str([yaw,pitch,size]))
					home += 1
					assert(cues.is_empty())
					continue
				var missing_press: bool = game.state.bench_choice() and game.hud.fit_path(1,false).is_empty()
				assert(recovery.is_empty()!=missing_press)
				if cues.size()==(2 if game.state.starting() else 1): full += 1
				if cues:
					check_cues(cues.size())
					marked += 1
				var start: Vector2 = game.screen_point(game.bench_source())
				var end: Vector2 = game.screen_point(game.mount_point(0))
				assert(start.direction_to(end).dot(path[0].direction_to(path[1]))>0.999)
				assert(start.distance_to(path[0])>game.pickup_radius())
				# The wall below a roof also accepts a drop. Measure the
				# visible socket itself, independent of that larger hit area.
				assert(((path[1]-end)/game.placement_axes(0)).length()>1)
				assert(path[0].distance_to(path[1])>=29)
				visible += 1
	assert(visible>30 and visible<192)
	print("Bench cues | ",marked," marked views / ",visible," clear paths / 192 cameras")
	print("Opening assistance | %d full, %d partial, %d arrow only, %d recenter"%[full,marked-full,visible-marked,home])
	assert(home+visible==192 and marked>=visible*.75)
	if game.state.bench_choice():
		print("Drive hubs | ",drive_views," views with clear die and socket paths")
		assert(drive_views>0)
	game.reset_view()
	game.update_camera()

func recover(stage: String):
	if recording: return
	var h = game.hud
	var s = game.state
	assert(h.bench_return(s).is_empty())
	var before := [s.brass,s.crank,s.input_angle,s.output_angle,s.planned_job()]
	game.focus += Vector3(10.,0.,-7.)
	game.update_camera()
	var help: String = h.bench_return(s)
	assert("Overview" in help and ThemeDB.fallback_font.get_string_size(help,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<480.)
	await capture(stage+"-lost")
	var home := Vector2(202,744)
	if OS.get_environment("CAPTURE_DIR"): assert(h.target(home)=="home")
	if stage=="03":
		var event := InputEventKey.new()
		event.pressed = true
		event.keycode = KEY_R
		game._input(event)
	elif OS.get_environment("CAPTURE_DIR"):
		button(home,true)
		button(home,false)
	else: game.act("home")
	assert(h.bench_return(s).is_empty())
	assert(before==[s.brass,s.crank,s.input_angle,s.output_angle,s.planned_job()])
	if stage=="01": return
	game.yaw = PI*.5
	game.pitch = 1.3
	game.zoom = 13.35
	game.update_camera()
	await capture(stage+"-vertical")
	if stage!="06":
		check_cues(2 if stage=="03" else 1)
		var notice: Rect2 = h.notice_area()
		if notice.has_area():
			var dest: Vector2 = game.screen_point(game.mount_point(0))
			var extent: Vector2 = game.placement_axes(0)
			assert(not notice.intersects(Rect2(dest-extent,extent*2)))
			for box in h.bench_boxes: assert(not notice.intersects(box))
	game.reset_view()
	game.update_camera()

func place(id: int):
	var start: Vector2 = game.screen_point(game.bench_source())
	var end: Vector2 = game.screen_point(game.mount_point(id))
	var guide: PackedVector2Array = game.hud.first_fit_path()
	if game.state.levels[0]<2:
		assert(guide.size()==2)
		assert(start.distance_to(guide[0])>game.pickup_radius())
		assert(((guide[1]-end)/game.placement_axes(0)).length()>1)
		assert(start.direction_to(end).dot(guide[0].direction_to(guide[1]))>0.999)
	else: assert(guide.is_empty())
	assert(game.hud.target(start)=="driver")
	if not recording and not guide.is_empty():
		var cash: float = game.state.brass
		var miss := Vector2(714,583)
		button(start,true)
		move(miss)
		assert(game.mount_at(miss)<0)
		button(miss,false)
		assert(not game.placing and game.state.brass==cash and game.state.planned_job()<0)
		assert(game.hud.message.contains("gold ring" if game.state.starting() else "Gearmill or Brassworks"))
		game.hud.timer = 0
	await approach(start)
	button(start,true)
	assert(game.placing and game.hud.first_fit_path().is_empty())
	for j in range(1,21):
		var p := start.lerp(end,smoothstep(0,20,j))
		move(p)
		await record(p,true)
		var path: PackedVector2Array = game.hud.first_fit_path(true)
		if not path.is_empty():
			var origin: Vector2 = game.screen_point(game.island.loose.global_position)
			assert(game.mount_at(p)<0 and not guide.is_empty())
			assert(origin.direction_to(end).dot(path[0].direction_to(path[1]))>0.999)
			assert(path[0].distance_to(origin)>495/game.zoom)
			assert(path[1].distance_to(end)>game.drop_radius(0,end-origin))
		if j==6 and not guide.is_empty():
			assert(not path.is_empty())
			await capture("03-carry" if game.state.starting() else "04-carry")
	assert(game.hud.first_fit_path(true).is_empty())
	assert(game.mount_at(end)==id)
	if game.first_roof_fit() and OS.get_environment("CAPTURE_DIR"):
		await capture("04-mill")
		assert(game.hud.opening_pair.price==51 and game.hud.workshop_area.size.y>=239)
		assert(not game.hud.workshop_area.has_point(end))
	if id==1 and not game.state.levels[1] and OS.get_environment("CAPTURE_DIR"):
		await capture("06-drop")
		assert(game.hud.choice_cues.is_empty())
		assert(game.hud.bridge_times.size()==2 and game.hud.workshop_area.size.y>141)
		var prior: Dictionary = game.hud.bridge_times.duplicate()
		var shift := InputEventKey.new()
		shift.keycode = KEY_X
		shift.pressed = true
		var cash: float = game.state.brass
		game._input(shift)
		assert(not game.state.drive and game.placing and game.mount_at(end)==id)
		assert(game.state.brass==cash and game.state.planned_job()<0)
		game._process(DT)
		await capture("06-shift")
		assert(game.hud.bridge_times.size()==2 and game.hud.bridge_times!=prior)
		assert(game.hud.workshop_area.has_area() and not game.hud.workshop_area.has_point(end))
	button(end,false)
	if recording: await approach(Vector2(194,612))
	assert(game.state.jobs.has(id) or game.state.planned_job()==id)
	assert(game.hud.first_fit_path().is_empty())

func check_lift_readings():
	var hud = game.hud
	var s = game.state
	hud.first_lift_seconds(s)
	for slot in 2:
		var sim = s.simulation_copy()
		sim.shift(bool(slot))
		assert(sim.buy(0))
		var start: float = sim.output_angle
		var origin: float = sim.input_angle
		var elapsed := 0.
		for frame in 2400:
			sim.advance(1./240.)
			elapsed += 1./240.
			if sim.levels[0]: break
		assert(sim.levels[0]==1)
		var turns: float = (sim.output_angle-start)/TAU
		var measured := turns*60./elapsed
		assert(absf(sim.output_angle-start-(sim.input_angle-origin)*(1+slot))<.0001)
		assert(absf(measured-hud.prime_rpm[slot])<.02)
		assert(absf(elapsed-hud.prime_times[slot])<.005)
		print("First shaft ",1+slot,":1 | %.2f average rpm | %.2f s"%[measured,elapsed])
	assert(is_equal_approx(hud.prime_torque.x,2.*hud.prime_torque.y))

# Compare each reading with small steps of the real motor, including
# the time to play queued clicks and the momentum lost in a shift.
func check_live_choices(s):
	var hud = game.hud
	hud.workshop_age = INF
	hud.update_workshop_times(s,0,true)
	var times: Array = hud.workshop_rows
	for i in 3:
		var sim = s.simulation_copy()
		if i==1 and not sim.queue_wind():
			assert(times[i].y==-1.)
			continue
		if i==2: sim.shift(not sim.drive)
		var ticks := 0
		while not sim.levels[0] and ticks<2400:
			sim.advance(1./240.)
			ticks += 1
		assert(sim.levels[0] and absf(ticks/240.-times[i].y)<.005)
	print("Live lift | ",s.drive," | queued ",s.queued_winds," | ",times)

func lift_key(code: Key):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	game._input(event)
	event.pressed = false
	game._input(event)

func assist_lift():
	var s = game.state
	var hud = game.hud
	assert(not s.drive and not s.reserve and not s.queued_winds)
	var wound: float = hud.workshop_rows[1].y
	var manual := "--lift-pointer" in OS.get_cmdline_user_args()
	if manual:
		var grip_point: Vector2 = game.screen_point(game.island.handle.to_global(game.island.GRIP))
		hud.mouse = grip_point
		await capture("03-crank-forecast")
		assert(hud.lift_focus==1)
		button(grip_point,true)
		button(grip_point,false)
	else: lift_key(KEY_SPACE)
	assert(s.queued_winds==1 and not s.reserve)
	for j in 8: game._process(DT)
	assert(not s.queued_winds and s.reserve>0.)
	await capture("03-wound")
	hud.update_workshop_times(s,0,true)
	assert(absf(hud.workshop_rows[0].y+8.*DT-wound)<.11)
	var shifted: float = hud.workshop_rows[2].y
	if manual:
		hud.mouse = hud.selector_center()
		await capture("03-gear-forecast")
		assert(hud.lift_focus==2)
		button(hud.mouse,true)
		button(hud.mouse,false)
		hud.mouse = Vector2.ZERO
	else: lift_key(KEY_X)
	assert(s.drive)
	var ticks := 0
	while not s.levels[0] and ticks<240:
		game._process(DT)
		ticks += 1
		if ticks==5:
			await capture("03-speed")
			var lines: Vector4 = s.shaft_lines()
			var rpm: float = s.steady_speed(s.drive)*s.ratio(s.drive)*60/TAU
			assert(hud.shaft_status(lines,s.speed*s.ratio(s.drive),true)=="Settling at "+hud.rpm_text(rpm))
			if manual:
				hud.mouse = hud.selector_center()
				await capture("03-heavier")
				assert(hud.lift_focus==2 and hud.workshop_rows[2].y>hud.workshop_rows[0].y)
				hud.mouse = Vector2.ZERO
	assert(s.levels[0] and absf(ticks*DT-shifted)<DT+.001)
	print("Pointer shift" if manual else "Keyboard shift"," | predicted %.3f s | measured %.3f s"%[shifted,ticks*DT])

func wait_for_level(id: int, level: int):
	for j in 1200:
		await record(Vector2(194,612),false)
		if id==0 and level==1 and not recording and j==48:
			var s = game.state
			for fast in [true,false]:
				var sim = s.simulation_copy()
				sim.shift(fast)
				assert(sim.queue_wind())
				check_live_choices(sim)
				while sim.queue_wind(): pass
				check_live_choices(sim)
			check_live_choices(s)
			await capture("03-drive")
			if OS.get_environment("CAPTURE_DIR"):
				assert(game.hud.workshop_area.size.y>154)
				for rect in game.hud.controls: assert(not game.hud.workshop_area.intersects(rect))
			if "--lift-actions" in OS.get_cmdline_user_args(): await assist_lift()
		if game.state.levels[id]>=level: return
	assert(false,"Opening stalled")

func shift_punch():
	var s = game.state
	var panel = game.hud.production
	var dies = panel.dies
	var target := 0
	var baseline: float = s.simulation_copy().workshop_elapsed(target).y
	for i in 2:
		assert(i==int(s.twin_press))
		var a: Vector2 = dies.hub(game,i)
		var b: Vector2 = dies.hub(game,1-i)
		button(a,true)
		move(b)
		assert(dies.held and dies.aimed(game))
		await capture("05-save-twin" if not i else "05-lift-single")
		panel.forecasts(game,target)
		var k := int(s.drive)+2*(1-i)
		var cash: float = s.brass
		button(b,false)
		assert(i!=int(s.twin_press) and s.brass==cash)
		var trial = s.simulation_copy()
		var times: Vector2 = trial.workshop_elapsed(target)
		assert(absf(panel.times[k]-times.y)<.001 and absf(panel.balances[k]-trial.brass)<.001)
		var replay = s.simulation_copy()
		replay.advance_offline(times.y-.001)
		assert(replay.jobs.has(target))
		replay.advance(.002)
		assert(replay.levels[0]==2 and absf(replay.brass-trial.brass)<.01)
		if not i:
			var wait := 0.
			while s.workshop_order==target and wait<30:
				game._process(DT)
				wait += DT
			assert(s.jobs.has(target) and absf(wait-times.x)<DT+.001)
			await capture("05-funded")
			print("First mill | Single %.2f s | Twin %.2f s | switch at %.2f s"%[baseline,times.y,wait])
		else:
			assert(times.y<panel.times[k+2] and trial.brass<panel.balances[k+2])
			print("Paid mill | Single %.2f s, %.2f brass | Twin %.2f s, %.2f brass"%[times.y,trial.brass,panel.times[k+2],panel.balances[k+2]])

func slide_dies():
	var h = game.hud
	var d = h.production.dies
	var s = game.state
	var city = game.island
	var opening: float = s.brass
	var single: float = s.yield_per_turn()
	assert(not s.twin_press and d.clear_path(game))
	var aborted := false
	for direction in [0,0,1]:
		var a: Vector2 = d.hub(game,direction)
		var b: Vector2 = d.hub(game,1-direction)
		button(a,true)
		assert(d.held,str([a,b,h.hits]))
		move(b)
		assert(d.aimed(game))
		if not direction and not aborted:
			await capture("04-slide")
			lift_key(KEY_ESCAPE)
			button(b,false)
			assert(not s.twin_press and not d.held)
			aborted = true
			continue
		button(b,false)
		assert(not d.held and s.twin_press==(direction==0))
		assert(s.brass==opening and s.bench_choice())
		assert(is_equal_approx(s.yield_per_turn(),single*(1.75 if not direction else 1.)))
		city.tick(.085,s)
		assert(city.die_position>.4 and city.die_position<.6)
		city.tick(.085,s)
		for i in 2:
			var cap = city.die_collars[i]
			assert(is_equal_approx(cap.scale.y,1. if i!=direction else .28))
			assert(cap.global_basis.y.normalized().is_equal_approx(Vector3.UP))
			assert(cap.global_basis.x.is_equal_approx(city.flank_wheels[i].global_basis.x))
		if not direction: await capture("04-engaged")
	# A new press can take over while the player is still holding the collar.
	button(d.hub(game,0),true)
	assert(d.held)
	s.levels[1] = 1
	button(d.hub(game,1),false)
	s.levels[1] = 0
	assert(not d.held and not s.twin_press)
	print("PASS: slide between die collars")

func drive_route(original):
	var panel = game.hud.production
	var d = panel.dies
	var count := 0
	for source in 2:
		for site in 2:
			for mode in 2:
				for paid in [false,true]:
					var s = original.simulation_copy()
					game.state = s
					s.twin_press = source==1
					s.shift(mode==0)
					s.brass = s.cost(site)+5. if paid else 0.
					game.island.tick(.2,s)
					var a: Vector2 = d.hub(game,source)
					var b: Vector2 = d.hub(game,1-source)
					var target: Vector2 = game.screen_point(game.mount_point(site))
					assert(d.drive_clear(game))
					for end in [0,1,2]:
						button(a,true)
						move(b)
						assert(d.opening and d.crossed)
						for step in range(1,16): move(b.lerp(target,step/15.))
						assert(d.drive_pick<0)
						move(d.drive_hub(game,mode))
						assert(d.drive_pick==mode)
						if end==1: move(a)
						elif end==0: lift_key(KEY_ESCAPE)
						button(Vector2(12,378) if end==2 else target,false)
						assert(not d.held and s.drive==(mode==0) and int(s.twin_press)==source)
						assert(s.workshop_order<0 and s.jobs.is_empty())
					button(a,true)
					move(b)
					move(d.drive_hub(game,1-mode))
					if paid:
						lift_key(KEY_X)
						lift_key(KEY_X)
						assert(d.drive_pick==1-mode)
						lift_key(KEY_X)
					else: move(d.drive_hub(game,mode))
					assert(d.drive_pick==mode and s.drive==(mode==0))
					panel.compare_fork(s,d.drive_pick)
					var eta: float = panel.fork_times[1-source][site]
					var output: Vector2 = panel.fork_output[2*(1-source)+site]
					if not paid and not source and not site: await capture("04-gear-%d"%mode)
					move(target)
					if not paid and not source and site: await capture("04-order-%d"%mode)
					var old_shift: int = game.shifts
					var angle: float = s.input_angle
					button(target,false)
					assert(game.shifts==old_shift+1 and s.input_angle==angle)
					assert(int(s.drive)==mode and int(s.twin_press)!=source)
					assert(s.jobs.has(site)==paid and s.brass==(5. if paid else 0.))
					var trial = s.simulation_copy()
					trial.advance(eta-.03)
					assert(trial.jobs.has(site))
					trial.advance(.06)
					assert(trial.levels[site]==original.levels[site]+1)
					assert(is_equal_approx(output.y,trial.base_shaft_capacity()))
					trial.advance(20.)
					assert(absf(output.x-trial.rate())<.001)
					var h = game.hud
					var preview = original.simulation_copy()
					preview.twin_press = s.twin_press
					var reward: String = h.bench_reward(preview,site,s.drive)
					var expected: String = h.amount(trial.branch_rate())+" brass/s" if site else h.amount(trial.base_shaft_capacity())+" N·m"
					assert("→ "+expected in reward,str([reward,expected,output,trial.rate(),trial.branch_rate()]))
					assert(ThemeDB.fallback_font.get_string_size(reward,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<312)
					game.stop_flight()
					game.state = original
					game.island.populate(original)
					count += 1
	game.island.tick(.2,original)
	game.hud.timer = 0.
	print("PASS: ",count," die and drive orders with funding, cancellation and final output")

func route_die(original):
	var panel = game.hud.production
	var d = panel.dies
	var a: Vector2 = d.hub(game,0)
	var b: Vector2 = d.hub(game,1)
	var mill: Vector2 = game.screen_point(game.mount_point(0))
	for cancel in ["direct","miss","escape","back","stale"]:
		var s = original.simulation_copy()
		game.state = s
		button(a,true)
		assert(d.held and d.opening and not d.crossed)
		if cancel!="direct": move(b)
		if cancel=="back": move(a)
		move(mill)
		if cancel=="escape": lift_key(KEY_ESCAPE)
		if cancel=="stale": assert(s.plan_workshop(1))
		button(Vector2(18,350) if cancel=="miss" else mill,false)
		assert(not d.held and not s.twin_press and s.jobs.is_empty())
		assert(s.workshop_order==(1 if cancel=="stale" else -1))
	for source in 2:
		for site in 2:
			for paid in [false,true]:
				var s = original.simulation_copy()
				game.state = s
				s.twin_press = source==1
				game.island.tick(.2,s)
				var cost: float = s.cost(site)
				s.brass = cost+5 if paid else 0.
				var target: Vector2 = game.screen_point(game.mount_point(site))
				button(d.hub(game,source),true)
				move(d.hub(game,1-source))
				move(target)
				assert(d.held and d.destination(game)==site)
				assert(int(s.twin_press)==source and s.bench_choice())
				panel.compare_fork(s)
				var eta: float = panel.fork_times[1-source][site]
				if not source and not paid: await capture("04-route-%d"%site)
				button(target,false)
				assert(not d.held and int(s.twin_press)!=source)
				assert(s.jobs.has(site)==paid and s.brass==(5. if paid else 0.))
				if not paid: assert(s.workshop_order==site)
				var trial = s.simulation_copy()
				trial.advance(eta-.03)
				assert(trial.jobs.has(site))
				trial.advance(.06)
				assert(trial.levels[site]==original.levels[site]+1)
				var result: Vector2 = panel.fork_output[2*(1-source)+site]
				assert(is_equal_approx(result.y,trial.base_shaft_capacity()))
				trial.advance(20.)
				assert(absf(result.x-trial.rate())<.001)
				game.stop_flight()
				game.state = original
				game.island.populate(original)
	game.island.tick(.2,original)
	game.hud.timer = 0.
	print("PASS: continuous die fitting and workshop placement")
	await drive_route(original)

func check_minute(s):
	var h = game.hud
	var origin: Vector2 = game.screen_point(game.bench_source())
	var old: Vector2 = h.mouse
	h.mouse = origin
	await capture("04-minute")
	assert(h.preview_key[0]=="minute" and h.minute_rows.size()==3)
	for rect in h.pins.values(): assert(not h.workshop_area.intersects(rect))
	button(origin,true)
	assert(game.first_roof_fit())
	lift_key(KEY_X)
	await capture("04-minute-shift")
	assert(h.preview_key[0]=="minute" and h.preview_key[1]!=s.drive)
	assert(h.workshop_area.has_area() and not h.workshop_area.has_point(origin))
	for cue in h.choice_cues.values(): assert(not h.workshop_area.intersects(cue.rect))
	lift_key(KEY_ESCAPE)
	button(origin,false)
	h.mouse = old
	assert(s.bench_choice() and not game.placing)
	var count := 0
	for fast in [false,true]:
		for twin in [false,true]:
			for bank in [0,30]:
				var base = s.simulation_copy()
				base.brass = bank
				base.twin_press = twin
				if bank: assert(base.queue_wind())
				var rows: Array = base.bench_minute(fast)
				assert(base.brass==bank and base.bench_choice())
				for i in 3:
					var trial = base.simulation_copy()
					trial.shift(fast)
					if i: assert(trial.buy(i-1,true) or trial.plan_workshop(i-1))
					var finish := 0.
					for tick in 240:
						trial.advance(.25)
						if tick==119: assert(absf(trial.brass-rows[i].y)<.01)
						if i and not finish and trial.levels[i-1]>base.levels[i-1]: finish = (tick+1)*.25
					var row: Vector4 = rows[i]
					assert(absf(trial.brass-row.z)<.01,str([bank,fast,twin,i,row,trial.brass]))
					assert(is_equal_approx(row.w,trial.stall_torque()/trial.ratio(fast)))
					if row.x<=60.: assert(absf(finish-row.x)<.251)
					else: assert(not finish)
					count += 1
				if fast and not bank:
					assert(rows[1].y>rows[0].y and rows[1].y>rows[2].y)
					assert(rows[2].z>rows[1].z and rows[1].w>rows[2].w)
				if not bank: print("Bench | Speed ",fast," | Twin ",twin," | ",rows)
	print("PASS: ",count," one-minute bench forecasts")

func check_output():
	var h = game.hud
	var s = game.state
	assert(absf(angle_difference(h.brass_phase(),-game.island.output_arbor.rotation.y))<.00001)
	assert(is_equal_approx(s.rate(),s.yield_per_turn()*s.speed*s.ratio(s.drive)/TAU))
	var tips: Array = h.brass_tip(s)
	for k in 2:
		assert(ThemeDB.fallback_font.get_string_size(tips[k],HORIZONTAL_ALIGNMENT_LEFT,-1,17 if not k else 14).x<475)
	var copy = s.simulation_copy()
	for fast in [false,true]:
		copy.shift(fast)
		var at: float = copy.output_angle
		var brass: float = copy.brass
		copy.advance(.3)
		var earned: float = (copy.output_angle-at)*copy.yield_per_turn()/TAU
		assert(earned>0 and absf(earned-(copy.brass-brass))<.000001)
	assert("brass per turn" in h.workshop_notice(s,0))
	assert(ThemeDB.fallback_font.get_string_size(h.workshop_notice(s,0),HORIZONTAL_ALIGNMENT_LEFT,-1,17).x<390)
	var pointer_at: Vector2 = h.mouse
	h.mouse = h.BRASS_READOUT.get_center()
	assert(h.brass_hover(s))
	await capture("04-output")
	h.mouse = pointer_at
	if not OS.get_environment("CAPTURE_DIR"): return
	# A die change alters both bids without having to buy either site.
	var start: Vector2 = h.BRASS_READOUT.get_center()
	var cash: float = s.brass
	var focus: Vector3 = game.focus
	var quotes := []
	for i in 2: quotes.append(h.choice_cues[i].output)
	for twin in [true,false]:
		button(start,true)
		move(start+Vector2.DOWN*25)
		assert(h.production.selecting())
		var target: Vector2 = h.production.choice(twin).get_center()
		move(target)
		if twin: await capture("04-dies")
		button(target,false)
		assert(s.twin_press==twin and not h.production.selecting())
		assert(h.message.contains(h.amount(s.yield_per_turn())+" brass per turn"))
		h.mouse = pointer_at
		await capture("04-twin" if twin else "04-single")
		for i in 2:
			assert((h.choice_cues[i].output!=quotes[i])==twin)
		assert(s.brass==cash and game.focus==focus and s.bench_choice())

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = not mix
	if mix:
		game.race_sound.setup(game)
		game.race_sound.level = 1
	if mix and "--score" in OS.get_cmdline_user_args():
		game.chamber.setup(game)
		game.chamber.level = 2
		game.chamber.rest = 0.
		game.chamber.request()
		# Hold the movie clock still until the three stems are ready.
		for attempt in 5000:
			game.chamber.start_if_ready()
			assert(game.chamber.enabled)
			if game.chamber.pending.is_empty(): break
			OS.delay_msec(1)
		assert(game.chamber.players[0].playing)
	game._process(0.1)
	if recording:
		if not mix: DirAccess.make_dir_recursive_absolute(film)
		pointer = preload("res://tests/pointer.gd").new()
		game.hud.add_child(pointer)
		pointer.position = Vector2(250,620)
		await approach(grip(0))
	await recover("01")
	await capture("01-crank")
	if not recording: check_cues(1)
	for click in 6:
		var start: float = click*s.CLICK
		assert(game.hud.first_fit_path().is_empty())
		var off := Vector2.from_angle(click*TAU/6)*10 if edge else Vector2.ZERO
		var press := grip(start)+off
		if edge: press = press.round()
		button(press,true)
		assert(game.winding and game.holding_knob)
		if not recording: check_cues(0)
		for step in range(1,13):
			var p := grip(start+s.CLICK*step/12.0)
			if edge: p = (p+off*(1-step/12.0)).round()
			move(p)
			await record(p,true)
		var stop := grip(start+s.CLICK)
		button(stop.round() if edge else stop,false)
		assert(s.brass==(click+1)*2)
		if recording:
			for j in 3: await record(grip(start+s.CLICK),false)
		if click==1: await capture("02-regrip")
	check_projection()
	await recover("03")
	await capture("03-socket")
	if not recording: check_cues(2)
	if not recording: check_lift_readings()
	await place(0)
	await wait_for_level(0,1)
	game._process(0.1)
	assert(s.rate()>0 and s.brass<s.cost(0))
	check_projection()
	await recover("04")
	await capture("04-roof")
	var first_batch: float = s.yield_per_turn()
	if not recording:
		if OS.get_environment("CAPTURE_DIR"):
			assert(game.hud.choice_cues.size()==2)
			assert("Save 12" in game.hud.choice_cues[1].detail)
			for id in 2:
				var cue: Dictionary = game.hud.choice_cues[id]
				var gain: String = game.hud.amount(s.MILL_TORQUE/s.ratio(s.drive))
				var effect := "Same torque" if id else "+%s N·m"%gain
				assert("brass/s" in cue.output and effect in cue.output)
				assert(ThemeDB.fallback_font.get_string_size(cue.output,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x<cue.rect.size.x-12)
			assert(not game.hud.pins[0].intersects(game.hud.pins[1]))
		await slide_dies()
		await route_die(s)
		await check_output()
		if "--minute" in OS.get_cmdline_user_args(): await check_minute(s)
		if "--spare" in OS.get_cmdline_user_args():
			await replay_pair(s)
			await fit_spare(s)
			quit()
			return
	if "--lift-actions" in OS.get_cmdline_user_args():
		print("PASS: first minute | winding and shift forecasts")
		quit()
		return
	await place(0)
	assert(s.workshop_order==0)
	await capture("05-plan")
	if not recording:
		check_cues(1)
		var center: Vector2 = game.screen_point(game.socket_face(0))
		var radius: Vector2 = Vector2(1,game.view_sine)*game.guide_radius()*.75
		var p := center+Vector2.DOWN*radius
		button(p,true)
		assert(game.seating==0)
		check_cues(0)
		for j in range(1,21):
			p = center+Vector2.from_angle(PI*.5+j*.085)*radius
			move(p)
			game._process(DT)
		button(p,false)
		assert(is_equal_approx(s.seated[0],s.seat_limit(0)))
		await capture("05-head-start")
		check_cues(0)
	if recording:
		for j in 20: await record(pointer.position,false)
		if mix:
			game.race_sound.stop()
			if game.chamber.enabled: game.chamber.silence()
			for j in 4: await process_frame
		print("PASS: opening film through first upgrade plan")
		quit()
		return
	await shift_punch()
	await wait_for_level(0,2)
	game._process(0.1)
	assert(is_equal_approx(2.*first_batch,s.yield_per_turn()))
	assert(s.available(1) and "Brassworks" in game.hud.workshop_notice(s,0))
	await recover("06")
	await capture("06-choice")
	check_cues(0)
	if OS.get_environment("CAPTURE_DIR"):
		await compare_routes(3)
		game.hud.mouse = game.hud.pins[0].get_center()
		await capture("06-hover")
		assert(game.hud.bridge_times.keys()==[1] and game.hud.workshop_area.size.y>141)
		assert(game.hud.workshop_area.has_area())
		for rect in game.hud.pins.values(): assert(not game.hud.workshop_area.intersects(rect))
		var selector: Vector2 = game.hud.selector_center()
		assert(is_same(game.hud.target(selector),"shift"))
		game.hud.mouse = selector
		await capture("06-selector")
		button(selector,true)
		button(selector,false)
		assert(s.drive and not game.placing)
		game._process(DT)
		game.hud.mouse = Vector2.ZERO
	if "--mill-first" in OS.get_cmdline_user_args():
		await place(0)
		await early_fit(0)
		var source: Vector2 = game.screen_point(game.bench_source())
		var dest: Vector2 = game.screen_point(game.mount_point(1))
		button(source,true)
		move(dest)
		button(dest,false)
		assert(s.workshop_order==1 and s.seated[1]>0)
		await wait_for_level(0,3)
		await wait_for_level(1,1)
		assert(s.region_open(1) and s.seated[1]==0)
		await capture("12-open")
		print("PASS: first minute | mill first")
		quit()
		return
	await place(1)
	await early_fit(1)
	await wait_for_level(1,1)
	await capture("07-brassworks")
	await teach_press()
	if OS.get_environment("CAPTURE_DIR"):
		await compare_routes(2)
		var expected: Vector3 = game.hud.route_rewards[1]
		await place(1)
		await capture("12-press")
		await wait_for_level(1,2)
		assert(s.region_open(1) and s.levels[0]==2)
		assert(is_equal_approx(expected.y,s.base_shaft_capacity()) and is_equal_approx(expected.z,s.branch_rate()))
		assert(game.bridge_connecting())
		for j in 1200:
			game._process(DT)
			if not game.bridge_connecting(): break
			if game.hud.bridge_percent(s,1)>=75:
				await capture("13-bridge")
				break
		assert(game.bridge_connecting() and game.hud.bridge_percent(s,1)>=75)
		for j in 400:
			game._process(DT)
			if not game.bridge_connecting(): break
		assert(not game.bridge_connecting() and game.region==1)
		await capture("14-sunwheel")
	print("PASS: first minute | six crank grips, first socket, roof plan and Brassworks")
	quit()

func compare_routes(count: int):
	var hud = game.hud
	var s = game.state
	var source: Vector2 = game.screen_point(game.bench_source())
	var original: float = s.brass
	hud.mouse = Vector2.ZERO
	await capture("idle-%d"%count)
	assert(not hud.workshop_area.has_area() and hud.choice_cues.size()==2)
	var labels := {}
	for i in 2:
		var cue: Dictionary = hud.choice_cues[i]
		assert(cue.rect==hud.pins[i] and hud.target(cue.rect.get_center())==i)
		assert(cue.text.contains(str(s.cost(i))))
		assert(hud.TITLE.get_string_size(cue.text,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x<cue.rect.size.x-12)
		assert(ThemeDB.fallback_font.get_string_size(cue.detail,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x<cue.rect.size.x-12)
		if count==2:
			assert("brass/s" in cue.output and ("Forge" in cue.output if i else "Stamp" in cue.detail))
			assert(ThemeDB.fallback_font.get_string_size(cue.output,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x<cue.rect.size.x-12)
		labels[i] = cue.rect
	assert(not labels[0].intersects(labels[1]))
	for rect in hud.pins.values(): assert(not hud.workshop_area.intersects(rect))
	hud.mouse = source
	await capture("routes-%d"%count)
	assert(hud.onward_times.size()==count)
	for quote in hud.onward_times: assert(quote.is_finite() and quote.y>quote.x and quote.x>0)
	assert(hud.route_times.size()==count and hud.workshop_area.has_area() and hud.route_rewards==s.sunwheel_outcomes())
	for rect in hud.pins.values(): assert(not hud.workshop_area.intersects(rect))
	var times: Array = hud.route_times.duplicate()
	button(source,true)
	assert(hud.pins.is_empty()) # Input may continue before the next draw.
	await capture("carry-%d"%count)
	assert(game.placing and not hud.workshop_area.has_area() and hud.route_times==times)
	assert(hud.choice_cues.size()==2 and not hud.pins.has(0) and not hud.pins.has(1))
	for i in 2: assert(hud.choice_cues[i].rect==labels[i])
	button(source,false)
	assert(s.brass==original and s.planned_job()<0 and s.jobs.is_empty())
	hud.mouse = Vector2.ZERO
	hud.queue_redraw()
	await RenderingServer.frame_post_draw

func early_fit(first: int):
	var second := 1-first
	var s = game.state
	for j in 1000:
		if s.jobs.has(first): break
		assert(s.sunwheel_partner()<0)
		game._process(DT)
	assert(s.sunwheel_partner()==second and game.offer_driver())
	for i in 24: game._process(DT)
	var source: Vector2 = game.screen_point(game.bench_source())
	var dest: Vector2 = game.screen_point(game.mount_point(second))
	var path: PackedVector2Array = game.hud.first_fit_path()
	assert(path.size()==2 and path[0].direction_to(path[1]).dot(source.direction_to(dest))>.999)
	await capture("08-handoff")
	button(source,true)
	assert(game.placing)
	for i in range(1,17):
		move(source.lerp(dest,i/16.))
		game._process(DT)
		if i==4: await capture("09-cross")
	button(dest,false)
	assert(s.workshop_order==second and s.jobs.has(first) and not game.offer_driver())
	game._process(DT)
	await capture("10-fitted")
	var center: Vector2 = game.screen_point(game.socket_face(second))
	var radius: Vector2 = Vector2(1,game.view_sine)*game.guide_radius()*.65
	var grip := center+Vector2.RIGHT*radius
	button(grip,true)
	assert(game.seating==second)
	for j in range(1,11):
		grip = center+Vector2.from_angle(j*.09)*radius
		move(grip)
		game._process(DT)
	button(grip,false)
	var seated: float = s.seated[second]
	print("Sunwheel handoff | seated ",seated," during ",s.NAMES[first]," at ",s.progress(first))
	assert(seated>0 and s.jobs.has(first))
	await capture("11-turn")
	if OS.get_environment("CAPTURE_DIR"):
		var cancel: Vector2 = game.hud.pins["cancel_plan"].get_center()
		button(cancel,true)
		button(cancel,false)
	else: game.uncouple()
	assert(s.workshop_order<0 and s.seated[second]==seated and s.sunwheel_partner()==second)

	# Refit after cancellation. Both trials start at the same shaft
	# angle and balance. Only the retained spindle work differs.
	var fitted = s.simulation_copy()
	var idle = s.simulation_copy()
	idle.seated[second] = 0.
	assert(fitted.plan_workshop(second) and idle.plan_workshop(second))
	var lead := 0.
	for i in 4500:
		if idle.region_open(1): break
		if fitted.region_open(1): lead += .01
		fitted.advance(.01)
		idle.advance(.01)
	assert(idle.region_open(1) and fitted.region_open(1) and lead>0)
	print("Retained work opened Sunwheel %.2f s sooner"%lead)

# Start a press before touching the roof. Reuse the real pickup and
# placement path for both ranks. Neither release should shift the drive.
func fit_spare(s):
	for rank in [1,2]:
		var start: Vector2 = game.screen_point(game.bench_source())
		var end: Vector2 = game.screen_point(game.mount_point(1))
		var fast: bool = s.drive
		var price: int = s.cost(1)
		assert(s.bench_choice() and not s.region_open(1))
		assert(game.mount_at(end)==1 and game.hud.target(start)=="driver")
		button(start,true)
		assert(game.placing)
		for j in range(1,21):
			var p := start.lerp(end,j/20.)
			move(p)
			await record(p,true)
			assert(not game.fit_shift)
		await capture("press-drop-%d"%rank)
		if OS.get_environment("CAPTURE_DIR"):
			assert(game.hud.preview_key[0]==1)
			if rank==1:
				assert(game.hud.opening_pair.price==39 and game.hud.workshop_area.size.y>=239)
				assert(not game.hud.workshop_area.has_point(end))
		button(end,false)
		assert(s.drive==fast and s.workshop_order==1 and s.order_price()==price)
		if rank==1: assert(price==26 and s.spare_reserved)
		await capture("press-plan-%d"%rank)
		await wait_for_level(1,rank)
		game._process(.2)
		assert(s.levels[0]==1 and not s.spare_reserved)
		await capture("press-built-%d"%rank)
		if rank==1:
			await swap_before_drop(s)
			var mill: Vector2 = game.screen_point(game.mount_point(0))
			button(start,true)
			move(mill)
			await capture("expand-mill")
			button(Vector2(80,150),false)
			assert(s.bench_choice())
			await teach_press()
	assert(s.region_open(1) and s.available(0))
	print("PASS: spare gear opens Sunwheel with one mill and two presses")

func reorder_pair(original,first: int):
	var upgrade: bool = original.levels[1]==1
	var h = game.hud
	var next := 1-first
	var s = original.simulation_copy()
	game.state = s
	assert(s.seat(first,.2)>0.)
	var before: Array = s.seated.duplicate()
	var a: Vector2 = h.pins.cancel_second.get_center()
	var b: Vector2 = h.pins.cancel_plan.get_center()
	button(a,true)
	move(b)
	lift_key(KEY_ESCAPE)
	button(b,false)
	assert(game.opening_pick<0 and s.workshop_order==first and s.opening_next==next)
	button(a,true)
	move(b)
	assert(game.opening_pick==next)
	await capture(("expand-swap-" if upgrade else "pair-swap-")+"%d"%first)
	assert(s.workshop_order==first and s.opening_next==next)
	var times: Vector2 = h.swap_times
	button(b,false)
	assert(s.workshop_order==next and s.opening_next==first and s.spare_reserved==(bool(next) and not upgrade))
	assert(s.brass==0 and s.seated==before)
	for order in 2:
		var trial = s.simulation_copy()
		if not order: assert(trial.reorder_opening(first))
		trial.advance_offline(times[order]-.03)
		assert(trial.jobs.has(first if order else next))
		trial.advance_offline(.06)
		assert(trial.levels==[2,1+int(upgrade),0,0] and trial.spring_unlocked()==(first==order and not upgrade))
		assert(not trial.reorder_opening(first))
	print("Opening exchange | ",first," first | ",times)
	# A payment while dragging must lock the order without cancelling it.
	game.state = original.simulation_copy()
	button(a,true)
	move(b)
	game.state.advance_offline(original.simulation_copy().workshop_elapsed(first).x+.1)
	button(b,false)
	assert(game.state.jobs.has(first) and game.state.opening_next==next)
	game.state = original
	await capture(("expand-restored-" if upgrade else "pair-restored-")+"%d"%first)

func swap_before_drop(original):
	var start: Vector2 = game.screen_point(game.bench_source())
	var cases := 0
	var upgrade: bool = original.levels[1]==1
	for first in 2:
		var a: Vector2 = game.screen_point(game.mount_point(1-first))
		var b: Vector2 = game.screen_point(game.mount_point(first))
		for bank in [0,150 if upgrade else 100]:
			for shift in [false,true]:
				var s = original.simulation_copy()
				game.state = s
				s.brass = bank
				var fast: bool = s.drive!=shift
				var cost: int = s.cost(first)
				var alternative := {}
				var quote: Vector4 = s.bench_orders(fast,alternative)[first]
				if upgrade and not first:
					assert(alternative.mill_cost==40)
					var mills = s.simulation_copy()
					mills.shift(fast)
					assert(mills.buy(0,true) or mills.plan_workshop(0))
					mills.advance(quote.x+.001)
					assert(mills.levels[0]==2 and not mills.jobs and not mills.region_open(1))
					assert(mills.buy(0,true) or mills.plan_workshop(0))
					mills.advance(alternative.mill_times[int(fast)]-quote.x-.01)
					assert(mills.jobs.has(0))
					mills.advance(.02)
					assert(mills.region_open(1) and mills.levels==[3,1,0,0])
					print("Mill twice | fast ",fast," | bank ",bank," | Sunwheel ",alternative.mill_times[int(fast)])
				assert(s.brass==bank and s.bench_choice() and s.drive==original.drive)
				button(start,true)
				move(a)
				lift_key(KEY_Q)
				assert(not game.reverse_opening)
				move(b)
				lift_key(KEY_Q)
				assert(game.opening_first(b)==first)
				move(a)
				assert(not game.reverse_opening and game.opening_first(a)<0)
				move(b)
				for press in 3:
					lift_key(KEY_Q)
					assert(game.opening_first(b)==(first if press!=1 else 1-first))
				if shift: lift_key(KEY_X)
				assert(game.fit_shift==shift and game.opening_first(b)==first)
				if not bank and OS.get_environment("CAPTURE_DIR"):
					await capture(("expand-" if upgrade else "swap-")+"%d-%d"%[first,int(shift)])
					var h = game.hud
					assert(h.preview_key[0]=="orders" and h.preview_key[1]==fast)
					assert(not h.workshop_area.has_point(b) and h.order_rows[first].is_equal_approx(quote))
				button(b,false)
				assert(not game.reverse_opening and s.drive==fast and s.opening_next==1-first)
				assert(s.brass==maxi(0,bank-cost))
				var replay = s.simulation_copy()
				if upgrade:
					assert(not s.spare_reserved and s.opening_price(first)==117)
					var cfg := ConfigFile.new()
					for k in s.SAVE_KEYS: cfg.set_value("town",k,replay.get(k))
					replay = s.get_script().new()
					replay.restore_config(cfg,0.)
					assert(replay.opening_next==1-first)
					if not bank:
						assert(replay.reorder_opening(1-first) and not replay.spare_reserved)
						assert(replay.reorder_opening(first) and not replay.spare_reserved)
					else: assert(not replay.can_reorder_opening(1-first))
				replay.advance_offline(quote.x-.005)
				assert(replay.jobs.has(first))
				replay.advance_offline(.01)
				assert(replay.opening_next<0 and not replay.jobs.has(first))
				if upgrade:
					assert(replay.region_open(1)==(first==1))
					assert(replay.stall_torque()==original.stall_torque()+(s.MILL_TORQUE if first==0 else 0.))
				replay.advance_offline(quote.y-quote.x-.01)
				assert(replay.jobs.has(1-first))
				replay.advance_offline(.01)
				assert(replay.levels==[2,1+int(upgrade),0,0] and replay.spring_unlocked()==(first==0 and not upgrade))
				assert(is_equal_approx(replay.stall_torque()/replay.ratio(fast),quote.w))
				for tick in 240: s.advance(.25)
				assert(absf(s.brass-quote.z)<.01,str([first,shift,bank,quote,s.brass]))
				if upgrade and not bank and not shift and OS.get_environment("CAPTURE_DIR"):
					game.state = original.simulation_copy()
					game.state.brass = 0.
					assert(game.state.plan_workshop(first))
					game.state.opening_next = 1-first
					await capture("expand-plan-%d"%first)
					await reorder_pair(game.state,first)
					var cancel: Vector2 = game.hud.pins.cancel_second.get_center()
					button(cancel,true)
					button(cancel,false)
					assert(game.state.opening_next<0 and game.state.workshop_order==first)
				game.state = original
				game.island.populate(original)
				game.hud.timer = 0.
				game.update_camera()
				cases += 1
	print("PASS: ",cases," reversed workshop orders with actual handoff, Burst and brass")

func replay_pair(original):
	await swap_before_drop(original)
	var start: Vector2 = game.screen_point(game.bench_source())
	for first in 2:
		var next := 1-first
		var a: Vector2 = game.screen_point(game.mount_point(first))
		var b: Vector2 = game.screen_point(game.mount_point(next))
		for bank in [0,100]:
			var s = original.simulation_copy()
			game.state = s
			s.brass = bank
			var cash: int = s.cost(first)
			var quote := {}
			var times: Array = s.workshop_preview(first,{},null,quote)
			assert(quote.price==(39 if first else 51))
			button(start,true)
			move(a)
			assert(game.first_socket==first)
			move(b)
			assert(game.opening_drop(b))
			lift_key(KEY_Q)
			assert(game.opening_first(b)==next)
			lift_key(KEY_ESCAPE)
			assert(not game.reverse_opening)
			button(b,false)
			assert(s.brass==bank and s.bench_choice() and s.opening_next<0)
			button(start,true)
			move(a)
			if not bank: await capture("pair-first-%d"%first)
			for j in range(1,11): move(a.lerp(b,j*.1))
			if not bank: await capture("pair-drop-%d"%first)
			assert(game.opening_drop(b) and not game.fit_shift)
			button(b,false)
			assert(s.opening_next==next and s.brass==maxi(0,bank-cash))
			assert(s.jobs.has(first) if bank else s.workshop_order==first)
			var cfg := ConfigFile.new()
			var saved = s.simulation_copy()
			for k in s.SAVE_KEYS: cfg.set_value("town",k,saved.get(k))
			var loaded = s.get_script().new()
			loaded.restore_config(cfg,0.)
			assert(loaded.opening_next==next)
			var total: float = quote.times[int(s.drive)]
			loaded.advance_offline(total-.05)
			assert(loaded.jobs.has(next) and loaded.opening_next<0)
			loaded.advance_offline(.1)
			assert(loaded.levels==[2,1,0,0] and loaded.spring_unlocked()==(first==0))
			if not bank:
				var cancel = s.simulation_copy()
				cancel.cancel_order()
				cancel.advance_offline(50.)
				assert(cancel.bench_choice() and cancel.opening_next<0)
			var live = s.simulation_copy()
			await capture("pair-order-%d-%d"%[first,bank])
			if OS.get_environment("CAPTURE_DIR"):
				assert(game.hud.pins.has("cancel_second"))
				if not bank: await reorder_pair(s,first)
				else: assert(not s.reorder_opening(next))
				var remove: Vector2 = game.hud.pins.cancel_second.get_center()
				button(remove,true)
				button(remove,false)
			else: game.act("cancel_second")
			assert(s.opening_next<0 and s.brass==maxi(0,bank-cash))
			assert(s.jobs.has(first) if bank else s.workshop_order==first)
			game.state = live
			var first_done: float = times[int(s.drive)].y
			game._process(first_done-.05)
			assert(live.jobs.has(first) and live.opening_next==next and not live.jobs.has(next))
			game._process(.1)
			assert(live.opening_next<0 and not live.jobs.has(first))
			assert(live.jobs.has(next) if bank else live.workshop_order==next)
			if bank:
				assert(game.island.sites[next] and game.island.rising.has(next))
				await capture("pair-handoff-%d"%first)
			game._process(total-first_done)
			assert(live.jobs.is_empty() and live.levels==[2,1,0,0])
			assert(absf(live.brass-loaded.brass)<.02)
			game.state = original
			game.island.populate(original)
			game.hud.timer = 0.
			game.update_camera()
			await capture("pair-reset")
	print("PASS: both spare routes funded, saved, finished and cancelled")

func teach_press():
	var original = game.state
	var s = original.simulation_copy()
	game.state = s
	var panel = game.hud.production
	var d = panel.dies
	var focus: Vector3 = game.focus
	var a: Vector2 = d.hub(game,0)
	var b: Vector2 = d.hub(game,1)
	var press: Vector2 = d.press_point(game)
	assert(press.is_finite() and not s.press_cam and not s.twin_press)
	button(a,true)
	assert(d.held)
	move(d.press_face(game))
	assert(d.linking(game))
	await capture("auto-link")
	var yaw: float = game.yaw
	var pitch: float = game.pitch
	var screens := 0
	var strips := 0
	for tilt in [.48,.88,1.32]:
		game.pitch = tilt
		for i in 24:
			game.yaw = i*TAU/24
			game.update_camera()
			var spot: Vector2 = d.press_point(game)
			if not spot.is_finite() or not d.clear_path(game): continue
			var box: Rect2 = d.tray(game,spot)
			assert(not box.grow(48).has_point(spot))
			for j in 2: assert(not box.grow(20).has_point(d.hub(game,j)))
			move(spot)
			assert(d.linking(game) and not d.aimed(game))
			var tag: Rect2 = d.press_tag(game,spot)
			if tag.has_area():
				move(tag.get_center())
				assert(d.linking(game) and not d.aimed(game))
				move(spot)
			screens += 1
			if box.size.y<100:
				if not strips: await capture("auto-strip")
				strips += 1
	game.yaw = yaw
	game.pitch = pitch
	game.update_camera()
	print("Auto targets | ",screens," clear views, ",strips," compact")
	assert(screens>15)
	lift_key(KEY_ESCAPE)
	button(press,false)
	assert(not s.press_cam and not d.held)
	assert(s.plan_workshop(1))
	await capture("auto-order")
	button(a,true)
	assert(d.held)
	move(press)
	await capture("auto-quote")
	panel.forecasts(game,1)
	assert(d.linking(game))
	var duration: float = panel.times[4]
	var cash: float = panel.balances[4]
	var before: float = s.brass
	if s.levels[0]==1: press = d.press_tag(game,press).get_center()
	button(press,false)
	assert(not d.held and s.bank_stop()==0 and s.twin_press and s.brass==before)
	assert(game.focus==focus and s.workshop_order==1)
	game.island.tick(.2,s)
	assert(game.island.die_position==1. and game.island.press.extension==1.)
	await capture("auto-saving")
	var trial = s.simulation_copy()
	var times: Vector2 = trial.workshop_elapsed(1)
	assert(absf(duration-times.y)<.001 and absf(cash-trial.brass)<.001)
	s.advance_offline(times.x-.01)
	assert(s.twin_press and s.workshop_order==1)
	button(d.hub(game,1),true)
	assert(d.held)
	s.advance(.02)
	button(d.hub(game,0),false)
	assert(not d.held and s.bank_stop()==0)
	assert(not s.twin_press and s.jobs.has(1))
	game.island.sample_builds(s)
	game.island.tick(.2,s)
	assert(game.island.die_position==0. and game.island.press.extension==0.)
	await capture("auto-lift")
	var end = s.simulation_copy()
	end.advance_offline(duration-times.x-.02)
	assert(end.jobs.has(1) and not end.twin_press)
	end.advance(.02)
	assert(end.levels[1]==2 and end.twin_press and absf(end.brass-cash)<.2)
	button(d.hub(game,0),true)
	assert(d.held)
	move(b)
	button(b,false)
	assert(s.twin_press and not s.press_cam)
	game.state = original
	game.island.populate(original)
	game.island.tick(.2,original)
	await capture("auto-return")
	print("PASS: front gears automate the first press | %.2f s to payment, %.2f s to finish, %.2f brass left"%[times.x,duration,cash])
