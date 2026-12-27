extends "res://tests/rim.gd"
var folder := OS.get_environment("CAPTURE_DIR")
var marker
var film := OS.get_environment("SHIFT_FILM")

func shot(id: String, p: Vector2):
	if not folder: return
	marker.show_at(p,game.placing)
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	assert(frame.save_png(folder.path_join(id+".png"))==OK)
	if id.begins_with("gearbox-"): check_cursor(frame)

# In a light workshop the horizontal axis reaches free speed. Find
# the white cursor independently of the torque curves and check its RPM.
func check_cursor(frame: Image):
	var area: Rect2 = game.hud.workshop_area
	var scale := root.get_final_transform()
	var left: int = roundi((scale*Vector2(area.position.x+22,0)).x)
	var top: int = roundi((scale*Vector2(0,269)).y)
	var width := roundi(300.*scale.x.x)
	var height := roundi(78.*scale.y.y)
	var strongest := 0
	var marker_x := -1
	for x in range(left,left+width):
		var light := 0
		for y in range(top,top+height):
			var color := frame.get_pixel(x,y)
			if minf(color.r,minf(color.g,color.b))>.45: light += 1
		if light>strongest:
			strongest = light
			marker_x = x
	var s = game.state
	var expected: float = left+width*s.speed/(s.FREE_SPEED*s.spring_multiplier())
	assert(strongest>height*.60 and absf(marker_x-expected)<2.,str([marker_x,expected,strongest]))
	print("Shaft cursor | ",marker_x," px | expected ",expected)

func sample(index: int, p: Vector2):
	game._process(1./24.)
	if not film: return
	marker.show_at(p,game.placing)
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg(film.path_join("%03d.jpg"%index),.97)==OK)

func shift_key():
	var event := InputEventKey.new()
	event.keycode = KEY_X
	event.pressed = true
	game._input(event)

func straight_throws():
	var old := Vector3(game.zoom,game.pitch,game.yaw)
	var count := 0
	var enabled := 0
	for zoom in [6.5,8.1,14.,32.]:
		game.zoom = zoom
		for pitch in [.28,.55,.86,1.4]:
			game.pitch = pitch
			for bearing in 24:
				game.yaw = TAU*bearing/24
				game.update_camera()
				var source: Vector2 = game.screen_point(game.bench_source())
				var socket: Vector2 = game.screen_point(game.mount_point(0))
				var axes: Vector2 = game.placement_axes(0)+Vector2.ONE
				var wall: Vector2 = game.screen_point(game.state.PLOTS[0]+Vector3.UP*1.1)
				for grip in 8:
					game.start = source+Vector2.from_angle(grip*TAU/8)*(game.pickup_radius()-1)
					game.placing = true
					if game.fit_shift_radius()>0: enabled += 1
					for k in 16:
						game.pointer = game.start
						game.update_drag(socket+Vector2.from_angle(k*TAU/16)*axes)
						assert(not game.fit_shift)
						count += 1
						if not game.state.starting():
							game.pointer = game.start
							game.update_drag(wall+Vector2.from_angle(k*TAU/16)*game.bearing_radius())
							assert(not game.fit_shift)
							count += 1
							game.pointer = game.start
							var press: Vector2 = game.screen_point(game.mount_point(1))
							game.update_drag(press+Vector2.from_angle(k*TAU/16)*(game.placement_axes(1)+Vector2.ONE))
							assert(not game.fit_shift)
							count += 1
							if game.sunwheel_fit():
								game.pointer = game.start
								var body: Vector2 = game.screen_point(game.state.PLOTS[1]+Vector3.UP*1.1)
								game.update_drag(body+Vector2.from_angle(k*TAU/16)*game.bearing_radius())
								assert(not game.fit_shift)
								count += 1
					game.abort_drag()
	assert(enabled>0 and enabled<3072)
	print("Straight throws ",count," | optional hub available on ",enabled," / 3072 grips")
	game.zoom = old.x
	game.pitch = old.y
	game.yaw = old.z
	game.update_camera()

func check_drive(i: int):
	var pair: Array = game.island.pairs[i]
	var s = game.state
	var teeth: Vector2i = s.PAIRS[i]
	for frame in 24:
		var motor: float = s.input_angle
		var output: float = s.output_angle
		var driver: float = pair[1].rotation.y
		var driven: float = pair[2].rotation.y
		var prior: float = s.speed
		game._process(1./120.)
		var step := angle_difference(driver,pair[1].rotation.y)
		var reverse := angle_difference(driven,pair[2].rotation.y)
		assert(step>0. and reverse<0.)
		assert(absf(step-(s.input_angle-motor))<.00001)
		assert(absf(reverse+s.output_angle-output)<.00001)
		assert(absf(step*teeth.x+reverse*teeth.y)<.0001)
		assert(absf(step*120.-(prior+s.speed)*.5)<.001)

func check_curve(s):
	var lines: Vector4 = s.shaft_lines()
	var r: float = s.ratio(s.drive)
	var output: float = s.speed*r
	var live := lines.x+output*lines.z
	var demand := lines.y+output*lines.w
	var target := maxf(0.,(lines.x-lines.y)/(lines.w-lines.z))
	assert(absf(target-r*s.steady_speed(s.drive))<.00001)
	assert(is_equal_approx(lines.x,s.shaft_capacity(s.drive)))
	var probe = s.simulation_copy()
	probe.advance(.0001)
	var change: float = (probe.speed-s.speed)*r
	if s.speed==0. and live<=demand:
		assert(change==0. and game.hud.shaft_status(lines,0.)=="Stalled")
	else:
		# Reflect motor inertia to the output independently of the HUD.
		var measured: float = change*(s.FLYWHEEL/(r*r)+s.ROTOR)/.0001
		# Sample the mean torque across the step, since viscous drag
		# changes quickly on a loaded drum after the spring runs out.
		var mean := live-demand+.5*change*(lines.z-lines.w)
		assert(absf(measured-mean)<.001,str([measured,mean]))

func jammed_drive():
	var s = preload("res://kingdom.gd").new()
	s.levels = [3,2,3,1]
	s.projects = [3,3,2,3,0]
	s.brass = 100000.
	assert(s.invest(3,2,2))
	s.shift(true)
	s.advance(120.)
	assert(s.overloaded() and s.speed==0.)
	return s

