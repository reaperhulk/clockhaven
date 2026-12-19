extends RefCounted
const P = preload("res://procession.gd")
const NOTES = preload("res://skybells_view.gd").NOTES
const ENTRY := Rect2(89,188,151,47)
var inside := false
var watch := preload("res://beacon_view.gd").new()
var held := -1
var heard := {}
var focus := -1
var message := ""
var seen := -1
var lever := -1
var pressed_badge := Vector2.INF
var trio := 0
var canon := false
var strikes := 0
const MODE := Rect2(45,248,164,44)
var performing := false
var button := -1
const PLAY := Rect2(45,608,164,52)
const PREV := Rect2(45,544,46,48)
const NEXT := Rect2(163,544,46,48)
const MEDALS := ["Practice","Bronze","Silver","Gold"]

func enter():
	watch.inside = false
	watch.chimes.inside = false
	watch.seen = -1
	watch.waiting = -1
	inside = true
	held = -1
	performing = false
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

func trial_button(s,p: Vector2) -> int:
	if P.count(s)!=33: return -1
	if PLAY.has_point(p): return 1 if P.trial(s) else 0
	if P.trial(s): return -1
	if MODE.has_point(p): return 4
	if PREV.has_point(p): return 2
	if NEXT.has_point(p): return 3
	return -1

func reader_point(line,v,g,t: Dictionary) -> Vector2:
	var link: Dictionary = line.bridge.links[t.live.id]
	var local: Vector3 = link.node.position+position(line.bridge,g.state,t)+Vector3.UP*link.loom.y
	return g.screen_point(v.root.to_global(local))

func badge(at: Vector2) -> Vector2:
	# Clear both the 24 px counterweight hit area and the top toolbar.
	var top := 196. if at.x>1010. else 112.
	return Vector2(at.x,maxf(top,at.y-53.))

# Positive means the moving reference has further to go. The rail, badge
# and caption share one window, measured in turns of the same shaft.
static func release_cue(reference: float,turns: float,staggered := false) -> bool:
	# Readers can accelerate as other clutches unload. Give the player
	# a small lead on the faster Canon approaches.
	return reference>0. and reference-turns>=-.1 and reference-turns<=(.125 if staggered else .1)

static func lead(s) -> float:
	var reference := 0.
	for t in s.fleet.procession.tracks:
		if t.has("live") and not t.live.has("park"):
			reference = maxf(reference,P.phase_left(s,t.live))
	return reference

func press(line,v,g,p: Vector2):
	message = ""
	held = -1
	lever = -1
	pressed_badge = Vector2.INF
	if P.count(g.state)==33 and not P.trial(g.state):
		if watch.TAB.has_point(p):
			button = 5
			return
		if watch.inside:
			watch.press(line,v,g,p)
			return
	button = trial_button(g.state,p)
	if button>=0: return
	var index := 0
	for r in P.ROWS:
		var t := P.track(g.state,r)
		if not t.has("live"): continue
		if P.trial(g.state):
			var center := badge(reader_point(line,v,g,t))
			if center.distance_to(p)<=20.:
				pressed_badge = center
				lever = t.live.id
				return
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
	if button>=0:
		var chosen := button
		button = -1
		if chosen==5:
			if watch.TAB.has_point(p) and not P.trial(g.state):
				watch.inside = not watch.inside
				watch.waiting = -1
				watch.seen = g.state.Beacons.count(g.state)
				if g.state.Beacons.active(g.state) or g.state.Beacons.Signals.active(g.state): g.north.view_rail(g,-13)
			return
		if trial_button(g.state,p)!=chosen: return
		if chosen==4:
			canon = not canon
		elif chosen>=2:
			trio = posmod(trio+(1 if chosen==3 else -1),P.TRIOS)
		elif (P.abandon(g.state) if chosen else P.begin(g.state,trio,canon)):
			performing = chosen==0
			strikes = 0
			focus = -1
			heard.clear()
			g.play_sound(g.LATCH,-12.)
			g.save()
		else: message = "Finish the current job first"
		return
	if watch.inside: return watch.release(line,v,g,p)
	if lever>=0:
		var target := lever
		lever = -1
		var index := 0
		for row in P.ROWS:
			var entry := P.track(g.state,row)
			if not entry.has("live"): continue
			var accepted := clutch_box(index).has_point(p)
			if pressed_badge.is_finite():
				# Let a reader advance under a stationary finger. A swipe
				# away or an arrival during the press cancels the gesture.
				accepted = pressed_badge.distance_to(p)<=20.
			if entry.live.id==target and accepted and P.clutch(g.state,row):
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

