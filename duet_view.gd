extends RefCounted
const D = preload("res://duet.gd")
const U := Vector3.UP
const Z := Vector3.BACK
const INK := Color("142940")
const TEAL := Color("60edd8")
const GOLD := Color("ffcb77")
const Charter = preload("res://charter.gd")
const PLAN := Rect2(713,109,232,45)
var planning := false
var draft := []
var budget := 0
const REVISE := Rect2(90,637,136,45)
var revising := false
const FIND := Rect2(970,109,224,45)
const ENTRY := Rect2(492,621,304,55)
const BACK := Rect2(548,106,184,45)
const STRIP := Rect2(411,527,458,59)
const STEP := 56.
var a := -1
var b := -1
var offset := 0
var previous := []
var links := []
var start := Vector2.ZERO
var note := ""
var heard := -1
var playing := false
var standby := []
var staged_for := -1
var touched := false
const CANCEL := Rect2(944,436,206,42)
var bridges := {}
var lights := []
var bridge_meshes := {}

func bridge(v,map,id: int,kind: int):
	var c = map.city
	var body = c.group(v.score.root,(v.canopy.center(v,id/28)+v.canopy.center(v,id%28))*.5)
	if id%28-id/28==7: body.rotation.y = PI*.5
	var tint := TEAL if kind==D.BALANCE else GOLD
	if bridge_meshes.has(kind):
		var part = MeshInstance3D.new()
		part.mesh = bridge_meshes[kind]
		part.material_override = map.Batch.painted
		body.add_child(part)
		bridges[id] = [kind,body]
		return
	for j in [-1,1]:
		var p: Vector3 = Z*j*.85
		c.box(body,p-U*.1,Vector3(4.1,.56,.46),INK)
		c.box(body,p+U*.24,Vector3(4.2,.14,.48),GOLD)
		for k in [-1,1]:
			var foot: Vector3 = p+Vector3.RIGHT*k*1.65
			c.drum(body,foot+U*.99,.19,1.38,INK,.13,8)
			c.drum(body,foot+U*1.74,.25,.22,tint,-1,8)
			c.drum(body,foot+U*2.01,.19,.36,GOLD,.01,8)
		c.box(body,p+U*1.55,Vector3(3.46,.22,.23),tint)
		for k in 7:
			var x := float(k-3)
			var h := 1.64-.28*absf(x) if kind==D.BALANCE else .78+.28*absf(x)
			var bar := p+Vector3.RIGHT*x*.41+U*1.66
			c.drum(body,bar+U*h*.5,.13,h,INK,-1,8)
			c.drum(body,bar+U*h,.17,.22,tint,-1,8)
	c.box(body,-U*.3,Vector3(3.9,.29,2.),GOLD)
	map.Batch.bake_upright(body,c.metal)
	bridge_meshes[kind] = body.get_child(0).mesh
	bridges[id] = [kind,body]

func sync(v,map,s):
	if not D.open(s):
		reset_standby()
		previous.clear()
		bridges.clear()
		lights.clear()
		links.clear()
		planning = false
		revising = false
		draft.clear()
		return
	if not links: links = D.links(s)
	if s.fleet.has("duet"):
		for id in s.fleet.duet.settings:
			var kind := D.mode(s,id)
			if bridges.has(id):
				if bridges[id][0]==kind: continue
				# A replay can replace a bridge while the wide camera is
				# batching it. Release the group before retiring its mesh.
				if v.score.batches: v.score.ungroup()
				bridges[id][1].free()
			bridge(v,map,id,kind)
	var active := D.active(s)
	var edit: bool = v.inside and v.close==-12 and b>=0
	var pair: Array = s.fleet.duet.live if active else [a,b,offset] if edit else []
	if previous!=pair:
		for j in previous.slice(0,2):
			var old: Dictionary = v.score.drums[j]
			old.rotor.rotation.y = 0.
			old.pins.rotation.y = 0.
		previous = pair.duplicate()
	for light in lights: light.visible = active
	if not pair: return
	var f := D.progress(s)
	for k in 2:
		var drum: Dictionary = v.score.drums[pair[k]]
		drum.rotor.rotation.y = TAU*f
		drum.pins.rotation.y = -k*TAU*pair[2]/8.
	if not active: return
	if not lights:
		for k in 4:
			lights.append(map.city.drum(v.score.root,Vector3.ZERO,.27,.16,Color("fff2a3"),-1,8))
	for k in 4:
		var t := fposmod(f*2.+.25*k,1.)
		lights[k].position = v.canopy.center(v,pair[0]).lerp(v.canopy.center(v,pair[1]),.085+.83*t)+U*.32

