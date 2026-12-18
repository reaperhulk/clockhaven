extends RefCounted
const D = preload("res://duet.gd")
const U := Vector3.UP
const Z := Vector3.BACK
const INK := Color("142940")
const TEAL := Color("60edd8")
const GOLD := Color("ffcb77")
const FIND := Rect2(978,102,224,49)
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
		previous.clear()
		bridges.clear()
		lights.clear()
		links.clear()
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

func view(g,wide := true):
	var s = g.state
	if not D.open(s): return
	if D.active(s):
		var job: Array = s.fleet.duet.live
		a = job[0]
		b = job[1]
		offset = job[2]
	elif wide:
		a = -1
		b = -1
	note = ""
	g.north.view_rail(g,-11 if wide or b<0 else -12)
	g.survey.arrive(g)

func tick(v,g):
	var s = g.state
	var active := D.active(s)
	if playing and not active and v.inside and v.close<=-11:
		g.play_sound(g.LATCH,-11.)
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

func press(v,g,p: Vector2):
	start = p
	if v.close==-11:
		v.held = 67 if FIND.has_point(p) and not D.active(g.state) and D.next_channel(g.state,links)>=0 else 60
	elif BACK.has_point(p): v.held = 61
	elif D.active(g.state) and p.distance_to(handle(v,g))<68.: v.held = 66
	elif not D.active(g.state):
		if STRIP.has_point(p) or p.distance_to(v.canopy.point(g,b)-Vector2(0,97))<95.: v.held = 62
		for k in 2:
			if Rect2(stop(k)-Vector2(125,55),Vector2(250,110)).has_point(p): v.held = 63+k
	return true

func release(v,g,k: int,p: Vector2):
	var s = g.state
	if k==66:
		if p.distance_to(handle(v,g))<68. and D.couple(s):
			g.play_sound(g.LATCH,-11.)
			g.save()
	elif k==67:
		if not FIND.has_point(p) or D.active(s): return
		var id := D.next_channel(s,links)
		if id<0: return
		a = id/28
		b = id%28
		if D.demand(s,b)<D.demand(s,a):
			var swap := a
			a = b
			b = swap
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
		if source<0: return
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
			g.play_sound(g.LATCH,-9.)
			note = ""
			g.save()
		else: note = "Slide the lower row until the pair count matches the target"

func overview(v,h,title: String) -> Array:
	var g = h.game
	var s = g.state
	h.draw_rect(Rect2(0,90,1280,605),Color(.02,.05,.09,.48))
	var lines := [PackedVector2Array(),PackedVector2Array(),PackedVector2Array()]
	var medals := [PackedVector2Array(),PackedVector2Array()]
	var all := PackedVector2Array()
	for id in links:
		var x: Vector2 = v.canopy.point(g,id/28)
		var y: Vector2 = v.canopy.point(g,id%28)
		var kind := D.mode(s,id)
		all.append(x)
		all.append(y)
		lines[kind+1].append(x)
		lines[kind+1].append(y)
		if kind>=0:
			for k in 2:
				if not D.earned(s,id,k): continue
				var p := x.lerp(y,.43+k*.14)
				var bar := (y-x).normalized().orthogonal()*10.
				medals[k].append(p-bar)
				medals[k].append(p+bar)
	if all: h.draw_multiline(all,INK,14.)
	for k in 3:
		if lines[k]: h.draw_multiline(lines[k],[h.FAINT,TEAL,GOLD][k],3. if k==0 else 7.)
	for k in 2:
		if medals[k]: h.draw_multiline(medals[k],TEAL if k==0 else GOLD,6.)
	for n in 28:
		var p: Vector2 = v.canopy.point(g,n)
		var selected: bool = n==a or n==b
		h.panel(p.x-43,p.y-28,86,56,INK,GOLD if selected else TEAL,14)
		h.label(p.x-43,p.y-5,"%.1f"%s.Canopy.flow(s,n),17,GOLD,true,86)
		h.label(p.x-43,p.y+17,"%.2f Nm"%D.demand(s,n),14,h.WHITE,false,86)
	if v.held==60: h.draw_line(start,g.north.pointer,GOLD,4.,true)
	h.panel(281,635,718,47,h.INK,h.EDGE,13)
	var complete := D.badges(s)==links.size()*2
	var status := "All %d medals earned   •   Replay any channel to change its bonus"%D.badges(s) if complete else "%d / %d medals   •   Teal reduces load   •   Gold earns trade"%[D.badges(s),links.size()*2]
	h.label(281,665,status,17,GOLD if complete else h.WHITE,true,718)
	if not complete and not D.active(s):
		h.panel(FIND.position.x,FIND.position.y,FIND.size.x,FIND.size.y,h.INK,GOLD,12)
		h.label(FIND.position.x,133,"Find a medal",17,GOLD,true,FIND.size.x)
	if D.active(s): return [title,"Duet playing   •   Tap to follow"]
	return [title,note if note else "Drag from the supply pump to its neighbour   •   Gold shows water per turn"]

