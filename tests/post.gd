extends RefCounted
const P = preload("res://post.gd")

static func pack(s,reverse: bool) -> Array:
	var stops := []
	var net: Dictionary = s.Wire.tree(s)
	var best := -1
	for n in range(1,27):
		if P.delivered(s,n): continue
		if best<0 or P.ancestors(net,n).size()>P.ancestors(net,best).size(): best = n
	if best<0: return []
	stops.append(best)
	while stops.size()<P.capacity(s):
		best = -1
		var cost := 1000
		for n in range(1,27):
			var trial := stops+[n]
			if P.problem(s,trial): continue
			var distance := P.route(net,trial).size()
			if distance<cost or (distance==cost and P.weight(s,n)>P.weight(s,best)):
				cost = distance
				best = n
		if best<0: break
		stops.append(best)
	if reverse: stops.reverse()
	return stops

func play(t):
	var g = t.game
	var v = t.map.sunline
	var s = g.state
	var d = v.wire.post
	var start: float = t.elapsed
	t.key(KEY_COMMA)
	t.settle()
	t.pull(d.ENTRY.get_center(),d.ENTRY.get_center())
	t.settle()
	assert(d.opened)
	await t.capture("post")
	var total := 0
	var returns := 0
	var last := -1
	for j in 78:
		if P.count(s)==P.SIZE: break
		if P.tier(s)!=last:
			last = P.tier(s)
			await t.capture("post-round"+str(last))
		var order := pack(s,t.decision>1.)
		var root: int = s.Wire.source(s.Wire.tree(s),order[0])
		var route := P.route(s.Wire.tree(s),order)
		for n in order:
			t.wait_for_drive(t.decision)
			var p: Vector2 = v.wire.point(v,g,n)
			t.pull(p,p)
		assert(d.stops==order)
		if not d.fast and last>0 and t.decision==1.:
			t.pull(d.SHIFT.get_center(),d.SHIFT.get_center())
		t.wait_for_drive(t.decision)
		var winch: Vector2 = v.wire.point(v,g,root)
		t.pull(winch,winch)
		assert(P.active(s) and s.fleet.post.path==route)
		for step in 1200:
			if not P.active(s): break
			var n := P.incoming(s)
			if n>=0 and not s.fleet.post.mark and (t.decision==1. or t.fieldwork):
				var p: Vector2 = v.wire.point(v,g,n)
				t.pull(p,p)
				assert(s.fleet.post.mark)
			t.wait_for_drive(.5)
		total += order.size()
		returns += P.returns(s.Wire.tree(s),order)
		assert(P.count(s)==total and not P.active(s),str([j,order,total,s.fleet.post]))
	assert(total==78 and d.flags.size()==78)
	assert(P.reward(s)==(1248 if t.decision==1. or t.fieldwork else 936)+6*returns)
	await t.capture("post-done")
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Night Post | %.2f seconds | %.2f cumulative | %d runs | %d spans"%[t.elapsed-start,t.elapsed+t.crown,s.fleet.post.runs,s.fleet.post.distance])
