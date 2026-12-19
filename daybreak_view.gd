extends RefCounted
const D = preload("res://daybreak.gd")
const RESONATOR = preload("res://audio/resonator.wav")
const RAIL := Rect2(412,119,456,49)
const WIDTH := 210.
const ORANGE := Color("ffa367")
var held := -1
var pulse := [-1,-1]

func reset():
	held = -1
	pulse = [-1,-1]

const ROW := Rect2(38,252,186,44)

func row(j: int) -> Rect2:
	return Rect2(ROW.position+Vector2.DOWN*ROW.size.y*(j-1),ROW.size)

func clock_at(a,v,g,p: Vector2) -> int:
	var path: Array = g.state.fleet.beacons.aurora.path
	if path.size()>3:
		for j in range(1,path.size()-1):
			if row(j).has_point(p): return path[j]
	return a.hit(v,g,p)

func press(a,v,g,p: Vector2):
	held = -1
	if g.state.Beacons.High.active(g.state): return
	if a.BACK.has_point(p): held = 25
	elif a.SEND.has_point(p): held = 26
	elif RAIL.has_point(p):
		held = 27
		drag(a,v,g,p)
	else: held = clock_at(a,v,g,p)

func drag(_a,_v,g,p: Vector2):
	if held!=27: return
	var d: Dictionary = g.state.fleet.beacons.aurora.day
	var before: bool = d.aligned
	if D.adjust(g.state,(p.x-640.)/WIDTH,11./WIDTH) and d.aligned and not before:
		g.play_sound(g.SEAT,-12.,p.x)

func release(a,v,g,p: Vector2):
	var s = g.state
	var d: Dictionary = s.fleet.beacons.aurora
	var pick := held
	if pick<0: return
	if pick==27: drag(a,v,g,p)
	held = -1
	if pick==25 and a.BACK.has_point(p): D.back(s)
	elif pick==26 and a.SEND.has_point(p) and D.start(s):
		pulse = [0,0]
		g.play_sound(g.LATCH,-10.)
	elif pick<25 and pick==clock_at(a,v,g,p):
		if D.retry(s,a.A.ORDER.find(pick)-2) or D.choose(s,d.path.find(pick)):
			g.play_sound(g.SEAT,-13.,p.x)
	g.save()

func tick(a,v,g):
	var s = g.state
	if s.Beacons.High.active(s):
		var path: Array = s.fleet.beacons.aurora.path
		for side in 2:
			var j := floori(a.A.position(s,side==1))
			if pulse[side]>=0 and j>pulse[side]:
				var k: int = path[j if side==0 else -1-j]
				g.play_sound(a.SHUTTER if side==0 else RESONATOR,-12.,a.point(v,g,k).x,pow(2.,a.SEMITONES[k]/12.))
			pulse[side] = j
	elif pulse[0]>=0:
		reset()
		g.play_sound(g.BELL,-10.)
		g.save()

func overlay(a,v,c,h) -> Array:
	var g = h.game
	var s = g.state
	var d: Dictionary = s.fleet.beacons.aurora
	var day: Dictionary = d.day
	var live: bool = s.Beacons.High.active(s)
	var retry: bool = day.at<D.count(s)
	c.button(h,a.BACK,"All suns" if retry else "Aurora",not live)
	if day.at==D.SIZE:
		var total := 0
		for i in D.SIZE:
			if day.records[i].gold:
				total += 1
				continue
			var p: Vector2 = a.point(v,g,a.A.ORDER[i+2])
			h.draw_circle(p,20,h.INK)
			h.ring(p,20,h.GOLD)
			h.label(p.x-22,p.y+7,"+",22,h.GOLD,true,44)
		return ["Daybreak   •   %d / 23 suns"%total,"Tap + to find a faster meeting and earn 250 trade" if total<D.SIZE else "Every pair meets at its fastest clock"]
	var path: Array = d.path
	var m: int = day.meet
	var plan := D.plan(s)
	var plans: Array = a.A.forecast(s,path,plan.angle)
	var drive: Vector4 = plans[a.A.selected(s,plans)]
	var ready: bool = day.aligned and (not retry or plan.gold)
	var title := "Daybreak   •   %d / 23"%(day.at+1)
	var tip := "Tap a clock between A and B to meet"
	if day.at>=6: tip = "Pick a meeting clock   •   Double rings take twice as long to leave"
	var send := "Launch"
	h.panel(242,119,796,49,h.INK,h.EDGE,12)
	if live:
		send = "Joining   %d%%"%(100*s.Beacons.High.progress(s))
		var eta := "%.1f s left"%drive.w if is_finite(drive.w) else "Stalled"
		var proof: Dictionary = s.fleet.beacons.proof
		var swept: float = s.Honey.travel(s)-proof.start
		h.label(242,151,"Load %.1f / %.1f N·m     •     %.1f rpm     •     %s"%[drive.x,drive.y,s.Honey.rpm(s),eta],18,h.WHITE,true,796)
		tip = "Both lights follow the same drive" if is_finite(drive.w) else "Reconnect the drive or shift to Reduction"
		h.ring(a.point(v,g,path[m]),21,h.GOLD)
		for side in [false,true]:
			var pos: float = a.A.position(s,side)
			var j := floori(pos)
			var x: Vector2 = a.point(v,g,path[-1-j if side else j])
			var y: Vector2 = a.point(v,g,path[-2-j if side else j+1])
			var at := x.lerp(y,pos-j)
			var color: Color = ORANGE if side else h.MINT
			h.draw_circle(at,20,Color(color,.18))
			h.ring(at,14,color)
			var delay: float = proof.return_stops[0] if side else proof.stops[0]
			if delay>0. and swept<delay:
				h.ring(at,26,h.INK)
				h.draw_arc(at,26,-PI/2,-PI/2+TAU*(1.-swept/delay),48,color,4.,true)
				if is_finite(drive.w):
					tip = "%s releases in %.2f drive turns"%["B" if side else "A",(delay-swept)/TAU]
	else:
		var hover := path.find(clock_at(a,v,g,h.mouse))
		draw_path(a,v,h,d,hover)
		if plan.pairs.size()>1: draw_turns(h,plan.pairs,m,hover)
		if m<0:
			var prompt := "Compare the larger number in each row   •   Lowest wins   •   Sun +250"
			if plan.pairs.size()==1: prompt = "Tap the only clock between A and B"
			h.label(242,151,prompt,18,h.GOLD,true,796)
		else:
			draw_rail(h,day,plan)
			title += "   •   Fastest" if plan.gold else "   •   Try another clock for +250"
			tip = "Slide the brass pin into the ring to delay the shorter run"
			if retry and not plan.gold: tip = "Tap a different clock to find the fastest meeting"
			elif held==27 or ready:
				var wait := "Together" if is_zero_approx(day.delay) else "%s waits %.2f turns"%["A" if day.delay>0 else "B",absf(day.delay)/TAU]
				tip = wait+"   •   Slide to the ring"
				if ready:
					send = "Launch   +%d"%((0 if retry else D.BASE)+(D.BONUS if plan.gold else 0))
					tip = wait+"   •   Load %.1f / %.1f N·m   •   "%[drive.x,drive.y]+("%.1f s"%drive.w if is_finite(drive.w) else "Try Reduction")
	c.button(h,a.SEND,send,ready and not live)
	return [title,tip,plans if m>=0 else []]

