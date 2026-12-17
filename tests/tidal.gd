extends "res://tests/rim.gd"
## Check the actual spindle tips and wheel centers throughout assembly.
var rotor: Node3D
var spindles := []
var gears := []
var dock: Node3D
var upper_tips := {}
var parked := {}
var samples := Vector2i.ZERO

var film := OS.get_environment("TIDAL_FILM")
var running_only := "--running-only" in OS.get_cmdline_user_args()
var frame := 0
var trace: FileAccess

# Project two pitch circles onto the near faces. Output uses logical
# screen coordinates so the optical check can sample any 16:10 capture.
func start_trace(filename: String):
	trace = FileAccess.open(film.path_join(filename),FileAccess.WRITE)
	assert(trace)
	for gear in gears:
		var local := dock.to_local(gear.global_position)
		if local.x<0: continue
		var radius := 0.72 if local.y>1.5 else 0.36
		var center := dock.to_global(local+Vector3.RIGHT*minf(0.15,radius*0.21)*0.5)
		var point: Vector2 = game.screen_point(center)
		var x: Vector2 = game.screen_point(center+Vector3.UP*radius)-point
		var z: Vector2 = game.screen_point(center+Vector3.BACK*radius)-point
		trace.store_csv_line(PackedStringArray([roundi(radius/0.03),point.x,point.y,x.x,x.y,z.x,z.y]))

func capture_coupling():
	if not film: return
	# Hold the projection during the usual return to the overview.
	if game.flight and game.flight.is_running(): game.stop_flight()
	if running_only and not trace: return
	await RenderingServer.frame_post_draw
	var destination := film.path_join("%03d.jpg"%frame)
	assert(root.get_texture().get_image().save_jpg(destination,0.96)==OK)
	frame += 1

func inspect(layer: Node3D):
	var tips := {}
	for bearing in layer.get_children():
		if not bearing.is_visible_in_tree(): continue
		var origin: Vector3 = dock.to_local(bearing.global_position)
		var side := signf(origin.x)
		if is_equal_approx(absf(origin.x),1.51):
			var shaft: MeshInstance3D = bearing.get_child(0)
			var tip := dock.to_local(shaft.to_global(Vector3.DOWN*side*shaft.mesh.height*0.5))
			assert(tip.x*side>=1.51-0.0001 and tip.x*side<=2.30048+0.0001)
			tips[side] = tip
	for gear in gears:
		if not gear.is_visible_in_tree(): continue
		var center := dock.to_local(gear.global_position)
		var side := signf(center.x)
		assert(tips.has(side))
		var face: Vector3 = gear.get_child(0).global_basis.y.normalized()
		assert(face.dot(dock.global_basis.x.normalized())*side>0.999)
		assert(is_zero_approx(center.z))
		if center.y>1.5:
			assert((center+Vector3.RIGHT*side*0.12).distance_to(upper_tips[side])<0.0001)
			continue
		assert(absf(tips[side].y-center.y)<0.0001)
		assert(absf(center.x)>=2.0143 and absf(center.x)+0.06048<=absf(tips[side].x)+0.0001)
		# The journal carries the pinion while it slides out. Measure
		# actual face contact, independently of the cam's timing.
		var gap: float = absf(tips[side].x-center.x)-0.06048-0.075-0.0378
		if gap<=0.0001:
			var axis := dock.to_local(gear.to_global(Vector3.BACK))-center
			assert(is_equal_approx(axis.length(),1.0))
			assert(absf(upper_tips[side].y-center.y-1.08)<0.0001)

func motion():
	var shaft: float = game.state.shafts[2]
	assert(absf(wrapf(rotor.rotation.y+shaft/2,-PI,PI))<0.0001)
	for spindle in spindles:
		assert(spindle.global_basis.z.normalized().dot(rotor.global_basis.z.normalized())>0.999999)
	for gear in gears:
		var upper: bool = dock.to_local(gear.global_position).y>1.5
		if not upper and game.state.projects[2]==3 and game.state.jobs.has(6):
			var x := absf(dock.to_local(gear.global_position).x)
			if x<2.24-0.075-0.0378:
				if not parked.has(gear): parked[gear] = gear.rotation.y
				assert(absf(angle_difference(parked[gear],gear.rotation.y))<0.0001)
				samples.x += 1
				continue
			samples.y += 1
		var angle: float = -shaft/2 if upper else shaft+game.island.mesh_phase(-PI/2,0,24,12)
		assert(absf(wrapf(gear.rotation.y-angle,-PI,PI))<0.0001)

