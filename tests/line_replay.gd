extends "res://tests/industrial_route.gd"

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,19)
	set_meta("chapter",[19,s,""])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	var early := "--early" in OS.get_cmdline_user_args()
	await preload("res://tests/crown_line.gd").new().play(self,true,early)
	assert(s.Line.count(s)==126 and s.Line.stars(s)==41)
	if early:
		assert(gaps.all(func(gap): return gap[0]<30.) and elapsed-released<30.)
		var excess := maxf(0.,elapsed-released-15.)
		for gap in gaps: excess += maxf(0.,gap[0]-15.)
		assert(excess<610. and elapsed<2750.)
	report("crown_line")
	report_captures()
	print("PASS: Crown Line replay")
	quit()
