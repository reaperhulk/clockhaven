extends RefCounted
const D = preload("res://daybreak.gd")
const CHIME = preload("res://audio/sky_bell0.wav")
const RESONATOR = preload("res://audio/resonator.wav")
const RAIL := Rect2(412,119,456,49)
const WIDTH := 210.
const ORANGE := Color("ffa367")
const N = D.Noon
var noon = preload("res://noon_view.gd").new()
var held := -1
var pulse := [-1,-1]
var movement := -1
const PLAY := Rect2(232,119,214,49)
const STOP := Rect2(50,119,168,49)

func reset():
	movement = -1
	held = -1
	pulse = [-1,-1]

const WATCH := Rect2(833,119,357,49)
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
	if D.playing(g.state):
		var clock: int = a.hit(v,g,p)
		held = 45 if STOP.has_point(p) else clock+50 if clock>=0 else -1
		return
	if g.state.Beacons.High.active(g.state): return
	var d: Dictionary = g.state.fleet.beacons.aurora
	if a.BACK.has_point(p): held = 25
	elif d.day.at==D.SIZE and PLAY.has_point(p): held = 44
	elif d.day.at==D.SIZE and a.DAY.has_point(p): held = 28
	elif d.day.at==D.SIZE and WATCH.has_point(p): held = 43
	elif d.day.has("noon") and noon.REDRAW.has_point(p): held = 29
	elif d.day.has("noon") and noon.RECOVER.has_point(p) and N.lost(a.A.EDGES,d): held = 46
	elif d.day.has("noon") and not N.connected(d):
		for i in N.RUNS.size():
			if noon.card(i).has_point(p):
				held = 30+i
				return
		if a.hit(v,g,p)>=0:
			held = 42
			noon.last = -1
			noon.trace(a,v,g,p)
	elif a.SEND.has_point(p): held = 26
	elif RAIL.has_point(p):
		held = 27
		drag(a,v,g,p)
	else: held = clock_at(a,v,g,p)

func drag(a,v,g,p: Vector2):
	if held==42: return noon.trace(a,v,g,p)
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
	if D.playing(s):
		if pick==45 and STOP.has_point(p):
			D.end_show(s)
			reset()
		elif pick>=50 and pick-50==a.hit(v,g,p) and D.request(s,a.A.ORDER.find(pick-50)-2):
			g.play_sound(g.SEAT,-12.,p.x)
	elif pick==44 and PLAY.has_point(p) and D.celebrate(s):
		movement = d.day.at
		pulse = [0,0]
		g.play_sound(g.LATCH,-12.)
	elif pick==25 and a.BACK.has_point(p): D.back(s)
	elif (pick==28 and a.DAY.has_point(p)) or (pick==43 and WATCH.has_point(p)):
		var watch := pick==43
		if N.select(s,N.next(d.day,watch),watch):
			d.day.erase("last_noon")
			noon.note = ""
	elif pick==46 and noon.RECOVER.has_point(p) and N.recover(s):
		noon.note = ""
		g.play_sound(a.REEL,-12.,p.x)
	elif pick==29 and noon.REDRAW.has_point(p):
		if N.extend(s,d.path.front()): noon.note = ""
	elif pick in range(30,42) and noon.card(pick-30).has_point(p):
		if N.select(s,pick-30,N.paired(d.day.noon)): noon.note = ""
	elif pick==26 and a.SEND.has_point(p) and D.start(s):
		pulse = [0,0]
		g.play_sound(g.LATCH,-10.)
	elif pick<25 and pick==clock_at(a,v,g,p):
		if D.retry(s,a.A.ORDER.find(pick)-2) or D.choose(s,d.path.find(pick)):
			g.play_sound(g.SEAT,-13.,p.x)
	g.save()

# Resolve at the recorded meeting pitch. A sun adds the destination
# clock's higher bell, so improving a route changes the harmony too.
func resolve(a,v,g,i: int):
	var d: Dictionary = g.state.fleet.beacons.aurora
	var record: Dictionary = d.day.records[i]
	var join: int = d.routes[i+1][record.meet]
	g.play_sound(g.BELL,-12.,a.point(v,g,join).x,pow(2.,a.SEMITONES[join]/12.))
	if record.gold:
		var destination: int = a.A.ORDER[i+2]
		g.play_sound(CHIME,-12.,a.point(v,g,destination).x,pow(2.,a.SEMITONES[destination]/12.))

