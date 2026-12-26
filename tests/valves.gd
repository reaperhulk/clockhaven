extends "res://tests/dawn_assist.gd"

func check_view(work, i: int):
	var s = game.state
	var base: float = s.shafts[4]
	for k in 36:
		s.shafts[4] = base+TAU*k/36/N.tool_ratio(i)
		map.sync(s)
		var points := [work.pin.to_global(Vector3.UP*.942)]
		for j in N.valves(i):
			var box: Rect2 = map.primer.gain_box(game,work,j)
			assert(box.has_area(),str([i,k,j]))
			assert(not box.grow(28).has_point(map.primer.pin(game,work)))
			for tip in N.valves(i):
				assert(not box.grow(28).has_point(game.screen_point(work.valve_tip(tip))))
			var bank: Node3D = work.banks[j/work.heads]
			map.primer.origin = work.rotor_angle-1.
			var delta: float = map.primer.remaining(work,j/work.heads,i)
			if delta>0:
				var phase: float = work.rotor_angle-delta*N.direction_at(i)
				var end := cos(phase) if work.radial else sin(phase)*signf(bank.position.x)
				assert(absf(.5+.5*end-map.primer.OPEN)<.00001)
			else: assert(work.compression(j/work.heads)>=map.primer.OPEN-.00001)
			var side := signf(bank.position.x)
			var lift: float = bank.position.y+.78
			assert(lift+.055>0 and lift+.055<.52 and lift+.555>.52)
			var pin: Vector3 = work.slide.get_parent().to_local(work.pin.global_position)
			assert(absf(lift-.16*(1.+side*pin.x/work.throw_radius))<.00001)
			points.append(work.valve_tip(j)+Vector3.UP*.002)
		var seen := []
		for p in points:
			var screen: Vector2 = game.screen_point(p)
			assert(Rect2(70,116,1140,545).has_point(screen),str(i,screen))
			for q in seen: assert(q.distance_to(screen)>56,str(i,q,screen))
			seen.append(screen)
			if k%6==0 or p==points[0]:
				for scene in [map,game.island]:
					assert(not preload("res://tests/inspection.gd").obscured(scene,p+game.camera.basis.z*24,p),str(i,k,p))
	s.shafts[4] = base
	map.sync(s)

func check_press(i: int, hz: int):
	var s = game.state
	await visit_workshop(i)
	var work = map.sites[i].works
	assert(work.heads*work.banks.size()==N.valves(i))
	check_view(work,i)
	await check_pairs(i,hz)
	var pin: Vector2 = map.primer.pin(game,work)
	var target: Vector2 = game.screen_point(work.valve_tip(0))
	s.couplings[4] = 0
	assert(not map.primer.hit(game,pin))
	s.couplings[4] = 1
	click(pin,true,false)
	assert(map.primer.down)
	click(target,false,false)
	assert(not map.primer.down and N.primed(s,i)==0)
	click(pin,true,false)
	game.abort_drag()
	assert(not map.primer.down)
	map.primer.reset()
	await capture(N.NAMES[i]+"-open")
	for j in N.valves(i):
		var before: float = s.stall_torque()
		var bank: int = j/work.heads
		pin = map.primer.pin(game,work)
		click(pin,true,false)
		assert(map.primer.down)
		for tick in hz*12:
			target = game.screen_point(work.valve_tip(j))
			move_to(target)
			game._process(1./hz)
			if tick==hz/4 and j==1: key(KEY_2)
			if tick==hz/3 and j==0 and work.compression(bank)<.60:
				click(target,false,false)
				assert(N.primed(s,i)==0)
				click(map.primer.pin(game,work),true,false)
			if tick>=hz/3 and work.compression(bank)>.84: break
		assert(map.primer.ready(game,j))
		if j==0: await capture(N.NAMES[i]+"-release")
		var capacity := N.forecast(s,s.couplings[4]).x
		var expected := N.valve_gain(s)
		click(target,false,false)
		assert(absf(N.forecast(s,s.couplings[4]).x-capacity-expected)<.00001)
		assert(not map.primer.down and N.primed(s,i)==j+1 and s.stall_torque()==before+.25)
		assert(map.primer.target(game,target)<0)
		assert(map.primer.awarded==1 and map.primer.last_tip==j)
		assert(absf(map.primer.after-capacity-expected)<.00001)
		if j==1: key(KEY_1)
	await capture(N.NAMES[i]+"-done")
	assert(not map.primer.hit(game,map.primer.pin(game,work)))
	print(N.NAMES[i]," ",hz," Hz | ",N.primed(s,i)," valves | ",s.stall_torque()," motor N·m")

