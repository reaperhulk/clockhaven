extends RefCounted
const P = preload("res://procession.gd")
const NOTES = preload("res://skybells_view.gd").NOTES
const ENTRY := Rect2(89,188,151,47)
var inside := false
var held := -1
var heard := {}
var focus := -1
var message := ""
var seen := -1
var lever := -1

func enter():
	inside = true
	held = -1
	focus = -1
	heard.clear()
	message = ""

# The starting and receiving shaft positions share the actual loom centres.
func pin(line,v,g,i: int,right: bool) -> Vector2:
	var pair := P.B.ends(i)
	var y: float = 14.+.67*(line.street(pair.x)%2)
	var local: Vector3 = line.bridge.origin(line,v,pair[int(right)])+Vector3.UP*y
	return g.screen_point(v.root.to_global(local))

func source(line,v,g,r: int,back: bool) -> Vector2:
	var t := P.track(g.state,r)
	var i := P.street(r,t.get("done",0)+int(t.has("live")),back)
	return pin(line,v,g,i,back)

func hit(line,v,g,p: Vector2) -> int:
	var nearest := 21.
	var result := -1
	for r in P.ROWS:
		var t := P.track(g.state,r)
		if not t.has("queue") and not P.ready(g.state,r): continue
		for side in 2:
			if t.has("back") and t.back!=bool(side): continue
			var gap := source(line,v,g,r,bool(side)).distance_to(p)
			if gap<nearest:
				nearest = gap
				result = 2*r+side
	return result

func midpoint(line,v,g,i: int) -> Vector2:
	return pin(line,v,g,i,false).lerp(pin(line,v,g,i,true),.5)

func clutch_box(index: int) -> Rect2:
	return Rect2(45,402+index*62,164,53)

func press(line,v,g,p: Vector2):
	message = ""
	held = -1
	lever = -1
	var index := 0
	for r in P.ROWS:
		var t := P.track(g.state,r)
		if not t.has("live"): continue
		if clutch_box(index).has_point(p):
			lever = t.live.id
			return
		index += 1
	held = hit(line,v,g,p)
	if held<0:
		var i: int = line.street_at(v,g,p)
		for r in P.ROWS:
			var t := P.track(g.state,r)
			if not t.has("live") or t.live.id!=i: continue
			focus = r
			if p.distance_to(midpoint(line,v,g,i))<=24. and P.trim(g.state,r):
				g.play_sound(g.SEAT,-9.)
				g.save()
				message = "Counterweight engaged   •   40% less load on this reader"

func release(line,v,g,p: Vector2):
	if lever>=0:
		var target := lever
		lever = -1
		var index := 0
		for row in P.ROWS:
			var entry := P.track(g.state,row)
			if not entry.has("live"): continue
			if entry.live.id==target and clutch_box(index).has_point(p) and P.clutch(g.state,row):
				focus = row
				g.play_sound(g.LATCH,-12.)
				g.save()
				return
			index += 1
		return
	var id := held
	held = -1
	if id<0: return
	var s = g.state
	var r := id/2
	var back := bool(id%2)
	var t := P.track(s,r)
	if t.has("queue"):
		if hit(line,v,g,p)==id and P.cancel(s,r):
			message = "Reservation returned   •   500M brass"
			g.save()
		return
	if not P.ready(s,r): return
	var i := P.street(r,P.next(s,r),back)
	if p.distance_to(pin(line,v,g,i,not back))>30. and hit(line,v,g,p)!=id: return
	var queued := t.has("live")
	if P.send(s,r,back):
		focus = r
		g.play_sound(g.LATCH,-12.)
		g.save()
		if queued: message = "Next street reserved   •   +30 trade on arrival"
	else: message = "Need 500M brass" if s.brass<P.COST else "Finish the current job first"

func position(d,s,t: Dictionary) -> Vector3:
	var b: Dictionary = d.links[t.live.id]
	return d.path(b,P.distance(s,t.live)+(b.back if t.back else 0.))

func tick(g):
	var s = g.state
	if seen!=P.count(s):
		seen = P.count(s)
		message = ""
	if not P.active(s): return
	if focus<0 or not P.track(s,focus).has("live"):
		for r in P.ROWS:
			if P.track(s,r).has("live"):
				focus = r
				break
	var t := P.track(s,focus)
	var i: int = t.live.id
	var point := position(g.north.sunline.line.bridge,s,t)
	var last := -1
	for j in 7:
		var k := 6-j if t.back else j
		var x: float = s.Song.note_x(k)
		if (point.x<=x if t.back else point.x>=x): last = k
	if heard.get(i,-1)==last: return
	heard[i] = last
	if last<0: return
	var played := 0
	for layer in 3:
		var n := i*3+layer
		var row: int = s.Song.part(s,n)[last]
		var low: bool = s.Song.low(s,n)
		var bit := 1<<(row+4*int(low))
		if played&bit: continue
		g.play_chime(layer,NOTES[4-row],-6. if layer==2 else -10.,low)
		played |= bit

