extends "res://tests/rim.gd"
## The copper wheel should stay put across release and follow its bench.
var path := OS.get_environment("STARTER_FILM")
var cursor
var frame := 0

func sample(p: Vector2, down: bool):
	game._process(1.0/24)
	if path:
		cursor.show_at(p,down)
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(path.path_join("%03d.jpg"%frame),0.96)==OK)
	frame += 1

func local_range(root_node: Node3D) -> Vector2:
	var span := Vector2(INF,-INF)
	var inverse := root_node.global_transform.affine_inverse()
	for item in root_node.find_children("*","MeshInstance3D",true,false):
		if item.mesh is QuadMesh: continue
		for v in (inverse*item.global_transform)*item.mesh.get_faces():
			span.x = minf(span.x,v.y)
			span.y = maxf(span.y,v.y)
	return span

var previous := [0.0,0.0,0.0,0.0]
var last_angles := []
var last_steps := []
var last_contacts := [0,0,0,0]

# Locate the actual bottom of each baked spindle and the plate below
# it. A journal must keep that seat throughout the deck's deployment.
var feet := []
func check_seats(city):
	var clearance := INF
	for wheel in city.flank_wheels:
		var axis: Vector3 = wheel.get_parent().position.slide(Vector3.UP)
		var foot := INF
		var shoulder := -INF
		for part in city.wings.get_children():
			if not part is MeshInstance3D: continue
			for vertex in part.transform*part.mesh.get_faces():
				var r: float = vertex.slide(Vector3.UP).distance_to(axis)
				if r<0.08: foot = minf(foot,vertex.y)
				if r>0.08 and r<0.25: shoulder = maxf(shoulder,vertex.y)
		var seat := -INF
		var ray := axis+Vector3(0.007,0.06,0.013)
		for part in city.deck.get_children():
			if not part is MeshInstance3D: continue
			var faces: PackedVector3Array = part.transform*part.mesh.get_faces()
			for j in range(0,faces.size(),3):
				var hit = Geometry3D.ray_intersects_triangle(ray,Vector3.DOWN,faces[j],faces[j+1],faces[j+2])
				if hit!=null: seat = maxf(seat,hit.y)
		assert(is_finite(foot) and foot<=seat and shoulder>seat)
		var bottom: float = wheel.get_parent().position.y+wheel.get_child(0).mesh.get_aabb().position.y
		clearance = minf(clearance,bottom-shoulder)
		feet.append([axis+Vector3.UP*foot,axis+Vector3.UP*seat])
	assert(clearance>=0.007)
	print("Winding train | four seated shafts | minimum hub clearance ",clearance)

# A triangle and its folded counterpart must lie beyond one plane
# tangent to the shaft. All intermediate blends stay on the same side.
func bore_clearance(mesh: ArrayMesh,shaft: float) -> float:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var folded := points
	if mesh.get_blend_shape_count():
		folded = mesh.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX]
	var gap := INF
	for j in range(0,indices.size(),3):
		var axis := Vector3.ZERO
		for k in 3: axis += points[indices[j+k]].slide(Vector3.UP).normalized()
		axis = axis.normalized()
		for k in 3:
			var index := indices[j+k]
			gap = minf(gap,minf(points[index].dot(axis),folded[index].dot(axis))-shaft)
	return gap

func check_bores(city):
	var density: float = city.pixel_scale
	var fine: bool = city.force_fine
	var gap := INF
	for i in 4:
		var wheel: Node3D = city.flank_wheels[i]
		var part: MeshInstance3D = wheel.get_child(0)
		var pin := 0.
		for batch in city.wings.get_children():
			if not batch is MeshInstance3D: continue
			for vertex in batch.transform*batch.mesh.get_faces():
				var local: Vector3 = vertex-wheel.get_parent().position
				if local.y>.2 and local.slide(Vector3.UP).length()<.1:
					pin = maxf(pin,local.slide(Vector3.UP).length())
		assert(absf(pin-16*.047*.089)<.0001)
		for pixels in [1.,100.]:
			city.flank_slide.sample(city.PICKUP[i%2]-.08)
			assert(part.mesh.get_blend_shape_count()==1 and wheel.scale==Vector3.ONE)
			var weight := part.get_blend_shape_value(0)
			city.wheel_detail(pixels)
			assert(weight>0. and weight<1. and part.get_blend_shape_value(0)==weight)
			gap = minf(gap,bore_clearance(part.mesh,pin))
			city.flank_slide.sample(1.)
			assert(not part.mesh.get_blend_shape_count())
			gap = minf(gap,bore_clearance(part.mesh,pin))
	city.wheel_detail(density,fine)
	print("Flank pinions | minimum radial clearance ",gap)
	assert(gap>.002)

