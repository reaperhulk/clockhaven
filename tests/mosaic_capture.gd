extends "res://tests/industrial_route.gd"
## Reuse the completed railway from the next chapter for a controlled
## before/after run with the same governor, gearing and starting balance.
func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,10)
	assert(s.Mosaic.count(s)==48 and not s.Rail.active(s))
	s.fleet.erase("mosaic")
	set_meta("chapter",[-1,s,""])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	game.survey.visit(game,35)
	settle()
	key(KEY_ESCAPE)
	settle()
	await chapter(preload("res://tests/mosaic.gd"))
	if "--keep-dies" in OS.get_cmdline_user_args():
		game.survey.visit(game,36)
		settle()
		var line = map.sunline
		await capture("service")
		for i in 8:
			if s.Mosaic.releasable(s)&(1<<i):
				pull(line.guide(game,s.Rail.lane(i)),line.tag(game,i))
		wait_for_drive(.1)
		assert(s.Mosaic.releasable(s)==0 and line.mosaic.crowned==48)
	report_captures()
	game.free()
	await process_frame
	quit()
