extends "res://tests/bridge_input.gd"
const S = preload("res://night_signals.gd")

func restored(s):
	var cfg := ConfigFile.new()
	for key in s.SAVE_KEYS: cfg.set_value("town",key,s.get(key))
	var fresh := ConfigFile.new()
	assert(fresh.parse(cfg.encode_to_text())==OK)
	var copy = s.simulation_copy()
	copy.restore_config(fresh,0.)
	return copy

func optimal(s,index: int,goal: int) -> Array:
	var i: int = s.fleet.beacons.rays[index][0]
	for side in 2:
		var d := S.message(s,s.Parade.row_of(i),i,side,index)
		for mask in 1<<(d.total-1):
			var choices := [side]
			var total := 0
			var amber := 0
			for k in range(1,d.total):
				var colour: int = 1+((mask>>(k-1))&1)
				choices.append(colour)
				total += S.points(s,d,k,colour)+S.EARLY
				if colour==2: amber += 1
			if amber==d.amber and total==goal: return choices
	return []

func run():
	var campaign := preload("res://kingdom.gd").new()
	if FileAccess.file_exists(campaign.SAVE):
		printerr("Use a fresh XDG_DATA_HOME")
		quit(1)
		return
	campaign.brass = 817
	assert(campaign.save_game()==OK)
	assert(change_scene_to_file("res://main.tscn")==OK)
	await scene_changed
	await tap("display")
	await tap("chapters")
	await tap("chapter_23")
	await shot("replays-menu")
	await tap("replays")
	var before := FileAccess.get_file_as_bytes(campaign.SAVE)
	await scene_changed
	var g = current_scene
	var s = g.state
	assert(g.playtest and g.chapters.preset=="replays" and S.count(s)==25)
	s.fleet.beacons.rays[1].resize(2)
	g.set_process(false)
	var w = g.north.sunline.line.parade.watch
	var v = w.signals
	frame(g)
	assert(w.inside and v.targets.size()==25)
	var data: Dictionary = s.fleet.beacons
	var reward: int = data.trade
	var original := S.best(data.rays[0])
	var perfect: int = v.perfect
	assert(original<v.targets[0] and data.rays[0][1]==2)
	assert(not S.replay(s,-1,1) and not S.replay(s,25,1))
	for j in S.SIZE:
		var p: Vector2 = v.midpoint(w,g,j)
		assert(v.marker(w,g,p)==j)
		press(g,p)
		assert(v.selected==j,str([j,p,v.selected]))
		press(g,p)
		assert(v.selected==-1)
	await shot("signals-records")
	for attempt in 3:
		press(g,v.midpoint(w,g,0))
		frame(g)
		if attempt==0: await shot("signals-replay")
		gesture(g,v.screen(w,g,1),v.screen(w,g,0))
		frame(g)
		assert(S.active(s) and not S.replay(s,1,0))
		var d: Dictionary = data.relay
		assert(d.total==4 and d.amber==1 and d.side==1)
		assert(visible(v)==24)
		var colours := [1,2,1] if attempt!=2 else [1,1,2]
		for k in range(1,d.total):
			var color: int = colours[k-1]
			gesture(g,v.tray(color).get_center(),v.screen(w,g,S.sender(d,k)))
			assert(d.queued==color)
			if k==1 and attempt==0:
				await shot("signals-new-score")
				var copy = restored(s)
				assert(copy.fleet.beacons.relay==d)
				copy.advance_offline(90.)
				assert(copy.fleet.beacons.relay.step==2 and copy.fleet.beacons.relay.color<0)
			for tick in 70:
				if d.step>=k: break
				s.advance(.5)
			frame(g)
			assert(d.step==k)
		s.advance(60.)
		frame(g)
		frame(g)
		assert(visible(v)==25 and S.count(s)==25 and not S.active(s))
		assert(data.rays[0][1]==1 and S.best(data.rays[0])==v.targets[0])
		assert(data.trade==reward+v.targets[0]-original and v.perfect==perfect+1)
		assert(v.result.contains("trade" if attempt==0 else "Best kept"))
		if attempt==0: await shot("signals-perfect")
	reward = data.trade
	for side in 2:
		assert(S.replay(s,1,side))
		var d: Dictionary = data.relay
		for k in range(1,d.total):
			s.advance(60.)
			assert(S.pick(s,k,2 if S.allowed(d,k,2) else 1))
		s.advance(60.)
		assert(S.archived(data.rays[1]) and data.trade==reward and S.best(data.rays[1])>0)
	# Send the best legal pattern on every remaining beam, in reverse order.
	for j in range(24,0,-1):
		var plan := optimal(s,j,v.targets[j])
		assert(plan)
		if not S.archived(data.rays[j]): reward += v.targets[j]-S.best(data.rays[j])
		var i: int = data.rays[j][0]
		press(g,v.midpoint(w,g,j))
		gesture(g,v.screen(w,g,i+plan[0]),v.screen(w,g,i+1-plan[0]))
		frame(g)
		assert(visible(v)==24)
		for k in range(1,plan.size()):
			assert(S.pick(s,k,plan[k]))
			for tick in 36:
				if data.relay.step==k: break
				s.advance(1.)
			assert(data.relay.step==k and data.relay.color==plan[k])
		s.advance(60.)
		frame(g)
		frame(g)
		assert(visible(v)==25 and S.best(data.rays[j])==v.targets[j] and data.trade==reward)
	assert(v.perfect==25)
	await shot("signals-all-perfect")
	var saved = restored(s)
	assert(saved.fleet.beacons.rays==data.rays and saved.fleet.beacons.trade==reward)
	var improved := S.best(data.rays[0])
	g.save()
	assert(FileAccess.get_file_as_bytes(campaign.SAVE)==before)
	g.set_process(true)
	await tap("display")
	await tap("playtest")
	await scene_changed
	assert(not current_scene.playtest and current_scene.state.brass==817)
	print("PASS: signal replay | 25 perfect | ",original," to ",improved," | legacy credit retained")
	quit()

func visible(v) -> int:
	return v.rays[0].multimesh.visible_instance_count+v.rays[1].multimesh.visible_instance_count
