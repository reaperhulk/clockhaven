extends "res://tests/charter.gd"
const W = preload("res://skywire.gd")

func check_carriage(d,s):
	var steps := W.progress(s)*12.
	var j := mini(11,int(steps))
	var cord: MultiMesh = d.line_batches[0].multimesh
	var pilot: MultiMesh = d.line_batches[1].multimesh
	assert(cord.visible_instance_count==ceili(steps) and pilot.visible_instance_count==12-int(steps))
	var end := Vector3.ZERO
	for i in 12:
		for mesh in [cord,pilot]:
			var index := i if mesh==cord else 11-i
			if index>=mesh.visible_instance_count: continue
			var pose: Transform3D = mesh.get_instance_transform(index)
			assert(end.distance_to(pose.origin-pose.basis.y*.5)<.0001)
			end = pose.origin+pose.basis.y*.5
			if i==j and mesh==cord: assert(d.carriage.position.distance_to(end)<.0001)
	var last: Transform3D = d.paying[3][11]
	assert(end.distance_to(last.origin+last.basis.y*.5)<.0001)
	var travel := lerpf(d.distances[j],d.distances[j+1],steps-j)
	assert(absf(angle_difference(d.roller.rotation.z,-travel/d.WHEEL))<.0001)
	var count := floori((steps+1.)*.5)
	assert(count==d.paid)
	for batch in d.lamp_batches: assert(batch.multimesh.visible_instance_count==count)
	if d.shade.visible:
		assert(d.halos.multimesh.visible_instance_count==count)
		for k in count:
			var lamp: Vector3 = d.lamp_batches[0].multimesh.get_instance_transform(k).origin
			var halo: Vector3 = d.halos.multimesh.get_instance_transform(k).origin
			assert(d.halos.to_global(halo).distance_to(d.paying[2].to_global(lamp)-Vector3.UP*1.13)<.001)

func stats() -> Array:
	return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]

func compare(d,label: String):
	if not output: return
	var grouped := stats()
	var reference := root.get_texture().get_image()
	var singles := []
	var groups: Array = d.line_batches+d.lamp_batches+[d.halos]
	for batch in groups:
		batch.hide()
		for i in batch.multimesh.visible_instance_count:
			var part := MeshInstance3D.new()
			part.mesh = batch.multimesh.mesh
			part.material_override = batch.material_override
			part.cast_shadow = batch.cast_shadow
			batch.get_parent().add_child(part)
			part.transform = batch.multimesh.get_instance_transform(i)
			singles.append(part)
	await shot(label+"-individual")
	var ungrouped := stats()
	var metrics := reference.compute_image_metrics(root.get_texture().get_image(),false)
	print("Skywire ",label," | grouped ",grouped," | separate ",ungrouped," | pixel error ",metrics.max," / ",metrics.mean)
	assert(grouped[0]<ungrouped[0] and grouped[1]==ungrouped[1])
	assert(metrics.max<=3. and metrics.mean<.001, str(metrics))
	for part in singles: part.free()
	for batch in groups: batch.show()

func check_balance():
	var rng := RandomNumberGenerator.new()
	rng.seed = 587
	var longest := 0
	for trial in 128:
		var net := {}
		var choices := [0,27]
		while choices:
			var a: int = choices.pop_at(rng.randi_range(0,choices.size()-1))
			for b in [a-7,a+1,a+7,a-1]:
				if not net.has(b) and W.valid(net,a,b):
					net[b] = a
					choices.append(b)
		assert(net.size()==26)
		for step in 27:
			var before := net.duplicate()
			var hint := W.balance_hint(net)
			assert(net==before)
			if not hint:
				assert(W.balanced(net))
				longest = maxi(longest,step)
				break
			assert(W.valid(net,hint[0],hint[1]))
			net[hint[1]] = hint[0]
		assert(W.balanced(net))
	print("PASS: 128 Skywire layouts | longest hint path ",longest)

