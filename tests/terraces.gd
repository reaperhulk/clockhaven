extends "res://tests/rim.gd"
## Follow both Sunwheel tools across funding. Skip the saving intervals.
var film := OS.get_environment("TERRACE_FILM")
var stills := "--stills" in OS.get_cmdline_user_args()
var row_film := "--row" in OS.get_cmdline_user_args()
var cursor
var frame := 0
var peak := 0.0

func sample(p: Vector2, held := false):
	game._process(1.0/30)
	game.hud.mouse = p
	if film and (not stills or frame%12==0):
		cursor.show_at(p,held)
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_jpg(film.path_join("%03d.jpg"%frame),.89 if row_film or "--plan" in OS.get_cmdline_user_args() else .97)==OK)
	frame += 1

func run():
	var early := "--first-roof" in OS.get_cmdline_user_args()
	if early or not film:
		if film: DirAccess.make_dir_recursive_absolute(film)
		for district in [1,2]:
			await first_roof(district)
			game.free()
	if early:
		print("PASS: first roofs")
		quit()
		return
	if film and "--rim" in OS.get_cmdline_user_args():
		await exercise(false)
		game.free()
		print("PASS: rim recording")
		quit()
		return
	var regrip := "--regrip" in OS.get_cmdline_user_args()
	if row_film or "--pinions" in OS.get_cmdline_user_args() or not film:
		for district in [1,2]:
			if not film:
				for hz in [30,60,144]:
					await pinions(district,hz,true)
					game.free()
					await pinions(district,hz)
					game.free()
				if district==1:
					await pinions(1,0,false,true)
					game.free()
			var center := film and "--center" in OS.get_cmdline_user_args()
			var pixels := film and "--pixels" in OS.get_cmdline_user_args()
			await pinions(district,30 if pixels or center else 0,center)
			game.free()
		if film:
			print("PASS: pinions")
			quit()
			return
	await exercise(regrip)
	if not film and not regrip:
		game.free()
		await exercise(true)
	print("PASS: Terraces | center gear, crown through payment and powered regrip")
	quit()

# Follow the suggested copper grip before the center handle is funded.
# Exercise the actual price gate, whole-pixel input, gear phase and
# continuation on the same drum after fitting a different local pair.
# Stamp one half, refit the clutch across a save and finish the
# stroke. Only travel supplied by a copper pinion can earn brass.
func stamp_check(source, district: int):
	var s = source.simulation_copy()
	var reward := 35. if district==1 else 400.
	var half: float = s.first_roof_remaining(district)*s.dial_ratio(district)*.5
	var start: float = s.brass
	assert(half>0 and s.turn_dial(-half,district,true)==0)
	assert(is_equal_approx(s.turn_dial(half,district,true),half))
	assert(is_equal_approx(s.brass-start,reward*.5))
	s.cancel_order()
	var cfg := ConfigFile.new()
	for key in s.SAVE_KEYS: cfg.set_value("town",key,s.get(key))
	var disk := ConfigFile.new()
	assert(disk.parse(cfg.encode_to_text())==OK)
	var restored = preload("res://kingdom.gd").new()
	restored.restore_config(disk,0.)
	assert(restored.stage(district,2))
	assert(is_equal_approx(restored.roof_brass_left(district),reward*.5))
	for i in 100: restored.turn_dial(half/80.,district,true)
	assert(is_equal_approx(restored.brass-start,reward))
	restored.cancel_order()
	assert(restored.stage(district,1))
	assert(restored.turn_dial(TAU,district,true)==0)
	assert(is_equal_approx(restored.brass-start,reward))
	for copper in [true,false]:
		var paid = source.simulation_copy()
		paid.brass = paid.tooling_price(district)
		var before: float = paid.brass
		assert(paid.turn_dial(TAU,district,copper)>0)
		assert(is_equal_approx(paid.brass-before,reward if copper else 0.))
		assert(paid.roof_brass_left(district)==0)
		if district==1 and copper:
			paid.advance(.05)
			assert(paid.jobs.has(4) and not paid.order)
			var balance: float = paid.brass
			paid.turn_dial(TAU,district,true)
			assert(paid.brass==balance)
	print("Copper roof ",district," | ",reward," brass after refit and restore")

