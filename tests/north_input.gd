extends "res://tests/zoom.gd"

const N = preload("res://north.gd")
var map
var last_angles := {}
var last_source := 0.0
var contacts := 0
var worst := 0.0
var seconds := 0
var output := OS.get_environment("NORTH_SHOTS")

func settle():
	if game.flight and game.flight.is_running():
		game.flight.custom_step(3)
	game.update_camera()
	game._process(0.01)

func capture(title: String):
	if not output: return
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.save_png(output.path_join(title+".png"))==OK)

func check_meshes():
	var s = game.state
	for i in map.sites.size():
		var a: Node3D = map.source if i==0 else map.sites[N.PARENT[i]].hub
		var teeth := 32
		for k in 5:
			var b: Node3D = map.sites[i].hub if k==4 else map.sites[i].chain[k]
			if not b.visible: break
			assert(a.visible)
			var n := 32 if k==4 else 16
			var axis := b.global_position-a.global_position
			assert(absf(axis.length()-(n+teeth)*0.05)<0.00001)
			var bearing := atan2(axis.x,axis.z)
			var error := absf(wrapf((bearing-a.rotation.y)*teeth+(bearing+PI-b.rotation.y)*n,0,TAU)-PI)
			worst = maxf(worst,error)
			assert(error<0.0002)
			contacts += 1
			a = b
			teeth = n
		if s.north[i]>0:
			var sign_y := -1 if i==0 else 1
			if i>0 and N.PARENT[i]!=0: sign_y = -1 if N.PARENT[i] in [1,2] else 1
			# Bearings contribute a constant phase. Compare angular travel.
			if last_angles.has(i):
				var travel: float = (s.shafts[4]-last_source)*sign_y
				assert(absf(wrapf(a.rotation.y-last_angles[i]-travel,-PI,PI))<0.0001)
			last_angles[i] = a.rotation.y
	last_source = s.shafts[4]

func pull(a: Vector2,b: Vector2):
	click(a,true,false)
	for j in 8:
		var p := InputEventMouseMotion.new()
		p.position = a.lerp(b,(j+1)/8.0)
		p.button_mask = MOUSE_BUTTON_MASK_LEFT
		game._input(p)
	click(b,false)

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game._process(0)
	await capture("opening")
	map = game.north
	key(KEY_K)
	settle()
	assert(map.visible)
	assert(map.dormant.groups.plate.visible)
	for reach in game.streets.reaches: assert(reach<0)
	for layer in map.dormant.groups.values():
		assert(layer.visible and layer.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	await capture("sleep")
	key(KEY_F1)
	assert(game.controls_open)
	await capture("guide")
	key(KEY_ESCAPE)
	assert(not game.controls_open and map.visible)
	pull(map.point(game,-1),map.point(game,0))
	assert(game.state.north_site==-1)
	key(KEY_K)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings = [1,1,1,1,1]
	game.island.populate(s)
	game._process(5)
	game.change_zoom(999)
	game.change_zoom(1.2)
	settle()
	assert(map.visible)
	assert(not map.dormant.groups.plate.visible)
	await capture("first")
	for i in [0,1,2,3,4,5,6,7,8,9]:
		for j in 3:
			var a: Vector2 = map.grip_point(game,i if j else N.PARENT[i])
			var b: Vector2 = a+Vector2(112,0) if j==1 else a+Vector2(0,-112)
			if not j: b = map.point(game,i)
			pull(a,b)
			assert(s.north_site==i,"Failed to engage %d step %d from %s to %s" % [i,j,a,b])
			settle()
			if i==0 and j==1:
				key(KEY_2)
				key(KEY_X)
				game._process(15)
				var angle: float = s.shafts[4]
				var light: float = game.streets.reaches[6]
				game._process(4)
				assert(s.shafts[4]==angle and s.north_left>0)
				assert(game.streets.reaches[6]==light)
				await capture("stall")
				key(KEY_X)
				key(KEY_1)
			if i==5 and j==0:
				key(KEY_A)
				assert(s.governor)
			if i<5:
				if j==0: key(KEY_2)
				else: key(KEY_1)
			for k in 140:
				game._process(1)
				seconds += 1
				check_meshes()
				if k==5 and i in [0,1,2,9]: await capture("site%d-%d"%[i,j])
				if s.north_site<0: break
			assert(s.north[i]==j+1)
			settle()
		if i in [0,4,9]:
			game._process(3)
			await capture("wide%d"%i)
	map.selected = 9
	map.frame(game,true)
	settle()
	await capture("crown")
	assert(s.north.count(3)==10)
	for reach in game.streets.reaches: assert(reach>=12)
	for layer in map.dormant.groups.values(): assert(not layer.visible)
	print("PASS: polar drive | ",contacts," contacts, peak phase error ",worst," rad, ",seconds," active and funding seconds (excludes deliberate stall)")
	quit()
