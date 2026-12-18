extends "res://tests/bridge_input.gd"
const P = preload("res://procession.gd")
func run():
	var g = load("res://main.tscn").instantiate()
	var s = g.chapters.load_start(g.survey,23,true)
	set_meta("chapter",[23,s])
	set_meta("playtest",true)
	root.add_child(g)
	g.set_process(false)
	var v = g.north.sunline
	var line = v.line
	var f = line.parade
	frame(g)
	press(g,line.bridge.freight.banner.song.REGISTER.get_center())
	frame(g)
	frame(g)
	press(g,f.ENTRY.get_center())
	frame(g)
	assert(f.inside)
	await shot("procession-start")
	for r in P.ROWS:
		for side in 2:
			var at: Vector2 = f.source(line,v,g,r,bool(side))
			assert(f.hit(line,v,g,at)==2*r+side,str([r,side,at]))
	var shown := false
	var trims := 0
	var sampled := false
	var steps := 0
	var error := 0.
	while P.count(s)<33 and steps<1500:
		for r in P.ROWS:
			if not P.ready(s,r): continue
			var back := bool(r%2)
			var t := P.track(s,r)
			var reserve := t.has("live")
			var a: Vector2 = f.source(line,v,g,r,back)
			var i := P.street(r,P.next(s,r),back)
			var b: Vector2 = f.pin(line,v,g,i,not back)
			assert(f.hit(line,v,g,a)==2*r+int(back),str([r,i,a]))
			gesture(g,a,b)
			assert(P.track(s,r).has("queue" if reserve else "live"),str([i,f.message]))
			if r==0 and reserve and i==1:
				var money: float = s.brass
				press(g,a)
				assert(not P.track(s,r).has("queue") and s.brass==money+P.COST)
				press(g,a)
				assert(P.track(s,r).has("queue"))
		if steps==3:
			var key := InputEventKey.new()
			key.pressed = true
			key.keycode = KEY_2
			g._input(key)
			for k in 10: g._process(.5)
			assert(s.couplings[4]==2 and s.Honey.rpm(s)==0.)
			g.hud.queue_redraw()
			await shot("procession-stall")
			key.keycode = KEY_1
			g._input(key)
			assert(s.couplings[4]==1)
			var job: Dictionary = P.track(s,1).live
			var held := P.distance(s,job)
			var load_before := P.load_at(s)
			press(g,f.clutch_box(1).get_center())
			assert(job.has("park") and P.load_at(s)<load_before)
			var first := P.distance(s,P.track(s,0).live)
			g._process(1.)
			assert(P.distance(s,job)==held and P.distance(s,P.track(s,0).live)>first)
			g.hud.queue_redraw()
			await shot("procession-park")
			press(g,f.clutch_box(1).get_center())
			assert(not job.has("park") and absf(P.distance(s,job)-held)<1e-7 and P.track(s,1).has("queue"))
		g._process(.5)
		steps += 1
		var j := 0
		for r in P.ROWS:
			var t := P.track(s,r)
			if not t.has("live"): continue
			if P.can_trim(s,t.live):
				if not sampled:
					g.hud.queue_redraw()
					await shot("procession-trim")
					sampled = true
				var prior := P.load_at(s)
				press(g,f.midpoint(line,v,g,t.live.id))
				assert(t.live.trim and P.load_at(s)<prior and not P.trim(s,r))
				trims += 1
			var b: Dictionary = line.bridge.links[t.live.id]
			var reader = line.bridge.reader.runners[j]
			var p: Vector3 = reader.root.position-b.node.position
			var travel := P.distance(s,t.live)
			var x: float = B.RADII[b.drums.x]*cos(b.angle)+(b.run-travel if t.back else travel)*sin(b.angle)
			error = maxf(error,absf(p.x-x))
			j += 1
		if steps==18 or (not shown and P.count(s)>=18):
			g.hud.queue_redraw()
			if steps!=18: shown = true
			await shot("procession-middle" if shown else "procession-live")
	assert(trims==33 and P.count(s)==33 and not P.active(s) and error<.00002,str([steps,error]))
	frame(g)
	await shot("procession-done")
	check_markers(g,v,line,f)
	press(g,f.PREV.get_center())
	assert(f.trio==10)
	press(g,f.PLAY.get_center())
	frame(g)
	assert(P.trial(s) and P.running(s)==3)
	press(g,f.PLAY.get_center())
	assert(not P.active(s))
	press(g,f.NEXT.get_center())
	assert(f.trio==0)
	await play_trio(g,v,line,f,"unison")
	var record: float = s.fleet.procession.records[0]
	press(g,f.MODE.get_center())
	assert(f.canon)
	frame(g)
	await shot("canon-start")
	await play_trio(g,v,line,f,"canon")
	assert(f.strikes==7 and P.medal(s.fleet.procession.canon_records[0])==3)
	assert(s.fleet.procession.records[0]==record)
	press(g,f.MODE.get_center())
	assert(not f.canon)
	press(g,f.ENTRY.get_center())
	frame(g)
	assert(not f.inside and line.scores)
	print("PASS: procession input | ",steps*.5+6.," s | slip ",error," | ",P.reward(s)," trade")
	g.free()
	await process_frame
	await create_timer(.4).timeout
	quit()

