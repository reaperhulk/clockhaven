extends "res://tests/rim.gd"
## Drive the installed dial through pointer events. Project a point on
## the actual inlay to check the HUD with each change in drive speed.
var film := OS.get_environment("ZODIAC_FILM")
var cursor
var frame := 0
var index: Node3D
var face: Node3D
var dock: Node3D
var target: Vector2
var trace: FileAccess

func mark() -> Vector2:
	var hour: int = game.zodiac_hour()
	var tick := Vector3(0,0.07 if hour else 0.11,1.91).rotated(Vector3.UP,hour*TAU/12)
	return game.screen_point(index.to_global(tick))

func sample(p: Vector2, down: bool):
	game._process(1.0/24)
	var s = game.state
	assert(absf(wrapf(index.rotation.y+s.shafts[4]/5,-PI,PI))<0.0001)
	assert(index.rotation.y==face.rotation.y)
	assert(mark().distance_to(game.dial_mark())<0.01)
	if game.dial_ready():
		assert(target.distance_to(game.dial_mark(s.dial_remaining(5)/5))<0.01)
	if not film: return
	cursor.show_at(p,down)
	await RenderingServer.frame_post_draw
	var c: Vector2 = game.screen_point(dock.to_global(Vector3.UP*1.785))
	var x: Vector2 = game.screen_point(dock.to_global(Vector3(1,1.785,0)))-c
	var z: Vector2 = game.screen_point(dock.to_global(Vector3(0,1.785,1)))-c
	trace.store_csv_line(PackedStringArray([frame,c.x,c.y,x.x,x.y,z.x,z.y,s.shafts[4],int(down)]))
	assert(root.get_texture().get_image().save_jpg(film.path_join("%03d.jpg"%frame),0.96)==OK)
	frame += 1

func plan(step: int):
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,step]
	game.island.populate(s)
	game.fly_to(5)
	settle()
	var d = game.island.districts
	dock = d.docks[5]
	index = dock.find_child("ZodiacIndex",true,false)
	face = dock.find_child("ZodiacFace",true,false)
	var line = d.lines[5]
	s.brass = 0
	drag(line.origin,line.ports[0])
	assert(s.order==5 and s.turn_rim(5,TAU*2)==s.hand_stop(5))

# Sweep the actual raised bands, carrier and spires. Cast from just
# above the tick to avoid counting its own enamel as an obstruction.
func check_hour_views(project: int):
	plan(project)
	var s = game.state
	var stops := 10 if project==2 else 8
	if project==2:
		s.brass = s.order_price()
		s.advance(0.01,5)
		assert(s.jobs.has(8) and not s.couplings[4])
	else:
		s.brass = 75000
	var hours := []
	var blocked := 0
	for step in stops+1:
		game._process(0)
		var faces := PackedVector3Array()
		for mesh in dock.find_children("*","MeshInstance3D",true,false):
			if not mesh.is_visible_in_tree() or mesh.mesh is QuadMesh: continue
			faces.append_array(mesh.global_transform*mesh.mesh.get_faces())
		var hull := TriangleMesh.new()
		assert(hull.create_from_faces(faces))
		for j in 24:
			game.yaw = j*TAU/24
			var hour: int = game.zodiac_hour()
			if step==0: hours.append(hour)
			assert(hour==hours[j])
			var point := Vector3(0,0.07 if hour else 0.11,1.91).rotated(Vector3.UP,hour*TAU/12)
			var tick := index.to_global(point)
			var original := index.to_global(Vector3(0,0.11,1.91))
			for pitch in [0.28,0.5,0.85,1.3]:
				game.pitch = pitch
				game.update_camera()
				var dir: Vector3 = game.camera.basis.z
				if hull.intersect_ray(original+dir*0.002,dir): blocked += 1
				assert(not hull.intersect_ray(tick+dir*0.002,dir))
				assert(game.screen_point(tick).distance_to(game.dial_mark())<0.01)
				if step<stops:
					assert(game.on_dial_handle(game.screen_point(tick).round()))
					assert(game.hud.fitting_path().size()==17)
		if step<stops: assert(is_equal_approx(s.turn_dial(0.19,5),0.19))
	assert(blocked>0 and is_equal_approx(s.progress(8),s.DIAL_STOP if project==2 else s.SPIRE_STOP))
	print(s.PROJECTS[4][project]," | ",(stops+1)*96," clear hour marks | fixed index hidden in ",blocked)
	game.free()

