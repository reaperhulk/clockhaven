extends "res://tests/bridge_input.gd"
const M = preload("res://banner.gd")
const LoomPolicy = preload("res://tests/banner_model.gd")

# Sample the actual tween at 60 Hz. Keep the common spindle on screen
# and limit camera jumps in screen units, including the longest row return.
func travel_check(g,v,d,n: int):
	assert(d.crossing(g))
	var start: Vector3 = g.focus
	var target: Vector3 = v.root.global_position+d.focus(v.line,v,g.state)
	var span := start.distance_to(target)
	var peak := 0.
	var speed := 0.
	var before := start
	var last := 0.
	var shared := B.ends(n-1).y==B.ends(n).x
	for j in 130:
		g.flight.custom_step(1./60.)
		g.update_camera()
		var t: float = start.distance_to(g.focus)/span
		assert(t>=last-.0001 and t<1.0001)
		last = t
		peak = maxf(peak,g.zoom)
		speed = maxf(speed,before.distance_to(g.focus)/g.zoom)
		before = g.focus
		if shared:
			var site := B.ends(n).x
			var pin: Vector3 = d.origin(v.line,v,site)+Vector3.UP*(14.+.67*(v.line.street(site)%2))
			assert(Rect2(20,170,1240,510).has_point(g.screen_point(v.root.to_global(pin))))
		if j in [10,28,48] and n==1 or j==49 and n==5:
			g._process(.001)
			g.hud.queue_redraw()
			g.flight.set_speed_scale(0.)
			await shot("street-%d-%02d"%[n,j])
			g.flight.set_speed_scale(1.)
			if n==5 and output:
				assert(d.far)
				print("Street overview | ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," calls | ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," primitives")
		if t>.99999 and absf(g.zoom-19.2)<.001: break
	assert(last>.9999 and peak>30. and speed<.06,str([n,last,peak,speed]))
	print("Street transfer | ",n," | span ",span," | peak ",peak," | max step ",speed)
	g.flight.custom_step(3.)
	g.update_camera()

func run():
	var g = load("res://main.tscn").instantiate()
	var s = g.chapters.load_start(g.survey,22)
	set_meta("chapter",[22,s])
	set_meta("playtest",true)
	root.add_child(g)
	g.set_process(false)
	var v = g.north.sunline
	var line = v.line
	var d = line.bridge
	var f = d.freight.banner
	frame(g)
	assert(f.inside)
	await shot("banner-start")
	var slip := 0.
	for n in M.SIZE:
		var a: Vector2 = f.point(d,line,v,g,n%2)
		var end: Vector2 = f.point(d,line,v,g,1-n%2)
		assert(Rect2(55,226,1170,255).has_point(a),str([n,a]))
		if n==0:
			gesture(g,end,a)
			assert(not M.active(s))
		for k in LoomPolicy.solve(n,f.draft):
			press(g,f.card(k).get_center())
		assert(f.draft==M.target(n))
		gesture(g,a,end)
		assert(M.active(s),str([n,f.note]))
		frame(g)
		var b: Dictionary = d.links[n/4]
		var loom: Dictionary = b.loom
		if n<4:
			for j in 32:
				var old: Vector3 = loom.shuttle.position
				var angles := [loom.wheels[0].rotation.y,loom.wheels[1].rotation.y]
				g._process(1./30.)
				for side in 2:
					var arc: float = B.RADII[b.drums[side]]*angle_difference(loom.wheels[side].rotation.y,angles[side])
					slip = maxf(slip,absf(arc-old.distance_to(loom.shuttle.position)))
			while M.progress(s)<.52 and M.active(s): g._process(.5)
			var edge: float = d.loom.feed.get_shader_parameter("feed")
			var local: Vector3 = loom.weaving.transform.affine_inverse()*loom.shuttle.position
			assert(absf(edge-local.x)<.00001 and loom.weaving.scale==Vector3.ONE)
			assert(loom.needle.visible)
			await shot("banner-pass"+str(n))
		if n+1<M.SIZE:
			var key: int = LoomPolicy.solve(n+1,f.draft)[0]
			press(g,f.card(key).get_center())
		var pending: int = f.draft
		s.advance(90.)
		frame(g)
		if n in [3,19]: await travel_check(g,v,d,(n+1)/4)
		if n==7:
			assert(d.crossing(g))
			press(g,f.card(1).get_center())
			assert(not d.crossing(g) and f.draft==pending)
		frame(g)
		assert(f.draft==pending and M.count(s)==n+1 and M.reward(s)==110*(n+1))
		if n==3: await shot("banner-second")
	assert(slip<.00002,str(slip))
	await shot("banner-done")
	press(g,f.BACK.get_center())
	frame(g)
	assert(not f.inside)
	press(g,f.ENTRY.get_center())
	frame(g)
	assert(f.inside)
	press(g,f.BACK.get_center())
	frame(g)
	press(g,d.BACK.get_center())
	frame(g)
	press(g,d.BACK.get_center())
	frame(g)
	press(g,line.VIEW.get_center())
	frame(g)
	await shot("banner-wide")
	assert(d.far and line.wide and d.loom.wide_count==33)
	for b in d.links:
		assert(b.loom.flat.visible and not b.loom.rows[0].visible)
	if output:
		assert(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)<810)
		assert(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)<800000)
	print("Banner overview | ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," calls | ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," primitives")
	print("PASS: banner input | slip ",slip)
	g.free()
	await process_frame
	await create_timer(.4).timeout
	quit()
