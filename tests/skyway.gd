extends RefCounted
const S = preload("res://skyway.gd")
var train = preload("res://tests/silk.gd").new()

# Contact phase alone cannot detect a jump by an integer tooth count.
# Check the actual hub angle against the input across complete turns.
var offsets := []
var audit := "--check-harness" in OS.get_cmdline_user_args()
var views := 0
var samples := 0
var clearance := INF
var rpm_error := 0.

# Exercise every gear size at each bend, including the top and bottom
# stops. Fit the entire envelope and beacon inside the playable area.
func check_view(t,n: int):
	var b = t.map.bridge
	var g = t.game
	var origin: Vector3 = b.root.global_position+b.end(g.state,n)
	var direction := Vector3.BACK.rotated(Vector3.UP,b.bearing(n))
	var back: Vector3 = g.camera.global_basis.z.slide(Vector3.UP).normalized()
	for k in 3:
		var seat: Vector3 = origin+direction*b.length_of(k)
		var hub := origin.lerp(seat,.5)
		var edge: Vector2 = g.screen_point(hub-back*(S.TEETH[k]*.05+.12)+Vector3.UP*.09)
		for i in 3:
			var ship: Vector3 = seat+b.station(n,i)
			var keel: Vector2 = g.screen_point(ship+back*.36)
			clearance = minf(clearance,edge.y-keel.y)
			for lift in [0.,1.]:
				var eye: Vector2 = g.screen_point(ship+Vector3.UP*(lift+b.SOCKET))
				var body: Vector2 = g.screen_point(ship+Vector3.UP*(lift+2.6))
				assert(Rect2(25,124,732,515).has_point(eye),str([n,k,i,eye]))
				assert(Rect2(52,153,682,463).has_point(body),str([n,k,i,body]))
		views += 1
	assert(clearance>9.,str([n,clearance]))

# Compare the live readout with the visible screw over a short step.
func check_rate(t):
	var s = t.game.state
	var b = t.map.bridge
	var screw: Node3D = b.decks.back().screw
	var start := S.hoist_rpm(s)
	var angle := screw.rotation.y
	var slot: int = s.couplings[4]
	var dt := 1./120.
	t.wait_for_drive(dt)
	if S.working(s) and slot==s.couplings[4]:
		var rpm := -angle_difference(angle,screw.rotation.y)*60./(TAU*dt)
		var mean := (start+S.hoist_rpm(s))*.5
		rpm_error = maxf(rpm_error,absf(rpm-mean))
		samples += 1
		assert(rpm_error<.05,str([rpm,mean]))
	t.wait_for_drive(.25-dt)

func check_braces(t,mask: int):
	var b = t.map.bridge
	for i in 2:
		var tie: MeshInstance3D = b.braces[i]
		assert(tie.visible==bool(mask&(1<<i)))
		if not tie.visible: continue
		var bounds := tie.get_aabb()
		for j in 2:
			var ship: Node3D = b.ships[i+j]
			var joint: Vector3 = ship.get_child(3).to_global(Vector3.UP*.27)
			var end := tie.to_global(Vector3.UP*(bounds.position.y if not j else bounds.end.y))
			assert(absf(end.distance_to(joint)-.18)<.00005)
			assert(absf(end.y-joint.y)<.00003)
			assert(tie.global_position.y-bounds.size.x*.5>ship.global_position.y+3.89)

func check(t):
	var b = t.map.bridge
	var previous = t.map.yard.fixed.back()
	for wheel in b.inlet:
		train.mesh(previous,wheel,32,32)
		previous = wheel
	if not S.working(t.game.state) and not S.moored(t.game.state): check_braces(t,0)
	elif S.spans(t.game.state).back().harness and b.approach.min()==1.: check_braces(t,3)
	if b.block.visible:
		var d: Dictionary = b.decks.back()
		var cable: Node3D = b.cable
		assert(cable.position.distance_to(d.drum.position)>S.TEETH[d.k]*.05+.18)
		for rope in b.ropes:
			if not rope.visible: continue
			for j in [-.5,.5]:
				assert(rope.to_global(Vector3.UP*j).y>b.root.global_position.y+.85)
	var travel: float = t.game.state.shafts[4]
	for j in b.decks.size():
		var d: Dictionary = b.decks[j]
		var offset: float = d.drum.rotation.y+travel*S.ratio(d.k)
		if j==offsets.size(): offsets.append(offset)
		assert(absf(angle_difference(offsets[j],offset))<.00001)
		train.mesh(previous,d.drum,32,S.TEETH[d.k])
		# Compare screw travel with the actual line shaft, including
		# a drum that continues to turn after the moving nut seats.
		var span: Dictionary = S.spans(t.game.state)[j]
		assert(d.units==span.get("weights",0))
		if d.units:
			var travel_up: float = S.RISE+d.beam.position.y
			assert(absf(angle_difference(d.rig.wheel.rotation.x,-travel_up/b.PULLEY))<.00001)
			assert(absf(d.rig.bob.position.y+.95+travel_up)<.00001)
			for i in 2:
				var rope: Node3D = d.rig.strands[i]
				assert(is_equal_approx(rope.position.y+.5*rope.scale.y,b.HANGER.y))
				var end_y: float = d.beam.position.y-.95 if i else d.rig.bob.position.y
				assert(is_equal_approx(rope.position.y-.5*rope.scale.y,end_y))
		else: assert(d.rig.is_empty())
		assert(d.lamps.get_parent()==d.beam and d.lamps.visible==(span.latched and span.get("market",false)))
		var turns: float = minf(S.TURNS[j],(travel-span.start)*S.ratio(d.k)/TAU)
		assert(absf(angle_difference(d.screw.rotation.y,-turns*TAU))<.00001)
		assert(absf(d.beam.position.y+S.RISE-turns*S.RISE/S.TURNS[j])<.00001)
		assert(d.screw.global_position.distance_to(d.drum.global_position)<.00003)
		if d.out.visible:
			train.mesh(d.drum,d.out,S.TEETH[d.k],32)
			assert(absf(angle_difference(previous.rotation.y+PI*(1.-S.TEETH[d.k]/32.),d.out.rotation.y))<.00001)
			previous = d.out