func run():
	check_balance()
	var g = load("res://main.tscn").instantiate()
	var s = g.chapters.load_start(g.survey,14)
	assert(not FileAccess.file_exists(s.SAVE))
	set_meta("chapter",[14,s])
	set_meta("playtest",true)
	root.add_child(g)
	g.set_process(false)
	settle(g)
	g.update_camera()
	var v = g.north.sunline
	g.survey.enter(g)
	await shot("wire-survey")
	press(g,Vector2(634,287))
	assert(v.close==-10 and not g.survey.opened)
	settle(g)
	g.update_camera()
	var d = v.wire
	var elapsed := 0.
	assert(not W.send(s,1,2) and not W.send(s,0,27))
	assert(not W.send(s,0,-7) and not W.send(s,0,6))
	await shot("wire-start")
	assert(not W.change(s,0,1))
	for n in range(1,14):
		for k in 2:
			var a := n-1 if n%7 else 0
			var b: int = n
			if k:
				a = 27-a
				b = 27-b
			while W.queued(s):
				g._process(1.)
				elapsed += 1.
				assert(elapsed<1800.)
			g._process(1.)
			elapsed += 1.
			gesture(g,d.point(v,g,a),d.point(v,g,b))
			assert(W.active(s) and (W.queued(s)==[a,b] or s.fleet.wire.live==[a,b]),str([a,b,d.note,v.held]))
			if n==1 and k:
				press(g,d.CANCEL.get_center())
				assert(not W.queued(s))
				press(g,d.point(v,g,a))
				press(g,d.point(v,g,b))
				assert(W.queued(s)==[a,b])
				assert(s.save_game()==OK)
				var save = preload("res://kingdom.gd").new()
				save.restore(0.)
				var idle = s.simulation_copy()
				idle.couplings[4] = 0
				idle.advance_offline(300.)
				assert(W.progress(s)==W.progress(idle))
				var direct = s.simulation_copy()
				save.advance_offline(300.)
				for step in 600: direct.advance(.5)
				assert(W.tree(save).size()==2 and save.fleet.wire==direct.fleet.wire and is_equal_approx(save.brass,direct.brass))
			if n==8 and k:
				var film := OS.get_environment("SKY_FILM")
				if film:
					press(g,d.CANCEL.get_center())
					await record_cable(g,s,d,film)
					return
				await shot("wire-half")
				var pump: int = s.fleet.wire.pump
				var q := W.queued(s).duplicate()
				var before := W.progress(s)
				var torque := W.load_at(s)
				var turns := W.turns(s)
				assert(not W.change(s,1,2) and not W.change(s,pump,-1))
				gesture(g,d.stop(pump,0),Vector2(640,357))
				assert(W.gear(s,pump)==0)
				gesture(g,d.stop(pump,0),d.stop(pump,1))
				assert(W.gear(s,pump)==1 and W.queued(s)==q)
				assert(is_equal_approx(W.progress(s),before) and is_equal_approx(W.load_at(s),torque*5.))
				assert(is_equal_approx(W.turns(s)*5.,turns))
				assert(s.save_game()==OK)
				var saved = s.get_script().new()
				saved.restore(0.)
				assert(is_equal_approx(W.progress(saved),before) and W.gear(saved,pump)==1)
				var online = s.simulation_copy()
				var angle: float = online.Honey.travel(online)
				online.advance(.1)
				assert(is_equal_approx(W.progress(online),before+(online.Honey.travel(online)-angle)*online.Rime.ratio(online)/(TAU*W.turns(online))))
				for i in 599: online.advance(.1)
				saved.advance_offline(60.)
				assert(W.tree(online)==W.tree(saved) and not W.active(saved) and is_equal_approx(online.brass,saved.brass))
				press(g,d.stop(27-pump,2))
				assert(W.gear(s,27-pump)==2 and is_equal_approx(W.load_at(s),torque*5.))
				var stuck = s.simulation_copy()
				stuck.governor = false
				stuck.fleet.hive.shift = false
				stuck.couplings[4] = 2
				stuck.Honey.shift(stuck,2)
				assert(W.change(stuck,pump,2))
				assert(is_inf(W.forecast(stuck,2).z))
				stuck.advance_offline(2.)
				var stopped := W.progress(stuck)
				stuck.advance_offline(10.)
				assert(stopped==W.progress(stuck))
				assert(W.change(stuck,pump,0) and W.progress(stuck)==stopped)
				stuck.couplings[4] = 1
				stuck.Honey.shift(stuck,0)
				stuck.advance_offline(5.)
				assert(W.progress(stuck)>stopped)
				g.hud.queue_redraw()
				await shot("winch-ratios")
				press(g,d.stop(pump,0))
				press(g,d.stop(27-pump,0))
				assert(is_equal_approx(W.progress(s),before) and is_equal_approx(W.load_at(s),torque))
				press(g,d.LOOK.get_center())
				g._process(0.)
				assert(g.camera.get_cull_mask_value(1))
				settle(g)
				g.update_camera()
				assert(d.detail)
				assert(is_equal_approx(g.zoom,20.8))
				g._process(5.)
				elapsed += 5.1
				var segment: int = floori(W.progress(s)*12.)
				var arm: Transform3D = d.line_batches[0].multimesh.get_instance_transform(segment)
				assert(is_equal_approx(arm.basis.y.length()/d.paying[3][segment].basis.y.length(),fposmod(W.progress(s)*12.,1.)))
				await shot("wire-detail")
				await compare(d,"wire-detail")
				var start_yaw: float = g.yaw
				var anchor: Vector3 = g.focus
				assert(d.shade.visible and d.carriage.visible)
				var next := W.queued(s).duplicate()
				for tick in 600:
					if not W.queued(s): break
					g._process(.05)
					elapsed += .05
					if W.queued(s): check_carriage(d,s)
				assert(d.detail==next and d.detail==s.fleet.wire.live and g.flight.is_running())
				assert(g.focus.distance_to(anchor)<.001)
				# Keep the screenshot between simulation steps from advancing the tween.
				paused = true
				g.flight.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
				var last := anchor
				var peak := 0.
				for frame in 120:
					if not g.flight.is_running(): break
					g.flight.custom_step(1./60.)
					g.update_camera()
					g._process(1./60.)
					elapsed += 1./60.
					assert(g.camera.get_cull_mask_value(1))
					peak = maxf(peak,g.zoom)
					if g.zoom>34.: assert(not d.shade.visible)
					if frame==40: await shot("wire-crossing")
					assert(g.focus.distance_to(last)/g.zoom<.065)
					last = g.focus
				paused = false
				assert(peak>26. and absf(angle_difference(start_yaw,g.yaw))<.001)
				assert(d.shade.visible and not g.flight.is_running())
				for tick in 200:
					if W.progress(s)>.54: break
					g._process(.1)
					elapsed += .1
					check_carriage(d,s)
				assert(d.detail==next and d.paid==3)
				await shot("wire-handoff")
				await compare(d,"wire-handoff")
				press(g,d.LOOK.get_center())
				g._process(0.)
				assert(g.camera.get_cull_mask_value(1))
				settle(g)
				g.update_camera()
				assert(not d.detail)
	while W.active(s):
		g._process(1.)
		elapsed += 1.
		assert(elapsed<1800.)
	assert(W.balanced(W.tree(s)) and W.reward(s)==544)
	assert(d.castings.size()==3 and d.spans.size()==26)
	await shot("wire-end")
	assert(not g.camera.get_cull_mask_value(1))
	if output:
		print("Skywire grid draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		assert(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME) in range(1,200))
	press(g,d.LOOK.get_center())
	g._process(0.)
	assert(g.camera.get_cull_mask_value(1))
	settle(g)
	g.update_camera()
	await shot("wire-lamps")
	await compare(d,"wire-lamps")
	assert(g.camera.get_cull_mask_value(1))
	if output:
		var all = g.north.Instances.districts(g.north,d.towers.values()+d.spans.values().map(func(row): return row[2]))
		for batch in all: batch.sync_group(true)
		await shot("wire-all")
		print("Skywire network grouped ",stats())
		for batch in all:
			batch.enable(false)
			batch.free()
	press(g,d.LOOK.get_center())
	g._process(0.)
	assert(g.camera.get_cull_mask_value(1))
	settle(g)
	g.update_camera()
	assert(not W.send(s,6,1) and not W.send(s,2,1))
	gesture(g,d.point(v,g,14),d.point(v,g,7))
	assert(W.active(s))
	assert(W.loads(W.planned(s))==[13,43])
	s.advance_offline(150.)
	assert(not W.balanced(W.tree(s)) and W.reward(s)==544)
	g._process(.05)
	assert(d.spans[13][1]==27)
	# Revisit this 13/43 layout as a first-time player without a star.
	s.fleet.wire.star = false
	assert(d.can_hint(s) and d.s_ready(s) and W.reward(s)==364)
	g.hud.queue_redraw()
	await shot("wire-uneven")
	press(g,d.HINT.get_center())
	assert(d.suggestion==[0,7] and not W.active(s),str(d.suggestion))
	g.hud.queue_redraw()
	await shot("wire-hint")
	press(g,d.HINT.get_center())
	assert(not d.suggestion)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = d.point(v,g,0)
	g._input(event)
	var drag := InputEventMouseMotion.new()
	drag.position = d.point(v,g,7)
	drag.relative = drag.position-event.position
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	g._input(drag)
	g.hud.queue_redraw()
	await shot("wire-transfer")
	assert(v.held==80 and W.loads(W.tree(s))==[13,43])
	event.pressed = false
	event.position = drag.position
	g._input(event)
	assert(W.active(s) and W.reward(s)==364)
	s.advance_offline(150.)
	assert(W.balanced(W.tree(s)) and W.reward(s)==544 and not d.can_hint(s))
	assert(W.send(s,14,7))
	s.advance_offline(150.)
	assert(W.send(s,0,7))
	s.advance_offline(150.)
	assert(W.reward(s)==544)
	print("PASS: Skywire | ",elapsed," seconds")
	quit()

# Fixed simulation steps keep playback at real speed on software renderers.
func record_cable(g,s,d,folder: String):
	for step in 400:
		if W.progress(s)>=.5: break
		g._process(.05)
	assert(W.active(s) and W.progress(s)>=.5 and not W.queued(s))
	paused = true
	var flying := false
	for frame in 408:
		g.started_at = Time.get_ticks_msec()-int(frame*1000./30.)
		if frame in [42,345]:
			press(g,d.LOOK.get_center())
			g.flight.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
			flying = true
		if flying: flying = g.flight.custom_step(1./30.)
		g.update_camera()
		g._process(1./30.)
		if g.flight and g.flight.is_running(): assert(g.camera.get_cull_mask_value(1))
		if not g.camera.get_cull_mask_value(1): assert(is_equal_approx(g.zoom,124.))
		if DisplayServer.get_name()=="headless": continue
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(folder.path_join("%04d.png"%frame))==OK)
	assert(not W.active(s) and not d.detail and not g.camera.get_cull_mask_value(1))
	print("PASS: Skywire film")
	await finish_capture(g)
