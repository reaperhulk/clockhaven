extends "res://tests/rim.gd"
## Follow a material point on the wheel through a projected stroke.
var film := OS.get_environment("PADDLE_FILM")
var cursor
var frame := 0
var trace: FileAccess

func open_trace(dock: Node3D):
	trace = FileAccess.open(film.path_join("paddles.csv"),FileAccess.WRITE)
	assert(trace)
	var center: Vector2 = game.screen_point(dock.to_global(game.PADDLE_CENTER))
	var axis: Vector2 = game.screen_point(dock.to_global(game.PADDLE_CENTER+Vector3.RIGHT*game.PADDLE_RADIUS))-center
	var normal: Vector2 = game.paddle_mark(0)-center
	var tangent: Vector2 = game.paddle_mark(PI/2)-center
	trace.store_csv_line(PackedStringArray([center.x,center.y,axis.x,axis.y,normal.x,normal.y,tangent.x,tangent.y]))

func sample(p: Vector2, down: bool):
	game._process(1.0/24)
	if not film: return
	cursor.show_at(p,down)
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg(film.path_join("%03d.jpg"%frame),0.96)==OK)
	trace.store_csv_line(PackedStringArray([frame,game.state.shafts[2],int(down)]))
	frame += 1

func check_views(dock: Node3D):
	var pose := Vector3(game.yaw,game.pitch,game.zoom)
	for heading in [0.0,0.45,PI,PI-0.4,PI/2]:
		for tilt in [0.48,0.92,1.21]:
			for size in [7.0,12.0]:
				game.yaw = heading
				game.pitch = tilt
				game.zoom = size
				game.update_camera()
				if heading==PI/2 and tilt<0.8:
					assert(not game.paddle_ready())
					continue
				if not game.paddle_ready(): continue
				var facing := Vector3(0,game.camera.basis.z.y,game.camera.basis.z.z).normalized()
				for x in [-0.6,0.0,0.6]:
					for theta in [-1.1,0.0,1.1]:
						var local := Vector3(x,1.99,0)+facing.rotated(Vector3.RIGHT,theta)*1.45
						var p: Vector2 = game.screen_point(dock.to_global(local))
						assert(game.on_paddle(p))
						assert(absf(game.paddle_angle(p)-theta)<0.0001)
	game.yaw = pose.x
	game.pitch = pose.y
	game.zoom = pose.z
	game.update_camera()

