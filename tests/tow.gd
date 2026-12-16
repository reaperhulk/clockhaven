extends "res://tests/rim.gd"
## Tow one of three rotating balloon masts. Verify the marker against
## the deployed mesh and the stationary gold target in screen coordinates.
var film := OS.get_environment("TOW_FILM")
var cursor
var frame := 0
var target: Vector2
var face: Node3D

func sample(p: Vector2, held: bool):
	game._process(1.0/24)
	if game.dial_ready() and not game.state.quay_drive(4):
		var s = game.state
		var mark: Vector2 = game.screen_point(face.global_position)
		assert(mark.distance_to(game.dial_mark())<0.01)
		assert(target.distance_to(game.dial_mark(s.dial_remaining(4)/6))<0.01)
	assert(game.dial_slip<0.0001)
	if film:
		cursor.show_at(p,held)
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(film.path_join("%03d.jpg"%frame),0.96)==OK)
	frame += 1

# Seen obliquely the mast can project directly over a bridge or gear.
# Exercise the press handler as well as the HUD cursor at each heading.
func check_pickup(s):
	var yaw: float = game.yaw
	var pitch: float = game.pitch
	var shaft: float = s.shafts[3]
	for elevation in [pitch,0.28,0.6,1.14,1.4]:
		game.pitch = elevation
		for heading in 24:
			game.yaw = yaw+heading*PI/12
			game.update_camera()
			for i in 72:
				s.shafts[3] = i*PI/6
				var p: Vector2 = game.dial_mark()
				assert(game.hud.target(p)=="rim")
				button(p,true)
				assert(game.turning_dial)
				button(p,false)
	s.shafts[3] = shaft
	game.yaw = yaw
	game.pitch = pitch
	game.update_camera()
	assert(s.couplings[3]==1)

