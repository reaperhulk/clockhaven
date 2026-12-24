extends SceneTree
var game

func _initialize():
	call_deferred("run")

## Sample actual castings at each crank angle. --record uses the same
## sequence to capture picture and sound with Godot's movie writer.
const DT := 1.0/30
var press
var ram_bottom := INF
var slot := Vector2(-INF,INF)
var pin := Vector3.ZERO

func check_geometry():
	# The enamel end cap is the last few millimeters of the crank.
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for part in press.crank.get_children():
		for v in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if v.z<0.4: continue
			lo = lo.min(v)
			hi = hi.max(v)
	assert(lo.is_finite())
	pin = (lo+hi)/2
	assert(absf(pin.y+0.18)<0.001 and absf(pin.x)<0.001)
	for part in press.ram.get_children():
		for vertex in part.mesh.get_faces():
			var v: Vector3 = part.transform*vertex
			ram_bottom = minf(ram_bottom,v.y)
			if v.y<0: slot.x = maxf(slot.x,v.y)
			else: slot.y = minf(slot.y,v.y)
	assert(slot.is_equal_approx(Vector2(-0.048,0.048)))
	var bed := 0.0
	for part in press.frame.get_children():
		if part is MeshInstance3D:
			for v in part.mesh.get_faces():
				if absf(v.x)<0.22 and v.y<0.8: bed = maxf(bed,v.y)
	assert(absf(bed-0.68)<0.00001)
	for i in 720:
		var angle := TAU*i/720
		press.sample(angle,-angle)
		var local: Vector3 = press.ram.transform.affine_inverse()*press.crank.transform*pin
		assert(absf(local.y)<0.001 and absf(local.x)+0.048<0.242)
		var gap: float = press.ram.position.y+ram_bottom-bed
		assert(gap>=-0.000001 and absf(gap-0.18*(1-cos(angle)))<0.000001)

# Leave the camera on the working press. Verify that the sound follows
# real strokes throughout the fade and never queues hits during a solo.
func check_idle():
	var roll = game.race_sound
	var s = game.state
	roll.setup(game)
	roll.level = 1
	roll.idle_seconds = 0.
	game.focus = press.frame.to_global(Vector3(0,1.08,.23))
	game.yaw = press.frame.get_parent().rotation.y
	game.pitch = .33
	game.zoom = game.CLOSE_ZOOM
	game.update_camera()
	s.shift(true)
	var active := 0.
	var early := 0.
	var impacts := 0
	var skipped := 0
	var prior_pitch := 0.
	var prior_hit: AudioStreamWAV
	for i in 500:
		game.chamber.browsing = i>=420 and i<470
		var before: float = s.output_angle
		var slot_id: int = game.voice
		game._process(.1)
		if i==100: early = roll.player.volume_db
		if i==410: assert(absf(roll.player.volume_db-early+9.)<.02)
		var hit := floori(s.output_angle/TAU)>floori(before/TAU)
		if game.chamber.browsing:
			assert(not roll.player.playing and game.voice==slot_id)
			if hit: skipped += 1
			continue
		assert(hit==(game.voice!=slot_id))
		if hit:
			var sound: AudioStreamPlayer = game.sounds[slot_id]
			assert(sound.stream in game.PRESS_HITS)
			if i<420: assert(prior_pitch!=sound.pitch_scale and sound.stream!=prior_hit)
			prior_hit = sound.stream
			prior_pitch = sound.pitch_scale
			if i<110: active = sound.volume_db
			if i>=360: assert(absf(sound.volume_db-active+9.)<.02)
			impacts += 1
	assert(impacts>=12 and skipped>=1 and roll.player.playing)
	game._input(InputEventMouseMotion.new())
	assert(roll.ambient_db()==-9.)
	game._input(InputEventKey.new())
	assert(roll.ambient_db()==0.)
	var slot_id: int = game.voice
	var combinations := []
	for stroke in 21:
		s.output_angle = TAU*(stroke+.01)
		game.sound_press(3.)
		var sound: AudioStreamPlayer = game.sounds[slot_id]
		var key := [sound.stream,sound.pitch_scale]
		assert(sound.stream in game.PRESS_HITS and key not in combinations)
		combinations.append(key)
		slot_id = (slot_id+1)%3
	assert(game.voice==slot_id)
	game.north.browsing = true
	for view in [game.north.organ,game.north.choir]:
		view.inside = true
		assert(roll.listening(game))
		roll.tick(game,.1,.1)
		game.sound_press(3.)
		assert(not roll.player.playing and game.voice==slot_id)
		game.effects_level = 0
		assert(not roll.listening(game))
		game.effects_level = 2
		view.inside = false
		assert(not roll.listening(game))
	game.north.browsing = false
	game.chamber.feature()
	game.sound_press(3.)
	assert(game.voice==slot_id)
	print("PASS: idle press and gears recede 9 dB and yield to the soundtrack")

