extends SceneTree
## Compare independent kingdoms on the same renderer. Exact frame bytes
## include the sky, shadows, lit metal, gearing, moving parts and HUD.
const Metal = preload("res://metalwork.gd")
var game
var counts := {}
var failed := false
var output := OS.get_environment("CAPTURE_DIR")

func _initialize():
	call_deferred("run")

# Report even single-sample depth ties in the CI log. No threshold
# here, the caller still requires every byte to match.
func report_pixels(title: String, frame: Image, reference: Image):
	if not reference or reference.get_size()!=frame.get_size(): return
	var a := frame.get_data()
	var b := reference.get_data()
	if a.size()!=b.size() or a==b: return
	var stride := a.size()/(frame.get_width()*frame.get_height())
	var changed := 0
	var peak := 0
	for i in range(0,a.size(),stride):
		var delta := 0
		for c in stride: delta = maxi(delta,absi(a[i+c]-b[i+c]))
		if delta==0: continue
		changed += 1
		peak = maxi(peak,delta)
		if changed<=10:
			var pixel := i/stride
			print(title," pixel ",Vector2i(pixel%frame.get_width(),pixel/frame.get_width())," full ",b.slice(i,i+stride)," optimized ",a.slice(i,i+stride))
	print(title," changed pixels ",changed," peak channel difference ",peak)

func shot(title: String):
	game.update_camera()
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	# Read the submitted transforms back, including after changing zoom.
	for socket in game.island.districts.sockets:
		if not socket.is_visible_in_tree(): continue
		var batch: MultiMesh = socket.multimesh
		assert(batch.instance_count==3)
		for i in 3:
			var joint: Node3D = socket.wheels[i]
			assert(batch.mesh==joint.get_child(0).mesh)
			var pose: Transform3D = socket.global_transform*batch.get_instance_transform(i)
			assert(pose.is_equal_approx(joint.global_transform))
	var count := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var frame := root.get_texture().get_image()
	var file := output.path_join("cast-"+title+".png")
	if Metal.full_castings:
		assert(frame.save_png(file)==OK)
		counts[title] = count
		return
	var reference := Image.load_from_file(file)
	if not reference or frame.get_data()!=reference.get_data() or count>=counts[title]:
		report_pixels(title,frame,reference)
		frame.save_png(output.path_join("failed-"+title+".png"))
		printerr("Casting comparison failed in ",title," | primitives ",counts[title]," -> ",count)
		failed = true
		return
	print("Castings ",title," | identical pixels | ",counts[title]," -> ",count)

	if title in ["building","late"]:
		await compare_groups(title,frame,count)
	if title in ["building","late","side","fork","journal","dock-1","dock-3","roof-1","roof-2"]:
		await compare_detail(title,frame,count)

# Compare the shipping renderer with one change at a time. Bridges are
# grouped by default. District and clock parts are separate by default.
func compare_groups(title: String, frame: Image, triangles: int):
	var map = game.island.districts
	assert(map.batched_stage==map.stage and not map.bridge_batches.is_empty())
	var calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	for bridges in [true,false]:
		map.overview_mode(not bridges,not bridges)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var alternate := root.get_texture().get_image()
		var other := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var saved := other-calls if bridges else calls-other
		assert(saved>0 and triangles==int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		assert(frame.get_data()==alternate.get_data())
		print("Bridge draws " if bridges else "Repeated draws ",title," | saved ",saved," | identical pixels and primitive count")
	map.overview_mode(true)

# Keep camera, gear phase and lighting fixed. Compare against the full
# profile independently of the exact check for hidden surfaces above.
func compare_detail(title: String, normal: Image, triangles: int):
	var density: float = game.wheel_density()
	game.island.wheel_detail(density,true)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var fine := root.get_texture().get_image()
	var saved := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))-triangles
	game.island.wheel_detail(density)
	var close := title in ["fork","journal","dock-1","dock-3"] or title.begins_with("roof-")
	var diff := preload("res://benchmark.gd").pixel_difference(normal,fine)
	print("Wheel detail ",title," | saved ",saved," | changed ",diff.changed," | strong ",diff.strong)
	if saved<0 or (close and diff.changed>0) or diff.changed>diff.pixel_count*0.005 or diff.strong>diff.pixel_count*0.0005:
		fine.save_png(output.path_join("fine-"+title+".png"))
		printerr("Unexpected wheel detail change in ",title)
		failed = true

