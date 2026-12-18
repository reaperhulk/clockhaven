extends "res://tests/charter.gd"

func check_resume(s):
	var queued := D.queued(s).duplicate()
	var idle = s.simulation_copy()
	idle.couplings[4] = 0
	idle.advance_offline(300.)
	assert(D.progress(idle)==D.progress(s) and D.queued(idle)==queued)
	assert(s.save_game()==OK)
	var reload = preload("res://kingdom.gd").new()
	reload.restore(0.)
	assert(D.queued(reload)==queued)
	var direct = s.simulation_copy()
	reload.advance_offline(300.)
	for j in 600: direct.advance(.5)
	assert(not D.active(reload) and D.badges(reload)==D.badges(s)+2)
	assert(reload.fleet.duet==direct.fleet.duet and is_equal_approx(reload.brass,direct.brass))
	assert(D.queued(s)==queued and not D.reserve(s,queued[0],queued[1],queued[2],queued[3]))

func row(g,d,x: int,y: int) -> int:
	var hits := D.profile(g.state,x,y)
	var shift := hits.find(hits.min())
	if shift>4: shift -= 8
	var p: Vector2 = d.STRIP.get_center()
	gesture(g,p,p+Vector2.RIGHT*shift*d.STEP)
	return posmod(shift,8)

# Record the shaft-driven handoff at game time even on a software renderer.
func record_transfer(g,s,folder: String,elapsed: float):
	var v = g.north.sunline
	var d = v.duet
	var from := D.key(d.a,d.b)
	for k in 600:
		if D.progress(s)>.84: break
		g._process(.05)
		elapsed += .05
	var following := false
	var arrived := 0
	paused = true
	# The playtest clock treats negative start times as an unstarted run.
	var delay := elapsed + 1.0 - Time.get_ticks_msec()/1000.0
	if delay > 0: await create_timer(delay, true).timeout
	for frame in 270:
		g.started_at = Time.get_ticks_msec()-int((elapsed+frame/30.)*1000)
		if following and g.flight.is_running(): g.flight.custom_step(1./30.)
		g._process(1./30.)
		if not following and from!=D.key(d.a,d.b):
			following = true
			g.flight.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
		if following and not g.flight.is_running():
			arrived += 1
			if arrived==24: press(g,d.clutch_label(v,g).get_center())
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(folder.path_join("%04d.png"%frame))==OK)
	assert(arrived>=24 and s.fleet.duet.paired)
	print("PASS: charter handoff film")
	quit()

# Same signed plan and pump policy as the queued run. Start both clocks
# on the first Play. Each subsequent gesture has one second of travel.
func manual(g,s,d,plan: Array):
	var elapsed := 0.
	for i in plan.size():
		g._process(1.)
		press(g,d.clutch_label(g.north.sunline,g).get_center())
		assert(s.fleet.duet.paired)
		elapsed += 1.
		for tick in 300:
			if not D.active(s): break
			g._process(.25)
			elapsed += .25
		assert(D.mode(s,plan[i])==D.BALANCE)
		if i+1==plan.size(): break
		g._process(1.)
		press(g,d.BACK.get_center())
		settle(g)
		g._process(1.)
		press(g,d.FIND.get_center())
		settle(g)
		g._process(1.)
		row(g,d,d.a,d.b)
		g._process(1.)
		press(g,d.stop(0))
		elapsed += 4.1
	assert(C.crowned(s) and D.badges(s)==59)
	print("PASS: manual charter | ",elapsed," seconds | ",D.badges(s)," medals")
	g.free()
	await process_frame
	await create_timer(.4).timeout
	quit()

