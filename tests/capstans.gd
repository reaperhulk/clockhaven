extends "res://tests/bench.gd"
## Either blue crank can back-drive the ten wheels on the gate deck.
## Measure rendered joint transforms independently of the input map.
const Inspection = preload("res://tests/inspection.gd")
var wheels := {}
var peak_phase := 0.0

func check_mesh():
	for row in [-1,1]:
		for i in range(-2,2):
			var a: Node3D = wheels[Vector2i(row,i)]
			var b: Node3D = wheels[Vector2i(row,i+1)]
			var span := b.global_position-a.global_position
			assert(absf(span.length()-Vector2(1.64,0.52).length()/2)<0.00001)
			var contact := 24*(2*atan2(span.x,span.z)+PI-a.rotation.y-b.rotation.y)
			peak_phase = maxf(peak_phase,absf(angle_difference(contact,PI)))
	assert(peak_phase<0.0001)

func check_deployment(dock: Node3D):
	var s = game.state
	var layer = game.island.districts.lifts[3][1]
	# The rising wheels start nearly flat. The underside clears the
	# parked bar, its folded knob and both racks even at first contact.
	var top := -INF
	for part in game.island.districts.lifts[3][0][0].find_children("*","MeshInstance3D",true,false):
		var box: AABB = (dock.global_transform.affine_inverse()*part.global_transform)*part.get_aabb()
		top = maxf(top,box.end.y)
	assert(top>0.45 and top<0.46)
	for j in range(121,251):
		s.jobs[6].left = s.jobs[6].angle*(1-j/1000.0)
		game._process(0)
		var t := maxf(0.001,smoothstep(0.12,0.25,j/1000.0))
		for wheel in wheels.values():
			var center := dock.to_local(wheel.global_position)
			var face: MeshInstance3D = wheel.get_child(0)
			var box: AABB = (dock.global_transform.affine_inverse()*face.global_transform)*face.get_aabb()
			assert(box.position.y>top+0.009)
			assert(absf(center.y-(0.467+t*0.083))<0.00001)
			assert(absf(wheel.global_basis.y.length()-t)<0.00001)
		check_mesh()
		assert(game.dial_ready()==(j==250))
	assert(layer[0].visible)
	assert(not game.island.cranks[6].get_node("Posts").visible)

func check_picks():
	var s = game.state
	var hints := 0
	var views := 0
	var hits := 0
	var error := 0.0
	for step in 6:
		s.shafts[2] = step*TAU/3
		for prog in [0.26,0.38,0.51,0.57,0.599,0.65,0.699]:
			s.jobs[6].left = s.jobs[6].angle*(1-prog)
			game._process(0)
			check_mesh()
			for pitch in [0.28,0.35,0.48,0.58,0.85,1.09]:
				game.pitch = pitch
				for degrees in range(-180,180,5):
					game.yaw = deg_to_rad(degrees)
					game.update_camera()
					views += 1
					var hint: bool = game.crank_blocked()
					if hint: hints += 1
					for row in [-1,1]:
						var wheel: Node3D = wheels[Vector2i(row,0)]
						var tip := wheel.to_global(Vector3(0,0.33,0.302))
						var pin: Vector2 = game.screen_point(tip)
						error = maxf(error,pin.distance_to(game.dial_mark(0,row)))
						var clear: bool = game.crank_clear(row)
						if not hint and row==game.visible_crank():
							assert(clear)
							var ray: Vector3 = game.camera.basis.z
							assert(not Inspection.obscured(game.island,tip+ray*32,tip+ray*0.01))
						assert(pin.y>105 and pin.y<705)
						if clear:
							button(pin,true)
							assert(game.turning_dial and game.crank_row==row)
							assert(game.dial_mark().distance_to(pin)<0.001)
							hits += 1
							button(pin,false)
						else:
							assert(not game.crank_at(pin))
	print("Cranks | ",views," views, ",hints," orbit hints, ",hits," pickups, peak error ",error," px")
	assert(error<0.001 and views==18144 and hints<views*0.05)

func check_strokes():
	var s = game.state
	game.pitch = 0.85
	game.yaw = 0.45
	game.update_camera()
	# Switching handles within one frame cannot refill the shaft budget.
	s.jobs[6].left = s.jobs[6].angle*0.75
	game._process(1.0/60)
	var start: float = s.shafts[2]
	for row in [-1,1]:
		var pin: Vector2 = game.dial_mark(0,row)
		button(pin,true)
		assert(game.crank_row==row)
		var ahead: Vector2 = game.dial_mark(0.6)
		move(ahead)
		assert(game.dial_slip>0.5)
		button(ahead,false)
		assert(game.dial_slip==0)
		assert(absf(s.shafts[2]-start-4.0/60)<0.00001)
	for row in [-1,1]:
		s.jobs[6].left = s.jobs[6].angle*0.75
		game._process(0)
		game.refill_rim(1.0/30)
		var motor: float = s.output_angle
		var cash: float = s.brass
		var initial: float = s.shafts[2]
		var at: Vector2 = game.dial_mark(0,row)
		button(at,true)
		assert(game.crank_row==row)
		# Use the original pickup as reference. Deriving every next
		# pointer from the last rendered pose would accumulate rounding.
		var center: Vector2 = game.dial_center()
		var radius: Vector2 = game.dial_vector(at)
		var steps := ceili((s.TOWER_STOP-s.HAND_LIMIT)*s.jobs[6].angle/0.12)
		for j in steps:
			var p := center+radius.rotated(0.06*(j+1))*Vector2(1,sin(game.pitch))
			move(p)
			if j==0: assert(s.brass==cash and s.output_angle==motor)
			game._process(1.0/30)
			check_mesh()
			if j<steps-1:
				assert(s.couplings[2]==0 and game.crank_row==row)
				assert(game.dial_mark().distance_to(p)<0.002)
				assert(absf(s.shafts[2]-initial-0.12*(j+1))<0.0001)
			if j==5:
				var old: float = s.progress(6)
				move(game.dial_mark(-0.3))
				move(p)
				assert(is_equal_approx(old,s.progress(6)))
		button(game.dial_mark(),false)
		assert(s.progress(6)>=s.TOWER_STOP and s.progress(6)<s.TOWER_STOP+0.01 and s.couplings[2]==1)
		assert(not game.crank_row and not game.dial_ready())

