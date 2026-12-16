extends "res://tests/paddle.gd"
## Record the normal play camera, including the HUD, during hand engagement.
## Track the translating pitch circles independently of the rotor phases.
var faces := []
var dock: Node3D
var contact: float

func record(p: Vector2):
	game._process(1.0/24)
	cursor.show_at(p,game.pulling_paddle)
	await RenderingServer.frame_post_draw
	var s = game.state
	var row := PackedStringArray([frame,s.shafts[2],contact,int(game.pulling_paddle)])
	for gear in faces:
		var local := dock.to_local(gear.global_position)
		var radius := 0.72 if local.y>1.5 else 0.36
		var center := dock.to_global(local+Vector3.RIGHT*game.island.gear_height(radius)*0.5)
		var point: Vector2 = game.screen_point(center)
		var x: Vector2 = game.screen_point(center+Vector3.UP*radius)-point
		var z: Vector2 = game.screen_point(center+Vector3.BACK*radius)-point
		row.append_array(PackedStringArray([roundi(radius/0.03),point.x,point.y,x.x,x.y,z.x,z.y]))
	trace.store_csv_line(row)
	assert(root.get_texture().get_image().save_jpg(film.path_join("%03d.jpg"%frame),0.98)==OK)
	frame += 1

func run():
	assert(film and DisplayServer.get_name()!="headless")
	assert(DirAccess.make_dir_recursive_absolute(film)==OK)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	cursor = preload("res://tests/pointer.gd").new()
	game.hud.add_child(cursor)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,3,0,0]
	s.couplings = [1,1,1,0,0]
	s.brass = 12000
	game.island.populate(s)
	game.fly_to(3)
	settle()
	var map = game.island.districts
	dock = map.docks[3]
	var line = map.lines[3]
	drag(line.origin,line.ports[0])
	assert(s.jobs.has(6))
	for tick in 500:
		if s.progress(6)>=0.66: break
		game._process(0.1)
	assert(s.progress(6)<0.70)
	for gear in game.island.gears:
		if map.lifts[3][3][0].is_ancestor_of(gear[0]) and dock.to_local(gear[0].global_position).x>0:
			faces.append(gear[0])
	assert(faces.size()==2)
	contact = s.shafts[2]+s.jobs[6].left-s.jobs[6].angle*(1-s.PINION_CONTACT)
	trace = FileAccess.open(film.path_join("coupling.csv"),FileAccess.WRITE)
	var start: Vector2 = game.paddle_mark(-0.83)
	var end: Vector2 = game.paddle_mark(0.83)
	for i in 38:
		await record(start+Vector2(65,-32)*(1-smoothstep(0,37,i)))
	assert(game.paddle_ready())
	for stroke in 2:
		start = game.hud.paddle_path()[0]
		button(start,true)
		assert(game.pulling_paddle)
		end = game.hud.paddle_path()[-1]
		var marker: Vector2 = game.hud.paddle_contact()
		assert(marker.is_finite()==(stroke==1))
		var p := start
		for i in range(1,25):
			p = game.paddle_mark(game.blade_start+game.blade_span*i/24)+game.blade_offset
			move(p)
			await record(p)
			if not game.pulling_paddle: break
			assert(end.distance_to(game.hud.paddle_path()[-1])<0.01)
			if marker.is_finite():
				var current: Vector2 = game.hud.paddle_contact()
				if s.shafts[2]<contact: assert(current.distance_to(marker)<0.01)
				else: assert(not current.is_finite())
		button(p,false)
		var target: Vector2 = game.hud.paddle_path()[0] if stroke==0 else end+Vector2(-40,40)
		for i in 12: await record(p.lerp(target,smoothstep(0,11,i)))
	assert(s.progress(6)>0.9 and s.couplings[2]==1)
	for i in 18: await record(end+Vector2(-40,40))
	trace.close()
	print("PASS: coupling handoff recorded ",frame," frames")
	quit()
