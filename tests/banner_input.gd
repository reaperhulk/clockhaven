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
		if n in [0,8]:
			assert(M.can_fit(s))
			var stock := M.stock(s)
			var start: Vector2 = f.PUNCH.get_center()
			var end_key: Vector2 = f.card(2).get_center()
			gesture(g,start,Vector2(641,416))
			assert(M.stock(s)==stock and not f.armed)
			if n==0:
				press(g,start)
				frame(g)
				assert(f.armed)
				await shot("banner-armed")
				press(g,start)
				assert(not f.armed)
				press(g,start)
				press(g,end_key)
			else: gesture(g,start,end_key)
			frame(g)
			assert(not f.armed and M.stock(s)==stock-1 and M.programmed(s,n+1))
			assert(f.draft==M.target(n+1) and not M.fit(s))
			if n==0: await shot("banner-fitted")
		if n+1<M.SIZE and not M.programmed(s,n+1):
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
		if n==39: await shot("banner-neighbours")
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
	assert(d.loom.cloth.visible and d.loom.cloth.multimesh.visible_instance_count==33)
	for i in 33:
		var b: Dictionary = d.links[i]
		assert(not b.loom.rows[0].visible)
		var xf: Transform3D = d.loom.cloth.multimesh.get_instance_transform(i)
		var local: Vector3 = b.node.transform.affine_inverse()*xf.origin
		assert(local.distance_to(Vector3(B.SPAN*.5,d.loom.TOP-2.*d.loom.BAND,0.))<.0001)
		assert(xf.basis.get_scale().is_equal_approx(Vector3(7.*d.loom.WIDTH,4.*d.loom.BAND,.06)))
		var data: Color = d.loom.cloth.multimesh.get_instance_custom_data(i)
		for j in 4: assert(roundi(127.*data[j])==s.fleet.banner.rows[4*i+j])
	var cables := 0
	for key in d.batches:
		if not key.begins_with("cable") and not key.begins_with("post"): continue
		var batch: Dictionary = d.batches[key]
		var mesh: MultiMesh = batch.draw.multimesh
		assert(mesh.instance_count==batch.nodes.size())
		for k in batch.nodes.size():
			var node: MeshInstance3D = batch.nodes[k]
			assert(not node.visible and batch.draw.visible)
			assert((d.root.global_transform*mesh.get_instance_transform(k)).is_equal_approx(node.global_transform))
			assert(mesh.mesh.get_aabb().is_equal_approx(node.mesh.get_aabb()))
			if key.begins_with("cable"): cables += 1
			else: assert(mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]==node.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR])
	assert(cables==66)
	if output:
		assert(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)<600)
		assert(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)<785000)
	print("Banner overview | ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," calls | ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," primitives")
	g.hud.mouse = line.marker(v,g,0,true)
	assert(line.nearest(v,g,g.hud.mouse,true)==0)
	g.hud.queue_redraw()
	await shot("banner-seal")
	press(g,line.VIEW.get_center())
	frame(g)
	assert(not d.root.visible)
	press(g,d.ENTRY.get_center())
	frame(g)
	assert(d.root.visible and not d.far and not d.loom.cloth.visible)
	for b in d.links:
		for row in b.loom.rows: assert(row.is_visible_in_tree())
	print("PASS: banner input | slip ",slip)
	g.free()
	await process_frame
	await create_timer(.4).timeout
	quit()
