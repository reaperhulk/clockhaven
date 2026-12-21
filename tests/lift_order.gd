extends "res://tests/industrial_route.gd"
const B = preload("res://ballast.gd")
const Lift = preload("res://tests/highlift.gd")

func check_drives(s):
	var stalls := 0
	var cases := 0
	for governor in [true,false]:
		for slot in [1,2]:
			for pair in 4:
				for carrier in 5:
					var test = s.simulation_copy()
					test.governor = governor
					test.fleet.hive.shift = pair==3
					if pair<3: test.Honey.shift(test,pair)
					test.couplings[4] = slot
					var predicted := B.starting_drive(test,B.bay(test),0,carrier)
					assert(B.assign(test,carrier))
					var actual: Vector3 = test.Honey.forecast(test,test.Honey.gear(test))
					assert(predicted.is_equal_approx(actual),str([predicted,actual,governor,slot,pair,carrier]))
					if actual.z==0.: stalls += 1
					cases += 1
	assert(cases==80 and stalls>0)
	print("Highlift starts | %d forecasts | %d stalls"%[cases,stalls])

# Test the actual reduction button from a stopped, overloaded drive.
func stall_recovery():
	var saved = game.state
	var s = saved.simulation_copy()
	var view = map.highlift
	game.state = s
	s.governor = false
	s.fleet.hive.shift = false
	s.Honey.shift(s,2)
	s.couplings[4] = 2
	s.speed = 0.
	var v := B.starting_drive(s,B.bay(s),0,0)
	assert(v.x>v.y and v.z==0.)
	pull(view.card(0).get_center(),view.target(game))
	assert(B.active(s))
	game._process(.5)
	assert(B.arc(s)==0. and B.rpm(s)==0.)
	assert(B.next_action(s)=="Restart drive")
	assert(game.survey.goal(s,25,-1)[0].contains("reduction"))
	Lift.new().check_hands(self)
	await capture("stalled")
	var button: Vector2 = view.card(5).get_center()
	pull(button,button)
	assert(s.couplings[4]==1 and s.Honey.gear(s)==0)
	game._process(1.)
	assert(B.arc(s)>0. and B.rpm(s)>0.)
	Lift.new().check_hands(self)
	await capture("restart")
	print("Highlift recovery | %.1f / %.1f N·m | %.2f rpm after shift"%[v.x,v.y,B.rpm(s)])
	game.state = saved
	game._process(0.)

func check_orders(s):
	var plans := B.dry_orders(s,false)
	assert(plans.size()==5)
	var peak := 0.
	var timer := Lift.new()
	for k in 5:
		var trial = s.simulation_copy()
		var plan: Dictionary = plans[k]
		assert(plan.order.size()==5 and plan.order[0]==k)
		for carrier in plan.order: assert(B.assign(trial,carrier))
		var seconds := timer.delivery_time(trial)
		print("First ",k," plan ",plan.order," estimated ",plan.seconds," measured ",seconds)
		peak = maxf(peak,absf(seconds-plan.seconds))
	print("Dry tower peak error ",peak)
	assert(peak<.25)
	assert(plans[2].seconds<plans[4].seconds-4.)
	var wet := B.orders(s,false)
	var error := 0.
	for k in 5:
		var trial = s.simulation_copy()
		var plan: Dictionary = wet[k]
		assert(plan.seconds<plans[k].seconds and plan.order[0]==k)
		for carrier in plan.order:
			assert(B.assign(trial,carrier))
			if plan.water & (1<<carrier):
				if carrier==k: assert(B.fill(trial))
				else: assert(B.toggle_charge(trial,carrier))
		assert(B.free_water(trial)==0)
		var seconds := timer.delivery_time(trial)
		error = maxf(error,absf(seconds-plan.seconds))
	print("Wet tower peak error ",error)
	assert(error<.25)
	var locked = s.simulation_copy()
	locked.couplings[4] = 0
	locked.governor = false
	assert(s.North.forecast(locked,0)==Vector2.ZERO)
	for plan in B.dry_orders(locked,false).values(): assert(is_inf(plan.seconds))
	for plan in B.orders(locked,false).values(): assert(is_inf(plan.seconds))

