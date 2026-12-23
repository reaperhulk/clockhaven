extends RefCounted
const A = preload("res://astrolabe.gd")
var gauge = preload("res://tests/ember.gd").new()

func inspect(t,i: int):
	var b = t.map.dial.units[i]
	for j in 2:
		var n := 6*i+5
		var src = t.map.loom.stations[2*n+j].gear
		gauge.mesh(src,b.input[j],t.game.state.Weave.teeth(n,j),32)
		assert(absf(angle_difference(b.input[j].rotation.y,b.top[j].rotation.y))<.00001)
	gauge.mesh(b.top[0],b.idler,32,24)
	gauge.mesh(b.idler,b.drive,24,24)
	gauge.mesh(b.top[1],b.outer,32,68)
	var phase := A.angles(t.game.state,i)
	for j in 3:
		var theta: float = b.carrier.rotation.y+j*TAU/3.
		var spin: float = b.carrier.rotation.y+b.planets[j].rotation.y
		assert(absf(angle_difference(24.*(theta-b.sun.rotation.y)+18.*(theta+PI-spin),PI))<.00025)
		assert(absf(angle_difference(18.*(theta-spin)-60.*(theta-b.ring.rotation.y),PI))<.00025)
		assert(absf(angle_difference([b.sun,b.ring,b.carrier][j].rotation.y,phase[j]))<.00001)

func check_path(t,mode: int):
	var g = t.game
	var s = g.state
	var b = t.map.dial
	var n := A.count(s)
	var base: Vector3 = b.units[n/12].carrier.global_position+Vector3.UP*.6
	var path: PackedVector2Array = b.route(g,mode)
	var start: float = A.angles(s,n/12)[2]
	var stop := A.socket(n)*TAU/12.+(0. if mode==2 else A.TRIM)
	var tip := Vector3.BACK*3.47
	assert(path[0].distance_to(g.screen_point(base+tip.rotated(Vector3.UP,start)))<.01)
	assert(path[-1].distance_to(g.screen_point(base+tip.rotated(Vector3.UP,stop)))<.01)
	var arc := A.remaining(s,mode)
	if absf(arc)>.001:
		var origin: Vector2 = g.screen_point(base)
		# Screen coordinates increase downward. Positive cross is clockwise.
		var clockwise := (path[0]-origin).cross(path[1]-origin)>0.
		assert(clockwise==(mode!=1))

func motion(t,dt: float):
	var s = t.game.state
	var mode: int = s.fleet.dials.mode
	var i := A.bay(s)
	var b = t.map.dial.units[i]
	var angle := A.angles(s,i)
	var wheels := [b.drive.rotation.y,b.outer.rotation.y]
	var start: float = s.Honey.travel(s)
	t.wait_for_drive(dt)
	var delta: float = s.Honey.travel(s)-start
	for j in 2:
		var expected: float = delta*s.Rime.ratio(s)*[A.SUN,A.RING][j]
		var end: float = [b.drive.rotation.y,b.outer.rotation.y][j]
		assert(absf(angle_difference(wheels[j]+expected,end))<.0001,str([j,expected,end,wheels[j]]))
		if mode==s.fleet.dials.mode and i==A.bay(s):
			var shift: float = A.angles(s,i)[j]-angle[j]
			assert(absf(shift-(expected if mode in [2,j] else 0.))<.00001)
	if mode==2 and s.fleet.dials.mode==2:
		var star = b.stars[A.socket(A.count(s))]
		var left: float = s.fleet.hive.stop-s.Honey.travel(s)
		var fill := 1.-left*absf(A.gain(s,2))/A.TRIM
		assert(absf(maxf(fill,.001)-star.scale.y)<.00001)
	inspect(t,i)
	if t.game.flight and t.game.flight.is_running(): t.settle()

func select_pair(t,index: int):
	var p: Vector2 = t.game.north.organ.button(index).get_center()
	t.pull(p,p)