func reset_standby():
	standby = []
	staged_for = -1
	touched = false

func prepare(s):
	if not D.active(s) or Charter.crowned(s): return
	if not D.queued(s) and (not planning or not committed(s)): return
	var job: Array = s.fleet.duet.live
	var live := D.key(job[0],job[1])
	if staged_for==live: return
	reset_standby()
	staged_for = live
	if D.queued(s):
		standby = D.queued(s).duplicate()
		return
	if job[3]!=int(live not in draft): return
	for id in links:
		var kind := int(id not in draft)
		if id==live or D.mode(s,id)==kind: continue
		var inlet := supply(s,id)
		standby = [inlet,id%28 if inlet==id/28 else id/28,0,kind]
		break

func view(g,wide := true,follow := false):
	reset_standby()
	var s = g.state
	if not D.open(s): return
	if D.active(s):
		var job: Array = s.fleet.duet.live
		if D.queued(s) and not planning: open_plan(s)
		a = job[0]
		b = job[1]
		offset = job[2]
		if not wide: prepare(s)
	elif wide:
		a = -1
		b = -1
	note = ""
	g.north.view_rail(g,-11 if wide or b<0 else -12,follow)
	if not follow: g.survey.arrive(g)

func tick(v,g):
	var s = g.state
	var active := D.active(s)
	if active:
		var live: Array = s.fleet.duet.live
		if v.inside and v.close<=-11 and (a!=live[0] or b!=live[1]):
			heard = -1
			if v.close==-12: view(g,false,true)
			else:
				a = live[0]
				b = live[1]
				offset = live[2]
			g.play_sound(g.LATCH,-11.)
		if v.inside and v.close==-12: prepare(s)
	if playing and not active and v.inside and v.close<=-11:
		g.play_sound(g.LATCH,-11.)
		if v.close==-11:
			a = -1
			b = -1
			note = ""
		elif standby and (touched or v.held in [72,73,74]):
			note = "Ready   •   Start the next duet when the pins match"
		else:
			reset_standby()
			note = "Duet complete   •   V to choose another channel"
	playing = active
	if not active:
		heard = -1
		return
	var beat := floori(D.progress(s)*8.-.5)
	if beat<=heard: return
	heard = beat
	if not v.inside or v.close>-11: return
	var job: Array = s.fleet.duet.live
	# Double strikes on a band share a voice, leaving room for a triad.
	var voices := []
	for k in 2:
		var i := D.song(s,job[k])
		var chart: Array = s.fleet.score.log[i]
		var p: Dictionary = s.Score.sheet(s,i)
		var at := posmod(beat-k*job[2],8)
		for j in 3:
			if posmod(at-chart[j],8) in p.bands[j] and j not in voices: voices.append(j)
		if chart.size()==5 and chart[4]==at and 2 not in voices: voices.append(2)
	for j in voices: g.play_sound(g.STARTER_NOTES[2*j+1],-10.)

func nearest(v,g,p: Vector2) -> int:
	for j in 28:
		if v.canopy.point(g,j).distance_to(p)<47.: return j
	return -1

static func stop(k: int) -> Vector2:
	return Vector2(251+778*k,549)

func handle(v,g) -> Vector2:
	return g.screen_point(v.root.to_global(v.canopy.center(v,b)+U*3.6))

