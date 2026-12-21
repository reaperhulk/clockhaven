extends RefCounted
const P = preload("res://post.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const NAVY := Color("10243b")
const RED := Color("bf3843")
const GOLD := Color("ffd07c")
const CYAN := Color("61f7de")
const TRACK := 3.6
const RADIUS := .72
const ENTRY := Rect2(964,640,227,46)
const RIDE := Rect2(528,640,224,46)
const SHIFT := Rect2(961,640,228,46)
var bells := preload("res://skybells_view.gd").new()
var opened := false
var riding := false
var stops := []
var original := []
var quote_key := []
var quote := ""
var other := ""
var premium := 0
var additions := {}
const ALTERNATE := Rect2(758,640,196,46)
const CAR := Vector2(640,340)
var note := ""
var fast := false
var heard := -1
var root
var tram
var wheel
var cargo := []
var cars := []
var following := -1
const UNDO := Rect2(274,640,217,46)
var rails := {}
var flags := {}
var old := {}
var completed := -1
var tuned := {}

func build(map,side_id: int):
	cargo = []
	var c = map.city
	tram = c.group(root,Vector3.ZERO)
	var body = c.group(tram,Vector3.ZERO)
	wheel = c.group(tram,U*RADIUS)
	# The tread bears on the top of a level rail. Its axle swivels at
	# the centre of each junction after the wheel has stopped.
	for j in 2:
		var axle = c.drum(wheel,Vector3.ZERO,RADIUS if not j else .56,.52 if not j else .58,c.GOLD if not j else NAVY,-1,32)
		axle.rotation.x = PI*.5
	for j in 8:
		var d := X.rotated(Z,j*TAU/8.)
		var rib = c.box(wheel,d*.32,Vector3(.52,.065,.63),c.GOLD)
		rib.rotation.z = j*TAU/8.
	for side in [-1,1]:
		var z: Vector3 = Z*side
		c.box(body,z*.42+U*1.18,Vector3(.29,1.04,.17),c.GOLD)
		var hub = c.drum(body,z*.45+U*RADIUS,.22,.39,c.GOLD,-1,16)
		hub.rotation.x = PI*.5
		var pin = c.drum(body,z*.66+U*RADIUS,.13,.06,RED,-1,12)
		pin.rotation.x = PI*.5
	c.box(body,U*1.61,Vector3(3.7,.2,1.86),NAVY)
	c.box(body,U*1.76,Vector3(3.82,.11,1.97),c.GOLD)
	var enamel = RED if not side_id else Color("127e8f")
	# The drop wells are hollow. Each .71 wide parcel clears its .74
	# opening, including the upright leaves of the two brass hinges.
	c.box(body,U*1.86,Vector3(3.46,.09,1.74),NAVY)
	for side in [-1,1]:
		var z: Vector3 = Z*side
		c.box(body,U*2.31+z*.81,Vector3(3.46,1.,.12),enamel)
		c.box(body,U*2.31+X*side*1.65,Vector3(.16,1.,1.5),enamel)
		c.box(body,U*2.88+z*.85,Vector3(3.65,.16,.19),c.GOLD)
		c.box(body,U*2.88+X*side*1.69,Vector3(.27,.16,1.51),c.GOLD)
		c.box(body,U*2.33+z*.89,Vector3(2.1,.78,.08),c.GOLD)
		c.box(body,U*2.33+z*.95,Vector3(1.98,.66,.045),Color("ffe7b0"))
		for sign in [-1,1]:
			var seam = c.box(body,U*2.4+z*.98+X*sign*.46,Vector3(1.06,.05,.035),RED)
			seam.rotation.z = sign*.48
			var corner: Vector3 = z*.85+X*sign*1.65
			c.drum(body,corner+U*2.55,.102,1.55,c.GOLD,-1,8)
			c.drum(body,corner+U*3.24,.16,.2,c.LIT,-1,8)
		var lamp = c.drum(body,X*side*1.78+U*2.33,.32,.22,c.GOLD,-1,16)
		lamp.rotation.z = PI*.5
		lamp = c.drum(body,X*side*1.92+U*2.33,.235,.09,c.LIT,-1,16)
		lamp.rotation.z = PI*.5
	for i in 5:
		c.box(body,U*2.53+X*(i-2)*.78,Vector3(.038,1.04,1.51),NAVY)
	for i in 3:
		c.box(body,U*2.53+Z*(i-1)*.74,Vector3(3.14,1.04,.042),NAVY)
	for sign in [-1,1]:
		c.box(body,U*3.+Z*sign*.8,Vector3(3.47,.1,.12),NAVY)
		c.box(body,U*3.+X*sign*1.65,Vector3(.18,.1,1.49),NAVY)
	map.Batch.bake_upright(body,c.metal)
	map.Batch.bake(wheel,false,c.metal)
	for j in 8:
		var p := X*(j%4-1.5)*.78+Z*(j/4-.5)*.74
		var parcel = c.group(tram,p+U*3.05)
		var height := .49+.15*(j%3)
		c.box(parcel,U*height*.5,Vector3(.69,height,.64),[RED,Color("12848c"),Color("cd8453")][j%3])
		c.box(parcel,U*height*.5,Vector3(.12,height+.025,.66),GOLD)
		c.box(parcel,U*height*.5,Vector3(.71,height+.03,.11),GOLD)
		map.Batch.bake_upright(parcel,c.metal)
		var bay := [parcel]
		for sign in [-1,1]:
			var hinge = c.group(tram,p+U*3.041+X*sign*.367)
			c.box(hinge,-X*sign*.184,Vector3(.364,.016,.69),NAVY)
			bay.append(hinge)
		if j<4:
			var bell = c.group(tram,p+U*3.05)
			c.drum(bell,U*.065,.30,.13,GOLD,.24,20)
			c.drum(bell,U*.22,.24,.18,Color("12848c"),.18,20)
			c.drum(bell,U*.40,.18,.18,GOLD,.13,20)
			c.drum(bell,U*.53,.13,.08,c.LIT,.07,16)
			c.drum(bell,U*.63,.065,.12,GOLD,-1,12)
			map.Batch.bake_upright(bell,c.metal)
			bay.append(bell)
		cargo.append(bay)
	cars.append([tram,wheel,cargo])

func place(v,n: int) -> Vector3:
	return v.wire.roof(v,n)+U*TRACK

func mast(v,map,n: int):
	var c = map.city
	var body = c.group(root,place(v,n))
	c.drum(body,-U*1.13,.11,.82,c.GOLD,-1,8)
	c.drum(body,-U*.48,.22,.48,NAVY,.37,12)
	c.drum(body,-U*.12,.63,.24,c.GOLD,-1,16)
	map.Batch.bake_upright(body,c.metal)

func link(v,map,a: int,b: int):
	var c = map.city
	var p := place(v,a)
	var q := place(v,b)
	var edge = c.group(root,(p+q)*.5)
	var length := p.distance_to(q)-1.2
	edge.rotation.y = atan2(p.z-q.z,q.x-p.x)
	c.box(edge,-U*.22,Vector3(length,.26,.24),NAVY)
	c.box(edge,-U*.05,Vector3(length,.1,.35),c.GOLD)
	c.box(edge,-U*.39,Vector3(length,.08,.32),c.GOLD)
	for j in range(1,12):
		c.box(edge,X*length*(j/12.-.5)-U*.23,Vector3(.105,.27,.27),RED)
	map.Batch.bake_upright(edge,c.metal)
	rails[b] = edge

func badge(v,map,n: int,k: int,lit := false):
	var c = map.city
	# Three seats between the rail bracket (-.72) and finial (-1.54).
	var body = c.group(root,place(v,n)-U*(.85+.27*k))
	if lit:
		c.drum(body,U*.035,.52,.16,c.LIT,.26,20)
		c.drum(body,-U*.075,.57,.06,c.GOLD,-1,20)
	else:
		c.drum(body,U*.025,.39,.16,[c.GOLD,"54ebed",c.LIT][k],-1,12)
		c.drum(body,-U*.08,.32,.05,NAVY,-1,10)
	map.Batch.bake_upright(body,c.metal)
	flags[28*k+n] = body

func smooth(f: float) -> float:
	f = clampf(f,0.,1.)
	return f*f*(3.-2.*f)

func distance_fraction(s) -> float:
	return P.distance_fraction(s)

func location(v,s) -> Vector3:
	if not s.fleet.has("post"): return place(v,0)
	var w: Dictionary = s.fleet.post
	if not P.active(s): return place(v,w.path[0])
	return place(v,w.path[w.leg]).lerp(place(v,w.path[w.leg+1]),distance_fraction(s))

func bearing(v,a: int,b: int) -> float:
	var d := place(v,b)-place(v,a)
	return atan2(-d.z,d.x)

func sync(v,map,s):
	if not P.open(s):
		if root:
			root.queue_free()
			root = null
			cars.clear()
			cargo = []
			flags.clear()
			tuned.clear()
			rails.clear()
			old.clear()
			completed = -1
			stops = []
			opened = false
			riding = false
		return
	if not root and not opened and not s.fleet.has("post"): return
	if not root:
		root = map.city.group(v.wire.root,Vector3.ZERO)
		for n in 28: mast(v,map,n)
		for side in 2: build(map,side)
	root.visible = not v.inside or (v.close==-10 and opened)
	if not root.visible: return
	var net: Dictionary = s.Wire.tree(s)
	if old!=net:
		for n in net:
			if old.get(n,-1)==net[n]: continue
			if rails.has(n): rails[n].free()
			link(v,map,net[n],n)
		old = net.duplicate()
	if completed!=P.count(s):
		completed = P.count(s)
		if completed:
			for key in s.fleet.post.done:
				if not flags.has(key): badge(v,map,key%28,key/28)
	if tuned.size()!=P.Music.count(s):
		for key in s.fleet.post.bells:
			if not tuned.has(key):
				flags[key].free()
				badge(v,map,key%28,key/28,true)
				tuned[key] = true
	var w: Dictionary = s.fleet.get("post",{})
	var side_id: int = w.path[0]/27 if w else 0
	# Every street is seven lattice intervals. Recomputing pitch from
	# translated endpoints magnifies float rounding by the full mileage.
	var pitch: float = v.east.pos(Vector2i(7,0)).x
	for k in 2:
		var car: Array = cars[k]
		var live: bool = k==side_id and P.active(s)
		car[0].position = location(v,s) if live else place(v,k*27)
		var incoming := P.incoming(s) if live else -1
		var music := live and P.Music.playing(s)
		var unload: int = (1 if music else P.weight(s,incoming)) if incoming>=0 else 0
		var phase := P.phase(s) if live else 0.
		for j in 8:
			var bay: Array = car[2][j]
			var loaded: bool = live and j<w.cargo
			var dropping: bool = loaded and j>=w.cargo-unload
			var lift := 1. if loaded else 0.
			var opening := lift
			if dropping:
				lift = 1.-smooth(P.dwell(s)/.65)
				opening = 1.-smooth((P.dwell(s)-.65)/.35)
			elif loaded and w.leg==0:
				opening = smooth(phase/.035)
				lift = smooth((phase-.035)/.085)
			bay[0].visible = loaded and not music
			bay[0].position.y = 2.04+1.01*lift
			if j<4:
				bay[3].visible = loaded and music
				bay[3].position.y = bay[0].position.y
			bay[1].rotation.z = opening*PI*.5
			bay[2].rotation.z = -opening*PI*.5
		if not live:
			car[1].rotation.z = -fmod((w.mileage[k] if w else 0)*pitch/RADIUS,TAU)
	tram = cars[side_id][0]
	wheel = cars[side_id][1]
	if not w: return
	var path: Array = w.path
	var leg: int = mini(w.leg,path.size()-2)
	var yaw := bearing(v,path[leg],path[leg+1])
	if leg+2<path.size():
		yaw = lerp_angle(yaw,bearing(v,path[leg+1],path[leg+2]),smooth(P.dwell(s)))
	tram.rotation.y = yaw
	wheel.rotation.z = -fmod((w.mileage[side_id]+distance_fraction(s))*pitch/RADIUS,TAU)

func enter(g):
	if not P.open(g.state): return
	opened = true
	bells.opened = false
	if P.Music.ready(g.state) and (not P.active(g.state) or P.Music.playing(g.state)): bells.enter(g.state)
	riding = false
	note = ""
	stops = []
	original = []
	quote_key = []
	fast = P.active(g.state) and g.state.fleet.post.fast
	following = -1
	g.north.sunline.wire.detail = []
	g.north.view_rail(g,-10)
	g.survey.arrive(g)

func tick(v,g):
	if not v.inside or v.close!=-10:
		opened = false
		riding = false
	if not opened:
		heard = -1
		return
	var s = g.state
	if bells.opened: bells.tick(g)
	if riding and following>=0 and P.active(s) and s.fleet.post.path[0]!=following:
		riding = false
		g.north.view_rail(g,-10)
	if riding and not (g.flight and g.flight.is_running()):
		g.focus = v.root.to_global(location(v,s)+U*.5)
		g.update_camera()
	if heard>=0 and P.count(s)>heard:
		g.play_sound(g.LATCH,-11.)
		note = ""
	heard = P.count(s)

func release(v,g,p: Vector2):
	var s = g.state
	note = ""
	if bells.opened: return bells.release(v,g,p,self)
	if not riding and not P.active(s) and P.Music.ready(s) and bells.ENTRY.has_point(p):
		bells.enter(s)
		return
	var compare: bool = not riding and (stops.size()>0 or P.queued(s).size()>0) and ALTERNATE.has_point(p)
	if (SHIFT.has_point(p) or compare) and P.tier(s)>0:
		if P.active(s): P.shift(s)
		fast = not fast
		g.play_sound(g.SEAT,-10.)
		g.save()
		return
	if riding and P.active(s) and p.distance_to(CAR)<135:
		if P.stamp(s,P.incoming(s)):
			g.play_sound(g.SEAT,-10.)
			g.save()
		return
	if riding or RIDE.has_point(p):
		riding = not riding
		following = s.fleet.post.path[0] if P.active(s) else -1
		g.north.view_rail(g,-10)
		return
	if v.wire.BACK.has_point(p):
		v.score.view(g,true)
		return
	if UNDO.has_point(p) and P.queued(s):
		stops = P.queued(s).duplicate()
		P.cancel(s)
		g.save()
		return
	if UNDO.has_point(p) and stops:
		if original:
			stops = original
			original = []
		else:
			var net: Dictionary = s.Wire.tree(s)
			var order := P.compact(net,stops)
			if P.route(net,order).size()>=P.route(net,stops).size(): return
			original = stops
			stops = order
		g.play_sound(g.SEAT,-12.)
		return
	var n: int = v.wire.hit(v,g,p)
	if stops and not P.queued(s):
		for roof in additions:
			var center: Vector2 = v.wire.point(v,g,roof)+Vector2(49,-22)
			if Rect2(center-Vector2(25,20),Vector2(50,40)).has_point(p):
				n = roof
				break
	if n<0: return
	if P.stamp(s,n):
		g.play_sound(g.SEAT,-10.)
		g.save()
		return
	if P.queued(s):
		note = "Tap Edit queue to change the next trip"
		return
	if n in [0,27]:
		if not stops: note = "Pick a numbered roof first"
		elif s.Wire.source(s.Wire.tree(s),stops[0])!=n: note = "Use the highlighted winch"
		elif P.active(s):
			if P.reserve(s,stops):
				stops = []
				original = []
				g.play_sound(g.SEAT,-9.)
				g.save()
		elif P.send(s,stops,fast):
			stops = []
			original = []
			g.play_sound(g.LATCH,-8.)
			g.save()
		else: note = "Finish the current cable or performance"
		return
	if n in stops: stops.erase(n)
	else:
		note = P.problem(s,stops+[n])
		if note: return
		stops.append(n)
	original = []
	g.play_sound(g.SEAT,-12.)

func overlay(v,h) -> Array:
	if bells.opened: return bells.overlay(v,h,self)
	var g = h.game
	var s = g.state
	var net: Dictionary = s.Wire.tree(s)
	var live := P.active(s)
	var job: Dictionary = s.fleet.post if live else {}
	var k := P.tier(s)
	var title := "Night Post   •   %d / 78 deliveries   •   +%d trade"%[P.count(s),P.reward(s)-P.Music.reward(s)]
	var help := "Pick one colour   •   Numbers are weights   •   12 trade each"
	var queue := P.queued(s)
	var draft := queue if queue else stops
	var path := P.route(net,draft)
	var mass := P.mass(s,draft)
	var tint: Color = h.GOLD
	if live:
		var rate: float = s.Honey.rpm(s)*s.Rime.ratio(s)/P.turns_for(s,job.path[0],job.fast,P.legacy(s))
		help = "%d spans left   •   %.2f N·m   •   "%[job.path.size()-job.leg-1,P.load_at(s)]
		if rate<=.001: help += "Stalled   •   Try Reduction"
		elif P.incoming(s)>=0 and not job.mark: help += "Tap car for +4" if riding else "Tap the ring for +4"
		elif job.mark: help += "Stamped   •   +4 on delivery"
		elif path and not queue and not riding: help += "Tap %s to queue"%("E" if path[0] else "W")
		elif not job.cargo: help += "Returning empty"
		else: help += "%d aboard   •   cruise %.1f/min"%[job.cargo,rate]
	elif path:
		tint = v.wire.TINT[path[0]/27]
		help = "Tap %s to send   •   %d halts   •   %.2f N·m"%["E" if path[0] else "W",P.cams(path,draft).count(true)-1,P.demand(s,path[0],mass,fast)]
	elif P.count(s)==P.SIZE: help = "All delivered   •   Open Sky Bells for the next route"
	if not riding: h.panel(65,96,1150,596,Color("081b2cf2"),Color("536579"),24)
	h.panel(528,640,224,46,h.INK,GOLD,12)
	h.label(528,670,"Route map" if riding else "Ride along",17,GOLD,true,224)
	if k:
		h.panel(961,640,228,46,h.INK,GOLD,12)
		h.label(961,670,"Express   ×2" if fast else "Standard   ×1",17,GOLD,true,228)
	if riding:
		if live and job.stops:
			if P.incoming(s)>=0 and not job.mark:
				h.draw_circle(CAR,135.,GOLD,false,3.,true)
				h.draw_arc(CAR,142.,-PI/2,TAU*(1.-P.phase(s))-PI/2,80,h.WHITE,4.,true)
			elif not job.mark:
				var away: int = job.path.find(job.stops[0],job.leg+1)-job.leg-1
				help = "Stamp in %d span%s   •   Tap the car when the ring turns gold"%[away,"" if away==1 else "s"]
				h.draw_circle(CAR,135.,Color(h.WHITE,.35),false,2.,true)
		return [title,help if live else "Tap to return to the map"]
	var action := "Sky Bells" if not live and P.Music.ready(s) else "Edit queue" if queue else "Undo sort" if original else ""
	if not action and stops.size()>1:
		var saved := path.size()-P.route(net,P.compact(net,stops)).size()
		if saved>0: action = "Save %d spans"%saved
	if action:
		h.panel(274,640,217,46,h.INK,GOLD,12)
		h.label(274,670,action,17,GOLD,true,217)
	h.panel(88,640,168,46,h.INK,h.EDGE,12)
	h.label(88,670,"Skywire",17,h.WHITE,true,168)
	if not path:
		h.label(103,137,"Night Post",24,GOLD,true)
		if live and P.incoming(s)>=0 and net.get(job.path[job.leg],-1)==P.incoming(s):
			h.label(79,157,"Return   +6 on delivery",14,CYAN,false,206)
	h.label(320,136,"Round %d   •   %s"%[k+1,P.NAMES[k]],18,h.WHITE)
	h.label(641,136,("Queued" if queue else "Next load")+"   %d / %d"%[mass,P.capacity(s)],17,tint)
	var summary := "Tap a roof to pack"
	if P.count(s)==P.SIZE: summary = "%d stamps   •   %d returns"%[s.fleet.post.seals,s.fleet.post.get("returns",0)]
	elif path:
		var key := [path,draft.duplicate(),fast,k,s.drive,s.governor,s.couplings[4],s.Honey.gear(s),P.legacy(s),P.count(s),live,not queue.is_empty()]
		if key!=quote_key:
			quote_key = key
			premium = P.RETURN_PAY*P.returns(net,draft)
			additions = {} if queue else P.additions(s,draft)
			if k:
				var alt := P.estimate(s,path,draft,not fast)
				other = ("Standard" if fast else "Express")+"   "+("~%d s"%ceili(alt) if is_finite(alt) else "Stall")
			var eta := P.estimate(s,path,draft,fast)
			quote = "%d spans   •   "%(path.size()-1)+("~%d s"%ceili(eta) if is_finite(eta) else "Stalled")
		summary = quote
		h.label(100,136,"+%d trade"%(12*draft.size()+premium),19,GOLD,true,165)
		if premium: h.label(79,157,"Return bonus   +%d"%premium,14,CYAN,false,206)
		if k:
			h.panel(768,640,176,46,h.INK,h.EDGE,12)
			h.label(758,669,other,16,h.WHITE,false,196)
		if additions and not live:
			help = "Send %s   •   %.2f N·m   •   "%["E" if path[0] else "W",P.demand(s,path[0],mass,fast)]
			help += "+0 spans   +6 trade" if 0 in additions.values() else "Badges show extra spans"
	h.label(892,136,summary,17,h.WHITE,false,238)
	var points := PackedVector2Array()
	for n in 28: points.append(v.wire.point(v,g,n))
	var lines := [PackedVector2Array(),PackedVector2Array()]
	var ties := PackedVector2Array()
	for n in net:
		var group := int(s.Wire.source(net,n)/27)
		lines[group].append(points[n])
		lines[group].append(points[net[n]])
		var across := points[n].direction_to(points[net[n]]).orthogonal()*7.
		for j in range(3,10):
			var mid := points[n].lerp(points[net[n]],j/12.)
			ties.append(mid-across)
			ties.append(mid+across)
	h.draw_multiline(ties,Color("48546a"),2.)
	for side in 2:
		if lines[side]:
			h.draw_multiline(lines[side],Color("30415b"),12.)
			h.draw_multiline(lines[side],Color(v.wire.TINT[side],.65),2.)
	for route in [job.path.slice(job.leg) if live else [],path]:
		if not route: continue
		var trace := PackedVector2Array()
		for n in route: trace.append(points[n])
		h.draw_polyline(trace,h.WHITE if route==path else Color("ff7979"),4.)
	for n in 28:
		var p := points[n]
		var color: Color = v.wire.TINT[s.Wire.source(net,n)/27]
		var pump := n in [0,27]
		var done := P.delivered(s,n)
		if done: color = GOLD if s.fleet.post.done[k*28+n] else Color("648096")
		if path and not queue and not pump and not done and n not in draft and not P.pending(s,n):
			if additions.has(n):
				var extra: int = additions[n]
				var ink: Color = CYAN if not extra else h.WHITE
				h.panel(p.x+28,p.y-35,42,25,NAVY,ink,8)
				h.label(p.x+28,p.y-17,"+%d"%extra,15,ink,true,42)
			else: color = Color("546379")
		var radius := 30. if pump else 22.
		if pump or done:
			v.duet.dot(h,p,radius+5.,color)
			v.duet.dot(h,p,radius+4.,NAVY)
		if P.incoming(s)==n and not job.mark:
			v.duet.dot(h,p,34.,GOLD)
			v.duet.dot(h,p,30.,NAVY)
		if (path and path[0]==n) or n in draft or p.distance_to(h.mouse)<39.:
			v.duet.dot(h,p,radius+6.,h.WHITE)
			v.duet.dot(h,p,radius+3.,NAVY)
		v.duet.dot(h,p,radius,color)
		v.duet.dot(h,p,radius-2.5,RED if P.pending(s,n) else NAVY)
		if n in draft: v.duet.dot(h,p+Vector2(24,-22),13.,h.WHITE)
	for n in 28:
		var p := points[n]
		var sealed: bool = P.delivered(s,n) and s.fleet.post.done[k*28+n]
		var text := "W" if n==0 else "E" if n==27 else "✦" if sealed else "✓" if P.delivered(s,n) else str(P.weight(s,n))
		h.label(p.x-29,p.y+7,text,20,GOLD if sealed else h.FAINT if P.delivered(s,n) else h.WHITE,true,58)
		if n in draft: h.label(p.x+10,p.y-17,str(draft.find(n)+1),15,NAVY,true,28)
	if live:
		var lead := points[job.path[job.leg]].lerp(points[job.path[job.leg+1]],distance_fraction(s))
		var badge_pos := lead+Vector2(0,-32)
		h.draw_line(lead,badge_pos,GOLD,2.)
		h.draw_rect(Rect2(badge_pos-Vector2(14,10),Vector2(28,20)),GOLD)
		h.draw_rect(Rect2(badge_pos-Vector2(12,8),Vector2(24,16)),RED)
		h.draw_polyline(PackedVector2Array([badge_pos+Vector2(-12,-7),badge_pos+Vector2(0,2),badge_pos+Vector2(12,-7)]),GOLD,2.)
	return [title,note if note else help]