func draw_rail(h,day: Dictionary,p: Dictionary):
	h.label(242,150,"A   %.2f turns"%(p.left.back()/TAU),17,h.MINT,true,168)
	h.label(870,150,"B   %.2f turns"%(p.right.back()/TAU),17,ORANGE,true,168)
	h.draw_line(Vector2(430,144),Vector2(850,144),h.FAINT,3.,true)
	for j in range(-10,11):
		var x := 640+j*21
		var height := 8 if j%5==0 else 4
		h.draw_line(Vector2(x,144-height),Vector2(x,144+height),h.FAINT,2.,true)
	var goal := Vector2(640+WIDTH*p.offset/p.angle,144)
	var pin := Vector2(640+WIDTH*day.delay/p.angle,144)
	h.draw_line(pin,goal,h.GOLD,4.,true)
	h.draw_circle(pin,10,h.MINT if day.aligned else h.GOLD)
	h.ring(goal,15,h.MINT if day.aligned else h.WHITE)

func draw_path(a,v,h,d: Dictionary,hover: int):
	var path: Array = d.path
	var m: int = d.day.meet
	a.shade_plan(h)
	for j in path.size()-1:
		var x: Vector2 = a.point(v,h.game,path[j])
		var y: Vector2 = a.point(v,h.game,path[j+1])
		h.draw_line(x,y,h.INK,11.,true)
		h.draw_line(x,y,h.GOLD if m<0 else h.MINT if j<m else ORANGE,5.,true)
	for j in path.size():
		var at: Vector2 = a.point(v,h.game,path[j])
		var gate := D.double_gate(d.day.at,j,path.size())
		var col: Color = h.GOLD if j==m else h.MINT if j==0 else ORANGE if j==path.size()-1 else h.WHITE
		var mark := "A" if j==0 else "B" if j==path.size()-1 else str(j)
		if j==hover and j>0 and j<path.size()-1: h.ring(at,28,h.GOLD)
		h.draw_circle(at,19,h.GOLD if j==m else h.INK)
		h.ring(at,19,col)
		if gate: h.ring(at,24,col)
		h.label(at.x-20,at.y+7,mark,19,h.INK if j==m else col,true,40)

# Draw opposed distances at a shared scale. The brighter value is
# the time-limiting side, even when a double gate shifts the optimum.
func draw_turns(h,pairs: Array,m: int,hover: int):
	var scale := maxf(pairs.back().x,pairs.front().y)
	h.panel(30,184,202,76+44*pairs.size(),h.INK,h.EDGE,14)
	h.label(30,210,"Drive turns",18,h.WHITE,true,202)
	h.label(38,239,"A",16,h.MINT,true,74)
	h.label(105,239,"Clock",15,h.FAINT,false,52)
	h.label(150,239,"B",16,ORANGE,true,74)
	for i in pairs.size():
		var j := i+1
		var pair: Vector2 = pairs[i]
		var box := row(j)
		var y := box.get_center().y
		if j==m or j==hover:
			h.panel(box.position.x,box.position.y,box.size.x,box.size.y,Color(h.GOLD,.1),h.GOLD,9)
		h.label(111,y+6,str(j),18,h.GOLD if j==m else h.WHITE,true,40)
		for side in 2:
			var col: Color = h.MINT if side==0 else ORANGE
			if pair[side]<pair[1-side]: col = col.lerp(h.INK,.30)
			var x := 109. if side==0 else 153.
			var length: float = pair[side]*64./scale
			var end := x-length if side==0 else x+length
			h.draw_line(Vector2(x,y+11),Vector2(end,y+11),col,3.,true)
			h.label(38 if side==0 else 150,y+2,"%.2f"%pair[side],16,col,false,74)
