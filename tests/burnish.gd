extends "res://tests/dawn_assist.gd"

func blank(table, j: int) -> Vector2:
	var center: Vector3 = game.island.ring_point(TAU*j/table.stations,table.radius*.72,.9985)
	return game.screen_point(table.rotor.to_global(center))

func check_front(table, i: int):
	for step in 49:
		var a := lerpf(-1.16,1.16,step/48.)
		var p: Vector3 = table.root.to_global(game.island.ring_point(a,table.radius*.72,1.001))
		assert(Rect2(60,130,1160,530).has_point(game.screen_point(p)))
		for scene in [map,game.island]:
			assert(not preload("res://tests/inspection.gd").obscured(scene,p+game.camera.basis.z*24,p),str(i," ",a))

func pick_blank(table, hz: int) -> int:
	for tick in 18*hz:
		for j in table.stations:
			if map.polish.hit(game,blank(table,j))==j: return j
		game._process(1./hz)
	return -1

func check_footer():
	var h = game.hud
	var label: String = map.polish.title(h)
	var line: String = map.polish.production_line(h)
	assert(h.TITLE.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x<=710,label)
	assert(ThemeDB.fallback_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x<=710,line)

func polish_table(i: int, hz: int):
	var s = game.state
	await visit_workshop(i)
	var table = map.sites[i].works
	check_front(table,i)
	if i==2:
		key(KEY_F1)
		assert(game.controls_open)
		await capture("coin-controls")
		key(KEY_ESCAPE)
	await check_series(i,hz)
	var j := pick_blank(table,hz)
	assert(j>=0)
	var p := blank(table,j)
	check_footer()
	await capture(N.NAMES[i]+"-ready")
	# A clutch opening and a focus interruption both leave the blank unpaid.
	click(p,true,false)
	s.couplings[4] = 0
	game._process(.6)
	assert(N.finished(s,i)==0)
	game.abort_drag()
	assert(not map.polish.down)
	click(p,false,false)
	s.couplings[4] = 1
	map.frame(game,true)
	settle()
	j = pick_blank(table,hz)
	p = blank(table,j)
	click(p,true,false)
	assert(map.polish.slot==j)
	for tick in hz*2: game._process(1./hz)
	assert(map.polish.down and map.polish.slot<0 and N.finished(s,i)==0)
	click(p,false,false)
	var untouched = s.simulation_copy()
	for station in table.stations:
		j = pick_blank(table,hz)
		assert(j>=0,str(i,station))
		p = blank(table,j)
		click(p,true,false)
		assert(map.polish.slot==j)
		var before: float = table.rotor_angle
		for tick in hz*3:
			if station==1 and tick==hz/6: key(KEY_2)
			p = blank(table,j)
			move_to(p)
			game._process(1./hz)
			if not station and tick==hz/6: await capture(N.NAMES[i]+"-stroke")
			if map.polish.slot<0: break
		assert(N.finished(s,i)==station+1)
		check_footer()
		if station==1: key(KEY_1)
		assert(absf(table.rotor_angle-before)>=.8)
		click(p,false,false)
		assert(not map.polish.down and map.polish.hit(game,blank(table,j))<0)
		untouched.speed = s.speed
		var old := N.table_income(untouched,i)
		var ratio: float = 1.+.25*(station+1)/table.stations
		assert(is_equal_approx(N.table_income(s,i),old*ratio))
		assert(is_equal_approx(s.rate()-untouched.rate(),old*(ratio-1.)))
		assert(is_equal_approx(map.polish.station_rate(s,i)*(station+1),s.rate()-untouched.rate()))
		assert(N.finished(untouched,i)==0)
		if station==0: await capture(N.NAMES[i]+"-first")
	await capture(N.NAMES[i]+"-done")
	print(N.NAMES[i]," | ",hz," Hz | ",table.stations," stations")

# The last blank can finish while the pointer is still held. Even if
# released over a new destination, it must never place the order.
func check_mint_release(s):
	s.north.fill(0)
	s.north[0] = 3
	s.north[2] = 3
	s.burnished = {2:31}
	map.selected = 2
	map.frame(game,true)
	settle()
	var table = map.sites[2].works
	var j := pick_blank(table,60)
	assert(j==5 and map.workshop_links(s)==PackedInt32Array([4,6]))
	click(blank(table,j),true,false)
	for tick in 180:
		move_to(blank(table,j))
		game._process(1./60)
		if map.polish.slot<0: break
	assert(map.polish.down and N.finished(s,2)==6)
	var dest: Vector2 = map.workshop_sign(game,4).get_center()
	var cash: float = s.brass
	click(dest,false,false)
	assert(not map.polish.down and map.workshop_links(s)==PackedInt32Array([4,6]))
	assert(s.north_site==-1 and s.brass==cash)
	click(map.workshop_pin(game),true,false)
	move_to(dest)
	assert(map.held==4)
	game.abort_drag()
	click(dest,false,false)
	assert(s.north_site==-1 and s.brass==cash and map.held==-1)

