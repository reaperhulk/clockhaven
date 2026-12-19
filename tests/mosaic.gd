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

class SoundProbe:
	var state
	var clicks := 0
	const LATCH = preload("res://audio/latch.wav")
	func screen_point(p): return Vector2(p.x,p.z)
	func play_sound(sample,db,x,pitch):
		assert(sample==LATCH and db<0. and is_finite(x) and pitch>0.)
		clicks += 1

func verify_trips(s,v):
	# Ray six uses all three starter dies. The first two release at
	# separate shaft angles, the third always waits for the player.
	var a = s.simulation_copy()
	assert(a.fleet.mosaic.aboard==7 and a.fleet.mosaic.trained==7)
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a.restore(0.)
	var b = a.simulation_copy()
	var parked = a.simulation_copy()
	parked.couplings[4] = 0
	parked.advance_offline(120.)
	assert(parked.fleet.mosaic.released==0 and is_equal_approx(R.distance(parked),R.distance(s)))
	var ear := preload("res://mosaic_view.gd").new()
	var probe := SoundProbe.new()
	probe.state = a
	var expected := 0
	for step in 800:
		var before := expected
		var distance := R.distance(a)
		for i in 2:
			if distance>=P.contact(i,i)+.36: expected |= 1<<i
		assert(a.fleet.mosaic.released==expected)
		assert(ear.listen(v,probe)==(expected^before))
		assert(ear.listen(v,probe)==0)
		if expected!=before:
			ear.heard_ray = -1
			assert(ear.listen(v,probe)==0)
		assert(is_equal_approx(R.load_at(a),P.weight(7^expected)*a.Rime.ratio(a)))
		if P.releasable(a):
			assert(expected==3 and P.releasable(a)==4 and probe.clicks==2)
			b.advance_offline(step*.05)
			assert(b.fleet.mosaic==a.fleet.mosaic and is_equal_approx(R.distance(a),R.distance(b)))
			assert(is_equal_approx(a.brass,b.brass))
			return
		a.advance(.05)
	assert(false,"Missing manual crown release")

var released := 0

func unload(t):
	var s = t.game.state
	var v = t.map.sunline
	var ray := P.count(s)
	var ready := P.releasable(s)
	if not ready or t.decision!=1. or "--keep-dies" in OS.get_cmdline_user_args():
		t.wait_for_drive(.5)
		return
	t.wait_for_drive(1.)
	if ray!=P.count(s): return
	for i in 8:
		if not ready&(1<<i): continue
		var lane := R.lane(i)
		var before := R.load_at(s)
		var position := R.distance(s)
		assert(not P.release_die(s,(lane+1)%4,i,ray))
		assert(not P.release_die(s,lane,i,ray-1))
		t.pull(v.guide(t.game,lane),v.tag(t.game,i))
		assert(not P.releasable(s)&(1<<i) and R.load_at(s)<before,str([ray,i,v.held]))
		assert(is_equal_approx(position,R.distance(s)))
		assert(not P.release_die(s,lane,i,ray))
		if released==0:
			var restored = s.simulation_copy()
			if OS.get_environment("NORTH_SAVE_TEST")=="1":
				assert(s.save_game()==OK)
				restored.restore(0.)
			assert(is_equal_approx(R.load_at(restored),R.load_at(s)))
			assert(not P.release_die(restored,lane,i,ray))
			var paused = restored.simulation_copy()
			paused.couplings[4] = 0
			paused.advance_offline(100.)
			assert(is_equal_approx(R.distance(paused),position))
			restored.advance_offline(180.)
			assert(restored.fleet.mosaic.crowns==[0])
			assert(restored.fleet.mosaic.released==0)
		released += 1
		return

func play(t):
	var g = t.game
	var s = g.state
	var v = t.map.sunline
	var captured := false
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
		assert(is_equal_approx(R.load_at(s),P.weight(w.aboard & ~w.released)*s.Rime.ratio(s)))
		if n==1: continuity(s)
		if n==3:
			t.key(KEY_F1)
			assert(g.controls_open)
			await t.capture("sunburst-help")
			t.check_controls("Sunburst   [T]")
			t.key(KEY_F1)
		if n==32:
			await t.capture("paired")
		if n in [12,30]:
			await t.capture("presses-%d"%n)
		for k in 240:
			if not w.queued: break
			if n==33 and k==0: await t.capture("auto-cams")
			if n==33 and P.releasable(s) and not captured:
				captured = true
				await t.capture("release-die")
			unload(t)
		assert(not w.queued and P.index(s)==n+1)
		if n==5 and released:
			verify_trips(s,v)
		if n==23:
			t.key(KEY_V)
			t.settle()
			await t.capture("half-sun")
			t.key(KEY_V)
			t.settle()
		if n%8==7: print("Ray ",n+1," at ",t.elapsed-start)
	for k in 240:
		if not R.active(s): break
		unload(t)
	print("Released ",released," dies | crowns ",w.get("crowns",[]).size())
	assert(P.count(s)==48 and not P.send(s) and not P.toggle(s,0))
	var old = s.simulation_copy()
	old.fleet.mosaic.erase("crowns")
	old.fleet.mosaic.erase("released")
	var reward := R.reward(old)
	for i in 8:
		if not P.releasable(old)&(1<<i): continue
		assert(P.release_die(old,R.lane(i),i,P.SIZE))
		assert(not P.release_die(old,R.lane(i),i,P.SIZE))
	assert(not P.releasable(old) and R.reward(old)==reward+6*P.SIZE)
	assert(old.fleet.mosaic.crowns.size()==P.SIZE)
	if t.decision==1. and "--keep-dies" not in OS.get_cmdline_user_args():
		assert(released in range(48,58) and w.crowns.size()>=40)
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
