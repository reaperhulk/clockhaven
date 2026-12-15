extends SceneTree
## Repeatable lighting comparisons. Lock pose, sun, camera and gear phase.
const Bench = preload("res://benchmark.gd")
var game
const Library = preload("res://wheel_library.gd")
var folder := OS.get_environment("CAPTURE_DIR")

func _initialize():
	call_deferred("run")

func plate(name: String):
	game.update_camera()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	assert(frame.save_png(folder.path_join(name+".png"))==OK)
	if OS.get_cmdline_user_args() and not "--quick" in OS.get_cmdline_user_args():
		var samples := PackedFloat64Array()
		for i in 12:
			var start := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			samples.append((Time.get_ticks_usec()-start)/1000.0)
		samples.sort()
		print(name," median render ",samples[6]," ms")
	print(name," ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," draws")

func run():
	DirAccess.make_dir_recursive_absolute(folder)
	if OS.get_cmdline_user_args(): Library.mode = Library.Mode[OS.get_cmdline_user_args()[0]]
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game.hud.hide()
	game.state.muted = true
	game._process(0.1)
	await plate("starter")
	game.state.levels = [3,2,0,0]
	game.island.populate(game.state)
	game._process(3)
	game.automatic = false
	game.focus = game.state.PLOTS[1]+Vector3.UP*1.6
	game.pitch = 0.72
	game.yaw = -0.22
	game.zoom = 6.1
	await plate("works")
	game.focus = Vector3(0,0.5,3)
	game.pitch = 1.02
	game.yaw = 0.12
	game.zoom = 3.8
	await plate("teeth")
	game.act("home")
	Bench.prepare_stage(game,"construction")
	Bench.prepare_stage(game,"complete")
	game.act("home")
	game._process(4)
	await plate("kingdom")
	game.fly_to(5)
	game.flight.custom_step(3)
	game._process(0)
	await plate("sun")
	Bench.prepare_stage(game,"northreach")
	await plate("north")
	if "--north" in OS.get_cmdline_user_args():
		var map = game.north
		game.stop_flight()
		game.automatic = false
		for i in [2,4,6,8,9]:
			var site: Dictionary = map.sites[i]
			game.focus = site.works.root.global_position+Vector3.UP*1.1
			game.zoom = 6.3
			game.pitch = 0.55
			game.yaw = site.works.angle+0.23
			game._process(0.21)
			await plate("hall-"+map.N.NAMES[i])
			game.focus = site.tower.global_position+Vector3.UP*site.height*0.6
			game.zoom = site.height+4.0
			game._process(0.21)
			await plate("tower-"+map.N.NAMES[i])
	print("PASS: gallery")
	quit()