func check_stall():
	var s = jammed_drive()
	check_curve(s)
	s.shift(false)
	assert(not s.overloaded())
	check_curve(s)
	s.advance(.1)
	assert(s.speed>0.)
	check_curve(s)
	s.speed = s.FREE_SPEED*1.15
	check_curve(s)
	print("Shaft balance | stop, restart and overspeed")

func check_drums():
	var s = game.state
	var hud = game.hud
	assert(s.invest(4,3,2))
	game.island.populate(s)
	game._process(0.)
	await shot("shared",hud.selector_center())
	assert(s.jobs.has(6) and s.jobs.has(7))
	for region in [3,4]:
		var name := "visit"+str(region)
		assert(hud.pins.has(name))
		var point: Vector2 = hud.pins[name].get_center()
		assert(hud.target(point)==name)
		hud.mouse = point
		await shot("drum-"+str(region),point)
		var other: int = 7-region
		var load: float = s.holding(s.jobs[other+3].drag)*1.5
		assert(is_equal_approx(s.other_shaft_load(region),load))
		for slot in [1,2]:
			var ratio := 1.5 if slot==2 else 2./3.
			for fast in [false,true]:
				var remaining := maxf(0.,s.shaft_capacity(fast)-load)
				assert(is_equal_approx(s.drum_capacity(region,slot,fast),remaining/ratio))
	assert(s.fit(4,1))
	game._process(.02)
	var travel: Array = s.shafts.duplicate()
	var rpm := Vector2(s.lift_rpm(6),s.lift_rpm(7))
	game._process(.0001)
	for i in 2:
		var measured: float = (s.shafts[2+i]-travel[2+i])*60./(TAU*.0001)
		assert(absf(measured-(rpm[i]+s.lift_rpm(6+i))*.5)<.0001)
	hud.mouse = hud.pins["visit4"].get_center()
	await shot("reduced",hud.mouse)
	assert(s.uncouple(4))
	game._process(0.)
	assert(is_zero_approx(s.other_shaft_load(3)))
	assert(s.lift_rpm(7)==0. and s.drum_capacity(4,0)==0.)
	hud.mouse = hud.pins["visit4"].get_center()
	await shot("open",hud.mouse)
	var p: Vector2 = hud.pins["visit4"].get_center()
	button(p,true)
	button(p,false)
	settle()
	assert(game.region==4 and not game.inspecting and not s.couplings[3])
	print("Drum readout | two loads, clutch release and visit")

func check_clutch():
	var h = game.hud
	var original = game.state
	var tool = h.production.torque
	var old := Vector3(game.zoom,game.pitch,game.yaw)
	var count := 0
	for zoom in [8.,14.,24.]:
		game.zoom = zoom
		for pitch in [.28,.55,.86,1.4]:
			game.pitch = pitch
			for i in 16:
				game.yaw = i*TAU/16
				game.update_camera()
				if not h.clutch_offer(original): continue
				assert(is_same(h.target(h.assist_hub()),"wind"))
				assert(is_same(h.target(h.selector_center()),"shift"))
				assert(not h.on_selector(h.assist_hub()))
				count += 1
	assert(count>0 and count<192)
	print("Clutch clear views ",count," / 192")
	game.zoom = old.x
	game.pitch = old.y
	game.yaw = old.z
	game.update_camera()
	var from: Vector2 = h.selector_center()
	var hub: Vector2 = h.assist_hub()
	var cue: Vector2 = h.hits.lift_torque.get_center()
	for completed in [false,true]:
		var stale = original.simulation_copy()
		game.state = stale
		button(from,true)
		move(hub)
		assert(game.clutch_action)
		if completed: stale.advance(30.)
		else: shift_key()
		button(hub,false)
		assert(not game.clutch_action and not stale.queued_winds and stale.drive==completed)
	for origin in [from,cue]:
		var s = original.simulation_copy()
		game.state = s
		h.timer = 0.
		h.workshop_age = INF
		await shot("clutch-source" if origin==from else "clutch-label",origin)
		var before: int = game.shifts
		button(origin,true)
		assert(game.clutch_action)
		move(from.lerp(hub,.35))
		if origin==from: await shot("clutch-pull",game.pointer)
		move(hub)
		button(hub+Vector2.RIGHT*100,false)
		assert(s.drive and not s.queued_winds and not game.clutch_action)
		await shot("clutch-cancel",from)
		button(origin,true)
		move(hub)
		var cancel := InputEventKey.new()
		cancel.keycode = KEY_ESCAPE
		cancel.pressed = true
		game._input(cancel)
		button(hub,false)
		assert(s.drive and not s.queued_winds and not game.clutch_action)
		button(origin,true)
		move(hub)
		assert(game.clutch_action)
		s.advance(.38)
		h.workshop_age = INF
		await shot("clutch-ready" if origin==from else "clutch-tag",hub)
		var eta: float = tool.finishes[1]
		button(hub,false)
		assert(not s.drive and s.queued_winds>0 and not game.clutch_action)
		assert(game.shifts==before+1)
		s.advance(eta-.01)
		assert(s.jobs.has(1))
		s.advance(.02)
		assert(not s.jobs.has(1))
	game.state = original
	h.workshop_age = INF
	await shot("clutch-reset",from)
	print("PASS: clutch drag")

