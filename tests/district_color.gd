extends "res://tests/workshop_color.gd"
## Freeze each lift with the same camera and geometry for both draws.
## The color ramp must not add geometry or an extra rendering pass.

func counts() -> Vector2i:
	return Vector2i(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))

func inspect_lift(layer: Node3D, finish, name: String):
	var partial: Image = await snapshot()
	var cost := counts()
	if output: assert(partial.save_png(output.path_join(name+".png"))==OK)
	var travel: float = finish.travel
	var originals: Dictionary = finish.originals.duplicate()
	finish.clear()
	var painted: Image = await snapshot()
	assert(cost==counts(),name+" increased rendering cost")
	for part in originals:
		assert(part.material_override==originals[part] and part.material_overlay==null)
	var gain := 0.0
	for y in range(0,partial.get_height(),4):
		for x in range(0,partial.get_width(),4):
			gain += painted.get_pixel(x,y).s-partial.get_pixel(x,y).s
	print(name," | saturation gain ",gain," | draws and primitives ",cost)
	assert(gain>0.5,name+" missing color transition")
	finish.attach([layer])
	finish.sample(travel)

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,3,3,1]
	s.brass = 999999
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.hud.hide()
	var districts = game.island.districts
	var checked := 0
	for region in range(1,6):
		game.island.populate(s)
		game.fly_to(region)
		settle()
		game.automatic = false
		game.zoom = 8.2
		game.focus = districts.docks[region].global_position+Vector3.UP*1.1
		game.pitch = 0.81
		game.update_camera()
		var id := region+3
		for step in s.PROJECTS[region-1].size():
			assert(s.invest(region,step))
			var layer: Node3D = districts.lifts[region][step][0]
			# Count the moving layer alone, independent of shadow quality,
			# renderer and how much of the neighboring city is visible.
			if region==3 and step<2:
				var pieces := layer.find_children("*","MeshInstance3D",true,false).size()
				print("Tideforge lift ",step," | ",pieces," mesh instances")
				assert(pieces>0 and pieces<=[24,56][step],"Check rigid gate and tower batches")
			for t in [0.4,0.8]:
				s.jobs[id].left = s.jobs[id].angle*(1-t)
				game._process(0)
				var name := "district-%d-%d-%02d"%[region,step,roundi(t*100)]
				await inspect_lift(layer,districts.finishes[layer],name)
			s.jobs.erase(id)
			s.projects[region-1] += 1
			game.island.sync_sections(s)
			districts.sample_builds(s)
			assert(districts.finishes.is_empty())
			checked += 1
	assert(checked==18)
	print("PASS: 18 district lifts restore color without extra draws")
	quit()