func clutch_label(v,g) -> Rect2:
	var point := handle(v,g)
	return Rect2(minf(point.x+58.,1100.),clampf(point.y-29.,163.,364.),155.,58.)

func clutch_hit(v,g,p: Vector2) -> bool:
	return p.distance_to(handle(v,g))<68. or clutch_label(v,g).has_point(p)

func open_plan(s):
	planning = true
	a = -1
	b = -1
	budget = Charter.minimum(links).size()
	if not draft or Charter.crowned(s):
		draft = Charter.signed_plan(s).duplicate()
		revising = false
	note = ""

func press(v,g,p: Vector2):
	start = p
	if v.close==-11:
		if not D.active(g.state) and D.count(g.state) and PLAN.has_point(p): v.held = 68
		elif planning and not D.active(g.state):
			if REVISE.has_point(p) and Charter.signed_plan(g.state): v.held = 71
			else: v.held = 69 if FIND.has_point(p) else 70
		else: v.held = 67 if FIND.has_point(p) and not D.active(g.state) and D.next_channel(g.state,links)>=0 else 60
	elif BACK.has_point(p): v.held = 61
	elif D.active(g.state) and clutch_hit(v,g,p): v.held = 66
	elif standby:
		if D.queued(g.state):
			if CANCEL.has_point(p): v.held = 75
		elif STRIP.has_point(p): v.held = 72
		else:
			for k in 2:
				if Rect2(stop(k)-Vector2(125,55),Vector2(250,110)).has_point(p): v.held = 73+k
	elif not D.active(g.state):
		if STRIP.has_point(p) or p.distance_to(v.canopy.point(g,b)-Vector2(0,97))<95.: v.held = 62
		for k in 2:
			if Rect2(stop(k)-Vector2(125,55),Vector2(250,110)).has_point(p): v.held = 63+k
	return true

func release(v,g,k: int,p: Vector2):
	var s = g.state
	if k>=72:
		if not standby: return
		if k==75:
			if CANCEL.has_point(p) and D.cancel(s):
				g.play_sound(g.LATCH,-11.)
				g.save()
			return
		touched = true
		if k==72:
			standby[2] = posmod(standby[2]+roundi((p.x-start.x)/STEP),8)
			note = ""
			g.play_sound(g.SEAT,-11.)
			return
		if p.distance_to(start)>=48.: return
		if k-73!=standby[3]:
			note = "Choose the charter setting"
			return
		var x: int = standby[0]
		var y: int = standby[1]
		if D.active(s):
			if not D.reserve(s,x,y,standby[2],standby[3]):
				note = "Slide the teal row to match the target"
				return
		else:
			if not D.send(s,x,y,standby[2],standby[3]):
				note = "Slide the teal row to match the target"
				return
			view(g,false,true)
		note = ""
		g.save()
		g.play_sound(g.LATCH,-9.)
		return
	if k>=68:
		if D.active(s): return
		if k==71 and REVISE.has_point(p) and not Charter.crowned(s):
			revising = not revising
			draft = Charter.signed_plan(s).duplicate()
		elif k==68 and PLAN.has_point(p):
			if planning: planning = false
			else: open_plan(s)
		elif k==69 and FIND.has_point(p):
			if Charter.crowned(s): return
			if not committed(s):
				if Charter.sign_plan(s,draft):
					revising = false
					g.play_sound(g.BELL,-9.)
					g.save()
				return
			var id := Charter.missing(s,links,draft)
			if id<0: return
			a = supply(s,id)
			b = id%28 if a==id/28 else id/28
			offset = 0
			view(g,false)
		elif k==70 and not Charter.crowned(s):
			var x := nearest(v,g,start)
			var y := nearest(v,g,p)
			var id := D.key(x,y) if x>=0 and y>=0 else channel(v,g,start)
			if id not in links or (x<0 and (start.distance_to(p)>10. or channel(v,g,p)!=id)): return
			if committed(s):
				if D.mode(s,id)==int(id not in draft): return
				a = supply(s,id)
				b = id%28 if a==id/28 else id/28
				offset = 0
				view(g,false)
				return
			if id in draft: draft.erase(id)
			else: draft.append(id)
			draft.sort()
			g.play_sound(g.SEAT,-11.)
		return
	if k==66:
		if clutch_hit(v,g,p) and D.couple(s):
			g.play_sound(g.LATCH,-11.)
			g.save()
	elif k==67:
		if not FIND.has_point(p) or D.active(s): return
		var id := D.next_channel(s,links)
		if id<0: return
		a = supply(s,id)
		b = id%28 if a==id/28 else id/28
		offset = 0
		view(g,false)
	elif k==65: view(g)
	elif k==61: view(g)
	elif k==60:
		if D.active(s):
			view(g,false)
			return
		var source := nearest(v,g,start)
		var end := nearest(v,g,p)
		if source<0:
			var id := channel(v,g,start)
			if id<0 or start.distance_to(p)>10. or channel(v,g,p)!=id: return
			source = supply(s,id)
			end = id%28 if source==id/28 else id/28
		if source==end and a>=0 and a!=source: source = a
		a = source
		b = -1
		note = ""
		if end<0 or end==source: return
		if D.key(source,end) not in links:
			note = "Follow a connecting waterway"
			return
		b = end
		offset = 0
		view(g,false)
	elif k==62:
		offset = posmod(offset+roundi((p.x-start.x)/STEP),8)
		note = ""
		g.play_sound(g.SEAT,-11.)
	elif k in [63,64] and p.distance_to(start)<48.:
		if D.send(s,a,b,offset,k-63):
			prepare(s)
			g.play_sound(g.LATCH,-9.)
			note = ""
			g.save()
		else: note = "Slide the lower row until the pair count matches the target"