# Accelerated listening reference. Compare identical pitches and framing
# with one anvil sample, then the live set. One second separates takes.
func compare():
	game.focus = press.frame.to_global(Vector3(0,press.BED,.325))
	game.yaw = press.frame.get_parent().rotation.y
	game.pitch = .33
	game.zoom = game.CLOSE_ZOOM
	game.update_camera()
	for take in 2:
		for i in 21:
			game.state.output_angle = TAU*(i+.01)
			var slot_id: int = game.voice
			if take: game.sound_press(3.)
			else: game.play_sound(game.PRESS_HIT,0.,640.,game.PRESS_PITCH[i%7])
			assert(game.voice!=slot_id and absf(game.sounds[slot_id].volume_db)<.01)
			for frame in 15: await process_frame
		for frame in 30: await process_frame
	print("PASS: press comparison")

func run():
	var trace: FileAccess
	var folder := OS.get_environment("CAPTURE_DIR")
	if folder:
		DirAccess.make_dir_recursive_absolute(folder)
		trace = FileAccess.open(folder.path_join("press.csv"),FileAccess.WRITE)
		trace.store_line("frame,x,y,impact,anvil_x,anvil_y,die_x,die_y")
	var orbit := "--miter" in OS.get_cmdline_user_args()
	if orbit: assert(folder and DisplayServer.get_name()!="headless")
	var record := "--record" in OS.get_cmdline_user_args()
	var buses := AudioServer.bus_count
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,0,0]
	s.projects[0] = 2
	s.brass = 5000
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.hud.hide()
	game.automatic = false
	press = game.island.press
	if "--compare" in OS.get_cmdline_user_args():
		s.muted = false
		await compare()
		game.free()
		await process_frame
		quit()
		return
	check_geometry()
	await check_twin("" if record or orbit else folder)
	var strikes := 0
	var still := 0
	s.muted = false
	# Resume on the first movie frame before advancing the crank.
	if record: await process_frame
	for i in 420:
		if i==87: game.act("shift")
		if i==203:
			assert(s.drive and s.invest(1,2,2))
			game.island.sync_sections(s)
		if i==260: assert(s.uncouple(1))
		if i==336: game.act("shift")
		var view := smoothstep(0,98,i)*(1-smoothstep(344,419,i))
		game.focus = press.frame.to_global(Vector3(0,1.83-0.75*view,0.23))
		game.pitch = 0.43-0.10*view
		game.zoom = lerpf(4.85,game.CLOSE_ZOOM,view)
		game.yaw = -0.96+0.93*smoothstep(0,400,i)
		if orbit:
			var pan := smoothstep(48,155,i)
			game.focus = (press.riser.global_position-Vector3.UP*0.15).lerp(press.frame.to_global(Vector3(0,1.10,0.26)),pan)
			game.pitch = lerpf(0.32,0.33,pan)
			game.zoom = game.CLOSE_ZOOM
			game.yaw = press.frame.get_parent().rotation.y+lerpf(1.30,0.02,pan)
		game.update_camera()
		var before: float = s.output_angle
		var slot_id: int = game.voice
		game._process(DT)
		assert(absf(angle_difference(press.riser.rotation.y,-s.output_angle))<0.00001)
		assert(absf(angle_difference(press.cross.rotation.y,s.output_angle))<0.00001)
		assert(absf(angle_difference(press.crank.rotation.z,press.cross.rotation.y))<0.00001)
		var crossing := floori(s.output_angle/TAU)>floori(before/TAU)
		assert(absf(press.ram.position.y-(1.21-0.18*cos(s.output_angle)))<0.000001)
		assert((game.voice!=slot_id)==crossing)
		if crossing:
			assert(game.sounds[slot_id].stream in game.PRESS_HITS)
			print("Anvil ",i)
			strikes += 1
		if s.speed==0:
			assert(s.overloaded())
			still += 1
		var expected := Vector3(0.18*sin(s.output_angle),1.21-0.18*cos(s.output_angle),0.406)
		# The foreground belt can hide just the anvil. Check both faces
		# along the player's actual Shift-click ray, including at impact.
		var bed: Vector3 = press.frame.to_global(Vector3(.136,press.BED-0.03,0.40))
		var die: Vector3 = press.frame.to_global(Vector3(-.131,expected.y-press.DIE+0.0375,0.386))
		if not orbit:
			for face in [bed,die]:
				var hit := preload("res://orbit_pick.gd").new().pick(game.island,game.camera,game.screen_point(face))
				assert(hit.distance_to(face)<0.001,"Press occluded at frame %d, hit %s, expected %s"%[i,hit,face])
		if trace:
			var point: Vector2 = game.screen_point(press.frame.to_global(expected))
			var anvil: Vector2 = game.screen_point(bed)
			var tool: Vector2 = game.screen_point(die)
			trace.store_line("%d,%.4f,%.4f,%d,%.4f,%.4f,%.4f,%.4f"%[i,point.x,point.y,int(crossing),anvil.x,anvil.y,tool.x,tool.y])
		if orbit and i<210:
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(folder.path_join("%03d.jpg"%i),0.98)==OK)
		if record: await process_frame
	assert(strikes>=3 and still>=35)
	var voice: int = game.voice
	game.yaw += PI
	game.update_camera()
	game.sound_press(3)
	assert(game.voice==voice)
	game.yaw -= PI
	game.update_camera()
	# Side-to-side anvil hits must not drag later centered cues with them.
	for x in [160.,1120.,640.]:
		var bed: Vector3 = press.frame.to_global(Vector3(0,press.BED,.325))
		game.pan(Vector2(x-game.screen_point(bed).x,0))
		game.sound_press(3)
		assert(is_equal_approx(game.panners[voice].pan,(x-640.)/1280.))
		voice = (voice+1)%3
		assert(game.voice==voice)
	game.play_sound(game.SEAT)
	assert(game.panners[voice].pan==0.)
	if not record and not orbit: check_idle()
	voice = game.voice
	s.muted = true
	game.sound_press(3)
	assert(game.voice==voice)
	assert(not press.strikes(0,10,0.5) and not press.strikes(10,0,DT))
	print("PASS: 720 press poses, ",strikes," strikes, ",still," stalled frames and restart")
	game.free()
	assert(AudioServer.bus_count==buses)
	await process_frame
	await create_timer(0.4).timeout
	quit()