func drive_checks(s):
	# Slow choices still open linking on the second dial. A fast approach
	# alone cannot earn a lesson until the star seats.
	var slow = s.simulation_copy()
	for n in 12:
		assert(not A.can_link(slow))
		var longer := int(A.estimate(slow,1)>A.estimate(slow,0))
		assert(A.engage(slow,longer))
		slow.advance_offline(90.)
		assert(A.engage(slow,2))
		slow.advance_offline(90.)
		assert(A.practice(slow)==0 and A.count(slow)==n+1)
	assert(A.can_link(slow))
	var trim = s.simulation_copy()
	assert(A.engage(trim,0))
	trim.advance_offline(90.)
	assert(trim.fleet.dials.trim)
	var worst := 0.
	var cases := 0
	var stalls := 0
	for governor in [false,true]:
		for slot in [1,2]:
			for pair in 4:
				for mode in 3:
					var test = (trim if mode==2 else s).simulation_copy()
					test.governor = governor
					test.fleet.hive.shift = pair==3
					if pair<3: test.Honey.shift(test,pair)
					test.couplings[4] = slot
					var f := A.forecast(test,mode)
					var eta := A.estimate(test,mode)
					assert(A.engage(test,mode))
					var k: int = test.Honey.gear(test)
					var v: Vector3 = test.Honey.forecast(test,k)
					assert(f.is_equal_approx(Vector4(v.x,v.y,v.z*A.gain(test,mode),k)),str([governor,slot,pair,mode,f,v,k]))
					assert(is_finite(eta)==(v.z!=0.))
					if v.z==0.: stalls += 1
					var start := A.angles(test,0)
					var initial := A.speeds(test)
					test.advance(.001)
					var end := A.angles(test,0)
					var speed := A.speeds(test)
					assert(absf(84.*speed.z-24.*speed.x-60.*speed.y)<.0002)
					for j in 3:
						var measured: float = (end[j]-start[j])*60./(TAU*.001)
						var diff := absf(measured-(initial[j]+speed[j])*.5)
						worst = maxf(worst,diff)
						assert(diff<.002,str([governor,slot,pair,mode,j,measured,initial,speed]))
					cases += 1
	var off = s.simulation_copy()
	off.couplings[4] = 0
	assert(not is_finite(A.estimate(off,0)))
	assert(A.engage(off,0) and A.speeds(off)==Vector3.ZERO)
	assert(cases==48 and stalls>0)
	print("Astrolabe checks | %d drives | %d stalls | max rpm error %.6f"%[cases,stalls,worst])

func offline(s):
	var a = s.simulation_copy()
	var b = s.simulation_copy()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		b = s.get_script().new()
		b.restore(0.)
	var idle = s.simulation_copy()
	var i := A.bay(s)
	var initial := A.angles(idle,i)
	idle.couplings[4] = 0
	idle.advance_offline(600.)
	assert(A.angles(idle,i)==initial)
	a.advance_offline(180.)
	for k in 180: b.advance(1.)
	assert(not A.active(a) and not A.active(b) and A.count(a)==A.count(b))
	for j in 3: assert(absf(A.angles(a,i)[j]-A.angles(b,i)[j])<.00001)
	assert(a.fleet.dials.get("inlets",0)==b.fleet.dials.get("inlets",0))
	assert(a.fleet.dials.get("axes",{})==b.fleet.dials.get("axes",{}))
	assert(A.practice(a)==A.practice(b) and A.can_link(a)==A.can_link(b))
	assert(is_equal_approx(a.brass,b.brass))
	if A.balanced(s): assert(A.count(b)==A.count(s)+1)
	if A.planned(s)>=0: assert(A.count(b)==A.count(s)+1+int(A.automatic(s)))
	a.rewind()
	assert(not A.open(a) and not A.count(a))

func choose(t,eta: Array,n: int) -> int:
	return int(eta[1]<eta[0]) if t.decision==1. else n%2