# Compare the steady preview to the actual governor, clutches and ports.
func measure(s,k: int) -> Vector2:
	var sim = s.simulation_copy()
	var done := B.count(sim)
	var pair := 0.
	var delivery := 0.
	if k>=0: assert(sim.Cross.fit(sim,k))
	for i in range(1,1201):
		sim.advance(.1)
		if not delivery and B.count(sim)>done: delivery = i*.1
		if not pair and not sim.Cross.active(sim): pair = i*.1
		if delivery and pair: return Vector2(pair,delivery)
	assert(false,"Shared lift stalled")
	return Vector2.ZERO

# Use the real stop events for all queued lifts, including a roof dispatch.
func elapsed_both(s,k: int,parallel: bool) -> float:
	var sim = s.simulation_copy()
	var started := false
	for tick in 1800:
		if not started and (parallel or not B.active(sim)):
			assert(sim.Cross.fit(sim,k))
			started = true
		if started and not B.active(sim) and not sim.Cross.active(sim): return tick*.1
		sim.advance(.1)
	assert(false,"Queue stalled")
	return INF

func compare_shared(s):
	var alone := measure(s,-1).y
	var spans := B.freight_spans(s)
	var rates := {}
	for k in 3:
		assert(s.Cross.legal(s,k))
		var estimate: Vector4 = s.Cross.overlap(s,k,spans,rates)
		var actual := measure(s,k)
		var saved := elapsed_both(s,k,false)-elapsed_both(s,k,true)
		assert(absf(estimate.w-saved)<.35)
		print("Overlap gain | ",k," | predicted ",estimate.w," | measured ",saved)
		print("Pair ",k," predicted ",estimate," actual ",actual," solo ",alone)
		assert(absf(estimate.x-actual.x)<.5 and absf(estimate.y-actual.y)<.5 and absf(estimate.z-alone)<.5)

# Independently play every ratio-neutral route on tower seven.
func compare_routes(s):
	var plans: Dictionary = s.Cross.plans(s,B.freight_spans(s),{})
	var tested := 0
	var worst := 0.
	for first in 3:
		var best := INF
		var selected := INF
		for second in 3:
			var last := 3-first-second
			if last not in range(3): continue
			var trial = s.simulation_copy()
			var elapsed := 0.
			var order := [first,second,last]
			for k in order:
				assert(trial.Cross.fit(trial,k))
				for tick in 1800:
					trial.advance(.1)
					elapsed += .1
					if not trial.Cross.active(trial): break
				assert(not trial.Cross.active(trial))
			if plans[first].order==order:
				selected = elapsed
				var cost := 0
				for k in order: cost += trial.Cross.PRICE[k]
				assert(cost==plans[first].price)
			best = minf(best,elapsed)
			tested += 1
		worst = maxf(worst,absf(selected-plans[first].seconds))
		assert(selected-best<.5)
	assert(tested==7 and worst<.6)
	print("Crossdrive routes ",tested," | worst forecast error ",worst)

func shared_lift(s):
	var trial = s.simulation_copy()
	assert(B.fill(trial))
	trial.advance(.2)
	compare_routes(trial)
	compare_shared(trial)
	# Finish the pair after the next carrier takes up a reserved charge.
	assert(B.toggle_charge(trial,2) and B.toggle_charge(trial,0))
	for i in 500:
		if B.count(trial)==31 and B.arc(trial)/TAU>=B.turns(6,1)-.15: break
		trial.advance(.1)
	assert(B.count(trial)==31)
	compare_shared(trial)
	assert(trial.Cross.fit(trial,0))
	trial.advance(4.)
	assert(trial.Cross.active(trial) and B.count(trial)==32)
	var eta: Vector4 = trial.Cross.overlap(trial,0,B.freight_spans(trial),{})
	var measured := measure(trial,-1)
	assert(absf(eta.x-measured.x)<.5 and absf(eta.y-measured.y)<.5)
	trial.couplings[4] = 0
	var locked: Vector4 = trial.Cross.overlap(trial,0,B.freight_spans(trial),{})
	assert(is_inf(locked.x) and is_inf(locked.y) and locked.w==-INF)
	key(KEY_F)
	settle()
	var view = map.junction
	assert(view.inside)
	click(view.card(2).get_center(),true,false)
	move_to(view.hub(game))
	await capture("shared-drive")
	click(Vector2(60,320),false,false)
	assert(not s.Cross.active(s))
	key(KEY_B)
	settle()

