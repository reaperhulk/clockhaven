extends "res://tests/rim.gd"
## The spindle rises under the player's hand. Verify the marker against
## the deployed mesh and the stationary gold target in screen coordinates.
var film := OS.get_environment("SEAT_FILM")
var cursor
var frame := 0
var target: Vector2
var face: Node3D

func sample(p: Vector2, held: bool):
	game._process(1.0/24)
	if game.dial_ready():
		var s = game.state
		var mark: Vector2 = game.screen_point(face.to_global(Vector3(0,0.21,game.dial_arm())))
		assert(mark.distance_to(game.dial_mark())<0.01)
		assert(target.distance_to(game.dial_mark(s.dial_remaining(5)/5))<0.01)
	if film:
		cursor.show_at(p,held)
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(film.path_join("%03d.jpg"%frame),0.96)==OK)
	frame += 1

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
	s.projects = [3,3,4,4,1]
	s.couplings = [1,1,1,1,1]
	s.brass = 0
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(5)
	settle()
	var map = game.island.districts
	face = map.docks[5].find_child("ZodiacFace",true,false)
	var line = map.lines[5]
	var powered = s.simulation_copy()
	powered.brass = 41400
	assert(powered.invest(5,1,1))
	powered.advance(1)
	assert(powered.turn_rim(5,1,true)==1 and powered.couplings[4]==0)
	powered.release_rim(5)
	assert(powered.couplings[4]==1)
	drag(line.origin,line.ports[0])
	assert(s.order==5 and s.turn_rim(5,15)==7.75)
	s.brass = 28979
	game._process(0)
	assert(not game.dial_ready())
	s.brass = 28980
	game._process(0)
	assert(game.dial_ready())
	target = game.dial_mark(s.dial_remaining(5)/5)
	for i in 18: await sample(game.dial_mark(),false)
	var grip: Vector2 = game.dial_mark()
	button(grip,true)
	assert(game.turning_dial)
	var peak := 0.0
	for i in 24:
		grip = game.dial_mark(minf(0.032,s.dial_remaining(5)/5))
		move(grip)
		await sample(grip,true)
		if i==6:
			var paid = s.simulation_copy()
			paid.brass = paid.order_price()
			paid.advance(0.05,5)
			assert(paid.jobs.has(8) and paid.couplings[4]==0)
			assert(is_equal_approx(paid.progress(8),s.progress(8)))
			assert(paid.turn_dial(0.04,5)>0 and is_equal_approx(paid.shafts[4]-s.shafts[4],0.2))
			paid.release_rim(5)
			assert(paid.couplings[4]==1)
		peak = maxf(peak,grip.distance_to(game.dial_mark()))
		if not game.dial_ready(): break
	button(grip,false)
	assert(peak<0.01)
	print("Dial grip drift ",peak," px, work ",s.progress(8))
	assert(is_equal_approx(s.progress(8),0.35) and not game.dial_ready())
	for i in 12: await sample(grip,false)
	s.brass = s.order_price()
	game._process(0.01)
	assert(game.dial_ready())
	target = game.dial_mark(s.dial_remaining(5)/5)
	for i in 12: await sample(game.dial_mark(),false)
	var p: Vector2 = game.dial_mark()
	button(p,true)
	assert(game.turning_dial)
	var start: float = s.shafts[4]
	var high := 0.0
	var angle := 0.0
	for i in 80:
		var delta := -0.035 if i in range(10,16) else 0.035
		if i==21:
			button(p,false)
			assert(s.couplings[4]==1)
			var released: float = s.shafts[4]
			for j in 8: await sample(p,false)
			assert(s.shafts[4]>released)
			p = game.dial_mark()
			button(p,true)
			assert(game.turning_dial)
			start = s.shafts[4]
			angle = 0.0
			high = 0.0
		var last := high
		angle += delta
		high = maxf(high,angle)
		p = game.dial_center(high-last)+game.dial_vector(p).rotated(delta)*Vector2(1,sin(game.pitch))
		move(p)
		if not game.dial_ready(): break
		await sample(p,true)
		assert(absf(s.shafts[4]-start-5*high)<0.0001)
		assert(s.couplings[4]==0 and s.phase_index(8)==0)
	assert(s.phase_index(8)==1 and s.jobs[8].drag==2)
	assert(s.couplings[4]==1 and is_equal_approx(s.progress(8),0.5))
	assert(game.dial_mark().distance_to(target)<0.01)
	button(p,false)
	for i in 24: await sample(p,false)
	assert(not game.turning_dial and s.progress(8)>0.5)
	print("PASS: rising dial | fixed target, 5:1 back-drive, reversal, inlay handoff | ",frame," frames")
	quit()
