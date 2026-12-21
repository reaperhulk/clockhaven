extends "res://tests/industrial_route.gd"
## Compare complete pointer routes with the same governor and gear placements.
func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,10)
	set_meta("chapter",[10,s,""])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	key(KEY_ESCAPE)
	settle()
	await preload("res://tests/eastworks.gd").new().play(self)
	var excess := maxf(0.,elapsed-released-15.)
	for gap in gaps: excess += maxf(0.,gap[0]-15.)
	print("Eastworks | trade %d | excess over 15s %.2fs"%[s.East.reward(s),excess])
	if "--hoists" in OS.get_cmdline_user_args():
		assert(excess<650. and gaps.all(func(gap): return gap[0]<30.))
	elif "--catch-weights" in OS.get_cmdline_user_args():
		assert(excess<240. and gaps.all(func(gap): return gap[0]<24.))
	report("eastworks")
	if "--link" in OS.get_cmdline_user_args():
		assert("--catch-weights" in OS.get_cmdline_user_args() or "--hoists" in OS.get_cmdline_user_args())
		await chapter(preload("res://tests/twinfalls.gd"))
		print("PASS: Eastworks pump links")
		if "--paired" in OS.get_cmdline_user_args():
			await chapter(preload("res://tests/canopy.gd"))
			print("PASS: Garden supply")
	report_captures()
	print("PASS: Eastworks replay")
	quit()
