extends SceneTree
## Check the pickup clutch during the first mill, then read the travelling
## sapphire keys back from both straight runs on a graphical display.
const State = preload("res://kingdom.gd")
var game
var peak := 0.0

func _initialize():
	call_deferred("run")

func check_opening():
	var city = game.island
	var s = game.state
	s.brass = 12
	assert(s.buy(0))
	city.populate(s)
	game._process(0)
	var reads := 0
	var initial: float = city.distribution.rotation.y
	var saved := false
	var stepped := false
	while s.jobs.has(0):
		var before: float = s.output_angle
		var previous: float = city.distribution.rotation.y
		var left: float = maxf(0,city.belt.SEATED-s.progress(0))*s.jobs[0].angle
		if not stepped and s.progress(0)>0.4:
			s.shift(true)
			stepped = true
		game._process(1.0/30)
		var belt = city.belt
		var progress: float = s.progress(0)
		var paint: ShaderMaterial = belt.band.material_override
		assert(is_equal_approx(paint.get_shader_parameter("remaining"),1.0-smoothstep(0.46,belt.SEATED,progress)))
		assert(is_equal_approx(paint.get_shader_parameter("turn"),fmod(s.race_input(),TAU)/TAU))
		if s.jobs.has(0) and progress>=0.60+0.03*reads and DisplayServer.get_name()!="headless":
			frame_belt()
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			for side in [-1,1]: check_mark(image,side)
			reads += 1
		var step := angle_difference(previous,city.distribution.rotation.y)
		assert(absf(8*step-maxf(0,s.output_angle-before-left))<0.00001)
		if s.progress(0)<city.belt.SEATED:
			assert(is_equal_approx(initial,city.distribution.rotation.y))
			if not saved and s.progress(0)>0.49:
				assert(s.save_game()==OK)
				# Freeze offline progress so even a slow disk resumes mid-fit.
				var cfg := ConfigFile.new()
				assert(cfg.load(State.SAVE)==OK)
				cfg.set_value("town","time",Time.get_unix_time_from_system()+3600)
				assert(cfg.save(State.SAVE)==OK)
				var restored := State.new()
				restored.restore()
				city.tick(0,restored)
				assert(is_equal_approx(initial,city.distribution.rotation.y))
				saved = true
	if DisplayServer.get_name()!="headless": assert(reads>=10)
	print("Powered belt frames before mill completion ",reads)
	assert(saved and stepped and city.belt.band.visible)
	assert(absf(angle_difference(initial,city.distribution.rotation.y))>0.1)

func check_mark(image: Image, side: int):
	var belt = game.island.belt
	# One sapphire key per pulley circumference. Both spans move the
	# same distance but in opposite directions. Avoid the two bends.
	var period: float = TAU*belt.radius
	var travel: float = game.state.output_angle/TAU
	var expected := (1.0+fposmod(travel if side==1 else 0.5-travel,1.0))*period
	var point := Vector3(side*(belt.radius+belt.THICKNESS/2),belt.HEIGHT+belt.HALF,expected)
	var center: Vector2 = game.screen_point(belt.to_global(point))
	var axis: Vector2 = game.screen_point(belt.to_global(point+Vector3.BACK))-center
	var unit := axis.normalized()
	var extent := floori(axis.length()*period*0.10)
	var sum := 0.0
	var count := 0
	for j in range(-extent,extent+1):
		var c := image.get_pixelv(Vector2i(center+unit*j))
		if c.b>0.52 and c.b>1.4*c.g and c.b>1.5*c.r:
			sum += j
			count += 1
	assert(count>0,"Lost belt key at %s"%center)
	peak = maxf(peak,absf(sum/count))

func record():
	var output := OS.get_environment("CAPTURE_DIR")
	assert(not output.is_empty() and DirAccess.make_dir_recursive_absolute(output)==OK)
	var s = game.state
	s.brass = 12
	assert(s.buy(0))
	game.island.populate(s)
	game.hud.hide()
	var belt = game.island.belt
	while s.progress(0)<0.31: game._process(1.0/30)
	for i in 210:
		if i==88: s.shift(true)
		if i==134: s.wind()
		if i==174: s.shift(false)
		game._process(1.0/30)
		game.stop_flight()
		game.automatic = false
		var arc := smoothstep(0,209,i)
		game.yaw = lerpf(1.95,0.88,arc)
		game.pitch = lerpf(0.48,1.15,arc)
		game.zoom = 5.6
		game.focus = belt.to_global(Vector3(0,0.57,belt.span/2))
		game.update_camera()
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(output.path_join("%03d.jpg"%i),0.987)==OK)
	print("PASS: 210 belt frames at 30 fps")

func frame_belt():
	var belt = game.island.belt
	game.stop_flight()
	game.hud.hide()
	game.automatic = false
	game.focus = belt.to_global(Vector3(0,belt.HEIGHT,belt.span/2))
	game.zoom = 4.6
	game.pitch = 1.1
	game.yaw = belt.rotation.y+PI/2
	game.update_camera()

func run():
	if FileAccess.file_exists(State.SAVE):
		printerr("Use a fresh XDG_DATA_HOME for this test.")
		quit(1)
		return
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game.state.muted = true
	if "--record-belt" in OS.get_cmdline_user_args():
		await record()
		quit()
		return
	await check_opening()
	var city = game.island
	var belt = city.belt
	frame_belt()
	var frames := 0
	for i in 120:
		if i==36: game.state.shift(false)
		if i==64: game.state.wind()
		if i==90: game.state.shift(true)
		game._process(1.0/30)
		var driver: float = -game.state.output_angle
		for drum in belt.drums: assert(absf(angle_difference(driver,drum.rotation.y))<0.00001)
		assert(absf(angle_difference(driver+city.race_phase,city.race_driver.rotation.y))<0.00001)
		assert(absf(angle_difference(-driver/8,city.distribution.rotation.y))<0.00001)
		if DisplayServer.get_name()!="headless" and i%4==0:
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			for side in [-1,1]: check_mark(image,side)
			frames += 1
	assert(peak<2.0)
	print("PASS: belt pickup, restart, shifts | ",frames," rendered frames | peak key drift ",peak," px")
	quit()
