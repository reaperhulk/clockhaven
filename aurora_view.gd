extends RefCounted
const A = preload("res://aurora.gd")
const M = preload("res://metalwork.gd")
const SHUTTER = preload("res://audio/shutter.wav")
const REEL = preload("res://audio/reel.wav")
# G major pentatonic. Across a row the sleeves shorten to the right.
# Stagger the rows so vertical and horizontal moves both change note.
const SEMITONES := [0,2,4,7, 2,4,7,9, 4,7,9,12, 2,4,7,9, 0,2,4,7, 4,7, 7,9, 12]
const BACK := Rect2(50,119,168,49)
const SEND := Rect2(1056,119,178,49)
const CLEAR := Rect2(50,183,168,46)
const OFFSET := Vector3(10.2,5.35,0.)
var pads := PackedVector3Array()
var markers := true
var held := -1
var touched := -1
var seen := -1
var pulse := -1
var note := ""

func mesh(v,key: int) -> Mesh:
	var m := M.new()
	if key==17:
		m.ring(.59,1.21,.225,.09,Color("ffc249"),24)
		for j in 8:
			var first := m.vertices.size()
			m.disk(.12,.32,.1,Color("ffeda0"),6,false)
			v.shift(m,first,Vector3.RIGHT.rotated(Vector3.UP,j*TAU/8)*.94)
	elif key==15:
		m.disk(.105,-1.34,2.68,v.GOLD,12,false)
		m.disk(.68,-.13,.18,v.JADE,16,false)
		m.ring(.50,.73,.065,.23,v.GOLD,16)
		m.disk(.50,.08,.26,Color("a0fcff"),12,false)
	else:
		m.bar(0,0.,1.,.24,0.,.12,Color("faac52"))
		m.bar(0,0.,1.,.13,.09,.06,Color("c6ffef"))
	return m.bake()

func build(v,c,s):
	var d: Dictionary = s.fleet.beacons.aurora
	for k in d.routes.size()+1:
		v.add(c,15,Transform3D(Basis.IDENTITY,pads[A.ORDER[k]]))
		if k>0 and A.earned(d,k-1): v.add(c,17,Transform3D(Basis.IDENTITY,pads[A.ORDER[k]]))
	var used := {}
	for route in d.routes+d.get("extras",{}).values():
		for k in route.size()-1:
			var a: int = mini(route[k],route[k+1])
			var b: int = maxi(route[k],route[k+1])
			if used.has(25*a+b): continue
			used[25*a+b] = true
			var z := pads[b]-pads[a]
			var x := Vector3.UP.cross(z).normalized()
			v.add(c,16,Transform3D(Basis(x,Vector3.UP,z),pads[a]))

func point(v,g,k: int) -> Vector2:
	return g.screen_point(v.root.to_global(pads[k]))

func hit(v,g,p: Vector2) -> int:
	for k in pads.size():
		if point(v,g,k).distance_to(p)<26: return k
	return -1

func press(v,g,p: Vector2):
	held = -1
	touched = -1
	note = ""
	if g.state.Beacons.High.active(g.state): return
	if BACK.has_point(p): held = 0
	elif SEND.has_point(p): held = 5 if A.current(g.state)==A.SIZE else 1
	elif CLEAR.has_point(p): held = 2
	elif A.current(g.state)==A.SIZE:
		touched = hit(v,g,p)
		if markers and touched>=0: held = 4
	elif hit(v,g,p)>=0:
		held = 3
		drag(v,g,p)

func drag(v,g,p: Vector2):
	if held!=3: return
	var k := hit(v,g,p)
	if k<0 or touched==k: return
	touched = k
	var s = g.state
	var i := A.current(s)
	if i==A.SIZE: return
	var path: Array = s.fleet.beacons.aurora.path
	if k==path.back(): return
	var undo := k in path
	if A.extend(s,k):
		note = ""
		g.play_sound(REEL if undo else g.SEAT,-12.,p.x)
	elif k==A.ORDER[i+1] and A.count(s)==A.SIZE and A.JOBS[i][2] not in path:
		note = "Visit the gold star before the arrow"
	elif A.ORDER.find(k)>i+1: note = "Dark relay   •   Connect the gold destination first"
	elif not A.adjacent(path.back(),k): note = "Follow a lit guide from the loose end"
	elif path.size()>=A.JOBS[i][1]: note = "Out of wire   •   Tap an earlier relay to unwind"
	else: note = "Visit the numbered stops in order"

