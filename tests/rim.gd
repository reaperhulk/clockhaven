extends "res://tests/route.gd"
## Back-drive every unfunded district using screen coordinates, including
## the wrap from +PI to -PI, and verify the powered takeover.
func point(angle: float) -> Vector2:
	return game.rim_center()+game.rim_radius()*Vector2(cos(angle),sin(angle)*sin(game.pitch))

func button(p: Vector2, down: bool):
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = p
	event.pressed = down
	game._input(event)

func move(p: Vector2):
	var event := InputEventMouseMotion.new()
	event.position = p
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._input(event)

# A turning drum alone is insufficient. A project must have deployed
# some of its own geometry by the time the ratchet reaches the stop.
func deployed(layer: Node3D) -> bool:
	for mesh in layer.find_children("*","MeshInstance3D",true,false):
		if not mesh.is_visible_in_tree() or mesh.mesh is QuadMesh: continue
		var box: AABB = mesh.global_transform*mesh.get_aabb()
		if box.size.length()>0.35: return true
	return false

# A shaft stroke can slide a finished part without resizing it. Count
# only visible movement and leave the scene at the player's hand stop.
func sliding(assembly, fraction: float, restore: float) -> bool:
	if assembly.slides.is_empty(): return false
	assembly.sample(fraction-0.005)
	var positions := {}
	for sled in assembly.slides:
		var part: Node3D = sled[0]
		if part.is_visible_in_tree(): positions[part] = part.position
	assembly.sample(fraction+0.005)
	var moved := false
	for part in positions:
		if part.is_visible_in_tree() and part.position.distance_to(positions[part])>0.00001:
			moved = true
	assembly.sample(restore)
	return moved

func paid_lift(gallery: String):
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,1,0,0]
	s.brass = 200
	game.island.populate(s)
	game._process(2)
	game.fly_to(1)
	settle()
	var line = game.island.districts.lines[1]
	drag(line.origin,line.ports[1])
	game._process(0.4)
	assert(s.progress(4)>0 and s.turn_rim(1,1)==0)
	drag(line.ports[1],line.origin)
	game._process(0)
	assert(game.rim_ready() and s.couplings[0]==0)
	var cash: float = s.brass
	var motor: float = s.output_angle
	var input: float = s.turns[0][1]
	var initial: float = s.progress(4)
	# Pinch onto a partly built rim, keep the same pickup point and
	# ignore stray trackpad scroll events while the grip is engaged.
	assert(game.hud.hub_in_view())
	var pickup := point(2.85)
	var size: float = game.zoom
	var pinch := InputEventMagnifyGesture.new()
	pinch.position = pickup
	pinch.factor = 1.3
	game._input(pinch)
	assert(game.zoom<size and point(2.85).distance_to(pickup)<0.01)
	assert(not game.hud.hub_in_view())
	button(pickup,true)
	var scroll := InputEventPanGesture.new()
	scroll.delta = Vector2(0,1)
	scroll.position = pickup
	game._input(scroll)
	assert(game.turning_rim==1 and is_equal_approx(game.zoom,size/1.3))
	for i in range(1,16):
		game.refill_rim(1./30)
		move(point(2.85+i*0.1))
	# Retracing the same arc across the angular seam earns no shaft travel.
	for i in range(14,0,-1): move(point(2.85+i*0.1))
	for i in range(1,16):
		game.refill_rim(1./30)
		move(point(2.85+i*0.1))
	game._process(0)
	assert(absf(s.progress(4)-initial-1.5/16)<0.0001)
	assert(absf(s.turns[0][1]-input-1.0)<0.0001 and s.turns[0][0]==0)
	assert(cash==s.brass and motor==s.output_angle)
	assert(game.rim_ready() and s.couplings[0]==0)
	if gallery:
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(gallery.path_join("manual-terraces.png"))==OK)
	for i in range(16,60):
		game.refill_rim(1./30)
		move(point(2.85+i*0.1))
	button(point(2.85+5.9),false)
	pinch.factor = 1.0/1.3
	game._input(pinch)
	assert(is_equal_approx(game.zoom,size) and point(2.85).distance_to(pickup)<0.01)
	assert(game.hud.hub_in_view())
	game._process(0)
	assert(not game.rim_ready() and is_equal_approx(s.progress(4),s.HAND_LIMIT))
	drag(line.origin,line.ports[0])
	assert(s.couplings[0]==1 and s.brass==cash)
	game._process(0.4)
	drag(line.ports[0],line.origin)
	assert(s.progress(4)>s.HAND_LIMIT and s.turn_rim(1,TAU)==0)
	await check_hidden_hub(line,gallery)
	game.free()

