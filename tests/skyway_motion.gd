extends RefCounted
const S = preload("res://skyway.gd")

# Record a complete solo lift on a copy. Continue for one second after
# seating to expose any drift between the stopped screw and live gears.
func record(t,path: String):
	assert(DisplayServer.get_name()!="headless")
	assert(DirAccess.make_dir_recursive_absolute(path)==OK)
	var g = t.game
	var b = t.map.bridge
	var original = g.state
	var s = original.simulation_copy()
	var view := [g.focus,g.yaw,g.pitch,g.zoom,g.hud.visible]
	g.state = s
	g.hud.hide()
	g._process(0.)
	var deck = b.decks[0]
	var axis := Vector3.BACK.rotated(Vector3.UP,b.bearing(0))
	var trace := FileAccess.open(path.path_join("motion.csv"),FileAccess.WRITE)
	trace.store_csv_line(["frame","shaft_rad","drum_rad","screw_rad","height"])
	var last: float = deck.screw.rotation.y
	var last_y: float = deck.beam.position.y
	var travel := 0.
	var coast := 0.
	var seated := 0
	for j in 600:
		var angle: float = deck.drum.rotation.y
		g._process(1./24.)
		var spin := angle_difference(last,deck.screw.rotation.y)
		var step: float = deck.beam.position.y-last_y
		assert(absf(step+spin*S.RISE/(TAU*S.TURNS[0]))<.00001)
		if seated:
			assert(step==0. and spin==0.)
			coast += absf(angle_difference(angle,deck.drum.rotation.y))
		if not S.working(s): seated += 1
		last = deck.screw.rotation.y
		last_y = deck.beam.position.y
		travel -= spin
		trace.store_csv_line([str(j),str(s.shafts[4]),str(deck.drum.rotation.y),str(last),str(last_y)])
		var u := smoothstep(0.,1.,S.fraction(s))
		g.focus = deck.drum.global_position+axis*.72+Vector3.UP*lerpf(-2.65,-1.48,u)
		g.pitch = lerpf(.26,.73,u)
		g.yaw = b.bearing(0)-lerpf(1.03,1.94,u)
		g.zoom = lerpf(7.,9.,u)
		g.update_camera()
		await RenderingServer.frame_post_draw
		var img = t.root.get_texture().get_image()
		assert(img.save_jpg(path.path_join("%03d.jpg"%j),.96)==OK)
		if seated>24: break
	assert(absf(travel-TAU*S.TURNS[0])<.00001 and coast>.1)
	trace.close()
	g.state = original
	g.focus = view[0]
	g.yaw = view[1]
	g.pitch = view[2]
	g.zoom = view[3]
	g.hud.visible = view[4]
	g._process(0.)
	g.update_camera()
	print("PASS: Skyway motion | ",travel/TAU," turns | ",coast," rad after stop")
