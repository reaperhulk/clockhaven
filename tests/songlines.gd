extends RefCounted
const S = preload("res://songlines.gd")
const Policy = preload("res://tests/song_model.gd")

func trace(t,v,d,f,n: int):
	var g = t.game
	var notes := Policy.solve(g.state,n)
	t.wait_for_drive(t.decision)
	for j in 7:
		var k := S.column(n,j)
		var p: Vector2 = f.point(d,v.line,v,g,k,notes[k])
		if j==0: t.click(p,true,false)
		else:
			t.wait_for_drive(.25*t.decision)
			t.move_to(p)
	assert(f.notes()==notes,str([n,f.notes(),notes,f.note]))
	t.click(f.hub(d,v.line,v,g),false)

func play(t):
	var g = t.game
	var s = g.state
	var v = t.map.sunline
	var line = v.line
	var d = line.bridge
	var f = d.freight.banner.song
	var start: float = t.elapsed
	t.key(KEY_COMMA)
	t.settle()
	for button in [v.wire.post.ENTRY,line.ENTRY,d.ENTRY,d.freight.ENTRY,d.freight.banner.ENTRY,f.ENTRY]:
		t.pull(button.get_center(),button.get_center())
		t.settle()
	assert(f.inside)
	var trade := 0
	for n in S.SIZE:
		if not S.active(s): trace(t,v,d,f,n)
		assert(S.active(s) and S.count(s)==n,str([n,f.note]))
		trade += s.fleet.songlines.live.bonus
		if S.can_queue(s): trace(t,v,d,f,n+1)
		if n in [0,1,2,53]: await t.capture("song-"+str(n))
		for step in 150:
			if S.count(s)>n: break
			if n%3==2:
				for k in S.ACCENTS:
					if S.ready(s,k):
						var bell: Vector2 = f.bell(d,line,v,g,k)
						t.pull(bell,bell)
						trade += 12
						assert(not S.ready(s,k))
			t.wait_for_drive(1. if S.distance(s)<17. and n%3!=2 else .5)
		assert(S.count(s)==n+1 and S.reward(s)==trade)
		t.settle()
	await t.capture("song-done")
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Songlines | %.2f seconds | %.2f cumulative | %d trade"%[t.elapsed-start,t.elapsed+t.crown,trade])
