extends "res://tests/charter.gd"
const L = preload("res://crown_line.gd")
const Policy = preload("res://tests/line_model.gd")

func mesh(a,b,t: int):
	var v: Vector3 = b.position-a.position
	var bearing := atan2(v.x,v.z)
	var miss: float = (bearing-a.rotation.y)*t+(bearing+PI-b.rotation.y)*(68-t)
	assert(absf(angle_difference(miss,PI))<.001,str([v,t,miss]))
	assert(absf(v.length()-3.4)<.0001)

func check(v,s,n: int):
	var line = v.line
	var b: Dictionary = line.bays[n]
	var last = line.lead[line.takeoff(n)-1] if n in line.STREETS else line.bays[n-1].gears.back()
	mesh(last,b.gears[0],34)
	mesh(b.gears[0],b.gears[1],34)
	var input = b.gears[1]
	for j in b.pairs.size():
		var pair: Array = b.pairs[j]
		var id: int = 3*n+j
		var k: int = s.fleet.line.parts[id] if id<L.count(s) else s.fleet.line.k
		if line.tuning==n: k = line.draft[j]
		assert(absf(angle_difference(input.rotation.y,pair[0].rotation.y))<.0002)
		mesh(pair[0],pair[1],L.TEETH[k])
		input = pair[1]

func live_refit(g,v,s):
	var d = v.line
	assert(L.missed(s,0) and L.site(s)==1 and L.stage(s)==1)
	var parts := L.installed(s,0)
	var load := L.load_at(s)
	var end := L.limit(s)
	var tile: Vector2 = d.plate(L.target(1)-L.next_power(s)+1).get_center()
	gesture(g,tile,d.socket(v,g))
	assert(L.queued(s))
	g._process(2.)
	await shot("line-working")
	press(g,d.REFIT.get_center())
	settle(g)
	g.update_camera()
	assert(d.tuning==0 and d.return_to_lift)
	gesture(g,d.marker(v,g,0,false),d.marker(v,g,2,false))
	settle(g)
	g.update_camera()
	assert(L.installed(s,0)==parts and L.gallery(d.draft)==0)
	assert(L.load_at(s)==load and L.limit(s)==end and L.queued(s))
	await shot("line-parallel")
	var key := InputEventKey.new()
	key.keycode = KEY_V
	key.pressed = true
	g._input(key)
	settle(g)
	g.update_camera()
	assert(d.tuning<0 and not d.wide and L.installed(s,0)==parts and L.queued(s))
	press(g,d.VIEW.get_center())
	settle(g)
	g.update_camera()
	press(g,d.marker(v,g,0,true))
	settle(g)
	g.update_camera()
	assert(d.tuning==0 and d.draft==parts)
	gesture(g,d.marker(v,g,0,false),d.marker(v,g,2,false))
	settle(g)
	# A queued beacon can engage between press and release. Keep the
	# draft, grip and camera even as the adjacent deck becomes available.
	var a: Vector2 = d.marker(v,g,1,false)
	var b: Vector2 = d.marker(v,g,2,false)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = a
	g._input(down)
	assert(d.held==6,str([a,b,d.held,v.held]))
	for step in 90:
		if L.count(s)!=4: break
		g._process(.5)
	assert(L.count(s)==5 and L.active(s) and not L.queued(s))
	settle(g)
	g.update_camera()
	assert(b.distance_to(d.marker(v,g,2,false))<.01 and d.tuning==0)
	assert(d.held==6,str([d.held,v.held]))
	down.pressed = false
	down.position = b
	g._input(down)
	settle(g)
	g.update_camera()
	assert(L.gallery(d.draft)==L.seal(0))
	var limit := L.limit(s)
	var reward := L.reward(s)
	var progress := L.progress(s)
	press(g,d.plate(1).get_center())
	settle(g)
	g.update_camera()
	assert(L.progress(s)>progress and L.limit(s)==limit and L.reward(s)==reward+60)
	assert(not d.wide and d.tuning<0 and d.bays[0].badge.visible)
	check(v,s,0)
	check(v,s,1)
	await shot("line-return")

func pull_ring(g,d,point: Vector2,k: int):
	var press_event := InputEventMouseButton.new()
	press_event.button_index = MOUSE_BUTTON_LEFT
	press_event.position = point
	press_event.pressed = true
	g._input(press_event)
	assert(d.held==d.SHAFT)
	var drag := InputEventMouseMotion.new()
	drag.relative = d.DIRECTIONS[k]*108.
	drag.position = point+drag.relative
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	g._input(drag)
	g.hud.queue_redraw()
	await shot("line-pull")
	press_event.position = drag.position
	press_event.pressed = false
	g._input(press_event)

