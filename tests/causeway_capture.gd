extends "res://tests/industrial_route.gd"
const C = preload("res://causeway.gd")

func run():
	if output: DirAccess.make_dir_recursive_absolute(output)
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,9)
	for item in ["road","weir"]: s.fleet.erase(item)
	assert(C.open(s) and not C.count(s))
	set_meta("chapter",[8,s,""])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	key(KEY_ESCAPE)
	settle()
	key(KEY_7)
	settle()
	var v = map.road
	var gauge = preload("res://tests/causeway.gd").new()
	var trade := 0
	var plans := 0
	var started := elapsed
	var estimate := 0.
	var arch_start := 0.
	var max_error := 0.
	for n in C.SIZE:
		settle()
		assert(v.inside and v.focus==n and C.bay(s)==n)
		var id := n*2
		if n<5:
			pull(v.card(1).get_center(),v.hub(game,id))
			assert(C.active(s))
			for tick in 170:
				wait_for_drive(.5)
				if C.stage(s): break
			assert(C.stage(s))
			pull(v.card(C.matching(n,1)).get_center(),v.hub(game,id+1))
		else:
			assert(C.active(s) and C.fitted(s)==id+2 and not C.stage(s))
		assert(C.planned(s)==-1)
		if n==5:
			await capture("raising")
			var auto = s.simulation_copy()
			assert(C.book(auto,6,1))
			auto.advance_offline(180.)
			assert(C.count(auto)==14 and C.planned(auto)<0)
		for tick in 170:
			if C.count(s)==id+1: break
			wait_for_drive(.5)
		assert(C.count(s)==id+1 and C.can_stamp(s))
		if not n: await capture("foil")
		pull(v.hub(game,id+1),v.die_point(game))
		assert(s.fleet.road.strikes[n]>0.)
		trade += 10-2*s.fleet.road.parts[id]
		for tick in 100:
			wait_for_drive(.25)
			if C.stroke(s,n)>=s.fleet.road.strikes[n]: break
		gauge.check(self,n)
		assert(v.bays[n].crown.visible)
		if not n:
			assert(not C.learned(s,5))
			await capture("teaching")
		var next := C.next_bay(s)
		var next_time := 0.
		if n in range(4,59):
			assert(next==n+1 and C.learned(s,next))
			var k := 2 if C.legal(s,next*2,2) else 1
			next_time = C.seconds(s,next*2,k)+C.seconds(s,next*2+1,k)
			assert(is_finite(next_time))
			var p: Vector2 = v.lift(k).get_center()
			var funds: float = s.brass
			var load := C.load_at(s)
			if n==4:
				var plain = s.simulation_copy()
				plain.fleet.road.strikes[0] = -1.
				assert(not C.book(plain,next,k))
				var poor = s.simulation_copy()
				poor.brass = 0.
				assert(not C.book(poor,next,k))
				pull(p,v.PLATE+Vector2.UP*110)
				assert(C.planned(s)==-1 and funds==s.brass)
				await capture("trained")
			click(p,true,false)
			move_to(v.PLATE)
			if n==4: await capture("plan")
			click(v.PLATE,false,false)
			assert(C.planned(s)==k and C.fitted(s)==id+2 and load==C.load_at(s))
			assert(is_equal_approx(funds-s.brass,C.cost(next,k)) and not C.book(s,next,k))
			plans += 1
			if n==4:
				await capture("booked")
				var button: Vector2 = v.CANCEL.get_center()
				pull(button,button)
				assert(is_equal_approx(s.brass,funds) and C.planned(s)==-1 and not C.cancel(s,next))
				pull(p,v.PLATE)
				assert(C.planned(s)==k)
				var copy = s.simulation_copy()
				if OS.get_environment("NORTH_SAVE_TEST")=="1":
					assert(s.save_game()==OK)
					copy = s.get_script().new()
					copy.restore(0.)
				var frozen := C.progress(copy)
				print("Reload | ",C.planned(copy)," | ",frozen," vs ",C.progress(s))
				assert(is_equal_approx(frozen,C.progress(s)))
				var link: int = copy.couplings[4]
				copy.couplings[4] = 0
				copy.advance_offline(300.)
				assert(C.planned(copy)==k and C.progress(copy)==frozen)
				copy.couplings[4] = link
				var stepped = copy.simulation_copy()
				copy.advance_offline(180.)
				for tick in 360: stepped.advance(.5)
				assert(C.count(copy)==id+4 and C.planned(copy)==-1)
				assert(stepped.fleet.road.parts==copy.fleet.road.parts and C.reward(copy)==C.reward(stepped))
				assert(is_equal_approx(copy.brass,stepped.brass))
		else: assert(next<0)
		for tick in 170:
			if C.count(s)==id+2: break
			wait_for_drive(.5)
		assert(C.count(s)==id+2 and C.reward(s)==trade)
		if estimate: max_error = maxf(max_error,absf(elapsed-arch_start-estimate))
		arch_start = elapsed
		estimate = next_time
	for i in C.SIZE: gauge.check(self,i)
	await capture("complete")
	assert(max_error<1.) # The test polls each handoff at half-second intervals.
	print("Largest arch estimate error ",max_error," s")
	visit(v.WEIR.get_center())
	assert(map.weir.inside)
	assert(plans==55 and not C.active(s) and s.Weir.open(s))
	print("PASS: Plate orders | ",plans," planned | ",trade," trade | ",elapsed-started," s")
	report_captures()
	for player in game.sounds: player.stop()
	game.queue_free()
	await process_frame
	await create_timer(.35).timeout
	await process_frame
	quit()
