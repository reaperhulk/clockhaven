extends "res://tests/bench.gd"
## Carry a pinion over the Brassworks to the Skyport. In this oblique
## view the route crosses the walls before reaching the empty bearing.
var path := OS.get_environment("CROSSING_FILM")
var cursor
var step := 0
var peak := 0.0

func sample(p: Vector2, down: bool):
	game._process(1.0/30)
	if path:
		cursor.show_at(p,down)
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(path.path_join("%03d.jpg"%step),0.98)==OK)
	step += 1

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	if not path:
		s.levels = [2,0,0,0]
		game.island.populate(s)
		game.act("home")
		game.automatic = false
		sweep(1)
	s.levels = [3,2,0,0]
	s.projects[0] = 3
	game.island.populate(s)
	game.act("home")
	game._process(2)
	game.automatic = false
	game.pitch = 0.35
	game.yaw = deg_to_rad(24)
	game.update_camera()
	s.brass = 0
	if path:
		DirAccess.make_dir_recursive_absolute(path)
		cursor = preload("res://tests/pointer.gd").new()
		game.hud.add_child(cursor)
	var src: Vector2 = game.screen_point(game.bench_source())
	var dst: Vector2 = game.screen_point(game.mount_point(2))
	if path: await film_hold(src,src.lerp(dst,0.62))
	var last := src
	var crossed := false
	for i in 8: await sample(src,false)
	assert(game.hidden_drive.visible and game.screen_point(game.hidden_drive.global_position).distance_to(src)<0.01)
	button(src,true)
	assert(game.placing)
	for i in 61:
		var p := src.lerp(dst,i/60.0)
		move(p)
		await sample(p,true)
		var point: Vector2 = game.screen_point(game.island.loose.global_position)
		assert(not game.offer_driver())
		assert(not game.island.roof_mate.visible)
		assert(game.hidden_drive.visible and game.screen_point(game.hidden_drive.global_position).distance_to(point)<0.01)
		peak = maxf(peak,point.distance_to(last))
		last = point
		if game.mount_at(p)==1: crossed = true
	button(dst,false)
	assert(s.workshop_order==2 and s.jobs.is_empty())
	for i in 8: await sample(dst,false)
	print("Crossed ",crossed," peak ",peak)
	assert(crossed and peak<9.0)
	game.uncouple()
	if path: await check_visibility()
	else:
		check_wall(src,dst)
		check_passes(src,dst)
		sweep(2)
	print("PASS: carrying across the Brassworks")
	quit()

func film_hold(src: Vector2, wall: Vector2):
	for i in 6: await sample(src,false)
	button(src,true)
	for i in 25:
		var p := src.lerp(wall,i/24.0)
		move(p)
		await sample(p,true)
	assert(not game.island.roof_mate.visible)
	for i in 18: await sample(wall,true)
	assert(game.island.roof_mate.visible and game.island.roof_mate.scale.y==1)
	for i in range(1,25):
		var p := wall.lerp(src,i/24.0)
		move(p)
		await sample(p,true)
	button(src,false)
	assert(not game.island.roof_mate.visible and game.state.workshop_order<0)

# Crossing the wall, pausing to preview, and releasing immediately
# should all work without requiring a long press to commit.
func check_wall(src: Vector2, dst: Vector2):
	var s = game.state
	var wall := src.lerp(dst,0.62)
	assert(game.mount_at(wall)==1)
	for pause in [false,true]:
		s.brass = 0
		button(src,true)
		move(wall)
		if pause:
			var target: Vector3 = game.mount_point(1)
			var gear: Node3D = game.island.loose
			var previous := gear.global_position.distance_to(target)
			assert(previous>0.1)
			for frame in 20:
				game._process(1.0/60)
				var gap := gear.global_position.distance_to(target)
				if frame<6: assert(is_equal_approx(previous,gap))
				assert(gap<=previous+0.0001)
				previous = gap
			assert(previous<0.0001)
		button(wall,false)
		assert(s.workshop_order==1 and not game.placing)
		game.uncouple()

