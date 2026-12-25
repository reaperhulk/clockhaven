extends SceneTree
## Exercise the projected world geometry independent of floating labels.
var game
var route := preload("res://tests/campaign.gd").DIRECT.duplicate()
var elapsed := 0
var purchases := [[],[]]
var completions := [[],[]]

func report_completions():
	for i in 2:
		var samples: Array = completions[i]
		var n := samples.size()
		assert(n==purchases[i].size())
		samples.sort_custom(func(a,b): return a[0]<b[0])
		print("Completion tick | ",["workshop","district"][i]," | ",n," builds | p95 ",
			samples[ceili(n*0.95)-1][0]/1000.0," ms | peak ",samples.back()[0]/1000.0,
			" ms at ",samples.back()[1])

# Only time press, drag and release. Rendering, waiting for brass and
# the following simulation step are deliberately outside this interval.
func report_purchases():
	for i in 2:
		var samples: Array = purchases[i]
		var n := samples.size()
		var expected := 0
		for id in route:
			if int(id>=4)==i: expected += 1
		assert(n==expected)
		samples.sort()
		var median: float = (samples[(n-1)/2]+samples[n/2])/2000.0
		print("Purchase input | ",["workshop","district"][i]," | ",n," drags | median ",
			median," ms | p95 ",samples[ceili(n*0.95)-1]/1000.0," ms")

func _initialize():
	call_deferred("run")

func press(world: Vector3, expected):
	game.hud.hits.clear()
	game.hud.pins.clear()
	var click := InputEventMouseButton.new()
	click.position = game.screen_point(world)
	click.button_index = MOUSE_BUTTON_LEFT
	var action = game.hud.target(click.position)
	assert(is_same(action,expected), "Expected %s, got %s at %s" % [expected,action,click.position])
	click.pressed = true
	game._input(click)
	click.pressed = false
	game._input(click)

func drag(source: Vector3, destination: Vector3):
	var idle: bool = game.state.jobs.is_empty()
	var start := Time.get_ticks_usec()
	var click := InputEventMouseButton.new()
	click.position = game.screen_point(source)
	assert(click.position.y < 704)
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	game._input(click)
	var motion := InputEventMouseMotion.new()
	motion.position = game.screen_point(destination)
	game._input(motion)
	click.position = motion.position
	click.pressed = false
	game._input(click)
	var duration := Time.get_ticks_usec()-start
	if idle and not game.state.jobs.is_empty():
		var id: int = game.state.jobs.keys()[0]
		purchases[int(id>=4)].append(duration)

func settle():
	if game.flight and game.flight.is_running():
		game.flight.custom_step(5)

func advance():
	game._process(1)
	elapsed += 1
	assert(elapsed < 1500)

# Give the return flight and the player three seconds before placing.
# Test with the brass earned on this route, without setting up a fixture.
func crown_fit():
	var s = game.state
	for i in 3: advance()
	var cash: float = s.brass
	drag(game.bench_source(),game.mount_point(3))
	assert(s.can_seat(3),"Bell was already paid before hand fitting")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = game.screen_point(game.socket_face(3)+Vector3.BACK*0.44)
	game._input(click)
	assert(game.seating==3)
	for i in range(1,49):
		var event := InputEventMouseMotion.new()
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		var radius := Vector3.BACK.rotated(Vector3.UP,-4.0*i/48)*0.44
		event.position = game.screen_point(game.socket_face(3)+radius)
		game._input(event)
		click.position = event.position
		game._process(1.0/24)
	elapsed += 2
	click.pressed = false
	game._input(click)
	assert(is_equal_approx(s.seated[3],s.seat_limit(3)))
	print("Bell | ",floori(cash)," brass on return | full two-second stroke before funding")

