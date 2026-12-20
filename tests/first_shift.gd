extends "res://tests/rim.gd"
var folder := OS.get_environment("CAPTURE_DIR")
var marker
var film := OS.get_environment("SHIFT_FILM")

func shot(id: String, p: Vector2):
	if not folder: return
	marker.show_at(p,game.placing)
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(folder.path_join(id+".png"))==OK)

func sample(index: int, p: Vector2):
	game._process(1./24.)
	if not film: return
	marker.show_at(p,game.placing)
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg(film.path_join("%03d.jpg"%index),.97)==OK)

func shift_key():
	var event := InputEventKey.new()
	event.keycode = KEY_X
	event.pressed = true
	game._input(event)

func straight_throws():
	var old := Vector3(game.zoom,game.pitch,game.yaw)
	var count := 0
	var enabled := 0
	for zoom in [6.5,8.1,14.,32.]:
		game.zoom = zoom
		for pitch in [.28,.55,.86,1.4]:
			game.pitch = pitch
			for bearing in 24:
				game.yaw = TAU*bearing/24
				game.update_camera()
				var source: Vector2 = game.screen_point(game.bench_source())
				var socket: Vector2 = game.screen_point(game.mount_point(0))
				var axes: Vector2 = game.placement_axes(0)+Vector2.ONE
				var wall: Vector2 = game.screen_point(game.state.PLOTS[0]+Vector3.UP*1.1)
				for grip in 8:
					game.start = source+Vector2.from_angle(grip*TAU/8)*(game.pickup_radius()-1)
					game.placing = true
					if game.fit_shift_radius()>0: enabled += 1
					for k in 16:
						game.pointer = game.start
						game.update_drag(socket+Vector2.from_angle(k*TAU/16)*axes)
						assert(not game.fit_shift)
						count += 1
						if not game.state.starting():
							game.pointer = game.start
							game.update_drag(wall+Vector2.from_angle(k*TAU/16)*game.bearing_radius())
							assert(not game.fit_shift)
							count += 1
					game.abort_drag()
	assert(enabled>0 and enabled<3072)
	print("Straight throws ",count," | optional hub available on ",enabled," / 3072 grips")
	game.zoom = old.x
	game.pitch = old.y
	game.yaw = old.z
	game.update_camera()