# Pick the less demanding pump for a tap on the waterway itself. Dragging
# still gives explicit control over the supply end, including the reverse.
func supply(s,id: int) -> int:
	var x := id/28
	var y := id%28
	return y if D.demand(s,y)<D.demand(s,x) else x

func channel(v,g,p: Vector2) -> int:
	for id in links:
		var x: Vector2 = v.canopy.point(g,id/28)
		var y: Vector2 = v.canopy.point(g,id%28)
		if Geometry2D.get_closest_point_to_segment(p,x,y).distance_to(p)<16.: return id
	return -1

# One radial texture keeps the dial layers and the 90 medal lights in
# a single canvas batch. Generate it only when someone opens the chart.
var disc: GradientTexture2D

func dot(h,p: Vector2,r: float,tint: Color):
	if not disc:
		disc = GradientTexture2D.new()
		disc.width = 384
		disc.height = 384
		disc.fill = GradientTexture2D.FILL_RADIAL
		disc.fill_from = Vector2(.5,.5)
		disc.fill_to = Vector2(1.,.5)
		disc.gradient = Gradient.new()
		disc.gradient.offsets = PackedFloat32Array([.974,1.])
		disc.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	h.draw_texture_rect(disc,Rect2(p-Vector2.ONE*r,Vector2.ONE*2.*r),false,tint)

func committed(s) -> bool:
	return not revising and not draft.is_empty() and draft==Charter.signed_plan(s)

