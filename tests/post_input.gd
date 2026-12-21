extends "res://tests/charter.gd"
const P = preload("res://post.gd")
const Model = preload("res://tests/post_model.gd")
const Route = preload("res://tests/post.gd")

func run():
	var g = load("res://main.tscn").instantiate()
	var s = g.chapters.load_start(g.survey,14)
	Model.prepare(s)
	# A fixed-step silent capture pauses the tree and can exit before the
	# final latch sample finishes on the wall-clock audio thread.
	if OS.get_environment("POST_FILM"): s.muted = true
	set_meta("chapter",[14,s])
	set_meta("playtest",true)
	root.add_child(g)
	g.set_process(false)
	var v = g.north.sunline
	var d = v.wire.post
	v.score.view(g,true)
	settle(g)
	g.update_camera()
	press(g,d.ENTRY.get_center())
	settle(g)
	g.update_camera()
	assert(d.opened)
	await shot("post-start")
	press(g,v.wire.point(v,g,4))
	g.hud.queue_redraw()
	await shot("post-choices")
	if output:
		assert(d.additions[1]==0 and d.additions[5]==2 and d.additions[9]==6 and not d.additions.has(26))
		press(g,v.wire.point(v,g,1)+Vector2(49,-22))
		assert(d.stops==[4,1])
		g.hud.queue_redraw()
		await shot("post-return")
		assert(d.premium==6 and not P.reward(s))
		press(g,v.wire.point(v,g,1))
	for n in [9,1]: press(g,v.wire.point(v,g,n))
	assert(d.stops==[4,9,1])
	g.hud.queue_redraw()
	await shot("post-detour")
	press(g,d.UNDO.get_center())
	assert(d.stops==[1,4,9])
	g.hud.queue_redraw()
	await shot("post-sorted")
	press(g,d.UNDO.get_center())
	assert(d.stops==[4,9,1])
	for n in [4,9,1]: press(g,v.wire.point(v,g,n))
	for n in [2,14,1]: press(g,v.wire.point(v,g,n))
	assert(d.stops==[2,1])
	g.hud.queue_redraw()
	await shot("post-packed")
	press(g,v.wire.point(v,g,27))
	assert(not P.active(s) and d.stops==[2,1])
	press(g,v.wire.point(v,g,0))
	assert(P.active(s))
	g._process(1.)
	await shot("post-map")
	for n in [26,27]: press(g,v.wire.point(v,g,n))
	assert(P.queued(s)==[26])
	press(g,d.UNDO.get_center())
	assert(not P.queued(s) and d.stops==[26])
	press(g,v.wire.point(v,g,27))
	assert(P.queued(s)==[26])
	g.hud.queue_redraw()
	await shot("post-next")
	press(g,d.RIDE.get_center())
	settle(g)
	g.update_camera()
	assert(d.riding)
	var folder := OS.get_environment("POST_FILM")
	if folder:
		await film(g,s,d,folder)
		return
	assert(P.incoming(s)<0)
	press(g,d.CAR)
	assert(d.riding and not s.fleet.post.mark)
	var clock := 1.05
	var start := P.phase(s)
	var pos: Vector3 = d.tram.position
	var angle: float = d.wheel.rotation.z
	for frame in 40:
		g._process(1./30.)
		clock += 1./30.
		if s.fleet.post.leg==0:
			var distance := pos.distance_to(d.tram.position)
			assert(absf(angle_difference(angle-distance/d.RADIUS,d.wheel.rotation.z))<.001)
		if frame==20: await shot("post-car")
	assert(start>0. and d.rails.size()==26)
	press(g,d.RIDE.get_center())
	settle(g)
	g.update_camera()
	assert(d.cars.size()==2 and d.cars[1][0].position.is_equal_approx(d.place(v,27)))
	var seal := false
	var changed := false
	for j in 80:
		for step in 2000:
			if not P.active(s): break
			var n := P.incoming(s)
			if n>=0 and not s.fleet.post.mark:
				if not seal:
					g.hud.queue_redraw()
					await shot("post-incoming")
				press(g,v.wire.point(v,g,n))
				g.hud.queue_redraw()
				assert(s.fleet.post.mark)
				if not seal:
					await shot("post-stamp")
					seal = true
			g._process(.5)
			clock += .5
			assert(clock<5400.)
		assert(not P.active(s))
		if j==0: assert(P.count(s)==3 and s.fleet.post.mileage==[4,2] and P.reward(s)==54)
		if P.count(s)==78: break
		var parcel := Route.pack(s,false)
		for n in parcel:
			g._process(1.)
			clock += 1.
			press(g,v.wire.point(v,g,n))
		assert(parcel==d.stops)
		if P.tier(s)>0 and not changed:
			g.hud.queue_redraw()
			await shot("post-upgrade")
			if output:
				assert(d.other.begins_with("Express"))
				press(g,d.ALTERNATE.get_center())
				assert(d.fast)
				g.hud.queue_redraw()
				await shot("post-express")
				assert(d.other.begins_with("Standard"))
				press(g,d.ALTERNATE.get_center())
				assert(not d.fast)
			press(g,d.SHIFT.get_center())
			assert(d.fast)
			changed = true
		g._process(1.)
		clock += 1.
		press(g,v.wire.point(v,g,s.Wire.source(s.Wire.tree(s),parcel[0])))
		assert(P.active(s))
	assert(P.count(s)==78 and d.flags.size()==78)
	assert(s.fleet.post.seals==78 and P.reward(s)==1248+6*s.fleet.post.returns)
	print("Postmarks and returns | ",s.fleet.post.returns," returns | ",P.reward(s)," trade")
	await shot("post-done")
	if output: print("Post map draw calls ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	print("PASS: courier input | ",clock," seconds | ",s.fleet.post.seals," seals | ",s.fleet.post.runs," runs")
	quit()

# Start near the first junction and watch the car deliver, swivel and
# unload on its way back. Integrate at the capture rate, not render speed.
func film(g,s,d,folder: String):
	for j in 400:
		if P.incoming(s)==2 and P.phase(s)>.1: break
		g._process(.05)
	assert(P.incoming(s)==2)
	paused = true
	var wheel_phase: float = d.wheel.rotation.z
	var pos: Vector3 = d.tram.position
	var travel := 0.
	var last: float = d.tram.rotation.y
	var turn := 0.
	var lowered := false
	var closed := false
	for frame in 300:
		g.started_at = Time.get_ticks_msec()-int(frame*1000./60.)
		if frame==33:
			press(g,Vector2(640,340))
			assert(s.fleet.post.mark)
			press(g,d.CAR)
			assert(d.riding and s.fleet.post.mark)
		g._process(1./60.)
		var bay: Array = d.cars[0][2][3]
		if s.fleet.post.leg==1:
			if bay[0].position.y<2.2: lowered = true
			if bay[1].rotation.z<1.4:
				assert(bay[0].position.y+.81<3.03)
				closed = true
		var distance := pos.distance_to(d.tram.position)
		assert(distance<.7)
		travel += distance
		pos = d.tram.position
		assert(absf(angle_difference(wheel_phase-travel/d.RADIUS,d.wheel.rotation.z))<.002)
		var angle := absf(angle_difference(last,d.tram.rotation.y))
		assert(angle<.4)
		if angle>.001: assert(distance<.05)
		turn += angle
		last = d.tram.rotation.y
		if DisplayServer.get_name()=="headless": continue
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(folder.path_join("%04d.png"%frame))==OK)
	paused = false
	await process_frame
	assert(lowered and closed)
	assert(absf(turn-PI)<.01 and P.count(s)>=1 and s.fleet.post.seals==1)
	print("PASS: courier film | ",turn," radians | ",travel," travelled")
	quit()