func check_foundry():
	for count in 3:
		var s = game.state.simulation_copy()
		s.north = [3,3,0,2,0,0,0,0,0,0]
		s.primed = (1<<count)-1
		s.couplings[4] = 2
		s.drive = false
		s.reserve = 0.
		s.speed = 0.
		s.brass = 100000
		var quote = s.beacon_quote(3)
		assert(N.start(s,3))
		s.advance_offline(3600.)
		print("Foundry ",count," | ",s.stall_torque()," motor N·m | ",quote.seconds," s | ",s.north[3])
		assert(is_finite(quote.seconds)==(count==2))
		assert((s.north[3]==3)==(count==2))

func time_mint():
	var s = game.state
	s.north = [3,0,0,0,0,0,0,0,0,0]
	s.primed = 0
	s.brass = 200000
	s.reserve = 0.
	s.couplings[4] = 1
	s.drive = true
	s.governor = false
	s.speed = 0.
	map.begin(game,2)
	settle()
	game._process(2.)
	assert(map.running_tip(game.hud,2).contains("X for Torque, then 2 for Overdrive"))
	await capture("mint-bridge")
	key(KEY_X)
	assert(map.running_tip(game.hud,2).contains("Press 2"))
	key(KEY_2)
	assert(map.running_tip(game.hud,2).is_empty())
	game._process(20.)
	assert(s.north[2]==1)
	settle()
	key(KEY_1)
	key(KEY_X)
	s.speed = 0.
	map.begin(game,2)
	settle()
	game._process(10.)
	var estimate = s.north_timing()
	print("Mint | Speed ",estimate.current," s | Torque ",estimate.best," s")
	assert(map.running_tip(game.hud,2).contains("Press X for Torque"))
	await capture("mint-slow")
	key(KEY_X)
	assert(not s.drive and map.running_tip(game.hud,2).is_empty())
	await capture("mint-torque")
	var elapsed := 0.
	while elapsed<45 and s.north_site>=0:
		game._process(1./30)
		elapsed += 1./30
	assert(s.north[2]==2 and absf(elapsed-estimate.best)<.034)
	settle()

func remote_lifts(saved):
	for mode in ["slow","stall","double","mint"]:
		var s = saved.simulation_copy()
		game.state = s
		s.primed = 3 if mode=="slow" else 1
		if mode=="double": s.shift(true)
		var workshop := 2 if mode=="mint" else 1
		s.north[workshop] = 3
		map.selected = workshop
		map.frame(game,true)
		settle()
		if mode!="slow": game._process(4.)
		assert(s.north_site==3 and map.return_site==3 and map.selected==workshop)
		assert(N.stalled(s)==(mode!="slow"))
		var choice: Vector4i = map.assist.workshop_shift(game,true)
		assert(choice==Vector4i(3,2,3 if mode=="double" else 1,0),str(choice))
		var predicted: float = map.timing.best
		var funds: float = s.brass
		var left: float = s.north_left
		await capture("remote-"+mode)
		if output:
			var button: Vector2 = game.hud.hits.work_shift.get_center()
			click(button,true,false)
			click(button+Vector2(0,90),false,false)
			assert(s.couplings[4]==2 and s.drive==(mode=="double"))
			click(button,true,false)
			key(KEY_1)
			click(button,false,false)
			assert(s.drive==(mode=="double") and s.couplings[4]==1)
			key(KEY_2)
			for down in [true,false]: click(button,down,false)
		else:
			map.assist.work_press = choice
			map.assist.work_offer = choice
			map.assist.finish_work_shift(game)
		assert(not s.drive and s.couplings[4]==1 and s.north_left==left and s.brass==funds)
		assert(map.selected==workshop and map.return_site==3)
		assert(map.assist.receipt_site==3 and map.assist.receipt_cell==0)
		if mode=="double":
			await capture("remote-restart")
			if output: assert(not game.hud.hits.has("work_shift"))
		assert(map.assist.workshop_shift(game)==Vector4i.ZERO)
		game._process(predicted-.01)
		assert(s.north_site==3 and s.north_left>0)
		game._process(.02)
		assert(s.north[3]==3 and s.north_site<0 and map.selected==workshop)
		print("Workshop ",mode," | Foundry restarted and lit in ",predicted)
	game.state = saved
	map.selected = 3
	map.frame(game,true)
	settle()

