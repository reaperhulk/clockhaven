extends "res://tests/bridge_input.gd"
## Use --fixed-fps 30. Append -- --row for the long return across the line.
const M = preload("res://banner.gd")
func run():
	var g = load("res://main.tscn").instantiate()
	var s = g.chapters.load_start(g.survey,22)
	var n := 19 if "--row" in OS.get_cmdline_user_args() else 3
	for k in n:
		assert(M.launch(s,M.target(k)))
		s.advance(90.)
	assert(M.launch(s,M.target(n)))
	while M.progress(s)<.945: s.advance(.02)
	set_meta("chapter",[22,s])
	set_meta("playtest",true)
	s.muted = false
	root.add_child(g)
	g.set_process(false)
	frame(g)
	var end := -1
	for j in 160:
		g.started_at = Time.get_ticks_msec()-roundi(j*1000./30.)
		g._process(1./30.)
		g.hud.queue_redraw()
		await process_frame
		if M.count(s)>n and end<0 and not g.north.sunline.line.bridge.crossing(g): end = j+25
		if j==end: break
	assert(end>0 and end<160)
	print("PASS: flight ",end)
	quit()
