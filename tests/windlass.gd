extends "res://tests/rim.gd"
## Engage the Windmill's 36-tooth collar through the projected brasswork.
## Compare the guide against the actual key, then follow the 1:1 sails.
var film := OS.get_environment("WINDLASS_FILM")
var cursor
var collar: Node3D
var sails: Node3D
var outlet: Node3D
var post_drive: Node3D
var axle: Node3D
var mesh_error := 0.0
var target: Vector2
var frame := 0
var worst := 0.0

func sample(p: Vector2, down: bool):
	game._process(1.0/30)
	var s = game.state
	var dock: Node3D = game.island.districts.docks[1]
	var pin := dock.find_child("RoofPinion",true,false) as Node3D
	var post := dock.find_child("RoofArbor",true,false) as Node3D
	assert(absf(angle_difference(post.rotation.y,s.shafts[0]))<0.00001)
	var contact := 36*collar.rotation.y+12*pin.rotation.y
	assert(absf(angle_difference(contact,PI))<0.0001)
	assert(absf(angle_difference(pin.rotation.y,post.rotation.y+PI-PI/12))<0.00001)
	assert(absf(angle_difference(collar.rotation.y,-s.shafts[0]/3))<0.0001)
	if collar.is_visible_in_tree():
		assert(outlet.is_visible_in_tree())
		var axis := outlet.position-collar.position
		var angle := atan2(axis.x,axis.z)
		var phase := 36*(angle-collar.rotation.y)+12*(angle+PI-outlet.rotation.y)
		mesh_error = maxf(mesh_error,absf(angle_difference(phase,PI)))
		assert(mesh_error<0.0001)
		assert(absf(axis.length()-game.island.districts.MILL_REACH)<0.00001)
		if post_drive.is_visible_in_tree():
			assert(absf(angle_difference(post_drive.rotation.y,s.shafts[0]))<0.00001)
			var miter: Node3D = dock.find_child("SailMiter",true,false)
			assert(miter.is_visible_in_tree())
			assert(absf(angle_difference(miter.rotation.y,-post_drive.rotation.y))<0.00001)
			assert(miter.global_position.distance_to(post_drive.get_child(0).global_position)<0.00001)
		if axle.is_visible_in_tree():
			assert(absf(angle_difference(axle.rotation.y,-post_drive.rotation.y))<0.00001)
	if game.dial_ready():
		var key := Vector3.BACK.rotated(Vector3.UP,game.windlass_key()*TAU/6)*1.06
		var marker: Vector2 = game.screen_point(collar.to_global(key+Vector3.UP*0.06))
		worst = maxf(worst,marker.distance_to(game.dial_mark()))
		assert(game.dial_mark(s.dial_remaining(1)/3).distance_to(target)<0.02)
	if sails.is_visible_in_tree():
		assert(axle.is_visible_in_tree() and axle.basis.is_equal_approx(sails.basis))
		assert(absf(angle_difference(sails.rotation.y,-s.shafts[0]))<0.0001)
	if film:
		game.hud.mouse = p
		cursor.show_at(p,down)
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(film.path_join("%03d.jpg"%frame),0.98)==OK)
	frame += 1

func check_clearance():
	# Both the hub and the folded sails extend vertically from fixed
	# planes. Bound their swept volumes, including the sail corners.
	var bore := INF
	var top := -INF
	var reach := 0.0
	for vertex in collar.get_child(0).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		bore = minf(bore,Vector2(vertex.x,vertex.z).length())
		top = maxf(top,2.085+vertex.y)
	for vertex in sails.get_child(0).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		reach = maxf(reach,Vector2(vertex.x,vertex.z).length())
	assert(bore*cos(PI/72)>0.74)
	assert(top+0.05<game.island.districts.SAIL_HEIGHT-reach)
	print("Windlass | bore ",bore," | clearance below sail ",game.island.districts.SAIL_HEIGHT-reach-top)