func ring_arrivals(g,hit_mask: int):
	for beat in 3:
		if (hit_mask & ~strikes) & (1<<beat):
			g.play_chime(3+beat,NOTES[2*beat],-3.)
	strikes = hit_mask

func tick(g):
	var s = g.state
	if P.trial(s): watch.inside = false
	if watch.inside: return watch.tick(g)
	if seen!=P.count(s):
		seen = P.count(s)
		message = ""
	if P.trial(s):
		var d: Dictionary = s.fleet.procession.trial
		canon = d.get("canon",false)
		if not performing: strikes = d.get("strikes",0)
	if canon and performing:
		var hit_mask: int = s.fleet.procession.trial.strikes if P.trial(s) else 7
		ring_arrivals(g,hit_mask)
	if not P.active(s):
		if performing:
			performing = false
			g.save()
			if not canon and s.fleet.procession.has("last") and P.medal(s.fleet.procession.last.gap)>0: g.play_sound(g.BELL,-12.)
		return
	if P.trial(s):
		performing = true
		trio = s.fleet.procession.trial.index
	if focus<0 or not P.track(s,focus).has("live") or P.track(s,focus).live.has("park"):
		focus = -1
		for r in P.ROWS:
			if P.track(s,r).has("live"):
				focus = r
				if not P.track(s,r).live.has("park"): break
	var t := P.track(s,focus)
	if t.live.has("park"): return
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
		var gain := -6. if layer==2 else -10.
		if canon and P.trial(s): gain -= 7.
		g.play_chime(layer,NOTES[4-row],gain,low)
		played |= bit