func launch(s, map):
	# Keep the original grip down through the gap. The next handle must
	# wait for a fresh press, even when the player is still dragging.
	assert(not game.turning_dial)
	for j in 100:
		if game.dial_ready(): break
		await sample(target,true)
		move(target)
		assert(not game.turning_dial and s.couplings[3]==2)
	button(target,false)
	assert(s.quay_drive(4) and game.dial_ready())
	var gear: Node3D = map.drives[4].rim
	var index: int = game.quay_key()
	var local := Vector3.BACK.rotated(Vector3.UP,(index+0.25)*TAU/6)*2.43+Vector3.UP*(0.411-gear.position.y)
	var finish: Vector2 = game.dial_mark(s.dial_remaining(4)/6)
	var p: Vector2 = game.dial_mark()
	assert(game.hud.target(p)=="rim")
	button(p,true)
	assert(game.turning_dial and s.couplings[3]==0)
	var start: float = s.shafts[3]
	for j in 75:
		await sample(p,true)
		assert(game.quay_key()==index)
		assert(game.screen_point(gear.to_global(local)).distance_to(game.dial_mark())<0.01)
		assert(finish.distance_to(game.dial_mark(s.dial_remaining(4)/6))<0.01)
		var next: float = 0.125*(j+1)-(s.shafts[3]-start)
		p = game.dial_mark(minf(s.dial_remaining(4),next)/6)
		move(p)
		if not game.dial_ready(): break
		assert(absf(s.shafts[3]-start-0.125*(j+1))<0.0001)
	assert(is_equal_approx(s.progress(7),0.818))
	assert(p.distance_to(finish)<0.01 and not game.turning_dial and s.couplings[3]==2)
	button(p,false)
	for j in 12: await sample(p,false)
	assert(s.progress(7)>s.RAIL_STOP and not game.dial_ready())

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
	s.projects = [3,3,4,3,0]
	s.couplings = [1,1,1,1,0]
	s.brass = 50000
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(4)
	settle()
	var map = game.island.districts
	var line = map.lines[4]
	drag(line.origin,line.ports[0])
	assert(not game.dial_ready())
	for step in 1400:
		game._process(1.0/24)
		if game.dial_ready() and not s.quay_drive(4): break
	assert(game.dial_ready() and not s.quay_drive(4))
	check_pickup(s)
	# A flick, extra motion packets and a regrip cannot bypass the
	# shared shaft limit. Check before any simulation time elapses.
	for hz in [30,60,120]:
		game._process(1.0/hz)
		var before: float = s.shafts[3]
		var motor: float = s.input_angle
		var brass: float = s.brass
		for press in 2:
			button(game.dial_mark(),true)
			assert(game.turning_dial)
			for packet in 8: move(game.dial_mark(0.08*(packet+1)))
			assert(game.dial_slip*game.dial_radius()>14)
			button(game.dial_mark(),false)
			assert(game.dial_slip==0)
		assert(absf(s.shafts[3]-before-4.0/hz)<0.00001)
		assert(s.input_angle==motor and s.brass==brass)
	face = map.lifts[4][3][0].get_child(game.tow_mast()*2+1).get_node("TowGrip")
	target = game.dial_mark(s.dial_remaining(4)/6)
	for i in 12: await sample(game.dial_mark(),false)
	var p: Vector2 = game.dial_mark()
	button(p,true)
	assert(game.turning_dial)
	var yaw: float = game.yaw
	var zoom: float = game.zoom
	for code in [KEY_RIGHT,KEY_MINUS]:
		var key := InputEventKey.new()
		key.pressed = true
		key.keycode = code
		game._input(key)
	assert(game.yaw==yaw and game.zoom==zoom)
	var start: float = s.shafts[3]
	var high := 0.0
	var angle := 0.0
	var origin: Vector2 = game.dial_vector(p)
	for i in 100:
		var delta := (-1.0 if i in range(10,16) else 1.0)/48
		if i==28:
			var shift := InputEventKey.new()
			shift.keycode = KEY_2
			shift.pressed = true
			game._input(shift)
			assert(not game.turning_dial and s.couplings[3]==2)
			button(p,false)
			var released: float = s.shafts[3]
			for j in 8: await sample(p,false)
			assert(s.shafts[3]>released)
			p = game.dial_mark()
			button(p,true)
			assert(game.turning_dial)
			start = s.shafts[3]
			origin = game.dial_vector(p)
			angle = 0.0
			high = 0.0
		angle += delta
		high = maxf(high,angle)
		p = game.dial_center()+origin.rotated(angle)*Vector2(1,game.view_sine)
		move(p)
		if not game.dial_ready(): break
		await sample(p,true)
		assert(absf(s.shafts[3]-start-6*high)<0.0001)
		assert(s.couplings[3]==0 and s.phase_index(7)==1)
	assert(s.phase_index(7)==1 and s.jobs[7].drag==2)
	assert(s.couplings[3]==2 and is_equal_approx(s.progress(7),0.6))
	assert(game.dial_mark().distance_to(target)<0.01)
	await launch(s,map)
	# On completion the already painted rods join the finished fleet.
	var fleet = map.lifts[4][3][0]
	var paint = preload("res://batch.gd").painted
	var collar_colors := PackedColorArray()
	for part in face.get_children():
		if map.finishes[fleet].originals.get(part)==paint:
			assert(part.material_override==map.finishes[fleet].paints[paint])
			assert(is_equal_approx(part.material_override.get_shader_parameter("saturation"),smoothstep(0,1,s.progress(7))))
			collar_colors = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	assert(collar_colors.size()>0)
	for i in 120:
		if s.complete(4): break
		game._process(0.5)
	assert(s.complete(4) and map.lifts[4][3][1]==null)
	var matched := false
	for part in fleet.get_children():
		if part is MeshInstance3D and part.material_override==paint:
			var colors: PackedColorArray = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
			assert(colors.size()==part.mesh.surface_get_array_len(0))
			for pigment in [collar_colors[0],collar_colors[-1]]:
				assert(colors.count(pigment)>=3*collar_colors.count(pigment))
			matched = true
	assert(matched)
	print("PASS: trade mast | fixed target, 6:1 back-drive, reversal, balloon handoff | ",frame," frames")
	quit()
