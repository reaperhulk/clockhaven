extends "res://tests/bench.gd"
## Follow the moving lift through pointer reversal and the powered handoff.
## Measure the actual casting vertices in the moving bearing frame.
var strikes := 0

func struck():
	strikes += 1

func points(body: Node3D) -> PackedVector3Array:
	var unique := {}
	for child in body.get_children():
		if child is MeshInstance3D:
			for v in child.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				unique[child.transform*v] = true
	return PackedVector3Array(unique.keys())

func check_swing(city):
	var bell: Node3D = city.great_bell
	var ball: Node3D = city.clapper
	var shell := points(bell)
	var weight := points(ball)
	var pier := INF
	var floor_gap := INF
	var roof := INF
	var cavity := INF
	var hit := Vector3.ZERO
	for i in 201:
		var swing := (i-100)/100.0
		bell.rotation.x = city.BELL_ARC*swing
		ball.rotation.x = -city.CLAPPER_ARC*swing
		for v in shell:
			var p: Vector3 = bell.transform*v
			floor_gap = minf(floor_gap,p.y)
			pier = minf(pier,Vector2(absf(p.x),absf(p.z)).distance_to(Vector2.ONE*sqrt(0.5))-0.118)
			roof = minf(roof,1.6815-p.y)
		for v in weight:
			var p: Vector3 = ball.transform*v
			var d := -p.y
			floor_gap = minf(floor_gap,bell.position.y-p.length())
			if d>1.11 or d<0.24: continue
			var radius := 0.29
			for span in [[0.24,0.38,0.29,0.33],[0.38,0.76,0.33,0.40],[0.76,0.98,0.4,0.49],[0.98,1.11,0.49,0.591]]:
				if d>=span[0] and d<=span[1]:
					radius = remap(d,span[0],span[1],span[2],span[3])
			var theta := fposmod(atan2(p.x,p.z),TAU/32)-PI/32
			var delta := radius*cos(PI/32)-Vector2(p.x,p.z).length()*cos(theta)
			if delta<cavity:
				hit=p
				cavity=delta
	print("Floor ",floor_gap," column vertex ",pier," crown ",roof," clapper ",cavity," nearest ",hit)
	assert(floor_gap>0.07 and pier>0.05 and roof>0.05)
	# The clapper must actually reach the lip without breaking through.
	assert(cavity>=0 and cavity<0.00001)
	for hz in [12,30,60,120,144]:
		city.toll_age = 0
		strikes = 0
		for i in hz*4:
			city.toll(1.0/hz)
			assert(strikes==int(city.toll_age>=city.STRIKE))
		assert(is_zero_approx(bell.rotation.x) and is_zero_approx(ball.rotation.x))

func check_axle(city):
	# A pin baked into the shrinking bell would pull out of the bearings.
	city.raise_tower(1,1,0.49)
	var frame: Node3D = city.tiers[1]
	var bearing := [false,false]
	for point in points(frame):
		var v: Vector3 = point
		if absf(absf(v.x)-0.615)<0.0001 and absf(Vector2(v.y-1.56,v.z).length()-0.068)<0.0001:
			bearing[int(v.x>0)] = true
	assert(bearing==[true,true])
	var scale: Vector3 = city.great_bell.global_transform.basis.get_scale()
	assert(scale.is_equal_approx(Vector3.ONE*0.5))

func check_rewind(city):
	var seen := 0
	for pitch in [0.35,0.68,1.09]:
		game.pitch = pitch
		for yaw in range(-180,180,5):
			game.yaw = deg_to_rad(yaw)
			game.update_camera()
			var p: Vector2=game.screen_point(city.great_bell.global_position-Vector3.UP*0.7)
			if p.y<90 or p.y>710: continue
			var target=game.hud.world_hit(p)
			seen+=1
			assert(target=="rewind")
	assert(seen==216)

