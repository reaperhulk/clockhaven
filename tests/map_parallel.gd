extends "res://tests/parallel.gd"
## Run the Bell branches from the city camera. Preview both loads
## before committing brass, including the heavier Waterwheel cam.
func pull(id: int, slot: int, reverse := false) -> Vector2:
	var line = game.island.districts.lines[id]
	var hub: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	var gear: Vector2 = game.screen_point(line.wheels[slot-1][0].global_position)
	var end := hub if reverse else gear
	button(gear if reverse else hub,true)
	assert(game.connected_drag==id and game.map_project==game.state.projects[id-1])
	move(end)
	assert(game.map_drop(end)==slot)
	return end

# Inspect the pixels just inside the marker on both projected shafts.
# A stationary circle alone would paint the rim but miss the inner dot.
func check_marks(color: Color):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	for id in [3,4]:
		var line = game.island.districts.lines[id]
		var point: Vector3 = line.origin+Vector3.UP*line.GRIP_Y
		var index: Vector3 = game.island.districts.pinions[id].global_basis.z
		var marker: Vector2 = game.screen_point(point+index*(.72+4*game.zoom/800))
		var center: Vector2 = game.screen_point(point)
		var sample := Vector2i(marker+marker.direction_to(center)*1.8)
		var ink := frame.get_pixelv(sample)
		assert(Vector3(ink.r,ink.g,ink.b).distance_to(Vector3(color.r,color.g,color.b))<.12,str([id,sample,ink,color]))

# Let Tideforge get ahead so the wheel reaches the heavy cam before
# the Trade fleet can release the mast load. Neither fork alone suffices.
func shared_restart():
	var s = game.state
	var hud = game.hud
	s.projects = [3,3,2,3,0]
	s.brass = 150000
	s.speed = 0
	s.shift(true)
	assert(s.invest(3,2,2))
	s.advance(3)
	assert(s.invest(4,3,2))
	game.island.populate(s)
	game.act("home")
	game._process(120)
	await capture("both-stalled")
	assert(s.shared_restart() and not s.can_tap_reduction(3) and not s.can_tap_reduction(4))
	await check_marks(hud.CORAL)
	var center: Vector2 = hud.selector_center()
	assert(hud.selector_visible())
	var tip: String = hud.stall_warning(s,0)[1]
	assert(tip.contains("center gear") and tip.contains("%.1f N·m restarts both"%s.drum_capacity(3,2,false)))
	assert(ThemeDB.fallback_font.get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=480)
	var pose: Transform3D = game.camera.transform
	game.camera.position += game.camera.global_basis.x*game.zoom
	assert(not hud.selector_visible())
	assert(hud.stall_warning(s,0)[1].begins_with("Press X for Torque"))
	game.camera.transform = pose
	var slots: Array = s.couplings.duplicate()
	var funds: float = s.brass
	var shafts: Array = s.shafts.duplicate()
	button(center,true)
	move(center+Vector2(30,0))
	assert(game.camera.transform!=pose)
	move(center)
	button(center,false)
	assert(s.shared_restart() and not game.shared_pick and not game.dragging)
	center = hud.selector_center()
	button(center,true)
	var key := InputEventKey.new()
	key.keycode = KEY_X
	key.pressed = true
	game._input(key)
	assert(not s.drive)
	button(center,false)
	assert(not s.drive)
	game._input(key)
	assert(s.shared_restart())
	button(center,true)
	assert(game.shared_pick)
	button(center,false)
	assert(not game.shared_pick and not s.shared_restart() and not s.drive)
	assert(s.couplings==slots and s.brass==funds and s.shafts==shafts)
	var progress := Vector2(s.progress(6),s.progress(7))
	game._process(.5)
	await capture("both-restarted")
	assert(s.speed>0 and s.progress(6)>progress.x and s.progress(7)>progress.y)

func run():
	var folder := OS.get_environment("BRANCH_SHOTS")
	if folder: DirAccess.make_dir_recursive_absolute(folder)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,0,0,0]
	s.couplings = [1,1,0,0,0]
	s.brass = 8500
	game.island.populate(s)
	game.act("home")
	await capture("before")
	var pose: Transform3D = game.camera.transform
	var end := pull(3,1)
	button(end,false)
	game._process(1)
	assert(s.jobs.has(6) and s.can_fund_in_parallel(4))
	var funds: float = s.brass
	end = pull(4,1,true)
	await capture("saving",end)
	var hud = game.hud
	await check_marks(hud.MINT)
	assert(hud.map_advice(4,1).contains("Floodgates"))
	assert(s.jobs.size()==1 and s.brass==funds and not s.order)
	var finish: float = hud.map_finish(0)
	button(end,false)
	assert(s.order==4 and not game.map_buildable(4))
	var paid: float = s.funding_seconds(s.drive)+.01
	game._process(paid)
	assert(s.jobs.size()==2 and s.couplings[3]==1 and not game.region)
	await capture("together")
	assert(game.camera.transform==pose)
	game._process(finish-paid-.001)
	assert(not s.jobs.is_empty())
	game._process(.002)
	assert(s.jobs.is_empty() and s.projects[2]==1 and s.projects[3]==1)
	# Hold the second connection while the first lift finishes. The quote
	# must turn back into a solo preview, with no extra payment on release.
	s.brass = 100000
	end = pull(4,1)
	button(end,false)
	assert(s.jobs.has(7))
	game._process(.2)
	end = pull(3,1)
	await capture("shared",end)
	assert(hud.lift_paths[0][0].overlap)
	for i in 4:
		game._process(.2)
		await check_marks(hud.MINT)
	game._process(120)
	await capture("solo",end)
	assert(not hud.lift_paths[0][0].overlap and s.jobs.is_empty())
	assert(game.connected_drag==3 and game.map_drop(end)==1)
	funds = s.brass
	button(end,false)
	assert(s.jobs.has(6) and s.brass==funds-s.PROJECT_COSTS[2][1])
	game._process(120)
	assert(s.jobs.is_empty())
	s.projects = [3,3,2,3,0]
	s.brass = 150000
	s.speed = 0
	s.shift(true)
	assert(s.invest(4,3,2))
	game.island.populate(s)
	game.act("home")
	await capture("heavy")
	end = pull(3,2)
	await capture("risk",end)
	await check_marks(hud.CORAL)
	print("Risk ",hud.map_advice(3,2))
	assert(hud.map_advice(3,2).contains("Trade fleet would stall"))
	assert(not is_finite(hud.map_finish(1)))
	var key := InputEventKey.new()
	key.keycode = KEY_X
	key.pressed = true
	game._input(key)
	assert(not s.drive and game.connected_drag==3)
	var line = game.island.districts.lines[3]
	end = game.screen_point(line.wheels[0][0].global_position)
	move(end)
	await capture("reduction",end)
	await check_marks(hud.MINT)
	finish = hud.map_finish(0)
	assert(is_finite(finish))
	funds = s.brass
	button(end,false)
	assert(s.jobs.size()==2 and s.couplings[2]==1 and s.brass==funds-s.PROJECT_COSTS[2][2])
	s.advance(finish-.001)
	assert(not s.jobs.is_empty())
	s.advance(.002)
	assert(s.jobs.is_empty() and s.complete(4))
	await shared_restart()
	game.free()
	print("PASS: overview parallel funding, shared stall forecast and live downshift")
	quit()