func try_recall(t,k: int,save: bool):
	var g = t.game
	var s = g.state
	var b = t.map.bridge
	var n := S.count(s)
	var hub: Vector2 = b.point(g,k)
	var hook: Vector2 = b.point(g,k,true)
	assert(Rect2(32,118,710,536).has_point(hook),str(hook))
	var start: Vector2 = b.card(k).get_center()
	var price := S.price(s,k)
	var expected := S.linked(s,k)
	if save:
		var before: float = s.brass
		t.pull(start,hook)
		assert(s.brass==before and S.spans(s).size()==n)
		t.click(start,true,false)
		t.move_to(hub)
		t.click(Vector2(60,275),false,false)
		assert(s.brass==before and S.spans(s).size()==n)
	t.click(start,true,false)
	t.move_to(hub)
	t.wait_for_drive(.4)
	assert(b.seated and b.samples[k].visible and S.spans(s).size()==n)
	train.mesh(b.decks.back().out,b.samples[k],32,S.TEETH[k])
	var angle: float = b.samples[k].rotation.y
	t.move_to(hook)
	t.wait_for_drive(.35)
	assert(absf(angle_difference(angle,b.samples[k].rotation.y))>.01)
	if save: await t.capture("recall")
	angle = b.samples[k].rotation.y
	var brass: float = s.brass
	t.click(hook,false,false)
	assert(S.working(s) and S.spans(s).back().harness and S.spans(s).back().mask==7)
	assert(is_equal_approx(brass-s.brass,price) and not S.can_link(s))
	assert(expected.is_equal_approx(S.forecast(s,k,7)))
	g._process(0.)
	assert(absf(angle_difference(angle,b.decks.back().drum.rotation.y))<.00001)
	for wheel in b.samples: assert(not wheel.visible)

func join(t,n: int):
	var b = t.map.bridge
	var s = t.game.state
	var first := 0 if n%2 else 2
	var last := 2-first
	var load := S.load_at(s)
	var gestures: int = t.gaps.size()
	var released: float = t.released
	for j in 3: assert(Rect2(30,108,728,540).has_point(b.eye(t.game,j)),str(b.eye(t.game,j)))
	# Skipping the central beacon, or leaving the final eye before
	# release, must not grant a load reduction or teach the harness.
	t.click(b.eye(t.game,first),true,false)
	t.click(b.eye(t.game,last),false,false)
	assert(S.can_link(s))
	t.click(b.eye(t.game,first),true,false)
	t.move_to(b.eye(t.game,1))
	t.move_to(b.eye(t.game,last))
	assert(b.crossed==3)
	t.click(Vector2(66,600),false,false)
	t.game._process(0.)
	assert(S.can_link(s) and S.load_at(s)==load)
	check_braces(t,0)
	t.gaps.resize(gestures)
	t.released = released
	if n in [2,3]: await t.capture("before-link%d"%n)
	t.click(b.eye(t.game,first),true,false)
	t.move_to(b.eye(t.game,1))
	t.game._process(0.)
	assert(S.load_at(s)==load)
	check_braces(t,1 if first==0 else 2)
	if n in [2,3,11]: await t.capture("join%d"%n)
	t.move_to(b.eye(t.game,last))
	t.game._process(0.)
	check_braces(t,3)
	assert(S.load_at(s)==load)
	t.click(b.eye(t.game,last),false,false)
	t.game._process(0.)
	assert(S.spans(s).back().harness and is_equal_approx(S.load_at(s),load*S.LINKED))
	check_braces(t,3)
	if n in [2,3,11]: await t.capture("linked%d"%n)

func dispatch_fleet(t,k: int):
	var g = t.game
	var s = g.state
	var b = t.map.bridge
	var hub: Vector2 = b.point(g,k)
	var grip: Vector2 = b.fleet_grip(k).get_center()
	var n := S.count(s)
	var quote := S.fleet_forecast(s,k)
	var fee := S.price(s,k)
	var trained := S.prepared(s)
	if not n:
		var cash: float = s.brass
		t.pull(grip,Vector2(70,350))
		assert(s.brass==cash and not S.spans(s))
		for mask in 8:
			var test = s.simulation_copy()
			for i in 3: test.fleet.stays[i] = 0 if mask & (1<<i) else -1
			assert(S.prepared(test)==(mask==7))
			var before := S.fleet_forecast(test,k)
			assert(S.place(test,k,S.Launch.FLEET))
			assert(S.can_link(test)==(mask!=7))
			assert(is_equal_approx(S.load_at(test),before.x))
	t.click(grip,true,false)
	t.move_to(hub)
	t.wait_for_drive(.35)
	assert(b.dispatch and b.held==k and b.samples[k].visible and S.spans(s).size()==n)
	if not n: await t.capture("fleet-drop")
	var brass: float = s.brass
	var shaft: float = s.shafts[4]
	var angle: float = b.samples[k].rotation.y
	t.click(hub,false,false)
	g._process(0.)
	assert(S.working(s) and S.spans(s).back().mask==7 and S.spans(s).back().harness==trained)
	assert(s.shafts[4]==shaft and is_equal_approx(brass-s.brass,fee))
	assert(quote.is_equal_approx(S.forecast(s,k,7)))
	assert(absf(angle_difference(angle,b.decks.back().drum.rotation.y))<.00001)

