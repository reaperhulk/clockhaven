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

# Read the glass itself, away from the center rivet and brass bezel.
func lens(image: Image, seat: Vector3, region: int) -> float:
	var radius := .14 if region==1 else .107
	var brightness := 0.
	for i in 8:
		var sample := seat+Vector3.RIGHT.rotated(Vector3.UP,i*PI/4)*radius*.38
		var p := Vector2i(game.screen_point(sample))
		var color := image.get_pixelv(p)
		brightness += color.r if region==1 else color.b
	return brightness/8

func check_lenses(layer: Node3D, region: int) -> Vector3:
	var map = game.island.districts
	var last := layer.get_child(map.HOUSES-1) as Node3D
	var height: float = last.get_child(0).get_aabb().end.y
	var off := lens(await snapshot(),last.to_global(Vector3.UP*height),region)
	game.state.jobs[region+3].left = 0.
	map.sample_builds(game.state)
	var seat := last.to_global(Vector3.UP*height)
	var on := lens(await snapshot(),seat,region)
	print("Roof lens ",region," | rising ",off," seated ",on)
	assert(on>.8 and off<.55)
	return seat

# Each lamp has an early glass tag so it lights when the roof opens.
# Check that merging the eight lamps preserves every tagged vertex.
func spire_glass(layer: Node3D) -> Vector2i:
	var pieces := 0
	var glass := 0
	for part in layer.find_children("*","MeshInstance3D",true,false):
		var mat: Material = part.material_override
		if not mat is ShaderMaterial or mat.shader!=preload("res://terrace.gdshader"): continue
		pieces += 1
		var colors: PackedColorArray = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		for color in colors:
			if color.a>.01 and color.a<.02: glass += 1
	return Vector2i(pieces,glass)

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
	if "--spires" in OS.get_cmdline_user_args():
		await spires(s,districts)
		print("PASS: spire film")
		quit()
		return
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
			var seat := Vector3.ZERO
			if step==0 and region in [1,2]:
				seat = await check_lenses(layer,region)
			var lamps := Vector2i.ZERO
			if step==1 and region in [1,2]:
				lamps = spire_glass(layer)
				assert(lamps.x==8 and lamps.y>0)
			s.jobs.erase(id)
			s.projects[region-1] += 1
			game.island.sync_sections(s)
			districts.sample_builds(s)
			if lamps.x:
				var merged := spire_glass(layer)
				print("Spire lamps ",region," | ",lamps," to ",merged)
				assert(merged==Vector2i(1,lamps.y))
			if seat!=Vector3.ZERO:
				var baked := lens(await snapshot(),seat,region)
				print("Roof lens ",region," | combined ",baked)
				assert(baked>.8)
			assert(districts.finishes.is_empty())
			checked += 1
	assert(checked==18)
	print("PASS: 18 district lifts restore color without extra draws")
	quit()

# Normal reduction at 10 Hz for spires or 30 Hz for the shutter close-up.
func spires(s, districts):
	var iris := "--iris" in OS.get_cmdline_user_args()
	assert(not output.is_empty() and DirAccess.make_dir_recursive_absolute(output)==OK)
	var frame := 0
	for region in [1,2]:
		s.projects[region-1] = 1
		game.island.populate(s)
		game.fly_to(region)
		settle()
		game.automatic = false
		game.zoom = 4.75 if iris else 5.9
		game.focus = districts.docks[region].global_position+Vector3.UP*(.5 if iris else 1.1)
		game.pitch = 1.07 if iris else .78
		game.yaw = .38
		game.update_camera()
		assert(s.invest(region,1))
		for i in 500:
			game._process(1./30 if iris else .1)
			if iris and s.progress(4)<.045: continue
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			assert(image.save_jpg(output.path_join("%03d.jpg"%frame),.91)==OK)
			frame += 1
			if iris and s.progress(4)>=.235: return
			if s.projects[region-1]>=2 or (region==2 and s.progress(5)>=.52): break
		assert(s.projects[region-1]>=2 or (region==2 and s.progress(5)>=.52))
		print("Spire ",region," through ",frame)
		s.projects[0] = 3
