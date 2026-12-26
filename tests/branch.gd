extends "res://tests/north_input.gd"

func drag_to(p: Vector2):
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._input(motion)

func check_rewards(s):
	for fast in [false,true]:
		for slot in [1,2]:
			var trial = s.simulation_copy()
			trial.drive = fast
			trial.couplings[4] = slot
			for i in range(1,9):
				var preview := N.reward(trial,i)
				var capacity := N.forecast(trial,slot).x
				var income: float = trial.yield_per_turn()
				trial.north[i] = 3
				var gain: float = 100*(trial.yield_per_turn()/income-1)
				var torque := N.forecast(trial,slot).x-capacity
				var expected := "+%.1f N·m at hub"%torque if i%2 else "+%.1f%% brass/turn"%gain
				assert(preview.begins_with(expected))
				assert(N.reward(trial,i)==preview)
				assert(preview.contains("Auto")== (i in [3,4]))

func check_districts(s):
	var cases := 0
	var stops := 0
	var worst := 0.0
	var samples := PackedInt64Array()
	var font := ThemeDB.fallback_font
	for fast in [false,true]:
		for slot in [1,2]:
			var seed = s.simulation_copy()
			seed.drive = fast
			seed.couplings[4] = slot
			map.update_fork(seed)
			for i in [1,2]:
				assert(font.get_string_size(map.fork_reward(game.hud,i),HORIZONTAL_ALIGNMENT_LEFT,-1,16).x<710)
			for i in N.NAMES.size():
				for mode in ["funded","saving","governor"]:
					var trial = seed.simulation_copy()
					# Install only the ancestors of this site, or every
					# other beacon when testing the governor and Crown.
					trial.north.fill(0)
					var parent: int = N.PARENT[i]
					while parent>=0:
						trial.north[parent] = 3
						parent = N.PARENT[parent]
					if i==9 or mode=="governor":
						trial.north.fill(3)
						trial.north[i] = 0
					trial.governor = mode=="governor"
					trial.brass = 0 if mode=="saving" else 1000000
					trial.advance(0.6)
					if mode=="saving": assert(trial.queue_wind())
					var before = trial.simulation_copy()
					var started := Time.get_ticks_usec()
					var quote = trial.district_options(i)
					samples.append(Time.get_ticks_usec()-started)
					var line: String = map.link_summary(game.hud,quote,i,trial)
					assert(font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x<710,line)
					if quote.slot:
						var shifted = before.simulation_copy()
						shifted.shift(quote.speed_gear)
						shifted.couplings[4] = quote.slot
						var alternative = shifted.district_quote(i)
						assert(is_equal_approx(quote.alternative,alternative.finish))
						assert(quote.alternative+2<quote.finish)
						if is_inf(quote.finish): assert(quote.reward==alternative.reward)
					for key in trial.SAVE_KEYS: assert(trial.get(key)==before.get(key))
					var elapsed := 0.0
					var spent := 0
					for stage in 3:
						spent += N.price(trial,i)
						assert(N.start(trial,i))
						for tick in 18000:
							trial.advance(1.0/24)
							elapsed += 1.0/24
							if trial.north_site<0 or N.stalled(trial): break
						if trial.north_site>=0:
							assert(quote.stalled_stage==stage and is_inf(quote.finish))
							assert(quote.shift!=N.Shift.NONE and N.recovery(trial)==quote.shift)
							check_stall(quote,trial,i)
							stops += 1
							break
					if trial.north[i]==3:
						assert(quote.stalled_stage==-1 and quote.total==spent)
						assert(quote.reward==N.reward(trial,i))
						# Frame-quantized input can miss the next matching
						# tooth. Forecast and playback should agree to a second.
						assert(absf(quote.finish-elapsed)<1.0)
						assert(absf(quote.balance-trial.brass)<trial.yield_per_turn()*0.35)
						worst = maxf(worst,absf(quote.finish-elapsed))
					cases += 1
	assert(stops>0 and stops<cases)
	samples.sort()
	print("Four gear comparisons | median ",samples[cases/2]," us | p95 ",samples[int(cases*0.95)]," us")
	print("District previews | ",cases," cases | ",stops," stalls | peak time error ",worst)

func check_stall(q, trial, i: int):
	assert(is_equal_approx(q.stall_load,N.force(trial,i)))
	var shaft: float = trial.stall_torque()/trial.ratio(trial.drive)
	assert(is_equal_approx(q.stall_capacity,shaft/trial.gearing(trial.couplings[4])))
	assert(is_equal_approx(q.reduced_capacity,shaft/trial.gearing(1)))
	assert(q.stall_capacity<=q.stall_load+0.00001)

