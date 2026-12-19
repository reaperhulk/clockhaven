extends RefCounted
const A = preload("res://aurora.gd")
const D = A.Day
const H = preload("res://high_line.gd")

func travel(s,path: Array,i: int,from: int,to: int) -> float:
	var result := 0.
	for j in range(from,to,1 if from<to else -1):
		var k: int = path[j]
		var ratio: float = s.Beacons.ratio(s,H.SPANS[k])
		for gear in s.fleet.beacons.high.built[k].parts.slice(0,3):
			ratio *= float(H.TEETH[gear])/H.TEETH[2-gear]
		var half := (i>=6 and j==1+i%(path.size()-2)) or (i>=14 and j==0)
		result += TAU*(.5 if half else .25)/ratio
	return result

func resume(s):
	var cfg := ConfigFile.new()
	for key in s.SAVE_KEYS: cfg.set_value("town",key,s.get(key))
	var saved := ConfigFile.new()
	assert(saved.parse(cfg.encode_to_text())==OK)
	var copy = s.simulation_copy()
	copy.restore_config(saved,0.)
	assert(D.inside(copy))
	copy.couplings[4] = 0
	copy.advance_offline(90.)
	for side in [false,true]: assert(is_equal_approx(A.position(copy,side),A.position(s,side)))
	copy.governor = false
	copy.couplings[4] = 2
	copy.advance(.2)
	copy.couplings[4] = 1
	var plan := D.plan(copy)
	var seconds: float = A.forecast(copy,copy.fleet.beacons.aurora.path,plan.angle)[1].w
	assert(is_finite(seconds) and seconds>.01)
	copy.advance(seconds-.005)
	assert(H.active(copy))
	for side in [false,true]:
		var stops: Array = plan.right if side else plan.left
		var remaining := stops.size()-1-A.position(copy,side)
		assert(remaining>0. and remaining<.05,str([seconds,side,remaining]))
	copy.advance_offline(90.)
	assert(not H.active(copy) and D.count(copy)==D.count(s)+1)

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
	if not D.inside(s): t.pull(a.DAY.get_center(),a.DAY.get_center())
	assert(D.inside(s) and not A.leave(s))
	var d: Dictionary = s.fleet.beacons.aurora
	var original: Array = d.routes.duplicate(true)
	var missed := -1
	var samples := 0
	for turn in D.SIZE+1:
		if turn==D.SIZE:
			assert(missed>=0)
			var point: Vector2 = a.point(v,g,A.ORDER[missed+2])
			t.pull(point,point)
			assert(d.day.at==missed)
		var i: int = d.day.at
		var path: Array = d.path
		var best := INF
		var worst := 0.
		var m := -1
		var slow := -1
		var pairs: Array = D.plan(s).pairs
		assert(pairs.size()==path.size()-2)
		assert(a.day.row(pairs.size()).end.y<660.)
		for k in path: assert(a.point(v,g,k).x>232+28)
		for j in range(1,path.size()-1):
			var dist_a := travel(s,path,i,0,j)
			var dist_b := travel(s,path,i,path.size()-1,j)
			assert(pairs[j-1].is_equal_approx(Vector2(dist_a,dist_b)/TAU))
			if pairs.size()>1: assert(a.day.clock_at(a,v,g,a.day.row(j).get_center())==path[j])
			var angle := maxf(dist_a,dist_b)
			if angle<best:
				best = angle
				m = j
			if angle>worst:
				worst = angle
				slow = j
		var gold := true
		if missed<0 and i>=2 and worst>best+.01:
			missed = i
			m = slow
			gold = false
		assert(not D.start(s) and not D.choose(s,0))
		if i in [0,15]: await t.capture("daybreak-start%d"%i)
		var target: Vector2 = a.point(v,g,path[m])
		if pairs.size()==1: assert(d.day.meet==1)
		if pairs.size()>1 and i%2: target = a.day.row(m).get_center()
		if d.day.meet!=m:
			t.wait_for_drive(t.decision)
			t.pull(target,target)
		assert(d.day.meet==m)
		var left := travel(s,path,i,0,m)
		var right := travel(s,path,i,path.size()-1,m)
		var rail: Vector2 = a.day.RAIL.get_center()
		var delta: Vector2 = Vector2.RIGHT*a.day.WIDTH*(right-left)/maxf(left,right)
		t.wait_for_drive(t.decision)
		t.pull(rail,rail+delta)
		assert(d.day.aligned and is_equal_approx(d.day.delay,right-left),str([i,d.day,left,right]))
		if i==15:
			await t.capture("daybreak-aligned")
			t.key(KEY_F1)
			await t.capture("daybreak-help")
			t.key(KEY_ESCAPE)
		var trade: int = s.fleet.beacons.trade
		t.wait_for_drive(t.decision)
		t.pull(a.SEND.get_center(),a.SEND.get_center())
		assert(H.active(s) and not D.back(s) and not D.choose(s,m))
		var proof: Dictionary = s.fleet.beacons.proof
		assert(proof.gold==gold and is_equal_approx(proof.stops.back(),proof.return_stops.back()))
		var shot := false
		for j in 400:
			t.wait_for_drive(.15)
			if not H.active(s): break
			if not gold and j==1:
				assert(s.Honey.travel(s)-proof.start<maxf(proof.stops[0],proof.return_stops[0]))
				await t.capture("daybreak-release")
			if j==1 and i==15: resume(s)
			if i==22 and not shot and H.progress(s)>.8:
				shot = true
				await t.capture("daybreak-run")
			if DisplayServer.get_name()=="headless": continue
			for side in [false,true]:
				var pos := A.position(s,side)
				var leg := floori(pos)
				var k: int = path[-1-leg if side else leg]
				var next: int = path[-2-leg if side else leg+1]
				var expected: Vector3 = a.pads[k].lerp(a.pads[next],pos-leg)
				var spark: Transform3D = v.groups[a.FLAME if side else a.SPARK].get_instance_transform(0)
				assert(spark.origin.distance_to(expected)<.001,str([i,leg,side,pos]))
				samples += 1
		D.finish(s)
		assert(not H.active(s) and d.routes==original)
		assert(s.fleet.beacons.trade==trade+(D.BASE if turn<D.SIZE else 0)+(D.BONUS if gold else 0))
	assert(D.count(s)==D.SIZE and not D.retry(s,missed))
	assert(v.groups[a.SUN].visible_instance_count==D.SIZE)
	await t.capture("daybreak-done")
	t.pull(a.BACK.get_center(),a.BACK.get_center())
	t.visit(a.BACK.get_center())
	t.visit(v.BACK.get_center())
	t.visit(v.BACK.get_center())
	t.visit(c.BACK.get_center())
	assert(not A.inside(s) and not H.inside(s) and not c.inside)
	print("PASS: Daybreak | %.2f seconds | %.2f cumulative | %d spark samples"%[t.elapsed-start,t.crown+t.elapsed,samples])
