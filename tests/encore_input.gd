extends "res://tests/charter.gd"
const P = preload("res://post.gd")
const M = P.Music
const Score = M.Score

func show_board(g,id: String):
	g.hud.queue_redraw()
	await shot("encore-"+id)

func run():
	var g = load("res://main.tscn").instantiate()
	var s = g.chapters.load_start(g.survey,18)
	set_meta("chapter",[18,s])
	set_meta("playtest",true)
	root.add_child(g)
	g.set_process(false)
	var v = g.north.sunline
	var d = v.wire.post
	var b = d.bells
	settle(g)
	g.update_camera()
	assert(b.opened and M.count(s)==78 and not Score.editing(s))
	await show_board(g,"scores")
	press(g,b.movement_button(0).get_center())
	assert(Score.editing(s) and M.movement(s)==0)
	for n in [1,2,3,4]: press(g,b.point(v,g,n))
	assert(b.lifted==[0,1,2,3])
	await show_board(g,"lift")
	press(g,b.REVISE.get_center())
	assert(b.suggestion==[1,2,3,4])
	await show_board(g,"open")
	press(g,b.RESTORE.get_center())
	assert(Score.sheet(s,0).size()==26 and M.reward(s)==1404)
	for n in [1,2,3,4]: press(g,b.point(v,g,n))
	press(g,b.REVISE.get_center())
	press(g,b.REVISE.get_center())
	assert(b.order==[1,2,3,4])
	await show_board(g,"link")
	press(g,b.REVISE.get_center())
	assert(b.order.is_empty())
	for n in [1,2,3,4,0]: press(g,b.point(v,g,n))
	assert(M.playing(s))
	g._process(.4)
	await show_board(g,"playing")
	for i in 160:
		if not P.active(s): break
		assert(M.reward(s)==1404)
		g._process(.5)
	assert(M.reward(s)==1428 and Score.best(s,0)==23)
	assert(d.tuned.size()==78 and b.heard==82)
	await show_board(g,"improved")
	press(g,b.BACK.get_center())
	assert(not Score.editing(s))
	press(g,b.movement_button(2).get_center())
	assert(Score.editing(s) and M.movement(s)==2)
	for n in range(1,27): press(g,b.point(v,g,n))
	press(g,b.REVISE.get_center())
	for j in 8:
		press(g,b.REVISE.get_center())
		assert(b.order)
		press(g,b.point(v,g,s.Wire.source(s.Wire.tree(s),b.order[0])))
		assert(M.playing(s))
		for i in 240:
			if not P.active(s): break
			g._process(.5)
		assert(not P.active(s))
	assert(Score.best(s,2)==8 and M.reward(s)==1572)
	await show_board(g,"record")
	press(g,b.BACK.get_center())
	await show_board(g,"final")
	print("PASS: Encore input | ",s.fleet.post.records," | ",M.reward(s)," trade")
	g.free()
	await process_frame
	await create_timer(.4).timeout
	quit()
