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
		assert(absf(angle_difference(input.rotation.y,pair[0].rotation.y))<.0002)
		mesh(pair[0],pair[1],L.TEETH[k])
		input = pair[1]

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
	for i in 126:
		var k := Policy.choice(s,true)
		var socket: Vector2 = d.socket(v,g)
		assert(Rect2(60,205,1160,357).has_point(socket),str([i,socket]))
		var tile: Vector2 = d.plate(k).get_center()
		if i==1:
			press(g,tile)
			assert(d.selected==k and not L.active(s))
			press(g,socket)
		else: gesture(g,tile,socket)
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
				gesture(g,d.plate(1).get_center(),d.socket(v,g))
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
		g._process(65.)
		assert(L.count(s)==i+1)
		check(v,s,i/3)
		if i==2: await shot("line-first")
		if i%3==2:
			settle(g)
			g.update_camera()
	assert(L.stars(s)==42)
	await shot("line-done")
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
