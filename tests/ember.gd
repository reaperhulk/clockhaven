extends RefCounted
const E = preload("res://ember.gd")

func paths(i: int,seq: Array,out: Array):
	if seq.size()<5:
		for k in 5:
			if k not in seq: paths(i,seq+[k],out)
		return
	var r := 1.
	for j in 5:
		r *= E.gain(seq[j])
		if not E.allowed(i*5+j,r): return
	assert(is_equal_approx(r,1.))
	out.append(seq)

func choose(s,i: int,fast: bool) -> Array:
	var valid := []
	paths(i,[],valid)
	assert(valid.size()==[48,48,16,11,10,11,16,13,8,14,10,12][i],str([i,valid.size()]))
	var plan: Array = valid[0]
	var best := INF
	var counts := {}
	for route in valid:
		var cost := 0.
		var r := 1.
		for j in 5:
			var prefix: Array = s.fleet.ember.parts+route.slice(0,j)
			if not counts.has(prefix): counts[prefix] = [0,0,0,0,0]
			counts[prefix][route[j]] += 1
			r *= E.gain(route[j])
			cost += E.forecast(s,i*5+j,r).z
		if fast and cost<best:
			best = cost
			plan = route
	for prefix in counts:
		var options := E.options(prefix)
		for k in 5: assert(maxi(0,options[k])==counts[prefix][k])
	return plan

func mesh(a,b,teeth: int,driven: int):
	var d: Vector3 = b.position-a.position
	assert(absf(d.length()-.05*(teeth+driven))<.00002 and absf(d.y)<.00001)
	var beta := atan2(d.x,d.z)
	var error: float = (beta-a.rotation.y)*teeth+(beta+PI-b.rotation.y)*driven
	assert(absf(angle_difference(error,PI))<.0003,str(error))

func axle(a,b):
	var d: Vector3 = a.global_position-b.global_position
	assert(Vector2(d.x,d.z).length()<.0001)
	assert(absf(angle_difference(a.rotation.y,b.rotation.y))<.0001)

func check(t):
	var b = t.map.foundry
	axle(t.map.ridge.sun,b.feed[0])
	for j in 6: mesh(b.feed[j],b.feed[j+1],32,32)
	axle(b.feed.back(),b.spine[0])
	for j in b.spine.size()-1: mesh(b.spine[j],b.spine[j+1],32,32)
	for j in b.shops.size():
		var u: Dictionary = b.shops[j]
		axle(b.spine[2*(j/5)] if j%5==0 else b.shops[j-1].b,u.a)
		mesh(u.a,u.b,u.teeth,60-u.teeth)
		var d: Vector3 = u.b.position+Vector3.BACK.rotated(Vector3.UP,u.b.rotation.y)*b.THROW-u.ram.position
		assert(absf(d.z)<.00001 and absf(d.x)+.055<.379)
		assert(u.at.z-u.ram.position.z+b.FACE<=b.STRIKE+.00001)
		assert(b.STRIKE+.068<3.07-.79)

func motion(t,dt: float):
	var s = t.game.state
	var b = t.map.foundry
	var start: float = s.Honey.travel(s)
	var id: int = b.shops.size()-1
	var angle: float = b.shops[id].b.rotation.y if id>=0 else 0.
	t.wait_for_drive(dt)
	if id>=0:
		var parts: Array = s.fleet.ember.parts
		var r := E.relative(parts,id)*E.gain(parts[id])
		var delta: float = (s.Honey.travel(s)-start)*E.speed(s,r)*(-1 if id%5%2==0 else 1)
		assert(absf(angle_difference(angle+delta,b.shops[id].b.rotation.y))<.0001)
	if t.game.flight and t.game.flight.is_running(): t.settle()

func check_save(s):
	var a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a = s.get_script().new()
		a.restore(0.)
		assert(a.fleet.ember==s.fleet.ember)
		assert(absf(E.progress(a)-E.progress(s))<.000001)
	var u := E.progress(a)
	a.couplings[4] = 0
	a.advance_offline(300.)
	assert(is_equal_approx(E.progress(a),u))
	a = s.simulation_copy()
	var b = s.simulation_copy()
	a.advance_offline(600.)
	for j in 600: b.advance(1.)
	assert(a.fleet.ember==b.fleet.ember and not E.active(a))
	assert(absf(a.Honey.travel(a)-b.Honey.travel(b))<.0001 and is_equal_approx(a.brass,b.brass))
	a.rewind()
	assert(not E.open(a) and not E.count(a))

