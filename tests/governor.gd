extends "res://tests/north_input.gd"

# Compare forecasts with actual completions on both sides of each load
# change, including queued winds and a hand-selected governor override.
func check_times(base):
	var cases := 0
	var stalls := 0
	var worst := 0.
	for stage in 3:
		for fast in [false,true]:
			for slot in [1,2]:
				for auto in [false,true]:
					for mode in ["ready","funding","spring","override"]:
						var s = base.simulation_copy()
						s.north[5] = stage
						s.shift(fast)
						s.couplings[4] = slot
						s.governor = auto
						if mode=="funding": s.brass = 0
						assert(N.start(s,5))
						if mode=="spring": assert(s.queue_wind())
						if mode=="override":
							s.advance(.5)
							s.couplings[4] = slot
						var before = s.simulation_copy()
						var times: Vector2 = s.governor_comparison()
						for k in s.SAVE_KEYS: assert(s.get(k)==before.get(k))
						for option in 2:
							var actual = s.simulation_copy()
							if bool(option)!=auto:
								actual.governor = bool(option)
								N.govern(actual)
							cases += 1
							if not is_finite(times[option]):
								actual.advance(600.)
								assert(N.stalled(actual))
								stalls += 1
								continue
							var elapsed := 0.
							while actual.north_site==5 and elapsed<times[option]+.2:
								actual.advance(.125)
								elapsed += .125
							assert(actual.north[5]==stage+1)
							worst = maxf(worst,absf(elapsed-times[option]))
	assert(worst<.126 and stalls>0,str([worst,stalls]))
	print("Governor | ",cases," forecasts | ",stalls," stalls | peak error ",worst," s")

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings.fill(1)
	s.north = [3,3,3,3,3,2,0,0,0,0]
	s.brass = 400000
	game.island.populate(s)
	game._process(4)
	map = game.north
	map.enter(game)
	check_times(s)
	assert(N.start(s,5))
	map.selected = 5
	map.frame(game,true)
	settle()
	game.hud.mouse = Vector2(670,53)
	await capture("manual")
	print("Times ",map.governor_times," slot ",s.couplings[4])
	assert(s.couplings[4]==1 and not s.governor)
	assert(map.governor_times==s.governor_comparison())
	map.action(game,"auto")
	assert(s.governor and s.couplings[4]==2)
	await capture("automatic")
	print("Times ",map.governor_times)
	assert(map.governor_times==s.governor_comparison())
	assert(map.governor_times.x>map.governor_times.y and is_finite(map.governor_times.y))
	map.action(game,"reduction")
	await capture("override")
	assert(map.governor_times==s.governor_comparison())
	print("PASS: governor forecast")
	game.free()
	quit()
