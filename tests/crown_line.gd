extends RefCounted
const L = preload("res://crown_line.gd")
const Policy = preload("res://tests/line_model.gd")

# Use the plinth lift to recover the previous station's missed seal.
# Spend the normal decision interval on every transfer and on fitting.
func refit(t,d,v,n: int):
	var s = t.game.state
	t.settle()
	var p: Vector2 = d.REFIT.get_center()
	t.pull(p,p)
	t.settle()
	assert(d.tuning==n and d.return_to_lift)
	for step in 2:
		if L.gallery(d.draft)==L.seal(n): break
		t.wait_for_drive(t.decision)
		var slow := L.gallery(d.draft)>L.seal(n)
		var j := 0 if (d.draft[0]>0 if slow else d.draft[0]<2) else 1
		t.pull(d.marker(v,t.game,j if slow else 2,false),d.marker(v,t.game,2 if slow else j,false))
	t.wait_for_drive(t.decision)
	p = d.plate(1).get_center()
	t.pull(p,p)
	t.settle()
	assert(d.tuning<0 and not d.wide and not L.missed(s,n) and L.active(s))

func play(t,from_chapter := false,early := false):
	early = early or t.hands_on
	var g = t.game
	var s = g.state
	var v = t.map.sunline
	var d = v.line
	var start: float = t.elapsed
	if not from_chapter:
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
	var recovered := 0
	var reservations := 0
	var crossings := 0
	var rigged := false
	var staged: bool = t.decision==1. and not t.fieldwork
	var pending := -1
	for i in 126:
		var k := pending if pending>=0 else Policy.choice(s,t.decision>1. or t.fieldwork)
		assert(L.active(s)==(pending>=0))
		pending = -1
		if not L.active(s):
			t.wait_for_drive(t.decision)
			var target: Vector2 = d.socket(v,g)
			t.pull(target if early else d.plate(k).get_center(),target+d.DIRECTIONS[k]*100. if early else target)
		assert(L.active(s) and s.fleet.line.k==k,str([i,d.notice]))
		for step in 240:
			if L.count(s)!=i: break
			if i==1 and L.progress(s)>.42 and L.progress(s)<.6: await t.capture("line-hinge")
			if staged and i%3==0 and L.progress(s)>=.12 and L.missed(s,i/3-1):
				refit(t,d,v,i/3-1)
				recovered += 1
			if early and i%3<2 and not L.queued(s) and L.progress(s)>=L.cue(s):
				if i==0: await t.capture("line-cue")
				var socket: Vector2 = d.socket(v,g)
				for pair in [2,1,0]:
					if L.legal(s,pair):
						t.pull(socket,socket if d.only_pair(s)>=0 else socket+d.DIRECTIONS[pair]*100.)
						pending = pair
						assert(L.queued(s) and s.fleet.line.next==pair)
						break
			if staged and L.last_beacon(s) and L.progress(s)>=.45 and not rigged:
				t.settle()
				await t.capture("line-last")
				var hub: Vector2 = d.route_point(v,g)
				t.pull(hub,hub)
				t.settle()
				var b = d.bridge
				assert(b.inside and not s.Skybridge.open(s))
				var drums := preload("res://tests/bridge_model.gd").pick(0,false)
				for side in 2:
					t.wait_for_drive(t.decision)
					t.pull(b.plate(drums[side]).get_center(),b.point(d,v,g,side))
				t.settle()
				assert(b.links[0].drums==drums and b.B.first_drums(s)==drums)
				var balance: float = s.brass
				t.pull(b.point(d,v,g,0),b.point(d,v,g,1))
				assert(b.draft==drums and s.brass==balance and not s.Skybridge.active(s))
				await t.capture("line-drums")
				rigged = true
			if staged and L.staging(s) and not L.queued(s) and L.progress(s)>=(L.cue(s) if early else .55):
				if L.crossing(s):
					t.settle()
					if not crossings: await t.capture("line-route")
					var hub: Vector2 = d.route_point(v,g)
					t.pull(hub,hub)
					t.settle()
					assert(d.scouting)
					if not crossings: await t.capture("line-scout")
					crossings += 1
				t.settle()
				var aim: Vector2 = d.socket(v,g)
				assert(Rect2(85,196,1110,333).has_point(aim),str(aim))
				if not reservations: await t.capture("line-neighbour")
				if early: t.pull(aim,aim+Vector2.RIGHT*100.)
				else: t.pull(d.plate(2).get_center(),aim)
				pending = 2
				assert(L.queued(s) and d.bays[i/3+1].pairs.is_empty())
				if crossings==1 and L.crossing(s):
					var label: Vector2 = d.route_label(d.route_point(v,g)).get_center()
					t.pull(label,label)
					t.settle()
					assert(not d.scouting and L.queued(s))
					label = d.route_label(d.route_point(v,g)).get_center()
					t.pull(label,label)
					t.settle()
					assert(d.scouting and L.queued(s))
				if not reservations: await t.capture("line-reserved")
				reservations += 1
			t.wait_for_drive(2. if L.progress(s)<.80 else .5)
		assert(L.count(s)==i+1)
		if i%3==2: t.settle()
		if i in [2,62,125]: await t.capture("line-"+str(i))
	assert(reservations==(L.SIZE-1 if staged else 0))
	assert(crossings==(L.STREETS.size()-1 if staged else 0) and rigged==staged)
	if staged:
		assert(d.bridge.inside and s.Skybridge.open(s))
		await t.capture("line-ready")
	print("Plinths staged ",reservations," | crossings ",crossings," | drums ",rigged)
	if staged:
		assert(t.gaps.all(func(gap): return gap[0]<34.) and t.elapsed-t.released<34.)
		var excess := maxf(0.,t.elapsed-t.released-15.)
		for gap in t.gaps: excess += maxf(0.,gap[0]-15.)
		print("Crown Line excess beyond 15s ",excess)
		assert(excess<.25*(t.elapsed-start),str(excess))
		assert(L.stars(s)==L.SIZE-int(L.missed(s,L.SIZE-1)))
		print("Recovered during lifts ",recovered)
	assert(L.stars(s)==(42 if t.decision>1. or t.fieldwork else 14+recovered))
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Crown Line | %.2f seconds | %.2f cumulative | %d seals"%[t.elapsed-start,t.elapsed+t.crown,L.stars(s)])
