extends "res://tests/industrial_route.gd"
## Isolate both carillon chapters for repeatable visual and audio inspection.
func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var args := OS.get_cmdline_user_args()
	var high := "--high" in args
	var solo := "--daybreak" in args and not high
	var s
	if solo: s = game.chapters.daybreak_start(game.survey,23)
	elif high: s = game.chapters.high_start(game.survey,23)
	else: s = game.chapters.replay_start(game.survey,23)
	assert(s!=null)
	set_meta("chapter",[23,s,"daybreak" if solo else "high" if high else "replays"])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	decision = 4. if "--explore" in args else 1.
	if solo:
		await chapter(preload("res://tests/daybreak.gd"))
	elif high and OS.has_environment("HIGH_WAV"):
		await record_high(OS.get_environment("HIGH_WAV"))
	elif high:
		await chapter(preload("res://tests/high_line.gd"))
		if "--stars" in args: await chapter(preload("res://tests/starfall.gd"))
		if "--aurora" in args: await chapter(preload("res://tests/aurora.gd"))
		if "--daybreak" in args: await chapter(preload("res://tests/daybreak.gd"))
	else:
		await chapter(preload("res://tests/dawn_carillon.gd"))
		await chapter(preload("res://tests/echo_rings.gd"))
	game.free()
	await process_frame
	quit()

# Audition the disconnected pair, closing the gap, two ratio changes
# and the loaded proof with the game mixer at real elapsed time.
func record_high(path: String):
	var view = map.sunline.line.parade.watch.chimes.high
	game.state.muted = false
	game.race_sound.setup(game)
	game.race_sound.level = 2
	game._process(.05)
	var recorder := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0,recorder)
	recorder.set_recording_active(true)
	var start := Time.get_ticks_usec()
	var before := start
	var steps := [[.3,1,1],[1.7,0,1],[3.7,0,0],[5.7,0,2],
		[7.7,2,1],[8.3,3,1],[8.9,4,1],[9.5,5,1],[10.5,-1,0]]
	while before-start<19000000:
		await create_timer(.016).timeout
		var now := Time.get_ticks_usec()
		game._process((now-before)*.000001)
		before = now
		if steps and (now-start)*.000001>=steps[0][0]:
			var step: Array = steps.pop_front()
			if step[1]<0: pull(view.CLUTCH.get_center(),view.CLUTCH.get_center())
			else: pull(view.tray(step[2]).get_center(),view.seat(game,step[1]))
	recorder.set_recording_active(false)
	assert(recorder.get_recording().save_to_wav(path)==OK)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	assert(game.state.Beacons.High.count(game.state)==1)
	print("PASS: High Line gear recording")
