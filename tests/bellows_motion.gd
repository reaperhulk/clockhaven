extends RefCounted
const B = preload("res://bellows.gd")

# Follow the crank through a complete turn. This is an optical check
# as well as a measurement of air delivery against wheel displacement.
func record(t,path: String):
	assert(DisplayServer.get_name()!="headless")
	assert(DirAccess.make_dir_recursive_absolute(path)==OK)
	var g = t.game
	var b = t.map.organ
	var s = g.state
	var view := [g.focus,g.yaw,g.pitch,g.zoom,g.hud.visible]
	g.hud.hide()
	var trace := FileAccess.open(path.path_join("motion.csv"),FileAccess.WRITE)
	trace.store_csv_line(["frame","shaft_rad","gear_rad","crank_rad","yoke_z","extra_air"])
	var start: float = s.Honey.travel(s)
	var left := B.remaining(s,0)
	var prev: float = b.banks[0].rotation.y
	var prev_crank: float = b.pumps[0].axle.rotation.y
	var sent := 0.
	for frame in 144:
		g._process(1./24.)
		var phase: float = s.Honey.travel(s)
		var pump = b.pumps[0]
		var crank: float = pump.axle.rotation.y
		var drive: float = b.banks[0].rotation.y
		assert(absf(angle_difference(prev,drive)-angle_difference(prev_crank,crank))<.00001)
		prev = drive
		prev_crank = crank
		var air: float = left-B.remaining(s,0)-(phase-start)/TAU*s.fleet.organ.flow[0]
		assert(air>=sent-.000001 and absf(air-B.volume(phase,0)+B.volume(start,0))<.000001)
		sent = air
		var z: float = pump.yoke.position.z
		assert(absf(z-b.CRANK*cos(crank))<.00001)
		trace.store_csv_line([str(frame),str(phase),str(drive),str(crank),str(z),str(air)])
		var u := smoothstep(0.,143.,frame)
		g.focus = b.root.global_position+b.hub(0)+Vector3.UP*.48
		g.pitch = lerpf(.48,1.12,u)
		g.yaw = lerpf(-1.3,-.3,u)
		g.zoom = lerpf(3.42,6.8,u)
		g.update_camera()
		await RenderingServer.frame_post_draw
		var img = t.root.get_texture().get_image()
		assert(img.save_jpg(path.path_join("%03d.jpg"%frame),.96)==OK)
	trace.close()
	assert(sent>1.)
	g.focus = view[0]
	g.yaw = view[1]
	g.pitch = view[2]
	g.zoom = view[3]
	g.hud.visible = view[4]
	g.update_camera()
	print("PASS: bellows motion | 144 frames | ",sent," air")