func first_roof(district: int):
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [2,2,0,0] if district==1 else [3,2,1,0]
	if district==2: s.projects[0] = 3
	game.island.populate(s)
	game._process(3)
	game.fly_to(district)
	settle()
	var k := district-1
	var id := district+3
	s.brass = 0
	assert(s.stage(district,1))
	assert(not game.dial_ready(true))
	s.turn_rim(district,TAU)
	game._process(.05)
	assert(game.dial_ready(true) and not game.dial_ready() and not s.turn_dial(1,district))
	if not film:
		stamp_check(s,district)
		# Reach the key price with a pinion in hand. The same drag
		# continues to the new stop, with no jump or extra credit.
		var before = s.simulation_copy()
		var early: PackedVector2Array = game.hud.fitting_path()
		var first := early[0].round()
		button(first,true)
		assert(game.socket_pin>=0)
		for j in range(1,17):
			move(early[j].round())
			game._process(1./24)
		game._process(1./24)
		assert(game.crank_pending==0)
		var phase: float = s.shafts[k]
		s.brass = s.tooling_price(district)
		game._process(0)
		assert(game.dial_ready() and game.socket_pin>=0 and s.shafts[k]==phase,str([game.socket_pin,s.shafts[k],phase,s.progress(id),game.dial_ready()]))
		for j in range(17,41):
			move(early[j].round())
			game._process(1./24)
		assert(game.socket_pin>=0 and absf(s.progress(id)-s.ROW_SPAN)<.005)
		button(early[-1],false)
		game.state = before
		s = before
		game._process(0)
	var origin: float = s.shafts[k]
	var dock: Node3D = game.island.districts.docks[district]
	var wheel := dock.find_child("SocketWheel",true,false) as Node3D
	var pin := dock.find_child("SocketPinion",true,false) as Node3D
	if film:
		cursor = preload("res://tests/pointer.gd").new()
		game.hud.add_child(cursor)
		for j in 24: await sample(Vector2(274,520))
	game.act("focus_roof")
	settle()
	game._process(.05)
	assert(game.roof_focused)
	var path: PackedVector2Array = game.hud.fitting_path()
	assert(path.size()==41)
	var grip := path[0].round()
	if film:
		for j in 24: await sample(Vector2(274,520).lerp(grip,smoothstep(0,23,j)))
	button(grip,true)
	assert(game.socket_pin>=0)
	for j in range(1,path.size()):
		var p := path[j].round()
		move(p)
		await sample(p,true)
		if j==12:
			# Let the governor consume any rounding from the last pixel.
			await sample(p,true)
			var held: float = s.shafts[k]
			move(path[9].round())
			move(p)
			assert(absf(s.shafts[k]-held)<.00001)
		assert(absf(angle_difference(32*wheel.rotation.y+12*pin.rotation.y,PI))<.0001)
		assert(game.dial_slip==0)
	button(path[-1].round(),false)
	assert(s.roofs_seated(s.progress(id))==1 and is_equal_approx(s.progress(id),s.ROW_SPAN))
	assert(is_equal_approx(game.hud.roof_credit,35. if district==1 else 400.),str(game.hud.roof_credit))
	assert(not game.dial_ready(true) and not game.dial_ready())
	assert(is_equal_approx(s.shafts[k]-origin,s.hand_stop(district)*(s.ROW_SPAN/s.HAND_LIMIT-1)))
	if film:
		for j in 32: await sample(path[-1]+Vector2(48,56)*smoothstep(0,18,j))
	var retained: float = s.prepared[k]
	s.cancel_order()
	assert(not s.first_roof_remaining(district) and s.stage(district,2))
	assert(s.prepared[k]==retained and not game.dial_ready(true))
	s.brass = s.tooling_price(district)
	assert(game.dial_ready() and s.turn_dial(TAU,district)>0)
	assert(is_equal_approx(s.progress(id),s.SOCKET_SEAT))
	print("First roof ",district," | shaft ",retained-s.hand_stop(district)," | swap and center handoff")

