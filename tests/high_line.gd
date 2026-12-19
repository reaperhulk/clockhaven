extends RefCounted
const H = preload("res://high_line.gd")

func proof(s,i: int):
	var cfg := ConfigFile.new()
	for key in s.SAVE_KEYS: cfg.set_value("town",key,s.get(key))
	var saved := ConfigFile.new()
	assert(saved.parse(cfg.encode_to_text())==OK)
	var copy = s.simulation_copy()
	copy.restore_config(saved,0.)
	assert(H.inside(copy) and is_equal_approx(H.progress(copy),H.progress(s)))
	var saved_mount := H.offsets(copy.fleet.beacons.high,i)
	for j in 6:
		assert(absf(saved_mount[j]-H.offsets(s.fleet.beacons.high,i)[j])<.00001)
	var stalled = copy.simulation_copy()
	stalled.couplings[4] = 0
	stalled.advance_offline(60.)
	assert(is_equal_approx(H.progress(stalled),H.progress(s)))
	copy.advance_offline(90.)
	assert(not H.active(copy) and H.count(copy)==i+1)
	assert(copy.fleet.beacons.high.built[i].mount==saved_mount)
	var trade: int = copy.fleet.beacons.trade
	var balance: float = copy.brass
	assert(H.engage(copy,i) and copy.brass==balance)
	copy.advance_offline(90.)
	assert(copy.fleet.beacons.trade==trade)
	# A less efficient path still couples and cannot pay a second time.
	var first: int = H.level(copy,i)
	var alt := 2 if first<1 else 0
	assert(H.put(copy,i,0,alt) and H.put(copy,i,1,2-alt))
	assert(copy.fleet.beacons.high.built[i].mount==saved_mount)
	assert(H.engage(copy,i))
	copy.advance_offline(90.)
	assert(copy.fleet.beacons.trade==trade)
	copy.rewind()
	assert(not H.open(copy) and H.count(copy)==0)

func check_train(v,i: int):
	var chain: Array = v.moving[i][1]
	var last := 0.
	for j in chain.size():
		var pair: Array = chain[j]
		var k: int = pair[0]
		var a: Transform3D = v.groups[k].get_instance_transform(pair[1])
		var z: Transform3D = v.groups[5-k].get_instance_transform(pair[2])
		var t: int = H.TEETH[k]
		assert(absf(a.origin.distance_to(z.origin)-.05*68)<.0001)
		var phase := a.basis.z.signed_angle_to(Vector3.BACK,Vector3.DOWN)
		var other := z.basis.z.signed_angle_to(Vector3.BACK,Vector3.DOWN)
		if j: assert(absf(angle_difference(last+pair[4],phase))<.0001)
		var offset := (phase-PI/2)*t+(other-PI*1.5)*(68-t)
		assert(absf(angle_difference(offset,PI))<.001,str([i,j,phase,other,offset]))
		last = other

# Inspect the actual MultiMesh transforms. The cyan index on each wheel
# must stay fixed across an edit, then move at the new ratio on frame one.
func axes(v) -> Dictionary:
	var out := {}
	for j in 6:
		var pair: Array = v.moving[0][1][j]
		if pair.is_empty(): continue
		for side in 2:
			var batch: MultiMesh = v.groups[pair[0] if side==0 else 5-pair[0]]
			out[2*j+side] = batch.get_instance_transform(pair[1+side]).basis.z
	return out

func refit(t,g,v):
	if DisplayServer.get_name()=="headless": return
	var s = g.state
	var roll = g.race_sound
	var muted: bool = s.muted
	var sounded := 0
	var isolated := 0
	s.muted = false
	if not roll.player: roll.setup(g)
	var peak := 0.
	var error := 0.
	var samples := 0
	g._process(.05)
	for k in [5,4,3,2,1,0,3,1,2,0,1,0]:
		var before := axes(v)
		var slot: Vector2 = v.seat(g,k)
		var draft: Array = s.fleet.beacons.high.drafts[0]
		var prior: int = draft[k]
		t.gesture(g,slot,slot)
		g._process(0.)
		assert(draft[k]==(prior+1)%3)
		var seated := axes(v)
		for tooth in before:
			if tooth/2!=k:
				peak = maxf(peak,before[tooth].angle_to(seated[tooth]))
				samples += 1
		var travel: float = s.Honey.travel(s)
		g._process(1./30.)
		var step: float = (travel-s.Honey.travel(s))*s.Beacons.ratio(s,0)
		assert(absf(step)>.0001)
		var after := axes(v)
		for j in 6:
			if draft[j]<0:
				step = 0.
				continue
			for side in 2:
				var tooth := 2*j+side
				var turn: float = seated[tooth].signed_angle_to(after[tooth],Vector3.UP)
				error = maxf(error,absf(turn-step))
				if side==0: step *= -float(H.TEETH[draft[j]])/H.TEETH[2-draft[j]]
		if not draft.has(-1): check_train(v,0)
		g.north.pointer = slot
		g._process(1./30.)
		var pose := axes(v)
		g._process(1./30.)
		var current := axes(v)
		var rotation := absf(pose[2*k].signed_angle_to(current[2*k],Vector3.UP))
		if rotation<.000001:
			isolated += 1
			assert(not roll.player.playing)
		else:
			sounded += 1
			assert(roll.player.playing and roll.player.stream==roll.ARBOR)
			var hz: float = roll.player.pitch_scale*32./roll.ARBOR.get_length()
			assert(absf(hz-rotation*30*H.TEETH[draft[k]]/TAU)<.001)
	assert(sounded==8 and isolated==4)
	print("PASS: High Line sound | ",sounded," tooth rates | ",isolated," disconnected pairs")
	g.state.muted = true
	g._process(1./30.)
	assert(not roll.player.playing)
	g.state.muted = muted
	assert(samples>75 and peak<.00001 and error<.00001,str([samples,peak,error]))
	print("PASS: High Line refits | ",samples," unchanged wheels | peak jump ",rad_to_deg(peak)," degrees | first frame error ",rad_to_deg(error)," degrees")