func gather(t,k: int,n: int):
	var b = t.map.bridge
	var game = t.game
	var s = game.state
	var span: Dictionary = S.spans(s).back()
	var load := S.load_at(s)
	var start: Vector2 = b.tow_ring(0 if n%2==0 else 2)
	var last: Vector2 = b.tow_ring(2 if n%2==0 else 0)
	if n==0:
		await t.capture("solo-tow")
		t.click(start,true,false)
		t.move_to(last)
		assert(b.gathered==7)
		t.click(Vector2(50,600),false,false)
		assert(span.mask==0 and S.load_at(s)==load)
		assert(not S.attach(s,0,true) and not S.attach(s,8,true))
		# Replay a partial tow, then hold the last ring past the upper stop.
		var trial = s.simulation_copy()
		game.state = trial
		t.click(start,true,false)
		t.move_to(b.tow_ring(1))
		assert(b.gathered==3)
		t.click(b.point(game,k,true),false,false)
		assert(S.spans(trial).back().mask==3 and S.spans(s).back().mask==0)
		assert(is_equal_approx(S.load_at(trial),S.effort(trial,k,3)))
		assert(not S.attach(trial,6,true) and S.spans(trial).back().mask==3)
		t.click(last,true,false)
		assert(b.gathered==4)
		trial.advance_offline(180.)
		t.click(b.point(game,k,true),false,false)
		assert(not S.working(trial) and S.spans(trial).back().mask==3)
		game.state = s
		game.save()
		b.sync(t.map,s)
	t.wait_for_drive(t.decision)
	assert(S.working(s))
	t.click(start,true,false)
	t.wait_for_drive(.35)
	t.move_to(last)
	assert(b.gathered==7 and span.mask==0 and S.load_at(s)==load)
	t.wait_for_drive(.35)
	var pier: Vector2 = b.point(game,k,true)
	t.move_to(pier)
	if n in [0,3]: await t.capture("gather%d"%n)
	var at := S.fraction(s)
	var funds: float = s.brass
	var before: float = s.shafts[4]
	var expected := S.effort(s,k,7)*(S.LINKED if S.prepared(s) else 1.)
	t.click(pier,false,false)
	assert(span.mask==7 and span.harness==S.prepared(s))
	assert(is_equal_approx(S.load_at(s),expected) and S.fraction(s)==at)
	assert(s.shafts[4]==before and s.brass==funds and not S.attach(s,7,true))
	t.wait_for_drive(.65)
	check(t)
	if n==3: await t.capture("fleet-return")

func inspect_pulley(t,percent: int):
	var game = t.game
	var y = t.map.bridge
	var view := [game.focus,game.yaw,game.pitch,game.zoom,game.hud.visible]
	game.hud.hide()
	game.focus = y.decks[5].drum.global_position-Vector3.UP*2.77
	game.yaw = y.heading(5)+.19
	game.pitch = .12
	game.zoom = 7.1
	var near: float = game.camera.near
	game.camera.near = 28.
	game.update_camera()
	await RenderingServer.frame_post_draw
	var img = t.root.get_texture().get_image()
	assert(img.save_png(OS.get_environment("NORTH_SHOTS").path_join("pulley-%d.png"%percent))==OK)
	game.camera.near = near
	game.focus = view[0]
	game.yaw = view[1]
	game.pitch = view[2]
	game.zoom = view[3]
	game.hud.visible = view[4]
	game.update_camera()

var funded := 0

# Compare a combined refit and launch against two separate actions
# without spending the control run's brass or advancing its clock.
func refit_launch(t,ship: int):
	var g = t.game
	var b = t.map.bridge
	var original = g.state
	var n := S.count(original)
	var k := 2
	var s = original.simulation_copy()
	g.state = s
	var trial = s.simulation_copy()
	assert(S.refit(trial,ship,n))
	var price := S.price(trial,k)
	assert(price<S.price(s,k))
	s.brass = price-1.
	t.click(b.card(0).get_center(),true,false)
	b.sync(t.map,s)
	assert(b.held==0 and not S.forecast(s,0,0).z and S.fleet_forecast(s,0).z>0.)
	await t.capture("tow-load")
	t.click(Vector2(40,135),false,false)
	var start: Vector2 = b.balloon(g,ship)
	var end: Vector2 = b.fleet_grip(k).get_center()
	var roles: Array = s.fleet.roles.duplicate()
	t.pull(start,end)
	assert(s.brass==price-1. and s.fleet.roles==roles and not S.working(s))
	assert(not S.refit_launch(s,ship,n-1,k))
	s.brass = price
	b.finish_request()
	b.compare(s,1.)
	b.finish_request()
	var before: Vector2 = s.skyway_timing(k)
	var hint: int = b.trade_hint(s)
	if hint>=0:
		assert(b.alternate[hint].y+4.<b.quotes[hint].y)
		await t.capture("refit-tip")
	t.click(start,true,false)
	t.move_to(end)
	b.finish_request()
	b.compare(s,1.)
	b.finish_request()
	assert(b.alternate.size()==3 and b.alternate[k].is_equal_approx(before))
	var bid: Vector2 = b.quotes[k]
	assert(bid.x==0. and is_finite(bid.y) and b.preview.fleet.roles==trial.fleet.roles)
	b.sync(t.map,s)
	assert(b.samples[k].visible)
	await t.capture("refit-tow")
	assert(s.brass==price and s.fleet.roles==roles)
	var phase: float = s.shafts[4]
	t.click(end,false,false)
	assert(s.brass==0. and s.shafts[4]==phase and s.fleet.roles==trial.fleet.roles)
	assert(S.working(s) and S.spans(s).back().mask==7 and S.spans(s).back().harness)
	s.advance_offline(bid.y-.04)
	assert(S.working(s))
	s.advance(.08)
	assert(not S.working(s))
	print("Refit and launch | ",before," → ",bid," | ",price," brass")
	g.state = original
	b.sync(t.map,original)

