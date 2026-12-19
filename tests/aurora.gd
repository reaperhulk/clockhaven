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
	assert(not H.active(copy))
	if A.count(s)==A.SIZE:
		assert(A.earned(copy.fleet.beacons.aurora,A.current(s)))
		assert(A.current(copy)==A.SIZE and A.count(copy)==A.SIZE)
		assert(copy.fleet.beacons.trade==s.fleet.beacons.trade+A.BONUS)
	else: assert(A.count(copy)==A.count(s)+1)
	var trade: int = copy.fleet.beacons.trade
	A.finish(copy)
	assert(copy.fleet.beacons.trade==trade)

# Check the rendered centerline against its own spindle, including
# both halves of each elbow. Other spans may overlap in projection.
func check_clearance(v):
	var beams: MultiMesh = v.groups[14]
	var n := 0
	for i in 25:
		var axis: Vector3 = v.aurora.pads[i]
		for j in 4:
			var tip: Transform3D = v.groups[13].get_instance_transform(i*5+j+1)
			for half in 2:
				assert(n<beams.visible_instance_count)
				var beam := beams.get_instance_transform(n)
				n += 1
				var end := beam.origin+beam.basis.z
				var nearest := Geometry2D.get_closest_point_to_segment(Vector2(axis.x,axis.z),
					Vector2(beam.origin.x,beam.origin.z),Vector2(end.x,end.z))
				assert(nearest.distance_to(Vector2(axis.x,axis.z))>.22,str([i,j,nearest]))
				if end.distance_to(tip.origin)<.001: break
				assert(half==0)
	assert(n==105)

func check_stall(t,v,s):
	var stopped = s.simulation_copy()
	stopped.couplings[4] = 0
	var wheel: MultiMesh = v.groups[v.aurora.ROTOR]
	var poses := []
	for i in wheel.visible_instance_count: poses.append(wheel.get_instance_transform(i))
	var spark: Transform3D = v.groups[v.aurora.SPARK].get_instance_transform(0)
	stopped.advance_offline(60.)
	var watch = t.map.sunline.line.parade.watch
	v.sync(watch,watch.chimes.base,t.map,stopped,true)
	assert(v.groups[v.aurora.SPARK].get_instance_transform(0)==spark)
	for i in poses.size(): assert(wheel.get_instance_transform(i)==poses[i])
	v.sync(watch,watch.chimes.base,t.map,s,true)

func inspect(v,path: Array,pos: float):
	var a = v.aurora
	var rotors: MultiMesh = v.groups[a.ROTOR]
	var j := mini(floori(pos),path.size()-2)
	var k: int = path[j]
	var rotor := rotors.get_instance_transform(A.ORDER.find(k))
	var pair: Array = v.moving[k][1][3]
	var driver: Transform3D = v.groups[pair[0]].get_instance_transform(pair[1])
	assert(rotor.basis.z.distance_to(driver.basis.z)<.0001)
	assert(rotor.origin.distance_to(driver.origin+Vector3.UP*(a.OFFSET.y-3*v.STEP))<.001)
	var spark: Transform3D = v.groups[a.SPARK].get_instance_transform(0)
	var expected: Vector3 = a.pads[k].lerp(a.pads[path[j+1]],pos-j)
	assert(spark.origin.distance_to(expected)<.001)
	var lit: MultiMesh = v.groups[a.LIGHT]
	assert(lit.visible_instance_count in [j,j+1])
	if lit.visible_instance_count==j+1:
		var beam := lit.get_instance_transform(j)
		assert((beam.origin+beam.basis.z).distance_to(expected)<.812)
	else: assert(rotor.origin.distance_to(expected)<.812)

# Bracket the actual completion on the same drive without borrowing
# the forecast's timing math. Check the spring running out mid-flight.
func check_quote(s,i: int,slot: int,charged: bool) -> bool:
	var x = s.simulation_copy()
	x.governor = slot==0
	if slot: x.couplings[4] = slot
	x.reserve = .25 if charged else 0.
	x.queued_winds = 0
	if charged: x.shift(i%2==1)
	var path: Array = x.fleet.beacons.aurora.path
	var plans := A.forecast(x,path)
	var selected := A.selected(x,plans)
	var quote: Vector4 = plans[selected]
	assert(A.start(x))
	assert(selected==x.couplings[4],str(["selection",i,slot,selected,x.couplings[4],plans]))
	assert(absf(quote.x-x.North.cam_load(x))<.0001,str(["load",i,quote,x.North.cam_load(x)]))
	if not is_finite(quote.w):
		x.advance(90.)
		assert(H.active(x) and x.speed<.0001)
		return false
	x.advance(quote.w*.5)
	assert(H.active(x))
	var remaining: Vector4 = A.forecast(x,path)[selected]
	assert(absf(remaining.w-quote.w*.5)<.005,str(["remaining",i,slot,quote,remaining]))
	x.advance(quote.w*.5-.005)
	assert(H.active(x),str(["early",i,slot,quote]))
	x.advance(.01)
	assert(not H.active(x),str(["late",i,slot,quote]))
	return true

