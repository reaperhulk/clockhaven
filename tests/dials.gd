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
	assert(is_equal_approx(a.brass,b.brass))
	a.rewind()
	assert(not A.open(a) and not A.count(a))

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
	var closest := INF
	var error := []
	await t.capture("dial")
	for n in 72:
		assert(n==d.done and not d.trim and not A.active(s))
		assert(not A.engage(s,2) and not A.arm(s))
		assert(Rect2(54,98,709,558).has_point(b.target(g)),str([n,b.target(g)]))
		for j in 2:
			assert(b.hit(g,b.port(g,j))==j)
			check_path(t,j)
			assert(b.hit(g,b.port(g,j)-Vector2(68,0))==j)
			closest = minf(closest,b.port(g,j).distance_to(b.target(g)))
		motion(t,t.decision)
		var k := int(A.estimate(s,1)<A.estimate(s,0)) if fast else n%2
		picks[k] += 1
		var before: float = s.brass
		var guess := A.estimate(s,k)
		var began: float = t.elapsed
		if n in [0,1]:
			t.click(b.port(g,k)-Vector2(68,0),true,false)
			t.move_to(b.port(g,k))
			assert(b.held==k and not A.active(s) and s.brass==before)
			await t.capture("aim%d"%k)
			t.click(b.target(g),false)
		else: t.pull(b.port(g,k),b.target(g))
		assert(d.mode==k and absf(s.brass-before+A.PRICE)<.1,str([d.mode,k,n,b.port(g,k),b.target(g)]))
		assert(not A.engage(s,1-k))
		motion(t,.1)
		if d.mode==k: check_path(t,k)
		if A.automatic(s):
			assert(d.armed and not A.arm(s))
			auto += 1
		elif fast and n>=24:
			motion(t,.9)
			t.pull(b.port(g,0),b.port(g,1))
			assert(d.armed and not A.arm(s))
			armed += 1
		if n in [0,29,57]: offline(s)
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
			if n==4: await t.capture("trim")
			motion(t,t.decision)
			t.pull(b.port(g,1),b.port(g,0))
		assert(d.mode==2)
		check_path(t,2)
		if n==2: offline(s)
		for tick in 120:
			if not A.active(s): break
			motion(t,.5)
		assert(n+1==A.count(s))
		var theta: float = A.angles(s,n/12)[2]
		assert(absf(angle_difference(theta,A.socket(n)*TAU/12.))<.00001)
	assert(not A.engage(s,0) and not A.active(s))
	assert(not fast or (armed==24 and auto==24))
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
	print("PASS: Astrolabes | %.2f seconds | %.2f cumulative | %s paths | %d armed | %d automatic | %.1f px clearance"%[t.elapsed-start,t.crown+t.elapsed,picks,armed,auto,closest])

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
