extends RefCounted
const P = preload("res://post.gd")
const M = P.Music

# Prefer distant roofs, then follow matching beats along the same line.
# Bound the length of detours so a combined trip stays responsive.
static func pack(s,single: bool) -> Array:
	var net: Dictionary = s.Wire.tree(s)
	var order := []
	var beat := -1
	for j in (1 if single else 4):
		var best := -1
		var cost := 100
		for n in range(1,27):
			if M.done(s,n) or P.pending(s,n) or n in order: continue
			var trial := order+[n]
			var length := P.route(net,trial).size()
			if order and (length>17 or M.setting(s,trial)!=beat): continue
			var value := length if order else -length
			if value<cost:
				cost = value
				best = n
		if best<0: break
		order.append(best)
		beat = M.setting(s,order)
	return order

func play(t):
	var g = t.game
	var s = g.state
	var v = t.map.sunline
	var d = v.wire.post
	var b = d.bells
	var start: float = t.elapsed
	t.key(KEY_COMMA)
	t.settle()
	t.pull(d.ENTRY.get_center(),d.ENTRY.get_center())
	t.settle()
	assert(d.opened and b.opened)
	var single: bool = t.decision>1. and not t.fieldwork
	var together := "--queue-bells" in OS.get_cmdline_user_args()
	var queued := 0
	var total := 0
	var last := -1
	for j in 78:
		if total==78: break
		if last!=M.movement(s):
			last = M.movement(s)
			await t.capture("bells"+str(last))
		if M.can_compose(s):
			t.wait_for_drive(t.decision)
			if M.can_compose(s):
				t.pull(b.COMPOSE.get_center(),b.COMPOSE.get_center())
				assert(b.composing)
		var order := pack(s,single)
		var beat := M.setting(s,order)
		if b.beat!=beat:
			t.wait_for_drive(t.decision)
			var start_button: Vector2 = b.slot(beat).get_center()
			t.pull(start_button,start_button)
		for n in order:
			t.wait_for_drive(t.decision)
			var point: Vector2 = b.point(v,g,n)
			t.pull(point,point)
		assert(b.order==order,str([b.order,order,b.message]))
		if not single and not d.fast:
			t.wait_for_drive(t.decision)
			t.pull(d.SHIFT.get_center(),d.SHIFT.get_center())
		var pump: int = s.Wire.source(s.Wire.tree(s),order[0])
		var winch: Vector2 = b.point(v,g,pump)
		t.wait_for_drive(t.decision)
		t.pull(winch,winch)
		assert(M.playing(s))
		if M.queued(s):
			assert(M.queued(s)==[order,beat])
			queued += 1
		total += order.size()
		for step in 240:
			if not P.active(s) or (together and not M.queued(s) and M.can_compose(s)): break
			t.wait_for_drive(.5)
		assert(M.count(s)+(s.fleet.post.stops.size() if P.active(s) else 0)==total)
	if together:
		assert(queued>0)
		print("PASS: queued phrases ",queued)
	assert(total==78 and M.reward(s)==1404+8*(78-s.fleet.post.phrases))
	await t.capture("bells-complete")
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Sky Bells | %.2f seconds | %.2f cumulative | %d phrases | %d trade"%[t.elapsed-start,t.elapsed+t.crown,s.fleet.post.phrases,M.reward(s)])