func exercise(split: bool):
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
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.fly_to(1)
	settle()
	var map = game.island.districts
	var line = map.lines[1]
	var dock: Node3D = map.docks[1]
	var wheel := dock.find_child("SocketWheel",true,false) as Node3D
	var pin := dock.find_child("SocketPinion",true,false) as Node3D
	var crown := dock.find_child("PierCrown",true,false) as MeshInstance3D
	if film and "--rim" in OS.get_cmdline_user_args():
		var plan := "--plan" in OS.get_cmdline_user_args()
		s.brass = s.PROJECT_COSTS[0][0]
		if plan:
			s.brass -= 20
			assert(s.stage(1,1))
		else:
			assert(s.invest(1,0,1))
		var angle := 2.85
		var grip := point(angle).round()
		for i in 10: await sample(grip)
		if plan:
			button(grip,true)
			for i in 5:
				angle += .24
				grip = point(angle).round()
				move(grip)
				await sample(grip,true)
			var held: float = s.shafts[0]
			for i in 20: await sample(grip,true)
			assert(s.order==1 and s.shafts[0]==held and game.dial_slip>.4)
			button(grip,false)
			for i in 9: await sample(grip)
		button(grip,true)
		assert(game.turning_rim==1)
		for i in 120:
			angle += .066
			grip = point(angle).round()
			move(grip)
			await sample(grip,true)
			if not game.turning_rim: break
			assert(not s.couplings[0] and game.dial_slip==0)
		assert(s.couplings[0]==1 and s.tool_ready(1))
		button(grip,false)
		for i in 24: await sample(grip)
		return
	s.brass = 0
	drag(line.origin,line.ports[0])
	assert(s.order==1 and s.turn_rim(1,6)==4)
	s.brass = 139
	game._process(0)
	assert(not game.dial_ready() and s.turn_dial(1,1)==0)
	s.brass = 140
	var p: Vector2 = game.dial_mark()
	for i in 12: await sample(p)
	assert(game.dial_ready() and game.on_dial_handle(p))
	button(p,true)
	assert(game.turning_dial)
	var start: float = s.shafts[0]
	for i in 80:
		if i==18:
			var stopped = s.simulation_copy()
			assert(stopped.turn_dial(TAU,1)>0 and is_equal_approx(stopped.progress(4),0.4))
			stopped.cancel_order()
			assert(stopped.turn_dial(1,1)==0 and stopped.stage(1,2))
			assert(is_equal_approx(stopped.progress(4),0.4))
			s.brass = s.order_price()
		p = game.dial_mark(minf(0.06,s.dial_remaining(1)))
		move(p)
		if not game.dial_ready():
			assert(is_equal_approx(s.progress(4),0.5))
			game._process(0)
		else: await sample(p,true)
		var phase := 32*wheel.rotation.y+12*pin.rotation.y
		assert(absf(angle_difference(phase,PI))<0.0001)
		assert(absf(angle_difference(wheel.rotation.y,-s.shafts[0]))<0.0001)
		var mark: Vector2 = game.screen_point(wheel.to_global(game.socket_index()))
		peak = maxf(peak,p.distance_to(mark))
		if not game.dial_ready(): break
		assert(not s.couplings[0])
		if i>=18: assert(s.jobs.has(4))
	button(p,false)
	assert(s.couplings[0]==1 and absf(s.shafts[0]-start-4)<0.0001)
	for i in 18: await sample(p)
	game._process(60)
	settle()
	assert(s.projects[0]==1)
	s.brass = 0
	drag(line.origin,line.ports[0])
	assert(s.order==1 and s.turn_rim(1,7)==4.75)
	assert(s.next_tool_price(1)==210)
	s.brass = 209
	game._process(0)
	assert(not game.gate_ready() and s.raise_pier(0.5)==0)
	s.brass = 210
	assert(is_equal_approx(game.gate_limit(),0.52))
	p = game.gate_mark(0.25)
	assert(p.distance_to(game.gate_mark(0.52))>20)
	for i in 14: await sample(p)
	assert(game.on_gate(p) and not game.dial_ready() and not wheel.is_visible_in_tree())
	button(p,true)
	assert(game.gate_start>=0)
	if split:
		await two_strokes(p)
		return
	for i in range(1,80):
		if i==24:
			var seated = s.simulation_copy()
			assert(seated.raise_pier(1)>0 and is_equal_approx(seated.progress(4),0.52))
			assert(seated.raise_pier(1)==0 and not seated.jobs.has(4))
			s.brass = s.order_price()
		var progress := minf(0.72,0.25+0.006*i)
		p = game.gate_mark(progress)
		move(p)
		if i==79: game._process(0)
		else: await sample(p,true)
		assert(is_equal_approx(s.progress(4),progress))
		assert(s.couplings[0]==int(i==79) and crown.is_visible_in_tree())
		var mark: Vector2 = game.screen_point(crown.to_global(Vector3.UP*crown.get_aabb().end.y))
		peak = maxf(peak,p.distance_to(mark))
	button(p,false)
	assert(s.couplings[0]==1 and s.jobs.has(4))
	for i in 24: await sample(p)
	print("Terrace grip drift ",peak," px")
	assert(peak<0.01 and s.progress(4)>0.72)