func early_bridge(saved):
	for i in [2,4]:
		var s = saved.simulation_copy()
		game.state = s
		s.north.fill(0)
		for site in [0,2,i]: s.north[site] = 3
		s.burnished.clear()
		s.governor = false
		s.drive = false
		s.couplings[4] = 1
		map.before = -1
		map.selected = i
		map.frame(game,true)
		settle()
		var table = map.sites[i].works
		var j := pick_blank(table,60)
		assert(j>=0 and map.workshop_links(s).is_empty(),str([i,j,map.selected,map.detail,map.workshop_links(s),s.burnished]))
		click(blank(table,j),true,false)
		for tick in 180:
			move_to(blank(table,j))
			game._process(1./60)
			if map.polish.slot<0: break
		assert(N.finished(s,i)==1 and map.polish.down)
		var exits: PackedInt32Array = map.workshop_links(s)
		assert(exits==PackedInt32Array([4,6] if i==2 else [8]))
		assert(not map.workshop_shipping(s))
		var dest := exits[0]
		var sign: Vector2 = map.workshop_sign(game,dest).get_center()
		click(sign,false,false)
		assert(s.north_site<0 and not map.polish.down)
		s.brass = 1000
		var lamp: Vector2 = map.workshop_pin(game)
		game.hud.mouse = lamp
		map.polish.update_savings(s,exits)
		var wait: float = map.polish.savings[dest]
		assert(wait>1. and wait<120.)
		await capture(N.NAMES[i]+"-links")
		for cancel in [true,false]:
			click(lamp,true,false)
			assert(map.held==dest)
			move_to(sign)
			assert(map.link_target(game,map.held,sign)==dest)
			if cancel: await capture(N.NAMES[i]+"-early")
			click(Vector2(640,500) if cancel else sign,false,false)
			assert(s.brass==1000 and s.north_site==(-1 if cancel else dest))
		assert(s.north_left==0 and N.finished(s,i)==1)
		var idle = s.simulation_copy()
		idle.advance(wait-.001)
		assert(idle.north_left==0)
		idle.advance(.002)
		assert(idle.north_left>0 and N.finished(idle,i)==1)
		settle()
		assert(map.unfinished_source(s)==i)
		await capture(N.NAMES[i]+"-visit")
		if output:
			for down in [true,false]: click(game.hud.hits.visit_shop.get_center(),down,false)
		else: map.action(game,"visit_shop")
		settle()
		assert(map.return_site==dest and map.selected==i)
		j = pick_blank(table,60)
		click(blank(table,j),true,false)
		for tick in 180:
			move_to(blank(table,j))
			game._process(1./60)
			if tick==12: await capture(N.NAMES[i]+"-saving")
			if map.polish.slot<0: break
		click(blank(table,j),false,false)
		assert(N.finished(s,i)==2 and s.north_left==0 and s.north_site==dest)
		var faster: float = s.north_timing().payment
		var plain = s.simulation_copy()
		plain.burnished[i] = 1<<j
		assert(faster<plain.north_timing().payment)
		game._process(faster+.01)
		assert(s.north_left>0 and map.selected==i)
		await capture(N.NAMES[i]+"-return")
		if output:
			for down in [true,false]: click(game.hud.hits.work_back.get_center(),down,false)
		else: map.action(game,"work_back")
		settle()
		assert(map.return_site<0 and map.selected==dest and s.north_site==dest)
		print(N.NAMES[i]," first station | ",N.NAMES[dest]," paid at ",wait)
	game.state = saved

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
		if "--series" in OS.get_cmdline_user_args():
			map.selected = 2
			map.frame(game,true)
			settle()
			await check_series(2,24)
			print("PASS: Mint series")
			quit()
			return
		await mint_film()
		quit()
		return
	for i in [2,4,6,8]:
		await polish_table(i,[30,60,120,24][i/2-1])
	for slot in [1,2]:
		var offline = s.simulation_copy()
		offline.couplings[4] = slot
		var live = offline.simulation_copy()
		var plain = offline.simulation_copy()
		plain.burnished.clear()
		var preview = plain.simulation_copy()
		for i in [2,4,6,8]:
			var base: float = preview.yield_per_turn()
			for j in N.PLAN[i][3]:
				var gain := N.station_gain(preview,i)
				var start: float = preview.yield_per_turn()
				preview.burnished[i] = (1<<(j+1))-1
				assert(gain>0 and absf(preview.yield_per_turn()-start-gain)<.00001)
			assert(absf(preview.yield_per_turn()-base-N.finished(preview,i)*N.station_gain(preview,i))<.00001)
		var amount := 0.
		for i in [2,4,6,8]:
			amount += N.table_income(plain,i)
			assert(is_equal_approx(N.table_income(offline,i),1.25*N.table_income(plain,i)))
		assert(is_equal_approx(offline.rate()-plain.rate(),amount*.25))
		offline.advance_offline(60.)
		plain.advance_offline(60.)
		for tick in 1800: live.advance(1./30)
		assert(absf(offline.brass-live.brass)<.01 and offline.brass>plain.brass)
		assert(offline.shafts==plain.shafts and offline.speed==plain.speed)
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		var fresh = s.get_script().new()
		fresh.restore()
		assert(fresh.burnished==s.burnished)
	check_mint_release(s)
	await early_bridge(s)
	s.rewind()
	assert(s.burnished.is_empty())
	print("PASS: 28 mint stations")
	quit()