func gallery():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	game.island.districts.compare_instances = not Metal.full_castings
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	var s = game.state
	s.muted = true
	game._process(0.3)
	await shot("initial")
	s.levels = [5,5,5,1]
	game.island.populate(s)
	game.act("home")
	game._process(4)
	await shot("sockets")
	s.projects = [3,3,2,3,0]
	s.couplings = [1,2,1,2,0]
	s.brass = 45000
	assert(s.invest(3,2) and s.invest(4,3))
	game.island.populate(s)
	game._process(12)
	await shot("building")
	game._process(50)
	s.projects = [3,3,4,4,4]
	s.couplings = [1,2,1,2,1]
	game.island.populate(s)
	game.act("home")
	game._process(4)
	await shot("late")
	game.automatic = false
	game.pitch = 0.28
	game.yaw = 0.89
	game.zoom = 20.0
	await shot("side")
	game.pitch = 1.1
	game.zoom = 7.0
	game.focus = Vector3(0,0.5,3.7)
	await shot("near")
	game.zoom = 5
	game.focus = game.island.districts.lines[1].ports[0]
	await shot("fork")
	game.zoom = 3.2
	game.pitch = 0.28
	game.yaw = 2*PI/3
	var pair = game.island.districts.lines[1].wheels[0]
	game.focus = (pair[0].global_position+pair[1].global_position)*0.5
	await shot("journal")
	game.zoom = 13
	game.pitch = 0.6
	game.yaw = 1.3
	game.focus = Vector3(0,3,0)
	await shot("bell")
	game.focus = game.find_child("Orbit0",true,false).global_position-Vector3.UP*0.66
	game.yaw = -0.58
	game.pitch = 0.45
	game.zoom = 5.7
	await shot("starwatch")
	game.focus = game.island.districts.docks[1].to_global(Vector3.UP*3.72)
	game.yaw = -0.39
	game.zoom = 6.8
	await shot("sunwheel")
	game.focus = game.island.districts.docks[5].to_global(Vector3.UP*2)
	game.yaw = -1.3
	game.pitch = 0.4
	game.zoom = 7.0
	await shot("meridian")
	game._process(0.7)
	await shot("turning")
	for id in [1,3]:
		var drive = game.island.districts.drives[id]
		game.yaw = drive.DIRECTIONS[id-1]-0.27
		game.pitch = 0.45
		game.zoom = 2.8
		game.focus = drive.pinion.global_position
		await shot("dock-%d"%id)
	for id in [1,2]:
		var pin: Node3D = game.island.districts.docks[id].find_child("RoofPinion",true,false)
		game.focus = pin.global_position-Vector3.BACK*0.5
		game.yaw = -0.45
		game.pitch = 0.52
		game.zoom = 3.6
		await shot("roof-%d"%id)
	# Isolate a single face so the adjacent dial and tower cannot
	# hide a gap between the backing plate and the chapter ring.
	var face: Node3D = game.island.faces[0]
	for part in game.island.find_children("*","GeometryInstance3D",true,false):
		if not face.is_ancestor_of(part): part.hide()
	game.focus = game.island.clocks[0].dial.global_position
	game.pitch = 0.28
	game.zoom = 3.2
	game.yaw = 0
	await shot("chapter")
	game.yaw = 1.52
	await shot("chapter-edge")
	game.yaw = 1.73
	await shot("chapter-rear")
	game.yaw = PI
	await shot("chapter-back")
	game.free()
	# Look over the rising cradle toward the copper input at the
	# lowest requested elevation, in addition to the finished Sun.
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,2]
	game.automatic = false
	game.region = 5
	s.brass = 49000
	game.island.populate(s)
	assert(s.stage(5,1) and s.turn_rim(5,12)>0)
	assert(s.turn_dial(1,5)>0 and s.turn_pinion(2,5)>0)
	game._process(0)
	game.focus = game.region_point(5)
	game.yaw = TAU*16/24
	game.pitch = 0.28
	game.zoom = 7.0
	# Isolate the dock as with the chapter ring. Otherwise a second
	# city's buildings behind the HUD can dominate this comparison.
	var dock: Node3D = game.island.districts.docks[5]
	for part in game.island.find_children("*","GeometryInstance3D",true,false):
		if not dock.is_ancestor_of(part): part.hide()
	game.hud.hide()
	await shot("cradle")
	# Also compare the raised dial and cradle alone. The bronze
	# support and deck are shared with other Meridian views.
	var lifts = game.island.districts.lifts[5]
	for part in dock.find_children("*","GeometryInstance3D",true,false):
		if not lifts[1][0].is_ancestor_of(part) and not lifts[2][0].is_ancestor_of(part):
			part.hide()
	await shot("cradle-drive")
	game.free()

func run():
	if not output or DisplayServer.get_name()=="headless":
		printerr("Set CAPTURE_DIR and use a graphical display for casting checks")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(output)
	# Fresh processes keep the renderer's resource allocation order
	# identical, including the order of depth ties at edge samples.
	Metal.full_castings = "--reference" in OS.get_cmdline_user_args()
	var path := output.path_join("primitives.json")
	if not Metal.full_castings:
		counts = JSON.parse_string(FileAccess.get_file_as_string(path))
	await gallery()
	if failed:
		quit(1)
		return
	if Metal.full_castings:
		var file := FileAccess.open(path,FileAccess.WRITE)
		file.store_string(JSON.stringify(counts))
		file.close()
		print("PASS: full castings reference")
	else:
		print("PASS: identical rendered poses with fewer submitted primitives")
	quit()
