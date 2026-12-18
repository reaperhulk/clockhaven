extends SceneTree
const P = preload("res://post.gd")
const W = preload("res://skywire.gd")

static func prepare(s,alternate := false):
	for i in range(1,14):
		var a := i-1 if i%7 else 0
		if alternate and i>7: a = i-7
		assert(W.send(s,a,i) and W.send(s,27-a,27-i))
		s.advance_offline(240.)
	assert(P.open(s) and not W.active(s))

func _initialize():
	var s = preload("res://chapters.gd").new().load_start(preload("res://survey.gd").new(),14)
	assert(not P.send(s,[1],false))
	prepare(s)
	var cam := P.cams([0,1,2,1,0,7,0],[2,1,7])
	assert(cam==[true,false,true,true,true,true,true])
	for i in cam.size()-1:
		assert(is_zero_approx(P.distance_at(cam,i,0.)))
		assert(is_equal_approx(P.distance_at(cam,i,1.),1.))
		var dt := .001/P.duration(cam,i)
		var v0 := P.distance_at(cam,i,dt)/.001
		var v1 := (1.-P.distance_at(cam,i,1.-dt))/.001
		assert(absf(v0-float(not cam[i]))<.001)
		assert(absf(v1-float(not cam[i+1]))<.001)
	var legacy = s.simulation_copy()
	assert(P.send(legacy,[2],false))
	legacy.fleet.post.erase("cams")
	legacy.Honey.tune(legacy)
	legacy.advance(1.)
	assert(is_equal_approx(P.turns(legacy)*s.Canopy.flow(s,0),3.4))
	assert(P.distance_fraction(legacy)==smoothstep(0.,.8,P.phase(legacy)))
	legacy.advance_offline(240.)
	assert(P.count(legacy)==1)
	var single := compare(s,false)
	var packed := compare(s,true)
	for field in 3: assert(packed[field]<single[field])
	print("Night Post | [trips, spans, seconds] | single ",single," | grouped ",packed)
	var folder := OS.get_environment("CLOCKHAVEN_CHAPTERS")
	if folder:
		var cfg := ConfigFile.new()
		for field in s.SAVE_KEYS:
			if field!="muted": cfg.set_value("town",field,s.get(field))
		cfg.set_value("town","time",0)
		assert(cfg.save(folder.path_join("post.cfg"))==OK)
	assert(P.route(W.tree(s),[2,1,7])==[0,1,2,1,0,7,0])
	assert(P.route(W.tree(s),[7,8,10])==[0,7,8,9,10,9,8,7,0])
	assert(P.route(W.tree(s),[6,26])==[])
	assert(not P.send(s,[0],false) and not P.send(s,[1,1],false) and not P.send(s,[1],true))
	assert(not P.send(s,[2,3],false) and not P.send(s,[1,14],false))
	assert(P.send(s,[1,2],false))
	assert(not W.send(s,14,7) and not P.send(s,[3],false))
	var demand := P.load_at(s)
	assert(P.stamp(s,1) and not P.stamp(s,1) and not P.stamp(s,2))
	s.advance(.3)
	assert(P.reward(s)==0 and P.phase(s)>0.)
	var idle = s.simulation_copy()
	idle.couplings[4] = 0
	idle.advance_offline(300.)
	assert(P.phase(idle)==P.phase(s))
	for i in 100:
		s.advance(.25)
		if P.count(s): break
	assert(P.load_at(s)<demand and P.reward(s)==16 and not P.stamp(s,1))
	assert(not P.reserve(s,[2]) and not P.reserve(s,[1]))
	var before := P.load_at(s)
	assert(P.reserve(s,[26]) and P.load_at(s)==before)
	assert(not P.reserve(s,[25]) and P.cancel(s) and P.reserve(s,[26]))
	assert(not FileAccess.file_exists(s.SAVE) and s.save_game()==OK)
	var saved = preload("res://kingdom.gd").new()
	saved.restore(0.)
	saved.advance_offline(240.)
	for i in 960: s.advance(.25)
	assert(saved.fleet.post==s.fleet.post and is_equal_approx(saved.brass,s.brass))
	assert(not P.active(s) and P.reward(s)==40 and not P.send(s,[2],false))
	for n in range(3,26):
		assert(P.send(s,[n],false))
		s.advance_offline(240.)
	assert(P.tier(s)==1 and P.capacity(s)==6)
	assert(P.send(s,[6],false))
	s.advance(.5)
	var old := P.phase(s)
	var slow := P.load_at(s)
	assert(P.shift(s) and is_equal_approx(P.phase(s),old) and P.load_at(s)>slow)
	assert(P.shift(s) and is_equal_approx(P.phase(s),old))
	s.advance_offline(240.)
	assert(P.count(s)==27)
	assert(W.send(s,14,7))
	s.advance_offline(240.)
	assert(not P.send(s,[1,7],false))
	assert(P.send(s,[7],false) and s.fleet.post.path[0]==27)
	print("PASS: postal routing, pump continuity and load")
	quit()

# Hold layout, speed selection and cargo constant. Compare only the
# packing choices. No pointer or thinking time is charged here.
func compare(origin,grouped: bool) -> Array:
	var s = origin.simulation_copy()
	var elapsed := 0.
	for j in 78:
		if P.count(s)==P.SIZE: break
		var stops := preload("res://tests/post.gd").pack(s,false)
		if not grouped: stops.resize(1)
		var net := W.tree(s)
		var sorted := P.compact(net,stops)
		var path := P.route(net,stops)
		assert(not P.problem(s,sorted) and sorted.size()==stops.size())
		assert(P.route(net,sorted).size()<=path.size())
		var eta := P.estimate(s,path,stops,P.tier(s)>0)
		var start := elapsed
		assert(P.send(s,stops,P.tier(s)>0))
		for step in 300:
			if not P.active(s): break
			s.advance(1.)
			elapsed += 1.
		assert(not P.active(s))
		assert(absf(elapsed-start-eta)<maxf(3.,eta*.25),str([stops,elapsed-start,eta]))
	assert(P.reward(s)==936)
	return [s.fleet.post.runs,s.fleet.post.distance,elapsed]