func inspect_berth(t,n: int):
	var g = t.game
	var b = t.map.bridge
	var base = g.state
	var s = base.simulation_copy()
	g.state = s
	s.brass = 800146.
	b.flight(s,.6)
	b.sync(t.map,s)
	var price := S.price(s,2)
	var original: Array = s.fleet.roles.duplicate()
	var ship: int = original.find(0)
	var point: Vector2 = b.balloon(g,ship)
	for i in 3:
		var p: Vector2 = b.balloon(g,i)
		assert(Rect2(55,175,680,410).has_point(p),str([n,i,p]))
		assert(b.at_ship(g,p)==i and b.ships[i].visible)
		for k in 3: assert(p.distance_to(b.point(g,k))>90)
	assert(not S.refit(s,ship,n-1))
	for probe in 2:
		if probe:
			t.click(point,true,false)
			assert(b.held==b.REFIT+ship)
		b.finish_request()
		b.compare(s,1.)
		b.finish_request()
		assert(b.quotes.size()==3)
		assert((b.preview!=null)==bool(probe))
		b.sync(t.map,s)
		if n==11: await t.capture("crown%d"%probe)
		if probe:
			assert(b.preview.fleet.roles[ship]==1)
			assert(b.ships[ship].get_child(2).mesh==t.map.yard.stock[6])
		for k in 3:
			var trial = s.simulation_copy()
			if probe: assert(S.refit(trial,ship,n))
			var q: Vector2 = b.quotes[k]
			var fee := S.price(trial,k)
			if q.x>0.:
				assert(is_finite(q.x))
				trial.advance_offline(q.x-.02)
				assert(trial.brass<fee)
				trial.advance(.021)
			assert(S.place(trial,k,S.Launch.FLEET))
			assert(not S.refit(trial,ship,n))
			if is_finite(q.y):
				trial.advance_offline(q.y-q.x-.04)
				assert(S.working(trial))
				trial.advance(.08)
				assert(not S.working(trial))
			if n==11: print("Crown ",probe," ",S.TEETH[k]," costs ",fee," times ",q)
			funded += 1
		assert(s.brass==800146. and s.fleet.roles==original)
	t.click(Vector2(40,135),false,false)
	assert(s.fleet.roles==original and s.brass==800146.)
	t.pull(point,point)
	assert(s.fleet.roles[ship]==1 and S.price(s,2)<price and s.brass==800146.)
	t.pull(point,point)
	assert(s.fleet.roles==original and S.price(s,2)==price)
	if n==11:
		await refit_launch(t,ship)
		try_trade(t)
	g.state = base
	b.sync(t.map,base)
	b.finish_request()
	b.compare(base,0.)
	b.finish_request()
	assert(b.quotes.size()==3 and b.quotes[2].x==0.)

# Replay the alternative on a copy to keep the campaign control route
# comparable across versions, including the phase of later machines.
func try_trade(t):
	var g = t.game
	var b = t.map.bridge
	var base = g.state
	var s = base.simulation_copy()
	g.state = s
	b.flight(s,.6)
	b.sync(t.map,s)
	var cold: Vector2 = s.skyway_timing(2)
	var at: float = t.elapsed
	var released: float = t.released
	var gestures: int = t.gaps.size()
	for i in 3:
		if s.fleet.roles[i]!=0: continue
		t.wait_for_drive(1.)
		var p: Vector2 = b.balloon(g,i)
		t.pull(p,p)
	assert(s.fleet.roles.count(1)==3 and S.price(s,2)==2100000)
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		var saved = s.get_script().new()
		saved.restore(0.)
		assert(saved.fleet.roles==s.fleet.roles)
	var q: Vector2 = s.skyway_timing(2)
	t.wait_for_drive(q.x+.02)
	var start: Vector2 = b.fleet_grip(2).get_center()
	t.pull(start,b.point(g,2))
	assert(S.working(s) and S.spans(s).back().harness)
	t.wait_for_drive(q.y-q.x-.05)
	assert(S.working(s))
	t.wait_for_drive(.1)
	assert(not S.working(s))
	print("Crown wide | ",cold," to ",q," | total ",t.elapsed-at)
	assert(t.elapsed-at<cold.y and q.x<20.)
	t.elapsed = at
	t.released = released
	t.gaps.resize(gestures)
	g.state = base
	b.sync(t.map,base)

func hoist_seconds(s) -> float:
	var trial = s.simulation_copy()
	var quote = trial.StageQuote.new()
	quote.shaft_target = S.limit(trial)
	trial._integrate(300.,trial.WATCH_SHAFT,quote)
	return quote.seconds

func hand_button(g,p: Vector2,down: bool):
	var event := InputEventMouseButton.new()
	event.position = p
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	g._input(event)

