extends "res://tests/roof_view.gd"

func handle() -> Vector2:
	var city = game.island
	return game.screen_point(city.mill_lock.to_global(city.LOCK_GRIP))

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [1,0,0,0]
	var city = game.island
	city.populate(s)
	game.act("home")
	game._process(.1)
	drag(game.bench_source(),game.mount_point(0))
	assert(s.workshop_order==0)
	button(grip(0),true)
	for j in 24:
		game._process(1./60)
		move(grip((j+1)*s.seat_limit(0)/24))
	button(grip(s.seat_limit(0)),false)
	assert(not s.can_seat(0) and not s.bearing_ready(0))
	game.hud.timer = 0
	game._process(.1)
	await photo("seated")
	var eta: float = s.funding_seconds(s.drive,7.)
	assert(eta>0 and is_finite(eta))
	game._process(eta-.01)
	assert(not game.band_ready())
	game._process(.02)
	assert(game.band_ready())
	await photo("ready")
	focus_key()
	settle()
	game._process(.01)
	await photo("focus")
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
		if k==9: await photo("half")
	assert(is_equal_approx(s.seated[0],2.2))
	await photo("locked")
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
	await photo("powered")
	game._process(15)
	assert(s.levels[0]==2 and not s.bearing_ready(0))
	print("PASS: mill lock through handoff")
	quit()
