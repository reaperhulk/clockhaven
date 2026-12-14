extends "res://tests/rim.gd"
## Track the visible blue inlay and roof arbor through a real pointer stroke.
var film := OS.get_environment("PIER_FILM")
var frame := 0
var cursor
var crown: MeshInstance3D
var arbor: Node3D
var peak := 0.0

func mark() -> Vector2:
	return game.screen_point(crown.to_global(Vector3.UP*crown.get_aabb().end.y))

func sample(p: Vector2, down := false):
	game.hud.mouse = p
	cursor.show_at(p,down)
	game._process(1.0/30)
	var s = game.state
	if s.progress(4)>0.3:
		assert(crown.is_visible_in_tree())
		assert(absf(angle_difference(arbor.rotation.y,s.shafts[0]))<0.0001)
		assert(mark().distance_to(game.gate_mark(s.progress(4)))<0.002)
	if film:
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(film.path_join("%03d.png"%frame))==OK)
		frame += 1

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	if film: DirAccess.make_dir_recursive_absolute(film)
	var s = game.state
	s.muted = true
	s.levels = [3,2,0,0]
	s.projects = [1,0,0,0,0]
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.fly_to(1)
	settle()
	var map = game.island.districts
	var dock: Node3D = map.docks[1]
	crown = dock.find_child("PierCrown",true,false)
	var body: MeshInstance3D = dock.find_child("PierBody",true,false)
	assert(crown.get_parent()==body.get_parent())
	assert(absf(crown.get_aabb().position.y-body.position.y-body.get_aabb().end.y)<0.0001)
	arbor = dock.find_child("RoofArbor",true,false)
	cursor = preload("res://tests/pointer.gd").new()
	game.hud.add_child(cursor)
	s.brass = s.PROJECT_COSTS[0][1]
	assert(s.invest(1,1))
	assert(s.raise_pier(1)==0)
	var job: Dictionary = s.jobs[4]
	job.left = job.angle*0.72
	s.shafts[0] += job.angle*0.28
	s.turns[0][0] += job.angle*0.28/s.gearing(1)
	var p := Vector2(720,515)
	while s.progress(4)<0.33:
		p = p.lerp(game.gate_mark(s.progress(4)),0.18)
		await sample(p)
	var from: float = s.progress(4)
	p = mark()
	assert(game.on_gate(p))
	button(p,true)
	assert(game.gate_start>0 and not s.couplings[0])
	button(p,false)
	assert(s.couplings[0]==1 and is_equal_approx(s.progress(4),from))
	button(p,true)
	assert(not s.couplings[0])
	var fork: float = s.turns[0][0]
	var shaft: float = s.shafts[0]
	for j in 55:
		var t := lerpf(from,s.PIER_STOP,j/54.0)
		p = game.gate_mark(t)
		if j==24:
			move(game.gate_mark(from))
			assert(is_equal_approx(s.progress(4),lerpf(from,s.PIER_STOP,23/54.0)))
		move(p)
		if j<54:
			await sample(p,true)
			peak = maxf(peak,mark().distance_to(p))
			assert(absf(s.turns[0][0]-fork-(s.shafts[0]-shaft)/s.gearing(1))<0.0001)
	assert(peak<0.002 and s.couplings[0]==1 and is_equal_approx(s.progress(4),s.PIER_STOP))
	button(p,false)
	for j in 24: await sample(p.lerp(Vector2(765,410),j/24.0))
	assert(s.progress(4)>s.PIER_STOP and s.raise_pier(1)==0)
	# Completing Roof spires only lowers the automatic camera. Replaying
	# the completion notice after a manual zoom must leave the lens alone.
	game._process(30)
	settle()
	assert(s.projects[0]==2 and game.district_framed and is_equal_approx(game.pitch,0.6))
	game.change_zoom(0.85)
	var view: Transform3D = game.camera.transform
	var lens: float = game.zoom
	game.finish_builds([4])
	settle()
	assert(not game.district_framed and game.zoom==lens and game.camera.transform==view)
	print("PASS: Sunwheel pier | crown error ",peak," px, reverse, fork and powered return")
	quit()
