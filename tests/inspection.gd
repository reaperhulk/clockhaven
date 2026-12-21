extends SceneTree
## A deterministic set of camera, pointer and shaft probes. Set CAPTURE_DIR
## on a graphical display to save the same poses used for the assertions.
var game
var output := OS.get_environment("CAPTURE_DIR")
var peak_hz := 0.0
var marker := 0.0

func _initialize():
	call_deferred("run")

func capture(title: String):
	game.update_camera()
	if output.is_empty(): return
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if title.begins_with("lift-"):
		var deviation := preload("res://tests/motion.gd").marker_error(game,frame)
		marker = preload("res://tests/motion.gd").marker_angle(game,frame)
		print(title," marker error ",deviation," degrees")
		assert(deviation<4.0,"Sunwheel marker is obscured or out of phase")
	var err := frame.save_png(output.path_join(title+".png"))
	assert(err == OK)

# Compare identical pigment, engraving, light and pose. Only the cut
# normals differ. Measure reflected light and check for clipped highlights.
func check_relief(title: String, finish, worked: Image):
	finish.set_shader_parameter("relief",false)
	for i in 2: await RenderingServer.frame_post_draw
	var flat := root.get_texture().get_image()
	finish.set_shader_parameter("relief",true)
	if output and title in ["wheel-0","bench"]:
		var file := "flat.png" if title=="wheel-0" else "bench-unrolled.png"
		assert(flat.save_png(output.path_join(file))==OK)
	var brighter := 0
	var darker := 0
	var white := 0
	var a := flat.get_data()
	var b := worked.get_data()
	var pixels := flat.get_width()*flat.get_height()
	var stride := a.size()/pixels
	assert(stride in [3,4] and flat.get_format()==worked.get_format())
	for i in range(0,a.size(),stride):
		var change := int(b[i+1])-int(a[i+1])
		if change>8: brighter += 1
		if change < -8: darker += 1
		if change>8 and b[i+2]>=250 and b[i+1]>=250 and b[i]>=250: white += 1
	print(title," relief | lighter ",brighter," darker ",darker," clipped ",white)
	assert(mini(brighter,darker)>pixels*.00025,title)
	assert(white*100<brighter,title)

func near(actual: float, expected: float):
	assert(absf(wrapf(actual-expected,-PI,PI)) < 0.00002, "angle %f expected %f" % [actual,expected])

# Check the actual positions and orientations. A gap in the annulus
# must arrive at each pinion tooth, including after a long offline jump.
func check_race():
	var city = game.island
	var map = city.districts
	var wheels := [city.race_driver]
	near(city.distribution.rotation.y,game.state.output_angle/8.0)
	for region in map.pinions:
		var pin = map.pinions[region]
		if not pin.visible: continue
		var head = map.lines[region].head
		if head.is_visible_in_tree():
			near(head.rotation.y,pin.rotation.y)
			assert((head.global_position-pin.global_position).slide(Vector3.UP).length()<0.00001)
		wheels.append(pin)
	for pin in wheels:
		var radius: Vector3 = pin.global_position-city.distribution.global_position
		assert(absf(radius.y)<0.00001)
		assert(absf(radius.length()-map.PITCH*(144+18))<0.00001)
		var a := atan2(radius.x,radius.z)
		var contact: float = (a-city.distribution.rotation.y)*144+(a+PI-pin.rotation.y)*18
		assert(absf(wrapf(contact-PI,-PI,PI))<0.0002,"Ring gear out of phase")