func two_strokes(p: Vector2):
	var s = game.state
	for i in range(1,46):
		p = game.gate_mark(0.25+i*0.006)
		move(p)
		await sample(p,true)
	assert(is_equal_approx(s.progress(4),0.52) and s.order==1)
	assert(game.gate_start<0 and not game.gate_ready())
	# Holding at the pawl must not leave the powered lift stalled.
	for i in 180:
		if s.jobs.has(4): break
		game._process(0.1)
	assert(s.jobs.has(4) and s.couplings[0]==1)
	button(p,false)
	for i in 30: await sample(p)
	var from: float = s.progress(4)
	assert(from>0.52 and from<0.72)
	p = game.gate_mark(from)
	assert(game.on_gate(p))
	button(p,true)
	assert(s.couplings[0]==0)
	for i in range(1,31):
		var goal := lerpf(from,0.72,i/30.0)
		p = game.gate_mark(goal)
		move(p)
		assert(is_equal_approx(s.progress(4),goal))
		await sample(p,true)
	button(p,false)
	assert(s.couplings[0]==1 and not game.gate_ready() and s.progress(4)>0.72)

func pinions(district: int, hz := 0, center := false, early_payment := false):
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
	# Keep the first grip unfunded until the scripted mid-turn
	# payment. Skyport income plus copper can already pay for
	# Terraces during the first grip, so use the opening city.
	s.levels = [2,2,0,0] if district==1 and not hz and not early_payment else [3,2,1,0]
	if district==2: s.projects[0] = 3
	game.island.populate(s)
	game.act("home")
	game._process(3)
	game.fly_to(district)
	settle()
	var k := district-1
	var dock: Node3D = game.island.districts.docks[district]
	var hub := dock.find_child("SocketWheel",true,false) as Node3D
	var gears: Array[Node3D] = []
	for item in game.island.gears:
		if item[0]!=hub and item[0].get_parent().get_parent()==hub.get_parent().get_parent():
			gears.append(item[0])
	assert(gears.size()==3)
	s.brass = 0
	assert(s.stage(district,1))
	s.turn_rim(district,10)
	assert(not game.dial_ready())
	s.brass = s.tooling_price(district)
	game._process(0)
	if row_film:
		game.act("focus_roof")
		settle()
		await last_house(district,hub)
		return
	if center:
		game._process(1./hz)
		var p: Vector2 = game.dial_mark().round()
		if film:
			for j in 8: await sample(p)
		button(p,true)
		for j in 4:
			p = game.dial_mark(.25+j*.11).round()
			move(p)
			if film: await sample(p,true)
			else: game._process(1./hz)
		assert(game.dial_slip>.3)
		if film:
			for j in 20: await sample(p,true)
		button(p,false)
		assert(game.dial_slip==0)
		if not film and hz==60:
			s.brass = s.order_price()
			game._process(1./hz)
			assert(s.couplings[k]==1)
		p = game.dial_mark().round()
		if film:
			for j in 9:
				await sample(p)
				p = game.dial_mark().round()
		var start: float = s.shafts[k]
		var travel: float = s.dial_remaining(district)
		var stop := .50 if s.jobs.has(district+3) else .40
		button(p,true)
		assert(game.turning_dial and game.socket_pin<0)
		var drift := 0.
		for i in range(1,ceili(travel*hz/PI)+1):
			var angle := minf(travel,PI*i/hz)
			var next: Vector2 = game.dial_mark(angle-(s.shafts[k]-start)).round()
			if next!=p:
				p = next
				move(p)
			if not game.turning_dial: game._process(0)
			elif film: await sample(p,true)
			else: game._process(1./hz)
			assert(game.dial_slip<.0001)
			drift = maxf(drift,p.distance_to(game.dial_mark()))
		assert(drift<1.2 and not game.turning_dial)
		assert(is_equal_approx(s.progress(district+3),stop))
		print("Center ",district," @",hz," peak px ",drift," stop ",stop)
		if film:
			for j in 12: await sample(p)
		button(p,false)
		return
	if hz:
		game._process(1./hz)
		var axis := gears[0].get_parent_node_3d()
		var spoke := Vector3(.21,game.island.wheel_index(.264,12).y,0)
		var p: Vector2 = game.screen_point(axis.to_global(spoke)).round()
		var start: float = s.shafts[k]
		var axle: Vector2 = game.socket_pin_center(0).round()
		if film:
			for j in 8: await sample(axle)
		button(axle,true)
		assert(game.socket_pin==0 and not game.rim_valid)
		move(p)
		assert(game.rim_valid and s.shafts[k]==start)
		var worst := 0.
		for i in range(1,2*hz+1):
			var angle := PI*i/hz
			var next: Vector2 = game.screen_point(axis.to_global(spoke.rotated(Vector3.UP,angle))).round()
			if next!=p:
				p = next
				move(p)
			if film: await sample(p,true)
			else: game._process(1./hz)
			worst = maxf(worst,absf(angle-(s.shafts[k]-start)*32/12))
		assert(worst<.11)
		game._process(1./hz)
		var error: float = absf(TAU-(s.shafts[k]-start)*32/12)
		print("Copper ",district," @",hz," worst ",worst," end ",error)
		assert(error<.00001)
		if film:
			button(p,false)
			return
		# A large jump is slip. Never bank it as future motion.
		var stop: float = s.shafts[k]
		p = game.screen_point(axis.to_global(spoke.rotated(Vector3.UP,1.)))
		move(p)
		assert(game.dial_slip>.3)
		assert(s.shafts[k]>stop and s.shafts[k]-stop<=.14*12/32+.00001)
		stop = s.shafts[k]
		for i in 8: game._process(1./hz)
		assert(s.shafts[k]==stop)
		button(p,false)
		return
	if district==1:
		assert(game.district_roof_subject())
		if film: await sample(game.dial_mark())
		game.act("focus_roof")
		settle()
		game._process(0)
		assert(game.roof_focused and game.socket_pin_radius()>35)
	var offset := Vector3(.21,game.island.wheel_index(.264,12).y,0)
	var error := 0.
	for index in 3:
		var pin := gears[index]
		var axis := pin.get_parent_node_3d()
		var p: Vector2 = game.screen_point(axis.to_global(offset))
		if film:
			for j in 5: await sample(p)
		assert(game.socket_pin_at(game.dial_mark())<0)
		assert(game.socket_pin_at(p)==index and game.hud.target(p)=="rim")
		button(p,true)
		assert(game.socket_pin==index and game.turning_dial)
		var shaft: float = s.shafts[k]
		var initial := pin.rotation.y
		for i in 21:
			if index==1 and i==8 and not early_payment: s.brass = s.order_price()
			var travel := .09*i
			p = game.screen_point(axis.to_global(offset.rotated(Vector3.UP,travel)))
			move(p)
			await sample(p,true)
			assert(game.socket_pin==index and not s.couplings[k])
			assert(absf(s.shafts[k]-shaft-travel*12./32)<.0001)
			error = maxf(error,absf(angle_difference(initial+travel,pin.rotation.y)))
			assert(absf(angle_difference(-s.shafts[k],hub.rotation.y))<.0001)
		button(p,false)
		assert(game.socket_pin==-1 and s.couplings[k]==int(early_payment or index>0),str([index,s.brass,s.couplings[k]]))
		if early_payment and index==0:
			assert(s.jobs.has(4) and not s.order)
			print("Copper funded Terraces during first grip | ",game.hud.roof_credit," brass")
		assert(error<.0001)
		await sample(p)
	if not film:
		var axis := gears[0].get_parent_node_3d()
		var p: Vector2 = game.screen_point(axis.to_global(offset))
		button(p,true)
		assert(game.socket_pin==0)
		var start: float = s.shafts[k]
		for step in [-1,-2,-3,-2,-1,0]:
			p = game.screen_point(axis.to_global(offset.rotated(Vector3.UP,.1*step)))
			move(p)
			await sample(p,true)
			assert(absf(s.shafts[k]-start)<.0001)
		for step in range(1,80):
			p = game.screen_point(axis.to_global(offset.rotated(Vector3.UP,.12*step)))
			move(p)
			if not game.turning_dial: break
			await sample(p,true)
		assert(game.socket_pin==-1 and not game.turning_dial and s.couplings[k]==1)
		assert(is_equal_approx(s.progress(district+3),.50))
		button(p,false)
	if district==1:
		game.act("focus_roof")
		settle()
		assert(not game.roof_focused)
	print("Pinions ",district," peak error ",error)
	if not film: await last_house(district,hub)