# Compare forecasts to normal game ticks with no intervening shifts.
func check_weighted_route(trial, elapsed: float, q):
	# Replay the alternative from the same linked Forge. Wait for the
	# entire price before pulling left, as required for a counterweight.
	var price := N.price(trial,1)+N.weight_cost(1)
	for tick in 18000:
		if trial.brass>=price: break
		trial.advance(1./24)
		elapsed += 1./24
	for stage in [1,2]:
		assert(N.start(trial,1,stage==1))
		for tick in 18000:
			trial.advance(1./24)
			elapsed += 1./24
			if trial.north_site<0: break
		assert(trial.north[1]==stage+1)
	assert(N.balanced(trial,1))
	assert(absf(q.weighted_finish-elapsed)<2.0)
	assert(absf(trial.brass-q.weighted_balance)<trial.yield_per_turn()*.05)

func check_orders(s):
	var stops := 0
	var worst := 0.0
	var times := PackedInt64Array()
	for fast in [false,true]:
		for slot in [1,2]:
			for cash in [0,38500,300000]:
				var seed = s.simulation_copy()
				seed.drive = fast
				seed.couplings[4] = slot
				seed.brass = cash
				if not cash: assert(seed.queue_wind())
				var before = seed.simulation_copy()
				map.quote_age = 0
				var start := Time.get_ticks_usec()
				map.update_fork(seed)
				times.append(Time.get_ticks_usec()-start)
				for key in seed.SAVE_KEYS: assert(seed.get(key)==before.get(key))
				for first in [1,2]:
					var q = map.fork_routes[first-1]
					var trial = seed.simulation_copy()
					var elapsed := 0.0
					for i in [first,3-first]:
						for stage in 3:
							if i==1 and first==2 and stage==1:
								check_weighted_route(trial.simulation_copy(),elapsed,q)
							assert(N.start(trial,i))
							for tick in 18000:
								trial.advance(1.0/24)
								elapsed += 1.0/24
								if trial.north_site<0 or N.stalled(trial): break
							if trial.north_site>=0:
								assert(q.stalled_site==i and q.stalled_stage==stage and is_inf(q.finish))
								check_stall(q,trial,i)
								if map.fork_needs_reduction():
									assert(q.stall_load<q.reduced_capacity)
									trial.couplings[4] = 1
									var left: float = trial.north_left
									trial.advance(0.5)
									assert(trial.north_left<left and not N.stalled(trial))
								stops += 1
								break
						if trial.north_site>=0: break
						if i==first: assert(absf(q.first_light-elapsed)<1.0)
					if first==1 or is_inf(q.first_light): assert(is_inf(q.weighted_finish))
					if trial.north_site<0:
						worst = maxf(worst,absf(elapsed-q.finish))
						# Between inputs the motor runs unloaded until the next
						# frame. Allow the same second per district as above.
						assert(absf(elapsed-q.finish)<2.0)
						assert(absf(trial.brass-q.balance)<trial.yield_per_turn()*0.05)
				if not fast and slot==1:
					assert(map.fork_routes[0].finish<map.fork_routes[1].finish)
					assert(map.fork_routes[0].balance<map.fork_routes[1].balance)
	assert(stops>0 and stops<24)
	times.sort()
	print("24 beacon orders | ",stops," stalls | peak time error ",worst," | median pair ",times[6]," us")