# Project the actual inlay, independent of the input curve. The rendered
# index stays at its starting pose while we advance just the input budget.
func pixel_dials():
	var count := 0
	var funded := 0
	for stage in 3:
		plan(2 if stage==0 else 3)
		var initial = game.state
		initial.brass = initial.tooling_price(5)
		if stage==2:
			initial.turn_dial(2,5)
			initial.brass = initial.SPIRE_FINISH_PRICE
		game._process(0)
		var shaft: float = initial.shafts[4]
		for j in 12:
			game.yaw = j*TAU/12
			var hour: int = game.zodiac_hour()
			var tick := Vector3(0,0.07 if hour else 0.11,1.91).rotated(Vector3.UP,hour*TAU/12)
			for pitch in [0.28,0.6,1.0,1.35]:
				game.pitch = pitch
				game.update_camera()
				for hz in [30,60,120,0]:
					# Also fund the lift mid-stroke at 60 Hz. A funded
					# lift extends the first stop from 35% to 50% or 45%.
					var paying: bool = hz==0
					if paying and stage==2: continue
					var dt: float = 1.0/(60 if paying else hz)
					var span := (1.9 if stage==0 else 1.52) if paying else 0.76
					var frames := ceili(span/dt)
					for k in 5:
						var s = initial.simulation_copy()
						game.state = s
						var offset := Vector2.ZERO if not k else 8*Vector2.from_angle(k*PI/2)
						var p: Vector2 = (game.screen_point(index.to_global(tick))+offset).round()
						game.refill_rim(dt)
						button(p,true)
						assert(game.ellipse_grip and not s.couplings[4])
						for i in range(1,frames+1):
							if paying and i==20:
								var before: float = s.shafts[4]
								s.brass = s.order_price()
								s.advance(0.01,5)
								assert(s.jobs.has(8) and s.shafts[4]==before and not s.couplings[4])
								funded += 1
							var t := float(i)/frames
							var pt := index.to_global(tick.rotated(Vector3.UP,-span*t))
							p = (game.screen_point(pt)+offset*(1-t)).round()
							game.refill_rim(dt)
							game.drag_rim(p)
							if not game.turning_dial: break
						button(p,false)
						assert(is_equal_approx(s.shafts[4]-shaft,span*5))
						assert(not game.dial_ready() and s.couplings[4]==int(paying))
						count += 1
						game.state = initial
		game.free()
	assert(count==2640 and funded==480)
	print("Zodiac | ",count," pixel strokes including ",funded," payment handoffs")