func check_hand_rates(original,k: int):
	var shaft := 0.
	var energy := 0.
	for hz in [30,60,120]:
		var s = original.simulation_copy()
		var pawl := preload("res://hand_pawl.gd").new()
		pawl.previous = Vector2.RIGHT
		var work := 0.
		for frame in hz:
			pawl.trace_turn(Vector2.from_angle(2.3*S.ratio(k)*(frame+1)/hz),1.)
			var arc := pawl.take_turn(1./hz,1./S.ratio(k),s.HAND_HUB_SPEED)
			s.advance(1./hz,0,false,0.,false,arc)
			work += s.hand_work
		var travel: float = s.shafts[4]-original.shafts[4]
		assert(work>0 and work<=6.*minf(travel,2.3)+.0001)
		if hz==30:
			shaft = travel
			energy = work
		assert(absf(shaft-travel)<.02 and absf(energy-work)<.25,str([hz,k,shaft,travel,energy,work]))

func hand_test(t,n: int):
	var g = t.game
	var b = t.map.bridge
	var original = g.state
	var s = original.simulation_copy()
	g.state = s
	g._process(0.)
	var wheel: Node3D = b.decks.back().drum
	var k: int = b.decks.back().k
	if n<3: check_hand_rates(original,k)
	var center: Vector2 = b.hand_center(g)
	var radius: Vector2 = b.hand_radius(g)*Vector2(1,g.view_sine)
	var angle := -2.65
	var p := center+radius*Vector2.from_angle(angle)*.92
	assert(b.hand_hit(g,p))
	assert(not b.hand_hit(g,center))
	hand_button(g,p,true)
	assert(b.held==b.HAND,str([n,p,b.held]))
	var unassisted = s.simulation_copy()
	for sign in [-1,1]:
		angle += sign*.23
		t.move_to(center+radius*Vector2.from_angle(angle)*.92)
		g._process(1./60)
		unassisted.advance(1./60)
		assert(s.hand_work<1e-5)
	assert(is_equal_approx(unassisted.shafts[4],s.shafts[4]))
	var energy := 0.
	var seconds := hoist_seconds(s)
	var start: float = s.shafts[4]
	var before: float = wheel.rotation.y
	for j in 60:
		angle += 2.3*S.ratio(k)/60.
		p = center+radius*Vector2.from_angle(angle)*.92
		t.move_to(p)
		g._process(1./60)
		energy += s.hand_work
		assert(s.hand_work<=6.*s.HAND_HUB_SPEED/60.+.00001)
		var spin: float = (s.shafts[4]-start)*S.ratio(k)
		assert(absf(angle_difference(before-spin,wheel.rotation.y))<.00001)
		if j==36 and n in [0,1,2,5,11]: await t.capture("hand-%d"%n)
	assert(energy>0 and energy<=6.*2.3+.0001)
	hand_button(g,p,false)
	assert(b.held<0)
	var after := hoist_seconds(s)
	print("Hoist hand | ",n," | ",S.TEETH[k],"T | ",energy," J | ",seconds," → ",after," s")
	if is_finite(seconds):
		assert(after+1.<seconds)
		assert(absf(t.map.assist.timing.saved-(seconds-1.-after))<.001)
	# Refuse leftover work at the exact upper stop, including a
	# single frame that crosses it. The ordinary shaft keeps coasting.
	s.shafts[4] = S.limit(s)-.001
	s.advance(.05,0,false,0.,false,.09)
	assert(not S.working(s) and s.hand_work>0. and s.hand_work<=.00601)
	g._process(.05)
	assert(s.hand_work==0.)
	s = original.simulation_copy()
	s.couplings[4] = 0
	s.advance(.05,0,false,0.,false,.1)
	assert(s.hand_work==0.)
	g.state = original
	g._process(0.)

# Hold for at most two seconds per pull. Advance the same clock as
# the campaign, including the return to the rim and the time between pulls.
func crank(t,n: int):
	var b = t.map.bridge
	var s = t.game.state
	var k: int = b.decks.back().k
	var center: Vector2 = b.hand_center(t.game)
	var radius: Vector2 = b.hand_radius(t.game)*Vector2(1,t.game.view_sine)
	var p := center+radius*Vector2.from_angle(-2.65)*.92
	t.click(p,true,false)
	assert(b.held==b.HAND)
	for j in 60:
		var angle := -2.65+(j+1)*2.3*S.ratio(k)/30.
		p = center+radius*Vector2.from_angle(angle)*.92
		t.move_to(p)
		t.wait_for_drive(1./30.)
		if not S.working(s): break
		if j==50 and n==11 and S.fraction(s)<.5: await t.capture("hand-result")
	t.click(p,false,false)
	assert(b.held<0)

var rig_changes := 0

