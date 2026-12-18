extends RefCounted
const P = preload("res://post.gd")
const M = P.Music
const NOTES := [
	preload("res://audio/sky_bell0.wav"),
	preload("res://audio/sky_bell1.wav"),
	preload("res://audio/sky_bell2.wav"),
	preload("res://audio/sky_bell3.wav"),
	preload("res://audio/sky_bell4.wav"),
	preload("res://audio/sky_bell5.wav"),
]
const GOLD := Color("ffd07c")
const INK := Color("0a1c30")
const MINT := Color("64f1d9")
const RIDE := Rect2(756,640,175,46)
const BACK := Rect2(88,640,168,46)
const ENTRY := Rect2(274,640,217,46)
var opened := false
var beat := 0
var order := []
var heard := -1
var message := ""
var cache_key := []
var matches := []
var available := []

func enter(s):
	opened = true
	beat = 0
	order = []
	message = ""
	heard = M.count(s)
	cache_key = []

func tick(g):
	var s = g.state
	if M.count(s)>heard:
		var w: Dictionary = s.fleet.post
		g.play_sound(NOTES[w.last_note],-2.)
		message = ""
	heard = M.count(s)

func slot(i: int) -> Rect2:
	return Rect2(329+67*i,640,57,46)

func point(v,g,n: int) -> Vector2:
	var center: Vector2 = v.wire.point(v,g,n)
	center.y = 392.+(center.y-399.)*.965
	return center

func release(v,g,p: Vector2,d):
	var s = g.state
	message = ""
	if d.SHIFT.has_point(p):
		if M.playing(s): P.shift(s)
		d.fast = not d.fast
		g.play_sound(g.SEAT,-12.)
		g.save()
		return
	if d.riding or RIDE.has_point(p):
		d.riding = not d.riding
		g.north.view_rail(g,-10)
		return
	if BACK.has_point(p):
		if M.playing(s): g.north.sunline.score.view(g,true)
		else: opened = false
		return
	if M.playing(s) or M.count(s)==M.SIZE: return
	for i in 6:
		if slot(i).has_point(p):
			if i!=beat and order:
				message = "Tap the first stop to clear the phrase before changing beat"
				return
			beat = i
			g.play_sound(NOTES[i],-16.)
			return
	var n := -1
	for i in 28:
		if point(v,g,i).distance_to(p)<42.:
			n = i
			break
	if n<0: return
	if n in [0,27]:
		if not order: message = "Pick a ringed bell first"
		elif s.Wire.source(s.Wire.tree(s),order[0])!=n: message = "Use the highlighted winch"
		elif M.send(s,order,beat,d.fast):
			order = []
			g.play_sound(g.LATCH,-11.)
			g.save()
		else: message = "Finish the other job first"
		return
	if n in order:
		order.resize(order.find(n))
		g.play_sound(g.SEAT,-13.)
		return
	message = M.problem(s,order+[n],beat)
	if message: return
	order.append(n)
	g.play_sound(NOTES[M.target(M.movement(s),n)],-13.)

