extends "res://tests/inspection.gd"
const Spring = preload("res://mainspring.gd")

func geometry():
	var shortest := INF
	var longest := 0.0
	var clearance := INF
	var jaw_gap := INF
	var wall_gap := INF
	for i in 101:
		var p := Spring.profile(i/100.0)
		# A ribbon segment can dip inward by at most the sagitta
		# of its inner edge. Include the facets of the outer wall too.
		var half_step := PI*p.z/Spring.STEPS
		var inner := (Spring.INNER-Spring.WIDTH*.5)*cos(half_step)-Spring.DRUM
		var outer := Spring.WALL*cos(PI/Spring.SECTORS)-Spring.OUTER-Spring.WIDTH*.5
		wall_gap = minf(wall_gap,minf(inner,outer))
		# The jaws extend away from the strip, so the first possible
		# interference is on the neighboring turn. Include a whole
		# segment either side of the jaw for the swept triangle edges.
		var reach := (1.-1./Spring.SECTORS)/p.z-1./Spring.STEPS
		var near := p.y*(reach-absf(p.w)*reach*(1.-reach))
		var sag := (Spring.OUTER+Spring.WIDTH*.5)*(1.-cos(half_step))
		var lip := Spring.OUTER*(1.-cos(PI/Spring.SECTORS))
		jaw_gap = minf(jaw_gap,near-Spring.WIDTH-sag-lip)
		var last := Vector2.ZERO
		var length := 0.0
		for j in Spring.STEPS+1:
			var u := float(j)/Spring.STEPS
			var radius := p.x+p.y*(u-p.w*u*(1-u))
			var point := Vector2.from_angle(TAU*p.z*(1-u))*radius
			if j: length += point.distance_to(last)
			last = point
		shortest = minf(shortest,length)
		longest = maxf(longest,length)
		# Radial spacing over one turn is linear in u. Its minimum
		# is at either the inner or outer end of the strip.
		var pitch := p.y/p.z*(1-absf(p.w)*(1-1/p.z))
		clearance = minf(clearance,pitch-Spring.WIDTH)
	assert(clearance>0.01 and longest/shortest<1.001)
	print("Spring wall clearance ",wall_gap," | jaw clearance ",jaw_gap)
	assert(wall_gap>.006 and jaw_gap>.004)
	print("Spring minimum turn gap ",clearance," length range ",shortest," to ",longest)

# Recover the actual machined ends of both jaws from their castings.
# The inner endpoint follows the shader phase. The outer one stays fixed.
func jaw(mesh: MeshInstance3D, radius: float) -> Vector3:
	var expected := Vector3(radius,Spring.HOOK_Y+Spring.HOOK_HEIGHT*.5,0)
	for v in mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if v.distance_to(expected)<.00001: return v
	assert(false,"Missing spring jaw")
	return Vector3.ZERO

func check_hooks(coil):
	var inner := jaw(coil.drum,Spring.INNER+Spring.WIDTH*.5)
	var outer := jaw(coil.casing,Spring.OUTER-Spring.WIDTH*.5)
	var s = game.state.simulation_copy()
	s.levels[0] = 1
	var worst := 0.
	for i in range(721):
		s.reserve = s.CAPACITY*float(i)/720.
		coil.sample(s)
		var uniform: Vector4 = coil.steel.get_shader_parameter("profile")
		var angle := -TAU*uniform.z
		var point := inner.rotated(Vector3.UP,angle)
		worst = maxf(worst,point.distance_to(coil.drum.transform*inner))
		assert((coil.casing.transform*outer).distance_to(outer)<.00001)
		assert(absf(uniform.z-3.5-coil.charge)<.00001)
	assert(worst<.00001)
	print("Spring | 721 positions, peak hook error ",worst)
	coil.sample(game.state)

func click(box: Rect2):
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = box.get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		game._input(event)

