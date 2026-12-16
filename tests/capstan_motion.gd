extends "res://tests/bench.gd"
## Replay a reversal and a handoff between the two Tideforge winches.
## The CSV records the shaft and bearing center, not the projected handle.
var trace: FileAccess
var cursor
var n := 0

func frame(p: Vector2, down := false):
	game.hud.mouse = p
	cursor.show_at(p,down)
	game._process(1.0/24)
	var center: Vector2 = game.screen_point(game.island.districts.docks[3].to_global(Vector3(0,0.88,1.64)))
	trace.store_csv_line([n,center.x,center.y,game.dial_radius(),sin(game.pitch),game.yaw,game.state.shafts[2]])
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg(output.path_join("%03d.jpg"%n),0.98)==OK)
	n += 1

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.levels = [4,3,3,1]
	s.projects = [3,3,1,0,0]
	s.couplings[2] = 1
	s.muted = true
	s.brass = s.PROJECT_COSTS[2][1]
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.fly_to(3)
	settle()
	game._process(0.01)
	var dock = game.island.districts.docks[3]
	game.automatic = false
	game.zoom = 6.6
	game.pitch = 1.04
	game.focus = dock.to_global(Vector3.UP*0.92)
	game.update_camera()
	DirAccess.make_dir_recursive_absolute(output)
	trace = FileAccess.open(output.path_join("lift.csv"),FileAccess.WRITE)
	trace.store_csv_line(["frame","x","y","radius","squash","yaw","shaft"])
	cursor = preload("res://tests/pointer.gd").new()
	game.hud.add_child(cursor)
	assert(s.invest(3,1))
	# Only skip the approach. Advance the real shaft until the train seats.
	while s.progress(6)<0.19: game._process(1.0/24)
	var p := Vector2(912,546)
	for j in 44:
		p = p.lerp(game.dial_mark(0,1),smoothstep(21,43,j))
		await frame(p)
	for row in [1,-1]:
		p = game.dial_mark(0,row)
		button(p.round(),true)
		assert(game.crank_row==row and game.turning_dial)
		for j in (36 if row==1 else 140):
			var delta := 0.043
			if row==1 and j>=21 and j<26: delta = -0.043
			p = game.dial_mark(delta) if j==0 else game.dial_center()+(game.dial_vector(p).rotated(delta)*Vector2(1,sin(game.pitch)))
			move(p.round())
			await frame(p.round(),true)
			if not s.dial_remaining(3): break
		button(p.round(),false)
		assert(not game.crank_row and s.couplings[2]==1)
		print("row ",row," angle ",s.shafts[2]," progress ",s.progress(6)," frame ",n)
		for j in 20:
			p = p.lerp(game.dial_mark(0,-1) if row==1 else Vector2(1000,480),smoothstep(0,19,j))
			await frame(p)
	assert(s.progress(6)>s.TOWER_STOP)
	assert(n<256)
	while n<256: await frame(p)
	trace.close()
	print("PASS: two cranks, frame ",n)
	quit()