func check_hidden_hub(line, gallery: String):
	var s = game.state
	for hz in [30,60,144]:
		var attached: bool = s.couplings[0]!=0
		var hidden := Vector2(640,750)
		game.pan(hidden-game.screen_point(line.origin))
		var grip: Vector2 = game.screen_point(line.ports[0])
		print("Hidden hub grip ",grip," at ",hz)
		assert(not game.hud.hub_in_view() and game.pivot_area(grip))
		button(grip,true)
		assert(game.connected_drag==1 and game.releasing==attached)
		var focus: Vector3 = game.focus
		move(grip+Vector2(1,1))
		game._process(0.02)
		assert(game.focus==focus)
		var arrow: Vector2 = game.pair_target(hidden)
		move(arrow)
		if gallery and hz==60:
			game.hud.queue_redraw()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(gallery.path_join("bridge-arrow.png"))==OK)
		var previous := Vector2.ZERO
		for frame in hz/2:
			game._process(1.0/hz)
			assert(game.pair_shift.distance_to(previous)<640.0/hz)
			previous = game.pair_shift
			assert(game.connected_drag==1 and game.releasing==attached)
			assert(game.screen_point(line.ports[0]).distance_to(grip+game.pair_shift)<0.01)
		var hub: Vector2 = game.screen_point(line.origin)
		assert(game.hud.hub_in_view() and hub.distance_to(arrow)<0.01)
		assert((s.couplings[0]!=0)==attached)
		var cash: float = s.brass
		button(arrow,false)
		assert(s.couplings[0]==(0 if attached else 1))
		assert(game.pair_shift==Vector2.ZERO and game.pair_pan==Vector2.ZERO)
		assert(s.brass==cash)
	# Cancelling in mid-pan leaves the new framing and the coupling intact.
	game.pan(Vector2(640,750)-game.screen_point(line.origin))
	button(game.screen_point(line.ports[0]),true)
	move(Vector2(640,686))
	game._process(0.1)
	assert(game.pair_progress>0 and game.pair_progress<1)
	var pivot: Vector3 = game.focus
	button(Vector2(830,480),false)
	game._process(0.3)
	assert(game.focus==pivot and s.couplings[0]==1 and not game.connected_drag)

func check_bridge_plates(line, slot: int, shaft: float, motor := 0):
	for j in 2:
		assert((line.shafts[j].position.z==0)==(motor==j+1))
		var pin: MeshInstance3D = line.positioners[j]
		assert(pin.visible==(slot==j+1))
		if pin.visible:
			assert(pin.mesh==line.selector_castings[int(motor==slot)])
			assert((pin.get_aabb().end.y>0.17)==(motor==slot))
		var gap: float = line.drums[j].global_position.distance_to(line.plates[j].global_position)
		assert(absf(gap-(0.0 if j+1==slot else line.RETURN_GAP))<0.00001)
		assert(absf(angle_difference(line.drums[j].rotation.z,-shaft))<0.00001)