func run():
	geometry()
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	var coil = game.island.spring
	s.muted = true
	game._process(1)
	assert(coil.visible and coil.charge==0)
	check_hooks(coil)
	await capture("bench")
	game.act("ledger")
	await capture("first-lift")
	game.act("ledger")
	var starter = s.simulation_copy()
	starter.turn_crank(starter.CLICK*.75)
	coil.sample(starter)
	assert(coil.charge==0.)
	starter.guide = 2
	starter.turn_crank(starter.CLICK*5.75)
	coil.sample(starter)
	assert(is_equal_approx(coil.charge,1./12) and starter.reserve==0.)
	coil.sample(s)
	s.levels = [1,0,0,0]
	game.island.populate(s)
	game.act("home")
	game._process(4)
	game.automatic = false
	game.zoom = 3.4
	game.pitch = 1.19
	game.focus = coil.position+Vector3.UP*0.2
	assert(coil.visible and coil.charge==0)
	var base: float = s.motor_torque()
	await capture("spring-empty")
	s.turn_crank(s.CLICK/2)
	game.island.crank_angle = s.crank
	game._process(0)
	assert(is_equal_approx(coil.charge,1.0/12) and s.motor_torque()==base)
	# Compare the ribbon at fixed motor angle. Real-time inputs are
	# exercised separately below with the motor free to discharge.
	for i in 6: assert(s.wind())
	game._process(0)
	assert(coil.charge==1 and not s.wind() and s.motor_torque()==base*(1+s.BOOST))
	# Six clicks return the handle to its starting pose. Hold every
	# other joint still to isolate the coil from motor motion.
	game.island.crank_angle = s.crank
	game._process(0)
	await capture("spring-full")
	if output:
		var empty := Image.load_from_file(output.path_join("spring-empty.png"))
		var full := Image.load_from_file(output.path_join("spring-full.png"))
		var changed := 0
		var samples := 0
		var center := full.get_size()/2
		var radius := int(full.get_height()*0.28)
		for y in range(-radius,radius,2):
			for x in range(-radius,radius,2):
				if x*x+y*y>radius*radius: continue
				var pos := center+Vector2i(x,y)
				samples += 1
				if full.get_pixelv(pos).b-empty.get_pixelv(pos).b>0.18: changed += 1
		print("Visible spring fraction ",float(changed)/samples)
		assert(changed>0.04*samples)
	var start: float = s.input_angle
	var capacity: float = s.CAPACITY*s.CHARGE_ANGLE
	for i in 48:
		if i in [6,16]: s.shift(not s.drive)
		game._process(0.25)
		var remaining := maxf(0.0,1.0-(s.input_angle-start)/capacity)
		assert(absf(coil.charge-remaining)<1e-8)
		assert(absf(angle_difference(coil.drum.rotation.y,-TAU*(3.5+remaining)))<.00001)
		assert((s.motor_torque()>base)==(remaining>0))
	assert(coil.charge==0)
	var fired: int = game.ratchet
	for i in 40: game.act("wind")
	assert(s.queued_winds==6 and s.reserve==0)
	game._process(0.1)
	assert(game.ratchet==fired and s.motor_torque()==base)
	assert(is_equal_approx(coil.charge,0.15))
	for i in 40:
		game._process(1.0/60)
		assert(absf(game.island.crank_angle-s.crank)<0.00001)
		var stored: float = s.reserve+s.stroke/s.CLICK*s.winding_charge()
		assert(absf(coil.charge-stored/s.CAPACITY)<0.00001)
	assert(game.ratchet==fired+6 and s.queued_winds==0)
	s.advance(120)
	# A charged spring can just move the waterwheel in overdrive.
	# Adding the trade fleet stops even a fully wound motor.
	s.levels = [3,2,3,1]
	s.projects = [3,3,2,3,0]
	s.brass = 100000
	assert(s.invest(3,2,2))
	s.shift(true)
	s.advance(120)
	assert(s.speed==0 and s.overloaded())
	for i in 3: assert(s.wind())
	assert(s.reserve==s.CAPACITY)
	assert(not s.overloaded() and game.hud.near_stall(s))
	game.island.populate(s)
	game.act("home")
	game.fly_to(3)
	game._process(4)
	assert(s.speed>0)
	await capture("spring-creep")
	var tool = game.hud.production.torque
	assert(tool.slow(s) and tool.remedy(game)==8)
	var original = s.simulation_copy()
	var before: float = s.shaft_capacity(true)
	var rpm: float = s.steady_speed(true)*s.ratio(true)
	click(tool.TAB)
	assert(tool.opened)
	await capture("torque-options")
	assert(tool.lift.paths[8].finish<tool.lift.paths[0].finish)
	click(tool.lift.BOTH)
	assert(not s.drive and s.couplings[2]==1 and game.region==3)
	assert(not tool.opened and s.brass==original.brass)
	var expected: float = tool.lift.paths[8].finish
	var verify = s.simulation_copy()
	verify.advance(expected-.05)
	assert(verify.jobs.has(6))
	verify.advance(.1)
	assert(not verify.jobs.has(6))
	print("Tidal wheel | unchanged ",tool.lift.current.finish," s | Torque + Reduction ",expected," s")
	s = original.simulation_copy()
	game.state = s
	click(tool.TAB)
	click(tool.row(0))
	assert(not tool.opened and not s.drive and s.shaft_capacity(false)==2*before)
	assert(s.steady_speed(false)>rpm and game.region==3)
	await capture("torque-shift")
	s = original
	assert(s.invest(4,3,2))
	assert(s.overloaded())
	s.advance(10)
	assert(s.speed==0)
	var held: float = s.reserve
	assert(held>0)
	var angle: float = s.input_angle
	s.advance(28800)
	assert(s.reserve==held and s.input_angle==angle)
	assert(s.uncouple(4))
	s.shift(false)
	assert(not game.hud.near_stall(s))
	s.advance(1)
	assert(s.speed>0 and absf(held-s.reserve-(s.input_angle-angle)/s.CHARGE_ANGLE)<1e-8)
	print("PASS: spring profile, partial stroke, charge, input travel, stall and restart")
	quit()
