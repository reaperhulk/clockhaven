extends "res://tests/rim.gd"
## Trace the physical index through the camera and back through input.
## All angles are checked independently of the guide drawn by the HUD.
var film := OS.get_environment("ORRERY_FILM")
var cursor
var roof: Node3D
var frame := 0
var target: Vector2
var handle: Vector3
var keys := PackedFloat64Array()

# Check the physical face under the cursor throughout one full stroke.
# Releasing and picking up again at the same heading must use the same key.
func survey_keys():
	if film: return
	var old := Vector2(game.yaw,game.pitch)
	var eye := preload("res://orbit_pick.gd").new()
	for yaw in range(-180,180,5):
		game.yaw = deg_to_rad(yaw)
		var key: float = game.dome_key()
		var index := (yaw+180)/5
		if index==keys.size(): keys.append(key)
		assert(is_equal_approx(keys[index],key))
		var tip := roof.to_global(handle.rotated(Vector3.UP,key))
		for pitch in [0.28,0.40,0.65,1.1]:
			game.pitch = pitch
			game.update_camera()
			var p: Vector2 = game.dial_mark()
			var hit := eye.pick(game.island.districts.docks[2],game.camera,p)
			assert(eye.found and hit.distance_to(tip)<0.01, "Roof key hidden at %s, %s, %s"%[yaw,pitch,game.state.progress(5)])
	game.yaw = old.x
	game.pitch = old.y
	game.update_camera()

func near(actual: float, expected: float):
	assert(absf(wrapf(actual-expected,-PI,PI))<0.00005)

var bands := []
var contacts := 0
var worst_slip := 0.0

# Derive both working radii from rendered vertices rather than the
# transmission settings. Ignore the planet and raised face markings.
func inspect_tracks(dock):
	for i in 3:
		var band: Node3D = dock.find_child("Orbit%d"%i,true,false)
		var wheel: Node3D = dock.find_child("OrbitWheel%d"%i,true,false)
		var tire := 0.0
		var track := INF
		for v in wheel.get_child(0).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			tire = maxf(tire,Vector2(v.x,v.z).length())
		for v in band.get_child(0).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if v.y<0: track = minf(track,Vector2(v.x,v.z).length())
		assert(track>0.8 and track<1.5 and tire>0.07)
		assert(absf(tire+wheel.position.length()-track)<0.00001)
		bands.append([band,wheel,track,tire])

func check_tracks(shaft: float):
	for i in 3:
		var band: Node3D = bands[i][0]
		var wheel: Node3D = bands[i][1]
		if not band.is_visible_in_tree(): continue
		assert(wheel.is_visible_in_tree())
		var axis := band.global_basis.y.normalized()
		assert(axis.distance_to(wheel.global_basis.y.normalized())<0.00001)
		var delta := band.global_position-wheel.global_position
		assert(absf(axis.dot(delta))<0.00001)
		assert(absf(delta.length()-band.global_basis.x.length()*(bands[i][2]-bands[i][3]))<0.00001)
		# Compare absolute phase modulo one revolution, then restore
		# the expected turn count to compare tangential travel.
		var expected: float = shaft*[-0.5,1.0/3.0,-0.25][i]
		var drive: float = shaft*[-5,4,-4][i]
		var offset := angle_difference(expected,band.rotation.y)
		var spin := angle_difference(drive,wheel.rotation.y)
		near(offset,0)
		near(spin,0)
		var slip := absf((expected+offset)*bands[i][2]-(drive+spin)*bands[i][3])
		worst_slip = maxf(worst_slip,slip)
		assert(slip<0.0001)
		contacts += 1

func check_motion():
	var s = game.state
	var shaft: float = s.shafts[1]
	var dock: Node3D = game.island.districts.docks[2]
	if bands.is_empty(): inspect_tracks(dock)
	check_tracks(shaft)
	var pin := dock.find_child("RoofPinion",true,false) as Node3D
	var post := dock.find_child("RoofArbor",true,false) as Node3D
	assert(absf(angle_difference(post.rotation.y,s.shafts[1]))<0.00001)
	var contact := 36*roof.rotation.y+12*pin.rotation.y
	assert(absf(angle_difference(contact,PI))<0.0001)
	assert(absf(angle_difference(pin.rotation.y,post.rotation.y+PI-PI/12))<0.00001)
	near(roof.rotation.y,-shaft/3.0)
	for dial in game.island.clocks:
		near(dial.minute.rotation.y,PI-dial.EPOCH-shaft/3.0)
		near(dial.hour.rotation.y,PI-(dial.EPOCH+shaft/3.0)/12)
		near(dial.wheels[0].rotation.y,-shaft/3.0)
	if game.region!=2: return
	var grip := handle.rotated(Vector3.UP,game.dome_key()) if s.projects[1]==2 else handle
	var mark: Vector2 = game.screen_point(roof.to_global(grip))
	assert(mark.distance_to(game.dial_mark())<0.02)
	if game.dial_ready():
		assert(game.on_dial(mark))
		assert(target.distance_to(game.dial_mark(s.dial_remaining()/3.0))<0.02)

