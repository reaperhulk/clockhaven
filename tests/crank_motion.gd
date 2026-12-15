extends "res://tests/crank.gd"
## Follow the enamel tooth through a release, return stroke and restart.
## The cursor overlay records the pointer events sent to the game.
var pointer := Vector2.ZERO
var down := false

func paint():
	var cursor = game.hud.get_node("Pointer")
	cursor.draw_circle(pointer,12,Color("092338cd"),true,-1,true)
	cursor.draw_circle(pointer,10,Color.WHITE,false,2,true)
	cursor.draw_circle(pointer,6,Color("ffcf78") if down else Color("607989"),true,-1,true)

func run():
	var path := OS.get_environment("CAPTURE_DIR")
	var powered := "--powered" in OS.get_cmdline_user_args()
	var replay := "--replay" in OS.get_cmdline_user_args()
	if not path or (not replay and DisplayServer.get_name()=="headless"):
		printerr("Set CAPTURE_DIR and use a display to record or -- --replay with a recording.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(path)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game.state.muted = true
	if powered:
		game.state.levels = [1,0,0,0]
		game.island.populate(game.state)
		game.act("home")
		game._process(4)
		game.automatic = false
		game.zoom = 3.7
		game.pitch = 1.19
		game.focus = game.island.spring.position+Vector3.UP*0.2
		game.update_camera()
	var cursor := Control.new()
	cursor.name = "Pointer"
	game.hud.add_child(cursor)
	cursor.draw.connect(paint)
	var face: Vector3 = game.island.handwheel.global_position+Vector3.UP*(0.15*1.13)
	var peak := 0.0
	var first_click := -1.0
	for i in 96:
		var partial := PI/6*smoothstep(3,16,i)
		var reverse := PI/6*smoothstep(24,36,i)
		var finish := (TAU-PI/6)*smoothstep(39,86,i)
		pointer = grip(partial-reverse+finish)
		if i in [3,24]:
			down = true
			button(pointer,true)
		if down: move(pointer)
		if i in [17,87]:
			down = false
			button(pointer,false)
		if powered and first_click<0 and game.state.reserve>0:
			first_click = game.state.input_angle
		game._process(1.0/24)
		var filename := path.path_join("%03d.jpg" % i)
		if not replay:
			cursor.queue_redraw()
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			assert(frame.save_jpg(filename,0.98)==OK)
		var image := Image.load_from_file(filename)
		if not image:
			quit(1)
			return
		# The marker holds during backlash. Once the pawl clears a full
		# 30-degree tooth the remaining half-click starts at the new stop.
		if not powered and i in [0,3,4,12,16,22,34,36,41]:
			var stop := PI/3 if i<36 else PI/6
			assert(absf(angle_difference(game.island.crank_angle+game.state.next_click_travel(),stop))<0.0001)
			var mark := Vector2i(grip(stop))
			var lens := image.get_pixelv(mark)
			var edge := image.get_pixelv(mark+Vector2i(0,5))
			if lens.r<0.85 or lens.g<0.65 or lens.b<0.28 or edge.r>0.55:
				printerr("Lost next wind marker at ",i," ",mark," ",lens," ",edge)
				quit(1)
				return
		if not powered and i in [0,16,36,95]:
			# A return stroke must leave the first lamp lit even though
			# the knob returns to its starting point and no brass is due.
			var city = game.island
			for j in 6:
				var pos: Vector3 = city.bench.to_global(city.lamp_center(j)+Vector3.UP*0.01)
				var point := Vector2i(game.screen_point(pos))
				var lit := image.get_pixelv(point).g>0.7
				var expected_lit := i==95 or (i>0 and j==0)
				if lit!=expected_lit:
					printerr("Starter lamp ",j," disagrees with ratchet at frame ",i)
					quit(1)
					return
		var angle := preload("res://tests/motion.gd").enamel_angle(game,image,face,0.80,1.08)
		if not is_finite(angle):
			printerr("Lost handwheel index at ",i)
			quit(1)
			return
		var expected: float = game.state.input_angle/2 if powered else partial+finish
		var error := absf(rad_to_deg(angle_difference(angle,expected)))
		if error>peak: print("Frame ",i," | angle error ",error)
		peak = maxf(peak,error)
	if powered:
		print("End reserve ",game.state.reserve)
		# Six clicks store three input turns. The shaft starts spending
		# that travel on the first click, including its first partial frame.
		assert(first_click>=0)
		var spent: float = game.state.input_angle-first_click
		assert(absf(spent+game.state.reserve*TAU/4-3*TAU)<1e-7)
		assert(is_equal_approx(game.island.spring.charge,game.state.reserve/game.state.CAPACITY))
	if peak>4 or (not powered and (peak>1.5 or game.state.brass!=12)):
		quit(1)
		return
	print("PASS: handwheel held through release and reversal, peak error ",peak," degrees")
	quit()