# Sample either side of the axial contact independently of the
# playback frame rate. A parked tooth must enter its gap without a snap.
func check_engagement(layer: Node3D):
	var s = game.state
	var job: Dictionary = s.jobs[6]
	var before: float = s.shafts[2]
	var left: float = job.left
	for fraction in [0.6,0.8499,0.85,0.8501,0.99]:
		job.left = job.angle*(1.0-fraction)
		s.shafts[2] = before+left-job.left
		game._process(0)
		inspect(layer)
		motion()
		if fraction<0.85:
			game.island.tick(0,s,0.25)
			for follower in parked:
				assert(absf(angle_difference(parked[follower],follower.rotation.y))<0.00001)
			game.island.tick(0,s)
		for follower in parked:
			var change := angle_difference(parked[follower],follower.rotation.y)
			if fraction<=0.85: assert(absf(change)<0.00001)
			elif fraction<0.851: assert(absf(change-0.0001*job.angle)<0.00001)
	job.left = left
	s.shafts[2] = before
	game._process(0)
	samples = Vector2i.ZERO

func check_spindles(stage: Array):
	var bore := INF
	for node in stage[0].get_children():
		if is_equal_approx(node.position.y,1.70):
			var bush: MeshInstance3D = node.get_child(0)
			var faces := bush.mesh.get_faces()
			for i in faces.size():
				var a := faces[i]
				var b := faces[i-2 if i%3==2 else i+1]
				bore = minf(bore,Geometry2D.get_closest_point_to_segment(Vector2.ZERO,
					Vector2(a.x,a.z),Vector2(b.x,b.z)).length())
		var spindle: Node3D = node.get_node_or_null("Spindle")
		if spindle: spindles.append(spindle)
	assert(spindles.size()==2 and bore<0.18)
	# Every point passes through the bushing during extension.
	for spindle in spindles:
		var side := signf(dock.to_local(spindle.global_position).x)
		var axis := dock.to_local(spindle.global_position)
		assert(absf(axis.y-1.99)<0.00001 and absf(axis.z)<0.00001)
		var inner := INF
		var outer := -INF
		var keys := 0
		for part in spindle.get_children():
			for p in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var r := Vector2(p.x,p.z).length()
				assert(r<bore)
				var tip := dock.to_local(spindle.to_global(p))
				inner = minf(inner,side*tip.x)
				if side*tip.x>outer:
					outer = side*tip.x
					upper_tips[side] = Vector3(tip.x,axis.y,axis.z)
				if absf(r-0.17)<0.00001: keys += 1
		assert(keys>=64 and absf(inner)<0.0001 and absf(outer-2.36)<0.0001)
	# The deployed and folded profiles must share exactly the same
	# two 32-sided seats. Check every vertex in both blend endpoints.
	var seats := {}
	for part in rotor.get_children():
		var mesh: ArrayMesh = part.mesh
		var open: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var closed: PackedVector3Array = mesh.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX]
		for i in open.size():
			var r := Vector2(open[i].x,open[i].z).length()
			assert(r>=0.16999)
			if r<0.17001:
				assert(open[i].distance_to(closed[i])<0.00001)
				seats[open[i].snapped(Vector3.ONE*0.0001)] = true
			else:
				assert(Vector2(closed[i].x,closed[i].z).length()>0.1799)
	assert(seats.size()==128)

func check_zoom(cam):
	var city = game.island
	var scale_px: float = city.pixel_scale
	var fine: bool = city.force_fine
	var distant := {}
	for scale_factor in [10.0,160.0]:
		cam.sample(0.525)
		city.wheel_detail(scale_factor)
		for gear in gears:
			var part: MeshInstance3D = gear.get_child(0)
			assert(part.mesh.get_blend_shape_count()==1)
			assert(absf(part.get_blend_shape_value(0)-0.5)<0.0001)
			assert(gear.get_parent().get_child_count()==1)
		cam.sample(1.0)
		for gear in gears:
			var mesh: ArrayMesh = gear.get_child(0).mesh
			assert(mesh.get_blend_shape_count()==0)
			var upper: bool = dock.to_local(gear.global_position).y>1.5
			var radius := INF
			for p in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				radius = minf(radius,Vector2(p.x,p.z).length())
			assert(absf(radius-(0.10 if upper else 0.052))<0.00001)
			if not upper: assert(radius*cos(PI/24)>0.049)
			if distant.has(gear):
				assert(mesh.surface_get_array_len(0)>distant[gear])
			else: distant[gear] = mesh.surface_get_array_len(0)
	city.wheel_detail(scale_px,fine)