func run():
	var g = load("res://main.tscn").instantiate()
	var s = g.chapters.load_start(g.survey,15)
	if FileAccess.file_exists(s.SAVE):
		printerr("Use a fresh XDG_DATA_HOME")
		quit(1)
		return
	var plan := C.minimum(D.links(s))
	plan.sort()
	assert(C.sign_plan(s,plan))
	set_meta("chapter",[15,s])
	set_meta("playtest",true)
	root.add_child(g)
	g.set_process(false)
	settle(g)
	var v = g.north.sunline
	var d = v.duet
	press(g,d.FIND.get_center())
	settle(g)
	row(g,d,d.a,d.b)
	press(g,d.stop(0))
	if "--manual" in OS.get_cmdline_user_args():
		await manual(g,s,d,plan)
		return
	var elapsed := 0.
	for i in plan.size():
		settle(g)
		elapsed += .05
		assert(D.active(s) and D.key(d.a,d.b)==plan[i] and not s.fleet.duet.paired)
		assert(D.badges(s)==45+i and D.queued(s).is_empty())
		g._process(1.)
		elapsed += 1.
		press(g,d.handle(v,g) if i%2 else d.clutch_label(v,g).get_center())
		assert(s.fleet.duet.paired)
		g._process(1.)
		elapsed += 1.
		var prior := D.progress(s)
		var cost := D.load_at(s)
		var held := InputEventMouseButton.new()
		if i+1<plan.size():
			assert(D.key(d.standby[0],d.standby[1])==plan[i+1])
			var shift := row(g,d,d.standby[0],d.standby[1])
			assert(d.standby[2]==shift)
			if i==0:
				assert(not D.reserve(s,d.standby[0],d.standby[1],shift,1))
				assert(not D.reserve(s,d.a,d.b,d.offset,0))
				assert(D.queued(s).is_empty())
				g.hud.queue_redraw()
				await shot("standby")
			if i==1:
				# A release on the far side of the last beat still owns the draft.
				held.button_index = MOUSE_BUTTON_LEFT
				held.pressed = true
				held.position = d.STRIP.get_center()
				g._input(held)
				assert(v.held==72)
			else:
				g._process(1.)
				elapsed += 1.
				prior = D.progress(s)
				press(g,d.stop(0))
				assert(D.queued(s)==d.standby and D.progress(s)==prior and D.load_at(s)==cost)
				if i==0:
					press(g,d.CANCEL.get_center())
					assert(not D.queued(s) and D.progress(s)==prior)
					press(g,d.stop(0))
					assert(D.queued(s)==d.standby)
					check_resume(s)
					press(g,d.BACK.get_center())
					settle(g)
					elapsed += .05
					assert(v.close==-11)
					d.planning = false
					d.draft.clear()
					press(g,v.canopy.point(g,d.a))
					settle(g)
					elapsed += .05
					assert(v.close==-12 and d.committed(s) and d.standby==D.queued(s))
					g._process(3.)
					elapsed += 3.
					await shot("reserved")
					var folder := OS.get_environment("CHARTER_FILM")
					if folder:
						await record_transfer(g,s,folder,elapsed)
						return
		var origin: Vector3 = g.focus
		for tick in 250:
			g._process(.25)
			elapsed += .25
			if D.mode(s,plan[i])==D.BALANCE: break
		assert(D.badges(s)==46+i)
		if i==1:
			assert(not D.active(s) and v.held==72 and d.standby)
			held.pressed = false
			g._input(held)
			g.hud.queue_redraw()
			await shot("late")
			press(g,d.stop(0))
		if i+1<plan.size():
			assert(D.active(s) and D.progress(s)<.04)
			assert(g.focus.is_equal_approx(origin) and g.flight.is_running())
			# Pause automatic frame advancement during screenshots only.
			# Manual ticks keep the camera, shafts and queue on the same clock.
			g.flight.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
			paused = true
			var previous := origin
			var lifted := false
			for frame in 85:
				var flying: bool = g.flight.custom_step(1./30.)
				g._process(1./30.)
				elapsed += 1./30.
				assert(previous.distance_to(g.focus)<6.)
				if g.zoom>29.: lifted = true
				previous = g.focus
				if i==0 and frame in [8,23,39]:
					g.update_camera()
					g.hud.queue_redraw()
					await shot("flight-"+str(frame))
				if not flying: break
			paused = false
			assert(lifted and not origin.is_equal_approx(g.focus) and is_equal_approx(g.zoom,25.1))
			g.update_camera()
			assert(not s.fleet.duet.paired and D.queued(s).is_empty())
			assert(is_equal_approx(D.load_at(s),D.demand(s,s.fleet.duet.live[0])))
		else: assert(not D.active(s) and C.crowned(s))
	print("PASS: charter queue | ",plan.size()," fittings | ",elapsed," seconds | ",D.badges(s)," medals")
	g.free()
	await process_frame
	await create_timer(.4).timeout
	quit()