func check_overload(s):
	var x = s.simulation_copy()
	x.governor = false
	x.reserve = 0.
	x.speed = 0.
	x.shift(true)
	x.fleet.hive.shift = false
	x.Honey.shift(x,2)
	var path: Array = x.fleet.beacons.aurora.path
	x.couplings[4] = 0
	var plans := A.forecast(x,path)
	assert(A.selected(x,plans)==0 and not is_finite(plans[0].w))
	x.couplings[4] = 2
	plans = A.forecast(x,path)
	assert(plans[2].x>plans[2].y and not is_finite(plans[2].w),str(plans))
	assert(A.start(x))
	x.advance(30.)
	assert(A.position(x)==0. and x.speed==0.)
	x.couplings[4] = 1
	x.shift(false)
	x.Honey.shift(x,0)
	var eta: float = A.forecast(x,path)[1].w
	assert(is_finite(eta))
	x.advance(eta+.005)
	assert(not H.active(x))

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
		# Include the live 27 px progress arc and the full hit area.
		assert(Rect2(188,198,904,467).has_point(p),str([k,p]))
		assert(not a.CLEAR.grow(28).has_point(p))
		for other in points: assert(p.distance_to(other)>52)
		points.append(p)
	var rendered := DisplayServer.get_name()!="headless"
	if rendered: check_clearance(v)
	var samples := 0
	var timed := 0
	var hunts := {}
	for i in A.SIZE:
		var solutions := [[],[]]
		search(i,[A.JOBS[i][0]],solutions)
		assert(A.valid(i,solutions[0]),str([i,solutions]))
		var bonus: bool = A.JOBS[i][2]>=0
		if bonus:
			hunts[i] = solutions[1]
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
		if i==5:
			t.key(KEY_F1)
			assert(g.controls_open)
			await t.capture("aurora-help")
			t.key(KEY_ESCAPE)
			assert(not g.controls_open and d.path==path)
		if i==23: check_overload(s)
		for slot in 3:
			for charged in [false,true]:
				timed += int(check_quote(s,i,slot,charged))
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
			if rendered:
				inspect(v,path,next)
				if i==5 and j==3: check_stall(t,v,s)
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
	assert(v.groups[a.ROTOR].visible_instance_count==25)
	for key in [a.SPARK,a.SHADE,a.CONDUIT,a.LIGHT]:
		assert(v.groups[key].visible_instance_count==0)
	if t.fieldwork: await recover(t,v,points,hunts)
	assert(v.groups[17].visible_instance_count==19)
	for i in A.SIZE: assert(not A.hunt(s,i))
	await t.capture("aurora-done")
	t.visit(a.BACK.get_center())
	t.visit(v.BACK.get_center())
	t.visit(v.BACK.get_center())
	t.visit(c.BACK.get_center())
	assert(not A.inside(s) and not H.inside(s) and not c.inside)
	await t.capture("aurora-skyline")
	print("PASS: Aurora forecasts | %d timed | %d stalled"%[timed,A.SIZE*6-timed])
	print("PASS: Aurora | %.2f seconds | %.2f cumulative | %d shutter samples"%[t.elapsed-start,t.crown+t.elapsed,samples])

func recover(t,v,points: PackedVector2Array,hunts: Dictionary):
	var s = t.game.state
	var a = v.aurora
	var d: Dictionary = s.fleet.beacons.aurora
	var original := d.routes.duplicate(true) as Array
	var wires: int = v.groups[16].visible_instance_count
	var start: float = t.elapsed
	await t.capture("aurora-missing")
	t.pull(a.SEND.get_center(),a.SEND.get_center())
	t.pull(points[A.ORDER[6]],points[A.ORDER[6]])
	assert(not a.markers and A.current(s)==A.SIZE)
	await t.capture("aurora-clear")
	t.pull(a.SEND.get_center(),a.SEND.get_center())
	assert(a.markers)
	assert(not A.hunt(s,-1) and not A.hunt(s,0) and not A.hunt(s,A.SIZE))
	var keys := hunts.keys()
	keys.reverse()
	for i in keys:
		var path: Array = hunts[i]
		var goal := points[path.back()]
		t.wait_for_drive(t.decision)
		t.pull(goal,goal)
		assert(A.current(s)==i and not A.hunt(s,5))
		if i==23:
			for k in original[i].slice(1,-1): assert(A.extend(s,k))
			assert(not A.extend(s,path.back()) and not A.start(s))
			t.pull(a.BACK.get_center(),a.BACK.get_center())
			assert(A.current(s)==A.SIZE and A.inside(s))
			t.pull(goal,goal)
			assert(d.path==[path[0]])
		for j in range(1,path.size()):
			t.wait_for_drive(t.decision)
			t.pull(points[path[j-1]],points[path[j]])
			assert(d.path==path.slice(0,j+1))
		if i==23: await t.capture("aurora-hunt")
		var trade: int = s.fleet.beacons.trade
		t.pull(a.SEND.get_center(),a.SEND.get_center())
		assert(H.active(s) and not A.cancel(s) and not A.leave(s))
		for j in 300:
			t.wait_for_drive(.2)
			if not H.active(s): break
			if j==1 and i in [23,5]: resume(s)
		assert(A.current(s)==A.SIZE and d.routes==original and d.extras[i]==path)
		assert(A.earned(d,i) and not A.hunt(s,i) and s.fleet.beacons.trade==trade+A.BONUS)
		assert(v.groups[16].visible_instance_count>=wires)
		wires = v.groups[16].visible_instance_count
		assert(v.groups[17].visible_instance_count==d.extras.size())
	print("PASS: Aurora recovered %d stars | %.2f seconds | %d pipes"%[d.extras.size(),t.elapsed-start,wires])
