extends "res://tests/parallel.gd"
## Fit from a city view through the same screen-space picks as a player.
## Keep the previous lift's live coupling between successive purchases.
func run():
	var folder := OS.get_environment("BRANCH_SHOTS")
	if folder: DirAccess.make_dir_recursive_absolute(folder)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	var count := 0
	for id in range(1,6):
		s.levels = [[3,2,0,0],[3,2,3,0],[3,2,3,1],[3,2,3,1],[3,2,3,1]][id-1]
		var job := id+3
		for step in s.PROJECTS[id-1].size():
			assert(s.projects[id-1]==step)
			s.brass = 0
			game.island.populate(s)
			game.act("home")
			game._process(0)
			game.hud.queue_redraw()
			await process_frame
			await process_frame
			var line = game.island.districts.lines[id]
			var hub: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
			var pose: Transform3D = game.camera.transform
			var price: int = s.PROJECT_COSTS[id-1][step]
			var low: Vector2 = game.screen_point(line.wheels[0][1].global_position)
			var high: Vector2 = game.screen_point(line.wheels[1][0].global_position)
			button(hub,true)
			assert(game.map_project==step,str([id,step,hub,game.hud.target(hub)]))
			move(low)
			assert(game.map_drop(low)==1)
			if id==1 and step==2: await capture("windmill-plan",low)
			move(Vector2(48,180))
			button(Vector2(48,180),false)
			assert(s.planned_job()<0 and s.jobs.is_empty() and not game.region and game.map_project<0)
			button(high,true)
			assert(game.map_project==step and game.spare_pair==2,str([id,step,high,game.hud.target(high)]))
			move(hub)
			assert(game.map_drop(hub)==2)
			game.hud.lift_times(s,id)
			var tip: String = game.hud.map_advice(id,2)
			assert(ThemeDB.fallback_font.get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=480,tip)
			if id==5 and step==3:
				s.shift(true)
				await capture("sun-overdrive",hub)
				var path = game.hud.lift_paths[0][1]
				assert(path.stop_percent==50 and path.stop_capacity<path.stop_need)
				assert(game.hud.map_advice(id,2).contains("Stall at 50%"))
				var live = s.simulation_copy()
				assert(live.stage(id,2))
				live.advance(240)
				assert(live.overloaded() and live.speed==0 and floori(live.progress(job)*100)==path.stop_percent)
				assert(is_equal_approx(live.drum_capacity(id,2),path.stop_capacity))
				assert(is_equal_approx(live.holding(live.jobs[job].drag),path.stop_need))
				assert(live.fit(id,1))
				live.advance(240)
				assert(live.complete(id))
				s.shift(false)
			button(hub,false)
			assert(s.order==id and s.ordered_slot==2 and not s.brass and s.jobs.is_empty())
			assert(not game.map_buildable(id))
			s.cancel_order()
			s.brass = price+7
			button(hub,true)
			move(low)
			if id==1 and step==2: await capture("windmill-fit",low)
			button(low,false)
			assert(s.jobs.has(job) and s.couplings[id-1]==1 and s.brass==7)
			assert(not game.region and not game.connected_drag and game.camera.transform==pose)
			s.advance(150)
			assert(s.jobs.is_empty() and s.projects[id-1]==step+1)
			count += 1
		assert(not game.map_buildable(id))
	assert(count==18)
	game.free()
	print("PASS: 18 overview projects with cancellation, planning and paid placement")
	quit()
