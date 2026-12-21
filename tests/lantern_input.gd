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


func markers(g,d,f):
	var b: Dictionary = d.links[0]
	var v = g.north.sunline
	var hub: Vector2 = f.dock(d,v.line,v,g)
	var old := []
	for car in b.cars: old.append(car.transform)
	var last := Vector2.ZERO
	var max_step := 0.
	for j in 601:
		for k in 4:
			d.ride(b,b.cars[k],b.loop*(j/600.+k*.25))
		for k in 4:
			var q: Vector2 = f.marker(g,b.cars[k],hub)
			assert(q.distance_to(hub)>87.)
			assert(Rect2(18,214,1244,333).has_point(q),str([j,k,q]))
			assert(f.pick_car(d,g,q,hub)==k,str([j,k,q]))
			if k==0:
				if j: max_step = maxf(max_step,last.distance_to(q))
				last = q
	for k in 4: b.cars[k].transform = old[k]
	print("Badge motion | largest step ",max_step)
	assert(max_step<23.)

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
	markers(g,d,f)
	await shot("lantern-start")
	var fitted := 0
	var machine := 0
	var compared := false
	for n in L.SIZE:
		var p: Vector2 = f.dock(d,line,v,g)
		assert(Rect2(64,305,1152,233).has_point(p),str([n,p]))
		var k := Freight.pick(s,n,true)
		var predicted := L.line_load(s,L.offer(s,n,k)) if n==0 else 0.
		if not L.active(s):
			if n==0:
				var car = d.links[0].cars[k]
				press(g,f.car_point(g,car))
				assert(f.selected==k and not L.active(s))
				frame(g)
				await shot("lantern-selected")
				press(g,p)
			else:
				press(g,f.plate(k).get_center())
				press(g,p)
			assert(s.fleet.lantern.live.car==k)
		assert(L.active(s) and s.fleet.lantern.live.n==n)
		if L.can_book(s):
			press(g,f.NEXT.get_center())
			frame(g)
			assert(f.planning)
			if n in [0,33,66,67,68]: await shot("lantern-book-"+str(n))
			var car := Freight.pick(s,n+1,true)
			if not compared and n>=L.EXPRESS and L.completes(s,n+1,car) and car!=Freight.pick(s,n+1,false):
				await shot("lantern-detour")
				compared = true
			if L.available(s) and not L.fitted(s,s.fleet.lantern.live.car): car = s.fleet.lantern.live.car
			if n==12: await shot("lantern-equipped")
			var badge: Vector2 = f.marker(g,d.links[L.link(n+1)].cars[car],f.dock(d,line,v,g))
			gesture(g,badge if n%2==0 else f.plate(car).get_center(),f.dock(d,line,v,g))
			frame(g)
			assert(not f.planning and s.fleet.lantern.queue.car==car)
			if n==1:
				press(g,f.NEXT.get_center())
				assert(L.can_book(s))
		var job: Dictionary = s.fleet.lantern.live
		if n==68:
			frame(g)
			await shot("lantern-relay")
		var automated := L.automatic(s,job)
		var expected := L.payout(s,job)
		var before := L.reward(s)
		for step in 200:
			if L.count(s)>n: break
			s.advance(.5)
			if n>0 and job.aboard and L.count(s)==n:
				if automated:
					assert(job.sealed==(L.progress(s)>=.5))
					if job.sealed and machine==0:
						frame(g)
						assert(d.links[L.link(n)].seal.visible)
						await shot("lantern-auto")
						machine += 1
				elif L.available(s) and L.aligned(s) and not job.sealed:
					frame(g)
					var gate: Vector2 = f.gate(d,line,v,g)
					var panel: Vector2 = f.CAM.get_center()
					press(g,gate)
					assert(L.can_fit(s))
					if fitted==0:
						frame(g)
						await shot("lantern-fit")
						gesture(g,panel,Vector2(40,490))
						assert(not f.fitting and L.can_fit(s))
						press(g,panel)
						assert(f.fitting)
						frame(g)
						await shot("lantern-armed")
						press(g,gate)
					else:
						gesture(g,panel,gate)
					assert(L.fitted(s,job.car) and not f.fitting and L.reward(s)==before)
					fitted += 1
					if fitted==4:
						frame(g)
						await shot("lantern-all")
			if n==0 and job.aboard and L.count(s)==0:
				frame(g)
				var b: Dictionary = d.links[0]
				var distance: float = (s.Honey.travel(s)-job.pickup)*job.rate
				assert(b.cars[job.car].position.distance_to(d.path(b,distance))<.0001)
				if L.aligned(s) and not job.sealed:
					assert(is_equal_approx(predicted,s.North.cam_load(s)),str([predicted,s.North.cam_load(s)]))
					assert(not b.seal.visible)
					await shot("lantern-live")
					press(g,g.screen_point(b.parcel.global_position+Vector3.UP*.88))
					assert(job.sealed and not L.stamp(s))
					frame(g)
					assert(b.seal.visible)
					await shot("lantern-stamped")
		frame(g)
		frame(g)
		assert(L.count(s)==n+1)
		if automated: assert(L.reward(s)==before+expected)
	assert(fitted==4 and machine>0 and L.cards(s)>0)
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
