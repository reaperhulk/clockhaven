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

# Each job starts a known number of output radians from completion.
# Compare the catch-up interval to ordinary frame steps at three rates.
func check_unlocks():
	for row in [
		[[2,1,0,0],[0,0,0,0,0],{0:0.25},{1:0.25}],
		[[2,1,0,0],[0,0,0,0,0],{1:0.25},{1:0.25}],
		[[3,2,0,0],[3,0,0,0,0],{2:0.65},{2:0.65}],
		[[3,2,2,0],[3,0,0,0,0],{2:0.35},{0:0.35}],
		[[3,2,3,0],[3,3,0,0,0],{3:0.45},{3:0.45,4:0.45}],
		[[3,2,3,1],[3,3,3,4,0],{6:0.55},{5:0.55}]]:
		var s := State.new()
		s.levels = row[0]
		s.projects = row[1]
		s.output_angle = 75.0
		for id in row[2]:
			if id<4: s.engage(id,s.WORK[id])
			else:
				assert(s.fit(id-3,1))
				s.engage(id,s.LIFTS[id-4][s.projects[id-4]])
			s.jobs[id].left = row[2][id]*s.local_ratio(id)
		s.speed = s.steady_speed(false)
		var initial = s.simulation_copy()
		s.advance_offline(2.0)
		assert(s.saved_deployments.size()==row[3].size())
		for slot in row[3]:
			assert(absf(s.saved_deployments[slot]-75.0-row[3][slot])<1e-8)
		for hz in [30,60,144]:
			var live = initial.simulation_copy()
			for frame in 2*hz: live.advance(1.0/hz)
			assert(absf(live.output_angle-s.output_angle)<1e-8)
			assert(absf(live.brass-s.brass)<1e-8 and live.levels==s.levels and live.projects==s.projects)

func run():
	if FileAccess.file_exists(State.SAVE):
		printerr("Use a fresh XDG_DATA_HOME for this test.")
		quit(1)
		return
	check_unlocks()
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
	assert(is_equal_approx(map.lane_finish.travel,map.lane_color_travel(2.1)))
	assert(game.night==1.0)
	for id in [3,4]:
		assert(is_equal_approx(map.bridge_finishes[id].travel,1.4*map.CAM_RATIO/map.DOCK_SEATED))
	var start: float = game.state.output_angle
	reload_after(0.1)
	map = game.island.districts
	var travel: float = game.state.output_angle-start
	var tint: float = map.lane_finish.travel if map.unfolding else 1.0
	assert(is_equal_approx(tint,map.lane_color_travel(2.1+travel)))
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

	# The first Skyport finishes during the absence. A fresh bridge
	# starts at its completion angle, even with no bridge in the save.
	s = State.new()
	s.levels = [3,2,0,0]
	s.projects[0] = 3
	s.brass = 10000
	s.output_angle = 75
	assert(s.buy(2))
	s.jobs[2].left = 0.35*s.local_ratio(2)
	s.speed = s.steady_speed(false)
	assert(s.save_game()==OK and cfg.load(State.SAVE)==OK)
	cfg.set_value("town","time",Time.get_unix_time_from_system()-1.0)
	assert(cfg.save(State.SAVE)==OK)
	launch()
	map = game.island.districts
	var progress: float = (game.state.output_angle-75.35)*map.CAM_RATIO/map.DOCK_SEATED
	assert(progress>0 and game.state.levels[2]==1)
	if progress<1:
		assert(is_equal_approx(map.bridge_finishes[2].travel,progress))
	else:
		assert(not map.deploying.has(2))
	print("PASS: deployment save, stalled pickup, offline arrival and twin bridges")
	quit()
