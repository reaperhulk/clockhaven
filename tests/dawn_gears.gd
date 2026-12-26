extends "res://tests/parallel.gd"
## Replay the city-to-Northreach gesture, including the optional bridge gear.
func city():
	var s = preload("res://kingdom.gd").new()
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings = [1,1,1,1,2]
	s.bridge_gears = [s.WINDMILL_CLUTCH,4,3]
	s.precision_mask = 4
	s.shift(true)
	s.brass = 44000.
	return s

func replay(s,q):
	var elapsed := 0.
	assert(is_finite(q.finish))
	for n in 3:
		assert(s.North.start(s,0))
		if n==0:
			s = priority_save(s)
			s.advance_offline(q.dawn_link-.001)
			assert(s.north[0]==0)
			s.advance(.002)
			assert(s.north[0]==1 and s.couplings[4]==1 and not s.dawn_return)
			elapsed += q.dawn_link+.001
		else:
			while s.north_site==0 and elapsed<300:
				s.advance(.02)
				elapsed += .02
	assert(s.north[0]==3 and absf(elapsed-q.finish)<.08,str([elapsed,q.finish]))
	assert(absf(q.balance-s.brass)<s.yield_per_turn()*.08,str([q.balance,s.brass]))

func forecasts():
	var count := 0
	for seat in [0,3,4]:
		for fine in [false,true]:
			for cash in [1000.,44000.]:
				var s = city()
				s.bridge_gears[2] = seat
				s.precision_mask = 4 if fine else 0
				s.brass = cash
				game.state = s
				var d = game.dawn
				d.pickup(game)
				assert(d.wheel==2)
				for pair in [1,2]:
					d.slot = pair
					d.place_rack(game)
					assert(d.rack.has_area())
					d.refresh(s)
					for site in [3,4]:
						var t = s.simulation_copy()
						if seat!=site: assert(t.fit_bridge_gear(2,site))
						d.configure(t,pair)
						replay(t,d.outcomes[site])
						assert(s.drive and s.brass==cash and s.bridge_gears[2]==seat)
						count += 1
	print("PASS: ",count," Dawn Gate forecasts with paid and reserved links")

func sweep(a: Vector2,b: Vector2):
	for i in range(1,41): move(a.lerp(b,i/40.))

func run():
	var folder := OS.get_environment("BRANCH_SHOTS")
	if folder: DirAccess.make_dir_recursive_absolute(folder)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	game.state = city()
	game.island.populate(game.state)
	game.act("home")
	game._process(4)
	settle()
	game.update_camera()
	game._process(0)
	assert(game.dawn_visible())
	forecasts()
	camera_routes()
	var d = game.dawn
	var sun: Vector2 = game.sun_point()
	var gate: Vector2 = game.dawn_target()
	var s = city()
	game.state = s
	s.bridge_gears = [s.WINDMILL_CLUTCH]
	d.pickup(game)
	assert(d.wheel<0)
	s = city()
	game.state = s
	game._process(0)
	button(sun,true)
	sweep(sun,gate)
	assert(game.linking_dawn and not d.slot and not d.bonus)
	move(sun)
	for pair in [1,2]:
		var fork: Vector2 = d.center(pair)
		sweep(sun,fork)
		assert(d.slot==pair)
		sweep(fork,gate)
		assert(not d.bonus and d.slot==pair)
		move(sun)
		for site in [3,4]:
			sweep(sun,fork)
			assert(d.slot==pair and d.rack.has_area())
			var cog: Vector2 = d.socket_center(site)
			sweep(fork,cog)
			sweep(cog,gate)
			assert(d.bonus==site and d.slot==pair)
			move(sun)
			assert(not d.slot and not d.bonus)
	move(d.center(2))
	move(d.socket_center(4))
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	game._input(escape)
	button(gate,false)
	assert(s.north_site<0 and s.drive and s.brass==44000. and s.bridge_gears[2]==3)
	button(sun,true)
	move(d.center(2))
	move(d.socket_center(4))
	s.bridge_gears[2] = 0
	button(gate,false)
	assert(s.north_site<0 and s.drive and s.brass==44000. and s.bridge_gears[2]==0)
	s.bridge_gears[2] = 3
	game.hud.timer = 0
	button(sun,true)
	move(d.center(2))
	await capture("compare",d.center(2))
	move(d.socket_center(4))
	move(gate)
	await capture("transfer",gate)
	assert(s.drive and s.bridge_gears[2]==3 and s.north_site<0)
	button(gate,false)
	assert(not s.drive and s.dawn_return and s.north_site==0 and s.brass==22000.)
	assert(s.bridge_gears==[s.WINDMILL_CLUTCH,4,4] and s.precision_gear(2))
	settle()
	game.update_camera()
	game._process(2.)
	await capture("link")
	print("PASS: Dawn gear transfer, straight strokes, cancellation and stale seat")
	quit()

func camera_routes():
	var pose := Vector3(game.zoom,game.pitch,game.yaw)
	var d = game.dawn
	var count := 0
	for zoom in [23.,31.,39.,47.]:
		game.zoom = zoom
		for pitch in [.45,.72,.97,1.25]:
			game.pitch = pitch
			for bearing in 48:
				game.yaw = TAU*bearing/48
				game.update_camera()
				if not game.dawn_visible(): continue
				var tag: Rect2 = game.hud.dawn_label(game.sun_point(),game.dawn_target(),game.dawn_radius())
				game.linking_dawn = true
				game.hud.hits["dawn_gate"] = tag
				for reverse in [false,true]:
					d.pickup(game,reverse)
					var end: Vector2 = d.destination(game)
					var start: Vector2 = d.source(game)
					var panel := Rect2(d.origin,d.SIZE)
					assert(not panel.has_point(start) and not panel.has_point(end),str([zoom,pitch,bearing,reverse,start,end,tag,panel]))
					if tag.has_area():
						assert(not panel.intersects(tag),str([zoom,pitch,bearing,reverse,tag,panel]))
						trace(tag.get_center() if reverse else start,end if reverse else tag.get_center())
						assert(not d.slot and not d.bonus,str([zoom,pitch,bearing,reverse,tag,panel]))
					trace(start,end)
					assert(not d.slot and not d.bonus)
					for pair in [1,2]:
						var fork: Vector2 = d.center(pair)
						trace(start,fork)
						trace(fork,end)
						assert(d.slot==pair and not d.bonus and d.rack.has_area())
						assert(not d.rack.intersects(panel))
						for site in [3,4]:
							d.trace(game,start)
							trace(start,fork)
							var cog: Vector2 = d.socket_center(site)
							trace(fork,cog)
							trace(cog,end)
							assert(d.slot==pair and d.bonus==site)
						d.trace(game,start)
						count += 1
	game.linking_dawn = false
	game.hud.hits.erase("dawn_gate")
	game.zoom = pose.x
	game.pitch = pose.y
	game.yaw = pose.z
	game.update_camera()
	assert(count>1000)
	print("PASS: ",count," camera and gear combinations, direct and both bonus paths")

func trace(a: Vector2,b: Vector2):
	for i in range(1,25): game.dawn.trace(game,a.lerp(b,i/24.))