func last_house(district: int, hub: Node3D):
	var s = game.state
	var id := district+3
	if row_film:
		s.brass = s.order_price()
		assert(s.invest(district,0,1))
		s.turn_dial(TAU,district)
		game._process(0)
	assert(is_equal_approx(s.progress(id),.5) and not game.dial_ready())
	var layer: Node3D = game.island.districts.lifts[district][0][0]
	var last := layer.get_child(s.ROW_HOUSES-1) as Node3D
	var eye := preload("res://orbit_pick.gd").new()
	for i in 300:
		if game.dial_ready(): break
		assert(not last.visible)
		if row_film and s.progress(id)<.60:
			game._process(1./30)
			continue
		await sample(Vector2(395,413))
	assert(game.dial_ready() and s.progress(id)>=s.LAST_HOUSE_START-1e-8)
	var p: Vector2 = game.dial_mark()
	button(p,true)
	assert(game.turning_dial and not s.couplings[district-1])
	for i in 65:
		var work: float = s.progress(id)
		var count := 0
		for j in s.ROW_HOUSES:
			if layer.get_child(j).scale.y==1.: count += 1
		assert(count==s.roofs_seated(work),str([count,work]))
		var mark := hub.to_global(game.socket_index())
		if i%5==0:
			var hit: Vector3 = eye.pick(game.island,game.camera,game.dial_mark())
			assert(eye.found and hit.distance_to(mark)<.01,str([district,i,hit,mark]))
		p = game.dial_mark(minf(.084,s.dial_remaining(district)))
		move(p)
		if not game.turning_dial: break
		await sample(p,true)
	game._process(0)
	assert(s.couplings[district-1]==1 and not game.dial_ready())
	assert(is_equal_approx(s.progress(id),s.LAST_HOUSE_STOP) and absf(last.scale.y-.5)<.001)
	button(p,false)
	for i in 10: await sample(p)
	assert(last.scale.y>.5)
	print("Last roof ",district," at ",frame)
