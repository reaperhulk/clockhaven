extends "res://tests/bench.gd"
## Replay the Floodgate stroke and its powered return.
## The CSV records shaft travel, measured shuttle position and pointer.
var trace: FileAccess
var shuttle: Node3D
var cursor
var n := 0

func frame(p: Vector2, down := false):
	game.hud.mouse = p
	cursor.show_at(p,down)
	game._process(1.0/24)
	var center: Vector2 = game.screen_point(shuttle.to_global(Vector3.UP*0.248))
	trace.store_csv_line([n,center.x,center.y,game.state.shafts[2],game.state.progress(6),p.x,p.y,down])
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
	s.projects = [3,3,0,0,0]
	s.muted = true
	s.brass = s.PROJECT_COSTS[2][0]
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.fly_to(3)
	settle()
	game._process(0.01)
	var dock = game.island.districts.docks[3]
	game.automatic = false
	game.zoom = 7.8
	game.pitch = 0.9
	game.focus = dock.to_global(Vector3.UP*0.28)
	game.update_camera()
	DirAccess.make_dir_recursive_absolute(output)
	trace = FileAccess.open(output.path_join("gate.csv"),FileAccess.WRITE)
	trace.store_csv_line(["frame","x","y","shaft","progress","pointer_x","pointer_y","down"])
	cursor = preload("res://tests/pointer.gd").new()
	game.hud.add_child(cursor)
	shuttle = dock.find_child("Sluice",true,false)
	assert(s.invest(3,0))
	while s.progress(6)<0.18: game._process(1.0/24)
	var p := Vector2(930,490)
	while s.progress(6)<0.27:
		p = p.lerp(game.gate_mark(maxf(0.25,s.progress(6))),0.12)
		await frame(p)
	p = game.gate_mark(s.progress(6))
	button(p,true)
	assert(game.gate_start>=0)
	var pickup: float = game.gate_start
	for j in 62:
		var travel := lerpf(pickup,s.GATE_STOP+.01,j/61.0)
		if j in range(19,31): travel -= 0.055*sin(PI*(j-19)/12)
		p = game.gate_mark(travel)
		move(p)
		await frame(p,true)
	button(p,false)
	assert(s.progress(6)>=s.GATE_STOP-1e-8 and s.couplings[2]==1)
	for j in 36:
		p = p.lerp(Vector2(967,517),0.16)
		await frame(p)
	trace.close()
	print("PASS: floodgate replay, frames ",n)
	quit()