func tick(a,v,g):
	var s = g.state
	if s.Beacons.High.active(s):
		var path: Array = s.fleet.beacons.aurora.path
		if D.playing(s):
			var day: Dictionary = s.fleet.beacons.aurora.day
			if movement!=day.at:
				if movement>=0: resolve(a,v,g,movement)
				movement = day.at
				pulse = [floori(a.A.position(s)),floori(a.A.position(s,true))]
		for side in 2:
			var j := floori(a.A.position(s,side==1))
			if pulse[side]>=0 and j>pulse[side]:
				var k: int = path[j if side==0 else -1-j]
				g.play_sound(a.SHUTTER if side==0 else RESONATOR,-12.,a.point(v,g,k).x,pow(2.,a.SEMITONES[k]/12.))
			pulse[side] = j
	elif pulse[0]>=0:
		if movement>=0: resolve(a,v,g,movement)
		else: g.play_sound(g.BELL,-10.)
		reset()
		g.save()

func overlay(a,v,c,h) -> Array:
	var g = h.game
	var s = g.state
	var d: Dictionary = s.fleet.beacons.aurora
	var day: Dictionary = d.day
	var live: bool = s.Beacons.High.active(s)
	var challenge := day.has("noon")
	var watch := challenge and N.paired(day.noon)
	var retry: bool = not challenge and day.at<D.count(s)
	if D.playing(s): return jubilee(a,v,c,h,d)
	if not live and day.at<D.SIZE:
		if challenge and not N.connected(d): a.shade_plan(h,Color("031526c4"),650)
		else: a.shade_plan(h)
	c.button(h,a.BACK,"All suns" if retry or challenge else "Aurora",not live)
	if day.at==D.SIZE:
		c.button(h,PLAY,"Replay Jubilee" if day.has("program") else "Play Jubilee",true)
		c.button(h,a.DAY,"High Noon   •   %d / 24 medals   →"%N.total(day),true)
		c.button(h,WATCH,"Double Watch   •   %d / 24 medals   →"%N.total(day,true),true)
		if N.total(day)==24 or N.total(day,true)==24:
			h.panel(1048,180,194,80,h.INK,h.GOLD,12)
			var complete := N.total(day)+N.total(day,true)==48
			h.label(1048,210,"All 48 medals" if complete else ("Watch complete" if N.total(day,true)==24 else "Noon complete"),18,h.GOLD,true,194)
			h.label(1048,239,"+14,400 trade" if complete else "+7,200 trade",17,h.MINT,true,194)
		var total := 0
		for i in D.SIZE:
			if day.records[i].gold:
				total += 1
				continue
			var p: Vector2 = a.point(v,g,a.A.ORDER[i+2])
			h.draw_circle(p,20,h.INK)
			h.ring(p,20,h.GOLD)
			h.label(p.x-22,p.y+7,"+",22,h.GOLD,true,44)
		var tip := "Play Jubilee to hear your routes   •   Try the two medal challenges"
		if total<D.SIZE: tip = "Tap + for a sun and 250 trade   •   Suns add bells to Jubilee"
		elif N.total(day)+N.total(day,true)==48: tip = "All suns and medals won   •   Conduct a new Jubilee"
		return ["Kingdom restored   •   %d / 23 suns"%total,tip]
	if challenge and not live:
		c.button(h,noon.REDRAW,"Redraw",d.path.size()>1)
		if not N.connected(d):
			var info := noon.board(a,v,h,d)
			var hint := noon.targets(c,h,d)
			if hint and not noon.note: info[1] = hint
			return info
	var path: Array = d.path
	var m: int = day.meet
	var plan := D.plan(s)
	var plans: Array = a.A.forecast(s,path,plan.angle)
	var drive: Vector4 = plans[a.A.selected(s,plans)]
	var ready: bool = day.aligned and (not retry or plan.gold)
	var title := "High Noon   •   Crossing %d / 12"%(day.noon.index+1) if challenge else "Daybreak   •   %d / 23"%(day.at+1)
	if watch: title = "Double Watch   •   %d / 12   •   Route %d / 2"%[day.noon.index+1,1 if N.first(day.noon) else 2]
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
		var hint := noon.targets(c,h,d,plan.angle if m>=0 else -1.) if challenge else ""
		if m<0:
			var prompt := "Compare the larger number in each row   •   Lowest wins   •   Sun +250"
			if challenge: prompt = "Choose a meeting clock   •   Match either target for +300 trade"
			if watch and N.first(day.noon): prompt = "Pick a meeting   •   The next route must use different pipes"
			if plan.pairs.size()==1: prompt = "Tap the only clock between A and B"
			h.label(242,151,prompt,18,h.GOLD,true,796)
		else:
			draw_rail(h,day,plan)
			if not challenge: title += "   •   Fastest" if plan.gold else "   •   Try another clock for +250"
			tip = "Slide the brass pin into the ring to delay the shorter run"
			if retry and not plan.gold: tip = "Tap a different clock to find the fastest meeting"
			elif held==27 or ready:
				var wait := "Together" if is_zero_approx(day.delay) else "%s waits %.2f turns"%["A" if day.delay>0 else "B",absf(day.delay)/TAU]
				tip = wait+"   •   Slide to the ring"
				if ready:
					send = "Launch   +%d"%((0 if retry else D.BASE)+(D.BONUS if plan.gold else 0))
					if challenge:
						var gains := N.medals(s,plan.angle)&~N.earned(day,day.noon.index,watch)
						send = "Launch   +%d"%(N.PRIZE*((gains&1)+(gains>>1)))
					if watch and N.first(day.noon): send = "Run first route"
					tip = wait+"   •   Load %.1f / %.1f N·m   •   "%[drive.x,drive.y]+("%.1f s"%drive.w if is_finite(drive.w) else "Try Reduction")
		if hint: tip = hint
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