func time_lift():
	var s = game.state
	s.north = [3,3,0,2,0,0,0,0,0,0]
	s.primed = 3
	s.brass = 1000000
	s.reserve = 0.
	s.couplings[4] = 2
	s.speed = 0.
	map.selected = 3
	map.frame(game,true)
	settle()
	assert(map.beacon_tip(game.hud,3).contains("Press 1"))
	await capture("foundry-choice")
	map.begin(game,3)
	settle()
	game._process(20.)
	assert(N.engaged(s,3) and N.recovery(s)==N.Shift.NONE)
	var fast: float = s.north_seconds(1)
	var slow: float = s.north_seconds(2)
	print("Lens | Overdrive ",slow," s | Reduction ",fast," s")
	assert(fast<30 and slow>1000)
	assert(map.running_tip(game.hud,3).contains("Press 1"))
	await remote_lifts(s)
	fast = s.north_seconds(1)
	await capture("foundry-slow")
	key(KEY_1)
	await capture("foundry-reduced")
	var elapsed := 0.
	while elapsed<30 and s.north_site>=0:
		game._process(1./30)
		elapsed += 1./30
	assert(s.north[3]==3 and absf(elapsed-fast)<.034)

func early_press(saved):
	for i in [1,3]:
		var s = saved.simulation_copy()
		game.state = s
		s.north.fill(0)
		for site in [0,1,i]: s.north[site] = 3
		s.primed = 0
		s.brass = 150000
		s.governor = false
		s.drive = false
		s.couplings[4] = 1
		map.before = -1
		map.selected = i
		map.frame(game,true)
		settle()
		var work = map.sites[i].works
		var press = map.primer
		assert(map.workshop_links(s).is_empty())
		click(press.pin(game,work),true,false)
		for step in 720:
			move_to(game.screen_point(work.valve_tip(0)))
			game._process(1./60)
			if press.anchor==0: break
		click(game.screen_point(work.valve_tip(0)),false,false)
		assert(N.primed(s,i)==1 and not map.workshop_shipping(s))
		var exits: PackedInt32Array = map.workshop_links(s)
		assert(exits==PackedInt32Array([3,5] if i==1 else [7]))
		var dest := exits[0]
		var spot: Vector2 = map.workshop_socket(game,dest,2).get_center()
		var angle: float = s.shafts[4]
		for step in 72:
			s.shafts[4] = angle+TAU*step/72./N.tool_ratio(i)
			map.sync(s)
			var check: Vector2 = game.screen_point(work.valve_tip(0))
			for link in exits:
				var area: Rect2 = map.workshop_sign(game,link).merge(map.workshop_socket(game,link,2))
				for j in N.valves(i):
					assert(not area.grow(36).has_point(game.screen_point(work.valve_tip(j))))
			assert(press.bridge_at(game,check)==0 and not press.hit(game,check))
			assert(press.bridge_at(game,game.screen_point(work.valve_tip(1)))==-1)
			assert(press.bridge_at(game,press.pin(game,work))==-1)
		s.shafts[4] = angle
		map.sync(s)
		key(KEY_2)
		if i==1:
			assert(press.bridge_hint(s,i,N.lens_load(3))=="Prime 1 → 0.05 spare")
			assert(press.bridge_hint(s,i,N.lens_load(5))=="1.42 N·m short")
		var reduced := N.lift_capacity(s,1)
		key(KEY_X)
		assert(s.drive and N.lift_capacity(s,1,true)==reduced)
		await capture(N.NAMES[i]+"-speed")
		key(KEY_X)
		await capture(N.NAMES[i]+"-early")
		var cash: float = s.brass
		# Releasing the crank over a hidden socket must never buy a link.
		click(press.pin(game,work),true,false)
		assert(press.down and map.held<0)
		click(spot,false,false)
		assert(s.brass==cash and s.north_site<0 and N.primed(s,i)==1)
		for cancel in [true,false]:
			var p: Vector2 = game.screen_point(work.valve_tip(0))
			click(p,true,false)
			assert(not press.down and map.held==dest and map.workshop_pin(game).distance_to(p)<.1)
			move_to(spot)
			if cancel: await capture(N.NAMES[i]+"-offer")
			click(Vector2(640,460) if cancel else spot,false,false)
			if cancel: assert(s.brass==cash and s.north_site<0 and map.held<0)
		assert(s.north_site==dest and s.dawn_return and N.primed(s,i)==1)
		assert(s.brass==cash-N.stage_price(dest,0))
		settle()
		assert(map.unfinished_source(s)==i)
		await capture(N.NAMES[i]+"-visit")
		if output:
			for down in [true,false]: click(game.hud.hits.visit_shop.get_center(),down,false)
		else: map.action(game,"visit_shop")
		settle()
		assert(map.selected==i and map.return_site==dest and s.north_site==dest)
		var left: float = s.north_left
		var before: float = s.stall_torque()
		click(press.pin(game,work),true,false)
		assert(press.down)
		for step in 720:
			move_to(game.screen_point(work.valve_tip(1)))
			game._process(1./60)
			if press.anchor==1: break
		await capture(N.NAMES[i]+"-under-load")
		click(game.screen_point(work.valve_tip(1)),false,false)
		assert(N.primed(s,i)==2 and s.stall_torque()==before+N.VALVE_TORQUE)
		assert(s.north_left<left and s.north_site==dest)
		if i==1:
			game._process(30.)
			assert(s.north_site<0 and s.north[dest]==1 and map.selected==i)
		await capture(N.NAMES[i]+"-return")
		if output:
			for down in [true,false]: click(game.hud.hits.work_back.get_center(),down,false)
		else: map.action(game,"work_back")
		settle()
		assert(map.selected==dest and map.return_site<0 and map.detail)
		if i==3:
			key(KEY_ESCAPE)
			settle()
			var point: Vector2 = map.tool_point(game,i)
			game.hud.mouse = point
			await capture("live-map")
			for down in [true,false]: click(point,down,false)
			settle()
			assert(map.selected==i and map.return_site==dest and s.north_site==dest)
			map.action(game,"work_back")
			settle()
			assert(map.selected==dest and map.return_site<0)
		print(N.NAMES[i]," first valve linked ",N.NAMES[dest])
	game.state = saved
	map.before = -1

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	open_gate()
	var s = game.state
	s.north_site = -1
	s.north_left = 0.
	map.before = -1
	s.north.fill(3)
	s.couplings[4] = 1
	game._process(3)
	if film:
		await record_forge()
		quit()
		return
	for i in N.PRESSES:
		await check_press(i,[30,60,120,24][i/2])
	assert(s.stall_torque()==44.25)
	check_foundry()
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		var fresh = s.get_script().new()
		fresh.restore()
		assert(fresh.primed==s.primed and fresh.stall_torque()==44.25)
	await early_press(s)
	await time_mint()
	await time_lift()
	s.rewind()
	assert(s.primed==0)
	print("PASS: 17 press valves")
	quit()

