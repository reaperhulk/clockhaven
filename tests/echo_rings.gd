extends RefCounted
const D = preload("res://dawn_carillon.gd")
const E = D.Echo

func play(t):
	var g = t.game
	var s = g.state
	var w = t.map.sunline.line.parade.watch
	var v = w.chimes
	var start: float = t.elapsed
	var b: Dictionary = s.fleet.beacons
	assert(D.count(s)==33 and E.count(s)==0 and not E.prepare(s,1))
	t.visit(v.ENTRY.get_center())
	t.settle()
	t.visit(v.MODE.get_center())
	t.settle()
	for i in D.SIZE:
		if i:
			t.visit(v.NEXT.get_center())
			t.settle()
		assert(E.enabled(s) and b.dial==i and not D.play(s,i))
		var row: Array = b.pairs[i]
		var outer: Array = b.sheets[i]
		if i in [0,5,14]: await t.capture("echo-start%d"%i)
		for k in row.size():
			var pair := [outer[E.source(i,k*2,outer.size())],outer[E.source(i,k*2+1,outer.size())]]
			var id := -1
			var flip := false
			for j in row.size():
				if row.has(2*j) or row.has(2*j+1): continue
				if pair==E.pair(i,outer,2*j) or pair==E.pair(i,outer,2*j+1):
					id = j
					flip = pair!=E.pair(i,outer,2*j)
					break
			assert(id>=0)
			var p: Vector2 = v.socket(w,g,k*2+k%2,v.INNER)
			t.wait_for_drive(t.decision)
			t.pull(v.tray(id).get_center(),p)
			assert(row[k]==2*id,str([i,k,p,row]))
			if flip:
				t.wait_for_drive(t.decision)
				t.pull(p,p)
				assert(row[k]==2*id+1)
		var notes := E.notes(i,outer,row)
		assert(E.matched(i,outer,notes)==outer.size())
		if i==0:
			var prior := row.duplicate()
			for j in 2:
				t.wait_for_drive(t.decision)
				t.pull(v.tray(prior[0]/2).get_center(),v.socket(w,g,2,v.INNER) if j==0 else v.socket(w,g,0,v.INNER))
				assert(row[0]==prior[1-j])
			assert(row==prior)
			var poor = s.simulation_copy()
			poor.brass = E.COST-1
			assert(not D.play(poor,i))
		t.wait_for_drive(.1)
		if i in [0,5,14]: await t.capture("echo-fit%d"%i)
		var funds: float = s.brass
		var reward: int = b.trade
		var centre: Vector2 = v.hub(w,g) if i%2 else v.PLAY.get_center()
		t.pull(centre,centre)
		assert(D.active(s) and is_equal_approx(s.brass,funds-E.COST))
		assert(b.concert.load>D.load_for(s,i,outer) and not E.fit(s,i,0,-1))
		assert(not D.edit(s,i) and not E.prepare(s,i))
		var voice: int = v.voice
		var bass: int = v.bass_voice
		if i==15 and OS.get_environment("ECHO_WAV"):
			await preload("res://tests/dawn_carillon.gd").new().record(t,OS.get_environment("ECHO_WAV"))
		for j in 300:
			if not D.active(s): break
			t.wait_for_drive(.2)
			if not D.active(s): break
			assert(v.moving.size()==outer.size()*2+2)
			assert(v.voice==(voice+v.heard)%6 and v.bass_voice==(bass+v.heard)%6)
			if DisplayServer.get_name()!="headless":
				var a: Transform3D = v.batches[1].get_instance_transform(v.hammer)
				var z: Transform3D = v.batches[1].get_instance_transform(v.bass_foot)
				assert(is_equal_approx(a.origin.y,z.origin.y))
				assert(absf(z.origin.z-a.origin.z-(v.R-v.INNER))<.0001)
			if i==14 and j==3:
				await t.capture("echo-playing")
				var cfg := ConfigFile.new()
				for key in s.SAVE_KEYS: cfg.set_value("town",key,s.get(key))
				var fresh := ConfigFile.new()
				assert(fresh.parse(cfg.encode_to_text())==OK)
				var copy = s.simulation_copy()
				copy.restore_config(fresh,0.)
				assert(E.enabled(copy) and is_equal_approx(D.angle(copy),D.angle(s)))
				var idle = copy.simulation_copy()
				idle.couplings[4] = 0
				idle.advance_offline(90.)
				assert(is_equal_approx(D.angle(idle),D.angle(s)))
				copy.advance_offline(90.)
				assert(E.count(copy)==i+1)
				var trade: int = copy.fleet.beacons.trade
				assert(E.fit(copy,i,0,-1) and D.play(copy,i))
				copy.advance_offline(90.)
				assert(copy.fleet.beacons.trade==trade)
				copy.rewind()
				assert(E.count(copy)==0 and not E.enabled(copy))
		assert(E.count(s)==i+1 and b.trade==reward+E.value(i,outer,notes))
	assert(v.batches.size()<=13 and v.batches[1].visible_instance_count==66)
	await t.capture("echo-complete")
	t.visit(v.MODE.get_center())
	t.settle()
	assert(not E.enabled(s) and D.count(s)==33)
	t.visit(v.BACK.get_center())
	t.settle()
	assert(not v.inside)
	print("PASS: Echo Rings | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.elapsed+t.crown])