func check_motion(region: int, slot: int, hand: int, dt: float):
	var s = game.state
	var line = game.island.districts.lines[region]
	var before: float = s.output_angle
	var start: float = s.shafts[region-1]
	var axles := []
	var returns := []
	var drums := []
	for j in 2:
		axles.append(line.shafts[j].global_basis.x)
		drums.append(line.drums[j].global_basis.x)
		returns.append(line.returns[j].global_basis.x)
	var driver := []
	var driven := []
	for pair in line.wheels:
		driver.append(pair[0].rotation.y)
		driven.append(pair[1].rotation.y)
	var drum: float = game.island.cranks[region+3].rotation.y
	game._process(dt)
	var travel: float = s.output_angle-before
	check_race()
	near(line.head.rotation.y,line.phase-s.output_angle)
	near(game.island.cranks[region+3].rotation.y-drum,-travel*s.gearing(slot))
	near(s.shafts[region-1]-start,travel*s.gearing(slot))
	for j in 2:
		var pair = line.wheels[j]
		var delta: float = travel if slot == j+1 else 0.0
		# Measure signed world-space motion around the two journal axes.
		# Both bridge shafts follow the head. Only the clutched pair
		# transmits that motion through the return shaft to the drum.
		var axle: Basis = line.shafts[j].global_basis
		var output: Basis = line.returns[j].global_basis
		near(axles[j].signed_angle_to(axle.x,axle.z),travel)
		near(returns[j].signed_angle_to(output.x,output.z),-delta*s.gearing(j+1))
		var hub: Basis = line.drums[j].global_basis
		near(drums[j].signed_angle_to(hub.x,hub.z),-travel*s.gearing(slot))
		near(line.drums[j].global_position.distance_to(line.plates[j].global_position),0 if hand==j+1 else line.RETURN_GAP)
		near(line.sleeves[j].rotation.z,pair[0].rotation.y)
		near(line.shafts[j].position.z,0.0 if slot==j+1 else -line.GAP)
		near(pair[0].rotation.y-driver[j],delta)
		near(pair[1].rotation.y-driven[j],-delta*s.gearing(j+1))
		peak_hz = maxf(peak_hz,delta*s.LOCAL[j].x/(TAU*dt))

# Ray-test real triangles, including merged static batches. Only geometry
# in front of the selected hardware can mask it. Ignore billboard glows.
static func obscured(node: Node, start: Vector3, end: Vector3) -> bool:
	if node is Node3D and not node.visible: return false
	if node is MeshInstance3D and not node.mesh is QuadMesh:
		var inverse: Transform3D = node.global_transform.affine_inverse()
		var a := inverse*start
		var b := inverse*end
		if node.get_aabb().intersects_segment(a,b) != null:
			var faces: PackedVector3Array = node.mesh.get_faces()
			for j in range(0,faces.size(),3):
				if Geometry3D.segment_intersects_triangle(a,b,faces[j],faces[j+1],faces[j+2]) != null:
					print("Occluder ",node.get_path())
					return true
	for child in node.get_children():
		if obscured(child,start,end): return true
	return false

func check_fittings(line):
	var old_zoom: float = game.zoom
	var old_focus: Vector3 = game.focus
	for zoom in [old_zoom,6.5,3.2]:
		if zoom!=old_zoom:
			game.zoom = zoom
			game.focus = (line.ports[0]+line.ports[1])/2
			game.update_camera()
		for j in 2:
			var tip: Vector2 = game.screen_point(line.ports[j])
			var axis: Vector2 = (tip-game.screen_point(line.ports[1-j])).normalized()
			var outline: PackedVector2Array = game.hud.pair_outline(line,j)
			var badge: Rect2 = game.hud.fitting_rect(tip,axis,outline)
			assert(badge.has_area(),"Missing ratio at zoom "+str(zoom))
			for p in outline: assert(not badge.grow(8).has_point(p))
			for k in 2:
				var center: Vector2 = game.screen_point(line.wheels[j][k].position)
				assert(game.port_at(center)==j+1)
				assert(Geometry2D.is_point_in_polygon(center,outline))
				var target: Vector2 = game.screen_point(line.origin)
				var spans: Array = game.hud.guide_spans(center,target,[outline])
				assert(spans.size()==1 and spans[0][0].distance_to(center)>5)
				assert(spans[0][-1].distance_to(target)<0.1)
				assert(not Geometry2D.is_point_in_polygon(spans[0][0].lerp(target,0.05),outline))
	game.zoom = old_zoom
	game.focus = old_focus
	game.update_camera()

