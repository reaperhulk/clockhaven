extends "res://tests/bridge_input.gd"
## Record the fourth band and the handoff to the next street at 24 fps.
const M = preload("res://banner.gd")

func run():
	var g = load("res://main.tscn").instantiate()
	var s = g.chapters.load_start(g.survey,22)
	for n in 3:
		assert(M.launch(s,M.target(n)))
		s.advance(90.)
	set_meta("chapter",[22,s])
	set_meta("playtest",true)
	s.muted = false
	root.add_child(g)
	g.set_process(false)
	var v = g.north.sunline
	var line = v.line
	var d = line.bridge
	var f = d.freight.banner
	frame(g)
	var end := -1
	var last := 0.
	var next := preload("res://tests/banner_model.gd").solve(4,0)
	assert(next.size()==2)
	for j in 950:
		g.started_at = Time.get_ticks_msec()-roundi(j*1000./24.)
		if j==18:
			press(g,f.card(6).get_center())
			assert(f.draft==M.target(3))
		if j==42:
			gesture(g,f.point(d,line,v,g,1),f.point(d,line,v,g,0))
			assert(M.active(s))
		if j in [149,206]:
			press(g,f.card(next[int(j==206)]).get_center())
		g._process(1./24.)
		g.hud.queue_redraw()
		if M.active(s):
			var amount := M.progress(s)
			assert(amount>=last and amount-last<.01)
			last = amount
		if end<0 and M.count(s)==4:
			assert(last>.99 and f.draft==M.target(4))
			end = j+54
		await process_frame
		if j==end: break
	assert(end>0 and M.reward(s)==440)
	print("PASS: banner capture | end ",end)
	if DisplayServer.get_name()=="headless":
		g.free()
		await process_frame
		await create_timer(.4).timeout
	quit()
