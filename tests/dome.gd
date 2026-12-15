extends "res://tests/rim.gd"
## A grip on a powered rim temporarily disengages its active pair. Use
## XDG_DATA_HOME=$(mktemp -d) to avoid touching a player's save file.
const State = preload("res://kingdom.gd")
const DT := 1.0/24
var film := OS.get_environment("DOME_FILM")
var cursor
var frame := 0
var roof: Node3D

func sample(p: Vector2, down: bool):
	game._process(DT)
	var phase: float = -game.state.shafts[1]/3.0
	assert(roof.basis.z.distance_to(Vector3.BACK.rotated(Vector3.UP,phase))<0.0001)
	if film:
		cursor.show_at(p,down)
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(film.path_join("%03d.jpg"%frame),0.96)==OK)
		frame += 1

func run():
	if FileAccess.file_exists(State.SAVE):
		printerr("Use a fresh XDG_DATA_HOME for this test.")
		quit(1)
		return
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var key_film := OS.get_environment("DOME_KEY_FILM")
	if film or key_film:
		assert(DisplayServer.get_name()!="headless")
		DirAccess.make_dir_recursive_absolute(key_film if key_film else film)
		cursor = preload("res://tests/pointer.gd").new()
		game.hud.add_child(cursor)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,0]
	s.projects = [3,1,0,0,0]
	s.couplings = [1,1,0,0,0]
	s.brass = 3290
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(2)
	settle()
	game._process(0.01)
	var line = game.island.districts.lines[2]
	drag(line.origin,line.ports[1])
	assert(s.couplings[1]==2 and not game.rim_ready())
	roof = game.find_child("Dome",true,false)
	var angle := -0.25
	for i in 500:
		if s.phase_index(5)==1: break
		if s.progress(5)>0.38: await sample(point(angle),false)
		else: game._process(DT)
	assert(game.rim_ready() and s.progress(5)<0.51)
	var dock: Node3D = game.island.districts.docks[2]
	var roof_pose := dock.global_transform.affine_inverse()*roof.global_transform
	assert(roof_pose.basis.x.length()>0.999)
	assert((roof_pose*(Vector3.UP*1.94)).y>0.095)
	var initial: float = s.stage_seconds(2,2)
	for i in 18: await sample(point(angle),false)
	button(point(angle),true)
	move(point(angle-0.12))
	assert(s.couplings[1]==2)
	button(point(angle-0.12),false)
	assert(s.couplings[1]==2)
	var start: float = s.shafts[1]
	var input: float = s.turns[1][1]
	button(point(angle),true)
	assert(game.turning_rim==2)
	for i in 22:
		angle += 0.084
		move(point(angle))
		await sample(point(angle),true)
		assert(s.couplings[1]==0 and s.jobs[5].return_slot==2)
		assert(is_equal_approx(s.shafts[1]-start,(i+1)*0.084))
		assert(is_equal_approx((s.turns[1][1]-input)*1.5,s.shafts[1]-start))
	var held: float = s.shafts[1]
	for i in 8:
		angle -= 0.084
		move(point(angle))
		await sample(point(angle),true)
		assert(s.shafts[1]==held)
	assert(s.save_game()==OK)
	var loaded := State.new()
	loaded.restore()
	assert(loaded.couplings[1]==2 and not loaded.jobs[5].has("return_slot"))
	assert(loaded.shafts[1]>=held-0.001)
	button(point(angle),false)
	assert(s.couplings[1]==2)
	for i in 12: await sample(point(lerpf(angle,-0.25,smoothstep(0,11,i))),false)
	assert(s.shafts[1]>held)
	# Regrip, then hold through the stop. The motor must take over
	# once at 75%, with no remaining hand travel or extra turn.
	angle = -0.25
	button(point(angle),true)
	for i in 60:
		angle += 0.084
		move(point(angle))
		if not game.rim_ready():
			assert(is_equal_approx(s.progress(5),0.75))
			break
		await sample(point(angle),true)
	assert(s.couplings[1]==2 and not game.rim_ready())
	var remaining: float = s.stage_seconds(2,2)
	for i in 18: await sample(point(angle),true)
	button(point(angle),false)
	assert(s.progress(5)>0.75 and not game.turning_rim)
	for i in 22: await sample(point(angle),false)
	if key_film: film = key_film
	for i in 1500:
		if game.dial_ready(): break
		if s.progress(5)>0.83: await sample(point(angle),false)
		else: game._process(DT)
	assert(game.dial_ready() and s.dome_drive(2))
	var tip: Vector3 = game.Districts.DOME_GRIP
	var base_yaw: float = game.yaw
	var base_pitch: float = game.pitch
	var saved: float = s.shafts[1]
	var eye := preload("res://orbit_pick.gd").new()
	var blocked := 0
	for sector in 12:
		s.shafts[1] = saved+sector*TAU/12
		game._process(0)
		for j in 24:
			game.yaw = j*TAU/24
			for tilt in [0.28,0.68,1.09,1.4]:
				game.pitch = tilt
				game.update_camera()
				var key := tip.rotated(Vector3.UP,game.dome_key())
				var point_on_roof: Vector2 = game.screen_point(roof.to_global(key))
				assert(point_on_roof.distance_to(game.dial_mark())<0.01,str([point_on_roof,game.dial_mark()]))
				eye.found = false
				var surface: Vector3 = roof.to_global((tip+Vector3.RIGHT*0.01).rotated(Vector3.UP,game.dome_key()))
				var hit := eye.pick(game.island,game.camera,game.screen_point(surface))
				if not eye.found or hit.distance_to(surface)>0.005: blocked += 1
				button(point_on_roof,true)
				assert(game.turning_dial and not game.turning_pinion and not s.couplings[1])
				button(point_on_roof,false)
				assert(s.couplings[1]==2)
	print("Dome grip | 1152 pickups, blocked ",blocked)
	assert(blocked==0)
	s.shafts[1] = saved
	game._process(0)
	game.yaw = base_yaw
	game.pitch = base_pitch
	game.update_camera()
	for i in 18: await sample(point(angle).lerp(game.dial_mark(),smoothstep(0,14,i)),false)
	var target: Vector2 = game.dial_mark(s.dial_remaining()/3)
	var pick: Vector2 = game.dial_mark()
	var shaft: float = s.shafts[1]
	button(pick,true)
	assert(game.turning_dial and not s.couplings[1])
	for i in 60:
		var delta := minf(0.035,s.dial_remaining()/3)
		pick = game.dial_mark(delta)
		var prior: float = s.shafts[1]
		move(pick)
		assert(absf(s.shafts[1]-prior-3*delta)<0.0001,str([delta,s.shafts[1]-prior]))
		if not game.dial_ready(): break
		await sample(pick,true)
		assert(target.distance_to(game.dial_mark(s.dial_remaining()/3))<0.01)
		var key := tip.rotated(Vector3.UP,game.dome_key())
		assert(pick.distance_to(game.screen_point(roof.to_global(key)))<0.01)
		if i==5:
			var hold: float = s.shafts[1]
			for j in 6:
				var back: Vector2 = game.dial_mark(-0.08)
				move(back)
				await sample(back,true)
			move(pick)
			assert(absf(hold-s.shafts[1])<0.0001)
	assert(is_equal_approx(s.progress(5),s.DOME_STOP) and s.couplings[1]==2)
	assert(not game.turning_dial and s.shafts[1]>shaft)
	button(pick,false)
	for i in 30: await sample(pick,false)
	game._process(remaining)
	assert(s.projects[1]==2)
	assert(roof.basis.z.distance_to(Vector3.BACK.rotated(Vector3.UP,-s.shafts[1]/3))<0.0001)
	print("PASS: Observatory | 3:1 roof | %.2f s to %.2f s | grip, reverse, restore, release, hand stop"%[initial,remaining])
	game.free()
	quit()