# Leave the centre of the network open for the shutters and light pipes.
func jubilee(a,v,c,h,d: Dictionary) -> Array:
	var s = h.game.state
	var show: Dictionary = d.day.jubilee
	var beat: int = show.beat
	c.button(h,STOP,"End Jubilee",true)
	var at: int = d.day.at
	var first: Vector2 = a.point(v,h.game,d.path.front())
	var last: Vector2 = a.point(v,h.game,d.path.back())
	h.ring(first,20,h.MINT)
	h.ring(last,20,ORANGE)
	var meet: Vector2 = a.point(v,h.game,d.path[d.day.meet])
	h.ring(meet,25,h.GOLD)
	var next := "Final movement"
	if beat+1<D.SIZE:
		var i: int = show.order[beat+1]
		next = "Next   %02d"%(i+1)
		var p: Vector2 = a.point(v,h.game,a.A.ORDER[i+2])
		h.ring(p,24,h.WHITE)
		h.ring(p,28,h.WHITE)
	h.panel(922,119,304,49,h.INK,h.EDGE,12)
	h.label(922,150,"Now   %02d     •     %s"%[at+1,next],17,h.WHITE,true,304)
	for j in D.SIZE:
		var center := Vector2(938+j*12.25,185)
		h.draw_circle(center,5 if j==beat else 3,h.MINT if j<beat else h.GOLD if j==beat else h.FAINT,true,-1.,true)
	var tip := "Tap an unplayed clock to play it next   •   Finish to save this order"
	var k: int = a.hit(v,h.game,h.mouse)
	var candidate: int = a.A.ORDER.find(k)-2
	if candidate>=0 and show.order.find(candidate)>beat:
		var target: Vector2 = a.point(v,h.game,k)
		h.ring(target,31,h.GOLD)
		var sound := "Two bells" if d.day.records[candidate].gold else "Single bell"
		tip = "Tap for movement %02d   •   %s   •   %d pipes"%[candidate+1,sound,d.routes[candidate+1].size()-1]
	var progress: float = s.Beacons.High.progress(s)
	if progress>.72:
		var t := smoothstep(.72,1.,progress)
		for j in 12:
			var dir := Vector2.RIGHT.rotated(j*TAU/12.)
			h.draw_line(meet+dir*26.,meet+dir*(26.+14.*t),h.GOLD,2.,true)
	if beat+1==D.SIZE: tip = "The last two lights are on their way"
	if s.Honey.rpm(s)<.001: tip = "Drive stopped   •   Try Reduction"
	return ["Jubilee   •   %d / %d   •   %d%%"%[beat+1,D.SIZE,100.*s.Beacons.High.progress(s)],tip]
