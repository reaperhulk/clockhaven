extends "res://tests/roof_view.gd"

func handle() -> Vector2:
	var city = game.island
	return game.screen_point(city.mill_locks[game.state.levels[0]-1].to_global(city.LOCK_GRIP))

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	for level in range(1,5): await exercise(level)
	print("PASS: mill lock through handoff on four wheels")
	quit()

func exercise(level: int):
	game.state = State.new()
	var s = game.state
	s.muted = true
	s.levels = [level,0,0,0]
	var city = game.island
	city.populate(s)
	game.act("home")
	settle()
	var tag := "-"+str(level+1)
	# Check vertical separation under independent rotations, including
	# the raised tab on the wheel below the new casting.
	var ring: AABB = city.mill_locks[0].mesh.get_aabb()
	var gear: AABB = city.mill_wheels[0].mesh.get_aabb()
	var gap: float = city.MILL_STEP+minf(ring.position.y,gear.position.y)-maxf(ring.end.y,gear.end.y)
	assert(gap>.02,str(gap))
	for i in 4:
		assert(city.mill_locks[i].get_parent()==city.mill_wheels[i])
		assert(city.mill_locks[i].mesh==city.mill_locks[0].mesh)
	game._process(.1)
	drag(game.bench_source(),game.mount_point(0))
	assert(s.workshop_order==0)
	assert(is_same(game.hud.target(grip(0)),"seat"))
	button(grip(0),true)
	for j in 24:
		game._process(1./60)
		move(grip((j+1)*s.seat_limit(0)/24))
	button(grip(s.seat_limit(0)),false)
	assert(not s.can_seat(0) and not s.bearing_ready(0))
	game.hud.timer = 0
	game._process(.1)
	await photo("seated"+tag)
	var price: int = s.workshop_grip_price(0)
	assert(price==[7,14,38,71][level-1])
	var eta: float = s.funding_seconds(s.drive,price)
	assert(eta>0 and is_finite(eta))
	game._process(eta-.01)
	assert(not game.band_ready())
	game._process(.02)
	assert(game.band_ready())
	await photo("ready"+tag)
	city_grips()
	focus_key()
	settle()
	game._process(.01)
	await photo("focus"+tag)
	# Check the actual tab against the pointer target around the roof.
	var yaw: float = game.yaw
	var pitch: float = game.pitch
	for tilt in [.5,.85,1.25]:
		game.pitch = tilt
		for i in 8:
			game.yaw = yaw+i*TAU/8
			game.update_camera()
			var c: Vector2 = game.band_center()
			var r: float = game.band_radius()
			var a: float = game.band_grip_angle(c,r)
			assert(handle().distance_to(c+Vector2.from_angle(a)*Vector2(1,game.view_sine)*r)<.05)
			assert(is_same(game.hud.target(handle()),"band"))
	game.yaw = yaw
	game.pitch = pitch
	game.update_camera()
	var spot := handle()
	print("Handle ",spot," target ",game.hud.target(spot))
	assert(is_same(game.hud.target(spot),"band"))
	var start: float = game.band_grip_angle(game.band_center(),game.band_radius())
	var center: Vector2 = game.band_center()
	var scale_px: Vector2 = Vector2(1,game.view_sine)*game.band_radius()
	assert(spot.distance_to(center+Vector2.from_angle(start)*scale_px)<.05)
	button(spot,true)
	assert(game.turning_band and game.seating==0)
	for k in 20:
		game._process(1./60)
		var p: Vector2 = center+Vector2.from_angle(start+.03*(k+1))*scale_px
		move(p)
		assert(handle().distance_to(p)<.05)
		if k==9: await photo("half"+tag)
	assert(is_equal_approx(s.seated[0],2.2))
	await photo("locked"+tag)
	var rest := handle()
	var until: float = s.funding_seconds(s.drive,s.cost(0))
	game._process(until-.001)
	assert(game.turning_band and s.workshop_order==0)
	assert(rest.distance_to(handle())<.01)
	game._process(.002)
	assert(not game.turning_band and s.jobs.has(0))
	assert(rest.distance_to(handle())<.5)
	assert(is_equal_approx(s.roof_share(0),s.BEARING_STOP))
	button(rest,false)
	await photo("powered"+tag)
	game._process(15)
	assert(s.levels[0]==level+1 and not s.bearing_ready(0))
	print("Mill ",level+1," | clearance ",gap," | brass ",price)
	await photo("built"+tag)

# Follow the visible spoke through a rounded mouse path from city zoom.
func city_grips():
	var original = game.state
	var focus: Vector3 = game.focus
	game.focus = game.island.mill_socket(original.levels[0])
	var yaw: float = game.yaw
	var pitch: float = game.pitch
	game.focus += Vector3.UP*30
	game.update_camera()
	assert(not game.mill_guide_visible())
	game.focus -= Vector3.UP*30
	var misses := 0
	var runs := 0
	for tilt in [.5,.85,1.25]:
		game.pitch = tilt
		for i in 8:
			game.yaw = yaw+i*TAU/8
			game.update_camera()
			for hz in [30,60,120]:
				var s = original.simulation_copy()
				game.state = s
				game.island.drive_mill(s)
				var start: float = game.band_grip_angle(game.band_center(),game.band_radius())
				var radius: float = game.band_guide_radius()
				var p: Vector2 = game.mill_tab(start,radius).round()
				assert(radius>game.band_radius() and game.mill_guide_visible())
				assert(is_same(game.hud.target(p),"band"),str([p,game.hud.target(p),game.band_ready(),tilt,i,hz]))
				assert(is_same(game.hud.target(handle()),"band"),str([handle(),game.hud.target(handle()),tilt,i]))
				button(p,true)
				assert(game.turning_band)
				for tick in range(1,hz/2+1):
					game.sample_roof_input(1./hz)
					p = game.mill_tab(start+1.2*tick/hz,radius).round()
					move(p)
				button(p,false)
				if s.bearing_ready(0): misses += 1
				runs += 1
	print("Mill city grips ",runs," | missed ",misses)
	assert(runs==72 and not misses)
	game.focus = focus
	game.state = original
	game.island.drive_mill(original)
	game.yaw = yaw
	game.pitch = pitch
	game.update_camera()
