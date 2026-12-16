extends "res://tests/rim.gd"
## Fit the loose driver before funding. Follow the actual bearing with
## pointer samples through a reversal, cancellation and automatic takeover.
const State = preload("res://kingdom.gd")
var output := OS.get_environment("CAPTURE_DIR")

func photo(title: String):
	if not output: return
	game.hud.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	assert(frame.save_png(output.path_join(title+".png"))==OK)

func at(id: int, angle: float) -> Vector2:
	var center: Vector3 = game.state.PLOTS[id]+Vector3.UP*game.island.SOCKET_FACE
	return game.screen_point(center+Vector3.BACK.rotated(Vector3.UP,-angle)*0.44)

func plans():
	var a := State.new()
	var b := State.new()
	for s in [a,b]:
		assert(not s.plan_workshop(0))
		s.levels = [3,2,0,0]
		assert(s.plan_workshop(0) and s.stage(1,1) and s.workshop_order==-1)
		assert(s.plan_workshop(1) and not s.order)
		s.projects[0] = 3
		assert(not s.plan_workshop(3))
		assert(s.plan_workshop(2))
		assert(s.seat(2,0.6)==0.6)
		assert(s.plan_workshop(0) and s.order_price()==s.cost(0))
		assert(s.seat(2,1.0)==0)
		assert(s.plan_workshop(2) and s.order==0 and s.order_price()==300)
		assert(s.seat(2,INF)==0 and s.seat(2,-1)==0)
		s.wind()
	a.advance(90)
	for i in 5400: b.advance(1.0/60)
	assert(a.levels==b.levels and a.levels[2]==1 and a.planned_job()==-1)
	assert(absf(a.feed_phase[2]-b.feed_phase[2])<1e-6)
	assert(absf(a.brass-b.brass)<1e-6 and absf(a.output_angle-b.output_angle)<1e-6)

func check_phase(id: int):
	var feed: Array = game.island.feeds[id]
	var axis: Vector3 = feed[1].inverse()*feed[0].basis.x
	var gear: Node3D = game.island.mounts[id][1]
	assert(absf(angle_difference(atan2(axis.y,axis.x),-gear.rotation.y))<0.0001)

func check_grips(id: int):
	var direction: Vector3 = game.camera.basis.z
	for j in 9:
		var angle: float = game.state.seat_limit(id)*j/8
		var grip: Vector3 = game.state.PLOTS[id]+Vector3.UP*(game.island.SOCKET_FACE+0.025)
		grip += Vector3.BACK.rotated(Vector3.UP,-angle)*0.44
		assert(not preload("res://tests/inspection.gd").obscured(game.island,grip+direction*24,grip))
		assert(game.on_socket(at(id,angle)))

