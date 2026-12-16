extends "res://tests/capstans.gd"

var tower: Node3D
var tip := Vector3.ZERO
var error := 0.
var base

func tip_point() -> Vector2:
	return game.screen_point(tower.to_global(tip))

func prepare(slot: int):
	game.state = base.simulation_copy()
	var s = game.state
	s.muted = true
	s.brass = 5759
	assert(s.stage(3,slot))
	assert(s.turn_rim(3,100)>0 and s.turn_dial(100,3)>0)
	game._process(0)
	assert(is_equal_approx(s.progress(6),.4))
	assert(not game.gate_ready() and s.pull_gate(1)==0 and not game.dial_ready())
	assert(s.next_tool_price(3)==5760)
	game._process(.02)
	assert(game.gate_ready() and not game.gate_blocked())

func survey():
	var yaw: float = game.yaw
	var pitch: float = game.pitch
	var visible := 0
	for tilt in [.32,.65,1.05,1.28]:
		game.pitch = tilt
		for angle in range(-180,180,10):
			game.yaw = deg_to_rad(angle)
			game.update_camera()
			var grip := tower.to_global(tip)
			var ray: Vector3 = game.camera.basis.z
			if game.gate_blocked():
				assert(not game.on_gate(tip_point()))
				continue
			assert(game.on_gate(tip_point()))
			assert(not Inspection.obscured(game.island,grip+ray*32,grip+ray*.01),str([tilt,angle]))
			visible += 1
	print("Visible poses ",visible)
	assert(visible>65)
	game.yaw = yaw
	game.pitch = pitch
	game.update_camera()

func stroke(hz: int, slot: int):
	prepare(slot)
	var s = game.state
	var dt := 1./hz
	game._process(dt)
	var photos := hz==60 and slot==1
	if photos:
		await photo("overview")
		game.act("focus_roof")
		assert(game.roof_focused)
		settle()
		await photo("ready")
	var p := tip_point()
	assert(game.hud.target(p)=="rim")
	button(p,true)
	assert(game.gate_start>0 and not game.turning_dial)
	var start: float = s.shafts[2]
	var fork: float = s.turns[2][slot-1]
	var wheel: Node3D = wheels[Vector2i(-1,0)]
	var angle := wheel.rotation.y
	for i in range(1,hz+1):
		var t := float(i)/hz
		p = game.gate_mark(lerpf(.40,.55,t))
		move(p)
		game._process(dt)
		check_mesh()
		var travel: float = s.shafts[2]-start
		assert(absf(angle_difference(angle,wheel.rotation.y)+travel*.5)<.0001)
		assert(absf((s.turns[2][slot-1]-fork)*s.gearing(slot)-travel)<.00001)
		error = maxf(error,p.distance_to(tip_point()))
		if i==hz/2:
			if photos: await photo("pull")
			move(p+Vector2(0,24))
			game._process(dt)
			assert(is_equal_approx(s.shafts[2]-start,travel))
			move(p)
			var copy = s.simulation_copy()
			copy.cancel_order()
			assert(copy.stage(3,3-slot) and is_equal_approx(copy.progress(6),s.progress(6)))
			assert(copy.pull_gate(.55)>0)
	assert(is_equal_approx(s.progress(6),.55) and game.gate_start<0)
	button(p,false)
	assert(not game.gate_ready() and not game.dial_ready())
	if photos: await photo("seated")
	s.brass = s.order_price()
	game._process(dt)
	assert(s.jobs.has(6) and s.couplings[2]==slot and game.dial_ready())
	if photos:
		await photo("paid")
		game.act("focus_roof")
		settle()
		assert(not game.roof_focused)

func flick(hz: int):
	prepare(1)
	var s = game.state
	var dt := 1./hz
	game._process(dt)
	var start: float = s.shafts[2]
	var end: Vector2 = game.gate_mark(.55)
	for i in 4:
		button(tip_point(),true)
		for packet in 12: move(end)
		button(end,false)
	assert(is_equal_approx(s.shafts[2]-start,4*dt))
	var latched: float = s.shafts[2]
	game._process(dt)
	assert(latched==s.shafts[2])
	button(tip_point(),true)
	move(end)
	for i in hz:
		if not game.gate_ready(): break
		game._process(dt)
	button(end,false)
	assert(is_equal_approx(s.progress(6),.55))

