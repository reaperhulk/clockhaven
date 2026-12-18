extends "res://tests/charter.gd"
const W = preload("res://skywire.gd")

func run():
	var g = load("res://main.tscn").instantiate()
	var s = g.chapters.load_start(g.survey,14)
	assert(not FileAccess.file_exists(s.SAVE))
	set_meta("chapter",[14,s])
	set_meta("playtest",true)
	root.add_child(g)
	g.set_process(false)
	settle(g)
	g.update_camera()
	var v = g.north.sunline
	g.survey.enter(g)
	await shot("wire-survey")
	press(g,Vector2(634,287))
	assert(v.close==-10 and not g.survey.opened)
	settle(g)
	g.update_camera()
	var d = v.wire
	var elapsed := 0.
	assert(not W.send(s,1,2) and not W.send(s,0,27))
	assert(not W.send(s,0,-7) and not W.send(s,0,6))
	await shot("wire-start")
	for n in range(1,14):
		for k in 2:
			var a := n-1 if n%7 else 0
			var b: int = n
			if k:
				a = 27-a
				b = 27-b
			while W.queued(s):
				g._process(1.)
				elapsed += 1.
				assert(elapsed<1800.)
			g._process(1.)
			elapsed += 1.
			gesture(g,d.point(v,g,a),d.point(v,g,b))
			assert(W.active(s) and (W.queued(s)==[a,b] or s.fleet.wire.live==[a,b]),str([a,b,d.note,v.held]))
			if n==1 and k:
				press(g,d.CANCEL.get_center())
				assert(not W.queued(s))
				press(g,d.point(v,g,a))
				press(g,d.point(v,g,b))
				assert(W.queued(s)==[a,b])
				assert(s.save_game()==OK)
				var save = preload("res://kingdom.gd").new()
				save.restore(0.)
				var idle = s.simulation_copy()
				idle.couplings[4] = 0
				idle.advance_offline(300.)
				assert(W.progress(s)==W.progress(idle))
				var direct = s.simulation_copy()
				save.advance_offline(300.)
				for step in 600: direct.advance(.5)
				assert(W.tree(save).size()==2 and save.fleet.wire==direct.fleet.wire and is_equal_approx(save.brass,direct.brass))
			if n==8 and k:
				await shot("wire-half")
				press(g,d.LOOK.get_center())
				settle(g)
				g.update_camera()
				assert(d.detail)
				assert(is_equal_approx(g.zoom,20.8))
				g._process(5.)
				elapsed += 5.1
				var segment: int = floori(W.progress(s)*12.)
				var arm = d.paying[3][segment+(segment+1)/2].get_child(0)
				assert(is_equal_approx(arm.scale.y,fposmod(W.progress(s)*12.,1.)))
				await shot("wire-detail")
				press(g,d.LOOK.get_center())
				settle(g)
				g.update_camera()
				assert(not d.detail)
	while W.active(s):
		g._process(1.)
		elapsed += 1.
		assert(elapsed<1800.)
	assert(W.balanced(W.tree(s)) and W.reward(s)==544)
	assert(d.castings.size()==3 and d.spans.size()==26)
	await shot("wire-end")
	assert(not g.camera.get_cull_mask_value(1))
	if output:
		print("Skywire grid draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		assert(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME) in range(1,200))
	press(g,d.LOOK.get_center())
	settle(g)
	g.update_camera()
	await shot("wire-lamps")
	assert(g.camera.get_cull_mask_value(1))
	if output: print("Skywire inspection draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	press(g,d.LOOK.get_center())
	settle(g)
	g.update_camera()
	assert(not W.send(s,6,1) and not W.send(s,2,1))
	gesture(g,d.point(v,g,14),d.point(v,g,7))
	assert(W.active(s))
	assert(W.loads(W.planned(s))==[13,43])
	s.advance_offline(150.)
	assert(not W.balanced(W.tree(s)) and W.reward(s)==544)
	g._process(.05)
	assert(d.spans[13][1]==27)
	gesture(g,d.point(v,g,0),d.point(v,g,7))
	assert(W.active(s))
	s.advance_offline(150.)
	assert(W.balanced(W.tree(s)) and W.reward(s)==544)
	print("PASS: Skywire | ",elapsed," seconds")
	quit()