func fit_workshop(id: int):
	var s = game.state
	var city = game.island
	s.brass = 0
	var cash: float = s.brass
	var input: float = s.input_angle
	var shaft: Node3D = city.feeds[id][0]
	var insert: Node3D = city.mounts[id][1]
	var source: Vector2 = game.screen_point(game.bench_source())
	var dest: Vector2 = game.screen_point(game.mount_point(id))
	button(source,true)
	move(dest)
	assert(city.loose.visible)
	var preview: Vector3 = city.loose.global_position
	button(dest,false)
	assert(insert.global_position.is_equal_approx(preview))
	assert(s.workshop_order==id and s.jobs.is_empty() and insert.is_visible_in_tree())
	game._process(0)
	check_grips(id)
	await photo("fit-"+s.NAMES[id])
	if output:
		assert(game.hud.workshop_area.has_area())
		assert(game.hud.workshop_rows[0].x>0)
		assert(game.hud.workshop_rows[0].y>game.hud.workshop_rows[0].x)
		for rect in game.hud.pins.values():
			assert(not game.hud.workshop_area.intersects(rect))
			assert(not game.hud.socket_area.intersects(rect))
	var angle := 2.84
	button(at(id,angle),true)
	assert(game.seating==id)
	move(at(id,angle+0.9))
	move(at(id,angle+0.5))
	for j in 8:
		move(at(id,angle+0.9))
		move(at(id,angle+0.5))
	button(at(id,angle+0.5),false)
	assert(is_equal_approx(s.seated[id],0.9) and game.seating==-1)
	assert(s.brass==cash and s.input_angle==input and shaft.visible)
	assert(is_equal_approx(insert.rotation.y,-0.9))
	check_phase(id)
	var feed: Array = city.feeds[id]
	var lip: Vector3 = shaft.position+shaft.basis.z*feed[6]
	assert(is_equal_approx(lip.slide(Vector3.UP).distance_to(s.PLOTS[id]),city.BEARING_RADIUS))
	assert(shaft.position.distance_to(feed[5])>0.1)
	var partial := shaft.basis.z.length()
	await photo("extend-"+s.NAMES[id])
	if output:
		var cancel: Vector2 = game.hud.pins["cancel_plan"].get_center()
		button(cancel,true)
		button(cancel,false)
	else: game.uncouple()
	assert(s.workshop_order==-1 and s.seated[id]>0 and s.brass==cash)
	button(source,true)
	move(dest)
	assert(not city.loose.visible and insert.is_visible_in_tree())
	move(source)
	assert(city.loose.visible)
	move(dest)
	button(dest,false)
	assert(s.workshop_order==id)
	button(at(id,0.9),true)
	move(at(id,1.9))
	move(at(id,3.0))
	assert(not s.can_seat(id) and is_equal_approx(s.seated[id],s.seat_limit(id)))
	assert(shaft.basis.z.length()>partial)
	assert(shaft.position.is_equal_approx(feed[5]))
	var end: Vector3 = shaft.position+shaft.basis.z*feed[6]
	assert(end.is_equal_approx(lip))
	assert(is_equal_approx(end.slide(Vector3.UP).distance_to(s.PLOTS[id]),city.BEARING_RADIUS))
	await photo("seated-"+s.NAMES[id])
	button(at(id,3.0),false)
	button(at(id,0),true)
	assert(game.seating==id)
	# Motor takes over while the pointer is still down.
	check_phase(id)
	var turn := insert.rotation.y
	var price: int = s.cost(id)
	s.brass = price-0.00001
	game._process(0.001)
	assert(s.jobs.has(id) and game.seating==-1 and s.workshop_order==-1)
	check_phase(id)
	assert(absf(insert.rotation.y-turn)<0.004 and s.brass<0.1)
	assert(s.progress(id)>=s.SEAT_LIMIT and s.progress(id)<s.SEAT_LIMIT+0.001)
	button(at(id,3.0),false)
	assert(game.region==0 and is_equal_approx(s.seated[id],0))
	# Follow the insert and shaft until the bearing starts sinking.
	var motor: float = s.output_angle
	turn = insert.rotation.y
	for frame in 8:
		game._process(1.0/60)
		check_phase(id)
		assert(absf((s.output_angle-motor)+(insert.rotation.y-turn))<0.0001)
	await photo("powered-"+s.NAMES[id])
	if output:
		assert(game.hud.workshop_area.has_area())
		assert(game.hud.workshop_rows[0].x==0 and game.hud.workshop_rows[0].y>0)
		assert(not game.hud.workshop_area.intersects(game.hud.socket_area))
	var base := city.sites[id].get_node("Plinth") as Node3D
	var last := base.position.y
	while s.progress(id)<0.3:
		game._process(1.0/60)
		assert(base.position.y>=last)
		assert(is_equal_approx(base.position.y,base.scale.y*city.PLINTH_HEIGHT/2))
		assert(city.mounts[id][0].visible or base.visible)
		last = base.position.y
	assert(is_equal_approx(last,city.PLINTH_HEIGHT/2))
	game._process(60)
	assert(s.levels[id]==1 and s.jobs.is_empty())

