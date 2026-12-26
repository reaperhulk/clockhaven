extends "res://tests/press_lift.gd"

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game.automatic = false
	game.hud.hide()
	var s = game.state
	var city = game.island
	s.muted = true
	s.levels = [3,2,0,0]
	s.projects[0] = 3
	s.brass = 10000.
	assert(s.buy(2))
	city.populate(s)
	await inspect_lift(2,city.skyport,"sky")
	print("PASS: Skyport lift")
	quit()
