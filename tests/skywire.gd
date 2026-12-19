extends RefCounted
const W = preload("res://skywire.gd")

var shifts := 0

func tune(t):
	var s = t.game.state
	if t.decision>1. or W.tree(s).size()<6 or "--direct" in OS.get_cmdline_user_args(): return
	var d = t.map.sunline.wire
	var pump: int = s.fleet.wire.pump
	var current := W.gear(s,pump)
	var best := current
	for k in 3:
		if W.forecast(s,k).z<W.forecast(s,best).z: best = k
	if best==current: return
	var f := W.progress(s)
	t.pull(d.stop(pump,current),d.stop(pump,best))
	assert(W.gear(s,pump)==best and is_equal_approx(f,W.progress(s)))
	shifts += 1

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
				tune(t)
				t.wait_for_drive(1.)
			t.wait_for_drive(t.decision)
			t.pull(v.wire.point(v,g,a),v.wire.point(v,g,b))
			assert(W.active(s) and (W.queued(s)==[a,b] or s.fleet.wire.live==[a,b]),str([a,b,v.wire.note]))
			if k and n==7: await t.capture("skywire")
	for step in 300:
		if not W.active(s): break
		tune(t)
		t.wait_for_drive(1.)
	assert(W.reward(s)==544 and W.balanced(W.tree(s)))
	print("Winch shifts ",shifts)
	await t.capture("skywire-star")
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Skywire | %.2f seconds | %.2f cumulative"%[t.elapsed-begin,t.elapsed+t.crown])
