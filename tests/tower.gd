extends "res://tests/bench.gd"
## Follow all three tower cams, including the two hand-powered stages.
var worst_phase := 0.0
var roof_margin := INF

func check_castings(city):
	for i in 3:
		var pin: Node3D = city.tower_pins[i]
		var ring: Node3D = city.tower_rings[i]
		var a := 12 if i==2 else 15
		var b := 60 if i==2 else 44
		var pitch := pin.global_position.distance_to(ring.global_position)/(a+b)
		for wheel in [pin,ring]:
			var teeth := a if wheel==pin else b
			var vertices: PackedVector3Array = wheel.get_child(0).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var bins := {}
			for point in vertices:
				var r := point.slide(Vector3.UP).length()
				assert(r<=(teeth+2)*pitch+0.00001)
				if absf(r-(teeth+2)*pitch)<0.00001:
					bins[posmod(roundi(atan2(point.x,point.z)*teeth/TAU),teeth)] = true
			assert(bins.size()==teeth)

func check_plates(city):
	# Sweep shaft work both ways. A full-width disc on the first
	# visible frame would jump from zero to one in a single step.
	var cover: Node3D = city.cover
	var width := 1.0
	for j in 61:
		city.raise_tower(1,1,0.16+j*0.001)
		var next := cover.scale.x if cover.visible else 0.0
		assert(next<=width+0.00001 and width-next<0.026)
		width = next
	assert(width<0.002)
	for i in [0,2]:
		var start: float = 0.22+0.18*i
		var plate: Node3D = city.tiers[i]
		var prior := 0.0
		for j in 181:
			city.raise_tower(1,1,start+j*0.001)
			var spread := plate.scale.x if plate.visible else 0.0
			assert(spread>=prior-0.00001 and spread-prior<0.014)
			assert(is_equal_approx(plate.scale.z,plate.scale.x))
			prior = spread
		assert(is_equal_approx(prior,1.0))
		city.raise_tower(1,1,start+0.06)
		assert(is_equal_approx(plate.scale.x,0.5))
		city.raise_tower(1,1,start)
		assert(not plate.visible)

func check_drive(city):
	var idler: Node3D = city.takeoffs[0].idler
	var shaft: Node3D = city.tower_axle
	assert(idler.is_visible_in_tree() and shaft.is_visible_in_tree())
	assert(shaft.global_position.distance_to(idler.global_position+Vector3.UP*0.25)<0.00001)
	var last := 0.0
	for i in 3:
		var pin: Node3D = city.tower_pins[i]
		var ring: Node3D = city.tower_rings[i]
		var a := 12 if i==2 else 15
		var b := 60 if i==2 else 44
		var delta := ring.global_position-pin.global_position
		var pitch := delta.length()/(a+b)
		assert(absf(delta.y)<0.00001)
		assert(pin.global_position.slide(Vector3.UP).distance_to(idler.global_position.slide(Vector3.UP))<0.00001)
		assert(absf(angle_difference(idler.rotation.y,pin.rotation.y))<0.00001)
		var axis := atan2(delta.x,delta.z)
		var phase := a*(axis-pin.rotation.y)+b*(axis+PI-ring.rotation.y)
		worst_phase = maxf(worst_phase,absf(angle_difference(PI,phase)))
		assert(worst_phase<0.0001)
		# Allow room above and below the hub for trim and enamel.
		var bottom := shaft.to_local(pin.global_position).y*shaft.scale.y
		assert(bottom-0.08>last and bottom+0.1<shaft.scale.y*0.99)
		last = bottom+0.1
		var tip := pitch*(a+2)
		var mill: Node3D = city.sites[0]
		var offset := mill.to_local(pin.global_position)
		# Bound the entire square roof by its longest eave at any height.
		roof_margin = minf(roof_margin,(absf(offset.x)-1.70/sqrt(2.0))*mill.scale.x-tip)
		assert(roof_margin>0.04)
		assert(pitch*(b-3.65)>(1.69 if i==2 else 1.44))

func check_stack(base: float, clock: float, bell: float):
	var city = game.island
	city.raise_tower(base,clock,bell)
	assert(city.citadel.position.is_equal_approx(game.state.PLOTS[3]))
	if city.platform.visible:
		check_drive(city)
		var land: Vector3 = city.footings.to_global(Vector3.UP*0.43)
		assert(land.distance_to(city.platform.global_position)<0.0001)
		var end: Vector3 = city.columns.to_global(Vector3.UP*city.LOWER_SPAN)
		assert(end.distance_to(city.galleries.global_position)<0.0001)
		# Races have a 0.06 lower lip and an enamel marker 0.102 above.
		assert(city.galleries.position.y-0.11-0.06>0.72+0.102)
	if city.upper.visible:
		var top: Vector3 = city.drum_wall.to_global(Vector3.UP*city.DIAL_SPAN)
		assert(top.distance_to(city.cornice.global_position)<0.0001)
		for face in city.faces:
			if not face.visible: continue
			var radius: float = face.scale.x*1.15
			assert(face.position.y>radius and face.position.y+radius<city.cornice.position.y-city.upper.position.y)
			assert(face.scale.is_equal_approx(Vector3.ONE*face.scale.x))
		for i in 3:
			if not city.tiers[i].visible: continue
			var expected: Vector3 = city.roof.global_position if not i else city.tiers[i-1].to_global(Vector3.UP*city.BELL_TIERS[i-1])
			assert(expected.distance_to(city.tiers[i].global_position)<0.0001)
	if city.finial.visible:
		assert(city.tiers[2].to_global(Vector3.UP*city.BELL_TIERS[2]).distance_to(city.finial.global_position)<0.0001)

