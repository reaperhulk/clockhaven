extends "res://tests/industrial_route.gd"
## A matched start for comparing winch settings without replaying the Choir.
func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,14)
	assert(s.Duet.open(s) and not s.Wire.tree(s))
	set_meta("chapter",[14,s,""])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	key(KEY_ESCAPE)
	settle()
	await chapter(preload("res://tests/skywire.gd"))
	report_captures()
	game.free()
	await process_frame
	quit()
