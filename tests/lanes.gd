extends "res://tests/district_color.gd"
## Hold the view below the workshop deck. Scrub one half revolution
## of the output shaft and record the keel, moving rails and vessels.
func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,2,0]
	s.projects = [3,1,0,0,0]
	var city = game.island
	city.populate(s)
	game.act("home")
	game._process(4)
	game.hud.hide()
	game.automatic = false
	game.zoom = 12.4
	game.yaw = 0.18
	game.pitch = 0.28
	game.focus = Vector3(0,-1.58,0)
	game.update_camera()
	var map = city.districts
	s.output_angle = 0
	s.levels[2] = 3
	map.refresh(s,true)
	var film := OS.get_environment("SKY_FILM")
	if film: DirAccess.make_dir_recursive_absolute(film)
	for i in 97:
		s.output_angle = map.LANE_STROKE*i/96.0
		game._process(0)
		if i in [48,72]:
			assert(not game.north.visible)
			await inspect_lift(map.sky_lanes,map.lane_finish,"carrier-%d"%i)
		if film:
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			assert(frame.save_jpg(film.path_join("%03d.jpg"%i),0.98)==OK)
	assert(not map.unfolding and not map.lane_finish)
	await check_ferries(map,s)
	print("PASS: sky lanes restore color without extra draws")
	quit()

# Follow the actual race through two gear changes. The carrier must
# advance with the output even while the flywheel is accelerating.
func check_ferries(map, s):
	var film := OS.get_environment("FERRY_FILM")
	if film: assert(DirAccess.make_dir_recursive_absolute(film)==OK)
	var worst := 0.0
	var ratio: float = float(map.PINION_TEETH)/map.RACE_TEETH
	s.output_angle = (TAU-0.68)/ratio
	game.stop_flight()
	game._process(0)
	for i in 120:
		if i==38: s.shift(true)
		if i==77: s.shift(false)
		var prior: float = s.output_angle
		var start: Vector3 = map.fleet[0].global_position.slide(Vector3.UP)
		game._process(1.0/30)
		var position: Vector3 = map.fleet[0].global_position.slide(Vector3.UP)
		var mate: Vector3 = map.fleet[1].global_position.slide(Vector3.UP)
		var travel: float = (s.output_angle-prior)*ratio
		assert(travel>0 and (position+mate).length()<0.00001)
		worst = maxf(worst,absf(start.signed_angle_to(position,Vector3.UP)-travel))
		if film:
			var t := smoothstep(0,119,i)
			game.focus = position+Vector3.DOWN*1.66
			game.pitch = lerpf(0.78,1.04,t)
			game.yaw = atan2(position.x,position.z)+lerpf(0.47,-0.33,t)
			game.zoom = lerpf(3.4,5.3,t)
			game.update_camera()
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			assert(frame.save_jpg(film.path_join("%03d.jpg"%i),0.99)==OK)
	print("Ferries | peak step error ",worst," rad")
	assert(worst<0.000002)
