extends "res://tests/north_input.gd"
func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	map = game.north
	const Bench = preload("res://benchmark.gd")
	Bench.prepare_stage(game,"complete")
	Bench.prepare_stage(game,"northreach")
	var chart = map.chart
	s.brass = 200000
	for town in chart.ROUTES: assert(map.sites[town].tram.dispatch(s))
	game._process(40)
	assert(s.deliveries()==4)
	await capture("unlock")
	var crown: Vector2 = map.site_tag(game,9).get_center()
	click(crown,true,false)
	click(crown,false,false)
	settle()
	assert(chart.visible(map,s))
	var work = map.sites[9].works
	print("Globe at ",chart.globe(game))
	await capture("begin")
	click(chart.globe(game),true,false)
	key(KEY_F1)
	assert(game.controls_open and chart.held<0)
	await capture("controls")
	key(KEY_ESCAPE)
	assert(not game.controls_open)
	for i in 4:
		assert(chart.active(s)==i)
		var source: Vector2 = chart.globe(game)
		var path: Array = chart.PATHS[i]
		pull(source,path[0])
		assert(chart.held==-1 and chart.lit(s,i)==0)
		click(source,true,false)
		assert(chart.held==i)
		for j in 6:
			var motion := InputEventMouseMotion.new()
			motion.position = path[j]+Vector2(-4,7)
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			game._input(motion)
			game._process(.06)
			assert(chart.count==j+1)
			if j==2 and i==0: await capture("partial")
		await capture("trace%d"%i)
		click(path[-1],false,false)
		var trip: Dictionary = s.freight[chart.ROUTES[i]]
		assert(trip.has("first_star") and chart.held<0)
		var paused = s.simulation_copy()
		paused.couplings[4] = 0
		paused.advance(120)
		assert(chart.lit(paused,i)==chart.lit(s,i))
		var offline = s.simulation_copy()
		offline.advance_offline(120)
		assert(chart.lit(offline,i)==6)
		var seen := 0
		for frame in 600:
			game._process(1./60)
			var lights: int = chart.lit(s,i)
			if lights==seen: continue
			assert(lights==seen+1)
			var error: float = fposmod(-work.rotor_angle,chart.POST)
			assert(error<.04,"Pin off by "+str(error))
			seen = lights
			if lights==3 and i==0:
				await capture("lighting")
				if OS.get_environment("CHART_TEST_SAVES"):
					assert(s.save_game()==OK)
					var restored = s.get_script().new()
					restored.restore(0)
					assert(chart.lit(restored,i)==3)
			if lights==6: break
		assert(seen==6 and chart.complete(s)==i+1)
		assert(chart.transfer==i and not chart.can_start(game,source))
		game._process(1.3)
	await capture("complete")
	key(KEY_ESCAPE)
	settle()
	await capture("map")
	s.rewind()
	assert(chart.complete(s)==0)
	print("PASS: polar constellations")
	quit()