func check_cam(s,id: int,k: int):
	var trial = s.simulation_copy()
	assert(E.catch_heat(trial) and E.toggle_route(trial))
	var h: Dictionary = trial.fleet.hive
	var f: Dictionary = trial.fleet.ember
	while not E.pressure(trial):
		trial.advance(.1)
		assert(f.done==id-1)
	assert(not E.catch_heat(trial) and E.fit(trial,k) and not E.jacket(trial,id))
	var phase: float = trial.Honey.travel(trial)
	assert(E.toggle_route(trial) and f.has("vented") and E.trip(trial)==INF)
	assert(trial.Honey.travel(trial)==phase and phase>=lerpf(h.start,h.stop,E.EXHAUST)-1.e-8)
	assert(not E.pin(trial,f.done,id) and not E.divert(trial,f.done,id))

var predictions := 0

func preview(t,b,id: int,k: int):
	var g = t.game
	var s = g.state
	var f: Dictionary = s.fleet.ember.duplicate(true)
	var cash: float = s.brass
	var p: Vector2 = b.card(k).get_center()
	t.click(p,true,false)
	assert(b.pair==k and b.ghosts[0].visible and b.ghosts[1].visible)
	var teeth: int = E.TEETH[k]
	mesh(b.ghosts[0],b.ghosts[1],teeth,60-teeth)
	axle(b.spine[2*(id/5)] if id%5==0 else b.shops[id-1].b,b.ghosts[0])
	b.finish_request()
	b.compare(s,0.)
	b.finish_request()
	assert(b.quotes.size()==5)
	for j in 5:
		var trial = s.simulation_copy()
		var q = b.quotes[j]
		if not E.fit(trial,j):
			assert(q==null)
			continue
		if not E.active(s):
			assert(q.drive.is_equal_approx(trial.Honey.forecast(trial,trial.Honey.gear(trial))))
		if not is_finite(q.seconds):
			trial.advance_offline(600.)
			assert(E.active(trial))
			continue
		trial.advance_offline(q.seconds-.05)
		assert(E.active(trial) and E.count(trial)==id)
		trial.advance(.10)
		assert(E.count(trial)==id+1 and not E.active(trial))
		predictions += 1
	if id in [0,6,23]:
		t.move_to(b.target(g,id))
		await t.capture("test-fit%d"%id)
	t.move_to(Vector2(75,190))
	t.click(Vector2(75,190),false,false)
	assert(b.pair<0 and not b.ghosts[0].visible and not b.ghosts[1].visible)
	assert(cash==s.brass and f==s.fleet.ember)

