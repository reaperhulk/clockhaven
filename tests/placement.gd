extends "res://tests/bench.gd"
## Verify price text and reward estimates against completed production,
## including existing guild bonuses and rewinds.
func rewards():
	var widest := 0.0
	for levels in [[0,0,0,0,0],[3,3,4,4,4],[2,1,2,3,3]]:
		for k in State.PROJECTS.size():
			for step in State.PROJECTS[k].size():
				var s := State.new()
				s.levels = [4,3,3,1]
				s.suns = 1
				s.rewinds = 2
				s.projects = levels.duplicate()
				s.projects[k] = step
				var before := s.yield_per_turn()
				var bonus := s.yield_bonus(k+1)
				var line: String = game.hud.project_summary(s,k+1)
				assert(line.contains("%d brass"%s.PROJECT_COSTS[k][step]))
				widest = maxf(widest,ThemeDB.fallback_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)
				assert(s.projects[k]==step)
				s.projects[k] += 1
				assert(is_equal_approx(before*(1+bonus/100),s.yield_per_turn()))
	assert(widest<=475)
	print("54 project rewards | widest title ",widest," px")

func run():
	root.disable_3d = true
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	rewards()
	var s = game.state
	s.muted = true
	s.levels = [4,3,3,0]
	s.projects = [3,3,0,0,0]
	s.brass = 300
	game.island.populate(s)
	game.act("home")
	game._process(0)
	game.automatic = false
	game.hud.mouse = Vector2.ZERO
	var frames := 0
	for pitch in [0.35,0.51,0.82,1.09]:
		for yaw in range(-180,180,15):
			game.pitch = pitch
			game.yaw = deg_to_rad(yaw)
			game.update_camera()
			var src: Vector2 = game.screen_point(game.bench_source())
			for site in 4:
				var mount: Vector3 = game.mount_point(site)
				var dst: Vector2 = game.screen_point(mount)
				var ring: PackedVector2Array = game.hud.placement_outline(site)
				assert(Geometry2D.is_point_in_polygon(dst,ring))
				if site<3:
					var edge: Vector3 = mount+game.camera.basis.x*0.71
					assert(game.screen_point(edge).distance_to(ring[0])<0.01)
				button(src,true)
				assert(game.placing)
				for j in 17:
					move(src.lerp(dst,j/16.0))
					game.hud.queue_redraw()
					await process_frame
					assert(game.hud.pins.is_empty(),"A price covered the drag")
					frames += 1
				assert(game.mount_at(dst)==site)
				game.abort_drag()
				game.hud.queue_redraw()
				await process_frame
				assert(not game.hud.pins.is_empty())
	print("PASS: placement | ",frames," drag frames over all four sites")
	quit()