# Optional 4x inspection reel, 24 frames per second. Drive the actual
# cam through an overload and let the pawl hold until reduction engages.
func film_wheel():
	var s = game.state
	game.automatic = false
	game.hud.hide()
	game.stop_flight()
	game.focus = dock.to_global(Vector3(0,1.91,0))
	game.zoom = 4.12
	game.pitch = 0.30
	for i in 1200:
		if s.progress(6)>=0.26: break
		game._process(1.0/24)
	assert(s.progress(6)>=0.26)
	var restart := -1
	var tail := 0
	var held := -1.0
	for i in 400:
		if s.progress(6)>0.50 and restart<0:
			assert(s.fit(3,2))
			s.shift(true)
			restart = i+40
			print("Overdrive frame ",i)
		if i==restart:
			assert(held>=0 and s.speed==0)
			assert(s.fit(3,1))
			s.shift(false)
			print("Reduction frame ",i)
		game._process(4.0/24)
		if i<restart and s.speed==0:
			if held<0: held = s.shafts[2]
			assert(held==s.shafts[2])
		var progress: float = s.progress(6) if s.projects[2]<3 else 1.0
		game.yaw = lerpf(-0.31,1.16,smoothstep(0.27,1,progress))
		game.update_camera()
		await capture_coupling()
		if s.projects[2]==3:
			tail += 1
			if tail==24: break
	assert(tail==24)
	print("PASS: waterwheel assembly, stall and restart")

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,2,0,0]
	s.couplings = [1,1,1,0,0]
	s.brass = 30000
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(3)
	settle()
	var map = game.island.districts
	dock = map.docks[3]
	rotor = dock.find_child("Paddles",true,false)
	var coupling = map.lifts[3][3]
	for g in game.island.gears:
		if coupling[0].is_ancestor_of(g[0]): gears.append(g[0])
	assert(gears.size()==4)
	var line = map.lines[3]
	drag(line.origin,line.ports[0])
	assert(s.jobs.has(6) and game.rim_ready() and s.phase_index(6)==0)
	if "--wheel" in OS.get_cmdline_user_args():
		if film:
			assert(DisplayServer.get_name()!="headless" and not running_only)
			assert(DirAccess.make_dir_recursive_absolute(film)==OK)
		await film_wheel()
		quit()
		return
	for i in 1200:
		game._process(1.0/24)
		if s.phase_index(6)==1 and game.rim_ready(): break
	assert(s.phase_index(6)==1 and s.progress(6)<0.51)
	check_spindles(map.lifts[3][2])
	# Overdrive at the waterwheel cam exceeds the unboosted motor.
	assert(s.fit(3,2))
	s.shift(true)
	game._process(5)
	assert(s.overloaded() and s.speed==0)
	var stuck: float = s.progress(6)
	var stop: float = s.shafts[2]
	var pose := rotor.global_transform
	game._process(2)
	assert(s.progress(6)==stuck and s.shafts[2]==stop and pose==rotor.global_transform)
	motion()
	assert(s.fit(3,1))
	s.shift(false)
	game._process(1)
	assert(s.progress(6)>stuck and s.shafts[2]>stop)
	motion()
	var angle := -0.25
	button(point(angle),true)
	assert(game.turning_rim==3)
	var start: float = s.shafts[2]
	for i in 24:
		angle += 0.08
		move(point(angle))
		game._process(1.0/24)
		assert(is_equal_approx(s.shafts[2]-start,(i+1)*0.08))
		assert(s.couplings[2]==0)
		motion()
	button(point(angle),false)
	assert(s.couplings[2]==1)
	game._process(90)
	assert(s.projects[2]==3)
	settle()
	drag(line.origin,line.ports[0])
	assert(s.jobs.has(6))
	check_engagement(coupling[0])
	check_zoom(coupling[1])
	for i in 101:
		coupling[1].sample(i*0.01)
		inspect(coupling[0])
	if film:
		assert(DisplayServer.get_name()!="headless")
		DirAccess.make_dir_recursive_absolute(film)
		game.automatic = false
		game.hud.hide()
		game.focus = dock.to_global(Vector3(1.65,1.53,0))
		game.zoom = 4.6
		game.yaw = 1.64
		game.pitch = 0.34
		game.update_camera()
	var waiting := running_only and "--engagement" in OS.get_cmdline_user_args()
	for i in 240:
		game._process(0.25)
		motion()
		await capture_coupling()
		if s.complete(3): break
		if film and waiting and s.progress(6)>=0.70:
			start_trace("waiting.csv")
			for j in 24:
				game._process(1.0/24)
				motion()
				assert(s.progress(6)<0.85)
				trace.store_csv_line(PackedStringArray([frame,s.shafts[2]]))
				await capture_coupling()
			trace.close()
			trace = null
			waiting = false
	if film: start_trace("gears.csv")
	for i in 36:
		game._process(1.0/24)
		motion()
		if film: trace.store_csv_line(PackedStringArray([frame,s.shafts[2]]))
		await capture_coupling()
	if film: trace.close()
	assert(s.complete(3))
	assert(parked.size()==2 and samples.x>20 and samples.y>2)
	print("Follower samples before and after contact ",samples)
	print("PASS: Tidal rim, 2:1 paddle reduction and both supported gear pairs at 101 coupling poses")
	quit()