func play(t):
	var start: float = t.elapsed
	var g = t.game
	var s = g.state
	var b = t.map.foundry
	var fast: bool = t.decision==1.
	if fast and "--ember" not in OS.get_cmdline_user_args(): t.key(KEY_E)
	else:
		t.key(KEY_N)
		t.settle()
		t.visit(b.LINK.get_center())
	t.settle()
	assert(b.inside)
	await t.capture("ember")
	var poor = s.simulation_copy()
	poor.brass = 0.
	assert(not E.fit(poor,0))
	var f: Dictionary = s.fleet.ember
	var plan := []
	var quenches := 0
	var valve := "--valve" in OS.get_cmdline_user_args()
	var automatic := {}
	if valve:
		assert(not E.toggle(s))
		t.key(KEY_F1)
		await t.capture("ember-help")
		t.key(KEY_ESCAPE)
	var preheats := 0
	var boosts := 0
	var direct := 0
	var stored := 0
	var steam: bool = t.hands_on or "--steam" in OS.get_cmdline_user_args()
	var auto_steam := "--auto-steam" in OS.get_cmdline_user_args()
	var recovered := 0
	var routed := {}
	var pinned := false
	var immediate := "--direct" in OS.get_cmdline_user_args()
	var refunded := false
	var film_path := OS.get_environment("EMBER_FILM")
	for tick in 12000:
		if f.done==60: break
		if valve and quenches==5 and not E.automatic(s):
			assert(E.trained(s)==5)
			await t.capture("valve-earned")
			var button: Vector2 = b.VALVE.get_center()
			t.pull(button,b.card(1).get_center())
			assert(not E.automatic(s))
			t.pull(button,button)
			assert(E.automatic(s))
		if auto_steam and not E.routing(s) and E.lessons(s)==5:
			var button: Vector2 = b.ROUTE.get_center()
			t.pull(button,b.card(1).get_center())
			assert(not E.routing(s))
			t.pull(button,button)
			assert(E.routing(s))
		if auto_steam and E.routing(s) and f.done>=10:
			if f.has("vented"): routed[f.done] = true
			if E.aiming(s) and not pinned and f.parts.size()>f.done+1:
				var best := E.destination(s)
				var other: int = f.done if best!=f.done else f.done+1
				var src: Vector2 = b.hearth(g,f.done)
				var phase: float = s.Honey.travel(s)
				t.pull(src,b.target(g,other))
				assert(E.destination(s)==other and not f.has("vented"))
				await t.capture("steam-order")
				check_save(s)
				t.pull(src,b.target(g,f.parts.size()-1))
				var copy = s.simulation_copy()
				assert(E.refund(copy) and E.destination(copy) in range(f.done,f.parts.size()-1) and not copy.fleet.ember.has("pin"))
				t.pull(src,b.target(g,best))
				assert(E.destination(s)==best and s.Honey.travel(s)==phase)
				pinned = true
			if f.done==13 and E.aiming(s) and not f.has("pin"):
				await t.capture("steam-auto")
				t.pull(b.hearth(g,f.done),b.target(g,E.destination(s)))
		if valve and f.done>=5 and E.active(s) and E.progress(s)>=.3:
			assert(f.cold)
			automatic[f.done] = true
		if fast and E.ready(s):
			var before := E.load_at(s)
			if f.done==8: await t.capture("quench")
			t.pull(b.target(g,f.done),b.hearth(g,f.done))
			assert(is_equal_approx(E.load_at(s),before*.62))
			quenches += 1
		if steam and E.pressure(s):
			var best := -1
			var saving := -INF
			for id in range(f.done,f.parts.size()):
				if not E.accepts(s,id): continue
				var delta := E.estimate(s,id,false)-E.estimate(s,id,true)
				if immediate and id!=f.done: continue
				if delta>saving:
					saving = delta
					best = id
			if best>=0:
				var n: int = f.done
				var source: Vector2 = b.hearth(g,n)
				var dest: Vector2 = b.target(g,best)
				var boost := E.top_up(s,best)
				var prior := E.load_at(s)
				var phase: float = s.Honey.travel(s)
				if not direct and not stored:
					assert(not E.divert(s,n-1,best) and not E.divert(s,n,f.parts.size()))
					t.pull(source,source)
					assert(E.accepts(s,best))
				t.click(source,true,false)
				assert(b.held==200+n)
				t.move_to(dest)
				if not stored and best!=n: await t.capture("steam-preview")
				if not direct and best==n: await t.capture("steam-direct")
				if boost and not preheats and n%5==4: await t.capture("feed-next")
				t.click(dest,false,false)
				assert(f.steam.has(best) and not E.divert(s,n,best))
				if boost:
					boosts += 1
					if n%5==4 and n<E.TOTAL-1:
						preheats += 1
						assert(E.preheated(s,n+1) and E.preheated(s,n+2) and not E.preheated(s,n+3))
					assert(is_equal_approx(E.load_at(s),prior*E.DIRECT/E.STORED))
				else: assert(is_equal_approx(E.load_at(s),prior*(E.DIRECT if best==n else 1.)))
				assert(s.Honey.travel(s)==phase)
				if best>n and not stored:
					var copy = s.simulation_copy()
					var k: int = f.parts[best]
					assert(best==f.parts.size()-1 and E.refund(copy))
					assert(not copy.fleet.ember.get("steam",{}).has(best))
					assert(E.fit(copy,k) and not E.divert(copy,n,best))
					check_save(s)
					var driven = s.simulation_copy()
					driven.advance_offline(E.estimate(s,n,false)+1.)
					assert(E.count(driven)==best and not E.divert(driven,n,best))
					var ratio := E.relative(f.parts,best)*E.gain(k)
					assert(is_equal_approx(E.load_at(driven),E.demand(driven,best,ratio)*E.STORED))
				if best==n and not direct: check_save(s)
				if best==n: direct += 1
				else: stored += 1
				if stored==1 and best!=n: await t.capture("steam-reserved")
		var waiting: bool = auto_steam and f.done>=11 and f.parts.size()>f.done+1
		if E.fits(s) and not waiting and (fast or not E.active(s)):
			motion(t,t.decision)
			var id: int = f.parts.size()
			if id%5==0: plan = choose(s,id/5,fast)
			var k: int = plan[id%5]
			var cash: float = s.brass
			var p: Vector2 = b.target(g,id)
			# Keep the 104px nameplates and the 100px drop targets
			# separated on all twelve staggered streets.
			assert(p.x>52 and p.x<791-52 and p.y+87<696)
			assert(b.hearth(g,id).y>88+30)
			if id%5: assert(p.x-b.target(g,id-1).x>104)
			if id==0:
				t.pull(b.card(4).get_center(),p)
				assert(f.parts.is_empty() and s.brass==cash)
			if valve:
				if id==10:
					assert(E.preheated(s,id) and b.heat[0].visible and b.heat[1].visible)
					assert(is_equal_approx(E.work(s,id),E.turns(id)*.82))
					b.finish_request()
					b.compare(s,0.)
					b.finish_request()
					await t.capture("warm-street")
				await preview(t,b,id,k)
			var hot := E.catch_heat(s)
			if hot and not recovered and auto_steam:
				check_cam(s,id,k)
				await t.capture("catch-heat")
			t.pull(b.card(k).get_center(),p)
			if hot:
				assert(E.jacket(s,id) and is_equal_approx(E.work(s,id),E.turns(id)*.82))
				if not recovered:
					var copy = s.simulation_copy()
					assert(E.refund(copy) and not E.jacket(copy,id))
					check_save(s)
					b.finish_request()
					b.compare(s,0.)
					b.finish_request()
					assert(b.heat[id%5].visible)
					await t.capture("hot-mould")
				recovered += 1
			assert(f.parts.size()==id+1,str([id,k,b.notice,s.brass]))
			assert(absf(s.brass+E.COST-cash)<.01)
			if not refunded and f.parts.size()==f.done+2:
				t.pull(b.UNDO.get_center(),b.UNDO.get_center())
				assert(absf(s.brass-cash)<.01 and f.parts.size()==id)
				refunded = true
				continue
			motion(t,.5)
			assert(b.shops.size()==f.parts.size())
			for j in range(f.done+1,b.shops.size()): assert(not b.shops[j].tower.visible)
			check(t)
			if id==12: check_save(s)
			if id==34 and film_path: await film(t,film_path)
			if id==34: await t.capture("smelt")
		else:
			motion(t,1.)
	assert(not f.has("steam") and not f.has("vented"))
	if valve:
		print("Valve | preheat ",preheats," | top ups ",boosts," | auto ",automatic.size()," | manual ",quenches," | forecasts ",predictions)
		assert(automatic.size()==55 and quenches==5 and predictions>=85 and not E.toggle(s))
	if steam:
		assert(direct>0 and (immediate or stored>0))
		if auto_steam:
			print("Heat recovered ",recovered)
			assert(not f.has("jackets") and recovered==29)
			assert(absf(t.elapsed-start-1173.)<5. and predictions>=100)
			assert(t.gaps.all(func(gap): return gap[0]<46.) and t.elapsed-t.released<46.)
			assert(pinned and routed.size()==50 and direct+stored==5)
			print("PASS: Steam crew ",routed.size()," pulses, ",direct+stored," manual, ",t.elapsed-start," seconds")
		elif valve:
			assert(boosts>0 and preheats==10 and predictions>=100)
			assert(absf(t.elapsed-start-1314.)<6.)
			print("PASS: Recovered steam ",preheats)
		if not auto_steam: assert(t.gaps.all(func(gap): return gap[0]<29.) and t.elapsed-t.released<29.)
	print("Steam direct ",direct," stored ",stored)
	assert(f.done==60 and not E.fit(s,1))
	assert(not fast or (refunded and quenches+automatic.size()==60))
	check(t)
	await t.capture("forges")
	t.key(KEY_V)
	t.settle()
	await t.capture("district")
	t.key(KEY_ESCAPE)
	t.settle()
	print("PASS: Emberfall | %.2f seconds | %.2f cumulative | %d quenches"%[t.elapsed-start,t.crown+t.elapsed,quenches])

