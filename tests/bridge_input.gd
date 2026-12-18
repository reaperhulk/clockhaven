extends "res://tests/charter.gd"
const B = preload("res://skybridge.gd")
const Policy = preload("res://tests/bridge_model.gd")

func frame(g):
	settle(g)
	g.update_camera()

func wraps(d,b):
	# Check both transition directions and the loop seam for every drum pair.
	for u in [0.,b.run,b.run+2.*b.angle*B.RADII[b.drums.y],b.loop-2.*(PI-b.angle)*B.RADII[b.drums.x]]:
		var p: Vector3 = d.path(b,u)
		var left: Vector3 = p-d.path(b,u-.01)
		var right: Vector3 = d.path(b,u+.01)-p
		assert(absf(left.length()-.01)<.00001 and absf(right.length()-.01)<.00001)
		assert(left.normalized().dot(right.normalized())>.999)
		assert(p.distance_to(d.path(b,u+b.loop))<.00001)

func run():
	var g = load("res://main.tscn").instantiate()
	var s = Policy.setup()
	set_meta("chapter",[19,s])
	set_meta("playtest",true)
	root.add_child(g)
	g.set_process(false)
	var v = g.north.sunline
	var line = v.line
	var d = line.bridge
	frame(g)
	press(g,d.ENTRY.get_center())
	frame(g)
	assert(d.inside)
	await shot("bridges-start")
	var worst := 0.
	for i in 66:
		var drums := Policy.pick(i,true)
		var points := []
		for k in 2:
			var p: Vector2 = d.point(line,v,g,k)
			assert(Rect2(64,305,1152,233).has_point(p),str([i,p]))
			points.append(p)
		if i==0:
			for k in 2: gesture(g,d.plate(1).get_center(),points[k])
			gesture(g,points[0],points[1])
			assert(not B.active(s))
			frame(g)
			await shot("bridges-slip")
		if i%2: assert(d.draft==Policy.pick(i-1,true))
		for k in 2:
			if d.draft[k]==drums[k]: continue
			var p: Vector2 = d.plate(drums[k]).get_center()
			if i==1:
				press(g,p)
				press(g,points[k])
			else: gesture(g,p,points[k])
		assert(d.draft==drums,str([i,d.draft,drums]))
		frame(g)
		if i==0: await shot("bridges-ready")
		gesture(g,points[i%2],points[1-i%2])
		assert(B.active(s),str([i,d.note]))
		g._process(.05)
		var b: Dictionary = d.links[i/2]
		wraps(d,b)
		if i<4:
			for f in 60:
				var angles := [b.wheels[0].rotation.y,b.wheels[1].rotation.y]
				var old: Vector3 = b.car.position
				var dist := B.distance(s)
				g._process(1./30.)
				var delta := B.distance(s)-dist
				assert(delta>0.)
				worst = maxf(worst,absf(delta-old.distance_to(b.car.position)))
				for k in 2:
					var spin := angle_difference(b.wheels[k].rotation.y,angles[k])
					worst = maxf(worst,absf(delta-spin*B.RADII[drums[k]]))
			g._process(4.)
			await shot("bridges-haul"+str(i))
		g._process(70.)
		frame(g)
		assert(B.count(s)==i+1)
		if i==9: await shot("bridges-street")
	assert(worst<.00002,str(worst))
	await shot("bridges-done")
	press(g,d.BACK.get_center())
	frame(g)
	press(g,line.VIEW.get_center())
	frame(g)
	await shot("bridges-wide")
	if output:
		assert(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)<810)
		assert(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)<800000)
		assert(d.far and d.grouped==33)
		for batch in d.batches.values():
			for k in batch.nodes.size():
				var actual: Transform3D = d.root.global_transform*batch.draw.multimesh.get_instance_transform(k)
				assert(actual.is_equal_approx(batch.nodes[k].global_transform))
	print("Bridge overview | ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," calls | ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," primitives")
	press(g,line.marker(v,g,0,true))
	frame(g)
	assert(line.tuning==0 and not d.root.visible)
	press(g,line.VIEW.get_center())
	frame(g)
	assert(d.root.visible and line.wide)
	print("PASS: skybridge input | slip ",worst)
	quit()
