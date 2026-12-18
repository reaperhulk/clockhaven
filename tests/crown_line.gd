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
	for i in 126:
		var k := Policy.choice(s,t.decision>1. or t.fieldwork)
		t.wait_for_drive(t.decision)
		t.pull(d.plate(k).get_center(),d.socket(v,g))
		assert(L.active(s),str([i,d.notice]))
		for step in 240:
			if not L.active(s): break
			t.wait_for_drive(2. if L.progress(s)<.80 else .5)
		assert(L.count(s)==i+1)
		if i%3==2: t.settle()
		if i in [2,62,125]: await t.capture("line-"+str(i))
	assert(L.stars(s)==(42 if t.decision>1. or t.fieldwork else 14))
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Crown Line | %.2f seconds | %.2f cumulative | %d seals"%[t.elapsed-start,t.elapsed+t.crown,L.stars(s)])
