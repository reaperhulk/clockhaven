extends "res://tests/bench.gd"
## Track the Brassworks pinion from pointer contact to motor takeover.
var pointer := Vector2.ZERO
var down := false

func paint():
	var cursor = game.hud.get_node("Pointer")
	cursor.draw_circle(pointer,12,Color("092338cd"),true,-1,true)
	cursor.draw_circle(pointer,10,Color.WHITE,false,2,true)
	cursor.draw_circle(pointer,6,Color("ffcf78") if down else Color("607989"),true,-1,true)

func run():
	var replay := "--replay" in OS.get_cmdline_user_args()
	if not output or (not replay and DisplayServer.get_name()=="headless"):
		printerr("Set CAPTURE_DIR and use a display or replay with -- --replay.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [2,0,0,0]
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.automatic = false
	game.pitch = 0.82
	game.zoom = 7.5
	game.focus = Vector3(1.4,0.45,0.5)
	game.yaw = 0
	game.update_camera()
	s.brass = 32.6
	var cursor := Control.new()
	cursor.name = "Pointer"
	game.hud.add_child(cursor)
	cursor.draw.connect(paint)
	var src: Vector2 = game.screen_point(game.bench_source())
	var dest: Vector2 = game.screen_point(game.mount_point(1))
	var peak := 0.0
	var powered := 0
	var stop: float = s.seat_limit(1)
	var funded_at: float = s.output_angle+(s.cost(1)-s.brass)*TAU/s.yield_per_turn()
	for i in 108:
		pointer = src.lerp(dest,smoothstep(2,16,i))
		if i>16: pointer = dest.lerp(at(1,0),smoothstep(16,23,i))
		if i>=23: pointer = at(1,2.1*smoothstep(23,47,i))
		if i>48: pointer = pointer.lerp(Vector2(1080,620),smoothstep(48,60,i))
		if i in [2,23]:
			down = true
			button(pointer,true)
		if down: move(pointer)
		if i in [16,48]:
			button(pointer,false)
			down = false
		game._process(1.0/24)
		var file := output.path_join("%03d.jpg"%i)
		if not replay:
			game.hud.queue_redraw()
			cursor.queue_redraw()
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(file,0.98)==OK)
		# Approach crosses the enamel before the mouse goes down. Later
		# the bearing descends beneath the plate and hides the marker.
		if i<23: continue
		var center: Vector3 = game.island.mounts[1][1].global_position
		center.y += game.island.SOCKET_FACE-game.island.SEATED_Y
		if not game.island.mounts[1][0].visible: continue
		if s.jobs.has(1):
			var base := game.island.sites[1].get_node("Plinth") as Node3D
			if center.y<base.position.y*2+0.025: continue
		var image := Image.load_from_file(file)
		if not image:
			quit(1)
			return
		var angle := preload("res://tests/motion.gd").enamel_angle(game,image,center,0.23,0.35)
		var expected := minf(stop,2.1*smoothstep(23,47,i))
		if s.output_angle>funded_at:
			expected += s.output_angle-funded_at
			powered += 1
		var error := absf(rad_to_deg(angle_difference(angle,expected)))
		if not is_finite(error) or error>4:
			printerr("Frame ",i," | workshop index error ",error)
			quit(1)
			return
		peak = maxf(peak,error)
	if powered<5:
		printerr("Insufficient visible motor travel")
		quit(1)
		return
	print("PASS: hand fitting and motor engagement, peak error ",peak," degrees over ",powered," powered samples and the hand stroke")
	quit()