func selector(t,n: int,k: int):
	var g = t.game
	var b = t.map.dial
	var s = g.state
	var p: Vector2 = b.target(g,1)
	var cash: float = s.brass
	var phase := A.angles(s,A.bay(s))
	assert(A.can_plan(s) and A.planned(s)==-1)
	if n==36:
		await t.capture("teal")
		t.pull(b.port(g,k),p)
		assert(A.planned(s)==k)
		t.pull(b.port(g,1-k),p)
		assert(A.planned(s)==1-k)
		t.pull(p,p)
		assert(A.planned(s)==-1)
	t.click(b.port(g,k),true,false)
	t.move_to(p)
	if n==37: await t.capture("select")
	t.click(p,false)
	assert(A.planned(s)==k and phase==A.angles(s,A.bay(s)) and cash==s.brass)
	if n==36:
		await t.capture("planned")
		offline(s)
		var poor = s.simulation_copy()
		poor.brass = 0
		A.finish(poor)
		assert(not A.active(poor) and poor.brass==0 and A.count(poor)==n+1)
		var stalled = s.simulation_copy()
		stalled.couplings[4] = 0
		A.finish(stalled)
		assert(not A.active(stalled) and stalled.brass==cash)
		var paid = s.simulation_copy()
		A.finish(paid)
		assert(paid.fleet.dials.mode==k and is_equal_approx(paid.brass,cash-A.PRICE))

