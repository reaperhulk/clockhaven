extends "res://tests/bench.gd"
## Measure the enamel stripe from pixels in the fixed bearing frame.
## Sampling in that plane removes both perspective and camera roll.
func mark(image: Image, rotor: Node3D, teeth: int) -> float:
	var bearing := rotor.get_parent() as Node3D
	var center := bearing.to_global(Vector3.UP*0.092*1.13)
	var origin: Vector2 = game.screen_point(center)
	var radius := (teeth-3.5)*0.023
	var x: Vector2 = game.screen_point(center+bearing.global_basis.x*radius)-origin
	var z: Vector2 = game.screen_point(center+bearing.global_basis.z*radius)-origin
	var total := Vector2.ZERO
	for i in 720:
		var direction := Vector2.from_angle(TAU*i/720)
		var ray := x*direction.y+z*direction.x
		for f in [0.74,0.79,0.84,0.89]:
			var p := Vector2i(origin+ray*f)
			var c := image.get_pixelv(p)
			if c.g>0.32 and c.g>c.r*1.45 and c.b>c.r*1.32:
				total += direction
	return total.angle() if total.length()>3 else INF

func film_assembly():
	for i in 6: game.act("wind")
	drag(game.bench_source(),game.mount_point(0))
	game.hud.hide()
	var s = game.state
	var city = game.island
	var n := 0
	for i in 400:
		game._process(1.0/24)
		if s.progress(0)<0.40: continue
		var closeup := smoothstep(0.65,0.96,s.progress(0))
		game.focus = city.sites[0].to_global(Vector3(0,1.28,0.60+0.51*closeup))
		game.yaw = lerpf(1.12,0.58,smoothstep(0,106,n))
		game.zoom = lerpf(3.5,2.0,closeup)
		game.update_camera(game.focus,lerpf(0.38,0.16,closeup))
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(output.path_join("%03d.jpg"%n),0.98)==OK)
		n += 1
		if s.levels[0] and n>=120: break
	assert(n==120 and s.levels[0]==1)
	print("PASS: Gearmill housing and wheel assembly at 24 fps")

func inspect_drive():
	var city = game.island
	for i in 6: game.act("wind")
	drag(game.bench_source(),game.mount_point(0))
	game.hud.hide()
	for i in 400:
		if game.state.progress(0)>=0.66: break
		game._process(1.0/24)
	assert(not game.state.levels[0] and game.state.jobs.has(0))
	game.automatic = false
	var origin: Vector3 = city.sites[0].to_global(Vector3(city.MILL_X,city.mill_face.position.y,city.MILL_POST))
	var pinion: Node3D = city.mill_face.find_child("MillPinion",true,false)
	var wheel: Node3D = city.mill_face.find_child("MillWheel",true,false)
	for frame in 192:
		if frame==81 or frame==156: game.act("shift")
		if frame==119: game.act("wind")
		game._process(1.0/24)
		var pan := smoothstep(90,183,frame)
		game.pitch = lerpf(0.55,0.19,pan)
		game.yaw = city.MILL_YAW+lerpf(1.35,0.06,pan)
		game.zoom = lerpf(0.90,1.62,pan)
		game.focus = origin.lerp(wheel.global_position.lerp(pinion.global_position,0.32),pan)
		game.update_camera()
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(output.path_join("%03d.jpg"%frame),0.98)==OK)
	assert(game.state.levels[0]==1)
	print("PASS: Gearmill miter drive")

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
	if "--assembly" in OS.get_cmdline_user_args():
		await film_assembly()
		quit()
		return
	if "--miter" in OS.get_cmdline_user_args():
		await inspect_drive()
		quit()
		return
	s.levels[0] = 1
	var city = game.island
	city.populate(s)
	game.act("home")
	game._process(1)
	game.automatic = false
	game.hud.hide()
	var wheel := city.mill_face.find_child("MillWheel",true,false) as Node3D
	var pinion := city.mill_face.find_child("MillPinion",true,false) as Node3D
	var rest: float = pinion.rotation.y-s.output_angle
	var peak := Vector2.ZERO
	var speed := 0.0
	var acceleration := 0.0
	var offsets: Array[Vector2] = []
	for i in 216:
		if i==48: s.shift(true)
		if i==98: s.wind()
		if i==156: s.shift(false)
		game._process(1.0/24)
		var move := smoothstep(0,105,i)
		game.pitch = lerpf(0.33,0.06,move)
		game.yaw = lerpf(-0.33,0.32,move)
		game.zoom = lerpf(2.95,1.55,move)
		game.focus = wheel.global_position.lerp(pinion.global_position,0.35)
		game.update_camera()
		var file := output.path_join("%03d.jpg"%i)
		if not replay:
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(file,0.985)==OK)
		var frame := Image.load_from_file(file)
		var a := mark(frame,wheel,24)
		var b := mark(frame,pinion,12)
		if not is_finite(a+b):
			printerr("Mark lost at frame ",i," wheel ",a," pinion ",b)
			quit(1)
			return
		var error := Vector2(angle_difference(-s.output_angle/2,a),angle_difference(rest+s.output_angle,b))*180/PI
		peak = peak.max(error.abs())
		offsets.append(error)
		if i>=12:
			var velocity := (error-offsets[i-12])/3
			speed = maxf(speed,velocity.abs()[velocity.abs().max_axis_index()])
			if i>=24:
				var change := ((velocity-(offsets[i-12]-offsets[i-24])/3)*2).abs()
				acceleration = maxf(acceleration,change[change.max_axis_index()])
	print("Peak error ",peak," deg | ",speed," rpm | ",acceleration," rpm/s")
	assert(peak.x<1 and peak.y<2 and speed<1 and acceleration<3)
	print("PASS: 216 Gearmill frames across both shifts and spring assistance")
	quit()