func play(t):
	var g = t.game
	var s = g.state
	var w = t.map.sunline.line.parade.watch
	var c = w.chimes
	var v = c.high
	var start: float = t.elapsed
	assert(H.open(s) and H.count(s)==0 and not H.enter(s,1))
	if not H.inside(s):
		t.visit(c.ENTRY.get_center())
		t.settle()
		t.visit(v.ENTRY.get_center())
		t.settle()
	var h: Dictionary = s.fleet.beacons.high
	for i in H.SIZE:
		if i:
			t.visit(v.NEXT.get_center())
			t.settle()
		assert(h.at==i and not H.engage(s,i))
		var left: int = H.SPANS[i]
		var delta: Vector3 = w.towers[left+1].rod.position-w.towers[left].rod.position
		assert(delta.distance_to(Vector3.RIGHT*20.4)<.001)
		if i==0:
			await t.capture("high-start")
			var side: Vector2 = v.seat(g,1)
			t.pull(v.tray(1).get_center(),side)
			t.wait_for_drive(.1)
			var pair: Array = v.moving[0][1][1]
			assert(v.reading(s,i,1,h.drafts[i],H.levels(s,i,h.drafts[i]),false).ends_with("Fit pair 1 first"))
			var fixed: Transform3D = v.groups[1].get_instance_transform(pair[1])
			t.wait_for_drive(.2)
			if DisplayServer.get_name()!="headless":
				assert(fixed==v.groups[1].get_instance_transform(pair[1]))
		var level := H.level(s,i)
		for j in 6:
			var target := H.target(s,i,j|1)
			var k := 1+clampi(target-level,-1,1)
			var dest: Vector2 = v.seat(g,j)
			assert(Rect2(190,220,900,310).has_point(dest))
			t.wait_for_drive(t.decision)
			t.pull(v.tray(k).get_center(),dest)
			assert(h.drafts[i][j]==k,str([i,j,dest,h.drafts[i]]))
			level += k-1
		t.wait_for_drive(.1)
		var path := H.levels(s,i,h.drafts[i])
		assert(H.valid(s,i,path) and H.reward(s,i,path)==760)
		if i==0:
			var p: Vector2 = v.seat(g,5)
			var end: int = h.drafts[i][5]
			t.pull(p,p)
			assert(not H.engage(s,i))
			t.pull(v.tray(end).get_center(),p)
			assert(v.reading(s,i,5,h.drafts[i],path,false).ends_with("%.2f rpm"%(s.Honey.rpm(s)*s.Beacons.ratio(s,left+1))))
			g.north.pointer = v.seat(g,4)
			await t.capture("high-reading")
			var poor = s.simulation_copy()
			poor.brass = H.COST-1
			assert(not H.engage(poor,i))
		var trade: int = s.fleet.beacons.trade
		var funds: float = s.brass
		var clutch: Vector2 = v.CLUTCH.get_center()
		t.pull(clutch,clutch)
		assert(H.active(s) and is_equal_approx(funds-s.brass,H.COST))
		assert(not H.put(s,i,0,1) and not H.enter(s,i))
		for step in 300:
			if not H.active(s): break
			var before: float = s.Honey.travel(s)
			var angle: float = w.towers[left+1].head.rotation.y
			var pair: Array = v.moving[i][1][5]
			var driven: MultiMesh = v.groups[5-pair[0]]
			var last: Transform3D = driven.get_instance_transform(pair[2])
			t.wait_for_drive(.2)
			if not H.active(s): break
			var travel: float = (s.Honey.travel(s)-before)*s.Beacons.ratio(s,left+1)
			assert(absf(angle_difference(angle-travel,w.towers[left+1].head.rotation.y))<.0001)
			if DisplayServer.get_name()!="headless":
				check_train(v,i)
				var actual := last.basis.z.signed_angle_to(driven.get_instance_transform(pair[2]).basis.z,Vector3.UP)
				assert(absf(angle_difference(actual,-travel))<.0001)
			if i==0 and step==1: proof(s,i)
			if step==4 and i in [0,7,15,24]: await t.capture("high-run%d"%i)
		assert(H.count(s)==i+1 and s.fleet.beacons.trade==trade+760)
	assert(v.groups.size()<=9)
	await t.capture("high-done")
	enumerate_orders(s)
	if "--seals" in OS.get_cmdline_user_args(): await seals(t,v)
	if t.output:
		print("High Line completed draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," | batches ",v.groups.size())
	t.visit(v.BACK.get_center())
	t.settle()
	assert(not H.inside(s))
	t.visit(c.BACK.get_center())
	t.settle()
	assert(not c.inside)
	await t.capture("high-skyline")
	print("PASS: High Line | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.elapsed+t.crown])

# Compare the analytical solution against every six-pair layout.
func enumerate_orders(s):
	for i in H.SIZE:
		var low := INF
		var high := -INF
		for n in 729:
			var code := n
			var parts := []
			for j in 6:
				parts.append(code%3)
				code /= 3
			var path := H.levels(s,i,parts)
			if not H.valid(s,i,path) or path[H.station(i)]!=H.required(i): continue
			var effort := H.load_for(s,path)
			low = minf(low,effort)
			high = maxf(high,effort)
		assert(low<high)
		assert(is_equal_approx(low,H.load_for(s,H.optimum(s,i,1))))
		assert(is_equal_approx(high,H.load_for(s,H.optimum(s,i,2))))
	print("PASS: High Line seals | 18225 candidate layouts")

func seals(t,v):
	var s = t.game.state
	var h: Dictionary = s.fleet.beacons.high
	var start: float = t.elapsed
	for m in [1,2]:
		var tab: Vector2 = v.tab(m).get_center()
		t.pull(tab,tab)
		assert(h.mode==m)
		for n in H.SIZE:
			if n:
				t.visit((v.PREV if m==1 else v.MISSING).get_center())
				t.settle()
			var i: int = h.at
			assert(i==(24-n if m==1 else n))
			var path := H.optimum(s,i,m)
			if H.levels(s,i,h.drafts[i])!=path: assert(not H.engage(s,i))
			if n==0: await t.capture("order%d"%m)
			var prior := H.level(s,i)
			for j in 6:
				var gear: int = path[j]-prior+1
				if h.drafts[i][j]!=gear:
					t.wait_for_drive(t.decision)
					t.pull(v.tray(gear).get_center(),v.seat(t.game,j))
				prior = path[j]
			var trade: int = s.fleet.beacons.trade
			var p: Vector2 = v.CLUTCH.get_center()
			t.pull(p,p)
			assert(H.active(s) and not H.select(s,0))
			if not n:
				t.wait_for_drive(.4)
				await t.capture("order-drive%d"%m)
				var copy = s.simulation_copy()
				var cfg := ConfigFile.new()
				for key in s.SAVE_KEYS: cfg.set_value("town",key,s.get(key))
				var saved := ConfigFile.new()
				assert(saved.parse(cfg.encode_to_text())==OK)
				copy.restore_config(saved,0.)
				copy.advance_offline(90.)
				assert(copy.fleet.beacons.high.built[i].has(m))
				assert(H.engage(copy,i))
				copy.advance_offline(90.)
				assert(copy.fleet.beacons.trade==trade+H.CERTIFICATE)
			for step in 200:
				if not H.active(s): break
				t.wait_for_drive(.2)
			assert(not H.active(s) and h.built[i].has(m))
			assert(s.fleet.beacons.trade==trade+H.CERTIFICATE)
			if DisplayServer.get_name()!="headless": check_train(v,i)
	assert(H.certificates(h)==50 and H.next_missing(h)==-1)
	assert(v.groups[9].visible_instance_count==25 and v.groups[10].visible_instance_count==25)
	for m in [1,2]:
		t.pull(v.tab(m).get_center(),v.tab(m).get_center())
		assert(H.levels(s,24,h.drafts[24])==H.optimum(s,24,m))
	t.wait_for_drive(.1)
	await t.capture("order-both")
	print("PASS: High Line | 50 seals | %.2f seconds"%(t.elapsed-start))
