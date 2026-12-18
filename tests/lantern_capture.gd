extends "res://tests/bridge_input.gd"
## A continuous pickup, reservation, stamp and handoff at 24 fps.
func run():
	var g = load("res://main.tscn").instantiate()
	var s = g.chapters.load_start(g.survey,21)
	set_meta("chapter",[21,s])
	set_meta("playtest",true)
	s.muted = false
	root.add_child(g)
	g.set_process(false)
	var v = g.north.sunline
	var line = v.line
	var d = line.bridge
	var f = d.freight
	frame(g)
	var end := -1
	var reserved := false
	var stamp := -1
	for j in 1400:
		g.started_at = Time.get_ticks_msec()-roundi(j*1000./24.)
		if j==12: press(g,f.plate(2).get_center())
		if j==32: press(g,f.dock(d,line,v,g))
		if j==65: press(g,f.NEXT.get_center())
		if j==95:
			var k := preload("res://tests/lantern_model.gd").pick(s,1,false)
			press(g,f.plate(k).get_center())
			assert(f.selected==k,"Reservation input lost during camera motion")
		if j==118:
			press(g,f.dock(d,line,v,g))
			reserved = not s.fleet.lantern.queue.is_empty()
			assert(reserved and not f.planning,"Dock input lost during camera motion")
		if stamp<0 and s.Lantern.progress(s)>.47:
			stamp = j
			press(g,f.gate(d,line,v,g))
			assert(s.fleet.lantern.live.sealed)
		if end<0 and s.Lantern.count(s)==1: end = j+55
		g._process(1./24.)
		g.hud.queue_redraw()
		await process_frame
		if j==end: break
	assert(reserved and end>0 and stamp>0 and s.Lantern.reward(s)==94)
	print("PASS: lantern handoff | stamp ",stamp," | end ",end)
	if DisplayServer.get_name()=="headless":
		g.free()
		await process_frame
		await create_timer(.4).timeout
	quit()
