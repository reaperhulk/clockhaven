extends RefCounted
const R = preload("res://sunline.gd")
var gauge = preload("res://tests/ember.gd").new()

func check(t):
	var v = t.map.sunline
	var s = t.game.state
	var prev = t.map.weir.rows[7][0][1]
	for j in 6:
		var gear = v.feed[j]
		var d: Vector3 = gear.global_position-prev.global_position
		assert(absf(d.z+3.4)<.0001 and absf(d.x)<.0001 and absf(d.y)<.0001)
		assert(absf(angle_difference((PI-prev.rotation.y)*34+(TAU-gear.rotation.y)*34,PI))<.0003)
		prev = gear
	var shaft: Vector3 = prev.global_position-v.wheels[0].global_position
	assert(Vector2(shaft.x,shaft.z).length()<.0001)
	assert(v.car.position.distance_to(v.route(R.distance(s)).origin)<.0001)
	assert(absf(v.wheels[0].rotation.y-v.wheels[1].rotation.y)<.00001)

func clearance(v):
	for wheel in v.guides:
		var outer := 0.
		# The axle sits directly on the top of the original bearing plate.
		assert(is_equal_approx(wheel.position.y+wheel.get_aabb().position.y,-.29+.14/2.))
		for point in wheel.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var r := Vector2(point.x,point.z).length()
			outer = maxf(outer,r)
			if r>R.R-.30: assert(wheel.position.y+point.y<2.075)
		assert(absf(outer+.08-R.R)<.00001)

func continuity(s):
	var idle = s.simulation_copy()
	idle.couplings[4] = 0
	idle.advance_offline(250.)
	assert(R.distance(idle)==R.distance(s))
	var a = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		a.restore(0.)
		assert(is_equal_approx(R.distance(a),R.distance(s)))
		assert(R.bearings(a)==R.bearings(s))
	var b = s.simulation_copy()
	a.advance_offline(230.)
	for i in 460: b.advance(.5)
	assert(a.fleet.rail.levels==b.fleet.rail.levels and not R.active(a))
	assert(R.count(a)>R.count(s) and R.reward(a)==R.reward(b))
	assert(is_equal_approx(a.brass,b.brass) and is_equal_approx(a.Honey.travel(a),b.Honey.travel(b)))

func doubles(s):
	var copy = s.simulation_copy()
	copy.advance_offline(180.)
	assert(R.count(copy)>=48 and not R.active(copy))
	var i: int = copy.fleet.rail.levels.find(copy.fleet.rail.levels.min())
	var n := R.count(copy)
	var level := R.next_level(copy,i)
	for k in 2: assert(R.pack(copy,i,R.material(i,level+k)))
	assert(not R.can_pack(copy,i))
	assert(R.dispatch(copy))
	copy.advance_offline(180.)
	assert(R.count(copy)==n+2 and R.next_level(copy,i)==level+2)

func load_car(t):
	var s = t.game.state
	var v = t.map.sunline
	while R.manifest(s).size()<R.capacity(s):
		var station := -1
		for i in 8:
			if not R.can_pack(s,i): continue
			if station==-1 or R.next_level(s,i)<R.next_level(s,station): station = i
		if station==-1: break
		var good := R.material(station,R.next_level(s,station))
		var before := R.next_level(s,station)
		t.wait_for_drive(t.decision)
		t.pull(v.tray(good).get_center(),v.tag(t.game,station))
		assert(R.next_level(s,station)==before+1,str([station,before,s.fleet.rail,v.note]))

func install(t):
	var g = t.game
	var s = g.state
	var v = t.map.sunline
	for i in 8:
		if not R.available(s,i): continue
		var lane := R.lane(i)
		var src: Vector2 = v.tag(g,i)-Vector2(57,0)
		var dest: Vector2 = v.guide(g,lane)
		assert(v.stop(g,src)==i and v.stop(g,dest)==-1)
		var count := R.fitted(s)
		if count==0:
			await t.capture("rail-offer")
			t.pull(src,v.guide(g,(lane+1)%4))
			assert(R.fitted(s)==0)
		var before := R.distance(s)
		var load := R.load_at(s)
		t.click(src,true,false)
		t.move_to(dest)
		if count in [0,24,47]: await t.capture("rail-bearing%d"%count)
		t.click(dest,false,false)
		assert(R.fitted(s)==count+1 and not R.available(s,i))
		assert(is_equal_approx(before,R.distance(s)))
		if R.active(s):
			var chassis := 2.7 if s.fleet.rail.rig else 1.25
			assert(is_equal_approx(load-R.load_at(s),chassis*.015*s.Rime.ratio(s)))
		if count==3 and R.active(s) and s.fleet.rail.car: continuity(s)

func dispatch(t):
	var v = t.map.sunline
	t.wait_for_drive(t.decision)
	t.pull(v.hub(t.game,0),v.hub(t.game,1))