func run():
	var gallery := OS.get_environment("RIM_CAPTURE_DIR")
	if gallery:
		assert(DisplayServer.get_name()!="headless")
		DirAccess.make_dir_recursive_absolute(gallery)
	await paid_lift(gallery)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	game.island.populate(s)
	game._process(2)
	for region in range(1,6):
		var k := region-1
		var id := region+3
		game._process(8)
		assert(not game.island.districts.deploying.has(region))
		game.fly_to(region)
		settle()
		var line = game.island.districts.lines[region]
		for step in s.PROJECTS[k].size():
			s.brass = 0
			if region==1 and step==0:
				if gallery:
					game.hud.queue_redraw()
					await RenderingServer.frame_post_draw
					await RenderingServer.frame_post_draw
					assert(root.get_texture().get_image().save_png(gallery.path_join("first-pair.png"))==OK)
				for slot in [2,1]:
					assert(game.hud.first_pair(s))
					drag(line.ports[slot-1],line.origin)
					assert(s.order==1 and s.ordered_slot==slot and not game.hud.first_pair(s))
					if slot==2:
						drag(line.ports[1],line.origin)
						assert(s.order==0)
			else:
				game.build_project(step,1)
			game._process(0)
			var source: float = line.returns[0].rotation.z
			var idle: float = line.returns[1].rotation.z
			var start: float = s.shafts[k]
			var old: float = s.turns[k][0]
			var angle: float = s.output_angle
			var initial := 2.85 if region not in [2,3] else -0.25
			button(point(initial),true)
			assert(game.turning_rim==region,"Missed rim in "+s.REGIONS[region])
			move(point(initial-0.1))
			assert(s.shafts[k]==start)
			move(game.rim_center())
			move(point(initial))
			assert(s.shafts[k]==start)
			# A burst spanning an entire revolution, including a release
			# and new grip, must share one frame on an unpaid plan.
			game.refill_rim(1./30)
			for j in 32:
				move(point(initial+(j+1)*TAU/32))
			assert(game.dial_slip>6)
			button(point(initial),false)
			assert(game.dial_slip==0 and not is_finite(game.rim_pickup))
			button(point(initial),true)
			assert(game.turning_rim==region)
			move(point(initial+.6))
			var rate := 4.2 if region==2 and step==2 else 4.0
			assert(is_equal_approx(s.shafts[k]-start,rate/30),str(s.shafts[k]-start))
			button(point(initial+.6),false)
			button(point(initial),true)
			var remaining: float = .9-(s.shafts[k]-start)
			for j in range(1,10):
				game.refill_rim(1./30)
				move(point(initial+j*remaining/9))
			button(point(initial+remaining),false)
			game._process(0)
			check_bridge_plates(line,1,start+0.9)
			assert(absf(angle_difference(source,line.returns[0].rotation.z)+0.9)<0.0001)
			assert(line.returns[1].rotation.z==idle)
			assert(absf(s.prepared[k]-0.9)<0.0001)
			assert(absf(s.turns[k][0]-old-1.35)<0.0001)
			assert(absf(s.shafts[k]-start-0.9)<0.0001)
			assert(s.brass==0 and s.output_angle==angle and not s.jobs.has(id))
			var before: float = s.progress(id)
			game.uncouple()
			game._process(0)
			# The open Orrery retains its hand fork with the motor isolated.
			check_bridge_plates(line,1 if region==2 and step==2 else 0,s.shafts[k])
			assert(s.progress(id)==before and not s.order)
			game.build_project(step,2)
			button(point(initial),true)
			for j in range(1,121):
				game.refill_rim(1./30)
				move(point(initial+j*0.1))
			game._process(0)
			check_bridge_plates(line,2,s.shafts[k])
			assert(absf(angle_difference(idle,line.returns[1].rotation.z+s.shafts[k]-start-0.9))<0.0001)
			assert(absf(s.progress(id)-s.HAND_LIMIT)<1e-7)
			assert(s.turn_rim(region,TAU)==0 and not game.rim_ready())
			var layer = game.island.districts.lifts[region][step][0]
			# Every tenth of shaft travel must still drive an operation.
			var assembly = game.island.districts.lifts[region][step][1]
			var strokes = assembly.strokes
			for j in 10:
				var fraction := (j+0.5)/10.0
				assert(strokes.any(func(op): return op[1]<=fraction and op[2]>=fraction) or
					assembly.retracting.any(func(op): return op[1][0]<=fraction and op[1][1]>=fraction) or
					sliding(assembly,fraction,s.progress(id)),
					"Idle lift at %s in %s" % [fraction,s.PROJECTS[k][step]])
			assert(deployed(layer),s.PROJECTS[k][step]+" invisible at hand stop")
			if gallery:
				game.update_camera()
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var frame := root.get_texture().get_image()
				if region==1 and step==0:
					var error := preload("res://tests/motion.gd").marker_error(game,frame)
					print("Hand stop marker error ",error," degrees")
					assert(error<4.0)
				var path := gallery.path_join("rim-%s-%d.png" % [s.REGIONS[region],step+1])
				assert(frame.save_png(path)==OK)
			for j in 2:
				assert(is_equal_approx(line.shafts[j].position.z,-line.GAP))
				assert(is_equal_approx(line.sleeves[j].rotation.z,line.wheels[j][0].rotation.y))
			var pin: float = line.wheels[1][0].rotation.y
			var rim: float = game.island.cranks[id].rotation.y
			var saved: float = s.shafts[k]
			s.brass = s.order_price()
			game._process(0.00001)
			move(point(initial+0.2))
			button(point(initial+0.2),false)
			assert(s.jobs.has(id) and s.prepared[k]==0 and not s.order)
			check_bridge_plates(line,2,s.shafts[k],2)
			assert(absf(s.progress(id)-s.HAND_LIMIT)<0.0001)
			assert(absf(s.shafts[k]-saved)<0.0001 and s.brass<1)
			assert(absf(wrapf(pin-line.wheels[1][0].rotation.y,-PI,PI))<0.0001)
			assert(absf(wrapf(rim-game.island.cranks[id].rotation.y,-PI,PI))<0.0001)
			# Keep the current pair live throughout a shift preview. If
			# construction finishes with the pointer down, the release
			# belongs to that job and must never purchase its successor.
			var target: Vector2 = game.screen_point(line.wheels[0][step%2].position)
			button(game.screen_point(line.wheels[1][step%2].position),true)
			move(target)
			game._process(0.1)
			assert(game.connected_drag==region and game.releasing)
			assert(is_equal_approx(line.shafts[0].position.z,-line.GAP))
			assert(is_zero_approx(line.shafts[1].position.z))
			assert(s.couplings[k]==2 and s.shafts[k]>saved)
			if gallery and region==1 and step==0:
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				assert(root.get_texture().get_image().save_png(gallery.path_join("shift-preview.png"))==OK)
			game._process(180)
			var cash: float = s.brass
			button(target,false)
			assert(not s.order and s.brass==cash,"A shift started the next project")
			assert(not s.jobs.has(id))
			if region==2 and step==1:
				assert(s.open_orrery(2) and not s.prepared[k] and game.rim_ready())
				assert(game.island.cranks.has(id) and game.island.cranks[id].visible)
			else:
				assert(not game.island.cranks.has(id))
			settle()
		assert(s.complete(region))
	print("PASS: manual assembly, ratchet, refitting and automatic takeover across 18 lifts")
	quit()

