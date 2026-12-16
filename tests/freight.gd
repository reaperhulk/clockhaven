extends "res://tests/north_input.gd"

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	map = game.north
	const Bench = preload("res://benchmark.gd")
	Bench.prepare_stage(game,"complete")
	Bench.prepare_stage(game,"northreach")
	s.brass = 150000
	for i in map.Tram.ROUTES:
		s.north.fill(3)
		s.north[9] = 0
		s.north[N.SUPPLIES[i]] = 1 if N.SUPPLIES[i]%2 else 2
		map.frame(game,false)
		settle()
		var dock: Vector2 = map.freight_point(game,i,true)
		print("Dock ",i," ",dock)
		assert(map.pick(game,dock).y==i)
		click(dock,true,false)
		click(dock,false,false)
		settle()
		assert(map.following and map.selected==i)
		var destination: int = N.SUPPLIES[i]
		map.selected = destination
		map.frame(game,true)
		settle()
		await capture("supplier%d"%i)
		use_sign(i)
		assert(map.following and not s.freight.has(i))
		var line = map.sites[i].tram
		var base: Vector2 = map.freight_point(game,i,false)
		dock = map.freight_point(game,i,true)
		print("Delivery ",base," to ",dock)
		await capture("offer%d"%i)
		pull(base,base.lerp(dock,.4))
		assert(not s.freight.has(i))
		var balance: float = s.brass
		s.brass = 0
		pull(base,dock)
		assert(not s.freight.has(i))
		s.brass = balance
		if i%2:
			pull(map.freight_tag(base).get_center(),map.freight_tag(dock).get_center())
		else:
			pull(base,dock)
		assert(s.freight.has(i) and s.brass==balance-line.fare())
		assert(not line.dispatch(s))
		var trip: Dictionary = s.freight[i]
		check_supply(s,i)
		for phase in 8:
			var trial = s.simulation_copy()
			trial.freight.erase(i)
			trial.brass += line.fare()
			trial.shafts[4] += (phase+.33)*line.length/(line.R*8.0)*1.125
			map.sync(trial)
			assert(line.dispatch(trial))
			check_track(trial,i)
		map.sync(s)
		if i==8:
			game.state = s.simulation_copy()
			game.state.muted = true
			await ride(game.state,i,OS.get_environment("FREIGHT_FILM"))
			game.state = s
			map.trip_refresh = 0
		var cart = line.loads[trip.cart]
		var visit: Vector2 = map.freight_sign(game,destination).get_center()
		for step in [0.,.5,1.]:
			if step==1.: click(visit,true,false)
			s.shafts[4] = lerpf(trip.departure,trip.arrival,step)
			map.sync(s)
			assert(s.delivered(i)==(step==1.))
			assert(absf(cart.position.z-lerpf(-line.R,line.span+line.R,step))<.001)
			if step==1.:
				click(visit,false,false)
				settle()
				assert(map.detail and not map.following and map.selected==destination)
			if step==.5:
				await capture("cargo%d"%i)
				assert(line.payload.visible and line.payload.scale.y>.999)
				await check_reservation(s,i)
				use_sign(destination)
				assert(not map.following)
				if i==3: await capture("incoming")
				use_sign(i)
				assert(map.following)
				var paused = s.simulation_copy()
				paused.couplings[4] = 0
				paused.advance(60)
				assert(not paused.delivered(i))
				if not OS.get_environment("FREIGHT_TEST_SAVES"): continue
				assert(s.save_game()==OK)
				var loaded = s.get_script().new()
				loaded.restore(0)
				assert(loaded.freight[i].cart==trip.cart and not loaded.delivered(i))
				loaded.advance(300)
				assert(loaded.delivered(i))
				assert(N.weight_price(loaded,N.SUPPLIES[i])==0)
	assert(s.deliveries()==4 and is_equal_approx(s.rewind_gain(),2.8))
	await fit_supplies(s)
	var expected: float = s.permanent()+s.rewind_gain()
	s.rewind()
	assert(s.freight.is_empty() and is_equal_approx(s.permanent(),expected))
	print("PASS: freight dispatch")
	quit()