func play(t):
	var g = t.game
	var s = g.state
	var v = t.map.sunline
	var start: float = t.elapsed
	var fast: bool = t.decision==1. or t.fieldwork
	var heavy := fast and "--rail-light" not in OS.get_cmdline_user_args()
	var film := OS.get_environment("SUNLINE_FRAMES")
	var frames := 0
	if film: DirAccess.make_dir_recursive_absolute(film)
	t.key(KEY_T)
	t.settle()
	assert(v.inside and R.open(s) and R.count(s)==0)
	check(t)
	clearance(v)
	await t.capture("rail")
	t.key(KEY_F1)
	assert(g.controls_open)
	await t.capture("rail-help")
	t.check_controls("Sunline   [T]")
	t.key(KEY_ESCAPE)
	for i in 8:
		assert(v.stop(g,v.tag(g,i))==i)
		assert(v.route(R.delivery(i)-R.LEAD).origin.distance_to(Vector3(v.site(i).x,2.,signf(v.site(i).z)*R.R))<.0001)
	var cash: float = s.brass
	t.pull(v.tray(2).get_center(),v.tag(g,0))
	assert(not R.manifest(s))
	t.pull(v.tray(0).get_center(),v.tag(g,0))
	assert(R.manifest(s)==[0])
	t.pull(v.UNDO.get_center(),v.UNDO.get_center())
	assert(not R.manifest(s) and s.brass==cash)
	var w: Dictionary = s.fleet.rail
	while R.count(s)<R.SIZE or R.active(s):
		if not R.active(s):
			load_car(t)
			dispatch(t)
			assert(R.active(s),str([w,v.note]))
			t.wait_for_drive(.1)
		var lap: int = w.laps
		if lap==0:
			await t.capture("rail-loaded")
			continuity(s)
		if heavy and not w.heavy and R.count(s)>=4:
			t.pull(v.CHANGE.get_center(),v.CHANGE.get_center())
			assert(w.heavy)
		load_car(t)
		if fast and R.count(s)>=24 and w.next:
			var order: Array = w.next.duplicate()
			dispatch(t)
			assert(R.active(s))
			if w.laps==lap:
				assert(w.armed and w.next==order)
			else:
				# A lighter chassis can arrive during the loading gestures.
				# Dispatch now leaves immediately with the exact same order.
				order.sort()
				print("Departed after return on trip ",w.laps)
				assert(w.laps==lap+1 and not w.armed and w.next.is_empty())
				assert(w.car==order and R.distance(s)==0.)
			if lap==9: continuity(s)
			if lap==17: doubles(s)
		var began: float = t.elapsed
		var shot := false
		while w.laps==lap and t.elapsed-began<110.:
			var angle: float = v.wheels[0].rotation.y
			var dist := R.distance(s)
			var before_load := R.load_at(s)
			var phase: float = v.guides[0].rotation.y
			var record: bool = film!="" and lap==23 and frames<168
			var drive: float = s.Honey.travel(s)
			t.wait_for_drive(1./24. if record else .5)
			var delta := R.distance(s)-dist+(R.LAP if lap!=w.laps else 0.)
			for wheel in v.guides:
				assert(absf(angle_difference(wheel.rotation.y-phase,delta/(R.R-.08)))<.00001)
			if fast: await install(t)
			if delta>.00001 and lap==w.laps: assert(R.load_at(s)<=before_load+.0001)
			assert(absf(angle_difference(v.wheels[0].rotation.y-angle,delta/R.R))<.00001)
			if lap==w.laps: assert(absf(delta-(s.Honey.travel(s)-drive)*R.R*s.Rime.ratio(s))<.00001)
			if record:
				check(t)
				await RenderingServer.frame_post_draw
				var image: Image = t.root.get_texture().get_image()
				assert(image.save_jpg(film.path_join("%03d.jpg"%frames),.96)==OK)
				frames += 1
			if not shot and lap in [1,10,22] and R.distance(s)>R.LAP*.32:
				shot = true
				await t.capture("rail-%d"%lap)
		assert(w.laps==lap+1,str([lap,w,R.distance(s)]))
		check(t)
		if w.laps%4==0: print("Trip ",w.laps," | floors ",R.count(s)," | time ",t.elapsed-start)
	if fast: await install(t)
	assert(R.fitted(s)==(48 if fast else 0))
	if fast and t.decision==1. and heavy:
		for gap in t.gaps: assert(gap[0]<35.,str(gap))
	var halo = s.simulation_copy()
	assert(halo.Mosaic.begin(halo) and R.fitted(halo)==48 and not R.fit(halo,0,0))
	assert(w.levels.count(12)==8 and not R.dispatch(s))
	assert(v.markets.size()==6 and R.reward(s)==(868 if heavy else 1224))
	for b in v.buildings:
		assert(b.floors.is_empty() and b.frame.get_child_count()<=2)
	clearance(v)
	await t.capture("rail-complete")
	t.pull(v.tag(g,1),v.tag(g,1))
	t.settle()
	assert(v.close==1)
	await t.capture("rail-district")
	t.key(KEY_V)
	t.settle()
	assert(v.close==-1)
	t.key(KEY_ESCAPE)
	t.settle()
	var copy = s.simulation_copy()
	copy.rewind()
	assert(not R.open(copy) and not R.count(copy))
	print("PASS: Sunline | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.crown+t.elapsed])
