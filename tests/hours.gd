extends RefCounted
const H = preload("res://hours.gd")
var gauge = preload("res://tests/ember.gd").new()

func best(n: int) -> int:
	var options := []
	for k in 3:
		assert(H.launch(n,k) not in options)
		options.append(H.launch(n,k))
	return options.find(H.gold(n))

func continuity(s):
	var idle = s.simulation_copy()
	idle.couplings[4] = 0
	idle.advance_offline(120.)
	assert(H.progress(idle)==H.progress(s))
	var a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a.restore(0.)
		assert(is_equal_approx(H.progress(a),H.progress(s)) and H.released(a)==H.released(s))
	var b = s.simulation_copy()
	a.advance_offline(150.)
	for i in 300: b.advance(.5)
	assert(H.count(a)==H.count(s)+1 and H.count(a)==H.count(b))
	assert(H.reward(a)==H.reward(b) and is_equal_approx(a.brass,b.brass))
	assert(is_equal_approx(a.Honey.travel(a),b.Honey.travel(b)))

func motion(t,i: int,k: int,dt := .2):
	var v = t.map.hours
	var s = t.game.state
	var d: Dictionary = v.clocks[i]
	var before: float = d.b.rotation.y
	var hand: float = d.hand.rotation.y
	var travel: float = s.Honey.travel(s)
	t.wait_for_drive(dt)
	gauge.mesh(d.a,d.b,H.TEETH[k],60-H.TEETH[k])
	var src = v.source(t.map,i)
	var offset: Vector3 = src.global_position-d.a.global_position
	assert(Vector2(offset.x,offset.z).length()<.0001)
	assert(absf(angle_difference(src.rotation.y,d.a.rotation.y+v.yaw(i)))<.00001)
	var delta: float = (travel-s.Honey.travel(s))*H.feed(s,i)*H.gain(k)
	assert(absf(angle_difference(d.b.rotation.y-before,delta))<.00002,str([i,k,delta,d.b.rotation.y-before]))
	assert(absf(angle_difference(d.hand.rotation.y-hand,delta))<.00002)