func check_supply(s, source: int):
	var target: int = N.SUPPLIES[source]
	var stage := 1 if target%2 else 2
	var trial = s.simulation_copy()
	trial.north[target] = stage
	trial.drive = false
	trial.couplings[4] = 1
	var base := N.price(trial,target)
	var full := base+N.weight_cost(target)
	assert(N.weight_price(trial,target)>0 and N.needs_weight(trial,target))
	trial.shafts[4] = trial.freight[source].arrival-.1
	var trip: float = trial.freight_seconds(source)
	for balance in [0,base,full-1,full]:
		trial.brass = balance
		var copy = trial.simulation_copy()
		var quote = trial.lift_quote(target,true)
		for key in trial.SAVE_KEYS: assert(trial.get(key)==copy.get(key))
		assert(is_finite(quote.ready) and is_finite(quote.seconds))
		if balance==base: assert(absf(quote.ready-trip)<.00001)
		if balance==full: assert(quote.ready==0)
		if quote.ready>0:
			copy.advance(quote.ready-.00001)
			assert(not N.start(copy,target,true))
			copy.advance(.00002)
		var before: float = copy.brass
		var cost := base if copy.delivered(source) else full
		assert(N.start(copy,target,true) and is_equal_approx(before-copy.brass,cost))
		assert(not N.needs_weight(copy,target))
		copy.advance(quote.seconds-quote.ready-.001)
		assert(copy.north[target]==stage)
		copy.advance(.002)
		assert(copy.north[target]==stage+1)
	# A delivered part also works before learning the local recipe.
	if target in [5,6]:
		trial.north[2 if target==5 else 1] = 0
		assert(not N.can_balance(trial,target))
		trial.advance_offline(trip+.01)
		assert(N.can_balance(trial,target))
		trial.brass = base
		assert(N.start(trial,target,true) and trial.brass==0)

func fit_supplies(s):
	for source in N.SUPPLIES:
		var i: int = N.SUPPLIES[source]
		s.north.fill(3)
		s.north[9] = 0
		s.north[i] = 1 if i%2 else 2
		map.selected = source
		map.frame(game,true,true)
		settle()
		map.hint_age = 0
		await capture("delivered%d"%source)
		var dock: Vector2 = map.freight_point(game,source,true)
		var visit: Vector2 = map.freight_tag(dock).get_center() if i%2 else dock
		click(visit,true,false)
		click(visit,false,false)
		settle()
		print("Visit ",source," -> ",i," at ",visit," selected ",map.selected," following ",map.following," detail ",map.detail)
		assert(map.detail and not map.following and map.selected==i)
		var pin: Vector2 = map.grip_point(game,i)
		s.brass = N.price(s,i)
		await capture("weight%d"%i)
		pull(pin,pin-Vector2(118,0))
		assert(N.balanced(s,i) and s.brass==0 and s.north_site==i)
		s.advance(180)
		game._process(0.01)
		assert(s.north_site==-1)
	print("PASS: four delivered weights, live forecasts and fit gestures")

func use_sign(target: int):
	assert(map.freight_neighbor(game.state)==target)
	var tag: Rect2 = map.freight_sign(game,target)
	assert(Rect2(14,105,1252,590).encloses(tag))
	var p := tag.get_center().round()
	click(p,true,false)
	click(p,false,false)
	settle()
	assert(map.selected==target and map.detail)

func check_track(s, town: int):
	var line = map.sites[town].tram
	var trip: Dictionary = s.freight[town]
	var cart: Node3D = line.loads[trip.cart]
	var sign: Rect2 = map.freight_sign(game,N.SUPPLIES[town])
	var crown_sign: Rect2 = map.freight_sign(game,9)
	var collisions := 0
	var positions := 0
	var previous := 0.
	var shaft: float = s.shafts[4]
	for k in 241:
		s.shafts[4] = lerpf(shaft,trip.arrival,k/240.)
		map.sync(s)
		var p: Vector2 = game.screen_point(cart.global_position+Vector3.UP*.27)
		var rise := 0.
		if line.payload and line.payload.visible:
			var stack: Node3D = line.payload
			assert(s.freight_progress(town)>0 and not s.delivered(town))
			assert(stack.position.distance_to(cart.position+Vector3.UP*.27)<.0001)
			assert(cart.position.z>2.15 and cart.position.z<line.span-2.15)
			rise = stack.scale.y
			p = game.screen_point(stack.global_position+Vector3.UP*.265*rise)
			positions += 1
		assert(absf(previous-rise)<.16)
		previous = rise
		var label: Rect2 = map.freight_tag(p)
		for box in [sign,crown_sign]:
			if label.intersects(box) or box.grow(16).has_point(p): collisions += 1
		assert(label.position.y>90 and label.end.y<697,str(town," ",label))
	s.shafts[4] = shaft
	map.sync(s)
	print("Cargo ",town," | ",positions," raised frames, ",collisions," sign overlaps")
	assert(positions>40 and collisions==0)

