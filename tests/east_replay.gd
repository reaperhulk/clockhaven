extends "res://tests/industrial_route.gd"
## Compare complete pointer routes with the same governor and gear placements.
var phase := "entry"
var waits := {}

func click(point: Vector2, down: bool, shift := true):
	if down: record_gap()
	super.click(point,down,shift)
	if not down:
		var s = game.state
		phase = "idle"
		if E.active(s):
			phase = "linked" if E.paired(s) else "tower"
			if s.fleet.east.queue[0]==E.EXIT: phase = "bridge"
			if E.balanced(s): phase = "assisted"
			if E.stop_trade(s): phase = "brake"
			if E.caught(s,E.count(s)): phase = "caught"

const E = preload("res://eastworks.gd")

func record_gap():
	var duration := elapsed-released
	if duration<=15.: return
	var row: Array = waits.get(phase,[0,0.,0.])
	row[0] += 1
	row[1] += duration-15.
	row[2] = maxf(row[2],duration)
	waits[phase] = row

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
	record_gap()
	for key_name in waits:
		print("Eastworks pauses after %s | %d over 15s | %.2fs excess | %.2fs longest"%([key_name]+waits[key_name]))
	var last := elapsed-released
	var excess := maxf(0.,last-15.)
	for gap in gaps: excess += maxf(0.,gap[0]-15.)
	print("Eastworks | trade %d | excess over 15s %.2fs"%[s.East.reward(s),excess])
	if "--hoists" in OS.get_cmdline_user_args():
		if "--plan-streets" in OS.get_cmdline_user_args():
			assert(last<21. and excess<70. and gaps.all(func(gap): return gap[0]<21.))
		else:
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