func play(t):
	var g = t.game
	var s = g.state
	var v = t.map.hours
	var start: float = t.elapsed
	assert(H.open(s) and not H.active(s) and H.count(s)==0)
	t.key(KEY_0)
	t.settle()
	assert(v.inside)
	await t.capture("hours")
	t.key(KEY_F1)
	assert(g.controls_open)
	await t.capture("hours-help")
	t.key(KEY_ESCAPE)
	var parked := 0
	var staged: bool = t.decision==1. or t.fieldwork
	for n in H.SIZE:
		t.settle()
		var i := n%3
		if n: assert(H.gold(n)==H.target(n-1))
		assert(v.inside and v.focus==i and H.count(s)==n)
		var k := best(n) if staged else n/3%3
		var point: Vector2 = v.hub(g)
		for j in 12: assert(Rect2(42,116,721,536).has_point(v.hub(g,j)),str([i,v.hub(g,j)]))
		if H.active(s):
			assert(staged and H.fitted(s,i)==k and s.fleet.hours.hand[i]==H.gold(n))
			assert(not H.linked(s) and H.progress(s)<.1)
		else:
			if not n:
				t.pull(v.tray(k).get_center(),Vector2(24,229))
				assert(H.fitted(s,i)==-1 and not H.engage(s,0))
			if H.fitted(s,i)!=k:
				t.wait_for_drive(t.decision)
				t.pull(v.tray(k).get_center(),point)
			assert(H.fitted(s,i)==k and not H.fit(s,n,k))
			var tick := H.launch(n,k)
			if not n:
				t.pull(point,v.hub(g,(tick+1)%12))
				assert(not H.active(s))
			t.wait_for_drive(t.decision)
			var cash: float = s.brass
			t.click(point,true,false)
			t.move_to(v.hub(g,tick))
			assert(v.held==3 and v.nearest(g,t.map.pointer)==tick)
			if n==0: await t.capture("hours-preview")
			t.click(v.hub(g,tick),false,false)
			assert(H.active(s) and not H.fit(s,n,(k+1)%3) and is_equal_approx(cash-H.COST,s.brass))
		t.wait_for_drive(.2)
		motion(t,i,k)
		if n<3:
			continuity(s)
			if OS.get_environment("HOURS_FRAMES"): await film(t,i,k,OS.get_environment("HOURS_FRAMES"))
		if n in [0,1,2,35]: await t.capture("hours-%d"%n)
		var slot := H.return_slot(s)
		if slot>=0 and staged and "--manual-clocks" not in OS.get_cmdline_user_args():
			t.wait_for_drive(t.decision)
			var load := H.load_at(s)
			var u := H.progress(s)
			var angle: float = v.clocks[i].hand.rotation.y
			if not parked:
				t.pull(point,v.tray((slot+1)%3).get_center())
				v.sync(t.map,s)
				assert(not H.released(s) and v.clocks[i].setter.visible)
				await t.capture("setter")
			t.click(point,true,false)
			t.move_to(v.tray(slot).get_center())
			v.sync(t.map,s)
			assert(not v.clocks[i].setter.visible)
			if not parked: await t.capture("setter-drag")
			t.click(v.tray(slot).get_center(),false,false)
			assert(H.released(s) and not H.park(s,slot))
			assert(is_equal_approx(H.load_at(s),.6*load) and is_equal_approx(H.progress(s),u))
			assert(v.clocks[i].hand.rotation.y==angle)
			if not parked:
				var changed = s.simulation_copy()
				assert(H.fit(changed,n+1,(slot+1)%3))
				assert(not H.released(changed) and is_equal_approx(H.load_at(changed),load))
				continuity(s)
				await t.capture("parked")
			parked += 1
			motion(t,i,k)
		if staged and n+1<H.SIZE:
			var other := best(n+1)
			if H.fitted(s,(n+1)%3)!=other:
				t.wait_for_drive(t.decision)
				t.pull(v.tray(other).get_center(),point)
			assert(H.fitted(s,(n+1)%3)==other and H.aligned(s))
			if "--manual-clocks" not in OS.get_cmdline_user_args():
				await handoff(t,n)
		if staged and n==H.SIZE-1 and "--manual-clocks" not in OS.get_cmdline_user_args():
			for step in 90:
				if H.progress(s)>=.5: break
				t.wait_for_drive(.5)
			t.wait_for_drive(t.decision)
			var dawn: int = s.Chorus.part(0,i)
			assert(not s.Chorus.stage(s,(dawn+1)%3))
			await t.capture("hours-dawn")
			t.pull(v.tray(dawn).get_center(),point)
			assert(s.fleet.hours.dawn==dawn and H.fitted(s,i)==k)
		var before: float = t.elapsed
		while H.count(s)==n and t.elapsed-before<90.:
			t.wait_for_drive(1.)
		assert(H.count(s)==n+1,str([n,H.progress(s)]))
		assert(absf(angle_difference(v.clocks[i].hand.rotation.y,PI-H.target(n)*v.STEP))<.00001)
		if staged: assert(H.reward(s)==14*(n+1))
	t.settle()
	await t.capture("hours-complete")
	if t.decision==1. and "--manual-clocks" not in OS.get_cmdline_user_args():
		assert(parked==6 and t.gaps.all(func(gap): return gap[0]<32.))
	t.key(KEY_ESCAPE)
	t.settle()
	if s.fleet.hours.has("dawn"):
		var tuned = s.simulation_copy()
		assert(tuned.Chorus.begin(tuned) and H.fitted(tuned,2)==tuned.Chorus.part(0,2))
	var fresh = s.simulation_copy()
	fresh.rewind()
	assert(not H.open(fresh) and not H.count(fresh))
	print("Parked setters ",parked)
	print("PASS: Kingdom Clocks | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.crown+t.elapsed])

func handoff(t,n: int):
	var s = t.game.state
	var v = t.map.hours
	var hour := H.target(n)
	var rim: Vector2 = v.hub(t.game,hour)
	var hub: Vector2 = v.hub(t.game)
	if n==0:
		assert(not H.link(s,hour))
		var wrong = s.simulation_copy()
		assert(H.fit(wrong,1,(best(1)+1)%3) and not H.aligned(wrong))
	for step in 90:
		if H.progress(s)>=.5: break
		t.wait_for_drive(.5)
	t.wait_for_drive(t.decision)
	assert(H.active(s) and not H.link(s,(hour+1)%12))
	var cash: float = s.brass
	if n==0:
		await t.capture("hours-link")
		var poor = s.simulation_copy()
		poor.brass = H.COST-1
		assert(not H.link(poor,hour))
		t.pull(rim,hub)
		assert(H.linked(s))
		t.pull(hub,rim)
		assert(not H.linked(s) and is_equal_approx(cash,s.brass))
	t.pull(rim,hub)
	assert(H.linked(s) and not H.link(s,hour) and is_equal_approx(cash-s.brass,H.COST))
	assert(not H.fit(s,n+1,(best(n+1)+1)%3))
	if n==0:
		await t.capture("hours-linked")
		var a = s.simulation_copy()
		if OS.get_environment("NORTH_SAVE_TEST")=="1":
			assert(s.save_game()==OK)
			a.restore(0.)
			assert(H.linked(a))
		var b = s.simulation_copy()
		var paused = s.simulation_copy()
		paused.couplings[4] = 0
		paused.advance_offline(180.)
		assert(H.linked(paused) and H.progress(paused)==H.progress(s))
		a.advance_offline(150.)
		for i in 300: b.advance(.5)
		assert(H.count(a)==2 and H.reward(a)==28 and not H.active(a))
		assert(H.reward(a)==H.reward(b) and is_equal_approx(a.brass,b.brass))
		assert(is_equal_approx(a.Honey.travel(a),b.Honey.travel(b)))

func film(t,i: int,k: int,folder: String):
	DirAccess.make_dir_recursive_absolute(folder)
	var original = t.game.state
	var before: float = t.elapsed
	t.game.state = original.simulation_copy()
	for j in 60:
		motion(t,i,k,1./24.)
		await RenderingServer.frame_post_draw
		var shot: Image = t.root.get_texture().get_image()
		assert(shot.save_jpg(folder.path_join("%03d.jpg"%(60*i+j)),.95)==OK)
	t.game.state = original
	t.elapsed = before
	t.wait_for_drive(0.)