# Cross the threshold, reverse on the ratchet and either reach the
# unpaid stop or carry the same pointer through automatic engagement.
func planned_dial(step: int, crossing: bool):
	plan(step)
	var s = game.state
	var price: int = s.tooling_price(5)
	assert(price==(36500 if step==2 else 47500))
	s.brass = price-1
	game._process(0)
	assert(not game.dial_ready() and s.turn_dial(1,5)==0)
	s.speed = s.steady_speed(s.drive)
	game._process(0.01)
	assert(s.brass>=price and game.dial_ready() and game.on_dial_handle(mark()))
	var hour: int = game.zodiac_hour()
	var start: float = s.shafts[4]
	var goal: Vector2 = game.dial_mark(s.dial_remaining(5)/5)
	var folder := OS.get_environment("DIAL_PLAN")
	if folder and not crossing:
		DirAccess.make_dir_recursive_absolute(folder)
		game.hud.queue_redraw()
		await photo(folder,step*10)
	button(mark(),true)
	assert(game.turning_dial and game.turning_rim==5)
	for i in 26:
		game._process(1.0/60)
		# Reverse three steps. The pawl holds until the pointer catches up.
		var angle := 0.04*(i+1 if i<6 else (11-i if i<9 else i-5))
		move(game.dial_mark(angle-(s.shafts[4]-start)/5))
		game._process(0)
		var travel: float = s.shafts[4]-start
		assert(absf(travel-minf(3.8,0.2*(i+1 if i<6 else maxi(6,i-5))))<0.0001)
		assert(mark().distance_to(game.dial_mark())<0.01)
		assert(absf(wrapf(index.rotation.y+s.shafts[4]/5,-PI,PI))<0.0001)
		if crossing and i==11:
			s.brass = s.order_price()
			game._process(0.01)
			assert(s.jobs.has(8) and not s.couplings[4] and game.turning_dial)
			assert(hour==game.zodiac_hour())
			assert(is_equal_approx(s.shafts[4],start+travel))
			# Flick through the extended stop. Even with the clutch's
			# full budget, only 0.14 dial radians can pass in one frame.
			var stop: Vector2 = game.dial_mark(s.dial_remaining(5)/5)
			move(stop)
			var held: float = s.shafts[4]
			assert(held>start+travel and held<=start+travel+0.14*5+0.00001)
			assert(game.ellipse_grip and game.orbit_grip.least==0)
			for tick in 6:
				game._process(1.0/60)
				move(stop)
				assert(s.shafts[4]==held)
			button(stop,false)
			assert(s.couplings[4]==1 and not game.turning_dial)
			game._process(0.25)
			assert(s.shafts[4]>held)
			break
		if not game.dial_ready():
			assert(not game.turning_dial and goal.distance_to(mark())<0.01)
			assert(s.order==5 and is_equal_approx(s.progress(8),s.ZODIAC_SEAT))
			button(mark(),false)
			game._process(0)
			if folder:
				game.hud.queue_redraw()
				await photo(folder,step*10+1)
			s.cancel_order()
			assert(s.stage(5,2) and s.turn_dial(1,5)==0)
			if step==3:
				assert(s.spire_stage(5) and s.tooling_price(5)==59000)
				s.brass = 74999
				game._process(0)
				assert(not game.dial_ready() and s.turn_dial(1,5)==0)
				s.brass = 75000
				game._process(0)
				assert(game.dial_ready() and game.on_dial_handle(mark()))
				await photo(folder,32)
				var before: float = s.shafts[4]
				var stop: Vector2 = game.dial_mark(s.dial_remaining(5)/5)
				button(mark(),true)
				for tick in 20:
					game._process(1.0/60)
					move(game.dial_mark(0.04))
					game._process(0)
					if not game.turning_dial: break
				button(mark(),false)
				assert(not game.dial_ready() and s.order==5 and s.brass>=75000)
				assert(is_equal_approx(s.progress(8),s.SPIRE_STOP))
				assert(is_equal_approx(s.shafts[4]-before,3.8) and stop.distance_to(mark())<0.01)
				await photo(folder,33)
			s.brass = s.order_price()
			game._process(0.01)
			assert(s.couplings[4]==2 and game.dial_ready()==(step==2))
			assert(absf(s.progress(8)-(s.SPIRE_STOP if step==3 else s.ZODIAC_SEAT))<0.002)
			break
	assert(s.jobs.has(8))
	game.free()

func cradle_mark(pin: Node3D, radians := 0.0) -> Vector2:
	var tip := Vector3(0,0.14,0.333).rotated(Vector3.UP,radians)
	return game.screen_point(pin.to_global(tip))

# Measure the major axis of the projected outer stud circle at the
# default camera position. The minor axis depends on the tilt.
func cradle_size() -> Vector2:
	var axis: Node3D = game.island.districts.celestial_axis
	var edge := axis.global_basis.y.cross(game.camera.basis.z).normalized()
	var radius: float = axis.global_basis.x.length()*game.Outer.RING_RADIUS
	var center: Vector2 = game.screen_point(axis.global_position)
	return Vector2(2*center.distance_to(game.screen_point(axis.global_position+radius*edge)),center.y)

func check_pinion_views(pin: Node3D) -> int:
	var eye := preload("res://orbit_pick.gd").new()
	var pose := Vector2(game.yaw,game.pitch)
	var checked := 0
	for pitch in [0.28,0.6,1.14,1.4]:
		game.pitch = pitch
		for j in 24:
			game.yaw = j*TAU/24
			game.update_camera()
			var tip := pin.to_global(Vector3(0.012,0.14,0.333))
			var hit := eye.pick(game.island,game.camera,game.screen_point(tip))
			assert(eye.found and hit.distance_to(tip)<0.005)
			assert(game.on_roof_pinion(cradle_mark(pin).round()))
			checked += 1
	game.yaw = pose.x
	game.pitch = pose.y
	game.update_camera()
	return checked

