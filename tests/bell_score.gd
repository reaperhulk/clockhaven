extends SceneTree
const P = preload("res://post.gd")
const M = P.Music
const Score = M.Score
const Planner = preload("res://bell_planner.gd")

func perform(s,line: Array):
	var beat := M.setting(s,line)
	assert(M.send(s,line,beat,true),str([line,beat,M.problem(s,line,beat)]))
	s.advance_offline(600.)
	assert(not P.active(s))

func _initialize():
	var s = preload("res://chapters.gd").new().load_start(preload("res://survey.gd").new(),17)
	assert(not Score.begin(s,0))
	var linked = s.simulation_copy()
	for i in 78:
		if M.count(linked)==78: break
		perform(linked,preload("res://tests/skybells.gd").pack(linked,false))
	assert(M.count(linked)==78 and M.reward(linked)>1404)
	print("Linked score | ",linked.fleet.post.records)
	check_repairs(linked)
	for i in 78: perform(s,[1+i%26])
	assert(M.count(s)==78 and M.reward(s)==1404)
	var folder := OS.get_environment("CLOCKHAVEN_CHAPTERS")
	if folder:
		var cfg := ConfigFile.new()
		for field in s.SAVE_KEYS:
			if field!="muted": cfg.set_value("town",field,s.get(field))
		cfg.set_value("town","time",0)
		assert(cfg.save(folder.path_join("encore.cfg"))==OK)
	var original = s.simulation_copy()
	check_repairs(original.simulation_copy())
	check_edits(original.simulation_copy())
	check_legacy(original.simulation_copy())
	check_wide_tree(original.simulation_copy())
	for alt in [false,true]:
		var trial = original.simulation_copy()
		if alt:
			for i in range(8,14):
				for n in [i,27-i]:
					trial.fleet.wire.tree[n] = n-7 if n==i else n+7
		for m in 3:
			assert(Score.begin(trial,m))
			var planner := Planner.new()
			var start := Time.get_ticks_usec()
			planner.build(trial)
			var plan := planner.plan([])
			print("Tree ",alt," movement ",m," | ",plan.size()," phrases | exact ",planner.exact," | ",Time.get_ticks_usec()-start," us")
			assert(planner.exact and plan.size()==(11 if alt and m==2 else 8))
			var lines := Score.sheet(trial,m)
			assert(lines.size()==26 and Score.best(trial,m)==26)
			for j in 26: assert(Score.lift(trial,0))
			var reward := M.reward(trial)
			for line in plan:
				assert(reward==M.reward(trial))
				perform(trial,line)
			assert(Score.best(trial,m)==plan.size())
			assert(M.reward(trial)==reward+8*(26-plan.size()))
			assert(Score.leave(trial))
		assert(trial.fleet.post.phrases==78 and M.count(trial)==78)
	print("PASS: Encore scores")
	quit()

func check_repairs(s):
	for m in 3:
		assert(Score.begin(s,m))
		var planner := Planner.new()
		planner.build(s)
		var solution := planner.plan([])
		var steps := 0
		while Score.best(s,m)>solution.size():
			var best := Score.best(s,m)
			var lines := Score.sheet(s,m)
			var selection := Planner.repair(lines,solution,best)
			assert(selection and selection.size()<=lines.size())
			var kept := lines.duplicate(true)
			selection.reverse()
			for index in selection:
				assert(Score.lift(s,index))
				kept.remove_at(index)
			var plan := planner.plan(kept)
			var target := kept.size()+plan.size()
			assert(target<best)
			var gain := Score.gain(s,m,target)
			assert(gain==8*(best-target))
			var reward := M.reward(s)
			for phrase in plan:
				assert(M.reward(s)==reward)
				perform(s,phrase)
			assert(Score.best(s,m)==target and M.reward(s)==reward+gain)
			assert(Score.sheet(s,m).slice(0,kept.size())==kept)
			steps += 1
		assert(Planner.repair(Score.sheet(s,m),solution,Score.best(s,m)).is_empty())
		assert(Score.leave(s))
		print("Encore repairs ",m," | ",steps," groups | ",Score.best(s,m)," trips")
	assert(M.count(s)==78 and M.reward(s)==1836)

func check_edits(s):
	assert(Score.begin(s,0))
	for i in 4: assert(Score.lift(s,0))
	assert(M.send(s,[1,2,3,4],0,true))
	for i in 60:
		s.advance(.25)
		if M.strikes(s)>78: break
	assert(M.strikes(s)==79 and Score.best(s,0)==26)
	assert(not Score.leave(s) and not Score.restore(s) and not Score.lift(s,0))
	assert(not Score.begin(s,1) and not s.Wire.send(s,7,1))
	assert(not FileAccess.file_exists(s.SAVE) and s.save_game()==OK)
	var loaded := preload("res://kingdom.gd").new()
	loaded.restore(0.)
	loaded.advance_offline(300.)
	for i in 1200: s.advance(.25)
	assert(s.fleet.post==loaded.fleet.post)
	assert(Score.best(s,0)==23 and M.reward(s)==1428 and Score.played(Score.sheet(s,0))==26)
	assert(Score.lift(s,22))
	for i in range(1,5): perform(s,[i])
	assert(Score.best(s,0)==23 and M.reward(s)==1428)
	assert(Score.restore(s) and Score.sheet(s,0)[22]==[1,2,3,4])
	assert(Score.lift(s,22))
	perform(s,[1,2,3,4])
	assert(M.reward(s)==1428 and Score.leave(s))
	# Move the tail of the line to the opposite winch. The four-stop
	# phrase can no longer run but the other 22 are unaffected.
	assert(s.Wire.send(s,17,10))
	s.advance_offline(300.)
	assert(s.Wire.send(s,10,3))
	s.advance_offline(300.)
	assert(Score.begin(s,0) and Score.sheet(s,0).size()==22)
	assert(M.reward(s)==1428 and Score.best(s,0)==23)
	assert(Score.restore(s) and Score.sheet(s,0).size()==22)
	assert(Score.leave(s))
	assert(s.Wire.send(s,2,3))
	s.advance_offline(300.)
	assert(Score.begin(s,0) and Score.restore(s) and Score.sheet(s,0).size()==23)

func check_legacy(s):
	var w: Dictionary = s.fleet.post
	for field in ["masters","sheets","records"]: w.erase(field)
	w.harmony = 9
	w.phrases = 69
	assert(Score.gain(s,0,26)==0 and Score.gain(s,0,17)==0 and Score.gain(s,0,16)==8)
	assert(Score.begin(s,0) and Score.sheet(s,0).is_empty())
	for n in range(1,27): perform(s,[n])
	assert(M.reward(s)==1476 and Score.best(s,0)==26)
	assert(M.count(s)==78 and w.phrases==69)

func check_wide_tree(s):
	var net := {}
	for i in range(1,27): net[i] = i-1 if i%7 else i-7
	s.fleet.wire.tree = net
	for m in 3:
		assert(Score.begin(s,m))
		for j in 26: assert(Score.lift(s,0))
		var planner := Planner.new()
		var start := Time.get_ticks_usec()
		planner.build(s)
		var plan := planner.plan([])
		print("Single winch ",m," | ",plan.size()," phrases | exact ",planner.exact," | ",Time.get_ticks_usec()-start," us")
		var seen := {}
		for line in plan:
			assert(not M.problem(s,line,M.setting(s,line)))
			for n in line:
				assert(not seen.has(n))
				seen[n] = true
		assert(seen.size()==26)
