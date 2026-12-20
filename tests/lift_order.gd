extends "res://tests/industrial_route.gd"
const B = preload("res://ballast.gd")
const Lift = preload("res://tests/highlift.gd")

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
	var locked = s.simulation_copy()
	locked.couplings[4] = 0
	locked.governor = false
	for plan in B.dry_orders(locked,false).values(): assert(is_inf(plan.seconds))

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
	click(view.card(4).get_center(),true,false)
	move_to(view.target(game))
	await capture("order")
	click(Vector2(55,460),false,false)
	assert(not B.active(s))
	for k in [1,4,0,2,3]:
		if k==0:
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
	await capture("ordered")
	timer.continuity(s)
	pull(z,a)
	assert(b==original)
	key(KEY_F1)
	await capture("swap-help")
	check_controls("Highlift   [B]")
	await check_help()
	key(KEY_ESCAPE)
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
	assert(B.count(s)==33)
	var plans := B.dry_orders(s,true)
	var first: int = b.picks[0]
	click(view.card(first).get_center(),true,false)
	move_to(view.dispatch(game))
	await capture("forward")
	click(view.dispatch(game),false,false)
	assert(b.ahead==first)
	for step in 280:
		if B.count(s)>=35: break
		wait_for_drive(.5)
	assert(B.count(s)==35)
	assert(B.active(s) and b.queue==[first])
	for k in plans[first].order.slice(1): assert(B.assign(s,k))
	var time := timer.delivery_time(s.simulation_copy())
	assert(absf(time-plans[first].seconds)<1.5,str([time,plans[first]]))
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
