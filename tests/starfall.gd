extends RefCounted
const S = preload("res://starfall.gd")
const H = preload("res://high_line.gd")

func resume(s):
	var file := ConfigFile.new()
	for key in s.SAVE_KEYS: file.set_value("town",key,s.get(key))
	var saved := ConfigFile.new()
	assert(saved.parse(file.encode_to_text())==OK)
	var copy = s.simulation_copy()
	copy.restore_config(saved,0.)
	assert(S.inside(copy) and is_equal_approx(H.progress(copy),H.progress(s)))
	var stalled = copy.simulation_copy()
	stalled.couplings[4] = 0
	stalled.advance_offline(60.)
	assert(is_equal_approx(H.progress(stalled),H.progress(s)))
	copy.advance_offline(90.)
	assert(S.count(copy)==S.count(s)+1 and not H.active(copy))
	assert(copy.fleet.beacons.trade==s.fleet.beacons.trade+S.TRADE)
	assert(not S.start(copy))

func play(t):
	var g = t.game
	var s = g.state
	var c = t.map.sunline.line.parade.watch.chimes
	var v = c.high
	var sky = v.stars
	var start: float = t.elapsed
	t.visit(c.ENTRY.get_center())
	t.visit(v.ENTRY.get_center())
	t.visit(sky.ENTRY.get_center())
	var h: Dictionary = s.fleet.beacons.high
	assert(S.inside(s) and S.count(s)==0)
	var d: Dictionary = h.sky
	var error := 0.
	var samples := 0
	var rings := 0
	var hands := 0
	for i in S.SIZE:
		if i: t.visit(v.CLUTCH.get_center())
		assert(h.at==i and S.count(s)==i and not S.start(s))
		assert(not H.enter(s,0) and not H.engage(s,i) and not H.put(s,i,0,1))
		if i in [0,4,12]: await t.capture("stars-start%d"%i)
		var fixed := S.fixed(i)
		if fixed>=0:
			assert(not S.set_hand(s,fixed,0.))
			var before: float = d.angles[fixed]
			var p0: Vector2 = sky.point(v,g,fixed,before)
			t.pull(p0,sky.point(v,g,fixed,before+PI))
			assert(d.angles[fixed]==before)
			for k in S.choices(i):
				if S.aligned(d,i,fixed): break
				var p: Vector2 = sky.option(k).get_center()
				t.wait_for_drive(t.decision)
				t.pull(p,p)
			assert(S.aligned(d,i,fixed))
		for j in 5:
			if j==fixed: continue
			var a: Vector2 = sky.point(v,g,j,d.angles[j])
			var b: Vector2 = sky.point(v,g,j,S.star(i,j)-S.travel(d,j))
			var landing: Vector2 = sky.point(v,g,j,d.angles[j]+S.travel(d,j))
			if landing.distance_to(a)>14 and (i+j)%2==0:
				a = landing+Vector2(2,-2)
				b = sky.point(v,g,j,S.star(i,j))
				rings += 1
			else: hands += 1
			# Aim slightly inside or outside the exact center of the mark.
			b += Vector2.from_angle(i+j)*3.
			t.wait_for_drive(t.decision)
			t.pull(a,b)
			assert(S.aligned(d,i,j),str([i,j,a,b,d]))
		var trade: int = s.fleet.beacons.trade
		var clutch: Vector2 = v.CLUTCH.get_center()
		t.pull(clutch,clutch)
		assert(H.active(s) and not S.leave(s) and not S.select(s,0))
		S.finish(s)
		assert(S.count(s)==i and s.fleet.beacons.trade==trade)
		var base: float = s.Honey.travel(s)
		for step in 200:
			t.wait_for_drive(.2)
			if not H.active(s): break
			if step==2 and i in [0,12,24]:
				resume(s)
				await t.capture("stars-running%d"%i)
			if DisplayServer.get_name()=="headless": continue
			var delta: float = (s.Honey.travel(s)-base)*s.Beacons.ratio(s,H.SPANS[i])
			for j in 5:
				var gear: int = h.built[i].parts[j]
				delta *= -float(H.TEETH[gear])/H.TEETH[2-gear]
				var pose: Transform3D = v.groups[12].get_instance_transform(i*5+j)
				var actual := Vector3.BACK.signed_angle_to(pose.basis.z,Vector3.UP)
				error = maxf(error,absf(angle_difference(d.angles[j]-delta,actual)))
				samples += 1
		assert(S.count(s)==i+1 and s.fleet.beacons.trade==trade+S.TRADE)
		for j in 5: assert(absf(angle_difference(d.maps[i][j],S.star(i,j)))<.00001)
		if i in [0,24]: await t.capture("stars-lit%d"%i)
	assert(rings>10 and hands+rings==104)
	print("PASS: Starfall input | ",rings," rings | ",hands," hands | 21 fixed")
	assert(v.groups[11].visible_instance_count==125 and v.groups[12].visible_instance_count==125)
	assert(error<.0001,str(error))
	t.visit(v.BACK.get_center())
	t.visit(v.BACK.get_center())
	t.visit(c.BACK.get_center())
	assert(not S.inside(s) and not H.inside(s) and not c.inside)
	assert(v.groups[13].visible_instance_count==125 and v.groups[14].visible_instance_count==105)
	assert(v.groups[v.stars.ELBOW].visible_instance_count==5)
	await t.capture("stars-skyline")
	print("PASS: Starfall | %.2f seconds | %.2f cumulative | %d samples | %.6f degrees"%[t.elapsed-start,t.crown+t.elapsed,samples,rad_to_deg(error)])
