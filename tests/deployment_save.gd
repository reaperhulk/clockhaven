extends SceneTree
## Restart the entire scene, including the disk save and offline integration.
const State = preload("res://kingdom.gd")
var game

func _initialize():
	call_deferred("run")

func launch():
	if game: game.free()
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game._process(0)
	assert(game.opening_origin<0)

func reload_after(seconds: float):
	game.save()
	var cfg := ConfigFile.new()
	assert(cfg.load(State.SAVE)==OK)
	cfg.set_value("town","time",Time.get_unix_time_from_system()-seconds)
	assert(cfg.save(State.SAVE)==OK)
	launch()

func run():
	if FileAccess.file_exists(State.SAVE):
		printerr("Use a fresh XDG_DATA_HOME for this test.")
		quit(1)
		return
	launch()
	var s = game.state
	s.levels = [3,2,1,0]
	s.projects[0] = 2
	s.brass = 100000
	s.muted = true
	game.island.populate(s)
	game._process(3)
	s.shift(true)
	assert(s.invest(1,2,2))
	game._process(4)
	assert(s.overloaded() and s.speed==0)
	var map = game.island.districts
	map.deploying[2] = s.output_angle-0.43/map.CAM_RATIO
	game._process(0)
	var before: Transform3D = map.lines[2].head.global_transform
	var shade: float = map.bridge_finishes[2].travel
	reload_after(28800)
	map = game.island.districts
	assert(map.deploying.has(2) and game.state.speed==0)
	assert(game.night==0.58 and game.backdrop.stars.visible)
	assert(map.lines[2].head.global_transform.is_equal_approx(before))
	assert(is_equal_approx(map.bridge_finishes[2].travel,shade))
	assert(game.state.fit(1,1))
	reload_after(60)
	map = game.island.districts
	assert(map.deploying.is_empty() and map.bridge_finishes.is_empty())
	assert(map.docks[2].visible and map.docks[2].scale==Vector3.ONE)

	# Open the twin bridges and sky carrier at different shaft angles.
	s = game.state
	s.levels[2] = 3
	map.refresh(s,true)
	s.output_angle += 0.7
	s.levels[3] = 1
	map.refresh(s,true)
	s.output_angle += 1.4
	game.island.populate(s)
	game._process(0)
	var lane: Transform3D = map.sky_lanes.transform
	assert(map.unfolding and map.deploying.size()==2)
	# A future timestamp guarantees no offline motion even on a slow runner.
	reload_after(-1000)
	map = game.island.districts
	assert(map.sky_lanes.transform.is_equal_approx(lane))
	assert(game.night==1.0)
	for id in [3,4]:
		assert(is_equal_approx(map.bridge_finishes[id].travel,1.4*map.CAM_RATIO/map.DOCK_SEATED))
	var start: float = game.state.output_angle
	reload_after(0.1)
	map = game.island.districts
	var travel: float = game.state.output_angle-start
	assert(travel>0)
	for id in [3,4]:
		var expected: float = minf(1,(1.4+travel)*map.CAM_RATIO/map.DOCK_SEATED)
		var actual: float = map.bridge_finishes[id].travel if map.deploying.has(id) else 1.0
		assert(is_equal_approx(expected,actual))
	game._process(10)
	assert(map.deployment_origins().is_empty())
	game.save()
	var cfg := ConfigFile.new()
	assert(cfg.load(State.SAVE)==OK and not cfg.has_section_key("town","deployments"))
	launch()
	assert(game.island.districts.deployment_origins().is_empty())
	print("PASS: deployment save, stalled pickup, offline arrival and twin bridges")
	quit()
