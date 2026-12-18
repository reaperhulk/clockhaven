extends RefCounted
const B = preload("res://skybridge.gd")
const Policy = preload("res://tests/bridge_model.gd")

func play(t):
	var g = t.game
	var s = g.state
	var v = t.map.sunline
	var line = v.line
	var d = line.bridge
	var start: float = t.elapsed
	t.key(KEY_COMMA)
	t.settle()
	for button in [v.wire.post.ENTRY,line.ENTRY,d.ENTRY]:
		t.pull(button.get_center(),button.get_center())
		t.settle()
	assert(d.inside)
	var trade := 0
	for i in 66:
		var drums := Policy.pick(i,t.decision>1.)
		for side in 2:
			if d.draft[side]==drums[side]: continue
			t.wait_for_drive(t.decision)
			t.pull(d.plate(drums[side]).get_center(),d.point(line,v,g,side))
		t.wait_for_drive(t.decision)
		assert(d.draft==drums)
		if i in [0,1,33]: await t.capture("bridge-"+str(i))
		t.pull(d.point(line,v,g,i%2),d.point(line,v,g,1-i%2))
		assert(B.active(s),str([i,d.note]))
		trade += B.bonus(drums,i%2==1)
		for step in 160:
			if not B.active(s): break
			t.wait_for_drive(2. if B.distance(s)<16. else .5)
		assert(B.count(s)==i+1 and B.reward(s)==trade)
		t.settle()
	await t.capture("bridges-done")
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Skybridges | %.2f seconds | %.2f cumulative | %d trade"%[t.elapsed-start,t.elapsed+t.crown,trade])
