extends "res://tests/industrial_route.gd"
## A matched start for comparing polishing choices without replaying Highlift.
func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,8)
	assert(s.Optics.open(s) and not s.Optics.count(s))
	set_meta("chapter",[8,s,""])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	key(KEY_ESCAPE)
	settle()
	await chapter(preload("res://tests/optics.gd"))
	report_captures()
	for player in game.sounds: player.stop()
	game.queue_free()
	await process_frame
	await create_timer(.35).timeout
	await process_frame
	quit()