func run():
	if output: assert(DirAccess.make_dir_recursive_absolute(output)==OK)
	game = load("res://main.tscn").instantiate()
	var s = game.chapters.load_start(game.survey,7)
	assert(B.open(s) and not B.count(s))
	for n in 6:
		for k in 5:
			assert(B.assign(s,k))
			s.advance_offline(90.)
	assert(B.count(s)==30)
	check_drives(s)
	check_orders(s)
	var baseline := compare(s,false)
	var revised := compare(s,true)
	assert(revised.x<baseline.x and revised.y<baseline.y and revised.z>0)
	set_meta("chapter",[7,s,""])
	set_meta("playtest",true)
	root.add_child(game)
	game.set_process(false)
	map = game.north
	settle()
	var view = map.highlift
	assert(view.inside)
	await stall_recovery()
	assert(B.next_action(s)=="Start tower")
	assert(game.survey.recommended(s,game.survey.access(s))==25)
	await capture("start-tower")
	click(view.card(4).get_center(),true,false)
	move_to(view.target(game))
	await capture("order")
	click(Vector2(55,460),false,false)
	assert(not B.active(s))
	for k in [1,4,0,2,3]:
		if k==0:
			assert(B.next_action(s)=="Stage ore")
			assert(game.survey.recommended(s,game.survey.access(s))==25)
			game._process(.05)
			game.hud.mouse = view.card(k).get_center()
			await capture("remaining")
			game.hud.mouse = Vector2.ZERO
			var remaining := B.dry_orders(s,false)
			assert(remaining.size()==3 and not remaining.has(1) and not remaining.has(4))
			assert(remaining[0].order.size()==3 and remaining[0].order[0]==0)
			var partial = s.simulation_copy()
			var timer := Lift.new()
			var queued := timer.delivery_time(s.simulation_copy())
			for k2 in remaining[0].order: assert(B.assign(partial,k2))
			assert(absf(timer.delivery_time(partial)-queued-remaining[0].seconds)<.25)
		pull(view.card(k).get_center(),view.target(game))
	var b: Dictionary = s.fleet.ballast
	assert(b.queue==[1,4,0,2,3])
	assert(B.toggle_charge(s,3))
	# The 15 N·m carrier would leave exactly 9 N·m before water.
	assert(not B.swap(s,4,1) and B.booked(s,3))
	assert(B.toggle_charge(s,3) and B.toggle_charge(s,2))
	assert(B.dry_rpm(s)<B.filled_rpm(s))
	var original := b.duplicate(true)
	var cost: float = s.brass
	var angle := B.arc(s)
	assert(not B.swap(s,0,1) and not B.swap(s,1,5) and not B.swap(s,-1,2))
	var timer := Lift.new()
	var before := timer.delivery_time(s.simulation_copy())
	var best := 0.
	var src := -1
	var dst := -1
	for i in range(1,5):
		for j in range(i+1,5):
			var times := B.swap_times(s,i,j)
			var copy = s.simulation_copy()
			assert(B.swap(copy,i,j))
			var saved := before-timer.delivery_time(copy)
			print(i," to ",j," forecast ",times.x-times.y," measured ",saved)
			assert(absf(times.x-times.y-saved)<.2)
			if saved>best:
				best = saved
				src = i
				dst = j
	assert(best>16. and src==2 and dst==3)
	var a: Vector2 = view.freight(src).get_center()
	var z: Vector2 = view.freight(dst).get_center()
	pull(a,view.freight(0).get_center())
	pull(a,Vector2(755,205))
	assert(b==original)
	click(a,true,false)
	move_to(z)
	assert(view.held==40+src)
	await capture("swap")
	click(z,false,false)
	assert(b.queue[src]==original.queue[dst] and b.queue[dst]==original.queue[src])
	assert(B.booked(s,2) and B.free_water(s)==1 and b.load==original.load)
	assert(s.brass==cost and B.arc(s)==angle)
	view.sync(map,s)
	assert(game.survey.recommended(s,game.survey.access(s))==26)
	assert(game.survey.goal(s,26,-1)[0].contains("bearing"))
	await capture("ordered")
	assert(view.waiting.size()==4)
	for i in 4:
		var piece: MeshInstance3D = view.waiting[i]
		assert(piece.visible and piece.mesh==view.loads[b.queue[i+1]])
		var box: AABB = piece.transform*piece.mesh.get_aabb()
		assert(is_equal_approx(box.position.y,view.center(map,6).y+view.shelf(i)))
		assert(box.size.x<2*view.POST-view.WIDTH and box.size.y<view.SLOT-.134)
		for tray in view.bays[6].trays:
			var moving: AABB = tray.transform*tray.mesh.get_aabb()
			assert(absf(moving.get_center().x-box.get_center().x)>box.size.x*.5+.58)
	# The posts pass through gear height. Check all three pitch centers
	# against the nearest edge of each post, including tooth addendum.
	for offset in [view.DOCK,3.2-view.DOCK]:
		var gap: Vector2 = Vector2(1.6-view.POST,offset)-Vector2.ONE*view.WIDTH*.5
		assert(gap.length()>1.70)
	timer.continuity(s)
	var lower: Vector2 = view.pallet(game,2)
	var upper: Vector2 = view.pallet(game,1)
	assert(view.rack_slot(game,lower)==3 and view.rack_slot(game,upper)==2)
	pull(upper,upper)
	assert(not B.booked(s,2))
	pull(view.valve(game),upper)
	assert(B.booked(s,2))
	click(upper,true,false)
	move_to(lower)
	await capture("rack-swap")
	click(lower,false,false)
	assert(b==original)
	pull(lower,upper)
	assert(b.queue[src]==original.queue[dst])
	pull(z,a)
	assert(b==original)
	key(KEY_F1)
	await capture("swap-help")
	check_controls("Highlift   [B]")
	await check_help()
	key(KEY_ESCAPE)
	await shared_lift(s)
	click(a,true,false)
	while B.count(s)==30: wait_for_drive(.25)
	var staged: Array = b.queue.duplicate()
	click(z,false,false)
	assert(b.queue==staged)
	var seen_cargo := false
	for step in 280:
		if B.count(s)>=33: break
		wait_for_drive(.5)
		var k: int = b.queue[0]
		assert(view.cargo.visible==(k!=0))
		if k:
			assert(view.cargo.mesh==view.loads[k])
			assert(view.cargo.position==view.bays[6].trays[1].position)
			if k==4 and B.arc(s)/TAU>1.5 and not seen_cargo:
				await capture("cargo")
				seen_cargo = true
	assert(seen_cargo)
	assert(B.count(s)==33 and B.next_action(s)=="Send ahead")
	var plans := B.dry_orders(s,true)
	var first: int = b.picks[0]
	click(view.card(first).get_center(),true,false)
	move_to(view.dispatch(game))
	await capture("forward")
	click(view.dispatch(game),false,false)
	assert(b.ahead==first)
	var late = s.simulation_copy()
	for i in 500:
		if B.count(late)==34 and B.arc(late)/TAU>=B.turns(6,4)-.2: break
		late.advance(.25)
	assert(B.count(late)==34)
	compare_shared(late)
	for step in 280:
		if B.count(s)>=35: break
		wait_for_drive(.5)
	assert(B.count(s)==35)
	assert(B.active(s) and b.queue==[first])
	for k in plans[first].order.slice(1): assert(B.assign(s,k))
	var time := timer.delivery_time(s.simulation_copy())
	assert(absf(time-plans[first].seconds)<1.5,str([time,plans[first]]))
	key(KEY_F)
	settle()
	var cross = map.junction
	pull(cross.card(1).get_center(),cross.hub(game))
	wait_for_drive(4.)
	assert(s.Cross.active(s) and B.active(s))
	await capture("shared-running")
	assert(cross.link_label(s).contains("Seating"))
	pull(cross.BACK.get_center(),cross.BACK.get_center())
	settle()
	assert(view.inside)
	assert(game.survey.goal(s,26,-1)[0].contains("Fitting"))
	await capture("other-side")
	pull(cross.LINK.get_center(),cross.LINK.get_center())
	settle()
	assert(cross.inside)
	report_captures()
	for player in game.sounds: player.stop()
	game.free()
	await process_frame
	await create_timer(.35).timeout
	print("PASS: Highlift swaps | best saving ",best)
	quit()

