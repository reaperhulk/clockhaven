extends "res://tests/north_input.gd"

func compare(s, i: int):
	var ordinary = s.simulation_copy()
	var weighted = s.simulation_copy()
	var before: float = weighted.brass
	assert(N.start(ordinary,i))
	assert(N.start(weighted,i,true))
	assert(ordinary.brass-weighted.brass==N.weight_cost(i))
	assert(ordinary.shafts==weighted.shafts and ordinary.speed==weighted.speed)
	assert(N.force(weighted,i)==5 and N.force(ordinary,i)==15+i)
	assert(not N.start(weighted,i,true) and before-weighted.brass==N.price(s,i)+N.weight_cost(i))
	var time := 0.0
	while weighted.north_left>0 and time<90:
		weighted.advance(0.05)
		ordinary.advance(0.05)
		time += 0.05
	assert(weighted.north[i]==2 and ordinary.north[i]==1)
	print(N.NAMES[i]," weighted lift ",snappedf(time,0.05)," s, standard ",int(100*N.fraction(ordinary,i)),"%")

func recover(s, i: int, shift: N.Shift):
	assert(shift!=N.Shift.NONE and N.recovery(s)==shift)
	var stage: int = s.north[i]
	if shift in [N.Shift.TORQUE,N.Shift.BOTH]: s.shift(false)
	if shift in [N.Shift.REDUCTION,N.Shift.BOTH]: s.couplings[4] = 1
	s.advance(180)
	assert(s.north[i]==stage+1)

func check_forecasts(s):
	var count := 0
	var stalls := 0
	var worst := 0.0
	for i in [1,3,5,7,9]:
		for fast in [false,true]:
			for slot in [1,2]:
				for mode in ["steady","wind","auto","saving","close"]:
					var trial = s.simulation_copy()
					trial.north.fill(3)
					trial.north[i] = 1
					trial.couplings[4] = slot
					trial.shift(fast)
					trial.governor = mode=="auto"
					trial.brass = 0 if mode=="saving" else 1000000
					if mode=="close": trial.brass = N.price(trial,i)+N.weight_cost(i)-100
					if mode in ["wind","close"]: trial.queue_wind()
					for weighted in [false,true]:
						var original = trial.simulation_copy()
						var quote = trial.lift_quote(i,weighted)
						var eta: float = quote.seconds
						for name in trial.SAVE_KEYS:
							assert(trial.get(name)==original.get(name))
						if weighted and mode in ["saving","close"]:
							assert(not N.start(original,i,true))
							assert(is_finite(quote.ready) and quote.ready>0)
							original.advance(quote.ready-0.00001)
							assert(not N.start(original,i,true))
							original.advance(0.000011)
							eta -= quote.ready
						assert(N.start(original,i,weighted))
						count += 1
						if is_inf(eta):
							original.advance(300)
							assert(original.speed==0 and original.north[i]==1)
							recover(original,i,quote.north_shift)
							stalls += 1
							continue
						var elapsed := 0.0
						while original.north[i]==1 and elapsed<eta+0.1:
							original.advance(1.0/24)
							elapsed += 1.0/24
						assert(original.north[i]==2)
						assert(elapsed>=eta-0.00001 and elapsed<=eta+1.0/24+0.00001)
						worst = maxf(worst,absf(elapsed-eta))
						var immediate = trial.simulation_copy()
						if weighted: immediate.advance(quote.ready+0.000001)
						assert(N.start(immediate,i,weighted))
						immediate.advance(eta+1e-7)
						var beacon = immediate.beacon_quote(i)
						assert(beacon.north_shift==quote.north_shift)
						assert(N.start(immediate,i))
						if is_inf(quote.finish):
							immediate.advance(300)
							assert(immediate.speed==0 and immediate.north[i]==2)
							recover(immediate,i,quote.north_shift)
						else:
							assert(quote.north_shift==N.Shift.NONE)
							assert(absf(quote.seconds+beacon.seconds-quote.finish)<0.001)
							immediate.advance(quote.finish-quote.seconds-0.001)
							assert(immediate.north[i]==2)
							immediate.advance(0.002)
							assert(immediate.north[i]==3)
	assert(stalls>0)
	print("Tower forecasts | ",count," cases | ",stalls," stalls | worst error ",worst," s")