func check_twin(folder: String):
	var panel = game.hud.production
	var s = game.state
	game.focus = press.frame.to_global(Vector3(0,1.08,.23))
	game.yaw = press.frame.get_parent().rotation.y
	game.pitch = .33
	game.zoom = game.CLOSE_ZOOM
	game.update_camera()
	var moving := AABB()
	for part in press.auxiliary.get_children():
		moving = part.get_aabb()
	assert(is_equal_approx(moving.position.y,-press.DIE))
	# The moving tool must clear both the fixed die and its stem.
	assert(press.auxiliary.position.x+moving.position.x>.027)
	for twin in [true,false]:
		var rendered := folder!="" and DisplayServer.get_name()!="headless"
		if rendered:
			game.hud.show()
			await RenderingServer.frame_post_draw
		var down := InputEventMouseButton.new()
		down.button_index = MOUSE_BUTTON_LEFT
		down.pressed = true
		down.position = game.screen_point(press.frame.to_global(Vector3(0,press.BED-.03,.4)))
		game._input(down)
		assert(panel.selecting())
		if rendered:
			game.hud.queue_redraw()
			await RenderingServer.frame_post_draw
			if twin: assert(root.get_texture().get_image().save_png(folder.path_join("choose.png"))==OK)
			game.hud.hide()
		down.pressed = false
		down.position = panel.choice(twin).get_center()
		game._input(down)
		assert(s.twin_press==twin and not panel.selecting())
		press.clutch(twin,.25)
		for j in 720:
			var angle := TAU*j/720
			press.sample(angle,-angle)
			var bottom: float = press.auxiliary.position.y-press.DIE
			var gap: float = bottom-press.BED
			var expected: float = press.THROW*(1-cos(angle))+(0. if twin else press.RECESS)
			assert(absf(gap-expected)<.000001)
			assert(absf(press.plunger.position.y-press.plunger.scale.y*.175-bottom-.075)<.000001)
		if rendered:
			await RenderingServer.frame_post_draw
			var image: Image = root.get_texture().get_image()
			var front: Vector3 = press.auxiliary.to_global(Vector3(0,-press.DIE+.039,.061))
			var center: Vector2 = game.screen_point(front)
			var paint := image.get_pixelv(Vector2i(center.round()))
			assert(paint.g>paint.r+.08 and paint.b>paint.r+.08, "Teal die face hidden at "+str(center))
			assert(image.save_png(folder.path_join("twin.png" if twin else "single.png"))==OK)
	# Fit an automatic cam from the selector on the plinth. Its detents
	# must clear the travelling die and remain on the front of the press.
	game.focus = press.frame.to_global(Vector3(0,.87,.23))
	game.update_camera()
	var grab := InputEventMouseButton.new()
	grab.button_index = MOUSE_BUTTON_LEFT
	grab.pressed = true
	grab.position = game.screen_point(press.selector.to_global(Vector3(0,0,.032)))
	game._input(grab)
	assert(panel.selecting())
	grab.pressed = false
	grab.position = panel.cam_box(3).get_center()
	game._input(grab)
	assert(s.press_cam==3)
	for j in 18:
		press.clutch(s.twin_press,1./60,s.press_cam)
		assert(absf(press.selector.position.x)<=1.5*press.NOTCH+.00001)
	assert(is_equal_approx(press.selector.position.x,1.5*press.NOTCH))
	if folder and DisplayServer.get_name()!="headless":
		press.sample(0.,0.)
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(folder.path_join("cam.png"))==OK)
	s.twin_press = false
	press.clutch(false,.25)
