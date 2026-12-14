extends "res://tests/bench.gd"
## Compare the same pose at partial and full saturation. No moving camera,
## changing geometry or extra draw pass should influence the comparison.

func snapshot():
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func check_frame(id: int, finish):
	var mid: Image = await snapshot()
	if output: assert(mid.save_png(output.path_join("finish-%d.png"%id))==OK)
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	finish.sample(1)
	var full: Image = await snapshot()
	assert(draws==RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	var gain := 0.0
	for y in range(0,mid.get_height(),4):
		for x in range(0,mid.get_width(),4):
			gain += full.get_pixel(x,y).s-mid.get_pixel(x,y).s
	print("lift ",id," saturation gain ",gain," draws ",draws)
	assert(gain>10)

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	var world = game.island
	s.muted = true
	game.automatic = false
	game.hud.hide()
	for id in [0,1,2,5,3]:
		s.levels = [[0,0,0,0],[2,0,0,0],[3,2,0,0],[3,3,3,0]][mini(id,3)]
		s.projects = [3 if id>=2 else 0,2 if id==5 else (3 if id==3 else 0),0,0,0]
		s.brass = 10000
		assert(s.invest(2,2) if id==5 else s.buy(id))
		world.populate(s)
		game.zoom = 7.2 if id<3 else 8.0
		game.focus = s.PLOTS[mini(id,3)]+Vector3.UP*(1.2 if id<3 else 5.2)
		game.yaw = 0.22
		game.pitch = 0.6
		game.update_camera()
		var finish = world.finishes[id] if id<3 else (world.dial_finish if id==5 else world.roof_finish)
		s.jobs[id].left = s.jobs[id].angle*0.5
		game._process(0)
		world.populate(s)
		game._process(0)
		assert(is_equal_approx(finish.travel,0.5))
		assert(not finish.originals.is_empty())
		for part in finish.originals:
			assert(not world.handle.is_ancestor_of(part) and not world.yoke.is_ancestor_of(part))
			if part.material_override is ShaderMaterial:
				assert(is_equal_approx(part.material_override.get_shader_parameter("saturation"),0.5))
		if id<3:
			for feed in world.feeds:
				assert(finish.originals.has(feed[0].get_child(0))==(id==feed[2]))
		await check_frame(id,finish)
		s.jobs.erase(id)
		if id==5: s.projects[1] += 1
		else: s.levels[id] += 1
		world.sample_builds(s)
		assert(finish.originals.is_empty())
		if id<3:
			assert(s.buy(id))
			world.populate(s,id)
			assert(finish.originals.is_empty())
			s.jobs.erase(id)
	print("PASS: workshop color follows active branches without extra draws")
	quit()