# Exercise the projected controls and both ratio labels together.
# Freeze the motor while testing each pickup, then resume the stroke.
func survey_drive(kind: String, pinion: Node3D, grip: Callable):
	var district: int = game.region
	var old := Vector3(game.pitch,game.yaw,game.zoom)
	var s = game.state
	var h = game.hud
	var line = game.island.districts.lines[district]
	var eye := preload("res://orbit_pick.gd").new()
	var tested := 0
	var rear := 0
	for zoom in [old.z,11.0,16.0,22.0]:
		game.zoom = zoom
		for pitch in [0.30,0.40,0.60,0.82,1.1,1.35]:
			game.pitch = pitch
			for yaw in range(-180,180,5):
				game.yaw = deg_to_rad(yaw)
				game.update_camera()
				if kind=="globe" and game.gate_blocked(): continue
				if kind=="sail" and not game.sail_ready(): continue
				if kind=="pinion" and not game.pinion_clear():
					assert(not game.on_roof_pinion(grip.call()))
					continue
				var path := PackedVector2Array()
				for i in 17:
					var t := i/16.0
					match kind:
						"pinion": path.append(grip.call(t*s.pinion_remaining(district)))
						"collar","roof": path.append(game.dial_mark(t*s.dial_remaining(district)/3))
						"globe": path.append(game.gate_mark(lerpf(s.progress(5),s.GLOBE_STOP,t)))
						"sail": path.append(game.sail_mark(t*s.sail_remaining()))
				var p := path[0]
				assert(Rect2(0,105,1280,599).has_point(p))
				assert(h.target(p)=="rim" and not h.torque_panel().grow(14).has_point(p))
				var prior := Rect2()
				for j in 2:
					var tip: Vector2 = game.screen_point(line.ports[j])
					var axis: Vector2 = (tip-game.screen_point(line.ports[1-j])).normalized()
					var badge: Rect2 = h.fitting_rect(tip,axis,h.pair_outline(line,j))
					assert(badge.has_area() and not badge.intersects(prior))
					for point in path: assert(not badge.grow(14).has_point(point))
					prior = badge
				if kind=="pinion" and game.camera.basis.z.z<0:
					rear += 1
					if zoom==old.z:
						# No nearer tower surface may hide the guided tooth.
						var point := pinion.to_global(Vector3.BACK*0.29+Vector3.UP*(0.035 if district==1 else 0.053))
						var hit := eye.pick(game.island.districts.docks[district],game.camera,p)
						assert(eye.found and absf((hit-point).dot(game.camera.basis.z))<0.03)
				button(p,true)
				match kind:
					"pinion": assert(game.turning_pinion)
					"globe": assert(game.gate_start>=0)
					"collar","roof": assert(game.turning_dial and not game.turning_pinion)
					"sail": assert(game.pulling_sail)
				button(p,false)
				tested += 1
	if kind=="pinion": assert(rear>=320 and tested>=1160)
	assert(tested>500)
	print("Windmill " if district==1 else "Starwatch ",kind," | ",tested," pickups",(" | %d rear views"%rear) if rear else "")
	game.pitch = old.x
	game.yaw = old.y
	game.zoom = old.z
	game.update_camera()