func release(v,g,p: Vector2):
	if held==3: drag(v,g,p)
	var pick := held
	held = -1
	var s = g.state
	if pick<0 or s.Beacons.High.active(s): return
	if pick==0 and BACK.has_point(p):
		if not A.cancel(s) and A.leave(s): g.north.view_rail(g,-13)
	elif pick==5 and SEND.has_point(p):
		markers = not markers
		return
	elif pick==4 and touched==hit(v,g,p) and A.hunt(s,A.ORDER.find(touched)-1):
		g.play_sound(g.LATCH,-12.,p.x)
	elif pick==1 and SEND.has_point(p) and A.start(s):
		note = ""
		seen = A.current(s)
		pulse = 0
		g.play_sound(g.LATCH,-9.)
	elif pick==2 and CLEAR.has_point(p) and A.current(s)<A.SIZE:
		if s.fleet.beacons.aurora.path.size()>1 and A.extend(s,A.JOBS[A.current(s)][0]):
			g.play_sound(REEL,-12.,p.x)
	g.save()

func tick(v,g):
	var s = g.state
	var d: Dictionary = s.fleet.beacons.aurora
	if s.Beacons.High.active(s):
		# Restoring a moving or stalled route establishes the current leg
		# silently. Only a forward crossing should sound a shutter.
		var resumed := seen<0
		seen = A.current(s)
		var j := mini(floori(A.position(s)),d.path.size()-2)
		if not resumed and j>pulse:
			var k: int = d.path[j]
			g.play_sound(SHUTTER,-11.,point(v,g,k).x,pow(2.,SEMITONES[k]/12.))
		pulse = j
	elif seen>=0:
		if d.get("extras",{}).has(seen):
			note = "Star recovered   •   +%d trade"%A.BONUS
		else:
			note = "Relay lit   •   +%d trade   •   Start at the mint ring"%A.reward(seen,d.routes[seen])
		seen = -1
		g.play_sound(g.BELL,-9.)
		g.save()