func extension_of(wheel: Node3D) -> float:
	if not wheel.is_visible_in_tree(): return 0.
	var part: MeshInstance3D = wheel.get_child(0)
	return 1.-part.get_blend_shape_value(0) if part.mesh.get_blend_shape_count() else 1.

func check_flanks(city):
	var angles := [city.handwheel.rotation.y]
	var steps := []
	var contacts := []
	assert(city.flank_wheels.size()==4)
	for i in 4:
		var wheel: Node3D = city.flank_wheels[i]
		var size := extension_of(wheel)
		assert(size>=previous[i]-0.0001 and size-previous[i]<0.08)
		previous[i] = size
		if i%2: assert(size<0.01 or previous[i-1]>0.8)
		var driver: Node3D = city.flank_wheels[i-1] if i%2 else city.handwheel
		var count := 16 if i%2 else 28
		var delta := (wheel.global_position-driver.global_position).slide(Vector3.UP)
		var seated: bool = city.wings.global_transform.is_equal_approx(Transform3D.IDENTITY)
		if seated: assert(absf(delta.length()-(count+16)*0.047)<0.0001)
		if city.wings.visible:
			var foot: Vector3 = city.wings.to_global(feet[i][0])
			var seat: Vector3 = city.deck.to_global(feet[i][1])
			assert(foot.slide(Vector3.UP).distance_to(seat.slide(Vector3.UP))<0.00001)
			assert(foot.y<=seat.y+0.00001)
		var line := atan2(delta.x,delta.z)
		var contact := (line-driver.rotation.y)*count+(line+PI-wheel.rotation.y)*16
		var gap := absf(wheel.global_position.y-driver.global_position.y)
		var edge := 0.075*(wheel.global_basis.y.length()+driver.global_basis.y.length())
		var tip := lerpf(city.FLANK_BORE*1.12,18*.047,size)
		var reach := (count+2)*.047*driver.global_basis.x.length()+tip*wheel.global_basis.x.length()
		var overlaps := size>0 and reach>=delta.length() and gap<edge-0.000001
		if overlaps:
			assert(seated,str(i," ",city.deck.transform," gap ",gap," size ",size))
			assert(size>0.99999)
			assert(absf(wrapf(contact-PI,-PI,PI))<0.0001)
		contacts.append(last_contacts[i]+1 if overlaps else 0)
		angles.append(wheel.rotation.y)
	if last_angles:
		for j in angles.size(): steps.append(angle_difference(last_angles[j],angles[j]))
		for i in 4:
			var ratio := -1.0 if i%2 else -28.0/16
			var parent := i if i%2 else 0
			if contacts[i]==0:
				assert(absf(steps[i+1])<0.00001)
			if contacts[i]>=2: assert(absf(steps[i+1]-ratio*steps[parent])<0.00001)
			if contacts[i]>=3:
				assert(absf(steps[i+1]-last_steps[i+1]-ratio*(steps[parent]-last_steps[parent]))<0.00002)
	last_contacts = contacts
	last_angles = angles
	last_steps = steps

var rim_top := -INF
var pinion_floor := INF
var pinion_reach := 0.0

# Raycast against the actual plate or rail that carries the idler.
# Sample the support and bearing on both sides of each handoff.
func check_thrust(city):
	var bed: Node3D = city.deck
	if city.winding_rail.visible: bed = city.winding_rail
	elif city.bench.visible: bed = city.bench
	elif city.lift_column.visible: bed = city.lift_column
	var pedestal: MeshInstance3D = city.lower_bearing
	var foot := pedestal.global_transform*pedestal.get_aabb().position
	var tip := pedestal.global_transform*pedestal.get_aabb().end
	var arbor: MeshInstance3D = city.input_arbor
	var stop := arbor.global_transform*arbor.get_aabb().position
	assert(absf(tip.y-stop.y)<.00001)
	assert(pedestal.global_position.slide(Vector3.UP).distance_to(arbor.global_position.slide(Vector3.UP))<.00001)
	var ray := bed.to_local(pedestal.global_position)+Vector3(.003,1.,.008)
	var level := -INF
	for part in bed.get_children():
		if not part is MeshInstance3D: continue
		var faces: PackedVector3Array = part.transform*part.mesh.get_faces()
		for j in range(0,faces.size(),3):
			var hit = Geometry3D.ray_intersects_triangle(ray,Vector3.DOWN,faces[j],faces[j+1],faces[j+2])
			if hit!=null: level = maxf(level,hit.y)
	assert(is_finite(level))
	var surface := bed.to_global(Vector3(0,level,0))
	assert(absf(foot.y-surface.y)<.0001,str(bed," seat error ",foot.y-surface.y))

