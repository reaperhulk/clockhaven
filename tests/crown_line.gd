extends RefCounted
const L = preload("res://crown_line.gd")
const Policy = preload("res://tests/line_model.gd")

func play(t):
	var g = t.game
	var s = g.state
	var v = t.map.sunline
	var d = v.line
	var start: float = t.elapsed
	t.key(KEY_COMMA)
	t.settle()
	var p: Vector2 = v.wire.post.ENTRY.get_center()
	t.pull(p,p)
	t.settle()
	assert(v.wire.post.bells.opened)
	p = d.ENTRY.get_center()
	t.pull(p,p)
	t.settle()
	assert(v.close==-13)
	await t.capture("line-start")
	var reservations := 0
	var staged: bool = t.decision==1. and not t.fieldwork
	for i in 126:
		var k := 2 if L.active(s) else Policy.choice(s,t.decision>1. or t.fieldwork)
		if not L.active(s):
			t.wait_for_drive(t.decision)
			t.pull(d.plate(k).get_center(),d.socket(v,g))
		assert(L.active(s) and s.fleet.line.k==k,str([i,d.notice]))
		for step in 240:
			if L.count(s)!=i: break
			if i==1 and L.progress(s)>.42 and L.progress(s)<.6: await t.capture("line-hinge")
			if staged and L.adjoining(s) and not L.queued(s) and L.progress(s)>=.55:
				t.settle()
				var aim: Vector2 = d.socket(v,g)
				assert(Rect2(85,196,1110,333).has_point(aim),str(aim))
				if not reservations: await t.capture("line-neighbour")
				t.pull(d.plate(2).get_center(),aim)
				assert(L.queued(s) and d.bays[i/3+1].pairs.is_empty())
				if not reservations: await t.capture("line-reserved")
				reservations += 1
			t.wait_for_drive(2. if L.progress(s)<.80 else .5)
		assert(L.count(s)==i+1)
		if i%3==2: t.settle()
		if i in [2,62,125]: await t.capture("line-"+str(i))
	assert(reservations==(L.SIZE-L.STREETS.size() if staged else 0))
	if staged: assert(t.gaps.filter(func(gap): return gap[0]>34.).size()<=6)
	print("Plinths staged ",reservations)
	assert(L.stars(s)==(42 if t.decision>1. or t.fieldwork else 14))
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Crown Line | %.2f seconds | %.2f cumulative | %d seals"%[t.elapsed-start,t.elapsed+t.crown,L.stars(s)])
