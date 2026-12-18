extends RefCounted
const M = preload("res://banner.gd")
const Policy = preload("res://tests/banner_model.gd")

func arrange(t,f,n: int):
	for k in Policy.solve(n,f.draft):
		t.wait_for_drive(t.decision)
		# A pass can end during the decision. The headless driver advances
		# simulation time manually, so finish the camera tween before using
		# the key that was hidden during the crossing.
		if t.map.sunline.line.bridge.crossing(t.game): t.settle()
		var p: Vector2 = f.card(k).get_center()
		t.pull(p,p)
	assert(f.draft==M.target(n),str([n,f.draft]))

func play(t):
	var g = t.game
	var s = g.state
	var v = t.map.sunline
	var line = v.line
	var d = line.bridge
	var f = d.freight.banner
	var start: float = t.elapsed
	t.key(KEY_COMMA)
	t.settle()
	for button in [v.wire.post.ENTRY,line.ENTRY,d.ENTRY,d.freight.ENTRY,f.ENTRY]:
		t.pull(button.get_center(),button.get_center())
		t.settle()
	assert(f.inside)
	arrange(t,f,0)
	for n in M.SIZE:
		t.wait_for_drive(t.decision)
		var a: Vector2 = f.point(d,line,v,g,n%2)
		var b: Vector2 = f.point(d,line,v,g,1-n%2)
		t.pull(a,b)
		assert(M.active(s),str([n,f.note]))
		if n+1<M.SIZE: arrange(t,f,n+1)
		if n in [0,10,41,70,131]: await t.capture("banner-"+str(n))
		for step in 120:
			if not M.active(s): break
			t.wait_for_drive(2. if M.progress(s)<.8 else .5)
		assert(M.count(s)==n+1 and M.reward(s)==110*(n+1))
		t.settle()
	await t.capture("banners-done")
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Banner Looms | %.2f seconds | %.2f cumulative | %d trade"%[t.elapsed-start,t.elapsed+t.crown,M.reward(s)])