func check_gearbox(city):
	var lower: Node3D = city.deck_pinion
	var scale_px: float = city.pixel_scale
	var fine: bool = city.force_fine
	var gap := INF
	for detail in [false,true]:
		city.wheel_detail(0.,detail)
		var span := local_range(lower)
		var top := lower.global_position.y+span.y*lower.scale.y
		pinion_floor = minf(pinion_floor,span.x)
		for v in lower.get_child(0).mesh.get_faces():
			pinion_reach = maxf(pinion_reach,v.slide(Vector3.UP).length())
		var idler: Node3D = city.winding_idler
		for v in idler.get_child(0).mesh.get_faces():
			if v.slide(Vector3.UP).length()>0.50:
				rim_top = maxf(rim_top,idler.to_global(v).y)
		assert(top<city.CLUTCH_Y)
		for pair in city.pairs:
			assert(lower.global_position.slide(Vector3.UP).distance_to(pair[2].global_position.slide(Vector3.UP))<0.00001)
			for wheel in [pair[1],pair[2]]:
				gap = minf(gap,wheel.global_position.y+local_range(wheel).x-top)
	city.wheel_detail(scale_px,fine)
	print("Gearbox minimum vertical gap ",gap)
	assert(gap>0.009 and rim_top>0 and pinion_reach>0.75)

func check_pickup(city, mode: int):
	var s = preload("res://kingdom.gd").new()
	s.brass = 12
	s.input_angle = 12.345
	assert(s.buy(0))
	var span: float = s.jobs[0].angle/s.local_ratio(0)
	s.shift(mode==1)
	var output := 0.15*s.ratio(s.drive)
	previous.fill(0.0)
	last_contacts.fill(0)
	last_angles = []
	last_steps = []
	var end := 5000 if mode==1 else 5600
	for i in range(1500,end+1):
		var t := i/10000.0
		if i>1500: output += s.ratio(s.drive)/10000.0
		s.jobs[0].left = s.jobs[0].angle*(1-output)
		s.input_angle = s.jobs[0].wing_origin+t*span
		city.sample_opening(s,true)
		if mode==0 and i%100==0: check_thrust(city)
		city.motion = output*span
		city.drive_takeoffs(s)
		var stop := maxf(city.STARTER_DEPLOYED,output)*span
		var pinion: Node3D = city.deck_pinion
		assert(absf(angle_difference(pinion.rotation.y,-stop))<0.00001)
		var phase: float = 18*(PI-pinion.rotation.y)+40*(TAU-city.core_wheel.rotation.y)
		assert(absf(angle_difference(phase,PI))<0.0001)
		if pinion.visible:
			var delta: Vector3 = pinion.global_position-city.winding_idler.global_position
			assert(delta.slide(Vector3.UP).length()-pinion_reach>0.50)
			assert(pinion.to_global(Vector3.UP*pinion_floor).y>rim_top)
		city.handwheel.rotation.y = -fmod(s.input_angle/2,TAU)
		city.turn_flanks(s,s.input_angle,true)
		check_flanks(city)
		if i==5000:
			assert(is_equal_approx(city.flank_finish.travel,1.0))
			for wheel in city.flank_wheels: assert(absf(wheel.position.y)<0.00001)
		if mode==2 and i in [3050,4120]:
			s.shift(not s.drive)
			var save := ConfigFile.new()
			save.set_value("town","jobs",s.jobs)
			var loaded := ConfigFile.new()
			assert(loaded.parse(save.encode_to_text())==OK)
			s.jobs = loaded.get_value("town","jobs")
			city.turn_flanks(s,s.input_angle,true)
			check_flanks(city)
	for n in last_contacts: assert(n>end-4700)

