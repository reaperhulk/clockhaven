extends "res://tests/north_input.gd"
# Bound the swept solid from the actual castings, including both LODs
# of the gear at the upper stop of its clutch. A triangle's horizontal
# radius cannot exceed its most distant vertex during a full turn.
func check_index(work):
	var rim := 0.
	var high := 0.
	for mesh in work.meshes:
		for p in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			rim = maxf(rim,Vector2(p.x,p.z).length())
			high = maxf(high,p.y+N.PARK)
	var tops := PackedFloat32Array()
	tops.resize(work.POSTS)
	for part in work.rotor.find_children("*","MeshInstance3D",true,false):
		if part==work.wheel: continue
		var pose: Transform3D = work.rotor.global_transform.affine_inverse()*part.global_transform
		for v in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var p: Vector3 = pose*v
			if Vector2(p.x,p.z).length()<2.2: continue
			assert(absf(Vector2(p.x,p.z).length()-work.PIN_RADIUS)<.08)
			var j := posmod(roundi(atan2(p.x,p.z)/work.PITCH),work.POSTS)
			assert(absf(angle_difference(atan2(p.x,p.z),j*work.PITCH))<.021)
			tops[j] = maxf(tops[j],p.y)
	for j in work.POSTS: assert(absf(tops[j]-(.42 if j%3 else .58))<.001)
	var gap := INF
	var side := INF
	var head := false
	for part in work.frame.find_children("*","MeshInstance3D",true,false):
		var pose: Transform3D = work.frame.global_transform.affine_inverse()*part.global_transform
		var faces: PackedVector3Array = part.mesh.get_faces()
		for k in range(0,faces.size(),3):
			var box := AABB(pose*faces[k],Vector3.ZERO)
			for j in 3:
				var p := pose*faces[k+j]
				if p.distance_to(work.READER)<.001: head = true
				box = box.expand(p)
			if box.end.y<-.15 or box.end.x<2.2: continue
			if box.position.x<=rim:
				gap = minf(gap,box.position.y-maxf(tops[0],high))
			else: side = minf(side,box.position.x-rim)
	assert(head and gap>.09 and side>.09 and is_finite(gap) and is_finite(side))
	print("Crown index | ",work.POSTS," pins | overhead ",gap," | radial ",side)

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	map = game.north
	const Bench = preload("res://benchmark.gd")
	Bench.prepare_stage(game,"complete")
	Bench.prepare_stage(game,"northreach")
	var chart = map.chart
	s.rewinds = 0
	s.brass = 200000
	settle()
	await capture("unlock")
	var crown: Vector2 = map.site_tag(game,9).get_center()
	pull(crown,crown)
	settle()
	assert(chart.visible(map,s))
	await capture("atlas")
	for i in 4:
		var town: int = chart.ROUTES[i]
		var pos: Vector2 = chart.slot(i).get_center()
		var funds: float = s.brass
		pull(pos,pos+Vector2(30,0))
		assert(chart.visible(map,s))
		pull(pos,pos)
		assert(map.following and map.selected==town and s.brass==funds)
		settle()
		assert(map.freight_neighbor(s)==9)
		await capture("cable%d"%town)
		funds = s.brass
		pull(map.freight_point(game,town,false),map.freight_point(game,town,true))
		assert(s.freight.has(town) and s.brass==funds-map.sites[town].tram.fare())
		var sign: Vector2 = map.freight_sign(game,9).get_center()
		pull(sign,sign)
		settle()
		assert(chart.visible(map,s) and chart.chosen==i)
		if i==3:
			await capture("shipping")
			click(pos,true,false)
			assert(chart.pressed_slot==i)
			game._process(40)
			click(pos,false,false)
			assert(chart.visible(map,s) and chart.pressed_slot<0)
	assert(s.deliveries()==4 and chart.active(s)==3)
	await capture("choice")
	for i in [2,1,0,3]:
		var pos: Vector2 = chart.slot(i).get_center()
		pull(pos,pos)
		assert(chart.active(s)==i)
	var work = map.sites[9].works
	check_index(work)
	print("Globe at ",chart.globe(game))
	await capture("begin")
	click(chart.globe(game),true,false)
	key(KEY_F1)
	assert(game.controls_open and chart.held<0)
	await capture("controls")
	key(KEY_ESCAPE)
	assert(not game.controls_open)
	var completed := 0
	for i in [3,0,1,2]:
		assert(chart.active(s)==i)
		var source: Vector2 = chart.globe(game)
		var path: Array = chart.PATHS[i]
		pull(source,path[0])
		assert(chart.held==-1 and chart.lit(s,i)==0)
		click(source,true,false)
		assert(chart.held==i)
		for j in 6:
			var motion := InputEventMouseMotion.new()
			motion.position = path[j]+Vector2(-4,7)
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			game._input(motion)
			game._process(.06)
			assert(chart.count==j+1)
			if j==2 and i==0: await capture("partial")
		await capture("trace%d"%i)
		click(path[-1],false,false)
		var trip: Dictionary = s.freight[chart.ROUTES[i]]
		assert(trip.has("first_star") and chart.held<0)
		var other: Vector2 = chart.slot((i+1)%4).get_center()
		assert(chart.slot_at(game,other)==-1)
		pull(other,other)
		assert(chart.active(s)==i)
		var paused = s.simulation_copy()
		paused.couplings[4] = 0
		paused.advance(120)
		assert(chart.lit(paused,i)==chart.lit(s,i))
		var offline = s.simulation_copy()
		offline.advance_offline(120)
		assert(chart.lit(offline,i)==6)
		if i==1:
			s.couplings[4] = 0
			var still: float = work.rotor_angle
			game._process(2.)
			assert(work.rotor_angle==still and chart.lit(s,i)==0)
			assert(chart.reading(s,0).contains("Press 1"))
			await capture("stopped")
			key(KEY_1)
			assert(s.couplings[4]==1)
			key(KEY_2)
			assert(s.couplings[4]==2)
		var seen := 0
		for frame in 600:
			if i==2 and seen==2 and s.couplings[4]==2: map.action(game,"reduction")
			var dt: float = 1./[60.,120.,30.,60.][i]
			var previous: float = work.rotor_angle
			game._process(dt)
			var lights: int = chart.lit(s,i)
			if lights==seen: continue
			assert(lights==seen+1)
			var error: float = fposmod(-work.rotor_angle,chart.POST)
			assert(error<=previous-work.rotor_angle+1e-6,"Pin off by "+str(error))
			assert(chart.observed==lights and chart.flash==1.)
			var contact: float = work.rotor_angle+error
			var pin := roundi((PI/2-contact)/chart.POST)
			var actual := Vector3.BACK.rotated(Vector3.UP,contact+pin*chart.POST)*float(work.PIN_RADIUS)
			assert(actual.distance_to(Vector3(work.READER.x,0,work.READER.z))<.0001)
			seen = lights
			if lights==3 and i==1: await capture("overdrive")
			if lights==3 and i==0:
				await capture("lighting")
				if OS.get_environment("CHART_TEST_SAVES"):
					assert(s.save_game()==OK)
					var restored = s.get_script().new()
					restored.restore(0)
					assert(chart.lit(restored,i)==3)
			if lights==6: break
		completed += 1
		assert(seen==6 and chart.complete(s)==completed)
		assert(chart.transfer==i and not chart.can_start(game,source))
		game._process(1.3)
		if completed==1:
			var star: Vector2 = chart.slot(i).get_center()
			pull(star,star)
			assert(game.hud.confirm and game.hud.next_star==i)
			await capture("preview")
			var gear: int = s.couplings[4]
			key(KEY_2)
			assert(s.couplings[4]==gear)
			key(KEY_ESCAPE)
			assert(not game.hud.confirm and chart.visible(map,s) and s.learned_charts==0)
			await capture("resume")
	await capture("complete")
	var flame: Vector2 = chart.slot(2).get_center()
	pull(flame,flame)
	assert(game.hud.confirm and game.hud.next_star==2)
	await capture("review")
	if output:
		var keep: Vector2 = game.hud.hits.no.get_center()
		pull(keep,keep)
	else: game.act("no")
	assert(not game.hud.confirm and chart.visible(map,s))
	key(KEY_ESCAPE)
	settle()
	await capture("map")
	map.selected = 9
	map.frame(game,true)
	settle()
	await capture("return")
	pull(flame,flame)
	await capture("confirm")
	var expected: float = s.permanent()+s.rewind_gain()
	if output:
		var yes: Vector2 = game.hud.hits.yes.get_center()
		click(yes-Vector2(112,0),true,false)
		click(yes-Vector2(108,0),false,false)
		assert(game.hud.confirm and game.rewinding==0)
		pull(yes,yes)
	else: game.act("yes")
	assert(game.rewinding>0 and map.browsing)
	for j in 18:
		game._process(.1)
		if game.rewinding>0 and game.rewinding<=game.REVEAL:
			assert(not map.visible and game.polar==0.)
			for stage in game.streets.dial: assert(stage==0.)
		if j in [4,7,9,10,11,12]: await capture("iris%d"%j)
	assert(not map.browsing and game.rewinding==0 and s.guide==2 and s.learned_charts==15)
	assert(is_equal_approx(s.permanent(),expected))
	await capture("era")
	assert(chart.complete(s)==0)
	print("PASS: polar constellations")
	quit()
