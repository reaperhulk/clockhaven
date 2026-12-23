extends "res://tests/north_input.gd"
## Exchange tooling using the actual map controls, then check every
## cut against the physical press or table in both drive ratios.
const State = preload("res://kingdom.gd")

func point(i: int) -> Vector2:
	return map.tool_point(game,i).round()

func lead(p: Vector2):
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._input(motion)
	game.hud.mouse = p

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = preload("res://main.tscn").instantiate()
	game.benchmarking = true
	root.add_child(game)
	game.set_process(false)
	var s = game.state
	map = game.north
	s.muted = true
	s.levels = [3,2,3,1]
	s.projects = [3,3,4,4,4]
	s.couplings = [1,1,1,1,1]
	s.north.fill(3)
	s.north[9] = 0
	game.island.populate(s)
	map.enter(game)
	settle()
	if output:
		for i in range(3,9): s.north[i] = 0
		game._process(.1)
		for i in [1,2]:
			await capture("tune%d"%i)
			var area: Rect2 = game.hud.hits["tune_forge" if i==1 else "tune_mint"]
			pull(area.get_center(),area.get_center())
			settle()
			assert(map.detail and map.selected==i)
			assert(map.primer.active(game) if i==1 else map.polish.active(game))
			key(KEY_ESCAPE)
			settle()
		for i in range(3,9): s.north[i] = 3
	for press in N.PRESSES:
		var table: int = press+1
		assert(not N.cut_die(s,press))
		for j in N.valves(press): s.primed |= N.valve_bit(press,j)
		s.burnished[table] = (1<<N.PLAN[table][3])-2
		assert(not N.cut_die(s,table))
		s.burnished[table] |= 1
		assert(N.paired(s,press))
	# The first exchange is available before any of the outer workshops.
	for i in range(3,9): s.north[i] = 0
	game._process(.1)
	game.hud.mouse = point(1)
	await capture("first")
	assert(map.die_at(game,point(1))==1 and map.die_at(game,point(3))==-1)
	for i in range(3,9): s.north[i] = 3
	game._process(.1)
	game.hud.mouse = Vector2.ZERO
	await capture("idle")
	for press in N.PRESSES:
		for source in [press,press+1]:
			var target: int = map.die_partner(source)
			var start := point(source)
			var end := point(target)
			assert(map.die_at(game,start)==source and map.die_at(game,end)==target)
			var previous: Dictionary = s.die_orders.duplicate(true)
			pull(start,start.lerp(end,.5))
			assert(s.die_orders==previous)
			click(start,true,false)
			lead(end)
			lead(start)
			click(start,false,false)
			assert(not map.detail and s.die_orders==previous)
			click(start,true,false)
			assert(map.die_source==source,str([source,start,game.hud.target(start)]))
			lead(end)
			await capture("drag%d"%source)
			click(end,false,false)
			assert(s.die_orders[press].source==source)
			assert(not N.cut_die(s,target) and not N.tooled(s,target))
			var torque: float = s.stall_torque()
			var work = map.sites[source].works
			var entry: float = work.rotor_angle
			var paused = s.simulation_copy()
			paused.couplings[4] = 0
			paused.advance(120)
			assert(N.die_progress(paused,press)<1e-7)
			game._process(.35)
			key(KEY_2)
			var yield_before: float = s.yield_per_turn()
			if OS.get_environment("NORTH_SAVE_TEST")=="1":
				assert(s.save_game()==OK)
				var restored = State.new()
				restored.restore(0.)
				assert(absf(N.die_progress(restored,press)-N.die_progress(s,press))<.00001)
			var offline = s.simulation_copy()
			offline.advance_offline(60)
			var long = s.simulation_copy()
			long.advance(60.)
			var dt := 1./30
			var done := false
			for k in 1800:
				game._process(dt)
				var turns: float = absf(work.rotor_angle-entry)/TAU
				var fraction := minf(1.,turns/N.die_turns(source))
				assert(absf(fraction-N.die_progress(s,press))<.00001)
				if source==1 and k==50:
					game.hud.mouse = Vector2(100,330)
					await capture("cutting")
				if not N.tooled(s,target): continue
				assert(fraction>.99999)
				print(N.NAMES[source]," | ",N.die_turns(source)," revolutions | ",snappedf(.35+(k+1)*dt,.01)," s")
				done = true
				s.advance((1799-k)*dt)
				break
			assert(done)
			assert(is_equal_approx(s.brass,long.brass) and is_equal_approx(s.brass,offline.brass))
			assert(is_equal_approx(s.shafts[4],long.shafts[4]))
			assert(not N.cut_die(s,source))
			if source==press: assert(s.yield_per_turn()>yield_before and s.stall_torque()==torque)
			else: assert(s.stall_torque()==torque+2 and is_equal_approx(s.yield_per_turn(),yield_before))
			key(KEY_1)
			game._process(0.)
			if press in [1,5]:
				pull(end,end)
				settle()
				assert(map.detail and map.selected==target and not map.following)
				var machine = map.sites[target].works
				assert(machine.collars.size()==maxi(1,machine.banks.size()))
				for j in machine.collars.size():
					var seat: MeshInstance3D = machine.collars[j]
					assert(seat.visible and seat.get_parent()==(machine.rotor if machine.stations else machine.banks[j]))
				await capture("reward%d"%target)
				key(KEY_ESCAPE)
				settle()
				assert(not map.detail and not machine.collars[0].visible)
	game.hud.mouse = point(1)
	await capture("fitted")
	# All four cuts may run together while the Crown is under load.
	for press in N.PRESSES: assert(N.cut_die(s,press))
	assert(N.start(s,9))
	assert(not N.cut_die(s,1))
	var parallel = s.simulation_copy()
	parallel.advance_offline(60)
	for j in 600: s.advance(.1)
	assert(is_equal_approx(s.brass,parallel.brass))
	assert(is_equal_approx(s.shafts[4],parallel.shafts[4]))
	for press in N.PRESSES: assert(N.tooled(s,press+1))
	s.rewind()
	assert(s.die_orders.is_empty())
	print("PASS: tooling | 8 cuts, gear changes, interrupted drags, offline and rewind")
	quit()