func last_stroke(hz: int, slot: int):
	game.state = base.simulation_copy()
	var s = game.state
	s.brass = 7200
	assert(s.invest(3,1,slot))
	s.jobs[6].left = s.jobs[6].angle*.21
	assert(not game.gate_ready() and s.pull_gate(1.)==0)
	var dt := 1./hz
	for frame in hz*2:
		if game.gate_ready(): break
		game._process(dt)
	assert(game.gate_ready())
	for child in game.island.districts.lifts[3][1][0].get_children():
		if child.visible and child.position.x< -1.6 and child.position.z>0 and child.position.y>.6:
			tower = child
	var photos := hz==60 and slot==1
	if photos:
		await photo("last")
		game.act("focus_roof")
		settle()
		await photo("last-focus")
		survey()
	var p := tip_point()
	print("Tip ",hz," ",slot," ",p," ",s.progress(6)," ",game.gate_blocked()," ",game.hud.target(p))
	assert(not game.gate_blocked() and game.hud.target(p)=="rim")
	assert(p.distance_to(game.gate_mark(s.progress(6)))<.01)
	button(p,true)
	assert(game.gate_start>0 and not s.couplings[2])
	var start: float = s.shafts[2]
	var fork: float = s.turns[2][slot-1]
	var wheel: Node3D = wheels[Vector2i(1,0)]
	var angle := wheel.rotation.y
	var progress: float = s.progress(6)
	for i in range(1,hz+1):
		p = game.gate_mark(lerpf(progress,s.LAST_TIP_STOP,float(i)/hz))
		move(p)
		game._process(dt)
		check_mesh()
		var travel: float = s.shafts[2]-start
		assert(absf(angle_difference(angle,wheel.rotation.y)+travel*.5)<.0001)
		assert(absf((s.turns[2][slot-1]-fork)*s.gearing(slot)-travel)<.00001)
		if i==hz: break
		error = maxf(error,p.distance_to(tip_point()))
		if i==hz/2:
			if photos: await photo("last-pull")
			move(p+Vector2(0,24))
			game._process(dt)
			assert(is_equal_approx(s.shafts[2]-start,travel))
			move(p)
			button(p,false)
			assert(game.gate_start<0 and s.couplings[2]==slot)
			button(p,true)
			assert(game.gate_start>0 and not s.couplings[2])
	print("Last tower ",s.progress(6)," grip ",error)
	assert(s.progress(6)>=.96-1e-7 and s.progress(6)<.97 and game.gate_start<0)
	assert(s.couplings[2]==slot and not game.gate_ready())
	button(p,false)
	if photos:
		await photo("last-seat")
		game.act("focus_roof")
		settle()
	s.advance(3.)
	assert(s.projects[2]==2)

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	base = game.state
	base.levels = [3,2,3,1]
	base.projects = [3,3,1,0,0]
	base.muted = true
	game.island.populate(base)
	game.act("home")
	game._process(3)
	game.fly_to(3)
	settle()
	var dock: Node3D = game.island.districts.docks[3]
	for row in [-1,1]:
		for i in range(-2,3):
			wheels[Vector2i(row,i)] = dock.find_child("Tide_%d_%d"%[row,i],true,false)
	prepare(1)
	# The first keep is the only one above the train at 40%.
	for child in game.island.districts.lifts[3][1][0].get_children():
		if child.visible and child.position.x>1.6 and child.position.z<0 and child.position.y>.6:
			tower = child
	assert(tower)
	for part in tower.find_children("*","MeshInstance3D",true,false):
		for v in part.mesh.get_faces():
			tip.y = maxf(tip.y,(part.transform*v).y)
	assert(absf(tip.y-game.Outer.TOWER_TIP)<.0001,str(tip))
	survey()
	for hz in [30,60,120]:
		flick(hz)
		for slot in [1,2]:
			await stroke(hz,slot)
	for slot in [1,2]:
		prepare(slot)
		button(tip_point(),true)
		assert(game.gate_start>0)
		var s = game.state
		s.brass = s.order_price()
		game._process(.02)
		assert(game.gate_start<0 and s.jobs.has(6) and s.couplings[2]==slot)
		assert(s.progress(6)>.4)
		button(tip_point(),false)
	for hz in [30,60,120]:
		for slot in [1,2]: await last_stroke(hz,slot)
	assert(error<.02,str(error))
	print("PASS: tower finial | peak grip error ",error," px, phase ",peak_phase," rad")
	quit()