# At the shallowest pitch the two arbors project just 26 pixels apart
# in the map view. Check both rims as well as a central grab. Test in
# world space so a jump along the view ray cannot hide behind the cursor.
func check_short_throws(city):
	var lens := Vector3(game.zoom,game.pitch,game.yaw)
	var peak := 0.0
	var gap := INF
	var samples := 0
	var outside := 0
	var worst := 0.0
	var tracked := 0
	var low_error := 0.0
	var low_samples := 0
	var bottom := local_range(city.spare).x
	var movement: Node3D = city.handwheel.get_parent().get_parent()
	var highest := local_range(movement).y+movement.global_position.y
	assert(highest>0.8)
	var shaft: Vector3 = city.pairs[0][1].global_position.slide(Vector3.UP)
	for zoom in [6.5,8.1,11,16,24,32]:
		game.zoom = zoom
		for tilt in [0.28,0.55,0.86,1.4]:
			game.pitch = tilt
			for bearing in 24:
				game.yaw = TAU*bearing/24
				game.update_camera()
				var source: Vector2 = game.screen_point(city.START_SPARE)
				var socket: Vector2 = game.screen_point(city.START_SOCKET)
				var reach: float = game.pickup_radius()-1
				for offset in [-reach,0.0,reach]:
					game.start = (source+source.direction_to(socket)*offset).round()
					assert(game.mount_at(game.start)==-1)
					var last: Vector3 = city.START_SPARE
					for k in 101:
						var pointer: Vector2 = game.start.lerp(socket,k/100.0)
						game.carry_starter(pointer)
						var pos: Vector3 = city.loose.position
						assert(pos.is_finite())
						# Across every bearing at the opening lens, measure the middle
						# of a center grab, excluding initial lift and final seating.
						if zoom==8.1 and offset==0 and k>=40 and k<=60 and tilt in [0.28,0.86]:
							var delta_px: Vector2 = pointer-game.screen_point(pos)
							if tilt==0.28:
								low_error += delta_px.length()
								low_samples += 1
							else:
								worst = maxf(worst,delta_px.length())
								if (delta_px/Vector2(1,game.view_sine)).length()>0.46*800/zoom:
									outside += 1
								tracked += 1
						peak = maxf(peak,pos.distance_to(last))
						last = pos
						var flat := pos.slide(Vector3.UP)
						if flat.distance_to(shaft)<0.62:
							gap = minf(gap,pos.y+bottom-highest)
						if pos.y+bottom<0.375:
							assert(minf(flat.distance_to(city.START_SPARE.slide(Vector3.UP)),
								flat.distance_to(city.START_SOCKET.slide(Vector3.UP)))<0.0001)
						samples += 1
					assert(last.is_equal_approx(city.START_SOCKET))
	print("Starter tracking | ",outside,"/",tracked," outside pitch circle | worst ",worst," px")
	assert(tracked==504 and outside<=145 and worst<76)
	assert(low_samples==504)
	print("Starter low angle | mean cursor gap ",low_error/low_samples," px")
	assert(low_error/low_samples<36)
	print("Starter travel | ",samples," poses | longest step ",peak," | gap above train ",gap)
	assert(peak<0.20 and is_finite(gap) and gap>0.02)
	game.start = Vector2.ZERO
	city.loose.hide()
	game.zoom = lens.x
	game.pitch = lens.y
	game.yaw = lens.z
	game.update_camera()