func overlay(v,c,h) -> Array:
	var g = h.game
	var s = g.state
	var d: Dictionary = s.fleet.beacons.aurora
	var i := A.current(s)
	var live: bool = s.Beacons.High.active(s)
	var path: Array = d.path
	var hunt := d.has("hunt")
	c.button(h,BACK,"All clocks" if hunt else "Starfall",not live)
	if i==A.SIZE:
		var left := 0
		var total := 0
		for k in A.SIZE:
			if A.JOBS[k][2]<0: continue
			total += 1
			if not A.missing(d,k): continue
			left += 1
			if not markers: continue
			var marker := point(v,g,A.ORDER[k+1])
			h.draw_circle(marker,21,h.INK)
			h.ring(marker,21,h.GOLD)
			h.label(marker.x-23,marker.y+7,"★",22,h.GOLD,true,46)
		var title := "All 25 clocks linked   •   %d / %d stars"%[total-left,total]
		var hint := "Tap a star to add a route for 250 trade" if left else "Every light pipe challenge complete"
		if left:
			c.button(h,SEND,"Hide stars" if markers else "Show stars",true)
			if not markers: hint = "Show stars to revisit the missed routes"
			elif note.begins_with("Star recovered"): hint = note
		elif note.begins_with("Star recovered"): hint = "Final star   •   +250 trade   •   All challenges complete"
		return [title,hint]
	var job: Array = A.JOBS[i]
	var goal: int = A.ORDER[i+1]
	var ready := A.valid(i,path)
	var pos := A.position(s) if live else 0.
	var points := PackedVector2Array()
	for k in 25: points.append(point(v,g,k))
	var shade := Color("03152688")
	var clear := Color(shade,0.)
	h.draw_polygon(PackedVector2Array([Vector2(0,114),Vector2(1280,114),Vector2(1280,180),Vector2(0,180)]),PackedColorArray([clear,clear,shade,shade]))
	h.draw_rect(Rect2(0,180,1280,430),shade)
	h.draw_polygon(PackedVector2Array([Vector2(0,610),Vector2(1280,610),Vector2(1280,664),Vector2(0,664)]),PackedColorArray([shade,shade,clear,clear]))
	for edge in A.EDGES:
		var a: int = edge[0]
		var b: int = edge[1]
		if A.ORDER.find(a)>i+1 or A.ORDER.find(b)>i+1: continue
		h.draw_line(points[a],points[b],h.INK,8.,true)
		h.draw_dashed_line(points[a],points[b],h.FAINT,2.,7.,true,true)
	for j in path.size()-1:
		var a := points[path[j]]
		var b := points[path[j+1]]
		h.draw_line(a,b,h.INK,10.,true)
		h.draw_line(a,b,h.GOLD,5.,true)
		if pos>j: h.draw_line(a,a.lerp(b,minf(1.,pos-j)),h.MINT,6.,true)
	if held==3 and not ready: h.draw_line(points[path.back()],g.north.pointer,Color(h.GOLD,.7),3.,true)
	for n in i+2:
		var k: int = A.ORDER[n]
		var p := points[k]
		var label := ""
		if k==job[0]: label = "S"
		elif k==goal: label = "→"
		elif k==job[2]: label = "★"
		elif job.find(k,3)>=3: label = str(job.find(k,3)-2)
		var col: Color = h.MINT if k in path else h.GOLD if label else h.FAINT
		var r := 21. if label else 14.
		h.draw_circle(p,r,h.INK)
		h.ring(p,r,col)
		if label: h.label(p.x-23,p.y+7,label,20,col,true,46)
		else: h.draw_circle(p,6,col)
		if not live and k==path.back(): h.ring(p,r+5,h.MINT)
	if live:
		var j := mini(floori(pos),path.size()-2)
		var beam := points[path[j]].lerp(points[path[j+1]],pos-j)
		h.draw_circle(beam,19,Color(h.MINT,.35))
		h.draw_circle(beam,10,h.WHITE)
		h.draw_arc(points[path[j]],27,-PI/2,-PI/2+TAU*(pos-j),48,h.MINT,3.,true)
	var tip := "Drag from S to the arrow   •   Tap an earlier relay to unwind"
	if job.size()>3: tip = "Pass the numbers in order   •   Tap a relay to unwind"
	if job[2]>=0: tip = "Numbers in order   •   Optional star adds 250 trade"
	if hunt: tip = "Visit the star and follow the numbers in order"
	if note: tip = note
	var button := "Send light"
	if ready: button = "Send   +%d"%(A.BONUS if hunt else A.reward(i,path))
	if live:
		button = "Sending   %d%%"%(100*s.Beacons.High.progress(s))
		tip = "Each leg takes a quarter turn of its starting shaft" if s.speed>0 else "Stalled   •   Shift to reduction"
	c.button(h,SEND,button,ready and not live)
	c.button(h,CLEAR,"Unwind",not live and path.size()>1)
	var drive: Vector3 = s.Rain.forecast(s,0. if live else A.load_for(s,path))
	var shaft: int = path[mini(floori(pos),path.size()-2)] if live else path.back()
	var rpm: float = s.Honey.rpm(s)*A.ratio(s,shaft)
	h.panel(242,119,790,49,h.INK,h.EDGE,12)
	h.label(242,151,"Wire %d / %d     •     Load %.1f / %.1f N·m     •     Shaft %.1f RPM"%[path.size()-1,job[1],drive.x,drive.y,rpm],20,h.WHITE,true,790)
	if hunt: return ["Star hunt   •   Route %d"%(i+1),tip]
	return ["Aurora   •   Route %d / 24"%(i+1),tip]
