extends RefCounted
const L = preload("res://lantern.gd")
const Policy = preload("res://tests/lantern_model.gd")

func play(t):
	var g = t.game
	var s = g.state
	var v = t.map.sunline
	var line = v.line
	var d = line.bridge
	var f = d.freight
	var start: float = t.elapsed
	t.key(KEY_COMMA)
	t.settle()
	for button in [v.wire.post.ENTRY,line.ENTRY,d.ENTRY,f.ENTRY]:
		t.pull(button.get_center(),button.get_center())
		t.settle()
	assert(f.inside)
	var trade := 0
	for n in L.SIZE:
		if not L.active(s):
			t.wait_for_drive(t.decision)
			var car := Policy.pick(s,n,t.decision>1.)
			t.pull(f.plate(car).get_center(),f.dock(d,line,v,g))
		assert(L.active(s) and s.fleet.lantern.live.n==n,str([n,f.note]))
		trade += s.fleet.lantern.live.bonus
		if L.can_book(s):
			t.wait_for_drive(t.decision)
			t.pull(f.NEXT.get_center(),f.NEXT.get_center())
			t.settle()
			t.wait_for_drive(t.decision)
			if n%33==0: await t.capture("lantern-"+str(n))
			if L.count(s)==n:
				assert(f.planning)
				var car := Policy.pick(s,n+1,t.decision>1.)
				t.pull(f.plate(car).get_center(),f.dock(d,line,v,g))
				t.settle()
				assert(not f.planning and s.fleet.lantern.queue.car==car)
		for step in 160:
			if L.count(s)>n: break
			if L.aligned(s) and not s.fleet.lantern.live.sealed:
				var stamp: Vector2 = f.gate(d,line,v,g)
				t.pull(stamp,stamp)
				assert(s.fleet.lantern.live.sealed)
				trade += 25
			var remaining: float = s.fleet.lantern.live.drop-s.Honey.travel(s)
			t.wait_for_drive(2. if remaining>6. else .5)
		assert(L.count(s)==n+1 and L.reward(s)==trade)
		t.settle()
	await t.capture("lantern-done")
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Lantern Freight | %.2f seconds | %.2f cumulative | %d trade"%[t.elapsed-start,t.elapsed+t.crown,trade])