func check_cradle(crossing: bool):
	plan(2)
	var s = game.state
	var pin: Node3D = game.island.districts.roof_pins[5]
	# An already wealthy player still has to seat the dial.
	s.brass = 49000
	assert(not game.early_pinion() and s.turn_pinion(1,5)==0)
	s.brass = 48999
	assert(is_equal_approx(s.turn_dial(2,5),0.76))
	game._process(0)
	assert(s.cradle_stage(5) and not game.early_pinion() and s.turn_pinion(1,5)==0)
	s.brass = 49000
	game._process(0)
	assert(game.early_pinion() and not game.dial_ready())
	var pickup := cradle_size()
	var initial := pin.rotation.y
	var goal := cradle_mark(pin,3.8)
	var start: float = s.shafts[4]
	var checked := 0
	var folder := OS.get_environment("DIAL_PLAN")
	if folder: DirAccess.make_dir_recursive_absolute(folder)
	await photo(folder,22)
	button(cradle_mark(pin),true)
	assert(game.turning_pinion and not game.ellipse_grip)
	var peak := 0.0
	var angle := 0.0
	for i in 100:
		game._process(1.0/60)
		angle += -0.05 if i>=9 and i<14 else 0.05
		peak = minf(3.8,maxf(peak,angle))
		var point := cradle_mark(pin,minf(angle-(s.shafts[4]-start),s.pinion_remaining(5)))
		move(point)
		game._process(0)
		assert(absf(angle_difference(-s.shafts[4]/5,face.rotation.y))<0.0001)
		assert(absf(s.shafts[4]-start-peak)<0.0001)
		assert(absf(angle_difference(initial+peak,pin.rotation.y))<0.0001)
		assert(goal.distance_to(cradle_mark(pin,s.pinion_remaining(5)))<0.01)
		if i==24 and crossing:
			var held: float = s.shafts[4]
			s.brass = s.order_price()
			game._process(0.01)
			assert(not game.turning_pinion and not game.turning_rim and s.couplings[4]==1)
			assert(is_equal_approx(held,s.shafts[4]) and game.dial_ready())
			button(point,false)
			game._process(0.1)
			assert(s.shafts[4]>held)
			break
		if not game.turning_pinion:
			button(point,false)
			break
		if not crossing and i%8==0:
			checked += check_pinion_views(pin)
	if not crossing:
		assert(is_equal_approx(s.progress(8),0.45) and is_equal_approx(s.shafts[4]-start,3.8))
		assert(not game.early_pinion() and not game.turning_pinion)
		await photo(folder,23)
		var release := cradle_size()
		assert(pickup.x>=75 and release.x-pickup.x>=45)
		assert(pickup.y-release.y>=10)
		print("Cradle | %.1f to %.1f px diameter, %.1f px rise"%[pickup.x,release.x,pickup.y-release.y])
		assert(checked==1056)
		print("Cradle | ",checked," clear stripe pickups, reversal and 5:1 phase")
	game.free()