func lock_mark(id: int, advance := 0.0) -> Vector2:
	var city = game.island
	var ring: Node3D = city.mounts[id][3]
	return game.screen_point(ring.to_global(Vector3(0,city.LOCK_FACE,city.LOCK_RADIUS).rotated(Vector3.UP,-advance)))

func lock_test(id: int):
	var s = game.state
	var city = game.island
	var bed: Node3D = city.mounts[id][0]
	var ring: Node3D = city.mounts[id][3]
	var half: float = s.cost(id)*0.5
	s.brass = half-1
	game._process(0)
	assert(not game.band_ready() and s.turn_bearing(id,1)==0)
	s.brass = half
	game._process(0)
	assert(game.band_ready() and game.band_site()==id)
	await photo("lock-"+s.NAMES[id])
	assert(game.hud.target(lock_mark(id))=="band")
	button(lock_mark(id),true)
	assert(game.turning_band and game.seating==id)
	var start: float = s.seated[id]
	var scale_y := bed.scale.y
	for i in 7:
		game._process(1.0/60)
		var point := lock_mark(id,0.05)
		move(point)
		assert(lock_mark(id).distance_to(point)<0.01)
		assert(is_equal_approx(s.seated[id],start+0.05*(i+1)))
		check_phase(id)
		assert(bed.scale.y<scale_y)
		scale_y = bed.scale.y
	var held: float = s.seated[id]
	move(lock_mark(id,-0.2))
	move(lock_mark(id))
	assert(is_equal_approx(held,s.seated[id]))
	await photo("lower-"+s.NAMES[id])
	button(lock_mark(id),false)
	game.uncouple()
	assert(not game.band_ready() and s.seated[id]==held)
	assert(s.plan_workshop(id))
	game._process(0)
	assert(game.on_band(lock_mark(id)))
	button(lock_mark(id),true)
	if id==1:
		for i in 12:
			game._process(1.0/60)
			move(lock_mark(id,0.05))
			if not s.bearing_ready(id): break
		assert(not game.band_ready())
		assert(is_equal_approx(s.seated[id],s.WORK[id][0]*s.BEARING_STOP))
		await photo("locked-"+s.NAMES[id])
	var before: float = s.seated[id]
	var height := bed.scale.y
	var angle := ring.rotation.y
	s.brass = s.cost(id)-0.00001
	game._process(0.001)
	assert(s.jobs.has(id) and not game.turning_band and game.seating==-1)
	assert(absf(s.progress(id)*s.jobs[id].angle-before)<0.004)
	assert(absf(bed.scale.y-height)<0.005 and absf(ring.rotation.y-angle)<0.004)
	check_phase(id)
	button(lock_mark(id),false)
	game._process(60)
	assert(s.levels[id]==1 and not ring.visible)


func shutter_point(id: int, step := 0.0) -> Vector2:
	var city = game.island
	var dial: Node3D = city.sites[id].get_node("SocketCollar").get_child(1)
	return game.screen_point(dial.to_global(Vector3(0,0.025,city.SHUTTER_RADIUS).rotated(Vector3.UP,-step)))