func check_brassworks():
	game.act("home")
	settle()
	var s := preload("res://kingdom.gd").new()
	game.state = s
	s.muted = true
	s.levels = [1,0,0,0]
	s.drive = true
	s.brass = 50
	game.island.populate(s)
	game.act("home")
	settle()
	game._process(.1)
	assert(s.buy(1,true))
	game._process(.6)
	var h = game.hud
	h.timer = 0
	var center: Vector2 = h.selector_center()
	await shot("brassworks-torque",center)
	if folder: await check_clutch()
	if "--clutch" in OS.get_cmdline_user_args(): return
	assert(h.hits.has("lift_torque") and h.target(center)=="shift")
	var rect: Rect2 = h.hits.lift_torque
	var chip := rect.get_center()
	for control in h.controls: assert(not rect.intersects(control))
	var rows := s.workshop_times(1,s.wind_slots())
	assert(rows[2].y<rows[1].y and rows[2].y+1<rows[0].y)
	game.update_camera(game.focus+Vector3.RIGHT*50.,game.pitch)
	assert(h.torque_cue(s).is_empty())
	game.update_camera()
	var light = s.simulation_copy()
	light.jobs.clear()
	assert(light.buy(0) and h.torque_lift(light)<0)
	assert(h.torque_lift(s)==1)
	var shifts: int = game.shifts
	var before := s.shaft_capacity(true)
	# Aborting a press must not move the clutch. A shortcut during
	# the press must not shift twice, even before the next draw.
	button(chip,true)
	button(chip+Vector2(19,0),false)
	assert(s.drive)
	button(chip,true)
	shift_key()
	button(chip,false)
	assert(not s.drive and game.shifts==shifts+1)
	shift_key()
	game._process(.1)
	await shot("brassworks-press",chip)
	assert(h.hits.has("lift_torque"))
	button(chip,true)
	button(chip,false)
	assert(not s.drive and game.shifts==shifts+3 and s.shaft_capacity(false)==2*before)
	game._process(.8)
	await shot("brassworks-engaged",center)
	if folder and "--assist-view" not in OS.get_cmdline_user_args():
		await parallel_upgrade(s)
		shifts += 5 # Tap, drag, two panel shifts and one keyboard shift with both lifts.
		shifts += 1 # One committed shift via the winding hub at Brassworks 2.
		assert(game.shifts==shifts+3)
	assert(not h.hits.has("lift_torque"))
	shift_key()
	game._process(.1)
	await shot("brassworks-copper",center)
	assert(h.hits.has("lift_torque") and h.target(center)=="shift")
	var tool = h.production.torque
	var tab: Vector2 = tool.TAB.get_center()
	button(tab,true)
	button(tab,false)
	assert(tool.opened)
	var motion: Vector4 = tool.shaft_motion(s)
	assert(motion.y>s.shaft_capacity(true) and motion.y>motion.x)
	assert(motion.z>motion.w and motion.w>0.)
	assert(is_equal_approx(motion.y,s.torque()))
	var trial = s.simulation_copy()
	trial.advance(.5)
	assert(trial.speed<s.speed and trial.speed*trial.ratio(true)>=motion.w-.00001)
	print("Brassworks coasting | ",motion)
	await shot("brassworks-load",tab)
	button(tab,true)
	button(tab,false)
	assert(not tool.opened and s.drive)
	await compare_workshop(s)
	shifts += 4 # Two shifts per comparison, with and without Burst.
	var expected := s.workshop_times(1)[2].y
	var delayed = s.simulation_copy()
	button(chip,true)
	delayed.advance(30.)
	game.state = delayed
	button(chip,false)
	assert(delayed.drive and game.shifts==shifts+4)
	game.state = s
	button(center,true)
	button(center,false)
	assert(not s.drive and game.shifts==shifts+5)
	s.advance(expected-.002)
	assert(s.jobs.has(1))
	s.advance(.004)
	assert(s.levels[1]==1 and h.torque_lift(s)<0)
	print("Brassworks shaft | ",before," → ",2*before," N·m | keep / wind / torque ",rows)

func compare_workshop(original):
	var h = game.hud
	var tool = h.production.torque
	for burst in [false,true]:
		var s = original.simulation_copy()
		game.state = s
		if burst:
			s.levels[0] = 4
			s.brass = 0.
		tool.opened = true
		h.workshop_age = INF
		tool.workshop_quotes(game,1)
		var rows: Dictionary = tool.finishes.duplicate()
		var mill: float = tool.mill_finish
		print("Workshop finish times | burst ",burst," | ",rows," | mill ",mill)
		assert(rows.size()==5 and s.drive and not s.queued_winds)
		if burst: assert(tool.recommended==2 and rows[2]<rows[1])
		else: assert(tool.recommended==1 and rows[1]<minf(rows[0],rows[2]))
		var hub: Vector2 = tool.row(1).get_center()
		await shot("torque-burst" if burst else "torque-wind",hub)
		button(hub,true)
		s.advance(60.)
		button(hub,false)
		assert(not tool.opened and s.drive and not s.queued_winds)
		for i in rows:
			var trial = original.simulation_copy()
			game.state = trial
			if burst:
				trial.levels[0] = 4
				trial.brass = 0.
			if i>=0:
				tool.opened = true
				var point: Vector2 = tool.row(i).get_center()
				button(point,true)
				button(point,false)
				assert(not tool.opened)
			assert(trial.drive==(i not in [0,1]))
			assert((trial.queued_winds>0)==(i in [1,2]))
			assert(trial.spring_burst==(burst and i in [1,2]))
			if i==3:
				var upgrade = trial.simulation_copy()
				upgrade.advance(mill-.005)
				assert(upgrade.jobs.has(0))
				upgrade.advance(.01)
				assert(not upgrade.jobs.has(0))
			trial.advance(rows[i]-.005)
			assert(trial.jobs.has(1))
			trial.advance(.01)
			assert(not trial.jobs.has(1))
	game.state = original
	h.workshop_age = INF
	h.timer = 0.

func mill_grip(angle: float) -> Vector2:
	return game.screen_point(game.socket_face(0)+Vector3.BACK.rotated(Vector3.UP,-angle)*.44)

func press_grip(angle: float) -> Vector2:
	return game.carriage_center(1)+Vector2.from_angle(angle)*Vector2(1,game.view_sine)*game.carriage_radius(1)