func check_rising_pinion(crossing: bool):
	plan(1)
	var s = game.state
	var pin: Node3D = game.island.districts.roof_pins[5]
	var folder := "" if crossing else OS.get_environment("DIAL_PLAN")
	if folder: DirAccess.make_dir_recursive_absolute(folder)
	s.brass = 32000
	assert(s.turn_pinion(1,5)==0)
	s.brass = 31999
	assert(is_equal_approx(s.turn_dial(2,5),0.62))
	game._process(0)
	assert(s.dial_pinion_stage(5) and not game.early_pinion())
	assert(s.next_tool_price(5)==32000 and s.turn_pinion(1,5)==0)
	var required: float = s.holding(s.LIFTS[4][1][1])
	var speed_pair: float = s.drum_capacity(5,2,true)
	assert(is_equal_approx(speed_pair-required,0.02))
	assert(game.hud.thin_margin(speed_pair,required))
	assert(not game.hud.thin_margin(s.drum_capacity(5,1,true),required))
	assert(not game.hud.thin_margin(required,required))
	await photo(folder,10)
	s.brass = 32000
	game._process(0)
	assert(game.early_pinion() and not game.dial_ready())
	await photo(folder,11)
	var overview: float = game.zoom
	if not crossing:
		if folder: assert(game.hud.hits.has("focus_roof"))
		var key := InputEventKey.new()
		key.pressed = true
		key.keycode = KEY_F
		game._input(key)
		assert(game.roof_focused)
		settle()
		game._process(0)
		await photo(folder,14)
		assert(game.pinion_radius()>70)
		assert(game.screen_point(face.global_position).x>game.hud.torque_panel().end.x+120)
		assert(game.pinion_center().x+game.pinion_radius()+24<1280)
		for j in 36:
			var point: Vector2 = game.pinion_center()+Vector2.from_angle(j*TAU/36)*Vector2(1,game.view_sine)*game.pinion_radius()*.85
			assert(game.hud.target(point)=="rim" and game.on_roof_pinion(point))
	var start: float = s.shafts[4]
	var phase := pin.rotation.y
	var stripe := Vector3(0,0,0.333)
	var goal: Vector2 = game.pinion_center(stripe.rotated(Vector3.UP,3.1),3.1)
	var peak := 0.0
	var angle := 0.0
	var checked := 0
	assert(game.on_roof_pinion(cradle_mark(pin)))
	button(cradle_mark(pin),true)
	assert(game.turning_pinion)
	for i in 80:
		game._process(1.0/60)
		angle += -0.05 if i>=9 and i<14 else 0.05
		peak = minf(3.1,maxf(peak,angle))
		var point: Vector2 = game.pinion_center(stripe.rotated(Vector3.UP,angle-(s.shafts[4]-start)),peak-(s.shafts[4]-start))
		move(point)
		game._process(0)
		assert(absf(s.shafts[4]-start-peak)<0.0001)
		assert(absf(angle_difference(-s.shafts[4]/5,face.rotation.y))<0.0001)
		assert(absf(angle_difference(phase+peak,pin.rotation.y))<0.0001)
		if angle>=peak: assert(cradle_mark(pin).distance_to(point)<0.01)
		if i==24:
			await photo(folder,12)
			if crossing:
				var held: float = s.shafts[4]
				s.brass = s.order_price()
				game._process(0.01)
				assert(not game.turning_pinion and not game.turning_rim and s.couplings[4]==1)
				assert(is_equal_approx(held,s.shafts[4]) and game.dial_ready())
				button(point,false)
				game._process(0.1)
				assert(s.shafts[4]>held)
				break
			button(point,false)
			s.cancel_order()
			assert(s.stage(5,1) and is_equal_approx(s.pinion_remaining(5),3.1-peak))
			button(point,true)
			assert(game.turning_pinion)
		if not game.turning_pinion:
			button(point,false)
			break
		if not crossing and i%8==0:
			checked += check_pinion_views(pin)
	if not crossing:
		assert(is_equal_approx(s.progress(8),0.45) and goal.distance_to(cradle_mark(pin))<0.01)
		assert(not game.early_pinion() and not game.turning_pinion and not game.dial_ready())
		await photo(folder,13)
		assert(checked==864)
		game.focus_roof()
		settle()
		assert(not game.roof_focused and is_equal_approx(game.zoom,overview))
		print("Rising pinion | ",checked," clear stripe pickups, reversal and 5:1 phase")
	game.free()

# Drive a two-second sweep from the model dimensions at the district
# zoom. Repeat with duplicate pixel events removed, as on a real mouse.
func pixel_pinions():
	plan(1)
	var initial = game.state
	initial.brass = 32000
	initial.turn_dial(1,5)
	game._process(0)
	var pin: Node3D = game.island.districts.roof_pins[5]
	var count := 0
	for coalesced in [true,false]:
		for hz in [30,60,120]:
			for pitch in [0.28,0.6,1.02,1.35]:
				for j in 12:
					game.yaw = j*TAU/12
					game.pitch = pitch
					game.update_camera()
					var s = initial.simulation_copy()
					game.state = s
					var p := cradle_mark(pin).round()
					game.refill_rim(1.0/hz)
					button(p,true)
					assert(game.turning_pinion and game.stripe_grip)
					for i in range(1,2*hz+1):
						var angle: float = 3.1*i/(2*hz)
						var world := pin.to_global(Vector3.BACK.rotated(Vector3.UP,angle)*0.333)
						world.y = pin.get_parent().global_position.y+0.255*smoothstep(0,0.50,0.35+angle/31)
						var prev := p
						p = game.screen_point(world).round()
						game.refill_rim(1.0/hz)
						if not coalesced or prev!=p: game.drag_rim(p)
						if not game.turning_pinion: break
					button(p,false)
					assert(is_equal_approx(s.progress(8),s.CRADLE_STOP))
					count += 1
	print("Rising pinion | ",count," whole-pixel strokes at 30, 60 and 120 Hz")
	game.free()