func overview(v,h,title: String) -> Array:
	var g = h.game
	var s = g.state
	var active := D.active(s)
	var chart := planning and not active
	var covered := Charter.coverage(draft) if chart else {}
	var pointer: Vector2 = g.north.pointer if v.held==60 else h.mouse
	var hover := nearest(v,g,pointer)
	var src := nearest(v,g,start) if v.held==60 else a
	var edge := channel(v,g,pointer) if hover<0 and not active and v.held!=60 else -1
	if active: edge = D.key(a,b)
	elif src>=0 and hover>=0 and D.key(src,hover) in links: edge = D.key(src,hover)
	if chart:
		edge = -1
		src = -1
		hover = -1
	var focus := src if src>=0 else hover
	var targets := []
	var points := PackedVector2Array()
	for n in 28: points.append(v.canopy.point(g,n))
	var pipes := [PackedVector2Array(),PackedVector2Array(),PackedVector2Array(),PackedVector2Array()]
	var all := PackedVector2Array()
	h.panel(66,99,1148,592,Color("091a29df"),Color("59707a"),26)
	if chart:
		h.label(100,138,"Crown Charter",24,GOLD,true)
		h.label(303,136,"%d / 28 protected"%covered.size(),16,TEAL)
		var trade := "Trade %d   •   Goal %d"%[32*(links.size()-draft.size()),32*(links.size()-budget)]
		if Charter.crowned(s): trade = "+%d trade"%D.reward(s)
		h.label(470,136,trade,16,GOLD)
	else:
		h.label(111,138,"Pump channels",25,GOLD,true)
		h.label(353,135,"Water / turn",16,GOLD)
		h.label(507,135,"Load in N·m",16,h.WHITE)
	if D.count(s) and not active:
		h.panel(PLAN.position.x,PLAN.position.y,PLAN.size.x,PLAN.size.y,h.INK,TEAL,12)
		h.label(PLAN.position.x,138,"Pump channels" if chart else "Crown earned" if Charter.crowned(s) else "Crown Charter",17,TEAL,true,PLAN.size.x)
	for id in links:
		var x: Vector2 = points[id/28]
		var y: Vector2 = points[id%28]
		if focus in [id/28,id%28]: targets.append(id%28 if focus==id/28 else id/28)
		var kind := int(id not in draft) if chart else D.mode(s,id)
		var group := 3 if id==edge else kind+1
		for point in [x,y]:
			all.append(point)
			pipes[group].append(point)
	if all:
		h.draw_multiline(all,Color("395467"),15.)
		h.draw_multiline(all,Color("061625"),11.)
	for k in 4:
		if pipes[k]: h.draw_multiline(pipes[k],[h.FAINT,TEAL,GOLD,h.WHITE][k],3. if k==0 else 6.)
	for id in links:
		var x: Vector2 = points[id/28]
		var y: Vector2 = points[id%28]
		for k in 2:
			var p := x.lerp(y,.45+k*.1)
			var color := TEAL if k==0 else GOLD
			dot(h,p,5.5,INK)
			dot(h,p,4.,color if D.earned(s,id,k) else Color("55707d"))
	if active:
		var f := D.progress(s)
		for k in 4:
			var t := fposmod(f*2.+.25*k,1.)
			dot(h,points[a].lerp(points[b],t),5,GOLD)
	if v.held==60 and src>=0 and not active and hover!=src:
		var target: Vector2 = points[hover] if edge>=0 else pointer
		h.draw_line(points[src],target,GOLD,3.,true)
	var inlet := -1
	if edge>=0 and not active:
		inlet = src if hover>=0 and src in [edge/28,edge%28] else supply(s,edge)
		var to := edge%28 if inlet==edge/28 else edge/28
		var delta := points[inlet].direction_to(points[to])
		var tip := points[to]-delta*45.
		var wing := delta.orthogonal()*7.
		h.draw_colored_polygon(PackedVector2Array([tip,tip-delta*10.+wing,tip-delta*10.-wing]),GOLD)
	var loads := PackedFloat32Array()
	var tints := PackedColorArray()
	var dim := Color("637c8c")
	for n in 28:
		var lit: bool = n==focus or (edge>=0 and n in [edge/28,edge%28])
		var nearby: bool = n in targets and not active
		var muted: bool = focus>=0 and not lit and not nearby
		var rim := GOLD if lit else TEAL if nearby else dim if muted else Color("d7b070")
		if chart: rim = GOLD if Charter.crowned(s) else TEAL if covered.has(n) else Color("ff8977")
		tints.append(rim)
		loads.append(D.demand(s,n))
		var p := points[n]
		dot(h,p,44.,Color("06131f"))
		dot(h,p,41.,rim)
		dot(h,p,38. if lit or nearby else 39.5,INK)
		dot(h,p,37.,Color("355367"))
		dot(h,p,34.,Color("244e59") if lit or nearby else INK)
		dot(h,p+Vector2.DOWN*35,3.,rim)
	if chart: return draw_plan(h,s,points,covered)
	for n in 28:
		var end := .75*PI+1.5*PI*minf(1.,loads[n]/6.)
		h.draw_arc(points[n],35,.75*PI,end,48,tints[n],3.,true)
	for n in 28:
		var p := points[n]
		h.label(p.x-39,p.y-1,"%.1f"%s.Canopy.flow(s,n),18,GOLD if tints[n]!=dim else h.FAINT,true,78)
	for n in 28:
		var p := points[n]
		h.label(p.x-39,p.y+17,"%.2f"%loads[n],15,h.WHITE if tints[n]!=dim else h.FAINT,false,78)
	var complete := D.badges(s)==links.size()*2
	var status := "All %d medals earned   •   Replay any channel to change its bonus"%D.badges(s) if complete else "%d / %d medals   •   Teal reduces load   •   Gold earns trade"%[D.badges(s),links.size()*2]
	if Charter.crowned(s): status = "Crown earned   •   Both bonuses stay active on mastered links"
	if inlet>=0:
		var left := []
		for k in 2:
			if not D.earned(s,edge,k): left.append(["Balance","Chord"][k])
		status = "%.2f N·m   •   %.1f turns   •   %s"%[D.demand(s,inlet),D.turns(s,inlet),"Both medals earned" if not left else "Available   "+"  +  ".join(left)]
	h.label(104,668,status,17,GOLD if complete else h.WHITE,true,1072)
	if not complete and not active:
		h.panel(FIND.position.x,FIND.position.y,FIND.size.x,FIND.size.y,h.INK,GOLD,12)
		h.label(FIND.position.x,138,"Find a medal",17,GOLD,true,FIND.size.x)
	if active: return [title,"Duet playing   •   Tap to follow"]
	return [title,note if note else "Tap a channel for lower load   •   Drag from a pump to choose supply"]

