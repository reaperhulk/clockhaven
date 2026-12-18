extends RefCounted
const W = preload("res://skywire.gd")

func play(t):
	var g = t.game
	var v = t.map.sunline
	var s = g.state
	var begin: float = t.elapsed
	t.key(KEY_COMMA)
	t.settle()
	assert(v.close==-10 and v.inside)
	var alternate: bool = t.decision>1.
	for n in range(1,14):
		for k in 2:
			var a := n-1 if n%7 else 0
			if alternate and n>7: a = n-7
			var b: int = n
			if k:
				a = 27-a
				b = 27-b
			for step in 150:
				if not W.queued(s): break
				t.wait_for_drive(1.)
			t.wait_for_drive(t.decision)
			t.pull(v.wire.point(v,g,a),v.wire.point(v,g,b))
			assert(W.active(s) and (W.queued(s)==[a,b] or s.fleet.wire.live==[a,b]),str([a,b,v.wire.note]))
			if k and n==7: await t.capture("skywire")
	for step in 300:
		if not W.active(s): break
		t.wait_for_drive(1.)
	assert(W.reward(s)==544 and W.balanced(W.tree(s)))
	await t.capture("skywire-star")
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Skywire | %.2f seconds | %.2f cumulative"%[t.elapsed-begin,t.elapsed+t.crown])
