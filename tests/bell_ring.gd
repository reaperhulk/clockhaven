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

# Compare against the projected enamel marks, independently of the
# ellipse used for picking. Include low pitches and off-center closeups.
func check_indices():
	var zoom: float = game.zoom
	var yaw: float = game.yaw
	var views := 0
	var alternate := 0
	var error := 0.0
	var hidden := 0
	for z in [3,4,6,8,14,20,32]:
		game.zoom = z
		for pitch in [0.35,0.68,1.09,1.4]:
			for offset in [Vector3.ZERO,Vector3.UP*1.25,Vector3.DOWN*1.6,Vector3.BACK*1.7]:
				for degrees in range(0,360,5):
					game.yaw = deg_to_rad(degrees)
					game.update_camera(game.island.bell_ring.global_position+offset,pitch)
					var center: Vector2 = game.band_center()
					var radius: float = game.band_radius()
					if z==8 and offset==Vector3.ZERO:
						# Half a revolution puts the primary behind the airship
						# from the eastern approach. Another mark stays clear.
						game.island.bell_ring.rotation.y = -PI
						if game.ship_covers_index(PI*1.5+game.yaw):
							hidden += 1
							var visible: float = game.band_grip_angle(center,radius)
							assert(is_finite(visible) and not game.ship_covers_index(visible))
						game.island.bell_ring.rotation.y = 0
					var angle: float = game.band_grip_angle(center,radius)
					if not is_finite(angle):
						for j in 12: assert(not game.BAND_VIEW.has_point(marker(j*TAU/12)))
						continue
					var grip := center+Vector2.from_angle(angle)*radius*Vector2(1,game.view_sine)
					assert(game.BAND_VIEW.has_point(grip))
					var miss := grip.distance_to(marker(0))
					if game.BAND_VIEW.has_point(marker(0)) and not game.ship_covers_index(PI/2+game.yaw):
						assert(miss<0.001)
					else:
						alternate += 1
						for j in range(1,12): miss = minf(miss,grip.distance_to(marker(j*TAU/12)))
					if game.ship_covers_index(angle):
						for j in 12:
							if game.BAND_VIEW.has_point(marker(j*TAU/12)):
								assert(game.ship_covers_index(PI/2+game.yaw+j*TAU/12))
					error = maxf(error,miss)
					for j in 16: assert(game.on_band(grip+Vector2.from_angle(j*TAU/16)*10))
					views += 1
	assert(error<0.001 and views>7900 and alternate>500 and hidden>0)
	print("Bell guide | ",views," views, ",alternate," alternate marks, ",hidden," airship overlaps, peak error ",error," px")
	game.zoom = zoom
	game.yaw = yaw
	game.update_camera()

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
		if s.workshop_order==3 and s.bell_fraction()>=s.FRAME_START-1e-8:
			var cancel: Rect2 = game.hud.pins["cancel_plan"]
			assert(not cancel.grow(20).has_point(game.yoke_point(game.yoke_height())))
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
	trial.advance(6.6)
	s.brass = s.cost(3)-trial.brass
	assert(game.band_ready())
	# All ring vertices clear the 1.4 register and the four turrets.
	for part in city.bell_ring.get_children():
		for v in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var r := Vector2(v.x,v.z).length()
			assert(r>1.4 and r<1.58-0.106*1.1)
	if not film: check_indices()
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
	trial = s.simulation_copy()
	trial.brass = 2759
	assert(not trial.raising_bell() and trial.raise_yoke(1)==0)
	trial.brass += 1
	assert(trial.raising_bell() and trial.raise_yoke(NAN)==0)
	var height: float = city.tiers[0].scale.y
	assert(height>0.9999)
	for i in 24: await sample(p.lerp(game.yoke_point(0),smoothstep(0,23,i)))
	assert(s.raising_bell() and s.workshop_order==3)
	p = game.yoke_point(0)
	button(p,true)
	assert(game.hauling)
	var release: Vector2 = game.haul_point(s.frame_extension(s.FRAME_SEAT))+Vector2.UP*14
	for i in 24:
		p = game.yoke_point(0).lerp(release,smoothstep(0,23,i))
		move(p)
		await sample(p,true)
		if i==9:
			button(p,false)
			p = game.yoke_point(game.yoke_height())
			button(p,true)
			assert(game.hauling)
	assert(is_equal_approx(s.bell_fraction(),0.5) and not game.can_haul() and not game.band_ready())
	trial = s.simulation_copy()
	trial.cancel_order()
	assert(trial.plan_workshop(3) and is_equal_approx(trial.bell_fraction(),0.5))
	for i in 60:
		await sample(p,true)
		if s.jobs.has(3): break
	assert(s.jobs.has(3) and game.can_haul())
	var funded: float = s.bell_work()
	var paid_hand: float = s.workshop_hand(3)
	assert(is_equal_approx(paid_hand,s.bell_angle()*s.FRAME_SEAT))
	button(p,false)
	assert(s.bell_work()==funded)
	for i in 9: await sample(p.lerp(game.yoke_point(game.yoke_height()),smoothstep(0,8,i)))
	p = game.yoke_point(game.yoke_height())
	button(p,true)
	assert(game.hauling)
	var from := p
	for i in 30:
		p = from.lerp(game.haul_point(1)+Vector2.UP,smoothstep(0,29,i))
		move(p)
		await sample(p,true)
	button(p,false)
	assert(s.progress(3)>=s.FRAME_END)
	assert(game.band_ready() and s.cap_ready())
	var frame_hand: float = s.workshop_hand(3)
	assert(frame_hand>paid_hand and frame_hand<=s.bell_work())
	var angle: float = -PI/6-game.yaw
	for i in 15: await sample(p.lerp(marker(angle),smoothstep(0,14,i)))
	button(marker(angle),true)
	assert(game.turning_band)
	var previous: float = s.bell_work()
	for i in range(1,46):
		p = marker(angle+i*0.10)
		move(p)
		await sample(p,true)
		var roof: float = s.bell_angle()*(minf(s.CAP_END,s.bell_fraction())-s.FRAME_END)
		assert(absf(angle_difference(-city.bell_ring.rotation.y,stop+roof))<0.00001)
		if i==10: assert(s.bell_work()>previous+0.98)
		if not s.cap_ready(): break
	button(p,false)
	assert(not game.band_ready() and s.progress(3)>=s.CAP_END-1e-8)
	assert(s.workshop_hand(3)>frame_hand and s.workshop_hand(3)<=s.bell_work())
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
