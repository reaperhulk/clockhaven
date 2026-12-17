extends "res://tests/winder.gd"
var pointer := Vector2.ZERO
var down := false

func paint():
	var cursor = game.hud.get_node("Pointer")
	cursor.draw_circle(pointer,12,Color("092338cd"),true,-1,true)
	cursor.draw_circle(pointer,10,Color.WHITE,false,2,true)
	cursor.draw_circle(pointer,6,Color("ffcf78") if down else Color("607989"),true,-1,true)

# Project the six identical grips onto a single unit vector.
# The sixth harmonic reinforces the other five when the hand covers one.
func phase(frame: Image, face: Vector3, ring: bool) -> float:
	var center: Vector2 = game.screen_point(face)
	var inverse := Transform2D(game.screen_point(face+Vector3.RIGHT)-center,
		game.screen_point(face+Vector3.BACK)-center,center).affine_inverse()
	var radius := 0.625 if ring else 0.20
	var half_width := 0.08 if ring else 0.062
	var harmonic := 6 if ring else 1
	var extent := ceili((radius+half_width)*800/game.zoom)
	var moment := Vector2.ZERO
	var total := 0.0
	for y in range(int(center.y)-extent,int(center.y)+extent+1):
		for x in range(int(center.x)-extent,int(center.x)+extent+1):
			var p := inverse*Vector2(x+0.5,y+0.5)
			if absf(p.length()-radius)>half_width: continue
			var c := frame.get_pixel(x,y)
			var weight := minf(c.g,c.b)-c.r-0.15
			if weight<=0: continue
			moment += Vector2.from_angle(harmonic*p.angle())*weight
			total += weight
	if total<1 or moment.length()<0.3*total: return INF
	return moment.angle()/harmonic

func run():
	var replay := "--replay" in OS.get_cmdline_user_args()
	if not path or (not replay and DisplayServer.get_name()=="headless"):
		printerr("Set CAPTURE_DIR and use a display or replay with -- --replay.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(path)
	var peak := Vector2.ZERO
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,0,0]
	game.island.populate(s)
	game.act("home")
	game._process(3)
	s.brass = 195
	game.fly_to(1)
	settle()
	var line = game.island.districts.lines[1]
	var cursor := Control.new()
	cursor.name = "Pointer"
	game.hud.add_child(cursor)
	cursor.draw.connect(paint)
	var src: Vector2 = game.screen_point(line.origin)
	var dest: Vector2 = game.screen_point(line.ports[1])
	var idle
	for i in 96:
		pointer = src.lerp(dest,smoothstep(2,14,i))
		if i>14: pointer = dest.lerp(grip(line,0),smoothstep(14,28,i))
		if i>=28: pointer = grip(line,TAU*smoothstep(28,76,i))
		if i>76: pointer = pointer.lerp(Vector2(820,625),smoothstep(76,88,i))
		if i==28: idle = s.simulation_copy()
		if i in [2,28]:
			down = true
			button(pointer,true)
		if down: move(pointer)
		if i in [14,76]:
			button(pointer,false)
			down = false
		game._process(1.0/24)
		if idle: idle.advance(1.0/24)
		var file := path.path_join("%03d.jpg"%i)
		if not replay:
			game.hud.queue_redraw()
			cursor.queue_redraw()
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(file,0.98)==OK)
		var frame := Image.load_from_file(file)
		if not frame:
			quit(1)
			return
		var hand := phase(frame,line.origin+Vector3.UP*line.GRIP_Y,true)
		# The cursor can cover the entire index on the first drag. Keep
		# the film intact and sample the same pose without the cursor or drag ring.
		var face: Vector3 = line.origin+Vector3.UP*.158
		if pointer.distance_to(game.screen_point(face))<12+.28*800/game.zoom:
			var clean := path.path_join("index-%03d.png"%i)
			if replay:
				frame = Image.load_from_file(clean)
				assert(frame)
			else:
				game.hud.hide()
				await RenderingServer.frame_post_draw
				frame = root.get_texture().get_image()
				assert(frame.save_png(clean)==OK)
				game.hud.show()
		var motor := phase(frame,face,false)
		var expected_hand := TAU*smoothstep(28,76,i)
		assert(is_equal_approx(s.crank,expected_hand))
		var expected_motor: float = PI/2-line.phase+s.output_angle
		var error := Vector2(absf(wrapf(hand-expected_hand,-PI/6,PI/6)),
			absf(angle_difference(motor,expected_motor)))*180/PI
		if not error.is_finite() or error.x>2 or error.y>4:
			printerr("Frame ",i," | hand and motor errors in degrees ",error)
			quit(1)
			return
		peak = peak.max(error)
	assert(s.jobs.has(4) and s.couplings[0]==2 and s.reserve>9)
	assert(game.hud.key_clicks==6 and game.hud.key_stored)
	var assisted = s.simulation_copy()
	var saved := 0.
	for i in 2000:
		if idle.projects[0]: break
		if assisted.projects[0]: saved += .01
		idle.advance(.01)
		assisted.advance(.01)
	assert(idle.projects[0] and saved>0)
	print("Full turn | measured ",saved," s | indicated ",game.hud.key_gain," s")
	assert(absf(saved-game.hud.key_gain)<.011)
	assert(game.hud.key_result(s,1).contains("sooner"))
	game._process(2.)
	assert(game.hud.key_result(s,1).is_empty())
	print("PASS: independent ring and motor over 96 frames, peak errors in degrees ",peak)
	quit()
