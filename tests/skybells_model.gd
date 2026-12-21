extends SceneTree
const P = preload("res://post.gd")
const M = P.Music
const Route = preload("res://tests/skybells.gd")

func _initialize():
	var s = preload("res://chapters.gd").new().load_start(preload("res://survey.gd").new(),16)
	assert(not M.send(s,[1],0,false))
	for i in 78:
		if P.count(s)==P.SIZE: break
		var order := preload("res://tests/post.gd").pack(s,false)
		assert(P.send(s,order,P.tier(s)>0))
		s.advance_offline(200.)
	assert(M.ready(s) and not P.active(s))
	var folder := OS.get_environment("CLOCKHAVEN_CHAPTERS")
	if folder:
		var cfg := ConfigFile.new()
		for field in s.SAVE_KEYS:
			if field!="muted": cfg.set_value("town",field,s.get(field))
		cfg.set_value("town","time",0)
		assert(cfg.save(folder.path_join("skybells.cfg"))==OK)
	assert(not M.send(s,[1,1],0,false) and not M.send(s,[1,26],0,false))
	assert(not M.send(s,[1],1,false) and not M.send(s,[1,2,3,4,5],0,false))
	var copy = s.simulation_copy()
	assert(M.send(copy,[1,2,3,4],0,false))
	assert(not P.stamp(copy,1) and not copy.Wire.send(copy,1,8))
	copy.advance(.25)
	var f := P.phase(copy)
	assert(f>0 and P.shift(copy) and is_equal_approx(P.phase(copy),f))
	assert(not M.reserve(copy,[1],0) and not M.reserve(copy,[5],1))
	assert(M.reserve(copy,[5,6],0) and not M.reserve(copy,[6],0))
	assert(P.phase(copy)==f and M.reward(copy)==0)
	assert(not FileAccess.file_exists(copy.SAVE) and copy.save_game()==OK)
	var restored = preload("res://kingdom.gd").new()
	restored.restore(0.)
	restored.advance_offline(250.)
	copy.couplings[4] = 0
	copy.advance_offline(200.)
	assert(P.phase(copy)==f and not M.count(copy))
	assert(M.queued(copy)==[[5,6],0])
	assert(not M.queued(restored) and M.Score.sheet(restored,0)==[[1,2,3,4],[5,6]])
	assert(M.count(restored)==6 and M.reward(restored)==140 and not M.send(restored,[1],0,false))
	for single in [false,true]:
		var trial = s.simulation_copy()
		var elapsed := 0.
		var worst := 0.
		for j in 78:
			if M.count(trial)==M.SIZE: break
			var order := Route.pack(trial,single)
			var beat := M.setting(trial,order)
			assert(M.send(trial,order,beat,not single))
			if M.count(trial)+order.size() in [26,52,78]:
				assert(not M.can_compose(trial) and not M.reserve(trial,[1],0))
			var start := elapsed
			for i in 300:
				if not P.active(trial): break
				trial.advance(.5)
				elapsed += .5
			assert(not P.active(trial))
			worst = maxf(worst,elapsed-start)
		assert(M.count(trial)==78 and trial.fleet.post.runs==s.fleet.post.runs)
		assert(M.reward(trial)==1404+8*(78-trial.fleet.post.phrases))
		print("Sky Bells | ",trial.fleet.post.phrases," phrases | ",elapsed," s | worst ",worst)
	print("PASS: skybells model")
	quit()