func assist_press(s):
	game.state = s
	game._process(2.)
	var h = game.hud
	assert(h.paired_view(s) and h.offer_roof(s,0) and h.offer_roof(s,1))
	var arc: Vector2 = game.carriage_arc(1)
	var mark := press_grip(arc.x)
	await shot("shared-press",mark)
	assert(h.target(mark)=="roof" and game.roof_at(mark)==1)
	assert(h.target(mill_grip(0))=="roof" and game.roof_at(mill_grip(0))==0)
	var passive = s.simulation_copy()
	var ring: Node3D = game.island.cranks[1]
	var angle: float = ring.rotation.y
	var shaft: float = s.output_angle
	button(mark,true)
	assert(game.pushing_roof and game.seating==1)
	for i in range(1,25):
		game._process(1./60.)
		mark = press_grip(arc.x-i*.075)
		move(mark)
		assert(absf(angle_difference(ring.rotation.y,angle+s.output_angle-shaft+s.workshop_hand(1)))<.00002)
		if i==14: await shot("press-turn",mark)
	button(mark,false)
	passive.advance(.4)
	assert(s.workshop_hand(0)==0 and s.workshop_hand(1)>.1)
	assert(is_equal_approx(s.output_angle,passive.output_angle) and is_equal_approx(s.brass,passive.brass))
	h.workshop_age = INF
	await shot("press-helped",mark)
	assert(h.pair_saved.y>.1)
	print("Press stroke | saves ",h.pair_saved," seconds")
	button(mill_grip(0),true)
	assert(game.pushing_roof and game.seating==0)
	for i in range(1,20):
		game._process(1./60.)
		move(mill_grip(i*.075))
	button(mill_grip(19*.075),false)
	assert(s.workshop_hand(0)>.1 and s.workshop_hand(1)>.1)
	h.workshop_age = INF
	await shot("motor-handoff",mill_grip(1.425))
	assert(h.pair_saved.x>.1 and h.pair_saved.y>.1)
	passive.advance(19./60.)
	var assisted = s.simulation_copy()
	var before: float = s.stall_torque()
	var unit: float = s.main_batch()/s.YIELDS[0]
	for i in 2:
		var baseline: float = passive.simulation_copy().workshop_elapsed(i).y
		var actual: float = s.simulation_copy().workshop_elapsed(i).y
		assert(absf(baseline-actual-h.pair_saved[i])<.005)
	var elapsed: float = passive.simulation_copy().workshop_elapsed(1).y+1.
	assisted.advance(elapsed)
	passive.advance(elapsed)
	assert(assisted.jobs.is_empty() and passive.jobs.is_empty())
	assert(is_equal_approx(assisted.stall_torque()-before,s.MILL_TORQUE))
	assert(is_equal_approx(assisted.main_batch()-2.*s.main_batch(),unit*s.YIELDS[1]))
	assert(assisted.brass>passive.brass)
	print("Both strokes | saves ",h.pair_saved," seconds | extra brass ",assisted.brass-passive.brass)

func shift_both(fast):
	var h = game.hud
	var tool = h.production.torque
	var times: Dictionary = tool.pair_times.duplicate()
	assert(h.hits.has("lift_torque") and h.torque_lift(fast)==0)
	var cue: Vector2 = h.hits.lift_torque.get_center()
	var hub: Vector2 = h.assist_hub()
	var center: Vector2 = h.selector_center()
	assert(h.target(cue)=="lift_torque" and h.target(center)=="shift")
	assert(tool.shift_both(fast) and tool.finishes[0]==maxf(times[0].x,times[0].y))
	for action in [-1,0,1]:
		var trial = fast.simulation_copy()
		game.state = trial
		var start: Vector2 = cue if action==0 else center
		button(start,true)
		assert(game.clutch_action and game.torque_pair)
		if action!=0: move(hub)
		if action==-1:
			trial.advance(minf(times[-1].x,times[-1].y)+.01)
			button(hub,false)
			assert(trial.drive and not trial.queued_winds)
			continue
		if action==1: await shot("both-pull",hub)
		button(cue if action==0 else hub,false)
		assert(not trial.drive and (trial.queued_winds>0)==(action==1))
		for k in 2:
			var finish: float = trial.simulation_copy().workshop_elapsed(k).y
			assert(absf(finish-times[action][k])<.005)
	game.state = fast
	h.workshop_age = INF

func compare_pair(original):
	var h = game.hud
	var tool = h.production.torque
	var fast = original.simulation_copy()
	fast.shift(true)
	game.state = fast
	h.workshop_age = INF
	await shot("both-heavy",h.selector_center())
	await shift_both(fast)
	tool.opened = true
	var point: Vector2 = tool.row(1).get_center()
	await shot("both-torque",point)
	var times: Dictionary = tool.pair_times.duplicate()
	print("Paired quotes | ",times," | choice ",tool.recommended)
	assert(times.size()==4 and tool.recommended>=0)
	for i in times:
		assert(tool.finishes[tool.recommended]<=tool.finishes[i])
		var trial = fast.simulation_copy()
		game.state = trial
		if i>=0:
			tool.opened = true
			var p: Vector2 = tool.row(i).get_center()
			button(p,true)
			button(p,false)
		assert(trial.drive==(i in [-1,2]) and (trial.queued_winds>0)==(i in [1,2]))
		for k in 2:
			var check = trial.simulation_copy()
			check.advance(times[i][k]-.005)
			assert(check.jobs.has(k))
			check.advance(.01)
			assert(not check.jobs.has(k))
	var keys = fast.simulation_copy()
	game.state = keys
	shift_key()
	var space := InputEventKey.new()
	space.pressed = true
	space.keycode = KEY_SPACE
	space.shift_pressed = true
	var slots: int = keys.wind_slots()
	var reserve: float = keys.reserve
	game._input(space)
	game._input(space)
	assert(keys.queued_winds==slots and slots>1 and not keys.drive and keys.reserve==reserve)
	h.workshop_age = INF
	await shot("both-filled",h.selector_center())
	assert(absf(h.workshop_rows[0].y-times[1].x)<.005 and absf(h.other_finish[0].y-times[1].y)<.005)
	assert(absf(keys.workshop_elapsed(1).y-times[1].y)<.005)
	game.state = fast
	tool.opened = true
	button(point,true)
	fast.advance(minf(times[-1].x,times[-1].y)+.01)
	button(point,false)
	assert(fast.drive and not fast.queued_winds and not tool.opened)
	game.state = original
	h.timer = 0.
	h.workshop_age = INF