func lift_bell():
	var s = game.state
	while s.progress(3)<s.FRAME_START: advance()
	advance()
	assert(s.raising_bell())
	var click := InputEventMouseButton.new()
	click.position = game.screen_point(game.island.yoke.global_position)
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	game._input(click)
	assert(game.hauling)
	var source := click.position
	for i in range(1,25):
		var event := InputEventMouseMotion.new()
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		event.position = source.lerp(game.haul_point(1)+Vector2.UP, smoothstep(0,24,i))
		game._input(event)
		click.position = event.position
		game._process(1.0/24)
	click.pressed = false
	game._input(click)
	elapsed += 1
	assert(not game.hauling and s.progress(3)>=s.FRAME_END and s.progress(3)<0.61)
	print("Bell | frame lifted in one second, roof under power")

# Capture against the same earned balance and camera as a full playthrough.
func inspect_shift(label: String):
	var folder := OS.get_environment("SHIFT_SHOTS")
	if not folder: return
	DirAccess.make_dir_recursive_absolute(folder)
	game._process(0.)
	game.hud.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(folder.path_join(label+".png"))==OK)

func program_lift(site: int) -> float:
	var s = game.state
	var lift = game.hud.production.torque.lift
	var label := str(site)+"-"+str(s.projects[site-1])
	await inspect_shift(label+"-before")
	var from: Vector2 = lift.anchor(game,2,true)
	var to: Vector2 = lift.anchor(game,1,false)
	assert(from.is_finite() and to.is_finite(),str([label,from,to]))
	var cash: float = s.brass
	var angle: float = s.shafts[site-1]
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = from
	click.pressed = true
	game._input(click)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	var twin := site>=2 and "--twin" in OS.get_cmdline_user_args()
	if twin:
		motion.position = game.screen_point(game.island.districts.lines[site].origin)
		game._input(motion)
		assert(lift.via_hub)
		if site==3:
			var cancel := InputEventKey.new()
			cancel.pressed = true
			cancel.keycode = KEY_ESCAPE
			game._input(cancel)
			click.pressed = false
			game._input(click)
			assert(not lift.via_hub and not lift.held and not s.cam_slot(site) and not s.twin_press)
			click.pressed = true
			game._input(click)
			game._input(motion)
			assert(lift.via_hub)
		await inspect_shift(label+"-hub")
		assert(not s.twin_press and s.twin_until==-1)
	motion.position = to
	game._input(motion)
	assert(lift.preview(game),str([label,from,to,game.hud.target(from),lift.held]))
	await inspect_shift(label+"-preview")
	if site>=2:
		assert(lift.routes.size()==2)
		for i in 2:
			var plan = lift.routes[i]
			var next := " | %s %.2fs"%[plan.followup,plan.ready] if is_finite(plan.ready) else ""
			print("Press | ",s.job_name(site+3)," | ",["Single","Twin"][i]," | %.2fs | %d brass"%[plan.finish,plan.balance],next)
	var quote: float = lift.paths[9].finish
	print("Cam | ",s.job_name(site+3)," | held %.2fs | timed %.2fs | stamp %.1f brass"%[lift.current.finish,quote,lift.brass])
	click.position = to
	click.pressed = false
	game._input(click)
	assert(s.shafts[site-1]==angle and s.brass==cash)
	assert(s.twin_press==twin and s.twin_until==(site+3 if twin else -1))
	if site>=2:
		var trial = s.simulation_copy()
		trial.advance_offline(quote+.0001)
		assert(not trial.twin_press and absf(trial.brass-lift.routes[int(twin)].balance)<.5)
	assert(s.couplings[site-1]==lift.first_pair(s,site) and s.cam_slot(site)==3-s.couplings[site-1])
	return quote

