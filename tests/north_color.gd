extends "res://tests/district_color.gd"
## Freeze the camera and drive away from the baked pose. Compare the first
## moving frame with the preview, then check the rest of the color ramp.
const North = preload("res://north.gd")

func difference(a: Image,b: Image) -> float:
	var total := 0.0
	for y in range(0,a.get_height(),3):
		for x in range(0,a.get_width(),3):
			var delta := a.get_pixel(x,y)-b.get_pixel(x,y)
			total += absf(delta.r)+absf(delta.g)+absf(delta.b)
	return total

# Inspect the casting without the machinery masking the rear divisions.
# Sample the projected centers independently of the shader's angle math.
func check_dial(s):
	var trial = s.simulation_copy()
	var map = game.north
	map.hide()
	var origin := North.center(0)
	origin.y = -2.45
	game.zoom = 7.0
	game.update_camera(origin,1.31)
	var back := deg_to_rad(North.BEARINGS[0])
	var cost := Vector2i.ZERO
	var previous := PackedFloat32Array()
	previous.resize(36)
	for divisions in [0,6,12,18,24,30,36]:
		trial.north[0] = divisions/12
		trial.north_site = 0 if divisions%12 else -1
		trial.north_left = 0.5*North.work(trial,0) if divisions%12 else 0.0
		game.streets.sync(trial)
		var image: Image = await snapshot()
		if output: assert(image.save_png(output.path_join("dial-%02d.png"%divisions))==OK)
		if not divisions: cost = counts()
		assert(cost==counts())
		var lit := 0
		for i in 36:
			var angle := back-TAU*(i+0.5)/36.0
			var point: Vector2 = game.screen_point(origin+Vector3(sin(angle),0,cos(angle))*2.52)
			var color := image.get_pixelv(Vector2i(point))
			if color.r>0.6: lit += 1
			assert((color.r>0.6)==(i<divisions),str([i,divisions,color]))
			if i>=divisions-6 and i<divisions:
				assert(color.r>previous[i]+0.18)
			previous[i] = color.r
		assert(lit==divisions)
	game.streets.sync(s)
	map.show()
	print("Northreach dial | 36 marks at 7 positions | draws and primitives ",cost)

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings.fill(1)
	game.island.populate(s)
	game._process(0)
	game.hud.hide()
	var map = game.north
	map.enter(game)
	game.flight.custom_step(2)
	game.automatic = false
	await check_dial(s)
	s.brass = 500000
	s.north[0] = 3
	map.selected = 1
	for j in 3:
		s.north_site = -1
		s.north[1] = j
		map.sync(s)
		map.frame(game,true)
		game.flight.custom_step(2)
		game.update_camera()
		# Let the upstream shaft reach the engagement angle before
		# comparing frames so already powered gears stay in register.
		s.shafts[4] = [1.73,25.68,53.12][j]
		assert(North.start(s,1))
		var stroke := North.work(s,1)
		var wait_angle: float = s.north_left-stroke
		assert(wait_angle>=0 and wait_angle<=North.PITCH)
		s.shafts[4] += wait_angle
		s.north_left = stroke
		var images := []
		for t in [-1.0,0.0001,0.5,0.9999,1.0]:
			if t==1.0:
				s.north_site = -1
				s.north_left = 0
				s.north[1] += 1
			elif t>0:
				s.north_left = stroke*(1-t)
			map.sync(s)
			game.streets.sync(s)
			var image: Image = await snapshot()
			if output: assert(image.save_png(output.path_join("forge-%d-%d.png"%[j,images.size()]))==OK)
			images.append(image)
		var full := difference(images[0],images[4])
		var pickup := difference(images[0],images[1])
		var seat := difference(images[3],images[4])
		print("Forge ",j," pickup ",pickup," seat ",seat," total ",full)
		# Allow a small residual from the shadow and mesh detail change.
		assert(full>100 and pickup<0.08*full and seat<0.03*full)
		assert(difference(images[0],images[2])>full*0.2)
		assert(difference(images[2],images[4])>full*0.2)
	var film := OS.get_environment("FORGE_FILM")
	if film: await record_tower(map,s,film)
	print("PASS: Northreach color")
	quit()

# Run the powered shaft at a fixed simulation step for motion review.
func record_tower(map,s,film: String):
	DirAccess.make_dir_recursive_absolute(film)
	s.north[1] = 1
	s.north_seats.erase(4)
	s.north_seats.erase(5)
	s.brass = 100000
	s.couplings[4] = 1
	map.frame(game,true)
	game.flight.custom_step(2)
	game.zoom = 12.0
	game.update_camera()
	var tail := 0
	for i in 360:
		if i==12: assert(North.start(s,1))
		s.advance(0.25)
		game.island.tick(0.25,s)
		map.sync(s)
		game.streets.sync(s)
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		assert(frame.save_jpg(film.path_join("%03d.jpg"%i),0.97)==OK)
		if s.north[1]==2:
			tail += 1
			if tail==12:
				print("Forge tower seated after ",i-22," quarter-second steps")
				return
	assert(false,"Forge tower never seated")
