extends "res://tests/rim.gd"
## Wind the shared spring from each bridge, including the final input
## sample on release. The motor under the key must keep its own phase.
var path := OS.get_environment("CAPTURE_DIR")

func world_grip(line, angle: float) -> Vector3:
	return line.origin+Vector3.UP*line.GRIP_Y+Vector3.RIGHT.rotated(Vector3.UP,-angle)*line.GRIP_RADIUS

func grip(line, angle: float) -> Vector2:
	return game.screen_point(world_grip(line,angle))

func photo(name: String):
	if not path: return
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(path.path_join(name+".png"))==OK)

func check_key(region: int):
	var s = game.state
	var line = game.island.districts.lines[region]
	var id := region+3
	s.reserve = 0
	s.crank = 0
	s.stroke = 0
	s.brass = 1000000
	game.fly_to(region)
	settle()
	drag(line.origin,line.ports[0])
	game._process(2)
	assert(s.jobs.has(id) and s.couplings[region-1]==1)
	var cash: float = s.brass
	var motor: float = s.output_angle
	var start: float = line.head.rotation.y
	var drive: float = s.speed
	await photo("wind-"+s.REGIONS[region])
	var ray: Vector3 = game.camera.basis.z
	for i in 24:
		var p := grip(line,TAU*i/24)
		assert(game.on_key(p))
		assert(Rect2(0,105,1280,599).has_point(p))
		var pt := world_grip(line,TAU*i/24)
		assert(not preload("res://tests/inspection.gd").obscured(game.island,pt+ray*24,pt+ray*0.01))
	button(grip(line,0).round(),true)
	for j in range(1,4): move(grip(line,j*TAU/4).round())
	button(grip(line,0).round(),false)
	game._process(0)
	assert(is_equal_approx(s.crank,TAU) and s.reserve==s.CAPACITY)
	assert(s.output_angle==motor and s.brass==cash and line.head.rotation.y==start)
	s.crank = 0
	s.stroke = 0
	s.reserve = 0
	game._process(0)
	var angle := 2.85
	button(grip(line,angle),true)
	assert(game.winding_hub==region and not game.connected_drag)
	move(grip(line,angle+0.6))
	move(grip(line,angle+0.3))
	game._process(0)
	assert(is_equal_approx(s.stroke,0.6) and s.reserve==0)
	assert(is_equal_approx(line.winder.rotation.y,-0.3))
	for j in 12:
		move(grip(line,angle+0.6))
		move(grip(line,angle+0.3))
	assert(s.reserve==0 and is_equal_approx(s.stroke,0.6))
	assert(game.hud.key_clicks==0)
	var unassisted = s.simulation_copy()
	button(grip(line,angle+1.2),false)
	var delta := finish_time(unassisted,region)-finish_time(s.simulation_copy(),region)
	assert(game.hud.key_clicks==1 and absf(game.hud.key_gain-delta)<.011)
	assert(game.hud.key_result(s,region).begins_with("1 click"))
	print(s.REGIONS[region]," single stroke | measured ",delta," forecast ",game.hud.key_gain)
	game._process(0)
	assert(is_equal_approx(s.stroke,1.2-s.CLICK))
	assert(is_equal_approx(s.reserve,s.winding_charge()))
	assert(not game.winding_hub and not game.winding)
	assert(is_equal_approx(line.winder.rotation.y,-1.2))
	assert(s.output_angle==motor and s.brass==cash and line.head.rotation.y==start)
	assert(s.couplings[region-1]==1)
	game._process(0.3)
	assert(s.output_angle>motor and s.speed>drive and s.brass>cash)
	assert(is_equal_approx(line.winder.rotation.y,-1.2))
	angle = 0
	button(grip(line,angle),true)
	assert(game.winding_hub==region)
	for i in range(1,31): move(grip(line,i*0.5))
	game._process(0)
	assert(s.reserve<=s.CAPACITY and not s.accepts_wind())
	button(grip(line,15),false)
	await photo("key-"+s.REGIONS[region])
	drag(line.ports[0],line.ports[1])
	assert(s.couplings[region-1]==2)
	button(grip(line,0),true)
	game._process(100)
	assert(not game.winding_hub and not game.winding)
	button(grip(line,0),false)
	assert(not s.jobs.has(id))
	# Revisit the active district to test the hub beside a working walkway.
	game.fly_to(region)
	settle()
	var ends = game.Districts.bridge_ends(game.Districts.location(region))
	var walk = game.screen_point((ends[0]+ends[1])*0.5)
	assert(game.hud.world_hit(walk)=="visit0")
	button(walk,true)
	button(walk,false)
	assert(game.region==0 and not game.winding)

# Time payment and the actual last lift frame, independently of the
# exact-angle solver used to stop a forecast at a change of cam.
func finish_time(trial, district: int) -> float:
	var project: int = trial.projects[district-1]
	for tick in range(1,18001):
		trial.advance(.01)
		if trial.projects[district-1]>project: return tick*.01
	assert(false,"Unfinished trial")
	return INF

func check_payment():
	for fast in [false,true]:
		for pair in [1,2]:
			var s = preload("res://kingdom.gd").new()
			s.levels = [3,2,0,0]
			s.brass = 100
			s.shift(fast)
			assert(s.stage(1,pair))
			for i in 3:
				var quote: float = s.winding_finish(1)
				var elapsed := finish_time(s.simulation_copy(),1)
				assert(absf(quote-elapsed)<.011)
				assert(s.order==1 and s.brass==100 and s.jobs.is_empty())
				assert(s.wind())

func run():
	check_payment()
	if path: DirAccess.make_dir_recursive_absolute(path)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	assert(game.hud.amount(999949)=="999.9k" and game.hud.amount(1000000)=="1.00M")
	assert(game.hud.amount(109015950000)=="109.02B" and game.hud.amount(-1.0e12)=="-1.00T")
	var s = game.state
	s.levels = [3,2,3,1]
	s.muted = true
	game.island.populate(s)
	game.act("home")
	for region in range(1,6):
		if region==5:
			s.projects[2] = 4
			s.projects[3] = 4
			game.island.populate(s)
		await check_key(region)
	print("PASS: five bridge winders, release, reversal, governor and powered clutch")
	quit()