# The hand trails the rotor by one sampled frame. Leave a short recovery
# between strokes, and include a little wobble rather than tracking exactly.
func mint_film():
	var s = game.state
	s.north.fill(0)
	s.north[0] = 3
	s.north[2] = 3
	map.selected = 2
	map.frame(game,true)
	settle()
	var table = map.sites[2].works
	var p: Vector2 = game.screen_point(table.root.global_position+Vector3.UP)
	var j := -1
	var pause := 12
	var angle := 0.
	for tick in 240:
		if map.polish.down and map.polish.slot<0:
			click(p,false,false)
			pause = 9
			j = -1
		if pause>0: pause -= 1
		elif j<0:
			for k in table.stations:
				var a: float = map.polish.angle(table,k)
				if a>.62 and a<1.08 and map.polish.ready(s,2,k,a):
					j = k
					break
		if j>=0:
			var target := blank(table,j)
			if not map.polish.down:
				p = p.move_toward(target,34)
				if p.distance_to(target)<6:
					click(p,true,false)
					assert(map.polish.slot==j)
					angle = table.rotor_angle
			else:
				p = target+Vector2(sin(tick*.34),cos(tick*.28))*4
				move_to(p)
		game._process(1./24)
		if map.polish.down and map.polish.slot<0:
			assert(absf(angle-table.rotor_angle)>=.8 and s.burnished[2]&(1<<j))
		await sample(p)
	print("Mint • ",N.finished(s,2)," stations in ",frame," frames")
	assert(N.finished(s,2)>=4)
	print("PASS: Mint strokes")

# Hold through the entire table. Sweep back between strokes at a
# bounded pointer speed and let the next blank come to the hand.
func check_series(i: int,hz: int):
	var saved = game.state
	var s = saved.simulation_copy()
	game.state = s
	var polish = map.polish
	var table = map.sites[i].works
	var first := pick_blank(table,hz)
	var p := blank(table,first)
	click(p,true,false)
	assert(polish.slot==first)
	var waiting := false
	var last := 0
	var ticks := 0
	while ticks<45*hz and last<table.stations:
		ticks += 1
		assert(polish.down and (polish.seeking or polish.slot>=0),str(i," ",last," ",ticks," ",polish.message))
		if polish.slot>=0:
			p = blank(table,polish.slot)
		else:
			var target: Vector2 = polish.entry(game)
			var nearest := INF
			for j in table.stations:
				var q := blank(table,j)
				if polish.hit(game,q)!=j: continue
				if q.distance_to(p)<nearest:
					nearest = q.distance_to(p)
					target = q
			p = p.move_toward(target,780./hz)
			if not waiting and not is_finite(nearest) and p==target:
				waiting = true
				await capture(N.NAMES[i]+"-park")
		move_to(p)
		game._process(1./hz)
		await sample(p)
		var count := N.finished(s,i)
		if count!=last:
			assert(count==last+1 and polish.travel>=polish.STROKE)
			last = count
			if last==1:
				await capture(N.NAMES[i]+"-sweep")
				# A passing blank cannot attach to a motionless hand.
				for k in hz:
					game._process(1./hz)
					assert(polish.slot<0 and N.finished(s,i)==1)
					await sample(p)
	print("series ",i," ",hz," Hz | ",last," stations | ",ticks," ticks")
	assert(last==table.stations and not polish.seeking)
	click(p,false,false)
	if film:
		for tick in hz:
			game._process(1./hz)
			await sample(p)
		return
	# Leave one station on the far side. Park without pressing a coin.
	s.burnished[i] = (1<<table.stations)-2
	for tick in 18*hz:
		if polish.gap(game)>1.: break
		game._process(1./hz)
	p = polish.entry(game)
	assert(polish.can_park(game,p))
	click(p,true,false)
	assert(polish.seeking and polish.slot<0)
	game.abort_drag()
	assert(not polish.down and not polish.seeking)
	click(p,false,false)
	click(p,true,false)
	assert(polish.seeking and not game.flight.is_running())
	await capture(N.NAMES[i]+"-wait")
	for tick in 18*hz:
		game._process(1./hz)
		if polish.slot==0: break
	assert(polish.slot==0 and polish.travel==0)
	for tick in 2*hz: game._process(1./hz)
	assert(polish.slot<0 and not polish.seeking and N.finished(s,i)==table.stations-1)
	click(p,false,false)
	game.state = saved
	map.polish.reset()
	map.sync(saved)
