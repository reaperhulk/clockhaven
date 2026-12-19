extends RefCounted
const D = preload("res://dawn_carillon.gd")

func continuity(s,i: int):
	var cfg := ConfigFile.new()
	for key in s.SAVE_KEYS: cfg.set_value("town",key,s.get(key))
	var fresh := ConfigFile.new()
	assert(fresh.parse(cfg.encode_to_text())==OK)
	var copy = s.simulation_copy()
	copy.restore_config(fresh,0.)
	assert(copy.fleet.beacons.sheets==s.fleet.beacons.sheets)
	assert(is_equal_approx(D.angle(copy),D.angle(s)))
	var idle = copy.simulation_copy()
	idle.couplings[4] = 0
	idle.advance_offline(90.)
	assert(is_equal_approx(D.angle(s),D.angle(idle)) and D.count(idle)==i)
	copy.advance_offline(90.)
	assert(D.count(copy)==i+1 and not D.active(copy))
	var b: Dictionary = copy.fleet.beacons
	var reward: int = b.trade
	var funds: float = copy.brass
	for k in D.slots(i): assert(D.put(copy,i,k,0))
	assert(D.play(copy,i) and funds==copy.brass)
	copy.advance_offline(90.)
	assert(D.count(copy)==i+1 and b.trade==reward)
	copy.rewind()
	assert(not D.open(copy) and not D.count(copy))

func record(t,path: String):
	var recorder := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0,recorder)
	recorder.set_recording_active(true)
	var s = t.game.state
	var muted: bool = s.muted
	s.muted = false
	var before := Time.get_ticks_usec()
	while D.active(s):
		await t.create_timer(.016).timeout
		var now := Time.get_ticks_usec()
		t.wait_for_drive((now-before)*.000001)
		before = now
	await t.create_timer(2.).timeout
	recorder.set_recording_active(false)
	assert(recorder.get_recording().save_to_wav(path)==OK)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	s.muted = muted

func play(t):
	var g = t.game
	var s = g.state
	var w = t.map.sunline.line.parade.watch
	var v = w.chimes
	var start: float = t.elapsed
	var b: Dictionary = s.fleet.beacons
	assert(w.inside and D.open(s) and D.count(s)==0)
	for k in s.Beacons.Signals.SIZE:
		assert(not v.ENTRY.has_point(w.signals.midpoint(w,g,k)))
	await t.capture("carillon-entry")
	t.visit(v.ENTRY.get_center())
	t.settle()
	assert(v.inside)
	for i in D.SIZE:
		if i:
			t.visit(v.NEXT.get_center())
			t.settle()
		assert(b.dial==i and not D.play(s,i))
		var pattern := D.score(i)
		for k in pattern.size():
			var contact := TAU*(k+.5)/pattern.size()
			assert(is_equal_approx(.43-v.stroke(contact,pattern.size()),.362))
			assert(v.stroke(TAU*k/pattern.size(),pattern.size())==0.)
		if i==0: await t.capture("carillon-start")
		for k in pattern.size():
			var transpose: int = D.request(i)-pattern[D.anchor(i)] if i>=4 else 2
			var note: int = pattern[k]+(transpose if t.decision==1. else 0)
			var p: Vector2 = v.socket(w,g,k)
			assert(Rect2(70,174,720,505).has_point(p),str([i,k,p]))
			t.wait_for_drive(t.decision)
			t.pull(v.keycap(note).get_center(),p)
			assert(b.sheets[i][k]==note,str([i,k,p,b.sheets[i]]))
		if i==0:
			var pos: Vector2 = v.socket(w,g,0)
			t.pull(pos,pos)
			assert(b.sheets[0][0]==-1 and not D.play(s,i))
			t.pull(v.keycap(2 if t.decision==1. else 0).get_center(),pos)
			var poor = s.simulation_copy()
			poor.brass = D.COST-1
			assert(not D.play(poor,0) and not D.edit(poor,1))
		if i>=4 and t.decision==1.: assert(D.in_key(i,b.sheets[i]))
		t.wait_for_drive(.1)
		if i in [0,7,20]: await t.capture("carillon%d"%i)
		var previous: int = b.trade
		var funds: float = s.brass
		var clutch: Vector2 = v.hub(w,g) if i%2==0 else v.PLAY.get_center()
		t.pull(clutch,clutch)
		assert(D.active(s) and is_equal_approx(funds-s.brass,D.COST))
		assert(not D.put(s,i,0,0) and not s.Beacons.Signals.replay(s,0,0))
		var voice: int = v.voice
		if i==20 and OS.get_environment("CARILLON_WAV"):
			await record(t,OS.get_environment("CARILLON_WAV"))
		for j in 300:
			if not D.active(s): break
			var phase: float = w.towers[i].head.rotation.y
			var angle := D.angle(s)
			t.wait_for_drive(.2)
			if D.active(s):
				var travel := D.angle(s)-angle
				var plate: Array = v.moving[0]
				assert(v.moving.size()==D.slots(i)+1)
				var transform: Transform3D = v.batches[plate[0]].get_instance_transform(plate[1])
				if DisplayServer.get_name()!="headless":
					assert(transform.basis.is_equal_approx(Basis(Vector3.UP,-D.angle(s))))
					var foot: Transform3D = v.batches[1].get_instance_transform(v.hammer)
					assert(foot.origin.distance_to(v.foot(v.centre(w,i),D.angle(s),D.slots(i)).origin)<.0001)
				assert(v.heard==floori(D.angle(s)*pattern.size()/TAU+.5))
				assert(absf(angle_difference(phase-travel,w.towers[i].head.rotation.y))<.0001,str([i,travel,phase,w.towers[i].head.rotation.y]))
				if j==1 and i in [0,15]: continuity(s,i)
				if i==0 and j==4: await t.capture("carillon-playing")
		assert(v.heard==-1 and v.voice==(voice+pattern.size())%6)
		assert(D.count(s)==i+1 and b.trade-previous==D.value(i,b.sheets[i]))
	assert(v.batches.size()<=11)
	var wheels := 0
	for size in [4,6,8]: wheels += v.batches[size].visible_instance_count
	assert(wheels==33)
	await t.capture("carillon-done")
	t.visit(v.BACK.get_center())
	t.settle()
	assert(not v.inside)
	await t.capture("carillon-skyline")
	print("PASS: Dawn Carillon | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.elapsed+t.crown])