func overlay(line,v,h) -> Array:
	var g = h.game
	var s = g.state
	if P.count(s)==33 and not P.trial(s):
		h.panel(259,188,162,47,h.INK,h.MINT,12)
		h.label(259,219,"Trials" if watch.inside else "Firewatch   %d/33"%s.Beacons.count(s),16,h.MINT,true,162)
		if watch.inside: return watch.overlay(line,v,h)
	var current := hit(line,v,g,h.mouse)
	var selected := held if held>=0 else current
	var info := "Drag a gold ring to the next shaft   •   500M brass"
	if P.active(s): info = "Gold starts or extends a row   •   Tap a white ring to cancel"
	if message: info = message
	var reference := lead(s) if P.trial(s) else 0.
	var scale := 1.
	if P.trial(s):
		for t in s.fleet.procession.tracks:
			if not t.has("live"): continue
			scale = maxf(scale,t.live.run/(t.live.rate*TAU)+t.live.get("tail",0.))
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
			var at := reader_point(line,v,g,t)
			var mid := a.lerp(b,.5)
			var paused: bool = t.live.has("park")
			if paused: parked += 1
			var box := clutch_box(index)
			index += 1
			var color = h.GOLD if paused else h.MINT
			var number: int = t.live.get("beat",r)
			var unit := "beat" if t.live.has("beat") else "row"
			h.panel(box.position.x,box.position.y,164,53,h.INK,color if paused or box.has_point(h.mouse) else h.EDGE,10)
			h.label(45,box.position.y+21,("Resume" if paused else "Park")+" %s %d"%[unit,number+1],15,color,true,164)
			var load_nm: float = t.live.load*s.Honey.ratio(s.Honey.gear(s))
			var caption := ("Add " if paused else "Free ")+"%.2f N·m"%load_nm
			if P.trial(s):
				caption = "%.2f turns left"%P.remaining(s,t.live)
				var turns := P.phase_left(s,t.live)
				var y := box.position.y+48.
				h.draw_line(Vector2(60,y),Vector2(194,y),h.EDGE,3.)
				var x := 60.+134.*reference/scale
				var cue := paused and release_cue(reference,turns,canon)
				if paused and reference>0.:
					var half := 13.4/scale
					var early := half*1.25 if canon else half
					h.draw_rect(Rect2(x-early,y-3,early+half,6),h.MINT)
				h.draw_line(Vector2(x,y-4),Vector2(x,y+4),h.WHITE,2.)
				h.draw_circle(Vector2(60.+134.*turns/scale,y),4.,color)
				if cue: caption = "Resume now"
				draw_clutch(h,at,number,paused,cue,reference-turns)
			h.label(45,box.position.y+39,caption,14,h.WHITE,false,164)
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
			var live: Dictionary = P.track(s,focus).live
			var name := "Beat %d"%(live.beat+1) if live.has("beat") else "Row %d"%(focus+1)
			h.label(89,338,name+("   •   Parked" if paused else "   •   Listening"),14,h.FAINT,false,151)
			h.label(89,367,"%.2f m/s"%speed,18,h.GOLD,true,151)
		if hot_count and selected<0: info = "Tap a mint ring to lighten the reader by 40%"
	if P.count(s)==33:
		draw_trial(line,v,h,s)
		if not P.trial(s):
			return results(s)
		info = "Tap row numbers to park the two shorter runs"
		if parked: info = "Tap a parked number when it turns mint"
		elif spread(s)<=.1: info = "Gold alignment   •   Keep the readers moving together"
		if canon and not parked and spread(s)>.1: info = "Park beats 3 and 2   •   Resume each on mint"
		if P.running(s)<3:
			info = "First reader home   •   Finish within half a turn"
			if canon: info = "Keep the bells in time   •   "+rhythm()
			if spread(s)>.5: info = "Outside bronze   •   Finish for a record or end trial to retry"
	if parked and parked==P.running(s): info = "All readers parked   •   Resume a reader to continue"
	elif P.active(s) and s.Honey.rpm(s)<.001:
		if not s.couplings[4]: info = "Reconnect the line   •   1 for Reduction"
		elif s.North.forecast(s,s.couplings[4]).y<=0.:
			var deficit: float = s.North.cam_load(s)-s.North.forecast(s,s.couplings[4]).x
			var shift := "Reduction [1]" if s.North.forecast(s,1).y>0. else "Torque [X]" if s.drive else ""
			info = "Stalled   •   Park readers to free over %.2f N·m"%maxf(0.,deficit)
			if shift: info += " or use "+shift
	elif parked and not P.trial(s) and not hot_count and selected<0: info = "Paused readers keep their place   •   Resume when ready"
	if P.trial(s):
		if canon:
			return ["Canon   •   %d / 3 bells   •   %.2f turns off"%[3-P.running(s),spread(s)],info]
		return ["Unison   •   Trio %d   •   %d / 3 home   •   %.2f turns apart"%[trio+1,3-P.running(s),spread(s)],info]
	return ["Procession   •   %d / 33 streets   •   %d / 8 rows   •   %d engaged   •   %d parked"%[P.count(s),cleared,P.running(s)-parked,parked],info]

func draw_clutch(h,at: Vector2,r: int,paused: bool,cue: bool,gap: float):
	var center := badge(at)
	var ink = h.MINT if cue else h.GOLD if paused else h.WHITE
	h.draw_line(at,center,h.INK,5.,true)
	h.draw_line(at,center,ink,2.,true)
	h.draw_circle(center,18.,h.INK)
	h.draw_circle(center,15.,ink,cue,-1. if cue else 2.,true)
	if paused and gap>.1 and gap<1.1:
		var top := -PI/2
		h.draw_arc(center,15.,top,top+TAU*(1.1-gap),48,h.MINT,4.,true)
	if cue or h.mouse.distance_to(center)<=20.:
		h.draw_circle(center,19.,ink,false,2.,true)
	h.label(center.x-17,center.y+6,str(r+1),17,h.INK if cue else ink,true,34)

func spread(s) -> float:
	var d: Dictionary = s.fleet.procession.trial
	var low := INF
	var high := 0.
	if d.has("first"):
		low = (d.first-s.Honey.travel(s))/TAU
		high = (d.get("latest",d.first)-s.Honey.travel(s))/TAU
	for t in s.fleet.procession.tracks:
		if not t.has("live"): continue
		var turns := P.phase_left(s,t.live)
		low = minf(low,turns)
		high = maxf(high,turns)
	return high-low

func rhythm() -> String:
	var pattern: Array = P.RHYTHMS[trio]
	return "%.2f then %.2f turns"%[pattern[0]*.25,pattern[1]*.25]

