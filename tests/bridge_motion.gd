extends SceneTree
## Run the same clutch sequence in CI and in the optional 30 fps recording.
func _initialize():
	call_deferred("run")

func run():
	var output := OS.get_environment("CAPTURE_DIR")
	if output:
		assert(DisplayServer.get_name()!="headless")
		assert(DirAccess.make_dir_recursive_absolute(output)==OK)
	var game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [5,5,5,1]
	s.projects = [2,2,2,0,0]
	s.brass = 50000
	game.island.populate(s)
	game.act("home")
	game._process(5)
	game.automatic = false
	game.hud.hide()
	var line = game.island.districts.lines[1]
	var center: Vector3 = Vector3.ZERO
	for j in 2:
		for k in 2: center += line.wheels[j][k].global_position/4
	assert(s.invest(1,2,1))
	game.island.sync_sections(s)
	var rod: Node3D = line.returns[0].get_parent()
	var side := atan2(rod.global_basis.x.x,rod.global_basis.x.z)
	center = center*0.5+(line.drums[0].global_position+line.drums[1].global_position)*0.25
	var peak := 0.0
	for i in 240:
		if i==90: assert(s.uncouple(1))
		if i==135: assert(s.fit(1,2))
		var slot := 1 if i<90 else (0 if i<135 else 2)
		var old := []
		for j in 2:
			old.append([line.wheels[j][0].rotation.y,line.wheels[j][1].rotation.y,line.returns[j].rotation.z,line.drums[j].rotation.z])
		var motor: float = s.output_angle
		game._process(1.0/30)
		for j in 2:
			var a := angle_difference(old[j][0],line.wheels[j][0].rotation.y)
			var b := angle_difference(old[j][1],line.wheels[j][1].rotation.y)
			var shaft := angle_difference(old[j][2],line.returns[j].rotation.z)
			var drum := angle_difference(old[j][3],line.drums[j].rotation.z)
			var gap: float = line.drums[j].global_position.distance_to(line.plates[j].global_position)
			assert(absf(gap-(0.0 if s.output_slot(1)==j+1 else line.RETURN_GAP))<0.00001)
			if gap<0.00001: assert(absf(drum-shaft)<0.000002)
			var pin: MeshInstance3D = line.positioners[j]
			assert(pin.visible==(gap<0.00001))
			if pin.visible:
				assert(pin.mesh==line.selector_castings[int(slot!=0)])
				assert(is_equal_approx(pin.get_aabb().position.y,line.HUB_TOP))
			if not slot: assert(drum==0)
			assert(absf(b-shaft)<0.000002)
			if slot!=j+1: assert(a==0 and b==0 and shaft==0)
			else:
				assert(absf(a)>0.0001 and absf(a-(s.output_angle-motor))<0.000002)
				peak = maxf(peak,absf(a*s.LOCAL[j].x+b*s.LOCAL[j].y))
		var t := smoothstep(4,231,i)
		game.focus = center
		game.zoom = 3.55
		game.pitch = lerpf(0.84,1.01,t)
		game.yaw = side+lerpf(0.18,-0.16,t)
		game.update_camera()
		if output:
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(output.path_join("%03d.jpg"%i),0.984)==OK)
	assert(peak<0.00003)
	check_outer(game)
	check_punches(game.island.districts)
	print("PASS: 240 frames, peak phase step error ",peak)
	quit()

# Follow both sides of the new landing, including a free motor with
# both clutches open. Compare rendered joint steps against tooth counts.
func check_outer(game):
	var s = game.state
	var map = game.island.districts
	assert(s.invest(3,2,1) and s.invest(4,0,2))
	game.island.sync_sections(s)
	var peak := 0.0
	for frame in 180:
		if frame==40: s.shift(true)
		if frame==70: assert(s.uncouple(3) and s.uncouple(4))
		if frame==100: assert(s.fit(3,2) and s.fit(4,1))
		if frame==130: s.shift(false)
		var before := {}
		for i in [3,4]:
			var drive = map.drives[i]
			before[i] = [drive.rod.rotation.z,drive.pinion.rotation.y,drive.rim.rotation.y]
		var start: float = s.output_angle
		game._process(1.0/60)
		var travel: float = s.output_angle-start
		assert(travel>0)
		for i in [3,4]:
			var drive = map.drives[i]
			var slot: int = s.couplings[i-1]
			var drum := 0.0
			if slot:
				var teeth: Vector2i = s.LOCAL[slot-1]
				drum = travel*teeth.x/teeth.y
			var rod := angle_difference(before[i][0],drive.rod.rotation.z)
			var pin := angle_difference(before[i][1],drive.pinion.rotation.y)
			var rim := angle_difference(before[i][2],drive.rim.rotation.y)
			peak = maxf(peak,maxf(absf(rod+drum),absf(pin-drum)))
			peak = maxf(peak,absf(rim+drum*drive.PIN/drive.teeth))
			if not slot: assert(rod==0 and pin==0 and rim==0)
	print("Outer bridge | 360 joint samples | peak step error ",peak)
	assert(peak<0.000002)

# Drive the 24:16 pair through one output revolution. Motor and hand
# share the same keyed punch, including both sides of the angle wrap.
func check_punches(map):
	var peak := 0.
	var samples := 0
	for profile in [1,4,5,0]:
		var four: bool = profile==0
		var line = map.lines[1 if four else profile]
		var heads: Array = line.feed_castings if four else line.stamp_castings
		var punch: MeshInstance3D = line.punch
		var pin: MeshInstance3D = line.positioners[1]
		var low := INF
		var high := -INF
		for step in 361:
			var angle := deg_to_rad(step)
			var input := angle*16/24
			var expected := .114+.024*(1.-cos(line.wheels[1][2]-angle))
			for motor in [2,0]:
				line.tick(0.,[0.,input],motor,2,angle,true,0.,false,four)
				assert(punch.visible and pin.visible)
				assert(punch.mesh==heads[int(motor==2)])
				assert(punch.global_basis.is_equal_approx(line.wheels[1][1].global_basis))
				peak = maxf(peak,absf(punch.position.y-expected))
				low = minf(low,punch.position.y)
				high = maxf(high,punch.position.y)
				samples += 1
		assert(high-low>.04799)
		# The stem stays captured inside the bore. The wider head
		# clears the tallest graduation, even at the bottom of travel.
		var bore := INF
		for v in pin.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if v.y>.113: bore = minf(bore,Vector2(v.x,v.z).length())
		var shoulder := INF
		for v in punch.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var radius := Vector2(v.x,v.z).length()
			if radius>.05: shoulder = minf(shoulder,v.y)
			if v.y<line.STEM_LENGTH-.000001: assert(radius<bore*cos(PI/24))
			if four: assert(radius<.182)
		assert(low>.112 and high<line.GUIDE_TOP and low+shoulder>pin.get_aabb().end.y)
		if four:
			var gap: float = low+shoulder-pin.get_aabb().end.y
			assert(gap>.00399)
			print("Four-blank punch | minimum guide clearance ",gap)
		line.tick(1.,[0.,0.],1,1,0.,true,0.,false,four)
		assert(not punch.visible)
		line.tick(2.,[0.,0.],2,2,0.,false,0.,false,four)
		assert(not punch.visible)
	assert(peak<.000001)
	print("Four punch profiles | ",samples," poses | peak travel error ",peak)
