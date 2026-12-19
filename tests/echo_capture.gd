extends "res://tests/industrial_route.gd"
## Isolate both carillon chapters for repeatable visual and audio inspection.
func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var high := "--high" in OS.get_cmdline_user_args()
	var s = game.chapters.high_start(game.survey,23) if high else game.chapters.replay_start(game.survey,23)
	set_meta("chapter",[23,s,"high" if high else "replays"])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	decision = 4. if "--explore" in OS.get_cmdline_user_args() else 1.
	if high: await chapter(preload("res://tests/high_line.gd"))
	else:
		await chapter(preload("res://tests/dawn_carillon.gd"))
		await chapter(preload("res://tests/echo_rings.gd"))
	game.free()
	await process_frame
	quit()