func check_short_pulls(s, city):
	var focus: Vector3 = game.focus
	var zoom: float = game.zoom
	var pitch: float = game.pitch
	var yaw: float = game.yaw
	var shortest := INF
	var count := 0
	for z in [8,14,20,32]:
		game.zoom = z
		for t in [0.35,0.68,1.09,1.4]:
			game.pitch = t
			for degrees in range(0,360,15):
				game.yaw = deg_to_rad(degrees)
				s.jobs[3].left = s.jobs[3].angle*0.5
				game._process(0)
				game.focus = city.yoke.global_position
				game.update_camera()
				var grip: Vector2 = game.screen_point(city.yoke.global_position)
				var stop: Vector2 = game.haul_point(1)
				shortest = minf(shortest,grip.y-stop.y)
				if grip.y-game.yoke_point(1).y>=34:
					assert(stop.distance_to(game.yoke_point(1))<0.001)
				button(grip,true)
				assert(game.hauling)
				var nudge := grip+Vector2.UP*4
				move(nudge)
				assert(game.haul_point(game.yoke_height()).distance_to(nudge)<0.001)
				assert(s.progress(3)>0.5 and s.progress(3)<0.507)
				move(grip)
				button(nudge,false)
				var pickup: Vector2 = game.screen_point(city.yoke.global_position)
				assert(game.haul_point(game.yoke_height()).distance_to(pickup)<0.001)
				button(pickup,true)
				assert(game.hauling)
				button(game.haul_point(1)+Vector2.UP,false)
				assert(is_equal_approx(s.progress(3),s.FRAME_END))
				count += 1
	assert(shortest>33 and count==384)
	print("Belfry | ",count," short pulls and regrips, shortest paid pull ",shortest," px")
	game.focus = focus
	game.zoom = zoom
	game.pitch = pitch
	game.yaw = yaw
	game.update_camera()

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [4,3,3,0]
	s.projects = [3,3,0,0,0]
	s.brass = s.cost(3)
	game.island.populate(s)
	game.act("home")
	game._process(2)
	assert(s.buy(3))
	game.island.populate(s,3)
	game.automatic = false
	var city = game.island
	check_axle(city)
	city.strike.connect(struck)
	assert(s.raise_yoke(1)==0)
	var count := 0
	for pitch in [0.35,0.68,1.09,1.4]:
		game.pitch = pitch
		for yaw in range(-180,180,5):
			game.yaw = deg_to_rad(yaw)
			game.update_camera()
			for prog in [0.401,0.475,0.545]:
				s.jobs[3].left = s.jobs[3].angle*(1-prog)
				game._process(0.001)
				var grip: Vector2 = game.yoke_point(game.yoke_height())
				var top: Vector2 = game.haul_point(1)
				assert(grip.y>105 and grip.y<705 and top.y>105)
				assert(grip.distance_to(game.screen_point(city.yoke.global_position))<0.001)
				count += 1
				var cash: float = s.brass
				var motor: float = s.output_angle
				button(grip,true)
				assert(game.hauling)
				var part := grip.lerp(top,0.53)
				move(part)
				assert(game.haul_point(game.yoke_height()).distance_to(part)<0.001)
				var actual: Vector2 = game.screen_point(city.yoke.global_position)
				assert(actual.distance_to(game.yoke_point(game.yoke_height()))<0.001)
				assert(actual.y>=part.y-0.001 and actual.y<grip.y)
				var before: float = s.progress(3)
				move(grip)
				move(part)
				assert(is_equal_approx(s.progress(3),before))
				button(top-Vector2(0,16),false)
				assert(is_equal_approx(s.progress(3),0.58) and not game.hauling)
				assert(cash==s.brass and motor==s.output_angle)
				assert(s.raise_yoke(1)==0)
	assert(count==864)
	check_short_pulls(s,city)
	# The motor can overtake a stationary hand. Replay of that stroke
	# must not earn the difference again, even across a save.
	s.jobs[3].left = s.jobs[3].angle*0.55
	game._process(0)
	var pickup: Vector2 = game.yoke_point(game.yoke_height())
	button(pickup,true)
	var halfway: Vector2 = game.haul_point(0.5)
	move(halfway)
	assert(is_equal_approx(s.progress(3),0.49))
	assert(s.raise_yoke(NAN)==0 and s.raise_yoke(INF)==0)
	game._process(0.3)
	var advanced: float = s.progress(3)
	assert(advanced>0.49)
	button(halfway,false)
	assert(s.progress(3)==advanced and not game.hauling)
	if OS.get_environment("BELL_TEST_SAVES"):
		assert(not FileAccess.file_exists(s.SAVE),"Use a fresh XDG_DATA_HOME for the save test")
		assert(s.save_game()==OK)
		var saved := State.new()
		saved.restore()
		assert(saved.progress(3)>=advanced and saved.raise_yoke(0.5)==0)
	game._process(80)
	assert(s.levels[3] and strikes==1)
	game.stop_flight()
	game.act("home")
	game._process(2)
	game.automatic = false
	s.levels = [5,5,5,1]
	s.projects = [3,3,4,4,4]
	city.populate(s)
	game.act("home")
	game._process(2)
	game.automatic = false
	check_swing(city)
	check_rewind(city)
	print("PASS: belfry | 864 lifts, 216 rewind picks, 201 clearance poses and 5 strike rates")
	quit()