func map_weights():
	var original = game.state
	for i in [1,3,4,5,6,7,8,9]:
		var s = original.simulation_copy()
		game.state = s
		if i!=1:
			s.north.fill(3)
			s.north[i] = 1 if i%2 else 2
		map.frame(game,false)
		settle()
		assert(not map.detail and N.can_balance(s,i))
		var pin: Vector2 = map.grip_point(game,i).round()
		var price := N.price(s,i)+N.weight_price(s,i)
		s.brass = price-1
		var left := pin-Vector2(40,0)
		var motion := InputEventMouseMotion.new()
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		game.hud.mouse = pin
		if i==1: await capture("forge-map")
		for end in [pin-Vector2(15,0),left,left]:
			click(pin,true,false)
			assert(map.held==i,str([i,pin,map.held]))
			motion.position = end
			game._input(motion)
			game.hud.mouse = end
			assert(map.weight_pull(game,i)==(end==left))
			if s.brass==price and i in [1,4,9]: await capture("weight-map-%d"%i)
			click(end,false,false)
			if s.north_site<0:
				assert(s.brass==price-1 and not N.balanced(s,i) and not map.detail)
				if end==left: s.brass = price
		assert(s.north_site==i and N.balanced(s,i) and s.brass==0 and map.detail)
		assert(N.force(s,i)==N.BALANCED_LOAD if i%2 else N.pickup_load(s,i)==N.BALANCED_LENS)
		settle()
	game.state = original
	map.before = -1
	map.hint_age = 0
	game.hud.mouse = Vector2.ZERO
	print("Map counterweights | 8 purchases, 8 shortfalls and 8 cancelled drags")

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings.fill(1)
	s.north[0] = 3
	s.north[1] = 1
	s.brass = 999999
	assert(not N.start(s,1,true))
	s.north[2] = 3
	game.island.populate(s)
	game._process(4)
	map = game.north
	map.enter(game)
	if "--record" not in OS.get_cmdline_user_args(): await map_weights()
	map.selected = 1
	map.frame(game,true)
	settle()
	if "--record" in OS.get_cmdline_user_args():
		await record_lift(s)
		return
	check_forecasts(s)
	for i in [1,3,5,7,9]:
		var trial = s.simulation_copy()
		trial.north.fill(3)
		trial.north[i] = 1
		compare(trial,i)
	for i in [1,3,4,5,6,7,8,9]:
		var site = map.sites[i]
		var ring: MeshInstance3D = site.weight
		var bounds := ring.get_aabb()
		assert(map.LOWER+bounds.position.y>0.93)
		assert(site.height-0.87+bounds.end.y<site.height-0.69)
		check_slide(site,ring,8 if i%2 else 12)
		assert(not ring.visible)
	var price := N.price(s,1)+N.weight_cost(1)
	var pin: Vector2 = map.grip_point(game,1)
	var end := pin-Vector2(114,0)
	s.brass = price-1
	pull(pin,end)
	assert(s.north_site==-1 and s.north_weights==0 and s.brass==price-1)
	game._process(3)
	s.brass = price
	pull(pin,pin-Vector2(15,0))
	pull(pin,pin-Vector2(100,130))
	assert(s.north_site==-1 and s.brass==price)
	await capture("choice")
	if output:
		assert(absf(map.lift_eta.x-s.lift_quote(1,false).seconds)<0.001)
		assert(absf(map.lift_eta.y-s.lift_quote(1,true).seconds)<0.001)
		assert(absf(map.light_eta.y-s.lift_quote(1,true).finish)<0.001)
		key(KEY_2)
		await capture("stall-choice")
		assert(is_inf(map.lift_eta.x) and is_finite(map.lift_eta.y))
		key(KEY_1)
		s.brass = 0
		await capture("short-choice")
		assert(is_finite(map.lift_eta.x) and is_finite(map.lift_eta.y))
		assert(map.weight_wait>0 and map.light_eta.y>map.light_eta.x)
		s.brass = price-1000
		map.quote_age = 0
		await capture("near-choice")
		assert(map.weight_wait>0 and map.light_eta.y<map.light_eta.x)
	click(pin,true,false)
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = end
	game._input(event)
	assert(map.weight_pull(game,1))
	if output:
		await capture("holding-short")
		s.advance(map.weight_wait+0.000001)
		assert(s.brass>=price and s.north_site==-1 and not N.balanced(s,1))
		# Crossing the price must refresh the preview even within its cache interval.
		await capture("holding-ready")
		assert(map.weight_wait==0 and map.weight_pull(game,1))
		s.brass = price
	await capture("held")
	click(end,false,false)
	assert(s.brass==0 and N.balanced(s,1) and s.north_site==1)
	settle()
	var ring: MeshInstance3D = map.sites[1].weight
	for j in 3:
		game._process(2)
		assert(ring.is_visible_in_tree())
		assert(map.restoration.originals.has(ring))
		var drop := minf(N.fraction(s,1)/0.55,1)
		assert(absf(ring.position.y-lerpf(map.sites[1].height-0.87,map.LOWER,drop))<1e-5)
		await capture("lift%d"%j)
	assert(s.save_game()==OK)
	var restored = s.simulation_copy()
	restored.north_weights = 0
	restored.restore(0.0)
	assert(N.balanced(restored,1))
	restored.advance_offline(9)
	for j in 270: game._process(1.0/30)
	assert(absf(restored.north_left-s.north_left)<1e-5)
	game._process(70)
	assert(s.north[1]==2 and is_equal_approx(ring.position.y,map.LOWER))
	settle()
	await capture("seated")
	for i in [3,5,7,9]:
		s.north.fill(3)
		s.north[i] = 1
		s.brass = 1000000
		map.begin(game,i,true)
		settle()
		game._process(5)
		var site = map.sites[i]
		assert(site.weight.is_visible_in_tree())
		var p: Vector2 = game.screen_point(site.weight.global_position)
		assert(Rect2(180,170,920,440).has_point(p))
		await capture("site%d"%i)
		game._process(100)
		assert(s.north[i]==2)
	await check_lens_controls(s)
	await check_lens_weights(s)
	await check_mint_lens(s)
	print("PASS: brass counterweights")
	quit()

