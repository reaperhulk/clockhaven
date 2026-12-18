extends "res://tests/bridge_input.gd"
const Freight = preload("res://tests/lantern_model.gd")
const L = preload("res://lantern.gd")
# Sample both wraps and tangent seams. The vertical shoe must be outboard
# even on the smallest drum, including its full flange.
func check_mounts(d):
	var checked := []
	for b in d.links:
		if b.drums in checked: continue
		checked.append(b.drums)
		var car: Node3D = b.car
		var old := car.transform
		var mesh := vertices(car,Transform3D.IDENTITY)
		for j in 201:
			var u: float = b.loop*j/200.
			d.ride(b,car,u)
			var tangent: Vector3 = (d.path(b,u+.003)-d.path(b,u-.003)).normalized()
			assert(absf(car.basis.x.dot(tangent))<.004,str([b.drums,u,car.basis.x,tangent]))
			for side in 2:
				var center := Vector3.RIGHT*B.SPAN*side
				if car.position.distance_to(center)>2.: continue
				for vertex in mesh:
					var p: Vector3 = car.transform*vertex-center
					var r := Vector2(p.x,p.z).length()
					if p.y>.03 and p.y<.292: assert(r>B.RADII[b.drums[side]]+.055)
					if p.y>.29: assert(r>(.135 if p.y<=.35 else .12)-.00001)
		car.transform = old
	print("Checked carrier mounts on ",checked.size()," drum pairs")


func run():
	var g = load("res://main.tscn").instantiate()
	var s = g.chapters.load_start(g.survey,21)
	set_meta("chapter",[21,s])
	set_meta("playtest",true)
	root.add_child(g)
	g.set_process(false)
	var v = g.north.sunline
	var line = v.line
	var d = line.bridge
	var f = d.freight
	frame(g)
	assert(f.inside)
	check_mounts(d)
	await shot("lantern-start")
	for n in L.SIZE:
		var p: Vector2 = f.dock(d,line,v,g)
		assert(Rect2(64,305,1152,233).has_point(p),str([n,p]))
		var k := Freight.pick(s,n,true)
		if not L.active(s):
			press(g,f.plate(k).get_center())
			press(g,p)
		assert(L.active(s) and s.fleet.lantern.live.n==n)
		if L.can_book(s):
			press(g,f.NEXT.get_center())
			frame(g)
			assert(f.planning)
			if n in [0,33,66]: await shot("lantern-book-"+str(n))
			var car := Freight.pick(s,n+1,true)
			gesture(g,f.plate(car).get_center(),f.dock(d,line,v,g))
			frame(g)
			assert(not f.planning and s.fleet.lantern.queue.car==car)
			if n==1:
				press(g,f.NEXT.get_center())
				assert(L.can_book(s))
		var job: Dictionary = s.fleet.lantern.live
		for step in 200:
			if L.count(s)>n: break
			s.advance(.5)
			if n==0 and job.aboard and L.count(s)==0:
				frame(g)
				var b: Dictionary = d.links[0]
				var distance: float = (s.Honey.travel(s)-job.pickup)*job.rate
				assert(b.cars[job.car].position.distance_to(d.path(b,distance))<.0001)
				if L.aligned(s) and not job.sealed:
					await shot("lantern-live")
					press(g,f.gate(d,line,v,g))
					assert(job.sealed and not L.stamp(s))
		frame(g)
		frame(g)
		assert(L.count(s)==n+1)
	await shot("lantern-done")
	press(g,d.BACK.get_center())
	frame(g)
	assert(d.inside and not f.inside)
	press(g,f.ENTRY.get_center())
	assert(f.inside)
	print("PASS: lantern input")
	g.free()
	await process_frame
	await create_timer(.4).timeout
	quit()
