extends "res://tests/rim.gd"
## Drive the outside register, then follow the same lift onto the frame.
var film := OS.get_environment("BELL_RING_FILM")
var frame := 0
var cursor
var peak := 0.0

func marker(a: float) -> Vector2:
	var city = game.island
	var offset: Vector3 = Vector3.BACK.rotated(Vector3.UP,-a)*city.BELL_RING_RADIUS
	return game.screen_point(city.bell_ring.global_position+offset+Vector3.UP*city.BELL_RING_FACE)

func sample(p: Vector2, down := false):
	game.hud.mouse = p
	cursor.show_at(p,down)
	game._process(1.0/30)
	var s = game.state
	var city = game.island
	var tip: Vector3 = city.bell_ring.to_global(Vector3(0,city.BELL_RING_FACE,city.BELL_RING_RADIUS))
	if game.turning_band and not s.jobs.has(3):
		peak = maxf(peak,p.distance_to(game.screen_point(tip)))
		assert(peak<0.01)
	if film:
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(film.path_join("%03d.jpg"%frame),0.98)==OK)
		frame += 1

func check_payment(s):
	var trial = s.simulation_copy()
	var work: float = trial.bell_work()
	trial.cancel_order()
	assert(trial.turn_bell_ring(work+1)==0 and trial.plan_workshop(3))
	assert(trial.bell_work()==work)
	trial.brass = trial.cost(3)
	trial.advance(0.05)
	assert(trial.bell_work()>work and trial.bell_ring_ready())
	assert(trial.turn_bell_ring(work)==0)
	var motor: float = trial.bell_work()-work
	assert(is_equal_approx(trial.turn_bell_ring(work+1),1-motor))
	assert(trial.turn_bell_ring(INF)==0 and trial.turn_bell_ring(100)>0)
	assert(trial.raising_bell() and not trial.bell_ring_ready())

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	if film: DirAccess.make_dir_recursive_absolute(film)
	cursor = preload("res://tests/pointer.gd").new()
	game.hud.add_child(cursor)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,0]
	s.projects = [3,3,0,0,0]
	s.couplings = [1,1,0,0,0]
	var city = game.island
	city.populate(s)
	game.act("home")
	game._process(2)
	s.brass = 1724
	drag(game.bench_source(),game.mount_point(3))
	assert(s.seat(3,10)>0)
	city.update_bell(s)
	assert(city.bell_insert.is_visible_in_tree())
	game.focus = city.bell_ring.global_position-Vector3.UP*0.6
	game.change_zoom(8/game.zoom)
	game._process(0)
	assert(not game.band_ready() and s.turn_bell_ring(10)==0)
	s.brass = 1725
	var paid = s.simulation_copy()
	assert(game.band_ready())
	var trial = s.simulation_copy()
	trial.brass = 0
	trial.advance(3.8)
	s.brass = s.cost(3)-trial.brass
	assert(game.band_ready())
	# All ring vertices clear the 1.4 register and the four turrets.
	for part in city.bell_ring.get_children():
		for v in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var r := Vector2(v.x,v.z).length()
			assert(r>1.4 and r<1.58-0.106*1.1)
	var p := marker(0)
	for i in 12: await sample(p)
	assert(game.hud.target(p)=="band")
	button(p,true)
	assert(game.turning_band)
	var stop: float = s.bell_angle()*(s.FRAME_START-s.SEAT_LIMIT)
	for i in range(1,91):
		p = marker(stop*i/90)
		move(p)
		await sample(p,true)
		if i==35:
			check_payment(s)
			var work: float = s.bell_work()
			move(marker(stop*30/90))
			move(p)
			assert(s.bell_work()==work)
	button(p,false)
	assert(not game.band_ready() and s.workshop_order==3 and not s.jobs.has(3))
	assert(is_equal_approx(s.seated[3],s.bell_angle()*s.FRAME_START))
	var height: float = city.tiers[0].scale.y
	assert(height>0.9999)
	for i in 24: await sample(p.lerp(game.yoke_point(0),smoothstep(0,23,i)))
	assert(s.raising_bell())
	p = game.yoke_point(game.yoke_height())
	button(p,true)
	assert(game.hauling)
	var from := p
	for i in 30:
		p = from.lerp(game.yoke_point(1)+Vector2.UP,smoothstep(0,29,i))
		move(p)
		await sample(p,true)
	button(p,false)
	assert(s.progress(3)>=s.FRAME_END)
	for i in 12: await sample(p+Vector2(i*4,0))
	# Replay with the grip held through payment and a long pause.
	game.state = paid
	paid.brass = paid.cost(3)-1
	city.populate(paid)
	game._process(0)
	button(marker(0),true)
	assert(game.turning_band)
	move(marker(0.1))
	game._process(0.2)
	assert(game.turning_band and paid.jobs.has(3))
	for i in 30: game._process(1.0/30)
	var work: float = paid.bell_work()
	move(marker(0.27))
	assert(paid.bell_work()>work and paid.bell_work()<=work+0.17)
	button(marker(0.27),false)
	assert(not game.turning_band)
	print("PASS: Bell ring | peak pointer error ",peak," px, clearances, funding and yoke")
	quit()