func draw_plan(h,s,points: PackedVector2Array,covered: Dictionary) -> Array:
	var signed := committed(s)
	var won := Charter.crowned(s)
	var ready := covered.size()==28 and draft.size()==budget
	var pending := 0
	var remaining := {}
	for id in links:
		if D.mode(s,id)==int(id not in draft): continue
		pending += 1
		for n in [id/28,id%28]: remaining[n] = remaining.get(n,0)+1
	for n in 28:
		var p := points[n]
		var on := covered.has(n)
		if won:
			var outline := PackedVector2Array()
			for offset in [Vector2(-19,-10),Vector2(-8,-3),Vector2(0,-16),Vector2(8,-3),Vector2(19,-10),Vector2(14,8),Vector2(-14,8)]:
				outline.append(p+offset)
			h.draw_colored_polygon(outline,GOLD)
			h.draw_line(p+Vector2(-14,13),p+Vector2(14,13),GOLD,3.)
		elif signed and remaining.has(n):
			h.label(p.x-36,p.y+7,str(remaining[n]),22,GOLD,true,72)
		else:
			h.label(p.x-36,p.y+7,"✓" if on else "!",24,TEAL if on else Color("ff8977"),false,72)
	if not won and Charter.signed_plan(s):
		h.panel(REVISE.position.x,REVISE.position.y,REVISE.size.x,REVISE.size.y,INK,h.EDGE,12)
		h.label(90,666,"Cancel" if revising else "Revise",16,h.WHITE,false,136)
	var label := "Play next" if signed else "Sign plan"
	if won: label = "Crowned"
	h.panel(FIND.position.x,FIND.position.y,FIND.size.x,FIND.size.y,h.INK,GOLD if ready else h.EDGE,12)
	h.label(FIND.position.x,138,label,17,GOLD if ready else h.FAINT,true,FIND.size.x)
	var status := "Cover every pump with teal   •   %d links allowed   •   %d used"%[budget,draft.size()]
	var hint := "Tap a link to switch it between Balance and Chord"
	if won:
		status = "Crown earned   •   Both bonuses stay active on every channel with two medals"
		hint = "Return to Pump channels to collect any remaining medals"
	elif signed:
		status = "%d left   •   Numbers show unfinished links at each pump"%pending
		hint = "Tap an unfinished link or choose Play next"
	elif ready:
		status = "Sign to fit earned settings   •   Play missing arrangements for the crown"
		hint = "The crown keeps both bonuses on every link with two medals"
	h.label(104,668,status,17,GOLD if ready else h.WHITE,true,1072)
	return ["Crown Charter   •   "+("Complete" if won else "Signed" if signed else "Draft"),hint]