func film(t,folder: String):
	var g = t.game
	var b = t.map.foundry
	var original = g.state
	var elapsed: float = t.elapsed
	var focus: Vector3 = g.focus
	var pose := Vector3(g.yaw,g.pitch,g.zoom)
	DirAccess.make_dir_recursive_absolute(folder)
	g.state = original.simulation_copy()
	g.hud.hide()
	var costs := []
	for i in 240:
		motion(t,1./30.)
		var u := smoothstep(0.,239.,i)
		g.yaw = lerpf(-.35,.06,u)
		g.pitch = lerpf(.69,1.1,u)
		g.zoom = lerpf(13.,19.,u)
		g.focus = b.root.global_position+Vector3(8.,2.,-40.1)
		g.update_camera()
		await RenderingServer.frame_post_draw
		var image: Image = t.root.get_texture().get_image()
		assert(image.save_jpg(folder.path_join("%03d.jpg"%i),.96)==OK)
		costs.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	costs.sort()
	print("Emberfall draws | median ",costs[120]," | p95 ",costs[228])
	g.state = original
	g.focus = focus
	g.yaw = pose.x
	g.pitch = pose.y
	g.zoom = pose.z
	t.elapsed = elapsed
	g.hud.show()
	g.update_camera()
	t.wait_for_drive(0.)
