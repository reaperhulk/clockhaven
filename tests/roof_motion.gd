extends "res://tests/roof_assist.gd"
## Compare visible enamel marks to the faster of the hand and shaft.
## The simulated lift's remaining work is only read to check the result.
const Motion = preload("res://tests/motion.gd")

func mark(angle: float) -> Vector2:
	return game.screen_point(game.socket_face(site)+Vector3.BACK.rotated(Vector3.UP,-angle)*0.60)

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	site = 1
	prepare(1)
	game.automatic = false
	game.zoom = 4.6
	game.pitch = 1.09
	game.yaw = 0.22
	var pair: Array = game.island.works_pairs[0]
	game.focus = (pair[0].global_position+pair[1].global_position)/2
	game.update_camera()
	var cursor = preload("res://tests/pointer.gd").new()
	game.hud.add_child(cursor)
	var record_all := "--record" in OS.get_cmdline_user_args()
	if record_all: assert(output and DirAccess.make_dir_recursive_absolute(output)==OK)
	var s = game.state
	var expected: float = s.output_angle+s.works_offsets[0]
	var angle := 0.0
	var axis: float = game.island.sites[1].rotation.y+PI/2
	var rest := axis+PI+axis*0.8-PI/20
	var frames := 0
	var pointer := mark(0)
	button(pointer,true)
	assert(game.pushing_roof)
	for i in 90:
		if i==60: s.shift(true)
		var before: float = s.output_angle
		game._process(1.0/30)
		var stroke := 0.0
		if i<45: stroke = (0.2 if i<15 else 4.5)/30
		expected += maxf(s.output_angle-before,stroke)
		if i<45:
			var splits := 8 if i%2==0 else 1
			for k in range(1,splits+1):
				pointer = mark(angle+stroke*k/splits)
				move(pointer)
			angle += stroke
		if i==45: button(pointer,false)
		if i<15: assert(s.roof_share(site)==0)
		assert(absf(lead()-expected)<0.00002)
		if not record_all and i%5!=0: continue
		cursor.show_at(pointer,i<45)
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		# Read the actual gold segment before and after the player lets go.
		var gold := 0
		for x in range(437,827):
			var pixel := image.get_pixel(x,770)
			if pixel.r>0.8 and pixel.b<0.65: gold += 1
		assert(absf(gold-390*s.roof_share(site))<=1.0)
		if i>=45: assert(gold>50)
		for j in 2:
			var r := 0.575 if j else 0.46
			var face: Vector3 = pair[j].global_position+Vector3.UP*r*0.21*1.13
			var observed := Motion.enamel_angle(game,image,face,r*0.52,r*0.81,true)
			var target := -rest-expected*0.8 if j else expected
			var error := absf(rad_to_deg(angle_difference(observed,target)))
			assert(is_finite(error) and error<2,"Gear %d frame %d error %.3f"%[j,i,error])
			peak = maxf(peak,error)
		if record_all: assert(image.save_jpg(output.path_join("%03d.jpg"%i),0.987)==OK)
		frames += 1
	print("PASS: roof overrun | ",frames," frames | peak ",peak," degrees")
	quit()
