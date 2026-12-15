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

func check_flanks(city):
	var angles := [city.handwheel.rotation.y]
	var steps := []
	var contacts := []
	assert(city.flank_wheels.size()==4)
	for i in 4:
		var wheel: Node3D = city.flank_wheels[i]
		var size := wheel.scale.x if wheel.is_visible_in_tree() else 0.0
		assert(size>=previous[i]-0.0001 and size-previous[i]<0.08)
		previous[i] = size
		if i%2: assert(size<0.01 or previous[i-1]>0.8)
		var driver: Node3D = city.flank_wheels[i-1] if i%2 else city.handwheel
		var count := 16 if i%2 else 28
		var delta := (wheel.global_position-driver.global_position).slide(Vector3.UP)
		assert(absf(delta.length()-(count+16)*0.047)<0.0001)
		var line := atan2(delta.x,delta.z)
		var contact := (line-driver.rotation.y)*count+(line+PI-wheel.rotation.y)*16
		var gap := absf(wheel.global_position.y-driver.global_position.y)
		var edge := 0.075*(wheel.global_basis.y.length()+driver.global_basis.y.length())
		var reach := (count+2)*0.047*driver.global_basis.x.length()+18*0.047*size
		var overlaps := reach>=delta.length() and gap<edge-0.000001
		if overlaps:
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

func check_pickup(city):
	var s = preload("res://kingdom.gd").new()
	s.brass = 12
	s.input_angle = 12.345
	assert(s.buy(0))
	var span: float = s.jobs[0].angle/s.local_ratio(0)
	var output := 0.18
	previous.fill(0.0)
	last_contacts.fill(0)
	last_angles = []
	last_steps = []
	for i in range(1800,5601):
		var t := i/10000.0
		if i>1800: output += s.ratio(s.drive)/10000.0
		s.jobs[0].left = s.jobs[0].angle*(1-output)
		s.input_angle = s.jobs[0].wing_origin+t*span
		city.sample_opening(s,true)
		city.handwheel.rotation.y = -fmod(s.input_angle/2,TAU)
		city.turn_flanks(s,s.input_angle,true)
		check_flanks(city)
		if i==5000:
			assert(is_equal_approx(city.flank_finish.travel,1.0))
			for wheel in city.flank_wheels: assert(absf(wheel.position.y)<0.00001)
		if i in [3050,4120]:
			s.shift(not s.drive)
			var save := ConfigFile.new()
			save.set_value("town","jobs",s.jobs)
			var loaded := ConfigFile.new()
			assert(loaded.parse(save.encode_to_text())==OK)
			s.jobs = loaded.get_value("town","jobs")
			city.turn_flanks(s,s.input_angle,true)
			check_flanks(city)
	for n in last_contacts: assert(n>900)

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
		last = center
		await sample(p,true)
		assert(not city.spare.is_visible_in_tree() and city.loose.is_visible_in_tree())
	assert(city.loose.global_position.distance_to(city.START_SOCKET)<0.0001)
	var old: Vector3 = city.loose.global_position
	button(dest,false)
	assert(s.jobs.has(0) and city.spare.is_visible_in_tree() and not city.loose.visible)
	assert(city.spare.global_position.distance_to(old)<0.0001)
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
		check_pickup(city)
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