func try_rig(t,n: int):
	var g = t.game
	var s = g.state
	var b = t.map.bridge
	var stalled := n==6
	t.wait_for_drive(1.5 if stalled else .55)
	var i: int = s.fleet.roles.find(1 if n!=4 else 0)
	assert(i>=0 and S.working(s) and b.approach[i]==1.)
	var roles: Array = s.fleet.roles.duplicate()
	var old := S.load_at(s)
	var start: Vector2 = b.fleet_grip(i).get_center()
	var end: Vector2 = b.balloon(g,i)
	var before := hoist_seconds(s)
	print("Tow ",n," roles ",roles," | ",old," Nm | ",before,"s | ",s.North.forecast(s,s.couplings[4]))
	assert(is_inf(before)==stalled)
	assert(not S.rerig(s,i,n-1,roles) and not S.rerig(s,i,n,[]))
	t.pull(start,b.balloon(g,(i+1)%3))
	assert(s.fleet.roles==roles)
	if stalled:
		assert(b.reduction_hint(s).contains("Reduction [1]"))
		await t.capture("stall-role")
		t.key(KEY_1)
		assert(b.reduction_hint(s)=="" and is_finite(hoist_seconds(s)) and roles==s.fleet.roles)
		t.key(KEY_2)
		assert(is_inf(hoist_seconds(s)))
	elif n==3: await t.capture("mid-shift")
	t.click(start,true,false)
	assert(b.held==b.RERIG+i)
	t.wait_for_drive(.25)
	end = b.balloon(g,i)
	t.move_to(end)
	b.compare(s,.21)
	var quote: Dictionary = b.rig_quote
	assert(quote.safe and is_finite(quote.after))
	assert(s.fleet.roles==roles and S.load_at(s)==old)
	await t.capture("stall-fix" if stalled else ("shift-now" if n==3 else "mid-trade"))
	var travel: float = s.shafts[4]
	var angle: float = b.decks.back().drum.rotation.y
	var brass: float = s.brass
	var motor: float = s.stall_torque()
	var turn: float = s.yield_per_turn()
	var line: Dictionary = S.spans(s).back().duplicate(true)
	t.click(end,false,false)
	g._process(0.)
	assert(s.fleet.roles[i]!=roles[i] and s.brass==brass and travel==s.shafts[4])
	assert(line==S.spans(s).back() and angle==b.decks.back().drum.rotation.y)
	assert(is_equal_approx(quote.motor,s.stall_torque()-motor))
	assert(is_equal_approx(quote.income,s.yield_per_turn()-turn))
	assert(is_equal_approx(quote.load,s.North.cam_load(s)))
	assert(is_equal_approx(quote.capacity,s.North.forecast(s,s.couplings[4]).x))
	assert(is_equal_approx(quote.after,hoist_seconds(s)))
	var replay = s.simulation_copy()
	replay.advance_offline(quote.after-.005)
	assert(S.working(replay))
	replay.advance_offline(.01)
	assert(not S.working(replay))
	var landed: Array = replay.fleet.roles.duplicate()
	assert(not S.rerig(replay,i,n,landed) and replay.fleet.roles==landed)
	rig_changes += 1
	check(t)
	if stalled:
		var applied: Array = s.fleet.roles.duplicate()
		assert(not S.rig_offer(s,i,n).safe)
		t.pull(start,end)
		assert(applied==s.fleet.roles)
		t.wait_for_drive(.75)
		assert(s.shafts[4]>travel and S.load_at(s)<old)
		assert(b.reduction_hint(s).contains("Reduction [1]"))
		await t.capture("mid-result")
		if not s.governor: t.key(KEY_A)
	print("Refit ",n," | ",old," → ",S.load_at(s)," Nm | ",quote.before," → ",quote.after,"s")

