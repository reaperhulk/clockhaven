extends "res://tests/inspection.gd"
## Check actual mating points through the tour. Restoring a view may
## change framing, but it must never move an installed workshop off its feed.

func photo(title: String):
	if output.is_empty(): return
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	assert(frame.save_png(output.path_join("tour-"+title+".png"))==OK)

func check_drives():
	var city = game.island
	var wheel: Node3D = city.sites[0].find_child("MillWheel",true,false)
	var pinion: Node3D = city.sites[0].find_child("MillPinion",true,false)
	var rest := []
	var height := [0.0,0.0,0.0]
	for i in 3: rest.append(city.sites[i].global_transform)
	game.act("tour")
	for j in range(193):
		game._process(1.0/24 if j else 0.0)
		for i in 3:
			var site: Node3D = city.sites[i]
			var feed: Array = city.feeds[i]
			var axle: Node3D = feed[0]
			assert(site.is_visible_in_tree() and axle.is_visible_in_tree())
			assert(site.global_transform.is_equal_approx(rest[i]))
			var end := site.to_local(axle.to_global(Vector3.BACK*feed[6]))
			assert(end.y>0 and end.y<city.PLINTH_HEIGHT)
			assert(end.slide(Vector3.UP).length()<1.38)
			var lift: Array = city.workshop_lifts[i]
			var top: Vector3 = lift[0].to_global(Vector3.UP*lift[2])
			assert(top.distance_to(lift[1].global_position)<0.0001)
			var y: float = lift[1].position.y
			if j: assert(y>=height[i]-0.00001 and y-height[i]<0.09)
			else: assert(y<1.6)
			height[i] = y
		var delta: Vector3 = wheel.get_parent().to_local(pinion.global_position)
		assert(absf(delta.y)<0.00001 and absf(delta.length()-0.828)<0.00001)
		var bearing := atan2(delta.x,delta.z)
		near(wheel.rotation.y,-game.state.output_angle/2)
		near(city.mill_shaft.rotation.y,-game.state.output_angle)
		near(24*(bearing-wheel.rotation.y)+12*(bearing+PI-pinion.rotation.y),PI)
		var end: Vector3 = city.mill_shaft.to_global(Vector3.UP)
		assert(end.distance_to(city.mill_face.to_global(Vector3(0,-0.18,1.01)))<0.00001)
		if j in [0,24,144,168,192]: await photo("%03d"%j)
	for i in 3: assert(is_equal_approx(city.workshop_lifts[i][0].scale.y,1.0))
	game.act("home")
	game.act("tour")
	game._process(0.8)
	game.act("home")
	for i in 3:
		var lift: Array = city.workshop_lifts[i]
		assert(is_equal_approx(lift[0].scale.y,1.0))
		assert(is_equal_approx(lift[1].position.y,0.3+lift[2]))

# Completing an unrelated job refreshes the scene. A one-frame
# reset of the tower to deck height would cut across the camera.
func check_tower():
	var s = game.state
	s.levels[0] = 4
	s.brass = s.cost(0)
	assert(s.buy(0))
	game.island.populate(s,0)
	s.jobs[0].left = 0.001
	game.act("tour")
	game._process(0.25)
	assert(not s.jobs.has(0) and s.levels[0]==5)
	assert(not game.island.platform.visible and game.island.citadel.position.y==0)
	game.act("home")

func check_funding():
	var s = game.state
	var city = game.island
	s.levels = [3,1,0,0]
	s.projects = [0,0,0,0,0]
	s.brass = s.cost(1)-1
	city.populate(s)
	assert(s.plan_workshop(1))
	game.act("tour")
	assert(1 not in game.tour_sites)
	game._process(0.5)
	assert(s.jobs.has(1) and not city.workshop_lifts.has(1))
	game.act("home")
	game.act("tour")
	assert(1 not in game.tour_sites)
	var start: float = s.output_angle
	for i in 240:
		game._process(0.05)
		assert(is_zero_approx(city.sites[1].position.y))
		if not s.jobs.has(1): break
	assert(s.output_angle>start and s.levels[1]==2)
	assert(is_equal_approx(city.workshop_lifts[1][0].scale.y,1.0))
	game.act("home")

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.levels = [5,5,5,1]
	s.projects = [3,3,4,4,4]
	s.couplings = [1,2,1,2,1]
	s.muted = true
	game.island.populate(s)
	game.act("home")
	game._process(3)
	await check_drives()
	check_tower()
	check_funding()
	print("PASS: seated workshop drives over 193 poses, skip, automatic purchase and live upgrade")
	quit()