func run():
	var timed := "--timed-lifts" in OS.get_cmdline_user_args()
	var cams := 0
	var funds := 0
	var deployment := 0
	var longest := 0
	var press_route := "--second-press" in OS.get_cmdline_user_args()
	if press_route:
		assert(route[3]==0)
		route.remove_at(3) # Leave the Gearmill at level two for the entire era.
	var fit := "--fit-bell" in OS.get_cmdline_user_args()
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	for j in 6:
		press(Vector3(0,0.24,4.34),"wind")
		advance()
	for id in route:
		settle()
		if id < 4 and game.region:
			var bridge = game.Districts.bridge_ends(game.Districts.location(game.region))
			press((bridge[0]+bridge[1])/2,"visit0")
			settle()
		if id >= 4 and game.region != id-3:
			press(game.Districts.location(id-3)+Vector3.UP*0.3,"visit"+str(id-3))
			settle()
		var entry := elapsed
		var cost = s.cost(id) if id<4 else s.PROJECT_COSTS[id-4][s.projects[id-4]]
		if id==3 and "--record-bell" in OS.get_cmdline_user_args():
			await preload("res://tests/bell_replay.gd").new().record(game)
			quit()
			return
		if fit and id==3: crown_fit()
		while not s.jobs.has(id) and s.brass < cost:
			if elapsed%5 == 0: game.act("wind")
			advance()
		var funded := elapsed
		funds += funded-entry
		if id>=4:
			while game.island.districts.deploying.has(id-3): advance()
		var payment := elapsed
		deployment += payment-funded
		if id >= 4:
			if press_route and id==4:
				assert(s.levels==[2,2,0,0] and s.region_open(1))
			var line = game.island.districts.lines[id-3]
			drag(line.origin,line.ports[1])
			assert(s.couplings[id-4]==2,str([id,game.region,s.jobs,game.hud.message]))
			advance()
			var before = s.progress(id)
			var cash = s.brass
			drag(line.ports[1],line.origin)
			assert(not s.couplings[id-4] and s.brass == cash)
			var angle = s.shafts[id-4]
			advance()
			assert(s.progress(id)==before and s.shafts[id-4]==angle)
			cash = s.brass
			drag(line.origin,line.ports[0])
			assert(s.couplings[id-4]==1 and s.progress(id)==before and s.brass==cash)
		elif fit and id==3:
			assert(s.jobs.has(id) and s.progress(id)>=s.SEAT_LIMIT)
			lift_bell()
		else:
			drag(game.bench_source(),game.mount_point(id))
		assert(s.jobs.has(id))
		var project: String = s.job_name(id)
		var expected := 0.
		if timed and id>=4 and s.can_set_cam(id-3):
			expected = await program_lift(id-3)
			cams += 1
		var started := elapsed
		while not s.jobs.is_empty():
			var phase: int = s.phase_index(id)
			var start := Time.get_ticks_usec()
			advance()
			var duration := Time.get_ticks_usec()-start
			if s.jobs.is_empty(): completions[int(id>=4)].append([duration,project])
			if not expected and phase==0 and s.phase_index(id)==1 and s.stage_seconds(id-3,2)<s.stage_seconds(id-3,1):
				var line = game.island.districts.lines[id-3]
				drag(line.ports[0],line.ports[1])
				assert(s.couplings[id-4]==2,str([id,game.region,s.jobs,game.hud.message]))
		if expected:
			assert(absf(elapsed-started-expected)<1.001,str([project,expected,elapsed-started]))
			assert(not s.twin_press and s.twin_until==-1)
		longest = maxi(longest,elapsed-payment)
		if timed: print("Split | ",project," | funding ",funded-entry,"s | connection ",payment-funded,"s | build ",elapsed-payment,"s | total ",elapsed,"s")
	if timed: assert(cams==6)
	print("Route | ",cams," cams | funding ",funds,"s | connections ",deployment,"s | longest build ",longest,"s")
	assert(s.complete(5) and game.island.cranks.is_empty())
	# The alternative Bell fitting starts on a later funding tick.
	if not fit:
		report_purchases()
		report_completions()
	print("PASS: world targets from the first wind through the Eternal Sun in ",elapsed," simulated seconds")
	quit()
