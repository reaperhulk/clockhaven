extends "res://tests/bench.gd"
## Verify both motor-only forecasts with live purchases. Bracket the
## Windmill finish within 20 ms and the Skyport finish within 40 ms.
func verify(s, upgrade: bool) -> Vector2:
	var times: Vector2 = s.windmill_route(upgrade)
	var live = s.simulation_copy()
	var elapsed := 0.0
	if upgrade:
		assert(live.buy(0,true) or live.plan_workshop(0))
		while live.levels[0]==2:
			live.advance(.01)
			elapsed += .01
			assert(elapsed<60)
	assert(live.invest(1,2,1) or live.stage(1,1))
	assert(times.x>elapsed+.02 and times.y>times.x+.02 and times.y<200)
	live.advance(times.x-elapsed-.02)
	assert(live.projects[0]==2)
	live.advance(.04)
	assert(live.complete(1))
	assert(live.buy(2,true) or live.plan_workshop(2))
	live.advance(times.y-times.x-.06)
	assert(not live.levels[2])
	live.advance(.08)
	assert(live.levels[2]==1)
	return times

func run():
	var wins := [0,0]
	for fast in [false,true]:
		for charge in [0.,1.5,State.CAPACITY]:
			for cash in [0.,26.,65.,539.,540.,1200.]:
				var trial := State.new()
				trial.levels = [2,2,0,0]
				trial.projects[0] = 2
				trial.brass = cash
				trial.reserve = charge
				trial.speed = trial.steady_speed(false)
				trial.shift(fast)
				var direct := verify(trial,false)
				var detour := verify(trial,true)
				wins[int(detour.x<direct.x)] += 1
				assert(trial.brass==cash and trial.reserve==charge and trial.jobs.is_empty())
				assert(trial.projects[0]==2 and trial.levels==[2,2,0,0] and trial.planned_job()<0)
	print("Windmill wins for direct and mill first ",wins)
	assert(wins.min()>0)
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.levels = [2,2,0,0]
	s.projects[0] = 2
	s.muted = true
	s.speed = s.steady_speed(false)
	game.island.populate(s)
	game.fly_to(1)
	settle()
	var hud = game.hud
	s.brass = 1200
	game._process(.25)
	await photo("funded")
	hud.lift_times(s,1)
	assert(hud.mill_routes[0].x<hud.mill_routes[1].x)
	s.brass = 0
	game._process(.25)
	await photo("plan")
	if not output:
		await process_frame
		await process_frame
	assert(hud.mill_routes.size()==2 and hud.hits.has("mill_detour"))
	assert(hud.mill_routes[0].x>hud.mill_routes[1].x)
	assert(hud.mill_routes[0].is_equal_approx(s.windmill_route(false)))
	assert(hud.mill_routes[1].is_equal_approx(s.windmill_route(true)))
	var p: Vector2 = hud.hits.mill_detour.get_center()
	button(p,true)
	button(p,false)
	settle()
	game._process(.25)
	await photo("visit")
	assert(game.region==0 and hud.first_fit_path().size()==2)
	assert(s.jobs.is_empty() and s.planned_job()<0)
	drag(game.bench_source(),game.mount_point(0))
	assert(s.workshop_order==0)
	game._process(.1)
	assert(not hud.mill_visit)
	await photo("fitted")
	game.free()
	print("PASS: 72 Windmill and Skyport forecasts, Gearmill visit and manual placement")
	quit()
