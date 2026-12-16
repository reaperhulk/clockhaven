extends "res://tests/orrery.gd"
## Trace a single stroke through the pinion, roof, four clocks and
## three rolling contacts. The second grip moves vertically with the globe.
var pin: Node3D
var sphere: Node3D
var peak := 0.0

func copper(travel := 0.0) -> Vector2:
	var v := Vector3.BACK.rotated(Vector3.UP,travel)*0.29
	return game.screen_point(pin.to_global(v+Vector3.UP*0.053))

func globe() -> Vector2:
	return game.screen_point(sphere.global_position)

# Use the rendered sphere as the reference for the full pickup disk.
func survey_edges():
	var focus: Vector3 = game.focus
	var old := Vector3(game.pitch,game.yaw,game.zoom)
	var mesh: MeshInstance3D
	for child in sphere.get_children():
		if child is MeshInstance3D and child.mesh is SphereMesh:
			mesh = child
			break
	assert(mesh!=null)
	game.focus = sphere.global_position
	var count := 0
	for zoom in [game.CLOSE_ZOOM,3.0,6.0,13.0,22.0]:
		game.zoom = zoom
		for pitch in [0.28,0.65,1.19]:
			game.pitch = pitch
			for yaw in range(-180,180,15):
				game.yaw = deg_to_rad(yaw)
				game.update_camera()
				var radius: float = mesh.mesh.radius*mesh.global_basis.x.length()*800/zoom
				assert(absf(radius-game.globe_radius(game.state.progress(5)))<0.01)
				for i in 8:
					var axis := Vector2.RIGHT.rotated(i*TAU/8)
					var offset := axis*(radius-1)
					var p := globe()+offset
					assert(not game.on_gate(globe()+axis*maxf(23,radius+4)))
					assert(game.hud.target(p)=="rim")
					button(p,true)
					assert(game.gate_start>=0 and game.globe_offset().distance_to(offset)<0.01)
					if not i:
						game.yaw += 0.1
						game.update_camera()
						assert(game.globe_offset().distance_to(offset)<0.01)
						game.yaw = deg_to_rad(yaw)
						game.update_camera()
					button(p,false)
					assert(game.gate_start<0 and game.globe_offset()==Vector2.ZERO)
					count+=1
	print("Globe edge pickups ",count)
	game.focus = focus
	game.pitch = old.x
	game.yaw = old.y
	game.zoom = old.z
	game.update_camera()

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	film = OS.get_environment("GLOBE_FILM")
	if film:
		DirAccess.make_dir_recursive_absolute(film)
		cursor = preload("res://tests/pointer.gd").new()
		game.hud.add_child(cursor)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,0]
	s.projects = [3,2,0,0,0]
	s.couplings = [1,1,0,0,0]
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.fly_to(2)
	settle()
	var dock: Node3D = game.island.districts.docks[2]
	pin = dock.find_child("RoofPinion",true,false)
	roof = dock.find_child("Dome",true,false)
	sphere = dock.find_child("StarGlobe",true,false)
	handle = game.Districts.DOME_GRIP
	s.brass = 1649
	assert(s.stage(2,1) and s.turn_rim(2,8)==6.5)
	game._process(0)
	assert(not game.early_pinion() and s.turn_pinion(1)==0)
	s.brass = 1650
	assert(game.early_pinion() and not game.dial_ready() and s.turn_dial(1)==0)
	if not film: survey_drive("pinion",pin,copper)
	var p := copper()
	for i in 10: await sample(p,false)
	assert(game.on_roof_pinion(p) and game.hud.target(p)=="rim")
	button(p,true)
	assert(game.turning_pinion)
	var initial: float = s.shafts[1]
	var first := p
	for i in range(1,43):
		var tick := i if i<=13 else maxi(13,i-8)
		var turn := minf(2.86,0.086*(i if i<=13 else (26-i if i<=17 else i-8)))
		p = copper(turn+initial-s.shafts[1])
		move(p)
		await sample(p,true)
		assert(absf(s.shafts[1]-initial-minf(2.86,tick*0.086))<0.0001)
		if i<=13 or i>=21: peak = maxf(peak,p.distance_to(copper()))
		if i==10:
			var copy = s.simulation_copy()
			copy.cancel_order()
			assert(copy.turn_pinion(1)==0 and copy.stage(2,2))
			assert(copy.progress(5)==s.progress(5))
			copy.brass = 2900
			assert(copy.turn_pinion(1)==0 and copy.turn_dial(1)>0)
	button(p,false)
	assert(peak<0.01 and first.distance_to(p)>12)
	assert(not game.early_pinion() and not game.dial_ready() and is_equal_approx(s.progress(5),0.36))
	for i in 10: await sample(p,false)
	# Cut only the saving intervals. Sample drivetrain motion throughout.
	for i in 300:
		if s.brass>=2900: break
		game._process(0.1)
	assert(game.dial_ready())
	if not film: survey_drive("roof",pin,copper)
	target = game.dial_mark(s.dial_remaining()/3)
	first = p
	for i in 14:
		p = first.lerp(game.dial_mark(),smoothstep(0,13,i))
		await sample(p,false)
	button(p,true)
	assert(game.turning_dial and not game.turning_pinion)
	if not film:
		# A burst of motion events cannot bypass the shaft governor.
		var before: float = s.shafts[1]
		for i in 6: move(game.dial_mark(0.11*(i+1)))
		assert(absf(s.shafts[1]-before-0.14)<0.00001)
		button(p,false)
		await sample(game.dial_mark(),false)
		button(game.dial_mark(),true)
	for i in 38:
		p = game.dial_mark(minf(0.035,s.dial_remaining()/3))
		move(p)
		await sample(p,true)
		if not game.dial_ready(): break
	button(p,false)
	assert(is_equal_approx(s.progress(5),0.5))
	for i in 300:
		if not s.order: break
		game._process(0.1)
	assert(not s.order)
	assert(game.gate_ready() and s.progress(5)>=s.DIAL_STOP-1e-8)
	first = p
	for i in 45:
		p = first.lerp(globe(),smoothstep(0,40,i))
		await sample(p,false)
	assert(game.gate_ready() and game.on_gate(globe()))
	var offset := Vector2.ZERO
	if not film:
		survey_drive("globe",pin,copper)
		survey_edges()
		game.zoom = 3.0
		game.focus = sphere.global_position
		game.update_camera()
		offset = Vector2(39,-22)
	p = globe()+offset
	button(p,true)
	assert(game.gate_start>0 and not s.couplings[1])
	first = p
	target = game.gate_mark(s.GLOBE_STOP)+offset
	for i in 36:
		p = first.lerp(target,smoothstep(0,35,i))
		move(p)
		await sample(p,true)
		if i<35: peak = maxf(peak,p.distance_to(globe()+game.globe_offset()))
	button(p,false)
	assert(not game.gate_ready() and s.couplings[1]==1 and s.progress(5)>=0.75)
	assert(s.lift_globe(1)==0 and peak<0.01)
	for i in 24: await sample(p+Vector2(i*3,i),false)
	print("PASS: Star globe | peak grip error ",peak," px, ",contacts," contacts, slip ",worst_slip)
	quit()