func tune_next(g,v,s):
	var d = v.line
	var funds: float = s.brass
	var original := L.installed(s,2)
	var load := L.load_at(s)
	var end := L.limit(s)
	press(g,d.plate(2).get_center())
	settle(g)
	g.update_camera()
	assert(d.planning==6 and d.tuning==2 and d.draft==original)
	g._process(3.)
	await shot("line-desk")
	var a: Vector2 = d.marker(v,g,0,false)
	var b: Vector2 = d.marker(v,g,1,false)
	gesture(g,b,d.marker(v,g,2,false))
	assert(d.draft==original)
	gesture(g,b,a)
	settle(g)
	assert(d.draft==[1,0,1] and L.installed(s,2)==original)
	assert(L.limit(s)==end and L.load_at(s)==load)
	g._process(3.)
	check(v,s,2)
	await shot("line-faster")
	press(g,d.plate(0).get_center())
	assert(d.draft==original)
	press(g,b)
	press(g,a)
	assert(d.draft==[1,0,1])
	press(g,d.plate(1).get_center())
	settle(g)
	g.update_camera()
	assert(L.booked(s) and L.reserved(s)==5)
	assert(L.installed(s,2)==original and d.tuning<0)
	check(v,s,2)
	await shot("line-booked")
	var paid: float = s.brass
	press(g,d.plate(2).get_center())
	assert(is_equal_approx(s.brass,paid+3*L.COST) and L.reserved(s)==2)
	assert(s.brass>=funds and not L.booked(s))

func late_order(g,v,s):
	var d = v.line
	var earned := L.reward(s)
	var before := L.installed(s,5)
	assert(before==[0,1,1] and L.next_order(s)==5)
	press(g,d.ORDERS.get_center())
	settle(g)
	g.update_camera()
	assert(d.servicing() and d.tuning==5)
	await shot("line-late")
	gesture(g,d.marker(v,g,1,false),d.marker(v,g,0,false))
	settle(g)
	check(v,s,5)
	press(g,d.plate(1).get_center())
	assert(L.maintenance(s)<0 and L.installed(s,5)==before)
	g.hud.queue_redraw()
	await shot("line-late-overload")
	press(g,d.plate(0).get_center())
	var funds: float = s.brass
	press(g,d.plate(1).get_center())
	assert(L.maintenance(s)==5 and s.brass==funds)
	g._process(17.)
	assert(L.reward(s)==earned and L.maintenance_progress(s)>.4)
	var b: Dictionary = d.bays[5]
	var pose: Transform3D = b.bell.get_instance_transform(b.instance)
	assert(absf(pose.basis.y.length()-L.maintenance_progress(s))<.0001)
	await shot("line-late-lift")
	press(g,d.VIEW.get_center())
	settle(g)
	g.update_camera()
	assert(d.tuning<0 and not d.wide)
	await shot("line-late-return")
	press(g,d.ORDERS.get_center())
	settle(g)
	g.update_camera()
	assert(d.tuning==5 and L.maintenance(s)==5)
	g._process(60.)
	assert(L.reward(s)==earned+80 and L.count(s)==126 and L.stars(s)==42 and not L.busy(s))
	await shot("line-late-seated")
	press(g,d.ORDERS.get_center())
	settle(g)
	g.update_camera()
	assert(d.servicing() and d.tuning==6)
	press(g,d.VIEW.get_center())
	settle(g)
	g.update_camera()
	assert(d.tuning<0 and not L.bell(s,6))

