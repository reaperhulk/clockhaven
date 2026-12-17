extends "res://tests/crown_route.gd"

const Campaign = preload("res://tests/campaign.gd")
var industry_time := 0.
var crown := 0.

func prepare(s):
	var opening := Campaign.campaign(Campaign.DIRECT,5,false,s)
	assert(opening in range(840,1021))
	var pace := decision==1.
	for i in [0,1,3,2,4,5,6,7,8,9]:
		for stage in 3:
			s.advance(decision)
			industry_time += decision
			s.governor = pace and (s.north[3]==3 or s.north[4]==3)
			assert(N.start(s,i))
			for k in 1200:
				if pace and k%24==0: s.wind()
				s.advance(.25)
				industry_time += .25
				if s.north_site<0: break
			assert(s.north[i]==stage+1)
	crown = opening+industry_time
	print("Sun %.1f | Crown %.1f | brass %.0f"%[opening,crown,s.brass])

func move_to(p: Vector2):
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._input(motion)

func blank(table, j: int) -> Vector2:
	var center: Vector3 = game.island.ring_point(TAU*j/table.stations,table.radius*.72,.9985)
	return game.screen_point(table.rotor.to_global(center))

func fit(i: int):
	var s = game.state
	visit(map.tool_point(game,i))
	assert(map.selected==i and map.detail)
	var work = map.sites[i].works
	var dt := 1./30
	if i%2:
		for j in N.valves(i):
			wait_for_drive(decision)
			click(map.primer.pin(game,work),true,false)
			assert(map.primer.down)
			var p: Vector2
			for tick in 360:
				p = game.screen_point(work.valve_tip(j))
				move_to(p)
				wait_for_drive(dt)
				if tick>=10 and map.primer.ready(game,j): break
			click(p,false,false)
			assert(N.primed(s,i)==j+1)
	else:
		for station in work.stations:
			wait_for_drive(decision)
			var j := -1
			for tick in 540:
				for k in work.stations:
					if map.polish.hit(game,blank(work,k))==k:
						j = k
						break
				if j>=0: break
				wait_for_drive(dt)
			assert(j>=0)
			var p := blank(work,j)
			click(p,true,false)
			for tick in 90:
				p = blank(work,j)
				move_to(p)
				wait_for_drive(dt)
				if map.polish.slot<0: break
			click(p,false,false)
			assert(N.finished(s,i)==station+1,str([i,station,j]))
	map.frame(game,false)
	settle()
	wait_for_drive(.8)

func run():
	await route()
	var s = game.state
	map.frame(game,false)
	settle()
	for press in N.PRESSES:
		fit(press)
		fit(press+1)
		assert(N.paired(s,press))
		var source: int = press if press in [1,5] else press+1
		var target: int = map.die_partner(source)
		wait_for_drive(decision)
		pull(map.tool_point(game,source),map.tool_point(game,target))
		for tick in 600:
			if N.tooled(s,target): break
			wait_for_drive(.1)
		assert(N.can_route(s,target))
		wait_for_drive(decision)
		var poor = s.simulation_copy()
		poor.brass = 0.
		assert(not N.route_quadrant(poor,target))
		var p: Vector2 = map.tool_point(game,9)
		click(map.tool_point(game,target),true,false)
		move_to(p)
		await capture("route%d"%press)
		var funds: float = s.brass
		click(p,false,false)
		assert(s.quadrants.has(press) and funds-s.brass==N.QUADRANT_COST[N.PRESSES.find(press)])
		assert(not N.cut_die(s,target) and not N.route_quadrant(s,target))
		print("Pair ",press," at ",crown+elapsed," | brass ",s.brass)
		wait_for_drive(1.)
		check_order(s,press)
		await capture("pair%d"%press)
	visit(map.tool_point(game,9))
	var work = map.sites[9].works
	var fitted := 0
	for tick in 3000:
		if N.quadrant_progress(s,7)==1.: break
		wait_for_drive(.05)
		var index := N.ready_leaf(s,7)
		if index<0 or chart.next_pair(s)!=7: continue
		var p: Vector2 = chart.pin_point(game,7,index)
		var dock: Vector2 = chart.reader_point(game)
		if p.distance_to(dock)<52: continue
		if not fitted:
			click(p,true,false)
			click(p+Vector2(120,0),false,false)
			assert(N.ready_leaf(s,7)==index and chart.leaf_press<0)
			var late = s.simulation_copy()
			for k in 240:
				late.advance(.1)
				if N.ready_leaf(late,7)==index+1: break
			assert(N.ready_leaf(late,7)==index+1 and not N.seat_leaf(late,7,index))
		click(p,true,false)
		assert(chart.leaf_press==7)
		wait_for_drive(.35*decision)
		move_to(dock)
		if not fitted: await capture("fitting")
		click(dock,false,false)
		assert(chart.leaf_press==-1 and not N.seat_leaf(s,7,index))
		if is_equal_approx(N.quadrant_progress(s,7)*6,index+1.): fitted += 1
	assert(fitted>0)
	wait_for_drive(.1)
	for press in N.PRESSES:
		assert(N.tooled(s,press) and N.tooled(s,press+1))
	assert(work.leaves.size()==4)
	for leaf in work.leaves.values():
		assert(leaf.visible and leaf.get_parent()==work.rotor and leaf.get_meta("count")==6)
	print("Fitted ",fitted," by hand")
	await capture("crown")
	assert(absf(crown+elapsed-(1839. if decision==1. else 2348.))<30.)
	print("PASS: industrial route | %.2f seconds"%[crown+elapsed])
	quit()

func check_order(s, press: int):
	var copy = s.simulation_copy()
	copy.couplings[4] = 0
	var progress := N.quadrant_progress(copy,press)
	copy.advance(120.)
	assert(progress==N.quadrant_progress(copy,press))
	if OS.get_environment("NORTH_SAVE_TEST")=="1":
		assert(s.save_game()==OK)
		copy.restore(0.)
		assert(absf(N.quadrant_progress(copy,press)-progress)<.00001)
	copy = s.simulation_copy()
	var offline = s.simulation_copy()
	offline.advance_offline(180)
	for k in 360: copy.advance(.5)
	assert(is_equal_approx(copy.shafts[4],offline.shafts[4]))
	assert(is_equal_approx(copy.brass,offline.brass))
	assert(N.tooled(offline,press) and N.tooled(offline,press+1))
	offline.rewind()
	assert(offline.quadrants.is_empty())
