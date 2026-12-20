extends RefCounted
const C = preload("res://crossdrive.gd")
var audit := "--check-plans" in OS.get_cmdline_user_args()
var worst := 0.
var gauge = preload("res://tests/ember.gd").new()

func check(t):
	var s = t.game.state
	var view = t.map.junction
	var fitted := C.count(s)+int(C.active(s))
	for idx in view.boxes.size():
		var u: Dictionary = view.boxes[idx]
		var n: int = idx+6
		var inlet = t.map.highlift.bays[n].gears[1]
		gauge.mesh(inlet,u.source,32,32)
		var prev = u.source
		var power := 0
		for j in 3:
			var id: int = idx*3+j
			if id>=fitted: break
			var k: int = s.fleet.cross.kits[id]
			power += k-1
			var teeth: int = C.TEETH[k]
			var input = u.gears[2*j]
			var out = u.gears[2*j+1]
			gauge.axle(prev,input)
			var d: Vector3 = out.position-input.position
			var beta := atan2(d.x,d.z)
			assert(is_equal_approx(input.scale.x,out.scale.x))
			assert(absf(d.length()-input.scale.x*.05*64)<.00002 and absf(d.y)<.00001)
			var err: float = teeth*(beta-input.rotation.y)+(64-teeth)*(beta+PI-out.rotation.y)
			assert(absf(angle_difference(err,PI))<.0003)
			prev = out
			if j==2: assert(power==C.target(n))

func continuity(s):
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		b = s.get_script().new()
		b.restore(0.)
		assert(b.fleet.cross.kits==s.fleet.cross.kits)
		assert(b.fleet.ballast.queue==s.fleet.ballast.queue)
		assert(absf(C.fraction(s)-C.fraction(b))<.00001)
	# Both jobs use unwrapped line travel. Changing transmission midway
	# must preserve both fractions, including an idle freight shaft.
	var shifted = s.simulation_copy()
	var k: int = shifted.Honey.gear(shifted)
	var lift: float = shifted.Ballast.arc(shifted)
	assert(shifted.Honey.shift(shifted,(k+1)%3))
	assert(absf(C.fraction(shifted)-C.fraction(s))<.00001)
	assert(absf(shifted.Ballast.arc(shifted)-lift)<.00001)
	var idle = s.simulation_copy()
	idle.couplings[4] = 0
	idle.advance_offline(600.)
	assert(C.speeds(idle)==Vector3.ZERO)
	assert(is_equal_approx(C.fraction(idle),C.fraction(s)))
	a.advance_offline(600.)
	for tick in 600: b.advance(1.)
	assert(C.count(a)==C.count(s)+1 and C.count(b)==C.count(a))
	assert(a.Ballast.count(a)==b.Ballast.count(b))
	assert(not C.active(a) and not a.Ballast.active(a))
	assert(absf(a.Honey.travel(a)-b.Honey.travel(b))<.0001)
	assert(is_equal_approx(a.brass,b.brass))
	a.rewind()
	assert(not C.open(a) and not C.count(a))