# The final Zodiac stroke remains available if funding outruns the
# copper grip. Never transfer a held pin to the clockwise dial.
func spire_copper(crossing: bool):
	plan(3)
	var s = game.state
	var pin: Node3D = game.island.districts.roof_pins[5]
	s.brass = 58999
	assert(is_equal_approx(s.turn_dial(1,5),0.76))
	game._process(0)
	assert(s.spire_pinion(5) and not game.early_pinion() and s.turn_pinion(1,5)==0)
	s.brass = 59000
	game._process(0)
	var folder := "" if crossing else OS.get_environment("DIAL_PLAN")
	if folder: DirAccess.make_dir_recursive_absolute(folder)
	await photo(folder,34)
	if not crossing:
		game.focus_roof()
		settle()
		game._process(0)
		assert(game.on_roof_pinion(cradle_mark(pin)))
	assert(game.early_pinion() and not game.dial_ready())
	var before: float = s.shafts[4]
	var stop := cradle_mark(pin,1.9)
	button(cradle_mark(pin),true)
	assert(game.turning_pinion)
	for tick in 50:
		game._process(1.0/60)
		var p := cradle_mark(pin,minf(0.05,s.pinion_remaining(5)))
		move(p)
		game._process(0)
		assert(p.distance_to(cradle_mark(pin))<0.01)
		assert(absf(angle_difference(-s.shafts[4]/5,face.rotation.y))<0.0001)
		if tick==14:
			await photo(folder,35)
			if crossing:
				var held: float = s.shafts[4]
				s.brass = 75000
				game._process(0)
				assert(not game.turning_pinion and not game.turning_rim and game.dial_ready())
				move(cradle_mark(pin,0.1))
				assert(s.shafts[4]==held)
				button(p,false)
				break
		if not game.turning_pinion:
			button(p,false)
			break
	if not crossing:
		assert(not game.early_pinion() and not game.dial_ready())
		assert(is_equal_approx(s.shafts[4]-before,1.9))
		assert(stop.distance_to(cradle_mark(pin))<0.01)
		assert(s.tooling_price(5)==75000)
		await photo(folder,36)
		s.cancel_order()
		assert(s.stage(5,2) and is_equal_approx(s.progress(8),0.40))
		s.brass = 75000
		game._process(0)
	assert(s.turn_dial(2,5)>0 and is_equal_approx(s.progress(8),0.45))
	assert(is_equal_approx(s.shafts[4]-before,3.8))
	game.free()

func run():
	for crossing in [false,true]: await spire_copper(crossing)
	pixel_pinions()
	for crossing in [false,true]: await check_rising_pinion(crossing)
	for crossing in [false,true]: await check_cradle(crossing)
	pixel_dials()
	check_hour_views(2)
	check_hour_views(3)
	for step in [2,3]:
		for crossing in [false,true]:
			await planned_dial(step,crossing)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	if film:
		assert(DisplayServer.get_name()!="headless")
		DirAccess.make_dir_recursive_absolute(film)
		trace = FileAccess.open(film.path_join("dial.csv"),FileAccess.WRITE)
		cursor = preload("res://tests/pointer.gd").new()
		game.hud.add_child(cursor)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,1]
	s.couplings = [1,1,1,1,1]
	s.brass = 41400
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.fly_to(5)
	settle()
	var map = game.island.districts
	dock = map.docks[5]
	var line = map.lines[5]
	index = dock.find_child("ZodiacIndex",true,false)
	face = dock.find_child("ZodiacFace",true,false)
	drag(line.origin,line.ports[0])
	assert(s.jobs.has(8) and not game.dial_ready())
	var assembly = map.lifts[5][1][1]
	for i in 101:
		assembly.sample(i/100.0)
		for j in 2:
			var casting: MeshInstance3D = [face,index][j].get_child(0)
			if i>=50*(j+1):
				assert(casting.mesh.get_blend_shape_count()==0)
			else:
				var phase := clampf(i/50.0-j,0,1)
				assert(absf(casting.get_blend_shape_value(0)-(1-maxf(0.001,smoothstep(0,1,phase))))<0.001)
	game._process(90)
	assert(s.projects[4]==2)
	s.brass = 0
	drag(line.origin,line.ports[0])
	assert(s.order==5 and s.turn_rim(5,12)==9.5)
	game._process(0)
	assert(not game.dial_ready() and s.turn_dial(1,5)==0)
	s.brass = s.order_price()
	game._process(0.01)
	assert(game.dial_ready() and not game.on_dial(game.dial_center()))
	target = game.dial_mark(s.dial_remaining(5)/5)
	for i in 15: await sample(mark(),false)
	var p := mark()
	button(p,true)
	assert(game.turning_dial and game.turning_rim==5)
	var start: float = s.shafts[4]
	var v: Vector2 = game.dial_vector(p)
	var angle := 0.0
	var furthest := 0.0
	for i in 85:
		angle += -0.04 if i>=17 and i<24 else 0.04
		furthest = maxf(furthest,angle)
		p = game.dial_center()+v.rotated(angle)*Vector2(1,sin(game.pitch))
		move(p)
		if not game.dial_ready():
			assert(is_equal_approx(s.progress(8),0.5) and s.couplings[4]==1)
			assert(target.distance_to(game.dial_mark())<0.01)
			break
		await sample(p,true)
		assert(s.couplings[4]==0)
		assert(absf(s.shafts[4]-start-5*furthest)<0.0001)
	button(p,false)
	assert(not game.dial_ready() and not game.turning_rim)
	for i in 24: await sample(p,false)
	if film: trace.close()
	drag(line.ports[0],line.origin)
	var paused: float = s.shafts[4]
	game._process(1)
	assert(s.shafts[4]==paused)
	drag(line.origin,line.ports[1])
	game._process(80)
	assert(s.projects[4]==3 and s.couplings[4]==2)
	await spires(line)
	print("PASS: Zodiac | 101 deployment poses, projected 5:1 drive, ratchet, restart, pause and overdrive")
	quit()