func point_on_crown(angle: float) -> Vector2:
	return game.screen_point(game.socket_face(3)+Vector3.BACK.rotated(Vector3.UP,-angle)*0.44)

func check_notice(id):
	if not output: return
	var hud = game.hud
	var area: Rect2 = hud.notice_area()
	assert(hud.timer>0 and hud.pins.has(id) and area.has_area())
	for pin in hud.pins.values(): assert(not area.grow(6).intersects(pin))
	assert(not hud.socket_area.has_area() or not area.grow(6).intersects(hud.socket_area))

func fit_bell():
	var s = game.state
	var city = game.island
	s.brass = 0
	var src: Vector2 = game.screen_point(game.bench_source())
	var dst: Vector2 = game.screen_point(game.mount_point(3))
	assert(game.mount_at(dst)==3)
	game.hud.notify("Orrery complete")
	await photo("bell-ready")
	check_notice(3)
	button(src,true)
	move(dst)
	assert(city.loose.visible)
	assert(is_equal_approx(city.loose.position.y,city.CROWN_HEIGHT+0.16))
	button(dst,false)
	assert(s.can_seat(3) and city.bell_insert.is_visible_in_tree())
	await photo("bell-planned")
	check_notice("cancel_plan")
	if output:
		var label_rect: Rect2 = game.hud.pins["cancel_plan"]
		for i in 11:
			assert(not label_rect.grow(20).has_point(game.yoke_point(i/10.0)))
	for j in 16:
		assert(game.hud.target(point_on_crown(j*TAU/16))=="seat")
	button(point_on_crown(0),true)
	move(point_on_crown(0.7))
	move(point_on_crown(0.4))
	# Retracing the last 0.3 radians must not advance the crown.
	move(point_on_crown(0.7))
	assert(is_equal_approx(s.seated[3],0.7))
	assert(is_equal_approx(city.bell_insert.rotation.y,-0.7))
	button(point_on_crown(1.2),false)
	assert(is_equal_approx(s.seated[3],1.2) and s.brass==0)
	game.uncouple()
	assert(s.workshop_order==-1 and is_equal_approx(s.seated[3],1.2))
	drag(game.bench_source(),game.mount_point(3))
	button(point_on_crown(1.2),true)
	for j in 8: move(point_on_crown(1.2+j*0.48))
	assert(is_equal_approx(s.seated[3],s.seat_limit(3)))
	assert(is_equal_approx(city.bell_insert.rotation.y,-s.seat_limit(3)))
	await photo("bell-seated")
	s.brass = s.cost(3)-0.00001
	game._process(0.001)
	assert(s.jobs.has(3) and game.seating==-1 and s.workshop_order==-1)
	assert(s.progress(3)>=s.SEAT_LIMIT and s.progress(3)<s.SEAT_LIMIT+0.001)
	assert(is_equal_approx(city.bell_insert.rotation.y,-s.progress(3)*s.jobs[3].angle))
	button(point_on_crown(0),false)
	if output:
		var hud = game.hud
		hud.mouse = Vector2.ZERO
		await photo("bell-powered")
		for id in 4: assert(not hud.pins.has(id))
		hud.mouse = game.screen_point(game.mount_point(0))
		await photo("bell-quote")
		assert(hud.pins.has(0) and not hud.pins.has(3))
		hud.mouse = Vector2.ZERO
		button(src,true)
		move(dst)
		await photo("bell-placing")
		# A live Bell lift leaves the three workshops available. Keep
		# their outlines pickable and their price labels out of the way.
		assert(game.placing and hud.pins.is_empty())
		for id in 3:
			var center: Vector2 = game.screen_point(game.mount_point(id))
			assert(s.available(id) and game.mount_at(center)==id)
			assert(Geometry2D.is_point_in_polygon(center,hud.placement_outline(id)))
		button(Vector2(15,200),false)
		hud.mouse = game.screen_point(game.mount_point(0))
		await photo("bell-quote-restored")
		assert(not game.placing and hud.pins.has(0) and s.jobs.has(3))
	game._process(80)
	assert(s.levels[3] and city.finial.is_visible_in_tree() and not city.cover.visible)

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var city = game.island
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,0]
	s.projects = [3,2,0,0,0]
	s.brass = 0
	city.populate(s)
	game.act("home")
	game._process(2)
	check_plates(city)
	for j in 101:
		var t := j/100.0
		check_stack(t,0,0)
		check_stack(1,t,0)
		check_stack(1,1,t)
	check_castings(city)
	if output:
		game.automatic = false
		game.hud.hide()
		game.pitch = 0.45
		game.zoom = 7.5
		game.focus = s.PLOTS[3]+Vector3.UP*3.1
		game.yaw = 0.32
		game.update_camera()
		await photo("tower-drive")
		game.hud.show()
		game.act("home")
		game._process(3)
	for i in 240:
		if i in [60,180]: s.shift(i==60)
		game._process(1.0/60)
		check_drive(city)
	print("Tower meshes | peak phase ",worst_phase," rad | roof gap ",roof_margin)
	assert(s.stage(2,1))
	s.turn_rim(2,3.0)
	game._process(0)
	var height: float = city.cornice.position.y
	assert(height>0)
	s.brass = s.order_price()
	game._process(0.01)
	assert(s.uncouple(2))
	height = city.cornice.position.y
	game._process(2)
	assert(is_equal_approx(city.cornice.position.y,height))
	assert(s.fit(2,2))
	game._process(80)
	assert(s.complete(2))
	game.act("home")
	await fit_bell()
	print("PASS: 303 tower poses, hand-driven clock, clutch pause and Bell gear funding")
	quit()