func assist_pair(original,mill: float,press: float):
	await compare_pair(original)
	var s = original.simulation_copy()
	game.state = s
	var h = game.hud
	game._process(.1)
	await shot("both-lifts",h.selector_center())
	assert(game.roof_subject()==0 and h.hits.has("focus_roof"))
	assert(absf(h.workshop_rows[0].y+.1-mill)<.005 and absf(h.other_finish[0].y+.1-press)<.005)
	var focus: Vector2 = h.hits.focus_roof.get_center()
	button(focus,true)
	button(focus,false)
	settle()
	assert(game.roof_focused and game.focused_workshop==0)
	await shot("mill-focus",mill_grip(0))
	await assist_press(s.simulation_copy())
	game.state = s
	game.island.populate(s)
	h.workshop_age = INF
	game._process(0.)
	var untouched = s.simulation_copy()
	button(mill_grip(0),true)
	assert(game.pushing_roof and game.seating==0)
	for i in range(1,31):
		game._process(1./60)
		move(mill_grip(i/12.))
	await shot("mill-turn",mill_grip(2.5))
	button(mill_grip(2.5),false)
	untouched.advance(.5)
	assert(s.workshop_hand(0)>1 and s.workshop_hand(1)==0)
	assert(is_equal_approx(s.brass,untouched.brass) and is_equal_approx(s.output_angle,untouched.output_angle))
	h.workshop_age = INF
	await shot("mill-helped",mill_grip(2.5))
	var earlier: float = h.workshop_rows[0].y
	var other: float = h.other_finish[0].y
	assert(earlier+.6<mill and other+.6<press)
	assert(h.pair_saved.distance_to(Vector2(mill-.6-earlier,press-.6-other))<.005)
	assert(h.hits.focus_roof.position.y>=107+193+6)
	var fast = s.simulation_copy()
	fast.shift(true)
	assert("4 → 5 N·m" in h.mill_change(fast,false))
	var shifted_mill: float = h.workshop_rows[2].y
	var shifted_press: float = h.other_finish[2].y
	fast.advance(shifted_mill-.01)
	assert(fast.jobs.has(0))
	fast.advance(.02)
	assert(fast.levels[0]==2 and fast.jobs.has(1))
	fast.advance(shifted_press-shifted_mill)
	assert(fast.levels[1]==1)
	print("Hand turn | mill saves ",mill-.6-earlier," | press saves ",press-.6-other)
	game._process(earlier-.01)
	assert(s.jobs.has(0))
	game._process(.02)
	await shot("roof-done",mill_grip(2.5))
	assert(s.levels[0]==2 and s.jobs.has(1))
	game._process(other-earlier)
	assert(s.levels[1]==1)
	await shot("roof-choice",mill_grip(2.5))
	await check_handoff(s)
	game.state = original
	game.island.populate(original)
	h.workshop_age = INF

func check_handoff(original):
	var h = game.hud
	var view: Dictionary = game.current_view()
	for site in [-3,-2,-1,0,1]:
		var s = original.simulation_copy()
		game.state = s
		game.zoom = view.zoom
		game.focus = view.focus
		game.pitch = view.pitch
		game.yaw = view.yaw
		game.roof_focused = true
		game.focused_workshop = 0
		game.island.populate(s)
		game.update_camera()
		var hub: Vector2 = game.roof_hub()
		if site==0: s.brass = s.cost(0)
		var purse: float = s.brass
		await shot("choose-%d"%site,hub)
		assert(h.target(hub)=="roof_choice",str(h.target(hub)))
		button(hub,true)
		assert(game.roof_handoff and not game.placing)
		game.flight.custom_step(.35)
		game.update_camera()
		if site==-1: button(hub,false)
		else:
			game.flight.custom_step(.25)
			game._process(0.)
			assert(game.island.loose.visible)
			if site==1: await shot("lift-from-tray",hub)
			if site==-3:
				var cancel := InputEventKey.new()
				cancel.keycode = KEY_ESCAPE
				cancel.pressed = true
				game._input(cancel)
				button(hub,false)
		settle()
		assert(s.brass==purse and s.sunwheel_choice())
		if site==-2:
			assert(game.placing)
			shift_key()
			assert(game.fit_shift and not s.drive)
			button(hub,false)
			assert(not game.fit_shift and not s.drive)
		if site<0:
			assert(not game.island.loose.visible and not game.placing and not game.roof_handoff)
			await shot("both-choice",h.selector_center())
			continue
		assert(game.placing and game.island.loose.visible)
		assert(game.screen_point(game.island.loose.global_position).distance_to(hub)<.1)
		await shot("carry-%d"%site,hub)
		print("Roof ",site," | pickup ",hub," | selector ",game.fit_hub()," radius ",game.fit_shift_radius())
		assert(h.choice_cues.size()==2 and h.route_times.size()==2 and h.onward_times.size()==2)
		assert(not h.workshop_area.intersects(h.choice_cues[0].rect))
		assert(not h.workshop_area.intersects(h.choice_cues[1].rect))
		assert(h.route_times[0].x<h.route_times[1].x and h.onward_times[1].y<h.onward_times[0].y)
		for i in 2:
			assert(h.choice_cues[i].times==Vector2(h.route_times[i].x,h.onward_times[i].y))
		print("Choice | ",h.route_lead(s,false)," | ",h.route_lead(s,true))
		var socket: Vector2 = game.screen_point(game.mount_point(site))
		move(socket)
		game._process(.0)
		await shot("fit-%d"%site,socket)
		assert(h.preview_key[0]=="roof" and h.roof_times.size()==2)
		assert(not h.workshop_area.has_point(socket) and not game.fit_shift)
		var speed: float = s.speed
		var shifts: int = game.shifts
		var rows: Array = h.preview_rows.duplicate()
		var times: Array = h.roof_times.duplicate()
		shift_key()
		assert(game.fit_shift and not s.drive and s.speed==speed and s.brass==purse)
		await shot("shift-fit-%d"%site,socket)
		assert(h.preview_rows==rows and h.roof_times==times)
		shift_key()
		assert(not game.fit_shift and not s.drive)
		if site==1:
			# Re-grip. A planned shift can only be triggered once by the pointer.
			button(hub,false)
			assert(not game.placing and s.sunwheel_choice())
			var source: Vector2 = game.screen_point(game.bench_source())
			await shot("direct",source)
			button(source,true)
			assert(game.sunwheel_fit() and game.fit_shift_radius()>0)
			var arbor: Vector2 = game.fit_hub()
			move(arbor)
			game._process(0.)
			assert(game.fit_shift and not s.drive and s.speed==speed)
			await shot("via-hub",arbor)
			assert(h.route_rewards==s.sunwheel_outcomes(true))
			for i in 2:
				assert(h.choice_cues[i].times==Vector2(h.route_times[i].y,h.onward_times[i].y))
				assert(not h.choice_cues[i].rect.intersects(h.workshop_area))
			assert(h.choice_cues[0].times.y<h.choice_cues[1].times.y)
			assert(h.onward_times[0].y<h.onward_times[1].y)
			assert(h.onward_times[1].is_equal_approx(times[1]))
			move(socket)
			game._process(0.)
			assert(game.fit_shift and not s.drive)
			await shot("via-fit",socket)
		button(socket,false)
		assert(not game.placing and not game.roof_handoff and not game.fit_shift)
		assert(s.drive==bool(site) and game.shifts==shifts+site)
		var trial = s.simulation_copy()
		trial.advance(rows[site].y-.005)
		assert(not trial.region_open(1))
		trial.advance(.01)
		assert(trial.region_open(1))
		var finish: Vector2 = trial.finish_skyport_route(rows[site].y+.005)
		assert(absf(finish.y-times[site].y)<.02,str([finish,times]))
		if site==0: assert(s.jobs.has(0) and s.brass==0)
		else: assert(s.workshop_order==1 and s.brass==purse)
	game.state = original
	straight_throws()
	print("Roof transfer | tap, paid mill and planned press")