# Exercise _input as well as the cylinder projection. The gear pair or
# winding ring must never claim the colored start of a suggested pull.
func check_pickups(dock: Node3D):
	var focus: Vector3 = game.focus
	var pose := Vector3(game.yaw,game.pitch,game.zoom)
	game.focus = dock.to_global(game.PADDLE_CENTER)
	var shown := 0
	var peak_jump := 0.0
	var blocked := 0
	var missed := 0
	for heading in 36:
		for tilt in [0.28,0.48,0.72,0.92,1.21,1.4]:
			for size in [7.0,12.0,18.0,26.0]:
				game.yaw = heading*PI/18
				game.pitch = tilt
				game.zoom = size
				game.update_camera()
				if not game.paddle_ready(): continue
				var path: PackedVector2Array = game.hud.paddle_path()
				if path.is_empty():
					blocked += 1
					continue
				shown += 1
				for i in 9:
					var offset := Vector2.ZERO if not i else Vector2.from_angle(i*PI/4)
					var p: Vector2 = path[0]+offset*5
					button(p,true)
					if not i and game.pulling_paddle:
						var jump := path[-1].distance_to(game.hud.paddle_path()[-1])
						peak_jump = maxf(peak_jump,jump)
					if not game.pulling_paddle or game.hud.target(p)!="rim":
						missed += 1
						if missed<5: print("Miss ",heading," ",tilt," ",size," ",offset," ",game.hud.target(p))
					game.abort_drag()
	game.focus = focus
	game.yaw = pose.x
	game.pitch = pose.y
	game.zoom = pose.z
	game.update_camera()
	print("Paddle | peak target shift ",peak_jump," px")
	assert(peak_jump<0.01)
	print("Paddle views ",shown," clear, ",blocked," blocked, ",missed," misses")
	assert(shown>=750 and missed==0)

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	if film:
		assert(DisplayServer.get_name()!="headless")
		DirAccess.make_dir_recursive_absolute(film)
		cursor = preload("res://tests/pointer.gd").new()
		game.hud.add_child(cursor)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,3,0,0]
	s.couplings = [1,1,1,0,0]
	s.brass = 12000
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(3)
	settle()
	var map = game.island.districts
	var dock = map.docks[3]
	var rotor = dock.find_child("Paddles",true,false)
	var line = map.lines[3]
	# Keep the full winding annulus and both selectors in the input area.
	var center: Vector2 = game.screen_point(line.origin+Vector3.UP*line.GRIP_Y)
	for i in 32:
		var angle := TAU*i/32
		var p: Vector2 = center+Vector2(cos(angle),sin(angle)*game.view_sine)*0.73*800/game.zoom
		assert(p.y>105 and p.y<705 and game.on_key(p))
	for port in line.ports:
		var y: float = game.screen_point(port).y
		assert(y>125 and y<685)
	drag(line.origin,line.ports[0])
	assert(s.jobs.has(6) and not game.paddle_ready())
	# With enough brass on arrival the motor is already turning.
	# Catch the rim, then let it finish the journal bases.
	assert(game.rim_ready() and s.couplings[2]==1)
	button(point(2.8),true)
	for n in range(1,25):
		game._process(1./60)
		move(point(2.8+n*.025))
	assert(s.couplings[2]==0 and s.progress(6)>0.01)
	button(point(3.4),false)
	assert(s.couplings[2]==1 and not s.jobs[6].has("return_slot"))
	for i in 600:
		game._process(1.0/24)
		if s.paddle_remaining()>0: break
	print("Grip at ",s.progress(6)," yaw ",game.yaw," pitch ",game.pitch)
	assert(game.paddle_ready())
	check_views(dock)
	check_pickups(dock)
	var a: Vector2 = game.paddle_mark(-0.83)
	var b: Vector2 = game.paddle_mark(0.83)
	print("Pull from ",a," to ",b)
	# When the player opens the clutch deliberately, letting go must
	# leave it open. Reversing should leave even an engaged pair alone.
	button(a,true)
	move(game.paddle_mark(-1.1))
	button(game.paddle_mark(-1.1),false)
	assert(s.couplings[2]==1)
	assert(s.uncouple(3))
	button(a,true)
	move(game.paddle_mark(-0.78))
	button(game.paddle_mark(-0.78),false)
	assert(s.couplings[2]==0 and not s.jobs[6].has("return_slot"))
	assert(s.fit(3,1))
	if film: open_trace(dock)
	for i in 16: await sample(a,false)
	for j in 4:
		if not game.paddle_ready(): break
		assert(game.on_paddle(a))
		button(a,true)
		assert(game.pulling_paddle)
		var initial: float = s.shafts[2]
		var stop: float = s.paddle_remaining()
		var facing := Vector3(0,game.camera.basis.z.y,game.camera.basis.z.z).normalized()
		var grip: Vector3 = rotor.to_local(dock.to_global(Vector3.UP*1.99+facing.rotated(Vector3.RIGHT,-0.83)*1.45))
		for i in range(1,25):
			var angle := 1.66*i/24.0
			var p: Vector2 = game.paddle_mark(angle-0.83)
			move(p)
			if not game.paddle_ready():
				assert(is_equal_approx(s.progress(6),s.PADDLE_STOP) and s.couplings[2]==1)
				break
			await sample(p,true)
			assert(game.paddle_slip<0.0001)
			assert(absf(s.shafts[2]-initial-2*angle)<0.0001)
			assert(s.couplings[2]==0)
			assert(game.screen_point(rotor.to_global(grip)).distance_to(p)<0.01)
		if stop>3.32:
			var held: float = s.shafts[2]
			move(game.paddle_mark(0))
			move(b)
			assert(is_equal_approx(held,s.shafts[2]))
		button(b,false)
		assert(s.couplings[2]==1)
		for i in 12: await sample(b.lerp(a,smoothstep(0,11,i)),false)
	assert(not game.paddle_ready() and s.progress(6)>s.PADDLE_STOP)
	assert(s.pull_paddle(TAU)==0)
	if film: trace.close()
	# The wheel can't drive the sliding gears while they're being cast.
	for tick in 480:
		if game.paddle_ready(): break
		game._process(1.0/24)
	assert(game.paddle_ready() and s.sliding_pinions() and s.progress(6)<0.71)
	button(a,true)
	var before: float = s.shafts[2]
	move(b)
	var clipped: float = s.shafts[2]
	assert(game.paddle_slip>1.5)
	assert(clipped>before and clipped-before<=0.28+1e-6)
	game._process(1.0/24)
	move(a)
	move(b)
	button(b,false)
	assert(game.paddle_slip==0)
	assert(s.shafts[2]==clipped and s.couplings[2]==1)
	var contact := false
	for stroke in 3:
		if not game.paddle_ready(): break
		button(a,true)
		assert(game.pulling_paddle)
		for i in range(1,25):
			game._process(1.0/24)
			move(game.paddle_mark(-0.83+1.66*i/24))
			if s.progress(6)>=s.PINION_CONTACT and not s.couplings[2]: contact = true
			if not game.paddle_ready(): break
		button(b,false)
		assert(s.couplings[2]==1)
	assert(contact and is_equal_approx(s.progress(6),s.COUPLING_STOP))
	assert(not game.pulling_paddle and s.pull_paddle(1)==0)
	if not film: check_guides(dock)
	game._process(30)
	assert(s.complete(3))
	print("PASS: paddle projection, 2:1 back-drive, reversal lock, release and stop")
	quit()