# The same path should pass over the wall without opening the follower.
# A deliberate pause seats it. Pulling back must withdraw both pieces.
func check_passes(src: Vector2, dst: Vector2):
	var wall := src.lerp(dst,0.62)
	var mate: MeshInstance3D = game.island.roof_mate
	var minimum := INF
	var maximum := 0.0
	for hz in [30,60,120]:
		var dt: float = 1.0/hz
		for duration in [1,2,4]:
			var samples: int = duration*hz
			button(src,true)
			for j in samples+1:
				move(src.lerp(dst,float(j)/samples))
				game._process(dt)
				assert(not mate.visible)
			game.abort_drag()
		button(src,true)
		move(wall)
		var last := 0.0
		var opened := 0.0
		for i in hz/2:
			game._process(dt)
			var height := mate.scale.y if mate.visible else 0.0
			assert(height>=last and height-last<0.30)
			if height>0 and not opened: opened = (i+1)*dt
			last = height
		assert(last==1 and opened>=0.12 and opened<=0.12+dt+0.005)
		minimum = minf(minimum,opened)
		maximum = maxf(maximum,opened)
		move(src)
		for i in hz/4:
			game._process(dt)
			var height := mate.scale.y if mate.visible else 0.0
			assert(height<=last and last-height<0.28)
			if not i: assert(height>0.90)
			last = height
		assert(not mate.visible)
		button(src,false)
		assert(not game.placing and game.state.workshop_order<0)
	print("Nine flyovers | wall preview begins ",minimum," to ",maximum," s")

# Sweep at a fixed state so every drag sees identical workshop geometry.
func sweep(id: int):
	var worst := 0.0
	var taps := 0
	for elevation in [0.35,0.68,0.95,1.09,1.28]:
		for k in range(-90,91,3):
			game.pitch = elevation
			game.yaw = deg_to_rad(k)
			game.update_camera()
			var src: Vector2 = game.screen_point(game.bench_source())
			var dst: Vector2 = game.screen_point(game.mount_point(id))
			if game.mount_at(src)>=0:
				game.state.brass = 5000
				button(src,true)
				assert(game.placing)
				button(src,false)
				assert(game.state.brass==5000 and game.state.jobs.is_empty())
				taps += 1
			game.start = src
			game.placing = true
			var last := src
			for j in 61:
				var p := src.lerp(dst,j/60.0)
				game.update_drag(p)
				var point: Vector2 = game.screen_point(game.island.loose.global_position)
				worst = maxf(worst,point.distance_to(last))
				last = point
			assert(game.mount_at(dst)==id)
			assert(last.distance_to(dst)<0.01)
			game.abort_drag()
	assert(worst<8.0)
	print("Workshop ",id," | 305 camera paths | peak ",worst," px | overlapping taps ",taps)

# Compare the same area twice, with the guide toggled. The camera and
# simulation are held still between the two rendered frames.
func check_visibility():
	game.hud.hide()
	for angle in [0,12,24,36,50,65,80,108]:
		game.yaw = deg_to_rad(angle)
		game.update_camera()
		game.start = game.screen_point(game.bench_source())
		game.placing = true
		var dst: Vector2 = game.screen_point(game.mount_point(2))
		game.update_drag(dst)
		game.reveal_drive()
		assert(game.hidden_drive.visible)
		var clip := Rect2i(Vector2i(dst)-Vector2i(100,68),Vector2i(200,136))
		var first: Image
		for enabled in [false,true]:
			game.hidden_drive.visible = enabled
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image().get_region(clip)
			assert(image.save_png(path.path_join("guide-%03d-%d.png"%[angle,int(enabled)]))==OK)
			if not enabled:
				first = image
				continue
			var count := 0
			for y in image.get_height():
				for x in image.get_width():
					if absf(image.get_pixel(x,y).g-first.get_pixel(x,y).g)>0.1: count += 1
			print("Guide ",angle," | changed pixels ",count)
			if angle<=12: assert(count>40)
			if angle>=50: assert(count<5)
		game.abort_drag()
	game.hud.show()