func check_lens_controls(s):
	s.north = [3,0,3,0,3,0,0,0,2,0]
	s.north_weights = 0
	s.governor = false
	s.drive = true
	s.couplings[4] = 2
	map.selected = 8
	map.hint_age = 0
	map.frame(game,true)
	settle()
	assert(map.beacon_tip(game.hud,8).contains(N.ACTIONS[N.Shift.BOTH]))
	await capture("vault-both")
	key(KEY_X)
	assert(map.beacon_tip(game.hud,8).contains(N.ACTIONS[N.Shift.REDUCTION]))
	await capture("vault-reduction")
	key(KEY_1)
	assert(map.beacon_tip(game.hud,8).contains("Lit in"))
	await capture("vault-powered")
	# Exchange can shift up at beacon engagement. Without Foundry,
	# the governor cannot shift back down to carry the heavy lens.
	key(KEY_A)
	assert(map.beacon_tip(game.hud,8).contains(N.ACTIONS[N.Shift.REDUCTION]))
	assert(map.beacon_hint.contains("automatic upshift"))
	await capture("vault-auto")
	assert(N.start(s,8))
	assert(s.couplings[4]==2)
	s.advance(180)
	assert(N.stalled(s))
	key(KEY_1)
	s.advance(180)
	assert(s.north[8]==3)

