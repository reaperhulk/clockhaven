extends RefCounted
const H = preload("res://hours.gd")
const M = preload("res://metalwork.gd")
const X := Vector3.RIGHT
const U := Vector3.UP
const Z := Vector3.BACK
const GOLD := Color("ffbf55")
const DARK := Color("10243e")
const MINT := Color("5ffff1")
const TINT := [Color("17778a"),Color("ad3523"),Color("48419c")]
const STEP := TAU/12
const CHIME := Rect2(444,587,392,65)
var inside := false
var focus := 0
var prior := 0
var held := -1
var order := -1
var notice := ""
var clocks := []
var chorus := preload("res://chorus_view.gd").new()

func source(map,i: int):
	match i:
		0: return map.gale.spine[0]
		1: return map.foundry.spine[1]
	return map.weir.rows[7][2][1]

func yaw(i: int) -> float:
	return -PI/2 if i==2 else 0.

func build(map,i: int):
	var c = map.city
	var root = c.group(map,Vector3.ZERO)
	root.global_position = source(map,i).global_position
	root.rotation.y = yaw(i)
	var height: float = [8.2,2.8,3.2][i]
	var frame = c.group(root,Vector3.ZERO)
	var pos := U*height-X*3.
	c.drum(frame,U*height*.5,.15,height,GOLD)
	c.drum(frame,pos-U*.53,.23,1.06,DARK)
	c.box(frame,pos+X*1.5-U*.64,Vector3(3.,.23,.66),TINT[i])
	for f in [-1,1]:
		c.box(frame,pos+X*1.5-U*.59+Z*f*.32,Vector3(3.,.1,.06),GOLD)
	for axis in [pos,U*height]:
		for j in 3:
			c.drum(frame,axis-U*(.27+.17*j),.37+j*.065,.13,GOLD if j!=1 else DARK)
	c.drum(frame,pos-U*.44,1.90,.21,TINT[i],1.94,48)
	c.drum(frame,pos-U*.317,1.93,.04,DARK,-1,48)
	var rim := M.new()
	rim.ring(1.95,2.13,.44,.24,TINT[i],96)
	rim.ring(1.92,1.99,.57,.05,GOLD,96)
	rim.ring(2.12,2.18,.57,.05,GOLD,96)
	for j in 60:
		rim.bar(j*TAU/60.,1.96 if j%5 else 1.85,2.13,.034 if j%5 else .097,.603,.04,GOLD if j%5 else MINT)
	for j in [0,1,3,4,5,7]:
		var a: float = j*TAU/8
		rim.bar(a,1.89,2.11,.14,-.44,.11,GOLD)
		rim.bar(a,2.,2.11,.14,-.04,.8,TINT[i])
	map.highlift.part(c,frame,rim.bake()).position = pos
	map.Batch.bake_upright(frame,c.metal)
	var needle := M.new()
	needle.disk(.16,.31,.54,GOLD,24,false)
	needle.disk(.34,.6,.13,DARK,24,false)
	needle.bar(0.,-.55,1.61,.188,.69,.085,DARK)
	needle.bar(0.,.35,1.60,.107,.74,.024,MINT)
	for f in [-1,1]:
		var first := needle.vertices.size()
		needle.bar(0.,1.39,1.79,.11,.69,.09,MINT,-.19*f)
		for j in range(first,needle.vertices.size()): needle.vertices[j] += X*.19*f
	needle.disk(.25,.77,.12,GOLD,24,false)
	needle.disk(.16,.87,.115,MINT,24,false)
	var hand = map.highlift.part(c,root,needle.bake())
	hand.position = pos
	var sleeve := M.new()
	sleeve.ring(.17,.341,.868,.076,GOLD,32)
	for j in 8: sleeve.bar(j*TAU/8,.215,.33,.049,.918,.024,DARK)
	var setter = map.highlift.part(c,hand,sleeve.bake())
	setter.visible = false
	clocks.append({"root":root,"setter":setter,"hand":hand,"pair":-1,"a":null,"b":null,"jewels":[]})