func results(s) -> Array:
	var d: Dictionary = s.fleet.procession
	var title := "All eight rows joined   •   +%d trade"%P.reward(s)
	if canon: title = "Canon   •   Trio %d   •   "%(trio+1)+rhythm()
	if d.has("last") and d.last.index==trio and d.last.get("canon",false)==canon:
		var gap: float = d.last.gap
		title = "Trio %d   •   %s   •   %.3f turns apart"%[trio+1,MEDALS[P.medal(gap)],gap]
		if canon: title = "Canon %d   •   %s   •   %.3f turns off"%[trio+1,MEDALS[P.medal(gap)],gap]
	if canon:
		var help := "Leave beat 1 moving   •   Park beat 3, then beat 2"
		if d.has("last") and d.last.index==trio and d.last.get("canon",false):
			help = "Target spacing   •   "+rhythm()
		return [title,message if message else help]
	return [title,message if message else "Unison   •   Bring three readers home within half a shaft turn"]

func draw_trial(line,v,h,s):
	var playing := P.trial(s)
	var ink = h.FAINT if playing else h.GOLD
	h.panel(45,608,164,52,h.INK,ink,12)
	h.label(45,641,"End trial" if playing else ("Start Canon" if canon else "Start Unison"),17,ink,true,164)
	if playing:
		if canon:
			for k in 3:
				var i := trio+k*P.TRIOS
				var t := P.track(s,P.row_of(i))
				if not t.has("live"): draw_bell(h,pin(line,v,h.game,i,not t.back))
		return
	h.panel(45,248,164,44,h.PANEL,h.EDGE,10)
	h.label(45,276,"Switch to Unison" if canon else "Switch to Canon",16,h.MINT,true,164)
	var records: Array = s.fleet.procession.get("canon_records" if canon else "records",[])
	var best: float = records[trio] if records else -1.
	var medals := 0
	var gold := 0
	for gap in records:
		if gap<0.: continue
		if P.medal(gap): medals += 1
		if P.medal(gap)==3: gold += 1
	h.panel(45,302,164,228,h.INK,h.EDGE,12)
	h.label(45,330,"Canon" if canon else "Unison",20,h.GOLD,true,164)
	h.label(45,354,"%d / 11 medals"%medals,16,h.MINT,false,164)
	h.label(45,375,"%d gold"%gold,15,h.GOLD,false,164)
	h.label(45,401,"Timing error" if canon else "Arrival gap",15,h.FAINT,false,164)
	for k in 3:
		h.label(45,419+22*k,["Gold   ≤ 0.10","Silver   ≤ 0.25","Bronze   ≤ 0.50"][k],15,h.WHITE,false,164)
	h.label(45,504,"No record" if best<0. else "%s   %.3f"%[MEDALS[P.medal(best)],best],16,h.MINT,true,164)
	h.panel(45,544,164,48,h.INK,h.EDGE,10)
	for side in [PREV,NEXT]:
		h.panel(side.position.x,544,46,48,h.PANEL,h.EDGE,10)
		h.label(side.position.x,576,"<" if side==PREV else ">",21,h.GOLD,false,46)
	h.label(91,574,"Trio %d"%(trio+1),15,h.WHITE,false,72)
	for k in 3:
		var i := trio+k*P.TRIOS
		var a := pin(line,v,h.game,i,false)
		var b := pin(line,v,h.game,i,true)
		for point in [a,b]:
			if canon and point==(a if P.track(s,P.row_of(i)).back else b):
				draw_bell(h,point,best>=0. and P.medal(best)>0)
				continue
			h.draw_circle(point,8.,h.INK)
			h.draw_circle(point,6.,h.GOLD,false,2.,true)

func draw_bell(h,p: Vector2,lit := true):
	var ink = h.MINT if lit else h.GOLD
	h.draw_circle(p,15.,h.INK)
	h.draw_circle(p,14.,ink,false,2.,true)
	h.draw_circle(p+Vector2(0,-2),6.,ink)
	h.draw_rect(Rect2(p+Vector2(-6,-2),Vector2(12,6)),ink)
	h.draw_line(p+Vector2(-8,4),p+Vector2(8,4),ink,2.)
	h.draw_circle(p+Vector2(0,7),2.,ink)