func order_views():
	var h = game.hud
	var zoom: float = game.zoom
	var yaw: float = game.yaw
	for scale in [.85,1.,1.3,1.6]:
		game.zoom = zoom*scale
		for k in 16:
			game.yaw = k*TAU/16.
			game.update_camera()
			var layout: Array = h.mill_layout()
			assert(layout.size()==3)
			for i in 2:
				var p: Vector2 = h.mill_socket(i)
				if Rect2(10,107,1260,590).has_point(p):
					assert(h.mill_target(p)==i and layout[i].has_area(),str([scale,k,i,layout]))
				for box in layout:
					if box.has_area(): assert(not box.grow(h.mill_radius()).has_point(p))
			for i in 3:
				for j in i: assert(not layout[i].intersects(layout[j]))
	game.zoom = zoom
	game.yaw = yaw
	game.update_camera()

func compare_orders(original,chip: Vector2):
	var h = game.hud
	var funded: bool = original.brass>=original.cost(0)
	if funded: order_views()
	var stale = original.simulation_copy()
	game.state = stale
	var press: Vector2 = h.mill_socket(1)
	button(chip,true)
	move(press)
	stale.advance(60.)
	button(press,false)
	assert(stale.opening_next<0 and stale.planned_job()<0 and not stale.jobs)
	for target in [-1,1,0]:
		var s = original.simulation_copy()
		game.state = s
		h.workshop_age = INF
		h.timer = 0
		var to: Vector2 = h.mill_socket(target) if target>=0 else Vector2(630,630)
		if target>=0: assert(h.mill_target(to)==target)
		button(chip,true)
		assert(game.mill_pick==int(funded))
		move(to)
		assert(game.moved)
		if target>=0: await shot(("paid" if funded else "saving")+"-drop-"+str(target),to)
		assert(s.jobs==original.jobs and s.brass==original.brass and s.opening_next<0)
		button(to,false)
		assert(game.mill_pick<0)
		if target<0:
			assert(s.opening_next<0 and s.jobs==original.jobs and s.planned_job()<0)
			continue
		assert(s.opening_next==(0 if target else -1))
		if target:
			assert(s.brass==original.brass and s.jobs==original.jobs and not s.defer_mill())
			await shot("press-queued" if funded else "saving-queued",to)
		else: assert(s.jobs.has(0) if funded else s.workshop_order==0)
		if funded:
			assert(h.mill_times[0].x>h.mill_times[1].x and h.mill_times[0].z<h.mill_times[1].z)
		else: assert(h.mill_times[0].is_equal_approx(h.mill_times[1]))
		var times: Vector3 = h.mill_times[target]
		print("Mill route | funded ",funded," | after press ",target," | ",times)
		for id in 2:
			var live = s.simulation_copy()
			live.advance_offline(times[1-id]-.01)
			assert(live.jobs.has(id),str([times,id,live.jobs]))
			live.advance(.02)
			assert(live.levels[id]==2-id)
		var end = s.simulation_copy()
		end.advance(maxf(times.x,times.y)+.001)
		assert(end.jobs.is_empty() and not end.region_open(1) and end.planned_job()<0)
		assert(end.buy(0,true) or end.plan_workshop(0))
		end.advance(times.z-maxf(times.x,times.y)-.011)
		assert(not end.region_open(1))
		end.advance(.02)
		assert(end.region_open(1))
		if target:
			var cancel: Vector2 = h.pins.cancel_second.get_center()
			button(cancel,true)
			button(cancel,false)
			assert(s.opening_next<0 and s.jobs==original.jobs and s.brass==original.brass)
		game.state = original
		h.workshop_age = INF
		h.timer = 0
		await shot("restore-order",chip)
	game.state = original
	h.workshop_age = INF

func city_funding(original):
	var h = game.hud
	for nearly_paid in [false,true]:
		var s = original.simulation_copy()
		game.state = s
		if nearly_paid: s.brass = s.cost(0)-1
		h.workshop_age = INF
		game._process(.1)
		await shot("city-funded-first" if nearly_paid else "city-press-first",h.selector_center())
		assert(h.workshop_area.size.x==268 and h.hits.has("focus_roof"))
		for rect in h.pins.values(): assert(not h.workshop_area.intersects(rect))
		for rect in h.controls: assert(not h.workshop_area.intersects(rect))
		var mill: Vector2 = h.workshop_rows[0]
		var press: float = h.other_finish[0].y
		assert((mill.x<press)==nearly_paid)
		assert(h.press_pays_first()!=nearly_paid)
		assert(("mill roof" if nearly_paid else "Press rim") in h.mill_hint(s))
		for at in [mill.x,press,mill.y]:
			var trial = s.simulation_copy()
			trial.advance(at-.005)
			assert((trial.workshop_order==0)==(at<=mill.x))
			assert((trial.levels[1]==0)==(at<=press))
			assert((trial.levels[0]==1)==(at<=mill.y))
			trial.advance(.01)
			assert((trial.workshop_order==0)==(at<mill.x))
			assert((trial.levels[1]==0)==(at<press))
			assert((trial.levels[0]==1)==(at<mill.y))
		if nearly_paid: continue
		game._process(1.9)
		var arc: Vector2 = game.carriage_arc(1)
		var mark := press_grip(arc.x)
		await shot("city-fund-grip",mark)
		assert("fund mill" in h.mill_hint(s))
		assert(h.target(mark)=="roof" and game.roof_at(mark)==1)
		button(mark,true)
		for i in range(1,25):
			game._process(1./60.)
			mark = press_grip(arc.x-i*.075)
			move(mark)
		button(mark,false)
		h.workshop_age = INF
		await shot("city-fund-saved",mark)
		assert("sooner by hand" in h.mill_hint(s))
		assert(h.payment_saved>.1 and h.pair_saved.x>.1)
		print("City press | payment ",h.payment_saved," s sooner, torque ",h.pair_saved.x," s sooner")
	game.state = original
	game.island.populate(original)
	h.workshop_age = INF
	game._process(0.)