func check_pixels():
	var s = game.state
	var old_zoom: float = game.zoom
	var count := 0
	var peak := 0.0
	game.yaw = 0.15
	for lens in [6.6,10.4,16.0,24.0]:
		game.zoom = lens
		for tilt in [0.35,0.65,1.04]:
			game.pitch = tilt
			game.update_camera()
			for row in [-1,1]:
				for hz in [30,60,120]:
					s.jobs[6].left = s.jobs[6].angle*0.75
					s.shafts[2] = 0.41 if row==1 else 2.37
					game._process(0)
					game.refill_rim(1.0/hz)
					var pin: Vector2 = game.dial_mark(0,row)
					button(pin.round(),true)
					assert(game.crank_row==row)
					var center: Vector2 = game.dial_center()
					var radius: Vector2 = game.dial_vector(pin)
					var p := pin.round()
					var error := 0.0
					# Round to whole pixels and omit duplicate events.
					for j in hz*3:
						var target := center+radius.rotated(1.5*(j+1)/hz)*Vector2(1,sin(tilt))
						if target.round()!=p:
							p = target.round()
							move(p)
						game.refill_rim(1.0/hz)
						error = maxf(error,game.dial_mark().distance_to(target))
					assert(game.dial_slip<0.001 and error<2.0,str([lens,tilt,row,hz,error,game.dial_slip]))
					peak = maxf(peak,error)
					button(p,false)
					assert(game.crank_pending==0 and not game.crank_row)
					count += 1
	print("Cranks | ",count," whole-pixel arcs, peak tracking error ",peak," px")
	assert(count==72)
	game.zoom = old_zoom
	game.update_camera()
	# A single whole pixel can exceed the available travel at 120 Hz.
	# Reverse or let go before another frame and it must never catch up.
	for reverse in [false,true]:
		s.jobs[6].left = s.jobs[6].angle*0.75
		game._process(0)
		game.refill_rim(1.0/120)
		var pin: Vector2 = game.dial_mark(0,1)
		button(pin,true)
		var ahead: Vector2 = game.dial_mark(0.04)
		move(ahead)
		assert(game.crank_pending>0)
		var stop: float = s.shafts[2]
		if reverse: move(pin)
		else: button(ahead,false)
		assert(game.crank_pending==0)
		for i in 5: game.refill_rim(1.0/120)
		assert(s.shafts[2]==stop)
		if reverse: button(pin,false)

func check_motion():
	var s = game.state
	var prior := {}
	var speeds := {}
	var last_speed := 0.0
	var peak_accel := 0.0
	var dt := 1.0/60
	for frame in 180:
		if frame==25: s.wind()
		if frame==55: s.shift(true)
		if frame==95: assert(s.uncouple(3))
		if frame==121: assert(s.fit(3,2))
		var before: float = s.shafts[2]
		game._process(dt)
		var speed: float = (s.shafts[2]-before)/dt
		check_mesh()
		for key in wheels:
			var angle: float = wheels[key].rotation.y
			var ratio := 0.5 if absi(key.y)==1 else -0.5
			if frame:
				var measured := angle_difference(prior[key],angle)/dt
				assert(absf(measured-speed*ratio)<0.0001)
				if frame>1:
					var residual := measured-float(speeds[key])-(speed-last_speed)*ratio
					peak_accel = maxf(peak_accel,absf(residual)/dt)
				speeds[key] = measured
			prior[key] = angle
		last_speed = speed
	assert(peak_accel<0.012)
	print("Cranks | peak tooth phase ",peak_phase," rad, peak acceleration error ",peak_accel," rad/s²")

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.levels = [4,3,3,1]
	s.projects = [3,3,1,0,0]
	s.couplings[2] = 1
	s.muted = true
	s.brass = 100000
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.fly_to(3)
	settle()
	game._process(0.01)
	var dock: Node3D = game.island.districts.docks[3]
	assert(s.invest(3,1))
	for row in [-1,1]:
		for j in range(-2,3):
			wheels[Vector2i(row,j)] = dock.find_child("Tide_%d_%d"%[row,j],true,false)
	check_deployment(dock)
	check_picks()
	check_pixels()
	check_strokes()
	check_motion()
	print("PASS: twin cranks, gear phase, visible handles, manual strokes and powered motion")
	quit()
