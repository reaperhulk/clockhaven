extends "res://tests/bridge_input.gd"
## Record a continuous span at 24 fps. Run headless for a timing check.

func run():
	var g = load("res://main.tscn").instantiate()
	var s = g.chapters.load_start(g.survey,20)
	set_meta("chapter",[20,s])
	set_meta("playtest",true)
	s.muted = false
	root.add_child(g)
	g.set_process(false)
	var v = g.north.sunline
	var line = v.line
	var d = line.bridge
	frame(g)
	var a: Vector2 = d.point(line,v,g,0)
	var b: Vector2 = d.point(line,v,g,1)
	var reverse := -1
	var end := -1
	var mark := 0
	var clicks := 0
	for f in 1500:
		g.started_at = Time.get_ticks_msec()-roundi(f*1000./24.)
		if f==12: press(g,d.plate(1).get_center())
		if f==24: press(g,a)
		if f==36: press(g,d.plate(2).get_center())
		if f==48: press(g,b)
		if f==72: gesture(g,a,b)
		if B.count(s)==1 and reverse<0:
			reverse = f+32
			print("Deck at ",f)
		if f==reverse: gesture(g,b,a)
		if B.count(s)==2 and end<0:
			# Preserve the full 1.45 s completion chime at 24 fps.
			end = f+60
			print("Canopy at ",f)
		g._process(1./24.)
		g.hud.queue_redraw()
		if d.locks>mark:
			assert(d.locks==mark+1)
			clicks += 1
			mark = d.locks
			print("Latch ",mark," at ",f)
		elif d.locks<0: mark = 0
		await process_frame
		if end==f: break
	assert(end>0 and clicks==20,str([end,clicks]))
	print("PASS: complete span")
	if DisplayServer.get_name()=="headless":
		g.free()
		await process_frame
		await create_timer(.4).timeout
	quit()