func check_drive(i: int):
	var pair: Array = game.island.pairs[i]
	var s = game.state
	var teeth: Vector2i = s.PAIRS[i]
	for frame in 24:
		var motor: float = s.input_angle
		var output: float = s.output_angle
		var driver: float = pair[1].rotation.y
		var driven: float = pair[2].rotation.y
		var prior: float = s.speed
		game._process(1./120.)
		var step := angle_difference(driver,pair[1].rotation.y)
		var reverse := angle_difference(driven,pair[2].rotation.y)
		assert(step>0. and reverse<0.)
		assert(absf(step-(s.input_angle-motor))<.00001)
		assert(absf(reverse+s.output_angle-output)<.00001)
		assert(absf(step*teeth.x+reverse*teeth.y)<.0001)
		assert(absf(step*120.-(prior+s.speed)*.5)<.001)

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	if folder or film:
		if folder: DirAccess.make_dir_recursive_absolute(folder)
		if film: DirAccess.make_dir_recursive_absolute(film)
		marker = preload("res://tests/pointer.gd").new()
		game.hud.add_child(marker)
	var s = game.state
	s.muted = true
	game._process(0)
	for i in 6: game.act("wind")
	game._process(1.)
	straight_throws()
	var start: Vector2 = game.screen_point(game.bench_source())
	var end: Vector2 = game.screen_point(game.mount_point(0))
	var hub: Vector2 = game.fit_hub()
	button(start,true)
	print("Starter shift | ",start," via ",hub," to ",end," radius ",game.fit_shift_radius())
	assert(game.placing and game.fit_shift_radius()>15)
	await shot("pickup",start)
	move(hub)
	assert(game.fit_shift and not s.drive)
	assert(game.screen_point(game.island.loose.global_position).distance_to(hub)<1.)
	await shot("shift",hub)
	move(end)
	await shot("seat",end)
	shift_key()
	assert(not game.fit_shift and not s.drive and game.placing)
	shift_key()
	button(start,false)
	assert(not s.drive and not game.fit_shift and s.brass==12 and game.shifts==0)
	# A coalesced move needs no sample inside the target.
	button(start,true)
	move(start.lerp(hub,.65))
	move(hub.lerp(start,-.35))
	assert(game.fit_shift)
	button(hub,false)
	assert(not s.drive and s.starting() and game.shifts==0)
	button(start,true)
	assert(game.hud.timer<=0)
	var previous := start
	var peak := 0.
	var base: float = .8*game.island.gear_height(.46)
	var shaft: Vector3 = game.island.pairs[0][1].global_position
	for i in 70:
		var p := start.lerp(hub,smoothstep(10,32,i)).lerp(end,smoothstep(42,65,i))
		move(p)
		var pos: Vector3 = game.island.loose.position
		var center: Vector2 = game.screen_point(pos)
		if (pos-shaft).slide(Vector3.UP).length()<.73: assert(pos.y-base>.865)
		if i<51: assert(center.distance_to(previous)<22.)
		peak = maxf(peak,center.distance_to(previous))
		previous = center
		if pos.y-base<.375:
			assert(minf((pos-game.island.START_SPARE).slide(Vector3.UP).length(),(pos-game.island.START_SOCKET).slide(Vector3.UP).length())<.0001)
		await sample(i,p)
	print("Lifted gear | peak frame travel ",peak)
	assert(peak<28.)
	button(end,false)
	assert(s.drive and s.jobs.has(0) and game.shifts==1 and s.brass==0)
	for i in range(70,94): await sample(i,end.lerp(Vector2(311,599),smoothstep(70,90,i)))
	assert(game.island.engaged==1)
	await shot("lift",end)
	if folder:
		assert(game.hud.workshop_area.has_area())
		assert(is_equal_approx(s.lift_rpm(0),2.*s.speed*60./TAU))
		for rect in game.hud.controls: assert(not game.hud.workshop_area.intersects(rect))
	for i in 540:
		game._process(1./60.)
		if s.levels[0]: break
	game._process(.1)
	assert(s.levels[0]==1)
	straight_throws()
	start = game.screen_point(game.bench_source())
	end = game.screen_point(game.mount_point(0))
	hub = game.fit_hub()
	button(start,true)
	print("Roof shift | ",start," via ",hub," to ",end," radius ",game.fit_shift_radius())
	assert(game.fit_shift_radius()>14.)
	await shot("roof",start)
	move(hub)
	assert(game.fit_shift and s.drive)
	button(hub,false)
	assert(s.drive and s.planned_job()<0 and game.shifts==1)
	button(start,true)
	assert(game.hud.timer<=0)
	shift_key()
	assert(game.fit_shift and s.drive)
	shift_key()
	assert(not game.fit_shift and s.drive)
	button(start,false)
	button(start,true)
	move(hub)
	await shot("detour",hub)
	move(end)
	await shot("drop",end)
	assert(game.fit_shift and s.drive and s.planned_job()<0)
	button(end,false)
	assert(not s.drive and game.shifts==2 and s.workshop_order==0)
	game._process(.1)
	await shot("planned",end)
	if folder:
		game.act("inspect")
		for i in 2:
			game._process(.2)
			check_drive(i)
			var center: Vector2 = game.hud.selector_center()
			await shot("gearbox-%d"%i,center)
			assert(s.drive==bool(i) and game.hud.workshop_area.has_area())
			assert(not game.hud.workshop_area.intersects(game.hud.gearbox_bounds()))
			button(center,true)
			button(center,false)
	print("PASS: first shift")
	quit()
