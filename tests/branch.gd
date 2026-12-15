extends "res://tests/north_input.gd"

func drag_to(p: Vector2):
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._input(motion)

func check_rewards(s):
	for fast in [false,true]:
		for slot in [1,2]:
			var trial = s.simulation_copy()
			trial.drive = fast
			trial.couplings[4] = slot
			for i in range(1,9):
				var preview := N.reward(trial,i)
				var capacity := N.forecast(trial,slot).x
				var income: float = trial.yield_per_turn()
				trial.north[i] = 3
				var gain: float = 100*(trial.yield_per_turn()/income-1)
				var torque := N.forecast(trial,slot).x-capacity
				var expected := "+%.1f N·m at hub"%torque if i%2 else "+%.1f%% brass/turn"%gain
				assert(preview.begins_with(expected))
				assert(N.reward(trial,i)==preview)
				assert(preview.contains("Auto")== (i in [3,4]))

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings.fill(1)
	s.brass = 38500
	s.north[0] = 3
	check_rewards(s)
	game.island.populate(s)
	game._process(0)
	map = game.north
	map.enter(game)
	map.frame(game,false)
	settle()
	var start: Vector2 = map.grip_point(game,0)
	game.hud.mouse = start
	await capture("fork")
	var cash: float = s.brass
	var footer: PackedByteArray
	click(start,true,false)
	for i in [1,2,9]:
		var p: Vector2 = map.point(game,i)
		game.hud.mouse = p
		drag_to(p)
		assert(map.link_target(game,map.held,p)==(i if i<9 else -1))
		assert(s.brass==cash and s.north_site==-1)
		await capture("aim%d"%i)
		if output:
			assert(map.route==PackedInt32Array([0]))
			var image := root.get_texture().get_image()
			var area := Rect2i(321,708,710,53)
			var pixels := image.get_region(area).get_data()
			if i==2: assert(pixels!=footer,"Mint still has the Forge prompt")
			footer = pixels
	click(map.point(game,9),false,false)
	assert(s.north_site==-1 and s.brass==cash and map.held==-1)
	# Commit the other branch even though the first handle is Forge.
	click(start,true,false)
	drag_to(map.point(game,1))
	click(map.point(game,2),false,false)
	assert(s.north_site==2 and s.brass==cash-N.price(s,2))
	if output:
		settle()
		game._process(3.0)
		assert(s.north_site==2 and N.fraction(s,2)>0.05)
		await capture("mint-link")
		# At a fixed pose a close-up should leave the full working
		# area clear. The stage bar lives below it in the footer.
		var viewport := Rect2i(0,100,1280,580)
		var with_hud := root.get_texture().get_image().get_region(viewport)
		game.hud.hide()
		await RenderingServer.frame_post_draw
		var bare := root.get_texture().get_image().get_region(viewport)
		assert(with_hud.get_data()==bare.get_data(),"HUD obscures the moving train")
	print("PASS: branch selection and 32 beacon forecasts")
	quit()