func record_forge():
	var s = game.state
	s.north.fill(0)
	s.north[0] = 3
	s.north[1] = 3
	map.selected = 1
	map.frame(game,true)
	settle()
	var work = map.sites[1].works
	var p: Vector2 = map.primer.pin(game,work)
	var pause := 15
	var stroke := 0
	var selected := 0
	var pair := "--pair" in OS.get_cmdline_user_args()
	var sweep := false
	for tick in 24*16:
		var pin: Vector2 = map.primer.pin(game,work)
		if selected==2:
			if pause<=0: break
			pause -= 1
		elif not map.primer.down:
			p = p.move_toward(pin,15.)
			if pause>0: pause -= 1
			elif p.distance_to(pin)<5. and work.compression(0)<.52:
				click(p,true,false)
				assert(map.primer.down)
				stroke = 0
		else:
			stroke += 1
			if pair and map.primer.anchor==0 and work.compression(0)>.85: sweep = true
			var target: Vector2 = game.screen_point(work.valve_tip(1 if sweep else selected))
			p = p.move_toward(target,9. if sweep else 17.)
			move_to(p)
			if (sweep or not pair) and stroke>14 and p.distance_to(target)<6 and work.compression(0)>.91:
				if pair: assert(map.primer.neighbor(game,1))
				click(p,false,false)
				selected += 2 if sweep else 1
				assert(N.primed(s,1)==selected)
				pause = 22
		game._process(1./24)
		await sample(p)
	assert(s.stall_torque()==28.5)
	assert(map.workshop_links(s)==PackedInt32Array([3,5]))
	if pair:
		print("PASS: paired Forge replay ",frame," frames")
		return
	# Catch the pin while it is still moving. Compare both destinations
	# before releasing and follow the flight into the driven bridge.
	var funds: float = s.brass
	for tick in 36:
		var pin := Vector2(map.workshop_pin(game))
		p = p.move_toward(pin,14.)
		game.hud.mouse = p
		if p.distance_to(pin)<5:
			click(p,true,false)
			assert(map.held==3)
			break
		game._process(1./24)
		await sample(p)
	for dest in [5,3]:
		var sign: Vector2 = map.workshop_sign(game,dest).get_center()
		var origin := p
		for tick in 48:
			p = origin.lerp(sign,smoothstep(0.,26.,float(tick)))
			move_to(p)
			game._process(1./24)
			await sample(p)
		assert(map.link_target(game,map.held,p)==dest and s.north_site<0 and s.brass>=funds)
	var price := N.price(s,3)
	funds = s.brass
	click(p,false,false)
	assert(s.north_site==3 and s.brass==funds-price)
	for tick in 84:
		game._process(1./24)
		await sample(p)
	assert(map.selected==3 and map.assist.available(game))
	print("PASS: Forge valve replay ",frame," frames")