func check_guides(dock: Node3D):
	var s = game.state
	var old := Vector3(game.yaw,game.pitch,game.zoom)
	var focus: Vector3 = game.focus
	var left: float = s.jobs[6].left
	var shaft: float = s.shafts[2]
	var turns: Array = s.turns[2].duplicate()
	check_approach()
	game.focus = dock.to_global(game.PADDLE_CENTER)
	var count := 0
	var missed := 0
	var jump := 0.0
	var shortest := INF
	for size in [7.0,12.0,18.0,26.0]:
		game.zoom = size
		for heading in [0.0,0.45,1.45]:
			game.yaw = heading
			game.pitch = 0.86
			game.update_camera()
			for scale in [1,2]:
				for hz in [30,60,120]:
					for phase in [0.25,0.70]:
						s.jobs[6].left = s.jobs[6].angle*(1.0-phase)
						game._process(0)
						for stroke in (4 if phase==0.25 else 2):
							if not game.paddle_ready(): break
							game.refill_rim(1.0/hz)
							var path: PackedVector2Array = game.hud.paddle_path()
							assert(not path.is_empty())
							var p: Vector2 = (path[0]*scale).round()/scale
							button(p,true)
							assert(game.pulling_paddle)
							var end: Vector2 = game.hud.paddle_path()[-1]
							shortest = minf(shortest,p.distance_to(end))
							jump = maxf(jump,end.distance_to(path[-1]))
							var a: float = game.blade_start
							var span: float = game.paddle_angle(end)-a
							var steps := maxi(1,ceili(span*hz/1.5))
							for i in range(1,steps+1):
								var point: Vector2 = game.paddle_mark(a+span*i/steps)+game.blade_offset
								p = (point*scale).round()/scale
								move(p)
								if not game.pulling_paddle: break
								game.refill_rim(1.0/hz)
							button(p,false)
							assert(s.couplings[2]==1)
						count += 1
						var stop: float = s.PADDLE_STOP if phase==0.25 else s.COUPLING_STOP
						if game.paddle_ready() or not is_equal_approx(s.progress(6),stop): missed += 1
	print("Coupling | ",count," attempts, ",missed," missed, target shift ",jump," px, shortest ",shortest," px")
	game.focus = focus
	game.yaw = old.x
	game.pitch = old.y
	game.zoom = old.z
	game.update_camera()
	s.jobs[6].left = left
	s.shafts[2] = shaft
	s.turns[2] = turns
	assert(count==144 and not missed and jump<1 and shortest>50)

# Wait before dragging, then let the motor complete each stage at 60 Hz.
# A change in the number of strokes must not displace the pickup.
func check_approach():
	var s = game.state
	var peak := Vector2.ZERO
	var drift := 0.0
	for phase in [0.25,0.70]:
		s.jobs[6].left = s.jobs[6].angle*(1-phase)
		game._process(0)
		var path: PackedVector2Array = game.hud.paddle_path()
		var p := path[0]
		for slot in [0,2,1]:
			if slot: assert(s.fit(3,slot))
			else: assert(s.uncouple(3))
			button(p,true)
			assert(game.pulling_paddle)
			var prior: float = s.shafts[2]
			for i in 15: game._process(1.0/60)
			drift = maxf(drift,absf(s.shafts[2]-prior))
			assert(s.couplings[2]==0 and s.jobs[6].get("return_slot",0)==slot)
			if slot==2: game.abort_drag()
			else: button(p,false)
			assert(s.couplings[2]==slot and not s.jobs[6].has("return_slot"))
		for i in 2400:
			game._process(1.0/60)
			if not game.paddle_ready(): break
			var next: PackedVector2Array = game.hud.paddle_path()
			assert(not next.is_empty())
			peak.x = maxf(peak.x,path[0].distance_to(next[0]))
			peak.y = maxf(peak.y,path[-1].distance_to(next[-1]))
			path = next
		assert(not game.paddle_ready())
	print("Approach | peak pickup and goal step ",peak," px, shaft drift during grip ",drift," rad")
	assert(drift==0 and peak.x<0.001 and peak.y<1.0)
