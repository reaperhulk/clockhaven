extends "res://tests/charter.gd"
const P = preload("res://post.gd")
const M = P.Music
const Route = preload("res://tests/skybells.gd")

func run():
	var g = load("res://main.tscn").instantiate()
	var s = g.chapters.load_start(g.survey,17)
	set_meta("chapter",[17,s])
	set_meta("playtest",true)
	root.add_child(g)
	g.set_process(false)
	var v = g.north.sunline
	var d = v.wire.post
	var b = d.bells
	settle(g)
	g.update_camera()
	assert(b.opened and M.count(s)==0)
	for n in 28:
		for offset in [1,7]:
			if n+offset>=28 or (offset==1 and n%7==6): continue
			var length: float = d.place(v,n).distance_to(d.place(v,n+offset))
			assert(absf(length-v.east.pos(Vector2i(7,0)).x)<.00005)
	await shot("bells-start")
	if "--record" in OS.get_cmdline_user_args():
		await record_phrase(g,s,v,d,b)
		return
	press(g,b.slot(1).get_center())
	press(g,b.point(v,g,1))
	assert(not b.order and b.message and b.retry==1)
	g.hud.queue_redraw()
	await shot("bells-retry")
	press(g,b.slot(0).get_center())
	for n in [1,2,3,2,2,3,4]: press(g,b.point(v,g,n))
	assert(b.order==[1,2,3,4])
	press(g,b.point(v,g,27))
	assert(not P.active(s))
	press(g,b.slot(0).get_center())
	g.hud.queue_redraw()
	await shot("bells-plan")
	press(g,b.point(v,g,0))
	assert(M.playing(s))
	g._process(.6)
	await shot("bells-live")
	press(g,b.RIDE.get_center())
	settle(g)
	g.update_camera()
	assert(d.riding)
	assert(d.cars[0][2][0][3].visible and not d.cars[0][2][0][0].visible)
	await shot("bells-ride")
	press(g,b.RIDE.get_center())
	settle(g)
	g.update_camera()
	press(g,b.COMPOSE.get_center())
	assert(b.composing)
	press(g,b.point(v,g,4))
	assert(not b.order and b.message)
	for n in [5,6]: press(g,b.point(v,g,n))
	assert(b.order==[5,6])
	g.hud.queue_redraw()
	await shot("bells-compose")
	var progress := P.phase(s)
	var load := P.load_at(s)
	press(g,b.point(v,g,0))
	assert(not b.composing and M.queued(s)==[[5,6],0])
	g.hud.queue_redraw()
	await shot("bells-queued")
	press(g,b.COMPOSE.get_center())
	assert(b.composing and not M.queued(s) and b.order==[5,6])
	press(g,b.point(v,g,0))
	assert(M.queued(s)==[[5,6],0] and P.phase(s)==progress and P.load_at(s)==load)
	for step in 500:
		if not M.queued(s): break
		g._process(.1)
	assert(M.playing(s) and M.count(s)==4 and M.reward(s)==96 and s.fleet.post.stops==[5,6])
	g.hud.queue_redraw()
	await shot("bells-next")
	# A draft outlives the empty return and never launches itself.
	press(g,b.COMPOSE.get_center())
	press(g,b.slot(M.setting(s,[7])).get_center())
	press(g,b.point(v,g,7))
	assert(b.order==[7] and b.composing)
	for step in 200:
		if not M.playing(s): break
		g._process(.5)
	assert(not M.playing(s) and not b.composing and b.order==[7] and M.reward(s)==140)
	press(g,b.point(v,g,7))
	assert(not b.order)
	var last := 0
	for j in 78:
		for i in 200:
			if not P.active(s): break
			g._process(.5)
		assert(not P.active(s))
		if M.count(s)==78: break
		if M.movement(s)!=last:
			last = M.movement(s)
			await shot("bells-movement"+str(last))
		var order := Route.pack(s,false)
		press(g,b.slot(M.setting(s,order)).get_center())
		for n in order: press(g,b.point(v,g,n))
		assert(b.order==order,str([order,b.order,b.message]))
		press(g,b.point(v,g,s.Wire.source(s.Wire.tree(s),order[0])))
		assert(M.playing(s))
	assert(M.count(s)==78 and b.heard==78)
	await shot("bells-complete")
	press(g,b.BACK.get_center())
	assert(not b.opened)
	press(g,b.ENTRY.get_center())
	assert(b.opened)
	assert(d.tuned.size()==78)
	print("PASS: Sky Bells input | ",s.fleet.post.phrases," phrases | ",M.reward(s)," trade")
	g.free()
	await process_frame
	await create_timer(.4).timeout
	quit()

# MovieWriter supplies the same 30 Hz clock to the mixer and the camera.
func record_phrase(g,s,v,d,b):
	s.muted = false
	var last := 0
	var tail := 0
	var prev := Vector3.ZERO
	var ang := 0.
	for frame in 720:
		g.started_at = Time.get_ticks_msec()-roundi(frame*1000./30.)
		if frame in [6,18,30,42]:
			press(g,b.point(v,g,1+frame/12))
		if frame==51: press(g,d.SHIFT.get_center())
		if frame==63: press(g,b.point(v,g,0))
		if frame==75:
			press(g,b.RIDE.get_center())
			if g.flight: g.flight.custom_step(3.)
		g._process(1./30.)
		if frame>75:
			var travelled := prev.distance_to(d.tram.position)
			var slip := absf(angle_difference(ang-travelled/d.RADIUS,d.wheel.rotation.z))
			assert(slip<.0001,str([frame,slip]))
		if frame>=75:
			prev = d.tram.position
			ang = d.wheel.rotation.z
		if M.count(s)!=last:
			last += 1
			assert(last==M.count(s) and last==s.fleet.post.last_note)
			assert(d.tuned.size()==last)
			assert(g.sounds[6+last].stream==b.NOTES[last] and g.sounds[12+last].stream==b.NOTES[last])
			print("Strike ",last," at frame ",frame)
		if last==4: tail += 1
		g.hud.queue_redraw()
		await process_frame
		# Leave two seconds for the 1.65 s bell and the final mixer block.
		if tail==60: break
	assert(last==4 and M.reward(s)==96)
	print("PASS: recorded four Sky Bells")
	g.free()
	if DisplayServer.get_name()=="headless":
		await process_frame
		await create_timer(.4).timeout
	quit()