func seat(t):
	var s = t.game.state
	var view = t.map.junction
	var id := C.count(s)
	var n := C.tower(s)
	var j := id%3
	assert(view.inside and C.ready(s) and not C.active(s))
	var options := []
	for k in 3:
		if C.legal(s,k): options.append(k)
		else: assert(not C.fit(s,k))
	var pick: int = options.back() if t.decision==1. else options[(id+n/2)%options.size()]
	var dest: Vector2 = view.hub(t.game)
	assert(Rect2(72,122,661,533).has_point(dest),str([n,j,dest]))
	var src: Vector2 = view.card(pick).get_center()
	var before: float = s.brass
	if id==0:
		t.pull(src,Vector2(32,310))
		assert(not C.active(s))
		var poor = s.simulation_copy()
		poor.brass = 0.
		assert(not C.fit(poor,pick))
		await t.capture("crossdrive")
	var prediction: Vector3 = s.Rain.forecast(s,C.load_for(s,pick))
	if id==0 or (audit and id==1):
		t.click(src,true,false)
		t.move_to(dest)
		await t.capture("pitch" if id==0 else "follow")
		t.click(dest,false)
	else: t.pull(src,dest)
	assert(C.active(s) and not C.fit(s,pick))
	assert(absf(before-s.brass-C.PRICE[pick])<.01)
	assert(s.Honey.forecast(s,s.Honey.gear(s)).is_equal_approx(prediction))
	t.wait_for_drive(0.)
	var unit: Dictionary = view.boxes[n-6]
	var start: float = unit.angles[j]
	var input: float = s.Honey.travel(s)
	var ratio := C.ratio(s,pick)
	if audit:
		var rates := C.speeds(s)
		var angles = unit.angles.duplicate()
		t.wait_for_drive(.002)
		var average := (rates+C.speeds(s))*.5
		for i in 3:
			if i>j:
				assert(average[i]==0.)
				continue
			var measured: float = (unit.angles[i]-angles[i])*60./(.002*TAU)
			worst = maxf(worst,absf(measured-average[i]))
			assert(worst<.003,str([n,j,i,measured,average[i]]))
	t.wait_for_drive(t.decision-(.002 if audit else 0.))
	var delta: float = (s.Honey.travel(s)-input)*ratio
	assert(absf(unit.angles[j]-start-delta*(1 if j%2==0 else -1))<.0001)
	check(t)
	if id==0:
		assert(C.active(s))
		continuity(s)
		# Recreate the overloaded manual drive on a copy. Neither
		# switching the load nor engaging reduction may reset travel.
		var stalled = s.simulation_copy()
		stalled.couplings[4] = 0
		assert(view.stalled(stalled) and view.drive_now(stalled).y==0.)
		stalled.governor = false
		stalled.couplings[4] = 2
		stalled.Honey.shift(stalled,2)
		assert(view.stalled(stalled))
		var phase := C.fraction(stalled)
		stalled.Honey.shift(stalled,0)
		stalled.couplings[4] = 1
		assert(not view.stalled(stalled))
		assert(absf(C.fraction(stalled)-phase)<.00001)
		stalled.advance_offline(600.)
		assert(C.count(stalled)==1)
	if id==2: await t.capture("coupled")
	if t.game.flight and t.game.flight.is_running(): t.settle()

func play(t):
	var s = t.game.state
	var start: float = t.elapsed
	t.key(KEY_F)
	t.settle()
	assert(t.map.junction.inside)
	print("Crossdrive already fitted during Highlift | ",C.count(s))
	for tick in 10000:
		if C.count(s)==C.SIZE: break
		if C.active(s):
			t.wait_for_drive(1.)
			if t.game.flight and t.game.flight.is_running(): t.settle()
		else: await seat(t)
	assert(C.count(s)==90 and not C.fit(s,0))
	check(t)
	await t.capture("transmissions")
	t.key(KEY_B)
	t.settle()
	t.key(KEY_V)
	t.settle()
	assert(t.map.junction.batches.size()>0)
	t.wait_for_drive(.15)
	for batch in t.map.junction.batches:
		assert(batch.visible and batch.multimesh.visible_instance_count==batch.parts.size())
		if DisplayServer.get_name()=="headless": continue
		for j in batch.live.size():
			assert(batch.multimesh.get_instance_transform(j).is_equal_approx(batch.live[j].global_transform))
	await t.capture("network")
	if t.output:
		var calls := RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
		var faces := RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
		var grouped := RenderingServer.get_rendering_info(calls)
		var triangles := RenderingServer.get_rendering_info(faces)
		t.map.junction.ungroup()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var separate := RenderingServer.get_rendering_info(calls)
		print("Crossdrive overview draws | individual ",separate," | grouped ",grouped," | primitives ",triangles)
		assert(grouped<separate and triangles==RenderingServer.get_rendering_info(faces))
	t.key(KEY_ESCAPE)
	t.settle()
	if audit: print("Crossdrive worst RPM error ",worst)
	print("PASS: Crossdrive | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.crown+t.elapsed])
