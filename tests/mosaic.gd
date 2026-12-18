extends RefCounted
const P = preload("res://mosaic.gd")
const R = P.R

func continuity(s):
	var idle = s.simulation_copy()
	idle.couplings[4] = 0
	idle.advance_offline(250.)
	assert(R.distance(idle)==R.distance(s) and P.count(idle)==0)
	var a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a.restore(0.)
		assert(a.fleet.mosaic==s.fleet.mosaic)
	var b = s.simulation_copy()
	a.advance_offline(230.)
	for i in 460: b.advance(.5)
	assert(a.fleet.mosaic==b.fleet.mosaic and P.count(a)==2)
	assert(is_equal_approx(a.brass,b.brass) and is_equal_approx(a.Honey.travel(a),b.Honey.travel(b)))

func registration(v):
	# Check both straights in the rail frame. The stamp face and tile top
	# must meet where the corresponding bit changes, including multi-dies.
	for i in 8:
		for j in 6:
			var at := P.contact(i,j)
			var change := P.stamp(1<<i,at)^P.stamp(1<<i,at-.001)
			assert(change==(P.DIES[i]&(1<<j)))
			if not change: continue
			var tile: Vector3 = v.route(at)*(v.mosaic.jewels[j].position+Vector3.UP*.065)
			var arm: Node3D = v.mosaic.levers[i]
			var tip: Node3D = v.mosaic.punches[i]
			var die := arm.position+Basis(Vector3.UP,-PI)*Vector3(tip.position.x,-1.595,tip.position.z)
			assert(die.distance_to(tile)<.0001)
			assert(P.stroke(i,at)==1. and P.stroke(i,at-.38)==0.)

func play(t):
	var g = t.game
	var s = g.state
	var v = t.map.sunline
	var start: float = t.elapsed
	if t.fieldwork:
		t.key(KEY_9)
		assert(g.survey.opened and g.survey.access(s).rfind(true)==36)
		t.key(KEY_ENTER)
	else:
		t.key(KEY_T)
		t.settle()
		t.key(KEY_V)
	t.settle()
	assert(P.ready(s) and not P.send(s))
	t.wait_for_drive(.25)
	registration(v)
	await t.capture("sunburst")
	var w: Dictionary = s.fleet.mosaic
	t.pull(v.tag(g,0),v.tag(g,2))
	assert(w.draft==7)
	t.pull(v.tag(g,2),v.tag(g,0))
	assert(w.draft==0)
	for n in P.SIZE:
		assert(P.index(s)==n)
		var chosen := -1
		for mask in 1<<P.stations(n):
			if P.stamp(mask)!=P.PANELS[n]: continue
			if chosen<0 or (P.weight(mask)<P.weight(chosen) if t.decision==1. else P.bonus(mask)>P.bonus(chosen)):
				chosen = mask
		assert(chosen>0)
		if n==1:
			var help: Vector2 = v.mosaic.HELP.get_center()
			t.pull(help,help)
			assert(v.mosaic.hint==0)
		for j in 8:
			if chosen&(1<<j):
				t.wait_for_drive(t.decision)
				t.pull(v.tag(g,j),v.tag(g,j))
		if n==33: await t.capture("heavy-presses")
		assert(w.draft==chosen,str([n,w,chosen]))
		t.wait_for_drive(t.decision)
		t.pull(v.hub(g,0),v.hub(g,1))
		assert(w.draft==0 and R.active(s),str([v.note,w]))
		assert(is_equal_approx(R.load_at(s),P.weight(w.aboard)*s.Rime.ratio(s)))
		if n==1: continuity(s)
		if n==3:
			t.key(KEY_F1)
			assert(g.controls_open)
			await t.capture("sunburst-help")
			t.key(KEY_F1)
		if n==32:
			await t.capture("paired")
		if n in [12,30]:
			await t.capture("presses-%d"%n)
		for k in 240:
			if not w.queued: break
			t.wait_for_drive(.5)
		assert(not w.queued and P.index(s)==n+1)
		if n==23:
			t.key(KEY_V)
			t.settle()
			await t.capture("half-sun")
			t.key(KEY_V)
			t.settle()
		if n%8==7: print("Ray ",n+1," at ",t.elapsed-start)
	for k in 240:
		if not R.active(s): break
		t.wait_for_drive(.5)
	assert(P.count(s)==48 and not P.send(s) and not P.toggle(s,0))
	for i in P.SIZE: assert(P.stamp(w.log[i])==P.PANELS[i])
	t.key(KEY_V)
	t.settle()
	assert(v.close==-2)
	assert(v.mosaic.fitted==48 and v.mosaic.panes.mesh.get_surface_count()==1)
	await t.capture("sun-restored")
	t.key(KEY_V)
	t.settle()
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Sunburst | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.crown+t.elapsed])