# The moving blue key can project onto a clutch at low pitches.
func check_grip():
	var yaw: float = game.yaw
	var pitch: float = game.pitch
	for elevation in [0.35,0.68,1.09]:
		game.pitch = elevation
		for degrees in range(-180,180,5):
			game.yaw = deg_to_rad(degrees)
			game.update_camera()
			var mark: Vector2 = game.dial_mark()
			assert(is_same(game.hud.target(mark),"rim"))
			button(mark,true)
			assert(game.turning_dial and not game.connected_drag)
			button(mark,false)
	game.pitch = pitch
	game.yaw = yaw
	game.update_camera()

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	if film:
		DirAccess.make_dir_recursive_absolute(film)
		cursor = preload("res://tests/pointer.gd").new()
		game.hud.add_child(cursor)
	var s = game.state
	s.muted = true
	s.levels = [3,2,0,0]
	s.projects[0] = 2
	s.couplings[0] = 1
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.fly_to(1)
	settle()
	var line = game.island.districts.lines[1]
	s.brass = 0
	drag(line.origin,line.ports[0])
	assert(s.order==1 and s.turn_rim(1,8)==5.5)
	game._process(0)
	assert(not game.dial_ready() and s.turn_dial(1,1)==0)
	s.brass = s.order_price()
	game._process(0.01)
	assert(game.dial_ready() and not game.rim_ready())
	collar = game.find_child("Windlass",true,false)
	sails = game.find_child("Sails",true,false)
	outlet = game.find_child("SailPinion",true,false)
	post_drive = game.find_child("SailRiser",true,false)
	axle = game.find_child("SailAxle",true,false)
	check_clearance()
	check_grip()
	roof_strokes()
	await roof_photo("windlass")
	target = game.dial_mark(s.dial_remaining(1)/3)
	for i in 12: await sample(game.dial_mark(),false)
	var start: Vector2 = game.dial_mark()
	assert(game.on_dial(start) and not game.on_dial(game.dial_center()))
	button(start,true)
	assert(game.turning_dial)
	await roof_photo("windlass-held")
	var shaft: float = s.shafts[0]
	var input: float = s.turns[0][0]
	var v: Vector2 = game.dial_vector(start)
	var p := start
	var angle := 0.0
	for i in 55:
		angle += -0.03 if i>=7 and i<13 else 0.03
		p = game.dial_center()+v.rotated(angle)*Vector2(1,sin(game.pitch))
		var before: float = s.shafts[0]
		move(p)
		if not game.dial_ready():
			assert(s.phase_index(4)==1 and is_equal_approx(s.progress(4),0.4))
			assert(s.couplings[0]==1 and game.dial_mark().distance_to(target)<0.02)
			break
		await sample(p,true)
		if i>=7 and i<19: assert(is_equal_approx(before,s.shafts[0]))
		assert(absf(s.shafts[0]-shaft-0.09*(i+1-clampi(i-6,0,12)))<0.0001)
		assert(absf((s.turns[0][0]-input)*s.gearing(1)-(s.shafts[0]-shaft))<0.0001)
	assert(not game.dial_ready() and worst<0.02)
	button(p,false)
	for i in 12: await sample(p,false)
	drag(line.origin,line.ports[1])
	assert(s.couplings[0]==2)
	var released := false
	for i in 300:
		await sample(game.screen_point(line.ports[1]),false)
		if sails.is_visible_in_tree() and not released and s.progress(4)>0.75:
			drag(line.ports[1],line.origin)
			assert(s.couplings[0]==0)
			var stopped: float = s.shafts[0]
			var output: float = s.output_angle
			var progress: float = s.progress(4)
			for j in 24: await sample(game.screen_point(line.origin),false)
			assert(s.shafts[0]==stopped and s.output_angle>output)
			assert(s.progress(4)==progress)
			drag(line.origin,line.ports[1])
			assert(s.couplings[0]==2)
			released = true
		if s.complete(1): break
	assert(released and sails.is_visible_in_tree())
	print("Rear windlass takeoff | peak tooth phase error ",mesh_error)
	for i in 22: await sample(game.screen_point(line.ports[1]),false)
	assert(s.complete(1))
	print("PASS: Windlass | ring to collar to sails | peak key error ",worst," px | ",frame," frames")
	quit()