func play_trio(g,v,line,f,mode: String):
	var s = g.state
	press(g,f.PLAY.get_center())
	frame(g)
	assert(P.trial(s))
	var rows := []
	for r in P.ROWS:
		if P.track(s,r).has("live"): rows.append(r)
	rows.sort_custom(func(a,b): return P.phase_left(s,P.track(s,a).live)<P.phase_left(s,P.track(s,b).live))
	for r in [rows[0],rows[1]]:
		g._process(.45)
		var t := P.track(s,r)
		var at: Vector2 = f.badge(f.reader_point(line,v,g,t))
		gesture(g,at,at+Vector2(42,0))
		assert(not t.live.has("park"))
		press(g,at)
		assert(t.live.has("park"))
	var pending := {}
	for step in 1200:
		if not P.active(s): break
		var before: int = f.strikes
		g._process(.05)
		if f.canon and before!=f.strikes:
			assert(f.strikes in [1,3,7])
			for beat in 3:
				if f.strikes & (1<<beat):
					assert(g.sounds[9+beat].stream==f.NOTES[2*beat])
			if f.strikes==3:
				g.hud.queue_redraw()
				await shot("canon-arrival")
		for r in rows:
			var t := P.track(s,r)
			if not t.has("live") or not t.live.has("park"): continue
			if not pending.has(r) and f.release_cue(f.lead(s),P.phase_left(s,t.live),f.canon):
				pending[r] = step+6
				g.hud.queue_redraw()
				await shot(mode+"-cue-"+str(r))
			if pending.get(r,-1)==step:
				press(g,f.badge(f.reader_point(line,v,g,t)))
				assert(not t.live.has("park"))
		if step==7:
			g.hud.queue_redraw()
			await shot(mode+"-live")
	assert(pending.size()==2)
	assert(not P.active(s) and P.medal(s.fleet.procession.last.gap)==3)
	frame(g)
	await shot(mode+"-gold")
	print("PASS: "+mode.capitalize()+" input | ",s.fleet.procession.last.gap," turns")

# Sample both belt directions, including the travel behind each midpoint.
func check_markers(g,v,line,f):
	var min_gap := INF
	var max_step := 0.
	var edge := INF
	var toolbar := INF
	var markers := []
	for i in 33:
		var link: Dictionary = line.bridge.links[i]
		var mid: Vector2 = f.midpoint(line,v,g,i)
		var points := PackedVector2Array()
		for side in 2:
			var last := Vector2.INF
			for step in 41:
				var t := {"back":bool(side),"live":{"id":i,"park":link.run*step/40.}}
				var at: Vector2 = f.reader_point(line,v,g,t)
				var center: Vector2 = f.badge(at)
				edge = minf(edge,center.y-90.)
				for box in [Rect2(89,126,332,47),Rect2(1033,126,157,47),f.ENTRY,Rect2(89,249,151,138)]:
					toolbar = minf(toolbar,center.distance_to(center.clamp(box.position,box.end)))
				if step: max_step = maxf(max_step,center.distance_to(last))
				last = center
				min_gap = minf(min_gap,center.distance_to(mid))
				points.append(center)
		markers.append(points)
	var separation := INF
	for i in 22:
		for j in range(i+11,33,11):
			for a in markers[i]:
				for b in markers[j]:
					separation = minf(separation,a.distance_to(b))
	print("Marker clearance | mid ",min_gap," | max step ",max_step," | edge ",edge," | pair ",separation," | toolbar ",toolbar)
	assert(min_gap>44. and separation>40. and toolbar>20. and edge>20.)
	assert(max_step<5.)