func visit(i: int):
	game.fly_to(i)
	game.flight.custom_step(5)
	var line = game.island.districts.lines[i]
	check_fittings(line)
	assert(line.PAD_TOP < -line.TOOTH_HEIGHT/2)
	for p in [line.origin]+line.ports:
		var screen: Vector2 = game.screen_point(p)
		var ray: Vector3 = game.camera.basis.z
		assert(not obscured(game.island,p+ray*24,p+ray*0.34),"Blocked %d at %s" % [i,screen])
		assert(Rect2(50,138,1180,537).has_point(screen))
	for j in 2:
		assert(game.port_at(game.screen_point(line.ports[j])) == j+1)
		var pair = line.wheels[j]
		assert(is_equal_approx(pair[0].position.distance_to(pair[1].position),0.76))
		var center = game.Districts.location(i)
		var edge := 2.1 if i<3 else 2.62
		assert((line.ports[j]-center).slide(Vector3.UP).length() > edge+0.55)
		assert(line.bearings[j].y+0.142 < pair[0].position.y-0.053)
	assert(line.wheels[0][0].position.distance_to(line.wheels[1][0].position)>0.84)

func check_pins():
	var hud = game.hud
	var original: Vector2 = hud.mouse
	for i in range(1,6):
		var id := "visit"+str(i)
		var source: Vector2 = game.screen_point(game.region_point(i))
		hud.mouse = source
		hud.queue_redraw()
		await RenderingServer.frame_post_draw
		assert(hud.pins.has(id),"Missing "+id)
		var pin: Rect2 = hud.pins[id]
		assert(not pin.grow(1700/game.zoom).has_point(source),"Label covers landmark")
		assert(Rect2(10,105,1260,599).encloses(pin))
		for t in [0.5,1.0]:
			hud.mouse = source.lerp(pin.get_center(),t)
			hud.queue_redraw()
			await RenderingServer.frame_post_draw
			assert(hud.pins.has(id) and hud.target(pin.get_center())==id,"Lost "+id)
		if i>=3:
			assert(hud.target(hud.hits[id].get_center())==id)
			await capture("map-"+game.state.REGIONS[i])
	hud.mouse = Vector2(80,160)
	hud.queue_redraw()
	await RenderingServer.frame_post_draw
	assert(hud.pins.is_empty())
	var crown: Vector2 = game.screen_point(game.state.PLOTS[3]+Vector3.UP*5.5)
	hud.mouse = crown
	await capture("map-Bell")
	var rewind: Rect2 = hud.pins["rewind"]
	assert(not rewind.grow(1200/game.zoom).has_point(crown))
	for t in [0.25,0.5,0.75,1.0]:
		hud.mouse = crown.lerp(rewind.get_center(),t)
		hud.queue_redraw()
		await RenderingServer.frame_post_draw
		assert(hud.pins.has("rewind") and hud.target(rewind.get_center())=="rewind")
	hud.mouse = original
	print("Map pins | five hover paths, shared footer actions and departure")

# Simulate the same camera at 1x, 2x and close zoom, then return to
# the initial pixel density. Changing trim must never move a tooth.
func check_trim():
	var city = game.island
	var original: float = city.pixel_scale
	var pair: Array = city.works_pairs[0]
	var pose: Transform3D = pair[0].global_transform
	for density in [800.0/56,800.0/28,1600.0/28,800.0/8,800.0/28,800.0/56]:
		city.wheel_detail(density)
		for j in 2:
			var radius: float = city.WORKS_PITCH*city.WORKS_TEETH[j]
			var detail := int(density*radius<city.SMALL_RADIUS)
			assert(pair[j].mesh==city.works_castings[j][detail])
			assert(pair[j].mesh.get_aabb().is_equal_approx(city.works_castings[j][0].get_aabb()))
		assert(pair[0].global_transform==pose)
	var race: MeshInstance3D = city.distribution.get_child(0)
	var cutoff: float = city.RACE_UNIT_PX/city.districts.PITCH
	var initial := race.global_transform
	city.wheel_detail(cutoff*0.999)
	var distant := race.mesh
	city.wheel_detail(cutoff*1.001)
	assert(race.mesh.get_faces().size()-distant.get_faces().size()==36*city.districts.RACE_TEETH)
	assert(race.mesh.get_aabb().is_equal_approx(distant.get_aabb()))
	city.wheel_detail(cutoff*0.999)
	assert(race.mesh==distant and race.global_transform==initial)
	city.wheel_detail(original)