func overlay(v,h) -> Array:
	var g = h.game
	var s = g.state
	var title := "Duets   •   %d / %d channels   •   +%d trade"%[D.count(s),links.size(),D.reward(s)]
	if v.close==-11: return overview(v,h,title)
	h.panel(548,106,184,45,h.INK,GOLD,12)
	h.label(548,135,"Channels   [V]",17,GOLD,true,184)
	h.panel(349,106,186,45,h.INK,GOLD,11)
	h.label(349,135,"Supply   %.1f / turn"%s.Canopy.flow(s,a),16,GOLD,true,186)
	h.panel(745,106,186,45,h.INK,TEAL,11)
	h.label(745,135,"Partner   •   %d / 8"%offset,16,TEAL,true,186)
	var d := offset
	if v.held==62: d = posmod(offset+roundi((g.north.pointer.x-start.x)/STEP),8)
	var x := D.rhythm(s,a)
	var y := D.rhythm(s,b)
	var values := D.profile(s,a,b)
	var active := D.active(s)
	var f := D.progress(s)
	h.panel(101,431,1078,244,h.INK,h.EDGE,17)
	var turns := D.period(s)*(1.-f) if active else D.turns(s,a)
	var load := D.load_at(s) if active else D.demand(s,a)
	h.label(372,463,"%d pairs   •   %.1f turns left   •   %.2f N·m"%[values[d],turns,load],18,h.WHITE,true,536)
	h.panel(411,527,458,59,INK,TEAL,12)
	for j in 8:
		var beat := posmod(j-d,8)
		var left := 444+j*STEP
		if active and j==floori(f*8): h.draw_rect(Rect2(left-21,474,42,114),Color(1.,.85,.5,.24))
		h.label(left-22,510,str(x[j]),23,GOLD,true,44)
		h.label(left-22,564,str(y[beat]),23,TEAL,true,44)
		h.label(left-22,607,str(x[j]*y[beat]),15,h.FAINT,false,44)
	for k in 2:
		var target: int = values.max() if k else values.min()
		var color := GOLD if k else TEAL
		var p := stop(k)
		h.panel(p.x-125,p.y-55,250,110,INK,color if target==values[d] else h.EDGE,13)
		var earned := D.earned(s,D.key(a,b),k)
		h.label(p.x-125,p.y-22,("Chord" if k else "Balance")+("   •   Earned" if earned else "   •   New"),17,color,true,250)
		h.label(p.x-125,p.y+9,"Target   %d pairs"%target,17,h.WHITE,true,250)
		h.label(p.x-125,p.y+37,"+32 trade" if k else "−12% pump load",16,color,false,250)
	var mode := D.mode(s,D.key(a,b))
	var line: String = ["Balance fitted","Chord fitted","Untuned"][mode if mode>=0 else 2]
	var channel := D.key(a,b)
	var missing := "Earn either medal" if mode<0 else "Both medals earned"
	if mode>=0 and not D.earned(s,channel,1-mode):
		missing = "Missing Chord" if mode==D.BALANCE else "Missing Balance"
	h.label(212,648,"%s   •   %s   •   Switching changes the bonus and keeps your medals"%[line,missing],16,h.WHITE,false,856)
	if active:
		h.draw_rect(Rect2(130,661,1020*f,5),TEAL)
		var paired: bool = s.fleet.duet.paired
		var point := handle(v,g)
		h.draw_arc(point,64,0.,TAU,64,GOLD if paired else TEAL,3.,true)
		var action := "Release" if paired else "Engage"
		var rpm: float = s.Honey.rpm(s)*s.Rime.ratio(s)/D.period(s)
		return [title,"%d%%   •   %.1f rpm   •   Tap the ring   •   %s pump 2   %s%.2f N·m"%[f*100,rpm,action,"−" if paired else "+",D.demand(s,b)]]
	return [title,note if note else "Slide the teal row   •   Each column multiplies the two pin counts   •   Choose a matching target"]
