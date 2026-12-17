extends RefCounted

# Follow the same arm at 24 Hz. Work on a copy so that frame capture
# cannot affect balances, campaign timings or the next input target.
func record(t,path: String):
	assert(DisplayServer.get_name()!="headless")
	assert(DirAccess.make_dir_recursive_absolute(path)==OK)
	var game = t.game
	var y = t.map.yard
	var original = game.state
	var s = original.simulation_copy()
	var view := [game.focus,game.yaw,game.pitch,game.zoom,game.hud.visible]
	game.state = s
	for stage in 2:
		for i in 3: assert(s.Air.fit(s,i,i%2,stage))
		game._process(120.)
	assert(s.Air.total(s)==6)
	for i in 3: assert(s.Air.fit(s,i,i%2))
	game.hud.hide()
	var trace := FileAccess.open(path.path_join("motion.csv"),FileAccess.WRITE)
	trace.store_csv_line(["frame","shaft_rad","carrier_rad","lift","spring_length"])
	var last: float = y.TRAVEL
	var shortest := last
	for frame in 144:
		if frame==15: assert(s.Air.tie_all(s,{0:2,1:2,2:2}))
		game._process(1./24.)
		var span: float = y.coils[0].scale.z
		assert(absf(last-span)<.04)
		last = span
		shortest = minf(span,shortest)
		trace.store_csv_line([str(frame),str(s.shafts[4]),str(s.Air.travel(s)),str(s.Air.fraction(s,0)),str(span)])
		var p := smoothstep(0.,143.,float(frame))
		var arm: Vector3 = y.carrier.global_transform.basis.z
		game.focus = y.carrier.global_position+arm*lerpf(2.7,.15,p)+Vector3.UP*.52
		game.yaw = atan2(arm.x,arm.z)-1.38+.21*p
		game.pitch = .47+.49*p
		game.zoom = lerpf(2.95,11.5,p)
		game.update_camera()
		await RenderingServer.frame_post_draw
		var img = t.root.get_texture().get_image()
		assert(img.save_jpg(path.path_join("%03d.jpg"%frame),.96)==OK)
	assert(shortest<1.)
	trace.close()
	game.state = original
	game.focus = view[0]
	game.yaw = view[1]
	game.pitch = view[2]
	game.zoom = view[3]
	game.hud.visible = view[4]
	game._process(0.)
	game.update_camera()
	print("PASS: fleet motion | 144 frames | shortest ",shortest)