func sample(p: Vector2, pressed: bool):
	game._process(1.0/24)
	check_motion()
	if film:
		cursor.show_at(p,pressed)
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(film.path_join("%03d.jpg"%frame),0.96)==OK)
		frame += 1

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	if film:
		assert(DisplayServer.get_name()!="headless")
		DirAccess.make_dir_recursive_absolute(film)
		cursor = preload("res://tests/pointer.gd").new()
		game.hud.add_child(cursor)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,0]
	s.projects = [3,1,0,0,0]
	s.couplings = [1,1,0,0,0]
	s.brass = 3290
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.fly_to(2)
	settle()
	var line = game.island.districts.lines[2]
	drag(line.origin,line.ports[0])
	game._process(80)
	assert(s.projects[1]==2 and game.flight.is_running())
	settle()
	assert(is_equal_approx(game.zoom,13.0))
	roof = game.find_child("Dome",true,false)
	# Locate the top of the actual projecting grip in the casting.
	var casting := roof.get_child(0) as MeshInstance3D
	var tips := PackedVector3Array()
	for v in casting.transform*casting.mesh.get_faces():
		if v.z>1.1 and v.y>2.16 and not tips.has(v): tips.append(v)
	assert(tips.size()==4)
	for tip in tips: handle += tip/4
	s.brass = 0
	drag(line.origin,line.ports[0])
	assert(s.order==2 and s.turn_rim(2,8)==6.5)
	game._process(0)
	assert(not game.dial_ready() and s.turn_dial(1)==0)
	s.brass = s.order_price()
	game._process(0.01)
	assert(game.dial_ready() and not game.rim_ready())
	target = game.dial_mark(s.dial_remaining()/3.0)
	roof_strokes()
	await roof_photo("orrery")
	survey_keys()
	for i in 22: await sample(game.dial_mark(),false)
	var start: Vector2 = game.dial_mark()
	button(start,true)
	assert(game.turning_dial)
	await roof_photo("orrery-held")
	var shaft: float = s.shafts[1]
	var initial: float = s.turns[1][0]
	var v: Vector2 = game.dial_vector(start)
	var angle := 0.0
	var p := start
	for i in 80:
		var reverse := i>=19 and i<29
		angle += -0.04 if reverse else 0.04
		p = game.dial_center()+v.rotated(angle)*Vector2(1,sin(game.pitch))
		var before: float = s.shafts[1]
		move(p)
		if not game.dial_ready():
			assert(is_equal_approx(s.progress(5),0.5))
			assert(game.dial_mark().distance_to(target)<0.02 and s.couplings[1]==1)
			break
		await sample(p,true)
		if i in [14,38,48,58,68]: survey_keys()
		if i>=19 and i<39: assert(is_equal_approx(before,s.shafts[1]))
		assert(s.couplings[1]==0)
		near(s.shafts[1]-shaft,0.12*(i+1-clampi(i-18,0,20)))
		near((s.turns[1][0]-initial)*2/3,s.shafts[1]-shaft)
	button(p,false)
	assert(not game.turning_dial and not game.dial_ready())
	for i in 30: await sample(p,false)
	film = ""
	drag(line.ports[0],line.origin)
	var stopped: float = s.shafts[1]
	var motor: float = s.output_angle
	game._process(2)
	check_motion()
	assert(s.shafts[1]==stopped and s.output_angle>motor)
	drag(line.origin,line.ports[1])
	for dt in [1.0/30,1.0/60,1.0/144,0.2,1.0]:
		game._process(dt)
		check_motion()
	game._process(60)
	assert(s.complete(2))
	check_motion()
	for rate in [30,60,144]:
		for step in rate:
			if step==rate/2: s.shift(not s.drive)
			game._process(1.0/rate)
			check_motion()
	assert(contacts>822)
	print("Starwatch internal rollers | ",contacts," contacts | peak travel error ",worst_slip)
	print("PASS: Orrery | roof index, hand stop, 3:1 shaft, four clock faces, reversal, pause and overdrive")
	game.free()
	quit()