func press_funds_mill(original):
	await city_funding(original)
	var s = original.simulation_copy()
	game.state = s
	var h = game.hud
	game.focus_roof()
	settle()
	game._process(2.)
	assert(h.paired_view(s) and s.workshop_order==0)
	var arc: Vector2 = game.carriage_arc(1)
	var mark := press_grip(arc.x)
	await shot("press-finance",mark)
	assert(game.roof_at(mark)==1 and h.target(mark)=="roof")
	var passive = s.simulation_copy()
	button(mark,true)
	assert(game.pushing_roof and game.seating==1)
	for i in range(1,25):
		game._process(1./60.)
		mark = press_grip(arc.x-i*.075)
		move(mark)
	button(mark,false)
	passive.advance(.4)
	h.workshop_age = INF
	await shot("press-paid",mark)
	print("Earlier mill payment | ",h.payment_saved," | finishes ",h.pair_saved)
	assert(h.payment_saved>.1 and h.pair_saved.x>.1 and h.pair_saved.y>.1)
	assert(absf(h.payment_saved+h.workshop_rows[0].x-passive.workshop_elapsed(0).x)<.005)
	var mill: Vector2 = h.workshop_rows[0]
	var press: float = h.other_finish[0].y
	assert(h.target(mill_grip(0))=="seat")
	button(mill_grip(0),true)
	for i in range(1,17):
		game._process(1./60.)
		move(mill_grip(i*.075))
	button(mill_grip(1.2),false)
	h.workshop_age = INF
	await shot("mill-prepared",mill_grip(1.2))
	var elapsed := 16./60.
	var paid: float = h.workshop_rows[0].x
	var saved: float = mill.y-h.workshop_rows[0].y-elapsed
	print("Manual mill | saved ",saved," | payment delta ",mill.x-paid-elapsed)
	assert(s.seated[0]>0 and saved>.1)
	assert(absf(mill.x-paid-elapsed)<.005 and absf(press-h.other_finish[0].y-elapsed)<.005)
	var fast = s.simulation_copy()
	fast.shift(true)
	game.state = fast
	var tool = h.production.torque
	tool.opened = true
	h.workshop_age = INF
	await shot("funding-options",tool.row(1).get_center())
	for i in tool.pair_times:
		var trial = fast.simulation_copy()
		if i in [0,1]: trial.shift(false)
		if i in [1,2]: tool.wind(trial,false)
		trial.advance(tool.mill_payments[i]-.005)
		assert(trial.workshop_order==0)
		trial.advance(.01)
		assert(trial.jobs.has(0))
	tool.close()
	game.state = s
	s.advance(paid-.01)
	assert(s.workshop_order==0)
	s.advance(.02)
	assert(s.jobs.has(0))
	game.focus_roof()
	settle()
	game.state = original
	game.island.populate(original)
	h.workshop_age = INF
	game._process(0.)

