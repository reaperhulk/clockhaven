extends "res://tests/rim.gd"
## Drive the expanding rotor from the projected paddle surface.
var movie := OS.get_environment("BLADE_FILM")
var cursor
var frame := 0

func capture(p: Vector2, held: bool):
	if not movie: return
	cursor.show_at(p,held)
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg(movie.path_join("%03d.jpg"%frame),0.97)==OK)
	frame += 1

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	if movie:
		DirAccess.make_dir_recursive_absolute(movie)
		cursor = preload("res://tests/pointer.gd").new()
		game.hud.add_child(cursor)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,2,0,0]
	s.couplings = [1,1,1,0,0]
	s.brass = 11000
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(3)
	settle()
	var dock: Node3D = game.island.districts.docks[3]
	var rotor := dock.find_child("Paddles",true,false) as Node3D
	assert(s.invest(3,2))
	var job = s.jobs[6]
	job.left = job.angle*0.22
	s.change_cam(job)
	s.shafts[2] += job.angle*0.78
	game._process(0)
	assert(not game.paddle_ready() and s.pull_paddle(0.1)==0)
	var dt := 1.0/30
	for i in 160:
		game._process(dt)
		await capture(game.paddle_mark(-0.83)+Vector2(-25,20),false)
		if game.paddle_ready(): break
	assert(game.paddle_ready())
	# Leave time to spot the guide before grabbing the moving rotor.
	for i in 18:
		game._process(dt)
		await capture(game.paddle_mark(-0.83)+Vector2(-25,20)*(1-smoothstep(0,17,i)),false)
	var path: PackedVector2Array = game.hud.paddle_path()
	print("Path ",path.size()," wheel ",s.progress(6))
	assert(path.size()==25)
	var from: Vector2 = path[0]
	button(from,true)
	assert(game.pulling_paddle and s.couplings[2]==0)
	var start: float = s.shafts[2]
	var work: float = s.progress(6)
	var face := Vector3(0,game.camera.basis.z.y,game.camera.basis.z.z).normalized()
	var grip := rotor.to_local(dock.to_global(game.PADDLE_CENTER+face.rotated(Vector3.RIGHT,-0.83)))
	var peak := 0.0
	var p := from
	for i in range(1,49):
		game._process(dt)
		var delta := 1.66*i/48
		var next: float = work+delta/(job.angle*s.PADDLE_RATIO)
		var radius := lerpf(0.18,1.45,smoothstep(0.5,1.0,next))
		p = game.screen_point(dock.to_global(game.PADDLE_CENTER+face.rotated(Vector3.RIGHT,delta-0.83)*radius))
		var cash: float = s.brass
		move(p)
		assert(s.brass==cash)
		game._process(0)
		if not game.pulling_paddle: break
		assert(absf(s.shafts[2]-start-2*delta)<0.0001)
		var casting := rotor.get_child(0) as MeshInstance3D
		assert(casting.get_blend_shape_count()==1)
		var actual_radius := lerpf(1.45,0.18,casting.get_blend_shape_value(0))
		var actual: Vector2 = game.screen_point(rotor.to_global(grip*actual_radius))
		peak = maxf(peak,p.distance_to(actual))
		assert(peak<0.02)
		await capture(p,true)
		if i==12:
			var before: float = s.shafts[2]
			move(from)
			move(p)
			assert(is_equal_approx(s.shafts[2],before))
	button(p,false)
	assert(is_equal_approx(s.progress(6),0.92) and s.couplings[2]==1)
	assert(s.pull_paddle(1)==0)
	for i in 40:
		game._process(dt)
		await capture(p+Vector2(i,-i),false)
	assert(s.progress(6)>0.92)
	if not movie:
		for suns in [0,8,64]:
			for hz in [30,60,144]: check_regrip(s,suns,hz)
	print("PASS: unfolding paddles | peak error ",peak," px | ",frame," frames")
	quit()

func check_regrip(s, suns: int, hz: int):
	s.suns = suns
	var job = s.jobs[6]
	job.angle = 26*s.work_factor()
	job.left = job.angle*0.20
	s.couplings[2] = 0
	var dt := 1.0/hz
	game._process(dt)
	var p: Vector2 = game.hud.paddle_path()[0]
	var initial: float = s.shafts[2]
	button(p,true)
	assert(game.pulling_paddle)
	move(p)
	assert(s.shafts[2]==initial)
	# An instantaneous flick consumes only this frame's allowance.
	var end: Vector2 = game.hud.paddle_path()[-1]
	move(end)
	var held: float = s.shafts[2]
	assert(held>initial and held-initial<=8*dt+0.00001)
	game._process(dt)
	move(p)
	move(end)
	button(end,false)
	assert(s.shafts[2]==held and not s.couplings[2])
	# Recover with a slow stroke. The player's open clutch stays open.
	p = game.hud.paddle_path()[0]
	button(p,true)
	assert(game.pulling_paddle)
	var angle: float = game.paddle_angle(p)
	var left: float = s.paddle_remaining()*s.PADDLE_RATIO
	var origin: float = s.progress(6)
	for i in range(1,hz*2+1):
		game._process(dt)
		var travel := minf(left,i*1.5*dt)
		var work: float = origin+travel/(job.angle*s.PADDLE_RATIO)
		var direction := Vector3(0,game.camera.basis.z.y,game.camera.basis.z.z).normalized()
		var local: Vector3 = game.PADDLE_CENTER+direction.rotated(Vector3.RIGHT,angle+travel)*lerpf(0.18,1.45,smoothstep(0.5,1,work))
		move(game.screen_point(game.island.districts.docks[3].to_global(local)))
		assert(absf(s.shafts[2]-held-2*travel)<0.0001)
		if not game.pulling_paddle: break
	assert(not game.pulling_paddle and not s.couplings[2])
	assert(is_equal_approx(s.progress(6),0.92))