# Start inside the enamel handle and aim for the gold ring with an
# integer-pixel mouse. Try both tracing the guide and pulling straight.
func roof_strokes():
	var original = game.state
	var region: int = game.region
	var yaw: float = game.yaw
	var pitch: float = game.pitch
	var count := 0
	var settle_ms := 0.
	var screen: Transform2D = root.get_screen_transform()
	var canvas := screen.affine_inverse()
	for tilt in [.35,.68,1.09]:
		game.pitch = tilt
		for degrees in range(-180,180,30):
			game.yaw = deg_to_rad(degrees)
			game.update_camera()
			for hz in [30,60,120,144]:
				for chord in [false,true]:
					for offset in [Vector2.ZERO,Vector2(5,3),Vector2(-4,-4)]:
						var s = original.simulation_copy()
						game.state = s
						game.refill_rim(1./hz)
						var left: float = s.dial_remaining(region)*s.dial_ratio(region)
						var start: Vector2 = canvas*(screen*(game.dial_mark()+offset)).round()
						var goal: Vector2 = game.dial_mark(left)
						var path := PackedVector2Array()
						var frames: int = hz if region==1 else roundi(2.4*hz)
						for j in range(1,frames+1):
							var t: float = float(j)/frames
							var p: Vector2 = start.lerp(goal,t) if chord else game.dial_mark(left*t)+offset*(1.-t)
							path.append(canvas*(screen*p).round())
						button(start,true)
						assert(game.turning_dial)
						for p in path:
							move(p)
							game.refill_rim(1./hz)
							if not game.dial_ready(): break
						# The last pixel can span one more frame at 144 Hz.
						if game.dial_ready() and game.crank_pending>0:
							game.refill_rim(1./hz)
							settle_ms = maxf(settle_ms,1000./hz)
						count += 1
						assert(not game.dial_ready(),str([tilt,degrees,hz,chord,offset,s.dial_remaining(region),game.crank_pending]))
						assert(s.couplings[region-1]==1)
						button(path[-1],false)
	game.state = original
	game.yaw = yaw
	game.pitch = pitch
	game.update_camera()
	print(original.job_name(region+3)," | ",screen.x.x,"x | ",count," whole-pixel roof strokes | peak settling ms ",settle_ms)
	# A single flick must slip. Resting at the stop cannot feed more travel.
	var s = original.simulation_copy()
	game.state = s
	var end: Vector2 = game.dial_mark(s.dial_remaining(region)*s.dial_ratio(region))
	button(game.dial_mark(),true)
	var shaft: float = s.shafts[region-1]
	move(end)
	var travel: float = s.shafts[region-1]-shaft
	assert(travel>0 and travel<=(.14 if region==2 else .42)+.00001)
	for i in 30:
		game.refill_rim(1./60)
		move(end)
	assert(game.dial_ready() and s.shafts[region-1]==shaft+travel)
	button(end,false)
	game.state = original

func roof_photo(name: String):
	var folder := OS.get_environment("ROOF_SHOTS")
	if not folder: return
	DirAccess.make_dir_recursive_absolute(folder)
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(folder.path_join(name+".png"))==OK)
