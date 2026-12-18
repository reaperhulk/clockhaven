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
	assert(not b.order and b.message)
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
			assert(g.sounds.any(func(player): return player.stream==b.NOTES[last]))
			print("Strike ",last," at frame ",frame)
		if last==4: tail += 1
		g.hud.queue_redraw()
		await process_frame
		if tail==40: break
	assert(last==4 and M.reward(s)==96)
	print("PASS: recorded four Sky Bells")
	if DisplayServer.get_name()=="headless":
		g.free()
		await process_frame
		await create_timer(.4).timeout
	quit()
