extends "res://tests/windlass.gd"
## Back-drive the tower, collar and horizontal shaft in a single plan.
## Skip the saving intervals, but move each tool through real mouse input.
var pinion: Node3D
var drift := 0.0

func mark(travel := 0.0) -> Vector2:
	var face := Vector3.BACK.rotated(Vector3.UP,travel)*0.29+Vector3.UP*0.035
	return game.screen_point(pinion.to_global(face))

func turn_copper():
	var s = game.state
	assert(game.early_pinion() and not game.dial_ready())
	survey("pinion")
	var end := mark(s.pinion_remaining(1))
	var p := mark()
	for i in 12: await sample(p,false)
	assert(game.on_roof_pinion(p) and game.hud.target(p)=="rim")
	button(p,true)
	assert(game.turning_pinion)
	var initial: float = s.shafts[0]
	var remaining: float = s.pinion_remaining(1)
	for i in 70:
		var step := minf(0.072,s.pinion_remaining(1))
		p = mark(step)
		move(p)
		await sample(p,true)
		drift = maxf(drift,p.distance_to(mark()))
		assert(is_equal_approx(s.shafts[0]-initial+s.pinion_remaining(1),remaining))
		assert(end.distance_to(mark(s.pinion_remaining(1)))<0.01)
		if i==6:
			var copy = s.simulation_copy()
			var paid = s.simulation_copy()
			paid.brass = paid.order_price()
			var at_payment: float = paid.shafts[0]
			paid.advance(0.001,1)
			assert(paid.jobs.has(4) and paid.brass<1 and paid.turn_pinion(1,1)==0)
			assert(paid.shafts[0]>=at_payment and paid.shafts[0]-at_payment<0.01)
			if s.sail_shaft_stage(1):
				assert(paid.phase_index(4)==1)
				paid.advance(1)
				assert(paid.shafts[0]>at_payment+0.1)
			else:
				assert(paid.phase_index(4)==0 and paid.shafts[0]==at_payment)
			copy.cancel_order()
			assert(copy.turn_pinion(1,1)==0 and copy.stage(1,2))
			assert(copy.progress(4)==s.progress(4))
			var before: float = copy.shafts[0]
			assert(copy.turn_pinion(0.05,1)>0)
			assert(is_equal_approx(copy.shafts[0]-before,0.05))
		if not game.early_pinion(): break
	button(p,false)
	assert(not game.early_pinion() and not game.turning_pinion and drift<0.01)
	for i in 8: await sample(p,false)

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	if film:
		DirAccess.make_dir_recursive_absolute(film)
		cursor = preload("res://tests/pointer.gd").new()
		game.hud.add_child(cursor)
	var s = game.state
	s.muted = true
	s.levels = [3,2,0,0]
	s.projects[0] = 2
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.fly_to(1)
	settle()
	var dock = game.island.districts.docks[1]
	collar = dock.find_child("Windlass",true,false)
	sails = dock.find_child("Sails",true,false)
	outlet = dock.find_child("SailPinion",true,false)
	post_drive = dock.find_child("SailRiser",true,false)
	axle = dock.find_child("SailAxle",true,false)
	pinion = dock.find_child("RoofPinion",true,false)
	s.brass = 209
	assert(s.stage(1,1) and s.turn_rim(1,6)==5.5)
	game._process(0)
	assert(not game.early_pinion() and s.next_tool_price(1)==210)
	s.brass = 210
	await turn_copper()
	assert(is_equal_approx(s.progress(4),0.32) and s.next_tool_price(1)==320)
	s.brass = 320
	target = game.dial_mark(s.dial_remaining(1)/3)
	for i in 12: await sample(game.dial_mark(),false)
	survey("collar")
	var p: Vector2 = game.dial_mark()
	button(p,true)
	for i in 26:
		p = game.dial_mark(minf(0.033,s.dial_remaining(1)/3))
		move(p)
		await sample(p,true)
		if not game.dial_ready(): break
	button(p,false)
	assert(is_equal_approx(s.progress(4),0.4) and s.next_tool_price(1)==430)
	assert(not game.early_pinion() and not axle.is_visible_in_tree())
	s.brass = 430
	await turn_copper()
	assert(is_equal_approx(s.progress(4),s.SAIL_SEAT) and s.phase_index(4)==1)
	assert(axle.is_visible_in_tree() and not sails.is_visible_in_tree())
	assert(absf(axle.global_basis.y.length()-1.0)<0.00001)
	var angle: float = s.shafts[0]
	s.brass = s.order_price()
	game._process(0.001)
	assert(s.jobs.has(4) and s.phase_index(4)==1 and s.brass<1)
	assert(s.shafts[0]>=angle and s.shafts[0]-angle<0.01)
	for i in 32: await sample(Vector2(952,480),false)
	assert(sails.is_visible_in_tree())
	# Continue with the same camera and phase. The player must be
	# able to catch the extending blade after seating the shaft.
	for i in 150:
		if game.sail_ready(): break
		await sample(p,false)
	assert(game.sail_ready())
	survey("sail")
	for i in 18: await sample(game.sail_mark(),false)
	p = game.sail_mark()
	assert(game.on_sail(p) and game.hud.target(p)=="rim")
	button(p,true)
	assert(game.pulling_sail and not s.couplings[0])
	for i in 80:
		p = game.sail_mark(minf(0.067,s.sail_remaining()))
		move(p)
		if not game.pulling_sail: break
		await sample(p,true)
		drift = maxf(drift,p.distance_to(game.sail_mark()))
	assert(drift<0.01 and is_equal_approx(s.progress(4),s.SAIL_STOP))
	button(p,false)
	assert(s.couplings[0]==1)
	for i in 120:
		await sample(p,false)
		if s.complete(1): break
	assert(s.complete(1))
	print("PASS: Windmill shaft | peak grip error ",drift," px | mesh ",mesh_error," rad")
	quit()

# Exercise the projected controls and both ratio labels together.
# Freeze the motor while testing each pickup, then resume the stroke.
func survey(kind: String):
	if film: return
	var old := Vector3(game.pitch,game.yaw,game.zoom)
	var s = game.state
	var h = game.hud
	var line = game.island.districts.lines[1]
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
				if kind=="sail" and not game.sail_ready(): continue
				if kind=="pinion" and not game.pinion_clear():
					assert(not game.on_roof_pinion(mark()))
					continue
				var path := PackedVector2Array()
				for i in 17:
					var t := i/16.0
					match kind:
						"pinion": path.append(mark(t*s.pinion_remaining(1)))
						"collar": path.append(game.dial_mark(t*s.dial_remaining(1)/3))
						"sail": path.append(game.sail_mark(t*s.sail_remaining()))
				var p := path[0]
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
						var point := pinion.to_global(Vector3.BACK*0.29+Vector3.UP*0.035)
						var hit := eye.pick(game.island.districts.docks[1],game.camera,p)
						assert(eye.found and absf((hit-point).dot(game.camera.basis.z))<0.03)
				button(p,true)
				match kind:
					"pinion": assert(game.turning_pinion)
					"collar": assert(game.turning_dial and not game.turning_pinion)
					"sail": assert(game.pulling_sail)
				button(p,false)
				tested += 1
	if kind=="pinion": assert(rear>=320 and tested>=1160)
	assert(tested>500)
	print("Windmill ",kind," | ",tested," pickups",(" | %d rear views"%rear) if rear else "")
	game.pitch = old.x
	game.yaw = old.y
	game.zoom = old.z
	game.update_camera()