func sync(map,s):
	if not H.open(s):
		for d in clocks: d.root.queue_free()
		clocks.clear()
		return
	var n := H.count(s)
	for i in 3:
		if clocks.size()==i: build(map,i)
		var d: Dictionary = clocks[i]
		d.setter.visible = H.active(s) and n%3==i and not H.released(s) and not (inside and held==6 and order==n)
		var k := H.fitted(s,i)
		var p: Vector3 = d.hand.position
		var theta: float = source(map,i).rotation.y-yaw(i)
		if d.pair!=k:
			if d.a:
				d.a.free()
				d.b.free()
				d.a = null
			d.pair = k
			if k>=0:
				d.a = map.wheel(d.root,p+X*3.,H.TEETH[k],map.city.COPPER)
				d.b = map.wheel(d.root,p,60-H.TEETH[k],map.city.BRASS)
		if k>=0:
			# Recover whole turns from the drive even on the first frame
			# after a reload. A wrapped input loses the 3:2 wheel's phase.
			var travel: float = s.Honey.travel(s)*H.feed(s,i)
			var unwrapped := theta+TAU*roundf((travel-theta)/TAU)
			d.a.rotation.y = fmod(theta,TAU)
			d.b.rotation.y = fmod(map.city.mesh_phase(-PI/2,unwrapped,H.TEETH[k],60-H.TEETH[k]),TAU)
		var tick: float = s.fleet.hours.hand[i] if s.fleet.has("hours") else 0
		if H.active(s) and n%3==i: tick += H.progress(s)*H.sweep(n,k)
		if s.Chorus.ready(s):
			chorus.sync(map,s,d,i)
			tick = s.Chorus.tick(s,i)
		d.hand.rotation.y = fmod(PI-tick*STEP,TAU)
		while d.jewels.size()*3+i<n:
			var j: int = d.jewels.size()
			var at := p+Z.rotated(U,PI-(j+.5)*STEP)*2.06+U*.69
			d.jewels.append(map.city.drum(d.root,at,.087,.13,GOLD if s.fleet.hours.log[3*j+i][1] else MINT,.055,8))

func hub(g,j := -1) -> Vector2:
	var d: Dictionary = clocks[focus]
	var p: Vector3 = d.hand.position+U*.7
	if j>=0: p += Z.rotated(U,PI-j*STEP)*2.08
	return g.screen_point(d.root.to_global(p))

func nearest(g,p: Vector2) -> int:
	for j in 12:
		if hub(g,j).distance_to(p)<39: return j
	return -1

func tray(k: int) -> Rect2:
	return Rect2(824,300+k*76,377,64)

func press(g,p: Vector2) -> bool:
	if not inside: return false
	if g.state.Chorus.ready(g.state):
		chorus.press(self,g,p)
		return true
	var s = g.state
	held = -1
	notice = ""
	order = H.count(s)
	if order==H.SIZE:
		if CHIME.has_point(p): held = 7
		return true
	if H.linked(s):
		if hub(g).distance_to(p)<46: held = 6 if H.return_slot(s)>=0 else 5
	elif H.aligned(s) and H.progress(s)>=.5 and nearest(g,p)==H.target(order):
		held = 4
	elif H.return_slot(s)>=0 and hub(g).distance_to(p)<46:
		held = 6
	elif not H.active(s) and hub(g).distance_to(p)<46:
		if H.fitted(s,focus)>=0: held = 3
		else: notice = "Fit a pair first"
	elif order+int(H.active(s))<H.SIZE or (H.progress(s)>=.5 and not s.fleet.hours.has("dawn")):
		for k in 3:
			if tray(k).has_point(p): held = k
	return true

func release(g,p: Vector2):
	if g.state.Chorus.ready(g.state):
		chorus.release(self,g,p)
		return
	var k := held
	held = -1
	var s = g.state
	if k<0 or order!=H.count(s): return
	if k==7:
		if CHIME.has_point(p) and s.Chorus.begin(s):
			g.save()
			g.north.view_hours(g,0)
		return
	if k==6 and H.linked(s) and nearest(g,p)==H.target(order): k = 5
	if k==6:
		var slot := H.return_slot(s)
		if slot<0 or not tray(slot).has_point(p): return
		if not H.park(s,slot): return
		g.play_sound(g.LATCH,-7.,hub(g).x)
		g.save()
		return
	elif k==4:
		if hub(g).distance_to(p)>51: return
		if not H.link(s,H.target(order)):
			if s.brass<H.COST: notice = "Need 280M brass to link the next clock"
			return
	elif k==5:
		if nearest(g,p)!=H.target(order) or not H.unlink(s): return
	elif k<3 and order==H.SIZE-1 and H.active(s):
		if hub(g).distance_to(p)>51: return
		if not s.Chorus.stage(s,k):
			notice = "Match the hand travel shown for Dawn"
			return
	elif k<3 and H.direct(s) and nearest(g,p)==H.target(order):
		if not H.send(s,H.target(order),k):
			notice = "Need 280M brass" if s.brass<H.COST else "Check the next arrival   •   Try another pair"
			return
	elif k<3:
		if hub(g).distance_to(p)>51 or not H.fit(s,order+int(H.active(s)),k): return
	else:
		var j := nearest(g,p)
		if j<0: return
		if j!=H.launch(order,H.fitted(s,focus)):
			notice = "Would arrive at %d   •   Aim for %d"%[hour(j+H.sweep(order,H.fitted(s,focus))),hour(H.target(order))]
			return
		if not H.engage(s,j):
			notice = "Need 280M brass" if s.brass<H.COST else "Finish the current order first"
			return
	notice = ""
	g.play_sound(g.SEAT,-8.)
	g.save()