# Render just the controls for adjacent workshops, without building each
# 3D district or advancing any of the machines in this chapter save.
class Help extends "res://hud.gd":
	func _draw():
		controls_menu()

	func label(x,y,s,px,color=WHITE,serif=false,width=-1):
		var font: Font = TITLE if serif else ThemeDB.fallback_font
		var limit: int = width if width>0 else (174 if x in [155,670] and px==16 else 272)
		var length := font.get_string_size(str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		assert(length<=limit,str([s,length,limit]))
		super.label(x,y,s,px,color,serif,width)

func check_help():
	if not output: return
	var help := Help.new()
	help.game = game
	root.add_child(help)
	game.hud.hide()
	map.highlift.inside = false
	for view in [map.gale,map.fjord,map.sunpress,map.ridge,map.foundry,map.opal,map.loom,map.dial,map.rain,map.highlift,map.junction,map.span]:
		view.inside = true
		help.queue_redraw()
		await RenderingServer.frame_post_draw
		var boxes := help.control_bounds
		assert(boxes.has("Reading the drive") and boxes.size()==4,str(boxes))
		for title in boxes:
			assert(boxes[title].end.y<help.CONTROL_FOOTER)
			for other in boxes:
				if other!=title: assert(not boxes[title].intersects(boxes[other]),str(boxes))
		view.inside = false
	map.highlift.inside = true
	game.hud.show()
	help.free()

# Match the exploratory order, with four seconds between dispatches.
# Stay at the tower. Isolate swapping from water and parallel gear fitting.
func compare(state,sort_loads: bool) -> Vector3:
	var s = state.simulation_copy()
	var elapsed_s := 0.
	var last_input := 0.
	var longest := 0.
	var changes := 0
	for n in range(6,B.SIZE):
		for k in [4,3,2,1,0]:
			s.advance(4.)
			elapsed_s += 4.
			assert(B.assign(s,k))
			longest = maxf(longest,elapsed_s-last_input)
			last_input = elapsed_s
		for tick in 480:
			if B.count(s)==(n+1)*5: break
			s.advance(.5)
			elapsed_s += .5
			if not sort_loads or elapsed_s-last_input<12. or s.fleet.ballast.queue.size()<3 or tick%8!=7: continue
			var best := 1.
			var pair := Vector2i(-1,-1)
			for i in range(B.count(s)%5+1,4):
				for j in range(i+1,5):
					var times := B.swap_times(s,i,j)
					if times.x-times.y>best:
						pair = Vector2i(i,j)
						best = times.x-times.y
			if pair.x<0: continue
			assert(B.swap(s,pair.x,pair.y))
			changes += 1
			longest = maxf(longest,elapsed_s-last_input)
			last_input = elapsed_s
		assert(B.count(s)==(n+1)*5)
	longest = maxf(longest,elapsed_s-last_input)
	print("Highlift 7–36 | swaps ",changes," | seconds ",elapsed_s," | longest gap ",longest)
	return Vector3(elapsed_s,longest,changes)