# Record one real-time delivery through the motor, including a ratio change.
# Replay at 24 Hz. The same path runs without a renderer in CI.
func ride(s, town: int, film: String):
	if film: DirAccess.make_dir_recursive_absolute(film)
	var line = map.sites[town].tram
	var cart: Node3D = line.loads[s.freight[town].cart]
	var shifted := false
	var frames := 0
	var peak := 0.
	var shown := 0
	while not s.delivered(town) and frames<720:
		if not shifted and s.freight_progress(town)>=.38:
			key(KEY_2)
			assert(s.couplings[4]==2)
			shifted = true
		var previous: float = s.shafts[4]
		var pos := cart.position
		game._process(1./24)
		var arc: float = (s.shafts[4]-previous)*line.R
		assert(arc>0.)
		var error := absf(pos.distance_to(cart.position)-arc)
		peak = maxf(peak,error)
		# On the sheaves the distance is a chord of the measured arc.
		assert(error<=arc*arc*arc/(24.*line.R*line.R)+.00001)
		if line.payload and line.payload.visible: shown += 1
		if film:
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(film.path_join("%03d.jpg"%frames),.98)==OK)
		frames += 1
	assert(shifted and s.delivered(town) and shown>20 and not line.payload.visible)
	print("PASS: cable ride ",frames," frames, ",shown," loaded, peak arc difference ",peak)

func check_reservation(original, source: int):
	var s = original.simulation_copy()
	game.state = s
	var dest: int = N.SUPPLIES[source]
	var cost := N.price(s,dest)
	s.brass = cost*5 if source%2 else 0
	var cash: float = s.brass
	assert(not N.start(s,dest,false,99))
	var p: Vector2 = map.cargo_point(game,source)
	if source%2: p = map.freight_tag(p).get_center()
	var sign: Vector2 = map.freight_sign(game,dest).get_center()
	click(p,true,false)
	assert(map.fitting)
	click(p+Vector2(0,50),false,false)
	assert(not map.fitting and s.north_site<0 and s.brass==cash)
	click(p,true,false)
	var motion := InputEventMouseMotion.new()
	motion.position = sign
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._input(motion)
	await capture("reserve%d"%source)
	click(sign,false,false)
	assert(s.north_delivery==source and s.north_site==dest and s.north_left==0)
	assert(s.brass==cash and not N.balanced(s,dest))
	if OS.get_environment("FREIGHT_TEST_SAVES"):
		assert(s.save_game()==OK)
		var loaded = s.get_script().new()
		loaded.restore(0)
		assert(loaded.north_delivery==source and loaded.north_site==dest)
	var paused = s.simulation_copy()
	paused.couplings[4] = 0
	paused.advance_offline(120)
	assert(paused.north_delivery==source and paused.north_left==0 and not paused.delivered(source))
	for funded in [true,false]:
		var plan = s.simulation_copy()
		plan.drive = false
		plan.couplings[4] = 1
		plan.brass = cost*5 if funded else 0
		if not funded: plan.shafts[4] = plan.freight[source].arrival-.1
		var control = plan.simulation_copy()
		control.north_site = -1
		control.north_delivery = -1
		var live = plan.simulation_copy()
		var offline = plan.simulation_copy()
		var quote = plan.north_timing()
		var arrival: float = control.freight_seconds(source)
		print("Reservation ",source," dock ",arrival," payment ",quote.payment," finish ",quote.current)
		assert(is_finite(quote.current) and quote.payment>0)
		assert(is_equal_approx(arrival,quote.payment) if funded else arrival<quote.payment)
		plan.advance(quote.payment-.0001)
		assert(plan.north_left==0 and plan.north_delivery==source)
		plan.advance(.0002)
		control.advance(quote.payment+.0001)
		assert(N.balanced(plan,dest) and plan.north_delivery<0 and plan.north_left>0)
		assert(absf(plan.brass-control.brass+cost)<.001)
		var duration: float = quote.current+1
		offline.advance_offline(duration)
		while duration>0:
			live.advance(minf(duration,.05))
			duration -= .05
		assert(live.north[dest]==s.north[dest]+1 and live.north==offline.north)
		assert(absf(live.brass-offline.brass)<.001 and absf(live.shafts[4]-offline.shafts[4])<.001)
	settle()
	await capture("waiting%d"%source)
	await help_delivery(s,source)
	map.action(game,"cancel")
	assert(s.north_site<0 and s.north_delivery<0 and s.freight.has(source))
	# Releasing just after docking must still use the shipped part.
	map.selected = source
	map.frame(game,true,true)
	settle()
	s.brass = cost
	click(map.cargo_point(game,source),true,false)
	assert(map.fitting)
	s.shafts[4] = s.freight[source].arrival
	map.sync(s)
	click(map.freight_sign(game,dest).get_center(),false,false)
	assert(N.balanced(s,dest) and s.north_left>0 and s.brass==0 and not map.fitting)
	map.before = -1
	game.state = original
	map.selected = source
	map.frame(game,true,true)
	settle()

