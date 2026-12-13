extends "res://tests/rim.gd"
## Exercise the second pawl through the same pointer events as a player.
## Optional film captures a real-time hand stroke, including the reversal.
var film := OS.get_environment("SUN_FILM")
var frame := 0

func sample(cage: Node3D):
	var phase: float = -game.state.shafts[4]*0.5
	assert(cage.is_visible_in_tree())
	assert(cage.basis.z.normalized().distance_to(Vector3.BACK.rotated(Vector3.UP,phase))<0.0001)
	if film:
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(film.path_join("%03d.jpg"%frame),0.96)==OK)
		frame += 1

func run():
	if film: DirAccess.make_dir_recursive_absolute(film)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,3]
	s.couplings = [1,1,1,1,0]
	s.brass = 86500
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(5)
	settle()
	game._process(0.01)
	var line = game.island.districts.lines[5]
	drag(line.origin,line.ports[1])
	game._process(6)
	assert(s.progress(8)>0.25 and s.progress(8)<0.5)
	drag(line.ports[1],line.origin)
	assert(not game.rim_ready())
	drag(line.origin,line.ports[1])
	var dt := 1.0/24
	for i in 240:
		if s.phase_index(8)==1: break
		game._process(dt)
	assert(s.hand_start(5)==0.5 and s.turn_rim(5,TAU)==0)
	var cage = game.find_child("SolarCage",true,false)
	# The innermost moving band has bosses reaching inward to r=1.32.
	var envelope := 0.0
	for mesh in cage.get_children():
		for vertex in mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			envelope = maxf(envelope,vertex.length())
	assert(envelope>1.2 and envelope<1.26)
	var estimate: float = s.stage_seconds(5,1)
	for i in 18:
		game._process(dt)
		await sample(cage)
	drag(line.ports[1],line.origin)
	assert(game.rim_ready())
	var start: float = s.shafts[4]
	var work: float = s.progress(8)
	var input: float = s.turns[4][1]
	var angle := 2.85
	button(point(angle),true)
	assert(game.turning_rim==5)
	for i in 120:
		var before: float = s.shafts[4]
		var reverse := i>=45 and i<55
		angle += -0.1 if reverse else 0.1
		move(point(angle))
		game._process(dt)
		if reverse: assert(s.shafts[4]==before)
		assert(is_equal_approx(s.turns[4][1]-input,(s.shafts[4]-start)/s.gearing(2)))
		assert(is_equal_approx(s.progress(8),work+(s.shafts[4]-start)/38))
		await sample(cage)
	button(point(angle),false)
	assert(not game.rim_ready() and is_equal_approx(s.progress(8),0.75))
	drag(line.origin,line.ports[0])
	assert(s.couplings[4]==1)
	var remaining: float = s.stage_seconds(5,1)
	assert(remaining<estimate-10)
	for i in 30:
		game._process(dt)
		await sample(cage)
	film = ""
	game._process(remaining)
	assert(s.complete(5))
	await sample(cage)
	print("PASS: Sun core | cage radius %.3f | reduction %.2f s before, %.2f s after hand lift"%[envelope,estimate,remaining])
	game.free()
	quit()