func overlay(line,v,h) -> Array:
	var g = h.game
	var s = g.state
	var current := hit(line,v,g,h.mouse)
	var selected := held if held>=0 else current
	var info := "Drag a gold ring to the next shaft   •   500M brass"
	if P.active(s): info = "Gold starts or extends a row   •   Tap a white ring to cancel"
	if message: info = message
	var cleared := 0
	var hot_count := 0
	var parked := 0
	var index := 0
	for r in P.ROWS:
		var t := P.track(s,r)
		if t.get("done",0)==P.length_of(r): cleared += 1
		if t.has("live"):
			var i: int = t.live.id
			var a := pin(line,v,g,i,t.back)
			var b := pin(line,v,g,i,not t.back)
			var link: Dictionary = line.bridge.links[i]
			var local: Vector3 = link.node.position+position(line.bridge,s,t)+Vector3.UP*link.loom.y
			var at: Vector2 = g.screen_point(v.root.to_global(local))
			var mid := a.lerp(b,.5)
			var paused: bool = t.live.has("park")
			if paused: parked += 1
			var box := clutch_box(index)
			index += 1
			var color = h.GOLD if paused else h.MINT
			h.panel(box.position.x,box.position.y,164,53,h.INK,color if paused or box.has_point(h.mouse) else h.EDGE,10)
			h.label(45,box.position.y+21,("Resume" if paused else "Park")+" row %d"%(r+1),15,color,true,164)
			var load_nm: float = t.live.load*s.Honey.ratio(s.Honey.gear(s))
			h.label(45,box.position.y+42,("Add " if paused else "Free ")+"%.2f N·m"%load_nm,14,h.WHITE,false,164)
			var ready := P.can_trim(s,t.live)
			if ready: hot_count += 1
			h.draw_line(a,at,h.INK,7.,true)
			h.draw_line(a,at,h.MINT,3.,true)
			if not paused and not t.live.get("trim",false):
				h.draw_circle(mid,16.,h.INK,false,6.,true)
				h.draw_circle(mid,16.,h.MINT if ready else h.FAINT,false,3. if ready else 1.5,true)
			h.draw_circle(at,10.,h.INK)
			h.draw_circle(at,7.,h.GOLD if r==focus else h.MINT)
			if paused:
				h.draw_rect(Rect2(at-Vector2(10,10),Vector2(20,20)),h.INK)
				for dx in [-5,2]: h.draw_rect(Rect2(at+Vector2(dx,-7),Vector2(3,14)),h.GOLD)
			if r==focus: h.draw_circle(at,12.,h.WHITE,false,1.5,true)
		if not t.has("queue") and not P.ready(s,r): continue
		for side in 2:
			var back := bool(side)
			if t.has("back") and t.back!=back: continue
			var a := source(line,v,g,r,back)
			var hot := selected==2*r+side
			var ink = h.WHITE if t.has("queue") or hot else h.GOLD
			h.draw_circle(a,13.,h.INK)
			h.draw_circle(a,11.,ink,false,2.5,true)
			var sign := -1. if back else 1.
			if t.has("queue"): h.draw_rect(Rect2(a-Vector2(4,4),Vector2(8,8)),ink)
			else: h.draw_polyline(PackedVector2Array([a+Vector2(-3*sign,-5),a+Vector2(4*sign,0),a+Vector2(-3*sign,5)]),ink,2.,true)
			if hot:
				var i := P.street(r,P.next(s,r),back)
				var b := pin(line,v,g,i,not back)
				h.draw_circle(b,14.,h.MINT,false,2.,true)
				if held>=0: h.draw_line(a,h.mouse,h.WHITE,2.,true)
				var j := P.job(s,i,t.has("live"),back)
				info = "Cancel reservation   •   Refund 500M" if t.has("queue") else "%s   •   +%d trade   •   500M brass"%["Reserve" if t.has("live") else "Start",j.bonus]
				if not t.has("queue"):
					var pitch: int = s.Song.part(s,i*3+2)[0 if back else 6]
					info += "   •   Ends on "+["E","D","B","A"][pitch]
	if P.active(s):
		h.panel(89,249,151,138,h.INK,h.EDGE,10)
		h.label(89,277,"Line load",15,h.FAINT,false,151)
		h.label(89,306,"%.2f N·m"%s.North.cam_load(s),18,h.MINT,true,151)
		if focus>=0 and P.track(s,focus).has("live"):
			var speed: float = s.Honey.rpm(s)*TAU/60.*P.track(s,focus).live.rate
			var paused: bool = P.track(s,focus).live.has("park")
			if paused: speed = 0.
			h.label(89,338,"Row %d   •   %s"%[focus+1,"Parked" if paused else "Listening"],14,h.FAINT,false,151)
			h.label(89,367,"%.2f m/s"%speed,18,h.GOLD,true,151)
		if hot_count and selected<0: info = "Tap a mint ring to lighten the reader by 40%"
	if P.count(s)==33: info = "All eight rows joined   •   +%d trade"%P.reward(s)
	elif parked and parked==P.running(s): info = "All readers parked   •   Resume a row to continue"
	elif P.active(s) and s.Honey.rpm(s)<.001:
		if not s.couplings[4]: info = "Reconnect the line   •   1 for Reduction"
		elif s.North.forecast(s,s.couplings[4]).y<=0.:
			var deficit: float = s.North.cam_load(s)-s.North.forecast(s,s.couplings[4]).x
			var shift := "Reduction [1]" if s.North.forecast(s,1).y>0. else "Torque [X]" if s.drive else ""
			info = "Stalled   •   Park rows to free over %.2f N·m"%maxf(0.,deficit)
			if shift: info += " or use "+shift
	elif parked and not hot_count and selected<0: info = "Paused readers keep their place   •   Resume when ready"
	return ["Procession   •   %d / 33 streets   •   %d / 8 rows   •   %d engaged   •   %d parked"%[P.count(s),cleared,P.running(s)-parked,parked],info]