func check_lens_weights(s):
	for i in [4,6,8]:
		s.north = [3,0,3,0,3,0,0,0,0,0]
		s.north[i] = 2
		s.north_weights = 0
		s.governor = false
		s.drive = false
		s.couplings[4] = 2
		s.brass = 1000000
		assert(not N.start(s,i,true))
		s.north[1] = 3
		map.selected = i
		map.hint_age = 0
		map.frame(game,true)
		settle()
		var pin: Vector2 = map.grip_point(game,i)
		var total := N.price(s,i)+N.weight_cost(i)
		s.brass = total-1
		pull(pin,pin-Vector2(118,0))
		assert(s.north_site==-1 and s.brass==total-1 and not N.balanced(s,i))
		map.hint_age = 0
		var saving = s.lift_quote(i,true)
		assert(saving.ready>0 and is_finite(saving.finish))
		s.brass = total
		var quote = s.lift_quote(i,true)
		assert(is_finite(quote.seconds) and is_inf(s.beacon_quote(i).seconds))
		await capture("lens-choice%d"%i)
		pull(pin,pin-Vector2(118,0))
		assert(N.balanced(s,i) and s.brass==0 and N.force(s,i)==6)
		settle()
		var site = map.sites[i]
		assert(map.restoration.originals.has(site.weight))
		var bulk = s.simulation_copy()
		bulk.advance_offline(quote.seconds)
		var frames := 0
		var seen := false
		while s.north[i]==2 and frames<600:
			game._process(0.1)
			frames += 1
			if s.north[i]==3: break
			var fraction := N.fraction(s,i)
			assert(site.weight.is_visible_in_tree())
			var drop := maxf(0,2*fraction-1)
			assert(absf(site.weight.position.y-lerpf(site.height-0.87,map.LOWER,drop))<0.00001)
			assert(N.force(s,i)==(6 if fraction<0.5 else N.BALANCED_LENS))
			if drop>0.4 and not seen:
				seen = true
				await capture("lens-drop%d"%i)
		assert(seen and s.north[i]==3 and bulk.north[i]==3)
		assert(absf(frames*0.1-quote.seconds)<0.11)
		assert(is_equal_approx(site.weight.position.y,map.LOWER))
		settle()

func record_lift(s):
	s.north[1] = 3
	s.north[3] = 1
	s.brass = 305000
	s.muted = false
	map.selected = 3
	map.frame(game,true)
	settle()
	var cursor = preload("res://tests/pointer.gd").new()
	game.hud.add_child(cursor)
	var pin: Vector2 = map.grip_point(game,3)
	var tail := 0
	var eta := INF
	for j in 800:
		var p := pin+Vector2(110,0)*(smoothstep(27,46,j)-2*smoothstep(93,123,j))
		if j==60: key(KEY_2)
		if j==27: click(pin,true,false)
		if j>=27 and j<155:
			var move := InputEventMouseMotion.new()
			move.position = p
			move.button_mask = MOUSE_BUTTON_MASK_LEFT
			game._input(move)
		if j==155:
			eta = s.lift_quote(3,true).seconds
			assert(absf(map.lift_eta.y-eta)<0.25)
			click(p,false,false)
		if j<156: cursor.show_at(p,j>=27 and j<155)
		else: cursor.hide()
		game._process(1.0/24)
		await process_frame
		if s.north[3]==2:
			if not tail: assert(absf((j-154)/24.0-eta)<1.0/24)
			tail += 1
			if tail==52: break
	assert(tail==52 and N.balanced(s,3))
	print("PASS: filmed Foundry")
	game.free()
	await process_frame
	await create_timer(0.4).timeout
	quit()

func check_mint_lens(s):
	s.north = [3,3,3,0,2,0,0,0,0,0]
	s.north_weights = 0
	s.primed = 3
	s.burnished[2] = 63
	s.drive = true
	s.couplings[4] = 2
	s.brass = 1000000
	assert(N.cut_die(s,1))
	s.advance_offline(120)
	map.selected = 4
	map.hint_age = 0
	map.frame(game,true)
	settle()
	await capture("mint-choice")
	var pin: Vector2 = map.grip_point(game,4)
	var expected: float = s.lift_quote(4,true).seconds
	pull(pin,pin-Vector2(118,0))
	assert(N.minted(s,4))
	settle()
	var site = map.sites[4]
	assert(site.weight.mesh!=site.plain)
	game._process(expected*.8)
	assert(N.force(s,4)==4 and site.weight.is_visible_in_tree())
	await capture("mint-weight")
	game._process(expected*.2+.1)
	assert(s.north[4]==3)
