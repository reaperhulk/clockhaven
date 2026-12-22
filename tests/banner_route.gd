extends "res://tests/industrial_route.gd"

func report(section: String,decisions := -1):
	if section=="banner" and "--guide" in OS.get_cmdline_user_args():
		var durations := [elapsed-released]
		for gap in gaps: durations.append(gap[0])
		durations.sort()
		assert(gaps.size()<=275 and durations[ceili(.95*durations.size())-1]<=16.5)
		assert(durations.back()<=21. and elapsed-section_start<2420.)
	super.report(section,decisions)

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,21)
	set_meta("chapter",[21,s,""])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	key(KEY_ESCAPE)
	settle()
	await chapter(preload("res://tests/lantern_freight.gd"))
	print("Pattern cards ",s.Lantern.cards(s))
	assert(s.Lantern.cards(s)>0)
	await chapter(preload("res://tests/banner.gd"))
	report_captures()
	print("PASS: banner route")
	quit()