func parallel_upgrade(original):
	var h = game.hud
	for funded in [false,true]:
		var s = original.simulation_copy()
		game.state = s
		game.island.populate(s)
		h.timer = 0.
		s.brass = s.cost(0) if funded else 0.
		h.workshop_age = INF
		await shot("mill-build" if funded else "mill-plan",h.selector_center())
		assert(h.hits.has("mill_torque"))
		var rect: Rect2 = h.hits.mill_torque
		var p := rect.get_center()
		assert(h.target(p)=="mill_torque" and not rect.intersects(h.workshop_area))
		await compare_orders(s,p)
		var mill: float = h.parallel_mill
		var press: float = h.parallel_press
		var price: int = s.cost(0)
		var cap: float = s.shaft_capacity(false)
		button(p,true)
		button(p+Vector2(20,0),false)
		assert(not s.jobs.has(0) and s.planned_job()<0)
		button(p,true)
		s.brass = 0. if funded else price
		button(p,false)
		assert(not s.jobs.has(0) and s.planned_job()<0)
		s.brass = price if funded else 0.
		button(p,true)
		button(p,false)
		assert(s.brass==0 and s.jobs.has(1) and s.jobs.has(0)==funded)
		assert(funded or s.workshop_order==0)
		assert(not h.mill_offer(s))
		var copy = s.simulation_copy()
		copy.advance_offline(press-.01)
		assert(copy.jobs.has(1))
		copy.advance(.02)
		assert(copy.levels[1]==1)
		if funded: await assist_pair(s,mill,press)
		else: await press_funds_mill(s)
		var path := "funded" if funded else "reserved"
		var elapsed := 0.
		for at in [1.,4.,mill-1.,mill+.1]:
			while at-elapsed>.00001:
				var step := minf(.125,at-elapsed)
				game._process(step)
				elapsed += step
			await shot(path+"-"+str(int(at)),h.selector_center())
			assert(s.levels[0]==(1 if at<mill else 2))
		assert("8 → 10 N·m" in h.message,h.message)
		assert(s.levels[0]==2 and is_equal_approx(s.shaft_capacity(false),cap+s.MILL_TORQUE))
		print("Parallel Gearmill | funded ",funded," | mill ",mill," | press ",press)
	game.state = original
	game.island.populate(original)
	h.workshop_age = INF

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	if folder or film:
		if folder: DirAccess.make_dir_recursive_absolute(folder)
		if film: DirAccess.make_dir_recursive_absolute(film)
		marker = preload("res://tests/pointer.gd").new()
		game.hud.add_child(marker)
	var s = game.state
	s.muted = true
	game._process(0)
	if folder and ("--pair" in OS.get_cmdline_user_args() or "--fund" in OS.get_cmdline_user_args()):
		s.levels = [1,0,0,0]
		s.brass = 100
		s.drive = true
		game.island.populate(s)
		game.act("home")
		settle()
		game._process(.1)
		assert(s.buy(1,true))
		game._process(.7)
		s.shift(false)
		game._process(.8)
		if "--fund" in OS.get_cmdline_user_args():
			s.brass = 0.
			assert(s.plan_workshop(0))
			game.island.populate(s)
			await press_funds_mill(s)
		else:
			assert(s.buy(0))
			game.island.populate(s)
			await compare_pair(s)
		print("PASS: first shift")
		quit()
		return
	if "--roof-view" in OS.get_cmdline_user_args():
		s.levels = [2,1,0,0]
		s.brass = 6.
		game.island.populate(s)
		game.act("home")
		settle()
		s.workshop_order = 0
		game.focus_roof()
		settle()
		s.cancel_order()
		await check_handoff(s)
		print("PASS: first shift")
		quit()
		return
	if "--mill-view" in OS.get_cmdline_user_args():
		await check_brassworks()
		print("PASS: first shift")
		quit()
		return
	check_stall()
	for i in 6: game.act("wind")
	game._process(1.)
	straight_throws()
	var start: Vector2 = game.screen_point(game.bench_source())
	var end: Vector2 = game.screen_point(game.mount_point(0))
	var hub: Vector2 = game.fit_hub()
	button(start,true)
	print("Starter shift | ",start," via ",hub," to ",end," radius ",game.fit_shift_radius())
	assert(game.placing and game.fit_shift_radius()>15)
	await shot("pickup",start)
	move(hub)
	assert(game.fit_shift and not s.drive)
	assert(game.screen_point(game.island.loose.global_position).distance_to(hub)<1.)
	await shot("shift",hub)
	move(end)
	await shot("seat",end)
	shift_key()
	assert(not game.fit_shift and not s.drive and game.placing)
	shift_key()
	button(start,false)
	assert(not s.drive and not game.fit_shift and s.brass==12 and game.shifts==0)
	# A coalesced move needs no sample inside the target.
	button(start,true)
	move(start.lerp(hub,.65))
	move(hub.lerp(start,-.35))
	assert(game.fit_shift)
	button(hub,false)
	assert(not s.drive and s.starting() and game.shifts==0)
	button(start,true)
	assert(game.hud.timer<=0)
	var previous := start
	var peak := 0.
	var base: float = .8*game.island.gear_height(.46)
	var shaft: Vector3 = game.island.pairs[0][1].global_position
	for i in 70:
		var p := start.lerp(hub,smoothstep(10,32,i)).lerp(end,smoothstep(42,65,i))
		move(p)
		var pos: Vector3 = game.island.loose.position
		var center: Vector2 = game.screen_point(pos)
		if (pos-shaft).slide(Vector3.UP).length()<.73: assert(pos.y-base>.865)
		if i<51: assert(center.distance_to(previous)<22.)
		peak = maxf(peak,center.distance_to(previous))
		previous = center
		if pos.y-base<.375:
			assert(minf((pos-game.island.START_SPARE).slide(Vector3.UP).length(),(pos-game.island.START_SOCKET).slide(Vector3.UP).length())<.0001)
		await sample(i,p)
	print("Lifted gear | peak frame travel ",peak)
	assert(peak<28.)
	button(end,false)
	assert(s.drive and s.jobs.has(0) and game.shifts==1 and s.brass==0)
	for i in range(70,94): await sample(i,end.lerp(Vector2(311,599),smoothstep(70,90,i)))
	assert(game.island.engaged==1)
	check_curve(s)
	await shot("lift",end)
	if folder:
		assert(game.hud.workshop_area.has_area())
		assert(is_equal_approx(s.lift_rpm(0),2.*s.speed*60./TAU))
		for rect in game.hud.controls: assert(not game.hud.workshop_area.intersects(rect))
	for i in 540:
		game._process(1./60.)
		if s.levels[0]: break
	game._process(.1)
	assert(s.levels[0]==1)
	straight_throws()
	start = game.screen_point(game.bench_source())
	end = game.screen_point(game.mount_point(0))
	hub = game.fit_hub()
	button(start,true)
	print("Roof shift | ",start," via ",hub," to ",end," radius ",game.fit_shift_radius())
	assert(game.fit_shift_radius()>14.)
	await shot("roof",start)
	move(hub)
	assert(game.fit_shift and s.drive)
	button(hub,false)
	assert(s.drive and s.planned_job()<0 and game.shifts==1)
	button(start,true)
	assert(game.hud.timer<=0)
	shift_key()
	assert(game.fit_shift and s.drive)
	shift_key()
	assert(not game.fit_shift and s.drive)
	button(start,false)
	button(start,true)
	move(hub)
	await shot("detour",hub)
	move(end)
	await shot("drop",end)
	assert(game.fit_shift and s.drive and s.planned_job()<0)
	button(end,false)
	assert(not s.drive and game.shifts==2 and s.workshop_order==0)
	game._process(.1)
	await shot("planned",end)
	if folder:
		game.act("inspect")
		for i in 2:
			game._process(.2)
			check_drive(i)
			check_curve(s)
			var center: Vector2 = game.hud.selector_center()
			await shot("gearbox-%d"%i,center)
			assert(s.drive==bool(i) and game.hud.workshop_area.has_area())
			assert(not game.hud.workshop_area.intersects(game.hud.gearbox_bounds()))
			button(center,true)
			button(center,false)
		game.hud.timer = 0.
		game.state = jammed_drive()
		game.island.populate(game.state)
		game._process(0.)
		await shot("stopped",game.hud.selector_center())
		assert(game.hud.workshop_area.has_area())
		shift_key()
		game._process(.05)
		assert(game.state.speed>0.)
		await shot("restarted",game.hud.selector_center())
		await check_drums()
		await check_brassworks()
	print("PASS: first shift")
	quit()