func run():
	var g = load("res://main.tscn").instantiate()
	var s = g.chapters.load_start(g.survey,19)
	set_meta("chapter",[19,s])
	set_meta("playtest",true)
	root.add_child(g)
	g.set_process(false)
	var v = g.north.sunline
	var d = v.line
	settle(g)
	g.update_camera()
	assert(v.close==-13)
	await shot("line-start")
	press(g,d.BACK.get_center())
	settle(g)
	assert(v.close==-10 and v.wire.post.bells.opened)
	await shot("line-entry")
	press(g,d.ENTRY.get_center())
	settle(g)
	g.update_camera()
	assert(v.close==-13)
	press(g,d.VIEW.get_center())
	settle(g)
	var end: Vector2 = g.screen_point(v.root.to_global(d.axis(v,d.STREETS[1]-1,0)))
	assert(Rect2(70,125,1140,523).has_point(end),str(end))
	await shot("line-origin")
	press(g,d.VIEW.get_center())
	settle(g)
	g.update_camera()
	var peak := 0.
	var all_bells
	for i in 126:
		var k := Policy.choice(s,i>=3)
		var socket: Vector2 = d.socket(v,g)
		assert(Rect2(60,205,1160,357).has_point(socket),str([i,socket]))
		var tile: Vector2 = d.plate(k).get_center()
		if i==15:
			var funds: float = s.brass
			all_bells = s.simulation_copy()
			assert(L.pattern(s)==2)
			await shot("line-plan")
			press(g,d.ORDER.get_center())
			settle(g)
			g.update_camera()
			assert(d.planning==5 and d.bell_order and not L.active(s))
			await shot("line-order")
			press(g,d.VIEW.get_center())
			settle(g)
			g.update_camera()
			assert(not d.wide and d.tuning<0 and not L.bell(s,5))
			socket = d.socket(v,g)
			funds = s.brass
			press(g,d.PLAN.get_center())
			assert(d.selected==d.COPY and s.brass==funds)
			g.hud.queue_redraw()
			await shot("line-preview")
			press(g,socket)
			assert(L.reserved(s)==2 and s.brass==funds-3*L.COST)
			g._process(.05)
			await shot("line-copied")
			await tune_next(g,v,s)
			press(g,d.plate(1).get_center())
			assert(not L.queued(s) and L.active(s))
		elif i==18:
			gesture(g,d.PLAN.get_center(),socket)
			assert(L.reserved(s)==2)
		elif i==19:
			assert(L.reserved(s)==1)
			press(g,d.plate(2).get_center())
			settle(g)
			g.update_camera()
			assert(d.tuning==4 and d.planning==7)
			gesture(g,d.marker(v,g,1,false),d.marker(v,g,0,false))
			settle(g)
			assert(d.draft==[2,1,0])
			await shot("line-second-plan")
			var funds: float = s.brass
			press(g,d.PLAN.get_center())
			assert(d.bell_order)
			press(g,d.plate(1).get_center())
			assert(s.brass==funds and d.planning==7 and not L.booked(s))
			g.hud.queue_redraw()
			await shot("line-overload")
			gesture(g,d.marker(v,g,0,false),d.marker(v,g,1,false))
			settle(g)
			assert(d.draft==[1,2,0])
			await shot("line-hoist")
			press(g,d.plate(1).get_center())
			settle(g)
			g.update_camera()
			assert(L.booked(s) and L.reserved(s)==4)
		elif i in range(20,24):
			assert(L.reserved(s)==23-i)
		elif i==0:
			var funds: float = s.brass
			var direct: Vector2 = d.plate(1).get_center()
			press(g,direct)
			assert(d.selected==1)
			g.hud.queue_redraw()
			await shot("line-seal")
			press(g,direct)
			assert(d.selected==-1)
			gesture(g,tile,socket+Vector2.UP*100.)
			assert(d.selected==-1)
			press(g,socket)
			gesture(g,socket,socket+Vector2.UP*95.)
			gesture(g,socket,socket+Vector2.RIGHT*240.)
			assert(not L.active(s) and s.brass==funds)
			await pull_ring(g,d,socket,k)
			assert(s.brass==funds-L.COST)
		elif i==1:
			press(g,tile)
			assert(d.selected==k and not L.active(s))
			press(g,socket)
		elif i==2:
			assert(d.only_pair(s)==k)
			press(g,socket)
		elif i>=6 and i%2==0:
			gesture(g,socket,socket+d.DIRECTIONS[k]*104.)
		elif i!=5: gesture(g,tile,socket)
		assert(s.fleet.line.k==k)
		assert(L.active(s),str([i,socket,d.notice]))
		g._process(.05)
		var bay: Dictionary = d.bays[i/3]
		if i<3:
			for f in 90:
				var travel: float = s.Honey.travel(s)
				var angle: float = bay.pairs.back()[1].rotation.y
				g._process(1./30.)
				check(v,s,0)
				check(v,s,1)
				var neighbour: Dictionary = d.bays[1]
				var fold := clampf(2.-i-L.progress(s),0.,1.)
				var expected := -PI*.5*smoothstep(0.,1.,fold)
				assert(absf(neighbour.deck.rotation.z-expected)<.00001)
				assert((neighbour.deck.transform*neighbour.hinge).distance_to(neighbour.hinge)<.0002)
				var turns: float = absf(s.Honey.travel(s)-travel)*s.Rime.ratio(s)*L.ratio(s,k)
				var moved := absf(angle_difference(angle,bay.pairs.back()[1].rotation.y))
				peak = maxf(peak,absf(turns-moved))
			await shot("line-pair"+str(i))
			if i==0:
				var aim: Vector2 = d.socket(v,g)
				var funds: float = s.brass
				gesture(g,aim,aim+Vector2.RIGHT*110.)
				assert(not L.queued(s) and s.brass==funds)
				gesture(g,aim,aim+Vector2.DOWN*110.)
				assert(L.queued(s))
				await shot("line-queue")
				press(g,d.plate(1).get_center())
				assert(not L.queued(s))
			if i==1:
				var deck: Node3D = d.bays[1].deck
				var pose := deck.transform
				var slot: int = s.couplings[4]
				s.couplings[4] = 0
				g._process(1.)
				assert(deck.transform==pose)
				s.couplings[4] = slot
			if i==2:
				settle(g)
				g.update_camera()
				var aim: Vector2 = d.socket(v,g)
				var funds: float = s.brass
				gesture(g,d.plate(2).get_center(),aim)
				assert(L.queued(s) and s.brass==funds-L.COST)
				assert(d.bays[1].pairs.is_empty())
				press(g,d.plate(1).get_center())
				assert(s.brass==funds and not L.queued(s))
		if i==14:
			settle(g)
			g.update_camera()
			press(g,d.route_point(v,g))
			settle(g)
			g.update_camera()
			assert(d.scouting)
			var funds: float = s.brass
			gesture(g,d.PLAN.get_center(),d.socket(v,g))
			assert(L.reserved(s)==3 and s.brass==funds-3*L.COST)
			g.hud.queue_redraw()
			await shot("line-reserve")
			press(g,d.plate(1).get_center())
			assert(not L.queued(s) and s.brass==funds)
		if i==4:
			await shot("line-bonus")
			await live_refit(g,v,s)
			continue
		if i==18:
			for frame in 120:
				if L.progress(s)>=L.PICKUP: break
				g._process(.25)
			var hub: Vector2 = d.drum_point(v,g)
			gesture(g,hub,hub+Vector2.RIGHT*92.)
			assert(L.wide(s) and L.reserved(s)==2)
			g._process(.2)
			await shot("line-sleeve")
		if i==21:
			assert(L.bell(s,7) and not L.available(s))
			g._process(16.)
			var b: Dictionary = d.bays[7]
			var pose: Transform3D = b.bell.get_instance_transform(b.instance)
			assert(absf(angle_difference(pose.basis.orthonormalized().get_euler().y,b.pairs[0][1].rotation.y))<.0001)
			assert(absf(pose.basis.y.length()-.82*L.progress(s))<.0001)
			await shot("line-raising")
		if i in range(18,23):
			for frame in 140:
				if L.count(s)>i: break
				g._process(.5)
			assert(L.active(s))
			settle(g)
			g.update_camera()
			check(v,s,(i+1)/3)
			await shot("line-auto"+str(i))
		else: g._process(65.)
		assert(L.count(s)==i+1)
		check(v,s,i/3)
		if i==23:
			assert(L.installed(s,7)==[1,2,0] and L.reward(s)==8*126+48 and L.installed(s,4)==[1,2,0] and L.stars(s)==8)
			await shot("line-commissioned")
		if i==2: await shot("line-first")
		if i%3==2:
			settle(g)
			g.update_camera()
	assert(L.stars(s)==42)
	await shot("line-done")
	await late_order(g,v,s)
	# Rebuild from the first copied station and inspect the heaviest
	# overview. The manual replay above still covers all 126 pairs.
	var expected := 42*126
	for n in range(5,L.SIZE):
		var k := 1 if L.seal(n)>0 else 0
		var gears := [k,L.seal_pair(n,k-1),L.target(n)-L.seal(n)+1]
		assert(L.plan_ahead(all_bells,n,gears,true))
		all_bells.advance_offline(240.)
		expected += L.bell_pay(n)
		assert(L.count(all_bells)==3*(n+1))
	assert(L.reward(all_bells)==expected)
	print("All 37 bells | ",expected," trade")
	s.fleet.line = all_bells.fleet.line
	g._process(.05)
	for n in range(5,L.SIZE):
		var bay: Dictionary = d.bays[n]
		var pose: Transform3D = bay.bell.get_instance_transform(bay.instance)
		assert(bay.instance<bay.bell.visible_instance_count and pose.origin.distance_to(d.axis(v,n,1)+Vector3.UP*1.94)<.0001)
		assert(absf(angle_difference(pose.basis.orthonormalized().get_euler().y,bay.pairs[0][1].rotation.y))<.0001)
	await shot("line-all-bells")
	press(g,d.VIEW.get_center())
	settle(g)
	g.update_camera()
	await shot("line-wide")
	if output:
		print("Line overview | ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," calls | ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," primitives")
		assert(d.batched and d.groups.size()==6)
		assert(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)<500)
		assert(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)<650000)
		for group in d.groups.values():
			for i in group.nodes.size():
				assert(not group.nodes[i].visible)
				assert(group.nodes[i].transform.is_equal_approx(group.part.multimesh.get_instance_transform(i)))
	mesh(v.east.wheels.back()[0],d.lead.front(),34)
	for i in range(1,d.lead.size()): mesh(d.lead[i-1],d.lead[i],34)
	for n in 42: check(v,s,n)
	press(g,d.VIEW.get_center())
	settle(g)
	g.update_camera()
	g._process(.05)
	assert(not d.batched and d.lead.front().visible)
	print("Line motion error ",peak)
	assert(peak<.0001)
	print("PASS: line input")
	quit()
