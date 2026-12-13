extends "res://tests/rim.gd"
## Check the actual spindle tips and wheel centers throughout assembly.
var rotor: Node3D
var gears := []
var dock: Node3D
var upper_tips := {}

var film := OS.get_environment("TIDAL_FILM")
var running_only := "--running-only" in OS.get_cmdline_user_args()
var frame := 0
var trace: FileAccess

# Project two pitch circles onto the near faces. Output uses logical
# screen coordinates so the optical check can sample any 16:10 capture.
func start_trace():
	trace = FileAccess.open(film.path_join("gears.csv"),FileAccess.WRITE)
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
			assert(tip.x*side>=1.51-0.0001 and tip.x*side<=2.24+0.0001)
			tips[side] = tip
	for gear in gears:
		if not gear.is_visible_in_tree(): continue
		var center := dock.to_local(gear.global_position)
		var side := signf(center.x)
		assert(tips.has(side))
		assert(is_equal_approx(absf(center.x),2.24) and is_zero_approx(center.z))
		if center.y<1.5: assert(center.distance_to(tips[side])<0.0001)
		else: assert(center.distance_to(upper_tips[side])<0.0001)

func motion():
	var shaft: float = game.state.shafts[2]
	assert(absf(wrapf(rotor.rotation.y+shaft/2,-PI,PI))<0.0001)
	for gear in gears:
		var upper: bool = dock.to_local(gear.global_position).y>1.5
		var angle: float = -shaft/2 if upper else shaft+game.island.mesh_phase(-PI/2,0,24,12)
		assert(absf(wrapf(gear.rotation.y-angle,-PI,PI))<0.0001)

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
	assert(s.jobs.has(6) and not game.rim_ready())
	for i in 1200:
		game._process(1.0/24)
		if game.rim_ready(): break
	assert(s.phase_index(6)==1 and s.progress(6)<0.51)
	# Both halves must meet before the paddles deploy.
	for axle in map.lifts[3][2][0].get_children():
		var root_pos := dock.to_local(axle.global_position)
		if root_pos.y<1.9 or absf(root_pos.x)<1: continue
		var side := signf(root_pos.x)
		var inner: MeshInstance3D = axle.get_child(0)
		var outer: MeshInstance3D = axle.get_child(1)
		var tip := dock.to_local(inner.to_global(Vector3.UP*side*inner.mesh.height*0.5))
		assert(tip.distance_to(Vector3.UP*1.99)<0.0001)
		upper_tips[side] = dock.to_local(outer.to_global(Vector3.DOWN*side*outer.mesh.height*0.5))
	assert(upper_tips.size()==2)
	game._process(1)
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
	for i in 240:
		game._process(0.25)
		motion()
		await capture_coupling()
		if s.complete(3): break
	if film: start_trace()
	for i in 36:
		game._process(1.0/24)
		motion()
		if film: trace.store_csv_line(PackedStringArray([frame,s.shafts[2]]))
		await capture_coupling()
	if film: trace.close()
	assert(s.complete(3))
	print("PASS: Tidal rim, 2:1 paddle reduction and both supported gear pairs at 101 coupling poses")
	quit()