func check_pairs(i: int, hz: int):
	var saved = game.state
	var work = map.sites[i].works
	var primer = map.primer
	if i==1:
		key(KEY_F1)
		await capture("valve-controls")
		key(KEY_ESCAPE)
	for bank in work.banks.size():
		for reverse in [false,true]:
			var s = saved.simulation_copy()
			game.state = s
			if i==1 and not reverse:
				# The last valve opens both bridge signs on the very same frame.
				s.north = [3,3,0,0,0,0,0,0,0,0]
			var j: int = bank*work.heads
			var other := j+1
			if reverse:
				j += 1
				other -= 1
			map.sync(s)
			for step in 16*hz:
				if work.compression(bank)<.45: break
				game._process(1./hz)
			click(primer.pin(game,work),true,false)
			assert(primer.down)
			for step in 16*hz:
				move_to(game.screen_point(work.valve_tip(j)))
				game._process(1./hz)
				if primer.anchor==j: break
			assert(primer.anchor==j and primer.neighbor(game,other))
			assert(not primer.neighbor(game,j+2))
			if bank: assert(not primer.neighbor(game,bank*work.heads-1))
			if not reverse: await capture("%s-bank%d"%[N.NAMES[i],bank])
			var before: float = s.stall_torque()
			var a: Vector2 = game.screen_point(work.valve_tip(j))
			var b: Vector2 = game.screen_point(work.valve_tip(other))
			var frames := maxi(4,hz/4)
			for step in frames:
				move_to(a.lerp(b,(step+1.)/frames))
				if reverse and step==1: key(KEY_2)
				game._process(1./hz)
			assert(primer.neighbor(game,other) and s.stall_torque()==before)
			if not reverse: await capture("%s-pair%d"%[N.NAMES[i],bank])
			click(game.screen_point(work.valve_tip(other)),false,false)
			assert(N.primed(s,i)==2 and s.stall_torque()==before+.5)
			assert(primer.awarded==2 and primer.last_tip==other)
			assert(absf(primer.after-primer.prior-2*N.valve_gain(s))<.00001)
			if i==1 and not reverse:
				assert(map.workshop_links(s).size()==2)
				var receipt: Rect2 = primer.gain_box(game,work,other)
				assert(receipt.has_area())
				for dest in [3,5]:
					assert(not receipt.intersects(map.workshop_sign(game,dest).merge(map.workshop_socket(game,dest,2))))
			if not reverse: await capture("%s-primed%d"%[N.NAMES[i],bank])
			assert(not primer.down and primer.anchor<0)
			print("pair ",i," ",bank," ",hz," Hz reverse ",reverse)
			if reverse: continue
			# A release just past the trailing edge must award neither valve.
			s.primed = saved.primed
			click(primer.pin(game,work),true,false)
			move_to(game.screen_point(work.valve_tip(j)))
			for k in hz*12:
				game._process(1./hz)
				if primer.anchor==j: break
			assert(primer.anchor==j)
			move_to(game.screen_point(work.valve_tip(other)))
			for k in hz*12:
				game._process(1./hz)
				if work.compression(bank)<.76: break
			assert(primer.anchor<0)
			click(game.screen_point(work.valve_tip(other)),false,false)
			assert(s.primed==saved.primed and primer.message.begins_with("Compression ended"))
	game.state = saved
	map.primer.reset()
	map.sync(saved)
