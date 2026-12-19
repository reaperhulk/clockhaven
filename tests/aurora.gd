extends RefCounted
const A = preload("res://aurora.gd")
const H = preload("res://high_line.gd")

# Search the wire graph independently of input validation. Keep the
# shortest direct route and one that makes the bonus detour.
func search(i: int,path: Array,solutions: Array):
	var job: Array = A.JOBS[i]
	if path.back()==A.ORDER[i+1]:
		var marks := []
		for k in path:
			if job.find(k,3)>=3: marks.append(k)
		if marks!=job.slice(3): return
		var slot := int(job[2] in path)
		if not solutions[slot] or (path.size()>solutions[slot].size() if slot else path.size()<solutions[slot].size()):
			solutions[slot] = path
		return
	if path.size()>job[1]: return
	for edge in A.EDGES:
		if path.back() not in edge: continue
		var k: int = edge[0]+edge[1]-path.back()
		if A.ORDER.find(k)<=i+1 and k not in path: search(i,path+[k],solutions)

func resume(s):
	var cfg := ConfigFile.new()
	for key in s.SAVE_KEYS: cfg.set_value("town",key,s.get(key))
	var saved := ConfigFile.new()
	assert(saved.parse(cfg.encode_to_text())==OK)
	var copy = s.simulation_copy()
	copy.restore_config(saved,0.)
	assert(A.inside(copy) and is_equal_approx(A.position(s),A.position(copy)))
	var stalled = copy.simulation_copy()
	stalled.couplings[4] = 0
	stalled.advance_offline(90.)
	assert(is_equal_approx(A.position(stalled),A.position(copy)))
	copy.advance_offline(90.)
	assert(not H.active(copy) and A.count(copy)==A.count(s)+1)
	var trade: int = copy.fleet.beacons.trade
	A.finish(copy)
	assert(copy.fleet.beacons.trade==trade)

func play(t):
	var g = t.game
	var s = g.state
	var c = t.map.sunline.line.parade.watch.chimes
	var v = c.high
	var a = v.aurora
	var start: float = t.elapsed
	if not A.inside(s):
		t.visit(c.ENTRY.get_center())
		t.visit(v.ENTRY.get_center())
		t.visit(v.stars.ENTRY.get_center())
		t.visit(v.CLUTCH.get_center())
	assert(A.inside(s) and A.count(s)==0)
	var d: Dictionary = s.fleet.beacons.aurora
	var points := PackedVector2Array()
	for k in 25:
		var p: Vector2 = a.point(v,g,k)
		assert(Rect2(188,170,904,485).has_point(p),str([k,p]))
		for other in points: assert(p.distance_to(other)>52)
		points.append(p)
	var samples := 0
	for i in A.SIZE:
		var solutions := [[],[]]
		search(i,[A.JOBS[i][0]],solutions)
		assert(A.valid(i,solutions[0]),str([i,solutions]))
		var bonus: bool = A.JOBS[i][2]>=0
		if bonus:
			assert(A.valid(i,solutions[1]) and solutions[0].size()<solutions[1].size(),str([i,solutions]))
		var path: Array = solutions[int(bonus and not t.fieldwork)]
		assert(not A.start(s) and not A.extend(s,25))
		if i in [0,5,12,23]: await t.capture("aurora-start%d"%i)
		if i==2:
			t.pull(points[0],points[1])
			assert(d.path==[0,1])
			t.pull(points[1],points[0])
			assert(d.path==[0])
		for k in range(1,path.size()):
			t.wait_for_drive(t.decision)
			t.pull(points[path[k-1]],points[path[k]])
			assert(d.path==path.slice(0,k+1),str([i,k,d.path,path,points]))
		if i in [5,23]: await t.capture("aurora-route%d"%i)
		var trade: int = s.fleet.beacons.trade
		var clutch: Vector2 = a.SEND.get_center()
		t.pull(clutch,clutch)
		assert(H.active(s) and not A.leave(s) and not A.extend(s,path[0]))
		for j in 300:
			var prior := A.position(s)
			var travel: float = s.Honey.travel(s)
			t.wait_for_drive(.2)
			if not H.active(s): break
			if j==1 and i in [5,23]: resume(s)
			if j==9 and i in [5,12,23]: await t.capture("aurora-run%d"%i)
			var next := A.position(s)
			if floori(prior)!=floori(next): continue
			var k: int = path[floori(prior)]
			var ratio: float = s.Beacons.ratio(s,H.SPANS[k])
			for gear in s.fleet.beacons.high.built[k].parts.slice(0,3):
				ratio *= float(H.TEETH[gear])/H.TEETH[2-gear]
			assert(absf(next-prior-(s.Honey.travel(s)-travel)*ratio*4./TAU)<.00001)
			samples += 1
		assert(A.count(s)==i+1 and s.fleet.beacons.trade==trade+A.reward(i,path),str([i,s.speed,s.fleet.beacons.get("proof",{})]))
	assert(samples>100 and v.groups[15].visible_instance_count==25 and v.groups[16].visible_instance_count>=24)
	assert(not A.start(s))
	await t.capture("aurora-done")
	t.visit(a.BACK.get_center())
	t.visit(v.BACK.get_center())
	t.visit(v.BACK.get_center())
	t.visit(c.BACK.get_center())
	assert(not A.inside(s) and not H.inside(s) and not c.inside)
	await t.capture("aurora-skyline")
	print("PASS: Aurora | %.2f seconds | %.2f cumulative | %d shutter samples"%[t.elapsed-start,t.crown+t.elapsed,samples])
