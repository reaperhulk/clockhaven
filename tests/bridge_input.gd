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

# Sample actual triangle vertices, including trim, on either side of
# the centre girder. A rendered proxy must meet the same end stops.
func vertices(node: Node3D,offset: Transform3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	for child in node.get_children():
		var transform: Transform3D = offset*child.transform
		if child is MeshInstance3D:
			points.append_array(transform*child.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
		else:
			points.append_array(vertices(child,transform))
	return points

func clearances(d,b):
	var rig = d.sections
	var style: int = b.street
	assert(rig.moving.size()==20)
	var min_edge := INF
	var min_clear := INF
	for stage in 2:
		for sample in 41:
			var distance: float = rig.LAND+rig.WIDTH*(0 if not stage else 9)+sample*.025*(rig.WIDTH+(.94 if not stage else 0.))
			rig.pose(rig.moving,style,stage,distance)
			for j in 2:
				var part: Dictionary = rig.moving[j]
				assert(part.hinge.scale.is_equal_approx(Vector3.ONE) and part.cap.scale==Vector3.ONE)
				var points := vertices(part.hinge,part.hinge.transform)
				for p in points:
					min_edge = minf(min_edge,p.z*part.side)
					min_clear = minf(min_clear,b.height-.184-p.y)
					assert(absf(p.x-part.hinge.position.x)<rig.WIDTH*.5)
					assert(absf(p.z)<1.13)
					if p.y<6.665: assert(absf(p.z)>.078)
	assert(min_edge>.001 and min_clear>.01,str([style,min_edge,min_clear]))
	rig.pose(rig.moving,style,1,B.SPAN)
	var finish := vertices(b.roof,b.roof.transform)
	var assembled := {}
	for p in finish: assembled[Vector3i((p*1000.).round())] = true
	for part in rig.moving:
		for p in vertices(part.hinge,part.hinge.transform):
			if assembled.has(Vector3i((p*1000.).round())): continue
			var nearest := INF
			for q in finish: nearest = minf(nearest,p.distance_to(q))
			assert(nearest<.0001,str([style,p,nearest]))
	print("Span ",style," | centre clearance ",min_edge," | yoke clearance ",min_clear)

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
		if i==11: continue # return already ridden around the drum
		var drums := Policy.pick(i,i!=12)
		if i==12:
			assert(B.trained(s) and not B.automatic(s))
			press(g,d.CAM.get_center())
			assert(B.automatic(s))
		var points := []
		for k in 2:
			var p: Vector2 = d.point(line,v,g,k)
			assert(Rect2(64,305,1152,233).has_point(p),str([i,p]))
			points.append(p)
		if i==0:
			var middle: Vector2 = d.plate(1).get_center()
			press(g,middle)
			assert(d.selected==1)
			press(g,middle)
			assert(d.selected==-1)
			gesture(g,middle,Vector2(647,303))
			assert(d.selected==-1 and d.draft==d.EMPTY)
			gesture(g,middle,points[0])
			frame(g)
			await shot("bridges-first")
			gesture(g,middle,points[1])
			gesture(g,points[0],points[1])
			assert(not B.active(s))
			frame(g)
			await shot("bridges-slip")
			press(g,d.option(0,2).get_center())
			assert(d.selected==-1 and d.draft==Vector2i(1,1) and d.note.contains("first haul"))
		if i%2: assert(d.draft==s.fleet.skybridge.journeys.back().drums)
		var pair := B.ends(i/2)
		var plans := B.options(pair)
		if i==1:
			frame(g)
			await shot("bridges-return")
			var card: Vector2 = d.option(1,plans.size()).get_center()
			press(g,card)
			assert(d.selected==d.SET+1)
			press(g,card)
			assert(d.selected==-1)
		if i>1 and B.learned(s,pair):
			var card: Vector2 = d.option(plans.find(drums),plans.size()).get_center()
			var funds: float = s.brass
			if i%2:
				press(g,card)
				press(g,points[1])
			else:
				gesture(g,card,points[0])
			assert(d.draft==drums and s.brass==funds and not B.active(s))
			if i==2 or plans.size()==3 and i<10:
				frame(g)
				await shot("bridges-pair-"+str(i))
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
		if i==1: await shot("bridges-express")
		gesture(g,points[i%2],points[1-i%2])
		assert(B.active(s),str([i,d.note]))
		g._process(.05)
		var b: Dictionary = d.links[i/2]
		wraps(d,b)
		if i==10:
			await shot("loop-offer")
			var money: float = s.brass
			gesture(g,points[1],points[0])
			assert(B.booked(s) and s.brass==money-B.COST)
			press(g,points[1])
			assert(not B.booked(s) and s.brass==money)
			gesture(g,points[1],points[0])
			assert(B.booked(s))
			await shot("loop-booked")
			g._process(B.forecast(s,B.ends(5),drums).w*.89)
			var frames := 0
			var peak := 0.
			for step in 600:
				var old: Vector3 = b.car.position
				var angle: float = b.wheels[1].rotation.y
				g._process(1./60.)
				var rim: float = angle_difference(b.wheels[1].rotation.y,angle)*B.RADII[drums.y]
				peak = maxf(peak,absf(old.distance_to(b.car.position)-rim))
				assert(rim>0. and peak<.00005,str([step,rim,peak]))
				if B.wrapping(s)>0.:
					assert(B.distance(s)==0. and not b.yoke.visible and not b.forks.visible)
					frames += 1
					if frames==20: await shot("loop-wrap")
				elif B.count(s)==11: break
			assert(frames>20)
			print("Lantern wrap | ",frames," frames | peak slip ",peak)
			g._process(80.)
			frame(g)
			assert(B.count(s)==12)
			continue
		if i==12:
			assert(B.booked(s))
			await shot("loop-auto")
			press(g,points[1])
			press(g,d.CAM.get_center())
			assert(not B.booked(s) and not B.automatic(s))
		if i<10 and i%2==0:
			clearances(d,b)
			g._process(.001)
		if i<4:
			for f in 60:
				var angles := [b.wheels[0].rotation.y,b.wheels[1].rotation.y]
				var old: Vector3 = b.car.position
				var dist := B.distance(s)
				g._process(1./30.)
				var delta := B.distance(s)-dist
				var x: float = b.car.position.x if i%2==0 else B.SPAN-b.car.position.x
				assert(absf(d.sections.stroke(drums,B.distance(s),i%2)-x)<.00001)
				assert(delta>0.)
				worst = maxf(worst,absf(delta-old.distance_to(b.car.position)))
				for k in 2:
					var spin := angle_difference(b.wheels[k].rotation.y,angles[k])
					worst = maxf(worst,absf(delta-spin*B.RADII[drums[k]]))
			g._process(4.)
			await shot("bridges-haul"+str(i))
		if i<10 and i%2==1:
			var speed: float = b.run/(s.Honey.rpm(s)*TAU/60.*s.fleet.skybridge.rate)
			g._process(maxf(0.,speed*(.65-B.distance(s)/b.run)))
			await shot("roof-"+str(i/2))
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
	print("Bridge overview | ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," calls | ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," primitives")
	if output:
		assert(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)<810)
		assert(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)<800000)
		assert(d.far and d.grouped==33)
		for batch in d.batches.values():
			for k in batch.nodes.size():
				var actual: Transform3D = d.root.global_transform*batch.draw.multimesh.get_instance_transform(k)
				assert(actual.is_equal_approx(batch.nodes[k].global_transform))
	press(g,line.marker(v,g,0,true))
	frame(g)
	assert(line.tuning==0 and not d.root.visible)
	press(g,line.VIEW.get_center())
	frame(g)
	assert(d.root.visible and line.wide)
	print("PASS: skybridge input | slip ",worst)
	quit()
