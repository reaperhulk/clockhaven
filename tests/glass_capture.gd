extends "res://tests/industrial_route.gd"
## A matched start for comparing the last firing and the first silk.
func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,2)
	assert(s.movements==8 and not s.windows)
	set_meta("chapter",[2,s,""])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	game.survey.visit(game,3)
	settle()
	await chapter(preload("res://tests/glass.gd"))
	key(KEY_ESCAPE)
	settle()
	await chapter(preload("res://tests/silk.gd"))
	report_captures()
	game.free()
	await process_frame
	quit()