# Sample the drawn outlines with integer cursor positions. The gear
# must clear both shafts before any sideways movement, in either direction.
func check_drop(city):
	var lens := Vector3(game.zoom,game.pitch,game.yaw)
	var samples := 0
	var clear: float = 0.375+0.8*city.gear_height(0.46)
	for zoom in [6.5,8.1,11.0]:
		game.zoom = zoom
		for tilt in [0.28,0.86,1.4]:
			game.pitch = tilt
			game.update_camera()
			var source: Vector2 = game.screen_point(city.START_SPARE)
			var socket: Vector2 = game.screen_point(city.START_SOCKET)
			var ring: PackedVector2Array = game.hud.placement_outline(0)
			for j in 64:
				var at: Vector2 = (source+Vector2.from_angle(j*TAU/64)*(game.pickup_radius()-1)).round()
				assert(game.hud.target(at)=="driver")
				button(at,true)
				assert(game.placing and city.loose.position.distance_to(city.START_SPARE)<0.0001)
				var drop := ring[j].round()
				assert(game.mount_at(drop)==0)
				for step in 49:
					move(at.lerp(drop,step/48.0))
					var pose: Vector3 = city.loose.position
					if pose.y<clear:
						assert(minf((pose-city.START_SPARE).slide(Vector3.UP).length(),(pose-city.START_SOCKET).slide(Vector3.UP).length())<0.0001)
				assert(city.loose.position.distance_to(city.START_SOCKET)<0.0001)
				var outside := drop+socket.direction_to(drop)*4
				move(outside)
				assert(game.mount_at(outside)==-1)
				button(outside,false)
				assert(game.state.starting() and game.state.brass==12)
				samples += 1
	game.zoom = lens.x
	game.pitch = lens.y
	game.yaw = lens.z
	game.update_camera()
	print("Starter | ",samples," perimeter pulls, seats and cancellations")

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	if path:
		DirAccess.make_dir_recursive_absolute(path)
		cursor = preload("res://tests/pointer.gd").new()
		game.hud.add_child(cursor)
	var s = game.state
	var city = game.island
	s.muted = true
	game._process(0)
	for i in 6: game.act("wind")
	game._process(1)
	check_thrust(city)
	check_drop(city)
	if not path: check_short_throws(city)
	var start: Vector2 = game.screen_point(city.spare.global_position)
	var end: Vector2 = game.screen_point(game.mount_point(0))
	assert(game.mount_at(end)==0 and game.mount_at(start)==-1)
	# Release just outside the bearing and confirm that nothing was spent.
	button(start+Vector2(18,5),true)
	assert(city.loose.global_position.distance_to(city.START_SPARE)<0.0001)
	var missed := end+Vector2(game.starter_radius()+3,0)
	move(missed)
	button(missed,false)
	assert(s.starting() and s.brass==12 and city.spare.visible and not city.loose.visible)
	game.hud.timer = 0
	var dest := end+Vector2(20,10)
	for i in 12: await sample(start,false)
	button(start,true)
	assert(game.placing)
	var last := start
	var peak := 0.0
	for i in 40:
		var p := start.lerp(dest,smoothstep(0,39,i))
		move(p)
		var center: Vector2 = game.screen_point(city.loose.global_position)
		peak = maxf(peak,center.distance_to(last))
		# Keep the cursor inside the pitch circle at mid-crossing.
		if i in [19,20]: assert(center.distance_to(p)<0.46*800/game.zoom)
		last = center
		await sample(p,true)
		assert(not city.spare.is_visible_in_tree() and city.loose.is_visible_in_tree())
	assert(city.loose.global_position.distance_to(city.START_SOCKET)<0.0001)
	var old: Vector3 = city.loose.global_position
	button(dest,false)
	assert(s.jobs.has(0) and city.spare.is_visible_in_tree() and not city.loose.visible)
	assert(city.spare.global_position.distance_to(old)<0.0001)
	check_seats(city)
	var low := local_range(city.bench).x
	var high := local_range(city.deck).y
	var gap := INF
	var bottom_px := 0.0
	for i in 144:
		await sample(dest.lerp(Vector2(220,610),smoothstep(0,22,i)),false)
		check_flanks(city)
		for j in 48:
			var a := TAU*j/48
			var rim := Vector3(sin(a)*6.24,-0.88,cos(a)*6.24)
			bottom_px = maxf(bottom_px,game.screen_point(city.deck.to_global(rim)).y)
		var axis: Vector3 = city.deck.to_global(city.LIFT_AXIS)
		assert(axis.slide(Vector3.UP).distance_to(city.LIFT_AXIS)<0.0001)
		assert(city.sites[0].global_position.distance_to(city.deck.to_global(s.PLOTS[0]))<0.0001)
		if city.lift_column.visible:
			var seat: float = city.winding_rail.position.y
			if city.bench.visible: seat = city.bench.position.y+low*city.bench.scale.y
			assert(absf(city.lift_column.to_global(Vector3.UP).y-seat)<0.0015)
		if city.bench.visible:
			var bottom: float = city.bench.position.y+low*city.bench.scale.y
			var top: float = city.deck.position.y+high*city.deck.scale.y
			gap = minf(gap,bottom-top)
			assert(city.spare.visible)
			assert(city.spare.global_position.distance_to(city.bench.to_global(Vector3(-1.88,0.2,0)))<0.0001)
	print("Bench bottom ",low," deck top ",high," gap ",gap)
	for n in last_contacts: assert(n>50)
	for size in previous: assert(is_equal_approx(size,1.0))
	assert(gap>0.01)
	print("Lowest projected rim ",bottom_px," px")
	assert(bottom_px<700)
	assert(not city.bench.visible)
	assert(peak<22.0)
	if not path:
		check_thrust(city)
		check_gearbox(city)
		check_bores(city)
		for mode in 3: check_pickup(city,mode)
		game.free()
		game = preload("res://main.tscn").instantiate()
		game.benchmarking = true
		root.add_child(game)
		game.set_process(false)
		game.state.muted = true
		game._process(0)
		for i in 6: game.act("wind")
		game._process(1)
		game.yaw = 1.1
		game.pitch = 0.65
		game.update_camera()
		drag(game.bench_source(),game.mount_point(0))
		game._process(0.2)
		assert(game.starter_flight)
		game.change_zoom(0.8)
		var zoom: float = game.zoom
		for i in 72: game._process(1.0/24)
		assert(not game.starter_flight and is_equal_approx(game.zoom,zoom))
		assert(not game.island.bench.visible)
	print("PASS: starter placement | peak ",peak," px | ",frame," frames")
	quit()
