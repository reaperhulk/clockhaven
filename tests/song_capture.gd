extends "res://tests/song_input.gd"
## Capture the chorus with the game's input, reader and chime playback at 24 fps.
func run():
	var g = load("res://main.tscn").instantiate()
	var s = g.chapters.load_start(g.survey,23)
	for n in 2:
		assert(S.send(s,[2,2,2,2,2,2,2],true) if n==0 else S.send(s,Music.solve(s,n)))
		s.advance(90.)
	set_meta("chapter",[23,s])
	set_meta("playtest",true)
	s.muted = false
	root.add_child(g)
	g.set_process(false)
	var v = g.north.sunline
	var d = v.line.bridge
	var f = d.freight.banner.song
	frame(g)
	var notes := Music.solve(s,2)
	var end := -1
	var last := -INF
	for j in 950:
		g.started_at = Time.get_ticks_msec()-roundi(j*1000./24.)
		if j>=12 and j<=48 and j%6==0:
			var k := (j-12)/6
			press(g,f.point(d,v.line,v,g,k,notes[k]))
		if j==64:
			press(g,f.hub(d,v.line,v,g))
			assert(S.active(s))
		if S.active(s):
			var x := S.x(s)
			assert(x>=last and (last==-INF or x-last<.1))
			last = x
			for k in S.ACCENTS:
				if S.ready(s,k) and x>=S.note_x(k)-.1:
					press(g,f.bell(d,v.line,v,g,k))
		g._process(1./24.)
		g.hud.queue_redraw()
		if end<0 and S.count(s)==3:
			assert(S.M.bits(s.fleet.songlines.parts[2].accents)==3)
			end = j+48
		await process_frame
		if j==end: break
	assert(end>0 and f.heard==21)
	print("PASS: song capture | end ",end)
	if DisplayServer.get_name()=="headless":
		g.free()
		await process_frame
		await create_timer(.4).timeout
	quit()