func run():
	if output:
		assert(DisplayServer.get_name()!="headless")
		DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	game._process(0.1)
	await capture("bench")
	for i in 6: game.act("wind")
	game.placing = true
	game.island.loose.show()
	game.update_drag(game.screen_point(game.mount_point(0)))
	assert(game.mount_at(game.pointer)==0)
	game.island.sample_builds(s)
	game.hud.queue_redraw()
	await capture("quote")
	game.abort_drag()
	s.brass = 50
	s.levels = [2,0,0,0]
	game.island.populate(s)
	game.act("home")
	game._process(1)
	assert(game.island.mounts[1][0].visible and not game.island.feeds[1][0].visible)
	game.placing = true
	game.island.loose.show()
	game.update_drag(game.screen_point(game.mount_point(1)))
	assert(game.island.loose.position.is_equal_approx(s.PLOTS[1]+Vector3.UP*game.island.SEATED_Y))
	await capture("brassworks-fit")
	game.abort_drag()
	game.act(1)
	game.flight.custom_step(5)
	game._process(1.1)
	assert(game.island.mounts[1][1].visible)
	await capture("brassworks-shaft")
	game._process(24)
	assert(not game.island.mounts[1][0].visible and game.island.feeds[1][0].visible)
	s.brass = 200
	game.act(0)
	game._process(45)
	var map = game.island.districts
	assert(game.region==1 and map.deploying.has(1))
	s.brass = 0
	game.build_project(0,2)
	var rim = game.island.cranks[4]
	var dock = map.docks[1]
	game._process(1.5)
	check_race()
	assert(map.lines[1].visible and not dock.visible and not rim.visible)
	assert(not game.on_rim(game.rim_center()))
	await capture("bridge-fork")
	game._process(0.9)
	assert(rim.visible and dock.visible and dock.scale.x<1)
	assert(game.screen_point(rim.position).distance_to(game.rim_center())<0.01)
	assert(game.on_rim(game.rim_center()+Vector2.RIGHT*game.rim_radius()))
	game.uncouple()
	game._process(2)
	assert(not game.flight.is_running())
	assert(map.deploying.is_empty() and dock.scale.is_equal_approx(Vector3.ONE))
	s.brass = 0
	game.act("home")
	game._process(0.1)
	await capture("first-bridge")
	visit(1)
	game.build_project(0,2)
	assert(s.order==1 and s.jobs.is_empty())
	game._process(1)
	await capture("plan")
	var price: int = s.order_price()
	var balance: float = s.brass
	var motor: float = s.output_angle
	s.turn_rim(1,1.75)
	game._process(0)
	assert(balance==s.brass and price==s.order_price() and motor==s.output_angle)
	assert(game.island.cranks[4].visible)
	await capture("hand-lift")
	game.uncouple()
	assert(not s.order)
	s.brass = 1000000
	game.build_project(0,1)
	game._process(0.01)
	var step := 0
	var hand := 1
	for slot in [1,2,0,1,2]:
		if slot: hand = slot
		if slot: game.build_project(0,slot)
		else: game.uncouple()
		s.shift(slot==2)
		s.wind()
		step += 1
		if step>=3: await capture("lift-start-%d" % slot)
		var start := marker
		var expected := 0.0
		var duration := 0.0
		for j in 36:
			var dt: float = [1.0/30,1.0/60,1.0/144][j%3]
			var rpm: float = s.lift_rpm(4)
			check_motion(1,slot,hand,dt)
			duration += dt
			expected += 0.5*(rpm+s.lift_rpm(4))*dt
		if step>=3 and output:
			await capture("lift-%d" % slot)
			var actual := wrapf(marker-start,-PI,PI)*60/(TAU*duration)
			print("Slot %d | visible %.2f rpm | meter average %.2f rpm" % [slot,actual,expected/duration])
			assert(absf(actual-expected/duration)<0.8)
	game._process(80)
	game.build_project(1,1)
	game._process(60)
	game.act("hand")
	game.build_project(2,1)
	var sails = game.island.districts.docks[1].find_child("Sails",true,false)
	game._process(5)
	assert(not sails.is_visible_in_tree() and s.phase_index(4)==0)
	await capture("windmill-tower")
	while s.jobs.has(4) and not s.phase_index(4): game._process(0.1)
	assert(s.phase_index(4)==1)
	game.build_project(2,2)
	while s.progress(4)<0.92: game._process(0.05)
	assert(s.jobs.has(4) and sails.is_visible_in_tree())
	await capture("windmill-sails")
	game._process(60)
	s.levels = [5,5,5,1]
	s.projects = [3,2,2,3,0]
	s.couplings = [1,2,1,2,0]
	game.island.populate(s)
	game._process(3)
	for i in [2,3,4]:
		visit(i)
		game.build_project(s.projects[i-1],1)
		game._process(3)
		await capture("working-"+s.REGIONS[i])
	game._process(180)
	assert(s.jobs.is_empty())
	s.projects = [3,3,4,4,4]
	s.couplings = [1,2,1,2,1]
	game.island.populate(s)
	game.act("home")
	game._process(4)
	var meridian: Vector2 = game.screen_point(game.Districts.location(5))
	var bell: Vector2 = game.screen_point(s.PLOTS[3])
	assert(absf(meridian.x-bell.x)>110,"The tower masks the Meridian transmission")
	for i in range(1,6):
		var location: Vector3 = game.Districts.location(i)
		var cap: float = [0,6,5.25,3.6,5.3,6.3][i]
		assert(game.screen_point(location+Vector3.UP*cap).y>98)
		assert(game.screen_point(location+Vector3.DOWN*0.4).y<690)
	check_trim()
	await capture("kingdom")
	var crown: Vector2 = game.screen_point(s.PLOTS[3]+Vector3.UP*5.5)
	assert(game.hud.world_hit(crown)=="rewind")
	if output:
		await check_pins()
		for item in ["controls","close"]:
			var press := InputEventMouseButton.new()
			press.position = game.hud.hits[item].get_center()
			press.button_index = MOUSE_BUTTON_LEFT
			press.pressed = true
			game._input(press)
			press.pressed = false
			game._input(press)
			assert(game.controls_open==(item=="controls"))
			if game.controls_open: await capture("controls")
		game.display.window = root
		game.act("display")
		game.hud.queue_redraw()
		await capture("display")
		for i in 3:
			var box: Rect2 = game.hud.hits["aa"+str(i)]
			assert(game.hud.target(box.get_center())=="aa"+str(i))
		game.act("close")
		game.hud.queue_redraw()
	game.automatic = false
	game.pitch = 1.46
	game.zoom = 16
	game.focus = Vector3.ZERO
	await capture("plate")
	check_race()
	map = game.island.districts
	var p: Vector3 = map.pinions[1].position
	game.focus = p*0.89
	game.zoom = 5
	game.yaw = atan2(p.x,p.z)
	game.pitch = 1.25
	await capture("race")
	for i in range(1,6):
		visit(i)
		game._process(0.33)
		await capture(s.REGIONS[i])
	for mode in [true,false]:
		s.shift(mode)
		s.wind()
		for dt in [1.0/144,1.0/30,1.0/60,4.0,28800.0]:
			var start: float = s.output_angle
			var angle: float = game.island.race_driver.rotation.y
			game._process(dt)
			near(game.island.race_driver.rotation.y-angle,start-s.output_angle)
			check_race()
	print("Peak sampled clutch tooth frequency ",peak_hz," Hz")
	assert(peak_hz < 30)
	print("PASS: projected mounts, clutch clearances and rendered shaft travel across shifts")
	quit()