func overlay(v,h) -> Array:
	var g = h.game
	var s = g.state
	var title := "Duets   •   %d / %d channels   •   +%d trade"%[D.count(s),links.size(),D.reward(s)]
	if v.close==-11: return overview(v,h,title)
	h.panel(548,106,184,45,h.INK,GOLD,12)
	h.label(548,135,"Channels   [V]",17,GOLD,true,184)
	h.panel(349,106,186,45,h.INK,GOLD,11)
	var editing := not standby.is_empty()
	var active := D.active(s)
	var f := D.progress(s)
	h.panel(745,106,186,45,h.INK,TEAL,11)
	if editing and active:
		h.label(349,135,"Live   •   Pumps %d → %d"%[a+1,b+1],16,GOLD,true,186)
		# Pin centres cross the read head halfway through each eighth.
		for j in 8:
			var hit := f*8.-.5-j
			var tint: Color = GOLD if hit>=0. and hit<1. else TEAL if hit>=0. else h.EDGE
			h.draw_circle(Vector2(765+j*21,129),6 if tint==GOLD else 4,tint,true,-1,true)
	else:
		h.label(349,135,"Supply   %.1f / turn"%s.Canopy.flow(s,a),16,GOLD,true,186)
		h.label(745,135,"Partner   •   %d / 8"%offset,16,TEAL,true,186)
	var reserved := not D.queued(s).is_empty()
	var source: int = standby[0] if editing else a
	var partner: int = standby[1] if editing else b
	var d: int = standby[2] if editing else offset
	if v.held in [62,72]: d = posmod(d+roundi((g.north.pointer.x-start.x)/STEP),8)
	var x := D.rhythm(s,source)
	var y := D.rhythm(s,partner)
	var values := D.profile(s,source,partner)
	h.panel(101,431,1078,244,h.INK,h.EDGE,17)
	var turns := D.period(s)*(1.-f) if active else D.turns(s,a)
	var load := D.load_at(s) if active else D.demand(s,a)
	if editing:
		var head := "Queued" if reserved else "Prepare next" if active else "Next duet"
		h.label(132,464,"%s   •   Pumps %d → %d"%[head,source+1,partner+1],18,TEAL,true)
		h.label(411,463,"%d pairs   •   %s target"%[values[d],"Chord" if standby[3] else "Balance"],18,h.WHITE,true,458)
		if reserved:
			h.panel(CANCEL.position.x,CANCEL.position.y,CANCEL.size.x,CANCEL.size.y,h.INK,h.EDGE,10)
			h.label(944,463,"Cancel queue",16,GOLD,false,206)
		else: h.label(904,463,"Supply   •   %.1f / turn"%s.Canopy.flow(s,source),16,h.FAINT,false,260)
	else:
		h.label(372,463,"%d pairs   •   %.1f pump turns left   •   %.2f N·m"%[values[d],turns,load],18,h.WHITE,true,536)
	h.panel(411,527,458,59,INK,TEAL,12)
	for j in 8:
		var beat := posmod(j-d,8)
		var left := 444+j*STEP
		if active and not editing and j==floori(f*8): h.draw_rect(Rect2(left-21,474,42,114),Color(1.,.85,.5,.24))
		h.label(left-22,510,str(x[j]),23,GOLD,true,44)
		h.label(left-22,564,str(y[beat]),23,TEAL,true,44)
		h.label(left-22,607,str(x[j]*y[beat]),15,h.FAINT,false,44)
	for k in 2:
		var target: int = values.max() if k else values.min()
		var color := GOLD if k else TEAL
		var p := stop(k)
		if editing and k!=standby[3]: color = h.FAINT
		h.panel(p.x-125,p.y-55,250,110,INK,color if target==values[d] else h.EDGE,13)
		var earned := D.earned(s,D.key(source,partner),k)
		h.label(p.x-125,p.y-22,("Chord" if k else "Balance")+("   •   Earned" if earned else "   •   New"),17,color,true,250)
		h.label(p.x-125,p.y+9,"Target   %d pairs"%target,17,h.WHITE,true,250)
		var action := "+32 trade" if k else "−12% pump load"
		if editing:
			action = "Queued" if reserved else "Queue" if active else "Play"
			if k!=standby[3]: action = "Outside plan"
		h.label(p.x-125,p.y+37,action,16,color,false,250)
	var mode := D.mode(s,D.key(a,b))
	var line: String = ["Balance fitted","Chord fitted","Untuned"][mode if mode>=0 else 2]
	var channel := D.key(a,b)
	var missing := "Earn either medal" if mode<0 else "Both medals earned"
	if mode>=0 and not D.earned(s,channel,1-mode):
		missing = "Missing Chord" if mode==D.BALANCE else "Missing Balance"
	var info := "%s   •   %s   •   Switching keeps your medals"%[line,missing]
	if Charter.crowned(s): info = "Crown earned   •   Both earned bonuses stay active"
	elif planning and committed(s):
		info = "Crown Charter   •   Play "+("Balance" if channel in draft else "Chord")+"   •   V to return to the plan"
	if editing:
		info = "Starts after this turn   •   The second pump releases at changeover" if reserved else "Slide the teal row   •   Select the matching charter target"
		if note: info = note
	h.label(212,648,info,16,h.WHITE,false,856)
	if active:
		h.draw_rect(Rect2(130,661,1020*f,5),TEAL)
		var paired: bool = s.fleet.duet.paired
		var point := handle(v,g)
		var tint := GOLD if paired else TEAL
		var tag := clutch_label(v,g)
		h.draw_arc(point,64,0.,TAU,64,h.INK,7.,true)
		h.draw_arc(point,64,0.,TAU,64,tint,3.,true)
		h.panel(tag.position.x,tag.position.y,155,58,h.PANEL if clutch_hit(v,g,h.mouse) else INK,tint,13)
		h.label(tag.position.x,tag.position.y+23,"Release pump 2" if paired else "Engage pump 2",16,tint,true,155)
		h.label(tag.position.x,tag.position.y+44,("−" if paired else "+")+"%.2f N·m"%D.demand(s,s.fleet.duet.live[1]),15,h.WHITE,false,155)
		var rpm: float = s.Honey.rpm(s)*s.Rime.ratio(s)/D.period(s)
		var one := D.seconds_left(s,false)
		var both := D.seconds_left(s,true)
		var eta := "1 pump  %s    •    2 pumps  %s"%[
			"Stall" if is_inf(one) else "≈%d s"%ceili(one),
			"Stall" if is_inf(both) else "≈%d s"%ceili(both)]
		if editing: title = "Live   •   %.1f pump turns left   •   %.2f N·m"%[turns,load]
		return [title,"%d%%   •   Cylinder   %.1f rpm   •   %s"%[f*100,rpm,eta]]
	if editing: return ["Next duet   •   %.2f N·m"%D.demand(s,source),"Finish the pattern and press Play to start"]
	return [title,note if note else "Slide the teal row   •   Each column multiplies the two pin counts   •   Choose a matching target"]
