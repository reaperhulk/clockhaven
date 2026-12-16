extends "res://tests/bench.gd"

var wheel: Node3D
var pin: Node3D
var socket: Node3D
var lower: Node3D
var film := OS.get_environment("VIADUCT_FILM")
var cursor
var frame := 0

func capture(p: Vector2, down: bool):
	if not film: return
	cursor.show_at(p,down)
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg(film.path_join("%03d.jpg"%frame),0.97)==OK)
	frame += 1

func check_mesh():
	var angle: float = game.state.shafts[4]
	assert(absf(angle_difference(-angle/2,wheel.rotation.y))<0.0001)
	assert(absf(angle_difference(PI,-64*wheel.rotation.y+12*(PI-pin.rotation.y)))<0.0001)
	assert(absf(angle_difference(PI,-32*socket.rotation.y+12*(PI-lower.rotation.y)))<0.0001)
	assert(absf(angle_difference(lower.rotation.y,pin.rotation.y))<0.0001)
	assert((lower.global_position-pin.global_position).slide(Vector3.UP).length()<0.0001)

func handle() -> Vector2:
	return game.screen_point(wheel.to_global(Vector3(0,0.164,0.65)))

# All visible arches need two seated supports. In dock coordinates
# both ends must lie on the corresponding radial pier faces.
func check_bays(dock: Node3D, assembly):
	var frame := dock.global_transform.affine_inverse()
	var posts := []
	var spans := []
	for i in 16:
		posts.append(dock.find_child("ViaductPier%d"%i,true,false))
		spans.append(dock.find_child("ViaductArch%d"%i,true,false))
	# All bays share just two immutable meshes. Each moving operation
	# still has its own node and a different start on the lift cam.
	for i in range(1,16):
		assert(posts[i]!=posts[0] and posts[i].get_child(0).mesh==posts[0].get_child(0).mesh)
		assert(spans[i]!=spans[0] and spans[i].get_child(0).mesh==spans[0].get_child(0).mesh)
	for step in 101:
		assembly.sample(step/100.0)
		for i in 16:
			if not spans[i].visible: continue
			for k in [i,(i+1)%16]:
				assert(posts[k].visible and is_equal_approx(posts[k].scale.y,1))
	for i in 16:
		for part in [posts[i],spans[i]]:
			var arch: bool = part==spans[i]
			var mid := (i+float(arch)*0.5)*PI/8
			var low := INF
			var high := -INF
			var peak := 0.0
			var mesh: MeshInstance3D = part.get_child(0)
			var buffers := mesh.mesh.surface_get_arrays(0)
			var points: PackedVector3Array = (frame*mesh.global_transform)*buffers[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = buffers[Mesh.ARRAY_INDEX]
			for j in range(0,indices.size(),3):
				var triangle := [points[indices[j]],points[indices[j+1]],points[indices[j+2]]]
				var bottom := minf(triangle[0].y,minf(triangle[1].y,triangle[2].y))
				var top := maxf(triangle[0].y,maxf(triangle[1].y,triangle[2].y))
				peak = maxf(peak,top)
				# Ignore flared bases and capitals above and below the joint.
				if not arch and (bottom>=1.28 or top<0.83): continue
				for p in triangle:
					var angle := angle_difference(mid,atan2(p.x,p.z))
					low = minf(low,angle)
					high = maxf(high,angle)
			assert(absf(peak-(1.29 if arch else 1.535))<0.00001)
			var half: float = PI/16-game.Outer.PIER_HALF if arch else game.Outer.PIER_HALF
			assert(absf(low+half)<0.00001 and absf(high-half)<0.00001)
	assembly.sample(0)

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
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,0]
	s.couplings = [1,1,1,1,1]
	s.brass = 41400
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(5)
	settle()
	var map = game.island.districts
	var dock = map.docks[5]
	var line = map.lines[5]
	wheel = dock.find_child("ViaductCapstan",true,false)
	pin = dock.find_child("ViaductPinion",true,false)
	socket = dock.find_child("SocketWheel",true,false)
	lower = dock.find_child("SocketPinion",true,false)
	check_bays(dock,map.lifts[5][0][1])
	var automatic = s.simulation_copy()
	assert(automatic.invest(5,0,1))
	automatic.advance(0.2)
	assert(automatic.turn_dial(1,5)==0 and automatic.turn_rim(5,10,true)>0)
	automatic.release_rim(5)
	assert(automatic.couplings[4]==1 and automatic.turn_dial(1,5)==1)
	# Already funded at the rim, the entire stroke is over a turn.
	# The guide presents two shorter arcs without releasing the clutch.
	game.state = automatic
	assert(automatic.dial_remaining(5)*automatic.dial_ratio(5)>TAU)
	assert(is_equal_approx(game.hud.guide_travel(),1.25))
	assert(is_equal_approx(automatic.turn_dial(1.25,5),1.25))
	assert(is_equal_approx(game.hud.guide_travel(),5.4) and automatic.couplings[4]==0)
	game.state = s
	s.brass = 0
	drag(line.origin,line.ports[0])
	assert(s.order==5 and s.turn_rim(5,8)==7.5)
	s.brass = 19519
	game._process(0)
	assert(not game.dial_ready() and s.turn_dial(1,5)==0)
	s.brass = 19520
	game._process(0)
	assert(is_equal_approx(wheel.global_position.y,pin.global_position.y))
	assert(is_equal_approx(wheel.global_basis.y.length(),dock.global_basis.y.length()))
	var mark := handle()
	var first_target: Vector2 = game.dial_mark(game.hud.guide_travel())
	for i in 12: await capture(mark,false)
	button(mark,true)
	assert(game.turning_dial)
	var start_angle: float = s.shafts[4]
	for i in 48:
		game._process(1.0/30)
		mark = game.dial_mark(minf(0.05,s.dial_remaining(5)/2))
		move(mark)
		game._process(0)
		assert(first_target.distance_to(game.dial_mark(game.hud.guide_travel()))<0.01)
		check_mesh()
		assert(mark.distance_to(handle())<0.01)
		if i==12:
			var paid = s.simulation_copy()
			paid.brass = paid.order_price()
			paid.advance(0.2,5)
			assert(paid.jobs.has(8) and paid.couplings[4]==0)
			assert(is_equal_approx(paid.shafts[4],s.shafts[4]))
			assert(is_equal_approx(paid.dial_remaining(5),s.dial_remaining(5)+10.8))
			paid.release_rim(5)
			assert(paid.couplings[4]==1)
		await capture(mark,true)
		if not game.dial_ready(): break
	button(mark,false)
	assert(s.order==5 and is_equal_approx(s.shafts[4]-start_angle,4.5))
	assert(not game.dial_ready() and is_equal_approx(s.progress(8),0.4))
	for i in 12: await capture(mark,false)
	s.brass = s.order_price()
	game._process(0.001)
	assert(game.dial_ready() and not game.on_dial(game.dial_center()))
	check_mesh()
	assert(is_equal_approx(game.hud.guide_travel(),15*(0.76-s.progress(8))))
	await photo("winch")
	var p := handle()
	assert(p.distance_to(game.dial_mark())<0.01)
	button(p,true)
	assert(game.turning_dial and game.turning_rim==5)
	var start: float = s.shafts[4]
	game._process(0.35)
	assert(s.shafts[4]==start and s.couplings[4]==0)
	button(p,false)
	assert(s.couplings[4]==1)
	button(p,true)
	var v: Vector2 = game.dial_vector(p)
	# A burst between draws cannot buy extra work, even with regrips.
	for i in 12:
		var end: Vector2 = game.dial_center()+v.rotated(0.6)*Vector2(1,game.view_sine)
		move(end)
		button(end,false)
		button(p,true)
	assert(absf(s.shafts[4]-start-0.28)<0.0001)
	button(p,false)
	game._process(0)
	start = s.shafts[4]
	p = handle()
	button(p,true)
	v = game.dial_vector(p)
	var angle := 0.0
	var peak := 0.0
	for i in 390:
		var dt: float = 1.0/30 if film else 1.0/[30.0,60.0,144.0][i%3]
		game._process(dt)
		angle += dt*(-1.0 if i>=18 and i<28 else 1.0)
		peak = maxf(peak,angle)
		p = game.dial_center()+v.rotated(angle)*Vector2(1,game.view_sine)
		move(p)
		game._process(0)
		check_mesh()
		if film and i%2==0: await capture(p,true)
		if not game.dial_ready(): break
		assert(s.couplings[4]==0)
		assert(absf(s.shafts[4]-start-2*peak)<0.0001)
		assert(handle().distance_to(game.dial_mark())<0.01)
	assert(is_equal_approx(s.progress(8),0.76) and s.couplings[4]==1)
	assert(not game.turning_dial and not game.turning_rim)
	button(p,false)
	assert(is_equal_approx(dock.find_child("ViaductPier15",true,false).scale.y,1))
	await photo("winch-stop")
	drag(line.ports[0],line.origin)
	var paused: float = s.shafts[4]
	game._process(1)
	assert(s.shafts[4]==paused)
	drag(line.origin,line.ports[0])
	if film:
		# Sample the powered finish at 5x speed.
		for i in 96:
			game._process(5.0/30)
			await capture(Vector2(990,560),false)
			if s.projects[4]==1: break
	game._process(60)
	assert(s.projects[4]==1)
	check_mesh()
	game.automatic = false
	game.focus = dock.to_global(Vector3.UP*0.9)
	game.zoom = 7.2
	game.pitch = 0.45
	game.update_camera()
	await photo("viaduct")
	s.brass = 50000
	assert(s.invest(5,1,1))
	var driver = map.drives[5].pinion
	var upper = dock.find_child("ZodiacPinion",true,false)
	var face = dock.find_child("ZodiacFace",true,false)
	for i in 100:
		game._process(0.6)
		var line_to_pin: Vector3 = upper.global_position-face.global_position
		var a := atan2(line_to_pin.x,line_to_pin.z)
		assert(absf(line_to_pin.y)<0.0001)
		assert(absf(line_to_pin.length()-72*game.Outer.DIAL_UNIT)<0.0001)
		assert((driver.global_position-upper.global_position).slide(Vector3.UP).length()<0.0001)
		assert(absf(angle_difference(driver.rotation.y-upper.rotation.y,a))<0.0001)
		var phase: float = 60*(a-face.rotation.y)+12*(a+PI-upper.rotation.y)
		assert(absf(angle_difference(PI,phase))<0.0001)
		assert(absf(angle_difference(-s.shafts[4]/5,face.rotation.y))<0.0001)
		check_mesh()
	assert(s.projects[4]==2)
	await photo("zodiac-drive")
	print("PASS: Viaduct | 32:12:64 phase, projected handle, reversal, stop and motor restart")
	quit()
