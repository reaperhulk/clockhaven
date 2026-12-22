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
	var sleeve := hands_on or "--drum" in OS.get_cmdline_user_args()
	var early := sleeve or "--early" in OS.get_cmdline_user_args()
	await preload("res://tests/crown_line.gd").new().play(self,true,early)
	assert(s.Line.count(s)==126 and s.Line.stars(s)==(42 if sleeve else 41))
	if early:
		assert(gaps.all(func(gap): return gap[0]<30.) and elapsed-released<30.)
		var excess := maxf(0.,elapsed-released-15.)
		for gap in gaps: excess += maxf(0.,gap[0]-15.)
		if "--borrow" in OS.get_cmdline_user_args():
			assert(sleeve and excess<205. and elapsed<2470.)
			assert(gaps.all(func(gap): return gap[0]<27.) and elapsed-released<27.)
		elif sleeve: assert(excess<330. and elapsed<2570.)
		else: assert(excess<610. and elapsed<2750.)
	report("crown_line")
	report_captures()
	# Headless runs can finish the final seal and quit in one frame.
	# Stop its impacts and let the mixer release the samples before exit.
	for player in game.sounds: player.stop()
	for player in game.north.music.voices: player.stop()
	game.queue_free()
	await process_frame
	var until := Time.get_ticks_msec()+400
	while Time.get_ticks_msec()<until:
		OS.delay_msec(5)
		await process_frame
	print("PASS: Crown Line replay")
	quit()

func click(p: Vector2,down: bool,shift := true):
	if down and elapsed-released>15. and OS.get_environment("LINE_GAPS")=="1":
		var s = game.state
		print("Gap %.2f ending at %.2f | %d complete | %.2f travel | %s queued"%[elapsed-released,elapsed,s.Line.count(s),s.Line.progress(s),s.Line.queued(s)])
	super.click(p,down,shift)