func spires(line):
	var s = game.state
	s.brass = 0
	drag(line.origin,line.ports[0])
	assert(s.order==5 and s.turn_rim(5,12)==9.5)
	game._process(0)
	assert(not game.dial_ready() and s.turn_dial(1,5)==0)
	s.brass = s.order_price()
	game._process(0.01)
	assert(game.dial_ready() and not s.solar_cage(5))
	var folder := OS.get_environment("SPIRE_PROBE")
	if folder: DirAccess.make_dir_recursive_absolute(folder)
	for i in 18:
		game._process(1.0/30)
		await photo(folder,i)
	var start: float = s.shafts[4]
	var other: float = s.turns[4][1]
	var fork: float = s.turns[4][0]
	var goal: Vector2 = game.dial_mark(s.dial_remaining(5)/5)
	var pick := mark()
	assert(game.on_dial_handle(pick))
	button(pick,true)
	assert(game.turning_dial and not s.couplings[4])
	var angle := 0.0
	var peak := 0.0
	var next := 18
	for i in 56:
		game._process(1.0/30)
		await photo(folder,next)
		next += 1
		peak = maxf(peak,mark().distance_to(game.dial_mark()))
		assert(goal.distance_to(game.dial_mark(s.dial_remaining(5)/5))<0.01)
		angle += -0.04 if i>=9 and i<14 else 0.04
		move(game.dial_mark(angle-(s.shafts[4]-start)/5))
		if not game.dial_ready(): break
		var travel: float = s.shafts[4]-start
		assert(absf(travel-0.2*(i+1 if i<9 else maxi(9,i-9)))<0.0001)
		assert(s.turns[4][1]==other and not s.couplings[4])
		assert(absf(s.turns[4][0]-fork-travel/s.gearing(1))<0.0001)
	assert(not game.turning_dial and not game.turning_rim)
	assert(peak<0.01 and is_equal_approx(s.progress(8),s.SPIRE_STOP))
	assert(s.couplings[4]==1 and s.turn_dial(1,5)==0 and not game.rim_ready())
	game._process(0)
	assert(goal.distance_to(mark())<0.01)
	for i in 240:
		if s.phase_index(8)==1: break
		game._process(1.0/30)
		if i<22: await photo(folder,next+i)
	assert(game.rim_ready() and not game.dial_ready())
	assert(s.turn_rim(5,20,true)>0)
	game._process(0)
	assert(game.dial_ready() and s.solar_cage(5))
	var at_cage: float = s.shafts[4]
	move(game.dial_mark(0.1))
	button(game.dial_mark(0.1),false)
	assert(s.shafts[4]==at_cage and s.couplings[4]==1)
	print("Sun spires | peak grip error ",peak," px")

func photo(folder: String, number: int):
	if not folder: return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(folder.path_join("%03d.png"%number))==OK)