func shutter_test(id: int):
	var s = game.state
	var city = game.island
	s.brass = s.cost(id)*0.75-0.01
	assert(s.turn_bearing(id,10)>0)
	city.sample_builds(s)
	city.drive_feeds(s)
	game._process(0)
	assert(not game.band_ready() and s.close_shutter(id,1)==0)
	await photo("waiting-"+s.NAMES[id])
	s.brass = s.next_workshop_grip(id)
	game._process(0)
	assert(game.band_ready() and game.band_site()==id)
	assert(s.close_shutter(id,-1)==0 and s.close_shutter(id,INF)==0)
	var lid: MeshInstance3D = city.sites[id].get_node("SocketCollar").get_child(0)
	await photo("shutter-"+s.NAMES[id])
	var start: float = s.seated[id]
	assert(game.hud.target(shutter_point(id))=="band")
	button(shutter_point(id),true)
	assert(game.shutter_grip and game.turning_band)
	for i in 4:
		game._process(1.0/60)
		var p := shutter_point(id,0.05)
		move(p)
		assert(shutter_point(id).distance_to(p)<0.01)
		assert(absf(s.seated[id]-start-0.05*(i+1))<0.0001)
		check_phase(id)
	var held: float = s.seated[id]
	move(shutter_point(id,-0.1))
	move(shutter_point(id))
	assert(is_equal_approx(s.seated[id],held))
	assert(lid.visible and lid.get_blend_shape_value(0)>0.1 and lid.get_blend_shape_value(0)<0.9)
	await photo("closing-"+s.NAMES[id])
	button(shutter_point(id),false)
	game.uncouple()
	assert(not game.band_ready() and s.seated[id]==held)
	assert(s.plan_workshop(id))
	game._process(0)
	button(shutter_point(id),true)
	assert(game.turning_band and game.shutter_grip)
	if id==1:
		for i in 6:
			game._process(1.0/60)
			move(shutter_point(id,0.05))
			if not game.band_ready(): break
		assert(not game.band_ready() and not s.next_workshop_grip(id))
		assert(is_equal_approx(s.seated[id],s.WORK[id][0]*s.CARRIAGE_START))
		assert(lid.visible and lid.get_blend_shape_value(0)==0)
		await photo("closed-"+s.NAMES[id])
	assert(s.save_game()==OK)
	var loaded := State.new()
	loaded.restore(0)
	assert(is_equal_approx(loaded.seated[id],s.seated[id]))
	assert(loaded.shutter_ready(id)==s.shutter_ready(id))
	var before: float = s.seated[id]
	var flats: Basis = city.sites[id].get_node("SocketCollar").global_basis
	var release := shutter_point(id)
	s.brass = s.cost(id)-0.00001
	game._process(0.001)
	assert(s.jobs.has(id) and not game.turning_band and game.seating==-1)
	assert(absf(s.progress(id)*s.jobs[id].angle-before)<0.004)
	assert(s.can_push_carriage(id)==(id==1))
	assert(s.roof_share(id)==0 and is_equal_approx(s.workshop_hand(id),before))
	assert(s.save_game()==OK)
	var copy := State.new()
	copy.restore(0)
	assert(is_equal_approx(copy.workshop_hand(id),before))
	assert(copy.roof_share(id)==0 and is_equal_approx(copy.progress(id),s.progress(id)))
	copy = s.simulation_copy()
	copy.jobs[id].erase("fixture_hand")
	assert(copy.workshop_hand(id)==0 and copy.progress(id)==s.progress(id))
	if id==1:
		copy = s.simulation_copy()
		var extra: float = copy.push_roof(id,copy.jobs[id].angle*.35)
		assert(extra>0 and is_equal_approx(copy.workshop_hand(id),before+extra))
		assert(is_equal_approx(copy.roof_share(id)*copy.jobs[id].angle,extra))
	var base: MeshInstance3D = city.sites[id].get_node("Plinth")
	assert(not city.finishes[id].originals.has(base))
	assert(flats.is_equal_approx(base.global_basis))
	if id==2:
		var dial: Node3D = city.sites[id].get_node("SocketCollar").get_child(1)
		assert(dial.global_basis.is_equal_approx(city.mounts[id][3].global_basis))
	button(release,false)
	check_phase(id)
	await photo("handoff-"+s.NAMES[id])
	if output:
		var frame := root.get_texture().get_image()
		var gold := 0
		for x in range(437,827):
			var c := frame.get_pixel(x,770)
			if c.r>.8 and c.b<.65: gold += 1
		assert(absf(gold-390*before/s.jobs[id].angle)<=1)
		assert(game.hud.powered_savings.x>0)
	game._process(60)
	assert(s.levels[id]==1 and not city.sites[id].has_node("SocketCollar"))