func check_gate_offers(s):
	var original: float = s.brass
	var font := ThemeDB.fallback_font
	for i in [1,2]:
		var box: Rect2 = map.site_tag(game,i)
		var price := N.price(s,i)
		for shortfall in [0.0,0.1,9999.0,float(price)]:
			s.brass = price-shortfall
			var line: String = map.gate_price(game.hud,s,i)
			assert(line.contains(game.hud.amount(price)))
			assert(line.ends_with("short")==bool(shortfall))
			if shortfall==0.1: assert(line.ends_with("1 short"))
			assert(font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x<=box.size.x-20)
		for slot in [0,1,2]:
			var trial = s.simulation_copy()
			trial.couplings[4] = slot
			for fast in [false,true]:
				trial.drive = fast
				var gain := N.beacon_gain(trial,i)
				assert(N.reward(trial,i).begins_with(gain))
				assert(font.get_string_size("Beacon  •  "+gain,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x<=box.size.x-20)
		for corner in [box.position+Vector2(12,12),box.end-Vector2(12,12)]:
			assert(map.tag_at(game,corner)==i)
	s.brass = original

func check_tags(s):
	var original: Array = s.north.duplicate()
	var count := 0
	s.north.fill(0)
	for i in 10:
		for stage in 3:
			s.north[i] = stage
			var tags: Array[Rect2] = []
			for id in 10:
				if not N.ready(s,id) and not (id==0 and map.gate_source(s)): continue
				var tag: Rect2 = map.site_tag(game,id)
				assert(Rect2(0,100,1280,595).encloses(tag))
				for other in tags: assert(not tag.grow(6).intersects(other))
				tags.append(tag)
				assert(map.pick(game,tag.get_center()).x==id)
				for j in 10:
					if not N.ready(s,j): continue
					var grip: Vector2 = map.grip_point(game,j if s.north[j] else N.PARENT[j])
					assert(not tag.grow(12).has_point(grip))
					if not s.north[j]:
						var end: Vector2 = map.point(game,j)
						for k in 101: assert(not tag.grow(8).has_point(grip.lerp(end,k*0.01)),str([i,stage,id,j]))
			if not stage:
				var target: Vector2 = map.site_tag(game,i).get_center()
				var origin: Vector2 = map.grip_point(game,N.PARENT[i])
				var dest: Vector2 = map.point(game,i)
				var axis := origin.direction_to(dest)
				for offset in [0,12,20,minf(32,origin.distance_to(dest)*0.45)]:
					var grab := origin+axis*float(offset)
					click(grab,true,false)
					assert(map.held>=0 and N.PARENT[map.held]==N.PARENT[i],str([i,offset,grab,map.held,origin,dest]))
					for theta in 16:
						var slip := grab+axis.rotated(theta*TAU/16)*16
						assert(map.link_target(game,map.held,slip)==-1)
					assert(map.link_target(game,map.held,target)==i)
					assert(map.link_target(game,map.held,dest)==i)
					click(Vector2(40,200),false,false)
					assert(s.north_site==-1)
			count += 1
		s.north[i] = 3
	s.north = original
	print("Northreach tags clear active handles and links in ",count," stages")

func check_tower_pins(s):
	game.hud.show()
	settle()
	game._process(60.)
	settle()
	assert(s.north[2]==1 and s.north_site==-1)
	key(KEY_2)
	var pin: Vector2 = map.grip_point(game,2)
	var low: Vector2 = map.tower_socket(game,2,1).get_center()
	var high: Vector2 = map.tower_socket(game,2,2).get_center()
	s.brass = 90000
	map.hint_age = 0
	await capture("mint-tower")
	click(pin,true,false)
	assert(map.held==2)
	drag_to(high)
	await capture("mint-overdrive")
	click(high,false,false)
	assert(s.north_site==-1 and s.brass==90000 and s.couplings[4]==2)
	pull(pin,low.lerp(high,.5))
	assert(s.north_site==-1 and s.brass==90000 and s.couplings[4]==2)
	click(pin,true,false)
	drag_to(low)
	await capture("mint-reduction")
	var eta: float = s.north_seconds(1,s.drive,2)
	click(low,false,false)
	assert(s.north_site==2 and s.brass==90000-N.price(s,2) and s.couplings[4]==1)
	assert(absf(eta-s.north_seconds(1))<.00001)
	settle()
	game._process(eta*.45)
	await capture("mint-drive")
	game._process(eta*.55)
	settle()
	assert(s.north[2]==2)
	# Every close camera must leave the choices clear of the HUD and
	# the horizontal weight stroke, even for a press/release-only drag.
	for i in 10:
		s.north.fill(3)
		s.north[i] = 1
		s.governor = false
		s.couplings[4] = 2
		map.selected = i
		map.frame(game,true)
		settle()
		s.brass = 0
		pin = map.grip_point(game,i)
		var a: Rect2 = map.tower_socket(game,i,1)
		var b: Rect2 = map.tower_socket(game,i,2)
		assert(not a.intersects(b))
		assert(a.position.y>pin.y+80 and Rect2(0,90,1280,600).encloses(a.merge(b)))
		click(pin,true,false)
		assert(map.held==i)
		click(a.get_center(),false,false)
		assert(s.north_site==i and s.north_left==0 and s.couplings[4]==1 and s.north_weights==0)
		map.action(game,"cancel")
		settle()
		assert(pin.distance_to(map.grip_point(game,i))<.1)
		if i==1:
			click(pin,true,false)
			key(KEY_A)
			click(b.get_center(),false,false)
			assert(s.governor and s.north_site==-1 and s.couplings[4]==1)
			key(KEY_A)
			assert(N.can_balance(s,i))
			# Missing the left socket must not buy the horizontal weight.
			s.brass = 100000
			pull(pin,a.position-Vector2.ONE)
			assert(s.north_site==-1 and s.brass==100000 and s.north_weights==0)
		s.brass = 0
		if is_finite(s.north_seconds(2,s.drive,i)):
			click(pin,true,false)
			click(b.get_center(),false,false)
			assert(s.north_site==i and s.couplings[4]==2 and s.north_weights==0)
			map.action(game,"cancel")
		settle()
	print("Tower pins | 10 reservations, stall rejection, gap cancellation and paid shift")

# Keep the final press/coin release separate from starting a bridge.
# Test the next drag at all six destinations, including both forks.
func check_exit_gears(s, exits):
	var pin: Vector2 = map.workshop_pin(game)
	var previous := Rect2()
	if map.workshop_shipping(s):
		var yaw: float = game.yaw
		for step in 72:
			game.yaw = yaw+TAU*step/72.
			game.update_camera()
			var box: Rect2 = map.shipping_sign(game)
			var area: Rect2 = map.workshop_sign(game,exits[0]).merge(map.workshop_socket(game,exits[0],2))
			assert(Rect2(25,105,1230,575).encloses(box) and not area.grow(10).intersects(box),str([step,box,area]))
			assert(not box.grow(52).has_point(map.workshop_pin(game)),str([step,box,map.workshop_pin(game)]))
		game.yaw = yaw
		game.update_camera()
	for site in exits:
		var area: Rect2 = map.workshop_sign(game,site).merge(map.workshop_socket(game,site,2))
		assert(Rect2(25,105,1230,575).encloses(area) and not area.intersects(previous))
		var angle: float = s.shafts[4]
		for step in 72:
			s.shafts[4] = angle+TAU*step/72./N.tool_ratio(map.selected)
			map.sync(s)
			assert(not area.grow(40).has_point(map.workshop_pin(game)))
		s.shafts[4] = angle
		map.sync(s)
		previous = area
		for pair in [1,2]:
			var p: Vector2 = map.workshop_socket(game,site,pair).get_center()
			var trial = s.simulation_copy()
			game.state = trial
			trial.governor = true
			assert(game.dawn.socket(game,site,p)==0)
			trial.governor = false
			if site==4 and pair==1:
				game.hud.mouse = p
				await capture("inspect-Exchange")
			trial.shift(true)
			trial.couplings[4] = 2
			click(pin,true,false)
			drag_to(p)
			assert(map.link_target(game,map.held,p)==site)
			game.dawn.refresh_fork(trial,exits)
			var current = game.dawn.workshop_current[site]
			assert(current.stalled_stage==1 and current.stall_load==N.tower_load(site))
			var q = game.dawn.fork_quotes[Vector2i(site,pair)]
			assert(q.dawn_capacity>q.dawn_load and q.dawn_load==15+site)
			assert(trial.drive and trial.brass==s.brass and not trial.dawn_return)
			if pair==2: await capture("shift-"+N.NAMES[site])
			click(p,false,false)
			assert(trial.north_site==site and not trial.drive and trial.couplings[4]==pair)
			assert(trial.dawn_return==(pair==2))
			var cfg := ConfigFile.new()
			for key in trial.SAVE_KEYS: cfg.set_value("town",key,trial.get(key))
			var saved = trial.get_script().new()
			var disk := ConfigFile.new()
			assert(disk.parse(cfg.encode_to_text())==OK)
			saved.restore_config(disk,0.)
			saved.advance_offline(q.dawn_link-.001)
			assert(saved.north[site]==0 and saved.couplings[4]==pair)
			saved.advance(.002)
			assert(saved.north[site]==1 and saved.couplings[4]==1 and not saved.dawn_return)
			var elapsed := 0.
			while trial.north[site]<3 and elapsed<300:
				if trial.north_site<0: assert(N.start(trial,site))
				trial.advance(.04)
				elapsed += .04
			print("Workshop ",site," pair ",pair," forecast ",q.finish," elapsed ",elapsed)
			assert(trial.north[site]==3 and absf(q.finish-elapsed)<1.)
			game.state = s
			map.before = -1
			map.selected = N.PARENT[site]
			map.frame(game,true)
			if game.flight: game.flight.custom_step(3)
			game.update_camera()
			game._process(0.)

func check_workshop_links(s):
	s.north.fill(0)
	s.north[0] = 3
	s.primed = 0
	s.burnished.clear()
	s.couplings[4] = 1
	s.drive = false
	s.governor = false
	var total := 0
	for i in range(1,5):
		s.north[i] = 3
		map.selected = i
		map.frame(game,true)
		settle()
		var count: int = map.tool_counts(s,i).y
		for j in count:
			assert(map.workshop_links(s).is_empty()==(j==0 or i%2==1))
			if i%2: s.primed |= N.valve_bit(i,j)
			else: s.burnished[i] = (1<<(j+1))-1
		var exits: PackedInt32Array = map.workshop_links(s)
		assert(exits.size()==(2 if i<=2 else 1))
		var cash := 90000. if i%2 else 5000.
		s.brass = cash
		game.hud.mouse = Vector2(30,200)
		await capture(N.NAMES[i]+"-routes")
		await check_exit_gears(s,exits)
		var pin: Vector2 = map.workshop_pin(game)
		click(pin,true,false)
		assert(map.held==exits[0])
		var prior := Rect2()
		for dest in exits:
			var box: Rect2 = map.workshop_sign(game,dest)
			assert(Rect2(25,105,1230,575).encloses(box))
			assert(not box.intersects(prior) and not box.grow(60).has_point(pin))
			prior = box
			var p := box.get_center()
			drag_to(p)
			assert(map.link_target(game,map.held,p)==dest)
			assert(s.north_site==-1 and s.brass==cash)
			if i<=2: await capture("to-"+N.NAMES[dest])
		click(Vector2(30,200),false,false)
		assert(map.held==-1 and s.north_site==-1 and s.brass==cash)
		for dest in exits:
			var p: Vector2 = map.workshop_sign(game,dest).get_center()
			click(p,true,false)
			click(p,false,false)
			assert(map.selected==i and s.north_site==-1)
			# Releasing at a different label uses the last location.
			pin = map.workshop_pin(game)
			click(pin,true,false)
			if dest!=exits[0]: drag_to(map.workshop_sign(game,exits[0]).get_center())
			var before = s.simulation_copy()
			assert(N.start(before,dest))
			click(p,false,false)
			assert(s.north_site==dest and map.selected==dest and map.detail)
			assert(s.brass==before.brass and s.north_left==before.north_left)
			assert(map.workshop_links(s).is_empty())
			settle()
			game._process(120.)
			settle()
			assert(s.north_site==-1 and s.north[dest]==1)
			map.selected = i
			map.frame(game,true)
			settle()
			assert(not map.workshop_links(s).has(dest))
			total += 1
		assert(map.workshop_links(s).is_empty())
	assert(total==6)
	print("Workshop links | 6 bridges, two forks, cancellation and automatic funding")

# Drag to the first idler of either physical pair. A dry treasury keeps
# Auto on brass until payment, but its lift preview must include the clutch.
func check_pinions(s):
	var cam = game.dawn
	var source: Vector2 = map.grip_point(game,0)
	var checks := 0
	for site in [1,2]:
		var other: int = 3-site
		var tag: Rect2 = map.site_tag(game,site)
		assert(cam.socket_box(tag,2).end.y+135<698)
		for pair in [1,2]:
			var pin: Vector2 = cam.pinion(game,site,pair)
			assert(pin.distance_to(cam.pinion(game,site,3-pair))>2*cam.PIN_RADIUS)
			assert(not cam.socket(game,site,map.point(game,site)))
			assert(not cam.socket(game,site,source))
			for cash in [0.,41000.,200000.]:
				var t = s.simulation_copy()
				t.bridge_gears = [t.WINDMILL_CLUTCH,4,4]
				t.precision_mask = 4
				t.shift(true)
				t.couplings[4] = 2
				t.brass = cash
				game.state = t
				click(source,true,false)
				drag_to(cam.pinion(game,other,3-pair))
				drag_to(pin)
				assert(map.held in [1,2] and map.link_target(game,map.held,pin)==site)
				assert(cam.socket(game,site,pin)==pair)
				cam.refresh_fork(t)
				var q = cam.fork_quotes[Vector2i(site,pair)]
				assert(q.dawn_capacity==39 and q.beacon_capacity==(45 if site==1 else 39))
				assert(t.brass==cash and t.drive and not t.dawn_return)
				if cash==41000. and pair==2: await capture("pinion-"+N.NAMES[site])
				click(pin,false,false)
				assert(t.north_site==site and not t.drive and t.couplings[4]==pair and t.dawn_return==(pair==2))
				assert(t.brass==maxf(0.,cash-N.stage_price(site,0)))
				for stage in 3:
					if stage: assert(N.start(t,site))
					var time := 0.
					while t.north_site>=0 and time<200.:
						if stage==1 and t.north_left>0:
							assert(is_equal_approx(q.dawn_capacity,N.forecast(t,1).x))
						t.advance(.1)
						time += .1
					assert(t.north[site]==stage+1)
					if stage==0: assert(is_equal_approx(q.link_rate,t.branch_rate()))
				assert(is_equal_approx(q.beacon_rate,t.branch_rate()))
				t.brass = 100000.
				assert(N.start(t,other))
				assert(is_equal_approx(q.beacon_capacity,N.forecast(t,1).x))
				game.state = s
				map.before = -1
				map.selected = 0
				map.frame(game,false)
				if game.flight: game.flight.custom_step(3)
				game.update_camera()
				game._process(0.)
				checks += 1
	print("PASS: ",checks," pinion drops, Auto at payment, beacon income and next loaded hub")

func check_fork_gears(s):
	var source: Vector2 = map.grip_point(game,0)
	for site in [1,2]:
		var tag: Rect2 = map.site_tag(game,site)
		for pair in [1,2]:
			var box: Rect2 = game.dawn.socket_box(tag,pair)
			assert(Rect2(0,100,1280,590).encloses(box) and not box.intersects(tag))
			var dest := box.get_center()
			for cash in [38500,65000,N.price(s,site)-1]:
				var trial = s.simulation_copy()
				game.state = trial
				trial.brass = cash
				trial.shift(true)
				trial.couplings[4] = 2
				click(source,true,false)
				drag_to(dest)
				game.dawn.refresh_fork(trial)
				var q = game.dawn.fork_quotes[Vector2i(site,pair)]
				assert(map.link_target(game,map.held,dest)==site)
				assert(q.dawn_load==15+site and q.dawn_capacity==36)
				assert(q.reward.begins_with(game.dawn.fork_gain[site]))
				assert(trial.drive and trial.couplings[4]==2 and trial.brass==cash)
				if cash>=38500:
					var steady = game.dawn.fork_quotes[Vector2i(site,1)]
					var timed = game.dawn.fork_quotes[Vector2i(site,2)]
					assert(timed.dawn_link<steady.dawn_link)
					if cash==38500:
						assert(steady.finish<timed.finish)
						await capture("fit-%s-%d"%[N.NAMES[site],pair])
					else:
						assert(timed.finish<steady.finish and timed.balance<steady.balance)
						if site==2 and pair==2: await capture("mint-funded")
					var gap := Vector2(dest.x,box.position.y-4)
					drag_to(gap)
					click(gap,false,false)
					assert(trial.north_site==-1 and trial.drive and not trial.dawn_return and trial.brass==cash)
					click(source,true,false)
					drag_to(dest)
				click(dest,false,false)
				assert(trial.north_site==site and not trial.drive and trial.couplings[4]==pair)
				assert(trial.dawn_return==(pair==2))
				if cash<N.price(s,site):
					assert(trial.brass==cash and trial.north_left==0)
					map.action(game,"cancel")
					assert(trial.north_site==-1 and not trial.dawn_return)
				else:
					assert(trial.brass==cash-N.price(s,site))
					var cfg := ConfigFile.new()
					for key in trial.SAVE_KEYS: cfg.set_value("town",key,trial.get(key))
					var saved = trial.get_script().new()
					var disk := ConfigFile.new()
					assert(disk.parse(cfg.encode_to_text())==OK)
					saved.restore_config(disk,0.)
					saved.advance_offline(q.dawn_link-.001)
					assert(saved.north[site]==0 and saved.couplings[4]==pair)
					saved.advance(.002)
					assert(saved.north[site]==1 and saved.couplings[4]==1 and not saved.dawn_return)
					assert(saved.north_site==-1)
					var elapsed := 0.
					while trial.north[site]<3 and elapsed<300:
						if trial.north_site<0: assert(N.start(trial,site))
						trial.advance(.04)
						elapsed += .04
					print("Fork ",site," pair ",pair," forecast ",q.finish," elapsed ",elapsed," balance ",trial.brass)
					assert(trial.north[site]==3 and absf(q.finish-elapsed)<1.)
					assert(absf(trial.brass-q.balance)<trial.yield_per_turn()*.35)
				game.state = s
				map.before = -1
				map.selected = 0
				map.frame(game,false)
				if game.flight: game.flight.custom_step(3)
				game.update_camera()
				game._process(0.)
				map.quote_age = 0

func run():
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings.fill(1)
	s.brass = 38500
	s.north[0] = 3
	check_rewards(s)
	game.island.populate(s)
	game._process(0)
	map = game.north
	map.enter(game)
	map.frame(game,false)
	settle()
	await check_pinions(s)
	await check_fork_gears(s)
	check_tags(s)
	check_gate_offers(s)
	check_districts(s)
	check_orders(s)
	var start: Vector2 = map.grip_point(game,0)
	game.hud.mouse = start
	await capture("fork")
	if output:
		var funds: float = s.brass
		s.brass = 12650
		map.quote_age = 0
		await capture("fork-saving")
		s.brass = funds
		key(KEY_2)
		await capture("fork-stall")
		assert(map.fork_routes[0].stalled_site==1 and map.fork_routes[1].stalled_site==2)
		assert(map.fork_needs_reduction())
		var forge = map.fork_routes[0]
		assert(forge.stall_capacity==forge.stall_load and forge.stall_load==16)
		assert(map.fork_routes[1].stall_load==17 and forge.reduced_capacity==36)
		for down in [true,false]: click(game.hud.hits.reduction.get_center(),down,false)
		assert(s.couplings[4]==1 and s.brass==funds and s.north_site==-1)
		await capture("fork-restored")
		assert(not game.hud.hits.has("fork_torque"))
		key(KEY_X)
		await capture("fork-slow")
		assert(map.fork_lifts.size()==2 and map.fork_routes[1].first_light>200)
		assert(map.fork_lifts[1].finish<80)
		key(KEY_2)
		await capture("fork-both")
		var shift: Vector2 = game.hud.hits.fork_torque.get_center()
		game.hud.mouse = shift
		await capture("fork-hover")
		click(shift,true,false)
		click(shift+Vector2(0,-80),false,false)
		assert(s.drive and s.couplings[4]==2)
		var predicted: Array = map.fork_lifts.duplicate()
		for down in [true,false]: click(shift,down,false)
		assert(not s.drive and s.couplings[4]==1 and s.brass==funds and s.north_site==-1)
		await capture("fork-shifted")
		assert(not game.hud.hits.has("fork_torque"))
		for row in 2:
			assert(absf(predicted[row].finish-map.fork_routes[row].first_light)<.01)
		game.hud.mouse = start
		assert(not map.fork_needs_reduction())
		assert(is_finite(map.fork_routes[0].finish))
	var cash: float = s.brass
	var gate: Vector2 = map.site_tag(game,0).get_center()
	var mint: Vector2 = map.site_tag(game,2).get_center()
	click(gate,true,false)
	drag_to(mint)
	assert(map.held==1 and map.link_target(game,map.held,mint)==2)
	await capture("label-drag")
	click(Vector2(40,200),false,false)
	assert(map.held==-1 and s.north_site==-1 and s.brass==cash)
	var footer: PackedByteArray
	click(start,true,false)
	for i in [1,2,9]:
		var p: Vector2 = map.point(game,i)
		game.hud.mouse = p
		drag_to(p)
		assert(map.link_target(game,map.held,p)==(i if i<9 else -1))
		assert(s.brass==cash and s.north_site==-1)
		await capture("aim%d"%i)
		if output:
			assert(map.route==PackedInt32Array([0]))
			var image := root.get_texture().get_image()
			var area := Rect2i(321,708,710,53)
			var pixels := image.get_region(area).get_data()
			if i==2: assert(pixels!=footer,"Mint still has the Forge prompt")
			footer = pixels
			if i==2:
				key(KEY_X)
				await capture("slow")
				var advice = map.district_preview
				assert(advice.finish>200 and not advice.speed_gear and advice.slot==1)
				key(KEY_2)
				await capture("stalled")
				assert(map.district_preview.stalled_stage==1)
				var shifted_reward: String = map.district_preview.reward
				key(KEY_X)
				key(KEY_1)
				await capture("recovered")
				assert(absf(advice.alternative-map.district_preview.finish)<0.01)
				assert(shifted_reward==map.district_preview.reward)
				assert(map.held>=0 and s.north_site==-1 and s.brass==cash)
	click(map.point(game,9),false,false)
	assert(s.north_site==-1 and s.brass==cash and map.held==-1)
	# Click a name to inspect without buying. Settle the camera without
	# advancing production so the balance check detects any spending.
	click(mint,true,false)
	click(mint,false,false)
	assert(map.selected==2 and map.detail and s.north_site==-1 and s.brass==cash)
	game.flight.custom_step(3)
	game.update_camera()
	key(KEY_ESCAPE)
	game.flight.custom_step(3)
	game.update_camera()
	assert(not map.detail)
	# Commit the other branch even though the first handle is Forge.
	click(start,true,false)
	drag_to(map.point(game,1))
	click(mint if output else map.point(game,2),false,false)
	assert(s.north_site==2 and s.brass==cash-N.price(s,2))
	if output:
		settle()
		game._process(3.0)
		assert(s.north_site==2 and N.fraction(s,2)>0.05)
		await capture("mint-link")
		# At a fixed pose a close-up should leave the full working
		# area clear. The stage bar lives below it in the footer.
		var viewport := Rect2i(0,100,1280,580)
		var with_hud := root.get_texture().get_image().get_region(viewport)
		game.hud.hide()
		await RenderingServer.frame_post_draw
		var bare := root.get_texture().get_image().get_region(viewport)
		# Only the gesture guide belongs inside the working area. Check
		# that it is present and confined to the selected 16T pinion.
		assert(map.assist.available(game))
		var center: Vector2 = map.assist.center(game)-Vector2(viewport.position)
		var radius: int = ceili(map.assist.radius(game))
		var wheel := Rect2i(Vector2i(center)-Vector2i.ONE*radius,Vector2i.ONE*2*radius)
		assert(Rect2i(Vector2i.ZERO,bare.get_size()).encloses(wheel))
		assert(with_hud.get_region(wheel).get_data()!=bare.get_region(wheel).get_data())
		with_hud.blit_rect(bare,wheel,wheel.position)
		assert(with_hud.get_data()==bare.get_data(),"HUD obscures the moving train")
	await check_tower_pins(s)
	await check_workshop_links(s)
	await check_shipping(s)
	print("PASS: branch selection and 32 beacon forecasts")
	quit()

func check_shipping(s):
	for i in map.Tram.ROUTES:
		s.north.fill(3)
		s.north[9] = 0
		s.primed = 0
		s.burnished.clear()
		s.freight.clear()
		if i<7: s.north[i+4] = 0
		s.north[N.SUPPLIES[i]] = 1 if i%2 else 2
		map.selected = i
		map.frame(game,true)
		settle()
		for j in map.tool_counts(s,i).y:
			assert(not map.workshop_shipping(s))
			if i%2: s.primed |= N.valve_bit(i,j)
			else: s.burnished[i] = (1<<(j+1))-1
		assert(map.workshop_shipping(s))
		var box: Rect2 = map.shipping_sign(game)
		var parcel := box.get_center()
		var line = map.sites[i].tram
		print("Parcel ",i," ",box," pin ",map.workshop_pin(game))
		assert(Rect2(25,105,1230,575).encloses(box))
		var exits: PackedInt32Array = map.workshop_links(s)
		for dest in exits:
			assert(not box.grow(10).intersects(map.workshop_sign(game,dest)))
			if map.workshop_gears(game,dest):
				for pair in [1,2]: assert(not box.grow(10).intersects(map.workshop_socket(game,dest,pair)))
		var angle: float = s.shafts[4]
		for step in 72:
			s.shafts[4] = angle+TAU*step/72./N.tool_ratio(i)
			map.sync(s)
			assert(not box.grow(52).has_point(map.workshop_pin(game)))
		s.shafts[4] = angle
		map.sync(s)
		var pin: Vector2 = map.workshop_pin(game)
		game.hud.mouse = Vector2.ZERO
		if i==3:
			key(KEY_F1)
			assert(game.controls_open)
			await capture("shipping-help")
			key(KEY_ESCAPE)
		s.brass = line.fare()-1
		click(pin,true,false)
		drag_to(parcel)
		await capture("short-"+N.NAMES[i])
		click(parcel,false,false)
		assert(s.freight.is_empty() and not map.following and s.brass==line.fare()-1)
		s.brass = line.fare()
		click(pin,true,false)
		drag_to(parcel)
		game.abort_drag()
		click(parcel,false,false)
		assert(s.freight.is_empty() and not map.following and s.brass==line.fare())
		click(parcel,true,false)
		click(parcel,false,false)
		assert(map.following and s.freight.is_empty() and s.brass==line.fare())
		settle()
		map.frame(game,true)
		settle()
		pin = map.workshop_pin(game)
		assert(map.shipping_sign(game)==box)
		s.brass = line.fare()-1
		click(pin,true,false)
		if not exits.is_empty(): drag_to(map.workshop_sign(game,exits[0]).get_center())
		drag_to(parcel)
		game._process(.25)
		assert(s.brass>line.fare() and not s.freight.has(i))
		await capture("ship-"+N.NAMES[i])
		var expected = s.simulation_copy()
		assert(line.dispatch(expected))
		click(parcel,false,false)
		assert(s.freight==expected.freight and s.brass==expected.brass and s.north_site<0 and map.following)
		settle()
		await capture("cable-"+N.NAMES[i])
		map.frame(game,true)
		settle()
		assert(not map.workshop_shipping(s) and not line.dispatch(s))
	print("PASS: four workshop shipments and 288 handle positions")