func play(t):
	var rigging := "--sky-silk" in OS.get_cmdline_user_args()
	var b = t.map.bridge
	var s = t.game.state
	var start: float = t.elapsed
	var fast: bool = t.decision==1.
	var hand_hoist := "--hand-hoist" in OS.get_cmdline_user_args()
	var rings := "--tow-rings" in OS.get_cmdline_user_args()
	var dispatch := not fast and "--sky-dispatch" in OS.get_cmdline_user_args()
	var assist := not fast and "--sky-harness" in OS.get_cmdline_user_args()
	t.visit(t.map.yard.mark(t.game).get_center())
	t.visit(b.LINK.get_center())
	assert(b.inside)
	await t.capture("skyway")
	t.key(KEY_F1)
	assert(t.game.controls_open)
	await t.capture("sky-help")
	t.key(KEY_ESCAPE)
	t.pull(b.card(0).get_center(),Vector2(80,200))
	assert(S.spans(s).is_empty() and not S.place(s,0,S.Launch.RECALL))
	var empty = s.simulation_copy()
	empty.brass = 0
	assert(not S.place(empty,0) and not S.place(empty,0,S.Launch.FLEET))
	var free := "--free-output" in OS.get_cmdline_user_args()
	var invest := "skyway" in OS.get_cmdline_user_args() and not free
	var shops := 0
	for n in S.LOAD.size():
		assert(S.shops(s)==shops)
		assert(S.count(s)==n)
		if audit: check_view(t,n)
		if fast and n==6:
			t.visit(b.LINK.get_center())
			var y = t.map.yard
			assert(y.inside)
			for i in 3:
				if s.fleet.roles[i]==1:
					t.wait_for_drive(t.decision)
					t.pull(y.spool(0).get_center(),y.row(i).get_center())
					break
			assert(s.Air.total(s,0)==8)
			t.visit(b.LINK.get_center())
		var k := 2
		if fast:
			for slot in 2:
				if S.forecast(s,slot,7).z>S.forecast(s,k,7).z: k = slot
		elif dispatch and "--wide-spans" not in OS.get_cmdline_user_args():
			for slot in 2:
				if S.fleet_forecast(s,slot).z>S.fleet_forecast(s,k).z: k = slot
		elif assist and S.trained(s) and "--wide-spans" not in OS.get_cmdline_user_args():
			for slot in 2:
				if S.linked(s,slot).z>S.linked(s,k).z: k = slot
		elif n<3: k = n
		if "--bridge-refit" in OS.get_cmdline_user_args() and n>=3: await inspect_berth(t,n)
		if rigging and n==6:
			k = 0
			for i in 3:
				if s.fleet.roles[i]==0:
					var target: Vector2 = b.balloon(t.game,i)
					t.pull(target,target)
			assert(s.fleet.roles.count(1)==3)
			if s.governor: t.key(KEY_A)
			t.key(KEY_2)
		var outbound: Array = s.fleet.roles.duplicate()
		var trade := n==11 and "--trade-garden" in OS.get_cmdline_user_args()
		if trade:
			assert(k==2 and s.brass<S.price(s,k))
			for i in 3:
				if s.fleet.roles[i]!=0: continue
				t.wait_for_drive(t.decision)
				var dock: Vector2 = b.balloon(t.game,i)
				t.pull(dock,dock)
			assert(s.fleet.roles.count(1)==3)
		elif t.hands_on and fast and n==11 and s.brass<S.price(s,k): try_trade(t)
		var fee := S.price(s,k)
		t.wait_for_drive(t.decision)
		for j in 100:
			if s.brass>=fee: break
			t.wait_for_drive(1.)
		print("Span ",n," / ",S.TEETH[k],"T / ",fee," / ",t.elapsed-start)
		var p: Vector2 = b.point(t.game,k)
		assert(Rect2(30,112,710,536).has_point(p),str(p))
		if fast and n==4:
			# Compare both placements from an identical save at the
			# same gear and price, without shifting the baseline clock.
			var elapsed: float = t.elapsed
			var released: float = t.released
			var gestures: int = t.gaps.size()
			t.game.state = s.simulation_copy()
			await try_recall(t,k,true)
			t.game.state = s
			t.elapsed = elapsed
			t.released = released
			t.gaps.resize(gestures)
			t.game._process(0.)
		var recall := assist and S.trained(s)
		if n==0 and S.trial(s)>=0:
			if S.trial(s)!=k: t.pull(b.card(k).get_center(),p)
			assert(S.trial(s)==k)
			b.sync(t.map,s)
			var funds: float = s.brass
			if audit:
				# Changing a trial remains free even over the fleet label.
				# Only the mounted wheel offers a paid fleet launch.
				var trial = s.simulation_copy()
				t.game.state = trial
				var other := (k+1)%3
				t.pull(b.fleet_grip(other).get_center(),b.point(t.game,other))
				assert(S.trial(trial)==other and trial.brass==funds and not S.spans(trial))
				t.pull(b.fleet_grip(other).get_center(),b.point(t.game,other))
				assert(S.working(trial) and S.spans(trial).back().mask==7)
				assert(trial.brass==funds-S.price(s,other))
				t.game.state = s
				b.sync(t.map,s)
			var angle: float = b.samples[k].rotation.y
			assert(b.lift_hit(t.game,k,b.lift_button(p).get_center()))
			t.pull(p,p)
			assert(s.brass==funds-fee and S.trial(s)==-1)
			b.sync(t.map,s)
			assert(absf(angle_difference(angle,b.decks[0].drum.rotation.y))<.00001)
		elif dispatch or trade:
			await dispatch_fleet(t,k)
		elif recall:
			await try_recall(t,k,n==4)
		else:
			t.pull(b.card(k).get_center(),p)
		assert(S.working(s) and not S.latch(s) and not S.place(s,k))
		if n==1:
			var legacy = s.simulation_copy()
			S.spans(legacy).back().erase("weights")
			assert(not S.ballast(legacy) and S.ballast(s)==S.frontage(S.spans(s)[0].gear))
			assert(is_equal_approx(S.effort(legacy,k,0),S.LOAD[n]*S.ratio(k)))
		if n==0 and OS.get_environment("SKYWAY_FRAMES"):
			await preload("res://tests/skyway_motion.gd").new().record(t,OS.get_environment("SKYWAY_FRAMES"))
		t.wait_for_drive(.2)
		check(t)
		assert(not b.decks.back().out.visible)
		if hand_hoist: await hand_test(t,n)
		if rings: await gather(t,k,n)
		elif not trade and not dispatch and not recall and (fast or (assist and n>=2) or not S.forecast(s,k,0).z):
			for ship in 3:
				t.wait_for_drive(t.decision)
				if not S.working(s): break
				t.pull(b.card(ship).get_center(),b.point(t.game,k,true))
				t.game._process(0.)
				check(t)
				assert(S.spans(s).back().mask & (1<<ship))
				assert(not S.tow(s,ship))
				if n==3 and ship==1:
					t.wait_for_drive(.6)
					await t.capture("tow")
		if S.working(s) and S.can_link(s) and (fast or assist or dispatch or rings) and "--sky-dock" not in OS.get_cmdline_user_args():
			t.wait_for_drive(t.decision)
			if S.working(s) and S.can_link(s):
				if dispatch: await t.capture("teach-harness")
				await join(t,n)
		if rigging and n in [3,4,6]: await try_rig(t,n)
		if dispatch and n==0:
			t.wait_for_drive(.6)
			check(t)
			await t.capture("fleet-towing")
		if n==6:
			if OS.get_environment("NORTH_SAVE_TEST")=="1":
				assert(s.save_game()==OK)
				var saved = s.get_script().new()
				saved.restore(0.)
				assert(S.spans(saved).size()==S.spans(s).size())
				assert(S.shops(saved)==shops)
				for index in S.spans(s).size():
					var live: Dictionary = S.spans(s)[index]
					var restored: Dictionary = S.spans(saved)[index]
					for field in ["gear","latched","mask","harness","weights"]: assert(live[field]==restored[field])
					# Text saves round the last decimal of the shaft angle.
					for field in ["start","stop"]: assert(absf(live[field]-restored[field])<1e-9)
			var copy = s.simulation_copy()
			var sample = s.simulation_copy()
			copy.advance_offline(360.)
			for step in 720: sample.advance(.5)
			assert(is_equal_approx(copy.brass,sample.brass))
			assert(is_equal_approx(copy.shafts[4],sample.shafts[4]))
		var shots := [10,50,90] if free and n==5 and OS.get_environment("NORTH_SHOTS")!="" else []
		for frame in 1200:
			if shots and S.fraction(s)*100>=shots[0]:
				if shots[0]==50: await t.capture("lifting")
				await inspect_pulley(t,shots.pop_front())
			if not S.working(s): break
			if hand_hoist and frame%32==12 and S.fraction(s)<.95:
				await crank(t,n)
			elif audit and frame<12: check_rate(t)
			else: t.wait_for_drive(.25)
			if frame%20==0: check(t)
		assert(not S.working(s) and S.hoist_rpm(s)==0.)
		if dispatch and S.can_link(s):
			assert(S.moored(s) and not S.load_at(s))
			if OS.get_environment("NORTH_SAVE_TEST")=="1":
				assert(s.save_game()==OK)
				var docked = s.get_script().new()
				docked.restore(0.)
				docked.advance_offline(120.)
				assert(S.moored(docked) and S.link(docked) and S.latch(docked) and S.prepared(docked))
			var skip = s.simulation_copy()
			assert(S.latch(skip) and not S.can_link(skip) and not S.prepared(skip))
			t.wait_for_drive(t.decision)
			await t.capture("moored")
			var angle: float = s.shafts[4]
			var funds: float = s.brass
			await join(t,n)
			assert(s.shafts[4]==angle and s.brass==funds and not S.working(s))
			await t.capture("moored-trained")
		if trade or (n==11 and "--bridge-refit" in OS.get_cmdline_user_args()):
			t.wait_for_drive(.65)
			assert(S.handover(s))
			if not trade:
				var ship: int = s.fleet.roles.find(0)
				var berth_point: Vector2 = b.balloon(t.game,ship)
				t.pull(berth_point,berth_point)
				assert(s.fleet.roles[ship]==1)
			for i in 3:
				if s.fleet.roles[i]==outbound[i]: continue
				t.wait_for_drive(t.decision)
				var dock: Vector2 = b.balloon(t.game,i)
				t.click(dock,true,false)
				assert(b.preview and b.preview.stall_torque()>s.stall_torque())
				await t.capture("homeward")
				t.click(dock,false)
			assert(s.fleet.roles==outbound)
		if n==7: await t.capture("latch")
		t.wait_for_drive(t.decision)
		assert(S.shops(s)==shops)
		var before: float = s.yield_per_turn()
		var quoted: float = s.North.trade_gain(s,S.SHOP_TRADE)*(k+1)
		var market := invest and n!=0
		var balance: float = s.brass
		var price := S.SHOP_PRICE*(k+1)
		var poor = s.simulation_copy()
		poor.brass = price-1
		assert(not S.latch(poor,true) and poor.brass==price-1 and S.latch(poor))
		if n+1<S.LOAD.size():
			var paid = s.simulation_copy()
			paid.brass = price
			assert(S.latch(paid,true) and not S.ballast(paid))
			assert(S.ballast(poor)==k+1)
			for option in 3:
				for lines in [0,3,7]:
					assert(is_equal_approx(S.effort(poor,option,lines),S.effort(paid,option,lines)*(1.-.2*(k+1))))
		else: assert(not S.ballast(poor))
		assert(not S.retrofit(s))
		t.pull(b.card(int(market)).get_center(),b.point(t.game,k,true))
		if market: shops += k+1
		assert(s.brass==balance-(price if market else 0))
		assert(S.shops(s)==shops and quoted>0.)
		assert(is_equal_approx(s.yield_per_turn()-before,quoted if market else 0.))
		if n==7:
			b.sync(t.map,s)
			await t.capture("shops-open")
		t.settle()
		t.wait_for_drive(.8)
		assert(S.count(s)==n+1 and not S.latch(s))
		check(t)
		if n==6: await t.capture("choose")
	if free: assert(t.gaps.all(func(gap): return gap[0]<60.))
	if rings:
		assert(t.gaps.all(func(gap): return gap[0]<35.))
		assert(t.elapsed-start<400.)
	if dispatch:
		assert(t.elapsed-start<370.)
		assert(t.gaps.all(func(gap): return gap[0]<35.))
	if "--bridge-refit" in OS.get_cmdline_user_args():
		assert(funded==54)
		print("PASS: Airship refits ",funded)
	if audit:
		print("Skyway view | ",views," layouts | minimum projected clearance ",clearance," px | ",samples," screw steps | peak rpm error ",rpm_error)
		assert(views==36 and samples>=100)
	assert(b.wide and not S.place(s,2))
	if rings or assist or dispatch: assert(S.trained(s) and S.spans(s)[4].harness)
	var plain = s.simulation_copy()
	plain.fleet.erase("spans")
	var gain: float = s.yield_per_turn()-plain.yield_per_turn()
	assert(is_equal_approx(gain,s.North.trade_gain(s,S.SHOP_TRADE*shops)))
	print("Skyway shops | ",shops," | ",gain," brass/turn")
	await t.capture("panorama")
	t.key(KEY_V)
	t.settle()
	await t.capture("terminus")
	if invest or free:
		var closed := S.shops(s,false)
		assert(closed==(33 if free else S.frontage(S.spans(s)[0].gear)))
		var empty_purse = s.simulation_copy()
		empty_purse.brass = 0.
		assert(not S.retrofit(empty_purse) and S.shops(empty_purse)==shops)
		var funds: float = s.brass
		t.pull(b.RETROFIT.get_center(),b.RETROFIT.get_center())
		assert(S.shops(s)==shops+closed and s.brass==funds-closed*S.SHOP_PRICE)
		assert(not S.retrofit(s))
		t.wait_for_drive(.1)
		check(t)
		await t.capture("retrofit")
	t.key(KEY_ESCAPE)
	t.settle()
	await t.capture("east")
	if rigging:
		assert(rig_changes==3)
		print("PASS: Skyway silk")
	print("PASS: skyway | %.2f seconds | %.2f cumulative"%[t.elapsed-start,t.crown+t.elapsed])
