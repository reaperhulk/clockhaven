extends RefCounted
const P = preload("res://procession.gd")

func play(t):
	var g = t.game
	var s = g.state
	var v = t.map.sunline
	var line = v.line
	var f = line.parade
	var start: float = t.elapsed
	t.key(KEY_COMMA)
	t.settle()
	for button in [v.wire.post.ENTRY,line.ENTRY,line.VIEW,line.LAYER,f.ENTRY]:
		t.pull(button.get_center(),button.get_center())
		t.settle()
	assert(f.inside)
	var shown := false
	for step in 1800:
		if P.count(s)==33: break
		for r in P.ROWS:
			if not P.ready(s,r): continue
			t.wait_for_drive(t.decision)
			var back := bool(r%2)
			var a: Vector2 = f.source(line,v,g,r,back)
			var i := P.street(r,P.next(s,r),back)
			t.pull(a,f.pin(line,v,g,i,not back))
			assert(P.track(s,r).has("live"),str([r,i,f.message]))
		for r in P.ROWS:
			var trow := P.track(s,r)
			if not trow.has("live") or not P.can_trim(s,trow.live): continue
			var mid: Vector2 = f.midpoint(line,v,g,trow.live.id)
			t.pull(mid,mid)
			assert(trow.live.trim)
			t.wait_for_drive(.5)
		if not shown and P.count(s)>=12:
			shown = true
			await t.capture("procession-live")
		t.wait_for_drive(.5)
	assert(P.count(s)==33 and P.reward(s)>=65*33)
	await t.capture("procession-done")
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Procession | %.2f seconds | %.2f cumulative | %d trade"%[t.elapsed-start,t.elapsed+t.crown,P.reward(s)])