func overlay(v,h,d) -> Array:
	var g = h.game
	var s = g.state
	var m := M.movement(s)
	var live := M.playing(s)
	var w: Dictionary = s.fleet.post
	var net: Dictionary = s.Wire.tree(s)
	var complete := M.count(s)==M.SIZE
	var path: Array = w.path.slice(w.leg) if live else P.route(net,order)
	var title := "Sky Bells   •   %d / 78   •   +%d trade"%[M.count(s),M.reward(s)]
	var help := "Choose a start beat to light matching bells, then tap a bell"
	var hand := float(beat)
	if live:
		hand = w.beat+M.step(m,path[0],path[1])*P.distance_fraction(s)
		help = "%d spans left   •   %.2f N·m   •   "%[path.size()-1,P.load_at(s)]
		if s.Honey.rpm(s)<.001: help += "Stopped   •   Try Reduction"
		elif not w.cargo: help += "Returning home"
		else: help += "Next strike on beat %d"%(1+M.target(m,w.stops[0]))
	elif complete: help = "All three movements restored   •   %d linked strikes"%w.harmony
	elif order:
		help = "Tap %s to play   •   %.2f N·m   •   +%d trade"%["E" if path[0] else "W",P.demand(s,path[0],order.size(),d.fast),26*order.size()-8]
	if not d.riding: h.panel(65,96,1150,596,Color("07192af5"),Color("536579"),24)
	h.panel(756,640,175,46,h.INK,GOLD,12)
	h.label(756,670,"Route map" if d.riding else "Ride along",17,GOLD,true,175)
	h.panel(961,640,228,46,h.INK,GOLD,12)
	h.label(961,670,"Express   ×2" if d.fast else "Standard   ×1",17,GOLD,true,228)
	if d.riding: return [title,help if live else "Tap to return to the map"]
	h.panel(88,640,168,46,h.INK,h.EDGE,12)
	h.label(88,670,"Skywire" if live else "Night Post",17,h.WHITE,true,168)
	h.label(104,137,"Sky Bells",24,GOLD,true)
	h.label(303,136,"%d   •   %s"%[m+1,M.TITLES[m]],19,h.WHITE,true)
	h.label(574,136,M.RULES[m],17,MINT)
	h.label(903,136,"%d linked strikes"%w.harmony if complete else "%d / 4 bells   •   %d spans"%[w.cargo if live else order.size(),maxi(path.size()-1,0)],17,h.WHITE)
	h.label(264,670,"Beat" if live else "Start",16,h.FAINT,true,62)
	var key := [order.duplicate(),beat,M.count(s),live]
	if cache_key!=key:
		cache_key = key
		matches.clear()
		available.clear()
		if not live and not complete:
			for n in range(1,27):
				if not order and not M.done(s,n): available.append(M.setting(s,[n]))
				if not M.problem(s,order+[n],beat): matches.append(n)
	if not live and not order and not complete and not matches:
		help = "Choose a lit start beat to reach the remaining bells"
	for i in 6:
		var r := slot(i)
		var lit := posmod(roundi(hand),6)==i
		var option := i in available
		h.panel(r.position.x,640,57,46,GOLD if lit else h.INK,GOLD if lit else MINT if option else h.EDGE,12)
		h.label(r.position.x,670,str(i+1),20,INK if lit else MINT if option else h.FAINT,true,57)
	var points := PackedVector2Array()
	for n in 28: points.append(point(v,g,n))
	for n in net:
		var c: Color = v.wire.TINT[s.Wire.source(net,n)/27]
		h.draw_line(points[n],points[net[n]],Color(c,.36),6.,true)
	if path.size()>1:
		var trace := PackedVector2Array()
		for n in path: trace.append(points[n])
		h.draw_polyline(trace,GOLD,4.,true)
	for n in 28:
		var p := points[n]
		var pump := n in [0,27]
		var done := M.done(s,n)
		var chosen: bool = n in order or (live and n in w.stops) or (pump and path and n==(w.path[0] if live else path[0]))
		var color: Color = v.wire.TINT[s.Wire.source(net,n)/27]
		if chosen or n in matches:
			v.duet.dot(h,p,40.,Color(GOLD if chosen else MINT,.12))
			h.draw_circle(p,37.,GOLD if chosen else MINT,false,3.,true)
		v.duet.dot(h,p,30.,GOLD if done or chosen else color)
		v.duet.dot(h,p,28.,INK if not done else Color("15454c"))
		var note := M.target(m,n)
		if not pump:
			for j in 6:
				var a := Vector2.UP.rotated(j*TAU/6.)
				v.duet.dot(h,p+a*22.,4. if j==note else 2.,GOLD if j==note else Color("55778d"))
		var text := "W" if n==0 else "E" if n==27 else "✓" if done else str(note+1)
		h.label(p.x-20,p.y+7,text,20,GOLD if chosen or done else h.WHITE,true,40)
		if n in order:
			v.duet.dot(h,p+Vector2(28,-25),12.,GOLD)
			h.label(p.x+16,p.y-20,str(order.find(n)+1),15,INK,true,24)
	if live:
		var pos := points[path[0]].lerp(points[path[1]],P.distance_fraction(s))+Vector2(0,-42)
		v.duet.dot(h,pos,17.,GOLD)
		v.duet.dot(h,pos,14.,INK)
		h.draw_line(pos,pos+Vector2.UP.rotated(hand*TAU/6.)*12.,MINT,3.,true)
	return [title,message if message else help]