# Compare the displayed saving to two real finishes. The next grip
# must stay locked until its brass threshold, regardless of hand travel.
func check_savings():
	var h = game.hud
	for fast in [false,true]:
		for id in 4:
			var s := State.new()
			s.levels = [3,2,3,0]
			s.projects = [3,3,0,0,0]
			s.drive = fast
			s.speed = .5
			s.brass = floor(s.cost(id)*.35)
			assert(s.plan_workshop(id))
			assert(h.grip_stop(s,id)==s.SEAT_LIMIT)
			h.update_workshop_times(s,id)
			assert(h.workshop_saved==0)
			var manual = s.simulation_copy()
			manual.seat(id,s.seat_limit(id))
			assert(h.grip_stop(manual,id)==0)
			var text: String = h.workshop_goal(manual,id,0.)
			assert("Lift 16%" in text and "saved" in text)
			assert(ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x<=475)
			assert(h.workshop_saved>0 and manual.seated[id]==s.seat_limit(id))
			var eta: float = h.workshop_rows[0].y
			var gain: float = h.workshop_saved
			var paid = manual.simulation_copy()
			paid.advance(h.workshop_rows[0].x+.01)
			assert(paid.jobs.has(id))
			h.update_workshop_times(paid,id)
			assert(absf(h.powered_savings.x-gain)<.001)
			for action in 3:
				var end: float = h.workshop_rows[action].y
				if end<0: continue
				var credit: float = h.powered_savings[action]
				assert(credit>0)
				for helped in [false,true]:
					var live = paid.simulation_copy()
					if not helped: live.jobs[id].left += live.workshop_hand(id)
					if action==1: live.queued_winds += live.wind_slots()
					if action==2: live.shift(not live.drive)
					live.advance(end+(0. if helped else credit)-.01)
					assert(live.jobs.has(id))
					live.advance(.02)
					assert(not live.jobs.has(id))
			for trial in [manual,s]:
				trial.advance(eta+(gain if trial==s else 0.)-.01)
				assert(trial.jobs.has(id))
				trial.advance(.02)
				assert(not trial.jobs.has(id))
			print("Workshop forecast | ",text)

func run():
	plans()
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	check_savings()
	var s = game.state
	s.muted = true
	s.levels = [1,0,0,0]
	game.island.populate(s)
	game.act("home")
	game._process(2)
	drag(game.bench_source(),game.mount_point(0))
	assert(s.workshop_order==0)
	game._process(30)
	assert(s.levels[0]==2 and s.jobs.is_empty())
	game.act("home")
	await fit_workshop(1)
	s.levels[0] = 3
	s.levels[1] = 5
	s.projects[0] = 3
	game.island.populate(s)
	game.act("home")
	game._process(2)
	s.brass = 0
	game.act(2)
	check_grips(2)
	game.fly_to(0)
	game.flight.custom_step(5)
	check_grips(2)
	await photo("skyport-overview")
	game.uncouple()
	s.levels[1] = 2
	game.island.populate(s)
	game.automatic = false
	game.yaw = -0.35
	game.update_camera()
	await fit_workshop(2)
	for attempt in 4:
		var id := 1+attempt%2
		s.levels = [2,0,0,0] if id==1 else [3,2,0,0]
		s.projects = [0,0,0,0,0] if id==1 else [3,0,0,0,0]
		s.brass = 0
		game.island.populate(s)
		game.act("home")
		game._process(2)
		game.automatic = false
		game.yaw = 0.0 if id==1 else -0.35
		game.update_camera()
		assert(s.plan_workshop(id))
		s.seat(id,s.seat_limit(id))
		if attempt<2: await lock_test(id)
		else: await shutter_test(id)
	print("PASS: workshop plans, both hand-fitted shafts and locking rings, cancellation and automatic purchase")
	quit()