func hour(j: int) -> int:
	return posmod(j-1,12)+1

func overlay(h) -> Array:
	if h.game.state.Chorus.ready(h.game.state): return chorus.overlay(self,h)
	var g = h.game
	var s = g.state
	var n := H.count(s)
	var running := H.active(s)
	var next := n+int(running)
	var title := "Kingdom Clocks   •   %d / 36 signals   •   +%d trade"%[n,H.reward(s)]
	if n==H.SIZE:
		h.panel(444,587,392,65,h.INK,h.GOLD,14)
		h.label(444,627,"Grand Chime   [V]   →",21,h.GOLD,true,392)
		return [title,"Connect the three clocks to play Dawn"]
	var k := H.fitted(s,focus)
	var tip := "Drag a gear pair to the centre of the clock"
	var hub_pos := hub(g)
	var goal := H.target(n)
	var linked := H.linked(s)
	var slot := H.return_slot(s)
	var docking := held==6 and slot>=0 and tray(slot).has_point(g.north.pointer)
	var ready_link := H.aligned(s) and (linked or H.progress(s)>=.5)
	var direct := H.direct(s)
	var trying := held in range(3) and order==n and next<H.SIZE
	var arrival := posmod(H.gold(next)+H.sweep(next,held),12) if trying else -1
	var matches := trying and arrival==H.target(next)
	var hover := nearest(g,g.north.pointer) if held==3 else -1
	var predicted := posmod(hover+H.sweep(n,k),12) if hover>=0 else -1
	for j in 12:
		var at := hub(g,j)
		var ink: Color = h.MINT if j==goal else h.GOLD if j==H.gold(n) else h.WHITE
		h.draw_circle(at,19,h.INK)
		h.ring(at,19,ink)
		h.label(at.x-18,at.y+6,str(hour(j)),17,ink,true,36)
		if j==goal and j==H.gold(n): h.ring(at,21,h.GOLD)
		if direct and j==goal: h.ring(at,28,h.GOLD if not trying or matches else Color.SALMON)
		if trying and not running and j==arrival: h.ring(at,27,h.MINT if matches else Color.SALMON)
		if j==predicted: h.ring(at,25,h.MINT if j==goal else Color.SALMON)
		if j==hover: h.ring(at,23,h.GOLD)
	h.ring(hub_pos,32,h.GOLD if k<0 else h.MINT)
	if slot>=0:
		h.ring(hub_pos,38,h.GOLD)
		var box := tray(slot).grow(3.)
		if held<0 and (not ready_link or linked):
			var a := hub_pos.move_toward(box.get_center(),41)
			g.north.arrow(h,a,a.move_toward(box.get_center(),48),h.GOLD)
	if ready_link:
		var rim := hub(g,goal)
		var tint: Color = h.GOLD if linked else h.MINT
		h.ring(rim,25,tint)
		var start := rim.move_toward(hub_pos,29)
		var end := hub_pos.move_toward(rim,37)
		if linked:
			h.draw_line(start,end,h.INK,9,true)
			h.draw_line(start,end,tint,3,true)
			var pin := start.lerp(end,maxf(0.,H.progress(s)*2.-1.))
			h.draw_circle(pin,8,h.INK,true,-1,true)
			h.draw_circle(pin,5,tint,true,-1,true)
		elif held<0:
			h.ring(hub_pos,38,h.MINT)
			h.game.north.arrow(h,start,start.move_toward(end,39),tint)
	if held>=0:
		var src := hub(g,goal) if held==4 else hub_pos if held>=3 else tray(held).get_center()
		var dst: Vector2 = g.north.pointer if hover<0 else hub(g,hover)
		if hover>=0: dst = dst.move_toward(src,32.)
		if trying and direct and nearest(g,dst)==goal: dst = hub(g,goal).move_toward(src,31.)
		if held==6 and dst.x>=802: dst = src.lerp(dst,(790.-src.x)/(dst.x-src.x))
		if dst.distance_to(src)>5: g.north.arrow(h,src,dst,h.GOLD if held==6 else h.MINT)
	h.panel(802,116,422,553,h.INK,h.EDGE,18)
	h.label(824,157,"Watch %d   •   %s"%[n/3+1,H.NAME[focus]],24,h.GOLD,true)
	h.label(824,197,"Arrive at %d   •   %.1f input turns"%[hour(goal),H.turns(n)],20,h.MINT,true)
	var bonus := "Leave at %d for +8 extra trade"%hour(H.gold(n))
	if running:
		var gold: bool = s.fleet.hours.hand[focus]==H.gold(n)
		bonus = "+14 trade" if gold else "+6 trade"
		var towns := H.towns(s)
		bonus += "   •   Gold in %d/3 towns to link early"%towns if towns<3 else "   •   Early links unlocked"
	h.label(824,230,bonus,17,h.GOLD)
	if next<H.SIZE:
		var ready := H.fitted(s,next%3)
		var heading := "Choose a pair   •   280M brass to start"
		if running: heading = "Next   •   %s   •   %d → %d"%[H.NAME[next%3],hour(H.gold(next)),hour(H.target(next))]
		h.label(824,276,heading,18,h.WHITE,true)
		for j in 3:
			var y := tray(j).position.y
			var ink: Color = h.MINT if ready==j else h.GOLD if held==j else h.EDGE
			h.panel(824,y,377,64,Color("413424") if slot==j else h.PANEL,h.GOLD if slot==j else ink,12)
			var t: int = H.TEETH[j]
			var delta := H.sweep(next,j)%12
			h.label(840,y+26,"%d → %d     %s%d h"%[t,60-t,"+" if delta>=0 else "",delta],18,h.WHITE,true)
			var load := H.load_for(s,next,j)
			var rpm: float = s.Rain.forecast(s,load-H.load_at(s)).z*absf(H.feed(s,next%3))*H.gain(j)
			h.label(840,y+49,"%.1f N·m feed   •   %.1f rpm hand"%[load,rpm],16,h.FAINT)
			if slot==j: h.label(1093,y+26,"Release" if docking else "Park here",17,h.GOLD,true)
			elif ready==j: h.label(1107,y+26,"Linked" if linked else "Staged" if running else "Fitted",16,h.MINT,true)
	else:
		var required: float = s.Chorus.sweep(s,focus,s.Chorus.part(0,focus))
		h.label(824,276,"Grand Chime   •   Dawn needs %.2f turns"%(required/12.),18,h.WHITE,true)
		for j in 3:
			var y := tray(j).position.y
			var chosen: bool = s.fleet.hours.get("dawn",-1)==j
			var ink: Color = h.MINT if chosen else h.GOLD if held==j else h.EDGE
			h.panel(824,y,377,64,Color("413424") if slot==j else h.PANEL,h.GOLD if slot==j else ink,12)
			var teeth: int = H.TEETH[j]
			h.label(840,y+26,"%d → %d"%[teeth,60-teeth],18,h.WHITE,true)
			h.label(840,y+49,"%.2f hand turns at Dawn"%(s.Chorus.sweep(s,focus,j)/12.),16,h.FAINT)
			if slot==j: h.label(1093,y+26,"Release" if docking else "Park here",17,h.GOLD,true)
			elif chosen: h.label(1107,y+26,"Staged",16,h.MINT,true)
	if running:
		var u := H.progress(s)
		var rpm: float = s.Honey.rpm(s)*absf(H.feed(s,focus))*H.gain(k)
		h.label(824,564,"Sending   %d%%   •   %.1f rpm"%[u*100.,rpm],20,h.MINT,true)
		h.draw_rect(Rect2(824,585,376,8),h.EDGE)
		h.draw_rect(Rect2(824,585,376*u,8),h.MINT)
		tip = "Drag the next pair to the hub to prepare the next clock" if next<H.SIZE else "Sending the final signal"
		if next==H.SIZE:
			tip = "At 50% drag a pair to the hub to prepare Dawn"
			if u>=.5: tip = "Match Dawn’s hand turns   •   Drag the pair to the hub"
			if s.fleet.hours.has("dawn"): tip = "Dawn pair ready   •   V after arrival to open the Grand Chime"
		elif linked:
			tip = "Linked   •   Pull hub → %d to cancel and recover 280M"%hour(goal)
		elif ready_link:
			tip = "Pull %d → hub to start %s on arrival   •   280M brass"%[hour(goal),H.NAME[next%3]]
		elif H.aligned(s):
			tip = "Pair aligned   •   At 50%% pull %d → hub to link clocks"%hour(goal)
		elif next<H.SIZE and H.fitted(s,next%3)>=0:
			tip = "Match the next pair to %d → %d to link clocks"%[hour(goal),hour(H.target(next))]
		if slot>=0 and (u<.5 or held==6):
			tip = "Pair still fits   •   Pull hub to gold card to shed 40% load" if next<H.SIZE else "Last signal   •   Pull hub to the current pair to park the setter"
		if rpm<.01 and slot<0: tip = "Stalled   •   Select Reduction"
	else:
		var status := "Gold departure   •   Teal arrival"
		if k>=0:
			tip = "Drag from the hub to a departure hour   •   Land on %d"%hour(goal)
			status = "Start + offset = arrival"
			if n<3: status = "Start at %d to arrive at %d"%[hour(H.launch(n,k)),hour(goal)]
			if hover>=0: status = "Leave at %d   →   Arrive at %d"%[hour(hover),hour(predicted)]
		if trying: status = "Preview   •   Gold departure"
		h.label(824,564,status,19,h.MINT,true)
	var footer := "Stage at the hub   •   F1 for controls" if next<H.SIZE else "Match Dawn’s turns   •   F1 for controls"
	if slot>=0:
		footer = "Park setter   •   %.1f → %.1f N·m feed"%[H.load_at(s),H.load_at(s)*.6]
	elif H.released(s) and not linked:
		footer = "Setter parked   •   %.1f N·m feed   (−40%%)"%H.load_at(s)
	if linked: footer = "280M paid   •   %s starts next"%H.NAME[next%3]
	elif ready_link and slot<0 and not H.released(s): footer = "Link ready   •   Pull the teal hour inward"
	if not running:
		footer = "+6 trade   •   Gold in %d/3 towns to link early"%H.towns(s) if H.towns(s)<3 else "+6 trade   •   Early links unlocked"
		if hover>=0:
			footer = "Miss   •   Aim for arrival at %d"%hour(goal) if predicted!=goal else "+14 trade   •   Gold departure" if hover==H.gold(n) else "+6 trade   •   Standard departure"
	if linked and slot>=0:
		tip = "Pull hub to gold card for −40% load   •   Hub to teal to cancel"
		footer = "Linked   •   %.1f → %.1f N·m feed"%[H.load_at(s),H.load_at(s)*.6]
	elif linked and s.fleet.hours.get("early",false) and not H.released(s):
		footer = "280M paid   •   Park the setter at 50%"
	if linked and H.released(s): footer = "Linked   •   Setter parked   •   −40% load"
	if direct and slot<0 and s.Honey.rpm(s)>.01:
		tip = "Early link   •   Drag the next pair to %d for 280M   •   Hub to fit free"%hour(goal)
	if trying:
		footer = "From %d → %d   •   %s"%[hour(H.gold(next)),hour(arrival),"Gold match   +14 trade" if matches else "Need %d for gold"%hour(H.target(next))]
		if not running: tip = "Release at the hub to fit   •   Any pair can earn 6 trade"
		elif direct:
			tip = "Drop on %d to link for 280M   •   Hub to fit free"%hour(goal) if matches else "Try another pair to link   •   Hub to fit this one free"
		else: tip = "Drop at the hub to prepare %s"%H.NAME[next%3]
	h.label(824,632,footer,17,h.GOLD if linked or matches else h.WHITE)
	if held==6 and order==n and slot>=0:
		var at: Vector2 = Vector2(1172,tray(slot).get_center().y) if docking else g.north.pointer
		h.draw_circle(at,16,h.INK,false,12,true)
		h.draw_circle(at,16,h.GOLD,false,8,true)
		for j in 8: h.draw_circle(at+Vector2.from_angle(j*TAU/8)*16,2,h.INK)
	return [title,notice if notice and order==n else tip]