func play(t):
	var start: float = t.elapsed
	var g = t.game
	var s = g.state
	var b = t.map.dial
	var fast: bool = t.decision==1.
	if fast: t.key(KEY_Q)
	else:
		t.key(KEY_W)
		t.settle()
		t.visit(b.LINK.get_center())
	t.settle()
	assert(b.inside and A.open(s))
	var d: Dictionary = s.fleet.dials
	var picks := [0,0]
	var armed := 0
	var auto := 0
	var strokes := 0
	var link := "--link-drives" in OS.get_cmdline_user_args()
	var ahead := "--plan-stars" in OS.get_cmdline_user_args()
	var handoffs := 0
	var train := "--axes" in OS.get_cmdline_user_args()
	var fitted := 0
	var repeated := 0
	var queued := -1
	var predicted := 0.
	var closest := INF
	var error := []
	await t.capture("dial")
	if "--check-drives" in OS.get_cmdline_user_args():
		drive_checks(s)
		var previous: int = s.Honey.gear(s)
		var automatic: bool = s.Honey.shifting(s)
		select_pair(t,6)
		assert(not s.Honey.shifting(s) and s.Honey.gear(s)==2)
		await t.capture("manual")
		select_pair(t,4+previous)
		if automatic: select_pair(t,7)
		assert(s.Honey.shifting(s)==automatic and s.Honey.gear(s)==previous)
	for n in 72:
		assert(n==d.done and not d.trim and A.active(s)==(queued>=0))
		assert(A.planned(s)==-1)
		assert(not A.engage(s,2) and (queued>=0 or not A.arm(s)))
		assert(Rect2(54,98,709,558).has_point(b.target(g)),str([n,b.target(g)]))
		for j in 2:
			assert(b.hit(g,b.port(g,j))==j)
			if queued<0 or j==queued: check_path(t,j)
			assert(b.hit(g,b.port(g,j)-Vector2(68,0))==j)
			closest = minf(closest,b.port(g,j).distance_to(b.target(g)))
		if train and not fast and n%12==10:
			assert(A.inlet_ready(s))
			if queued<0: motion(t,t.decision)
			if n==10: await t.capture("resting")
			t.pull(b.hub(g),b.inlet(g))
			assert(A.inlet_open(s,n/12) and not A.divert(s))
		if queued<0: motion(t,t.decision)
		var k := queued if queued>=0 else choose(t,[A.estimate(s,0),A.estimate(s,1)],n)
		picks[k] += 1
		var before: float = s.brass
		var guess := predicted if queued>=0 else A.estimate(s,k)
		var began: float = t.elapsed
		var linked := link and queued<0 and A.can_link(s)
		if fast and n<12:
			assert(A.practice(s)==mini(3,n) and A.can_link(s)==(n>=3) and d.lessons==0)
			if n==3: await t.capture("early")
		if n in [0,48] and not linked and not A.can_link(s): assert(not A.engage(s,k,true))
		if queued>=0:
			assert(d.mode==queued)
			handoffs += 1
			if n==37: await t.capture("handoff")
		elif linked:
			if n in [3,12]:
				if n==12: await t.capture("unlock")
				t.pull(b.port(g,k)-Vector2(68,0),b.port(g,1-k)-Vector2(68,0))
				assert(not A.active(s) and s.brass==before)
				t.click(b.port(g,k),true,false)
				t.move_to(b.target(g))
				assert(b.crossed)
				t.click(Vector2(400,100),false)
				assert(not A.active(s) and s.brass==before)
				var idle = s.simulation_copy()
				idle.couplings[4] = 0
				assert(not A.engage(idle,k,true) and idle.brass==before)
				idle = s.simulation_copy()
				idle.brass = 0
				assert(not A.engage(idle,k,true) and idle.brass==0)
			var end: Vector2 = b.port(g,1-k)-Vector2(68 if n%2 else 0,0)
			t.click(b.port(g,k),true,false)
			assert(not b.crossed)
			if n==3: await t.capture("guide")
			t.move_to(b.target(g))
			t.move_to(b.target(g).lerp(end,.55))
			assert(b.crossed and not d.armed and s.brass==before)
			if n in [3,12,13,28]: await t.capture("link%d"%n)
			t.click(end,false)
			assert(d.armed and not A.arm(s))
			strokes += 1
		elif n in [0,1]:
			t.click(b.port(g,k)-Vector2(68,0),true,false)
			t.move_to(b.port(g,k))
			assert(b.held==k and not A.active(s) and s.brass==before)
			await t.capture("aim%d"%k)
			t.click(b.target(g),false)
		else: t.pull(b.port(g,k),b.target(g))
		assert(d.mode==k and (queued>=0 or absf(s.brass-before+A.PRICE)<.1),str([d.mode,k,n,b.port(g,k),b.target(g)]))
		assert(not A.engage(s,1-k))
		motion(t,.1)
		if d.mode==k: check_path(t,k)
		if n==0: await t.capture("coarse")
		if A.automatic(s):
			assert(d.armed and not A.arm(s))
			auto += 1
		elif fast and n>=24 and not linked:
			motion(t,.9)
			t.pull(b.port(g,0),b.port(g,1))
			assert(d.armed and not A.arm(s))
			armed += 1
		if n in [0,2,29,57] or (linked and n==12): offline(s)
		if n==32:
			await t.capture("armed")
			if fast and OS.get_environment("DIAL_FILM"):
				await film(t,OS.get_environment("DIAL_FILM"))
		for tick in 120:
			if d.mode!=k: break
			motion(t,.5)
		error.append(absf(t.elapsed-began-guess))
		assert(d.trim and not d.armed,str([n,d.mode,s.Honey.forecast(s,s.Honey.gear(s))]))
		if not A.active(s):
			if n==1: await t.capture("trim")
			if fast and n<3: assert(A.practice(s)==n and not A.can_link(s))
			motion(t,t.decision)
			t.pull(b.port(g,1),b.port(g,0))
		assert(d.mode==2)
		var next := [A.upcoming(s,0),A.upcoming(s,1)]
		check_path(t,2)
		queued = -1
		if A.pair_lift(s):
			var axis := A.socket(n)%6
			if A.balanced(s):
				assert(not A.balance(s) and n>=12 and (train or n%12==11))
				assert(is_equal_approx(A.load_at(s),absf(A.gain(s,2))*A.lift_load(s)*.4))
				repeated += 1
				if n==13: await t.capture("automatic-pair")
			elif train or (ahead and n%12==11):
				motion(t,t.decision)
				var load := A.load_at(s)
				var phase := A.angles(s,n/12)
				var cash: float = s.brass
				assert(b.units[n/12].stars[(A.socket(n)+6)%12].visible)
				if not fitted:
					await t.capture("counterweight")
					t.pull(b.weight(g),Vector2(400,100))
					assert(not A.balanced(s) and A.load_at(s)==load)
				t.click(b.weight(g),true,false)
				assert(b.held==21)
				t.move_to(b.target(g))
				if not fitted: await t.capture("pair-drag")
				t.click(b.target(g),false,false)
				assert(A.balanced(s) and not A.balance(s))
				assert(is_equal_approx(A.load_at(s),load*.4) and s.brass==cash)
				for j in 3: assert(is_equal_approx(phase[j],A.angles(s,n/12)[j]))
				t.wait_for_drive(0.)
				assert(d.axes[axis]==n and b.units[n/12].clasps & (1<<axis))
				if not fitted:
					await t.capture("balanced")
					offline(s)
				fitted += 1
		else:
			assert(not A.balance(s) and not A.balanced(s))
		if train and fast and n%12==11:
			var row := A.bay(s)
			assert(A.last_lift(s) and A.balanced(s) and not A.inlet_open(s,row))
			motion(t,t.decision)
			var wheel: Vector2 = b.inlet(g)
			assert(Rect2(54,98,709,558).has_point(wheel),str(wheel))
			gauge.mesh(b.units[row].outer,t.map.rain.lines[row][0],68,32)
			var cash: float = s.brass
			var phase := A.angles(s,row)
			if n==11:
				await t.capture("inlet")
				t.pull(b.hub(g),Vector2(400,110))
				assert(not A.inlet_open(s,row))
			t.pull(b.hub(g),wheel)
			assert(A.inlet_open(s,row) and not A.divert(s))
			assert(s.brass==cash and A.angles(s,row)==phase)
			if n==11 or n==71:
				offline(s)
				await t.capture("water%d"%n)
		elif ahead and n%12==11:
			assert(A.last_lift(s) and A.balanced(s) and not A.plan(s,0))
		elif ahead and n>=36:
			motion(t,t.decision)
			queued = choose(t,next,n+1)
			predicted = next[queued]
			await selector(t,n,queued)
		elif n%12==11 or n<36: assert(not A.plan(s,0))
		if n==2:
			offline(s)
			await t.capture("fine")
		for tick in 120:
			if n!=A.count(s): break
			motion(t,.5)
		assert(n+1==A.count(s) and not d.has("balanced"))
		for j in 2:
			if n%12==11: assert(is_inf(next[j]))
			elif queued<0: assert(absf(next[j]-A.estimate(s,j))<.001,str([n,j,next[j],A.estimate(s,j)]))
		var theta: float = A.angles(s,n/12)[2]
		if queued>=0: theta -= (s.Honey.travel(s)-s.fleet.hive.start)*A.gain(s,queued)
		assert(absf(angle_difference(theta,A.socket(n)*TAU/12.))<.00001)
	assert(not A.engage(s,0) and not A.active(s))
	if train:
		print("Star axes ",fitted," manual | ",repeated," automatic")
		assert(fitted==6 and repeated==30)
		for unit in b.units: assert(unit.clasps==63)
		assert(d.inlets==63 and not A.divert(s))
		var test = s.simulation_copy()
		test.Rain.init(test)
		for bed in 30:
			assert(test.Rain.starting_water(test,bed)==([1,1] if bed%5==0 else [0,0]))
		for station in 6:
			assert(test.fleet.rain.water==([1,1] if station%5==0 else [0,0]))
			assert(test.Rain.fit(test,0))
			for id in 6:
				assert(test.Rain.feed(test,id))
				test.advance_offline(180.)
				assert(not test.Rain.active(test))
	if ahead:
		assert(handoffs==33)
		print("Astrolabe handoffs | ",handoffs)
	assert(not fast or (armed==((11 if ahead else 0) if link else 24) and auto==24))
	if link:
		assert(strokes>=((34 if ahead else 45) if fast else (25 if ahead else 36)))
		print("Linked approaches | ",strokes)
	assert(closest>40.)
	error.sort()
	# The simulation samples the stop twice a second.
	assert(error.back()<.65,str(error.back()))
	print("Astrolabe ETA error | median %.2f s | p95 %.2f s | max %.2f s"%[error[36],error[68],error.back()])
	await t.capture("stars")
	t.key(KEY_V)
	t.settle()
	assert(b.batches.size()>0)
	t.wait_for_drive(.25)
	for batch in b.batches:
		assert(batch.visible and batch.multimesh.visible_instance_count==batch.parts.size())
		if DisplayServer.get_name()=="headless": continue
		for j in batch.live.size():
			assert(batch.multimesh.get_instance_transform(j).is_equal_approx(batch.live[j].global_transform))
	await t.capture("dials")
	if t.output:
		var calls := RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
		var faces := RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
		var wide_calls := RenderingServer.get_rendering_info(calls)
		var wide_faces := RenderingServer.get_rendering_info(faces)
		b.ungroup()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var individual := RenderingServer.get_rendering_info(calls)
		print("Astrolabe overview draws | individual ",individual," | grouped ",wide_calls," | primitives ",wide_faces)
		assert(wide_calls<individual and wide_faces==RenderingServer.get_rendering_info(faces))
		t.wait_for_drive(0.)
	t.key(KEY_ESCAPE)
	t.settle()
	var dial_end: float = t.elapsed
	if train:
		t.key(KEY_Z)
		t.settle()
		var rain = t.map.rain
		assert(rain.inside and s.fleet.rain.water==[1,1])
		await t.capture("terrace")
		t.pull(rain.card(0).get_center(),rain.hub(g,0))
		assert(s.Rain.fitted(s))
		t.wait_for_drive(0.)
		await t.capture("drops")
		var check = preload("res://tests/rain.gd").new()
		var plain: float = check.inlet_route(s,false)
		var trained: float = check.inlet_route(s,true)
		print("Rainworks first ten | %.2f unassisted | %.2f trained"%[plain,trained])
		assert(trained<plain)
		t.click(rain.reservoir(g,0,1),true,false)
		t.move_to(rain.target(g,0,0))
		assert(rain.held==rain.RESERVOIR+1)
		await t.capture("prime")
		t.click(rain.target(g,0,0),false,false)
		assert(s.fleet.rain.water==[1,0] and s.Rain.lesson_bank(s)==1)
		await t.capture("second-bank")
		t.pull(rain.reservoir(g,0,0),rain.target(g,0,3))
		assert(s.fleet.rain.reuse==[true,true] and s.fleet.rain.water==[0,0])
		assert(s.Rain.automatic(s))
		check.continuity(s)
		await t.capture("trained")
		s.advance_offline(180.)
		t.wait_for_drive(0.)
		assert(s.fleet.rain.water==[1,1])
		var preview: Vector4 = s.Rain.compare(s,1,0,4)
		t.pull(rain.target(g,0,1),rain.target(g,0,4))
		assert(s.fleet.rain.reuse==[true,true] and s.fleet.rain.water==[0,0])
		assert(is_equal_approx(preview.x,s.Honey.forecast(s,s.Honey.gear(s)).x))
		check.continuity(s)
		check.move(t,.5)
		await t.capture("auto-drops")
		t.pull(rain.port(g,0,0),rain.port(g,0,0))
		assert(s.fleet.rain.park==0)
		var pumps: Array = rain.stations[0].pumps
		var stopped: float = pumps[0].rotation.y
		var moving: float = pumps[1].rotation.y
		check.move(t,.75)
		assert(is_equal_approx(stopped,pumps[0].rotation.y) and not is_equal_approx(moving,pumps[1].rotation.y))
		await t.capture("braked")
		t.pull(rain.port(g,0,0),rain.port(g,0,0))
		assert(s.fleet.rain.park==-1)
		check.move(t,.75)
		assert(not is_equal_approx(stopped,pumps[0].rotation.y))
		print("PASS: Six counterweight axes")
	print("PASS: Astrolabes | %.2f seconds | %.2f cumulative | %s paths | %d armed | %d automatic | %.1f px clearance"%[dial_end-start,t.crown+dial_end,picks,armed,auto,closest])