# Drive the exposed wheel through delivery and the governor shift.
func help_delivery(saved, source: int):
	var s = saved.simulation_copy()
	game.state = s
	var dest: int = s.north_site
	s.governor = true
	s.couplings[4] = 1
	var motor = s.simulation_copy()
	var assist = map.assist
	var hub := dest%2==0
	assert(not assist.table_ready(game) and assist.hub_ready(game)==hub)
	var center: Vector2 = assist.hub_center(game) if hub else assist.pin_center(game,2)
	var radius: float = assist.HUB_RADIUS*800/game.zoom if hub else assist.pin_radius(game)*.8
	var scale := Vector2(1,game.view_sine)*radius
	var start := 0.
	if hub: start = .78 if N.direction_at(dest)<0 else PI-.78
	var grip := center+Vector2.from_angle(start)*scale
	var p := grip
	click(p,true,false)
	assert(assist.held and (assist.at_hub if hub else assist.axle==2))
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	var total := 0.
	var paid := -1
	var initial: float = s.shafts[4]
	var motor_eta: float = motor.north_timing().payment
	for tick in 900:
		# The tower hides the back of the lower wheel. Release and
		# take a fresh grip after each sweep across the front.
		if hub and tick and tick%44==0:
			click(p,false,false)
			click(grip,true,false)
		var stroke := (tick%44+1)*.035 if hub else (tick+1)*.07
		p = center+Vector2.from_angle(start+assist.sense(game)*stroke)*scale
		motion.position = p
		game._input(motion)
		game._process(1./60)
		assert(assist.held and (assist.at_hub if hub else assist.axle==2))
		assert(s.hand_work>=0 and s.hand_work<=s.HAND_TORQUE*.07+.00001)
		total += s.hand_work
		if tick==60:
			motor.advance(61./60)
			assert(s.north_left==0 and not N.balanced(s,dest) and not assist.table_ready(game))
			assert(s.shafts[4]>motor.shafts[4] and s.brass>motor.brass)
			await capture("haul%d"%dest)
		if s.north_left>0 and paid<0:
			assert(s.delivered(source) and N.balanced(s,dest))
			paid = tick+1
		if paid>=0 and tick>paid+38: break
	assert(paid>0 and paid/60.<motor_eta and total>0)
	assert(total<=(s.shafts[4]-initial)*6+.001)
	print("Haul ",dest," | payment ",paid/60.," vs ",motor_eta," | hand J ",total," | slot ",s.couplings[4])
	await capture("lifting%d"%dest)
	click(p,false,false)
	assert(not assist.held)
	game.state = saved
	map.sync(saved)
