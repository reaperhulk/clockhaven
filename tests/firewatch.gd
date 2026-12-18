extends RefCounted
const B = preload("res://beacons.gd")

func continuity(s):
	var paused = s.simulation_copy()
	paused.couplings[4] = 0
	paused.advance_offline(90.)
	assert(B.progress(paused)==B.progress(s))
	var a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a.restore(0.)
		assert(is_equal_approx(B.progress(a),B.progress(s)))
	var b = s.simulation_copy()
	a.advance_offline(90.)
	for k in 180: b.advance(.5)
	assert(B.count(a)==B.count(s)+1 and B.count(a)==B.count(b))
	assert(B.reward(a)==B.reward(b) and a.fleet.beacons==b.fleet.beacons)
	assert(is_equal_approx(a.Honey.travel(a),b.Honey.travel(b)))

func play(t):
	var g = t.game
	var s = g.state
	var v = t.map.sunline
	var line = v.line
	var f = line.parade
	var w = f.watch
	var start: float = t.elapsed
	assert(f.inside and not B.count(s))
	var poor = s.simulation_copy()
	poor.brass = B.COST-1
	assert(not B.start(poor,0) and not B.active(poor))
	t.pull(w.TAB.get_center(),w.TAB.get_center())
	assert(w.inside)
	await t.capture("firewatch")
	var traded := 0
	for r in 8:
		var last := 0
		while B.next(s,r)>=0:
			var i := B.next(s,r)
			var n := B.count(s)
			var a: Vector2 = w.point(line,v,g,i,false)
			var b: Vector2 = w.point(line,v,g,i,true)
			assert(w.hit(line,v,g,a)==r and a.distance_to(b)>55.,str([r,i,a,b]))
			if n==0:
				t.pull(a,a)
				assert(not B.active(s))
			t.wait_for_drive(t.decision)
			var money: float = s.brass
			t.pull(a,b)
			assert(B.active(s) and is_equal_approx(money-s.brass,B.COST),str([r,i,a,b,w.message]))
			assert(not B.start(s,r) and not B.fit(s,1) and not s.Parade.begin(s,0))
			var lens := 1+n%2
			t.settle()
			t.wait_for_drive(.8)
			if n==0:
				var plain = s.simulation_copy()
				plain.advance_offline(90.)
				assert(B.reward(plain)==80 and B.count(plain)==1 and not B.active(plain))
				t.key(KEY_F1)
				assert(g.controls_open)
				await t.capture("firewatch-help")
				t.key(KEY_ESCAPE)
			var seat := B.hub(s,i)
			var tower: Dictionary = w.towers[i]
			var rod = tower.rod
			for j in 160:
				if not B.active(s): break
				var u := B.progress(s)
				var h: float = s.Honey.travel(s)
				var angle: float = tower.head.rotation.y
				assert(absf(rod.scale.y-u*B.LEAD*B.turns(s,i))<.00001)
				assert(absf(tower.head.position.y-rod.position.y-rod.scale.y)<.00001)
				assert(tower.bands.size()==(5 if u<B.OPEN else 0))
				if B.ready(s):
					t.wait_for_drive(t.decision)
					if n in [0,9]: await t.capture("firewatch-lens%d"%n)
					var load := B.load_at(s)
					var plan: Vector3 = s.Rain.forecast(s,B.load_for(s,lens)-load)
					var at := B.progress(s)
					var eye: Vector2 = w.socket(g,i)
					assert(Rect2(280,140,860,490).has_point(eye),str([i,eye]))
					var axis: Vector2 = g.screen_point(tower.head.to_global(Vector3.UP*1.24))
					assert(absf(eye.x-axis.x)<.1 and eye.y>axis.y)
					t.pull(w.tray(lens).get_center(),eye)
					assert(s.fleet.beacons.jack.lens==lens and not B.fit(s,3-lens))
					assert(B.progress(s)==at and (B.load_at(s)<load)==(lens==1))
					assert(absf(s.Honey.load_at(s)-plan.x)<.001,str([s.Honey.load_at(s),plan]))
					if n in [0,32]: continuity(s)
					if n in [0,9]:
						t.wait_for_drive(.25)
						await t.capture("firewatch-lit%d"%n)
					continue
				t.wait_for_drive(.5)
				var delta: float = (s.Honey.travel(s)-h)*B.ratio(s,i)
				assert(delta>0. and absf(absf(angle_difference(angle,tower.head.rotation.y))-delta)<.0001,str([i,angle,tower.head.rotation.y,delta]))
				assert(tower.head.rotation.y==line.bays[seat].stack[2].rotation.y)
			t.settle()
			t.wait_for_drive(.8)
			traded += (110 if lens==1 else 150)+(30 if last else 0)
			last = lens
			assert(B.count(s)==n+1 and B.reward(s)==traded)
			if n==15: await t.capture("firewatch-middle")
	assert(B.count(s)==33 and w.towers.size()==33)
	for i in 33:
		var a: Dictionary = w.towers[i]
		assert(a.lamp.material_override.emission_enabled)
		for j in i:
			assert(a.rod.position.distance_to(w.towers[j].rod.position)>2.8)
	var reset = s.simulation_copy()
	reset.rewind()
	assert(not B.count(reset) and not B.active(reset))
	await t.capture("firewatch-complete")
	if t.output:
		var metric := RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
		var grouped := RenderingServer.get_rendering_info(metric)
		var groups := []
		for key in line.bridge.batches:
			if not key.begins_with("watch"): continue
			var group: Dictionary = line.bridge.batches[key]
			groups.append(group)
			assert(group.draw.visible)
			group.draw.visible = false
			for node in group.nodes: node.visible = true
		assert(groups.size()==4)
		await t.capture("firewatch-unbatched")
		var separate := RenderingServer.get_rendering_info(metric)
		assert(grouped<separate)
		print("Firewatch draws | grouped ",grouped," | separate ",separate)
		for group in groups:
			group.draw.visible = true
			for node in group.nodes: node.visible = false
	assert(t.gaps.all(func(gap): return gap[0]<60.))
	print("PASS: Firewatch | %.2f seconds | %.2f cumulative | %d trade"%[t.elapsed-start,t.elapsed+t.crown,B.reward(s)])