func film(t,folder: String):
	var g = t.game
	var b = t.map.dial
	var original = g.state
	var elapsed: float = t.elapsed
	var focus: Vector3 = g.focus
	var pose := Vector3(g.yaw,g.pitch,g.zoom)
	DirAccess.make_dir_recursive_absolute(folder)
	g.state = original.simulation_copy()
	g.hud.hide()
	var costs := []
	for i in 360:
		motion(t,1./30.)
		var u := smoothstep(0.,359.,i)
		g.yaw = lerpf(-.59,.19,u)
		g.pitch = lerpf(.74,1.31,u)
		g.zoom = lerpf(14.5,10.5,u)
		g.focus = b.root.global_position+b.center(t.map,2)+Vector3(-.7,1.65,0.)
		g.update_camera()
		await RenderingServer.frame_post_draw
		var image: Image = t.root.get_texture().get_image()
		assert(image.save_jpg(folder.path_join("%03d.jpg"%i),.96)==OK)
		costs.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	costs.sort()
	print("Astrolabe draws | median ",costs[180]," | p95 ",costs[342])
	g.state = original
	g.focus = focus
	g.yaw = pose.x
	g.pitch = pose.y
	g.zoom = pose.z
	t.elapsed = elapsed
	g.hud.show()
	g.update_camera()
	t.wait_for_drive(0.)
