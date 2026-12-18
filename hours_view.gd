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
	clocks.append({"root":root,"hand":hand,"pair":-1,"a":null,"b":null,"jewels":[]})

func sync(map,s):
	if not H.open(s):
		for d in clocks: d.root.queue_free()
		clocks.clear()
		return
	var n := H.count(s)
	for i in 3:
		if clocks.size()==i: build(map,i)
		var d: Dictionary = clocks[i]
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
	if order==H.SIZE: return true
	if not H.active(s) and hub(g).distance_to(p)<46:
		if H.fitted(s,focus)>=0: held = 3
		else: notice = "Fit a pair first"
	elif order+int(H.active(s))<H.SIZE:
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
	if k<3:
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
	if n==H.SIZE: return [title,"V to connect the three clocks for the Grand Chime"]
	var k := H.fitted(s,focus)
	var tip := "Drag a gear pair to the centre of the clock"
	var hub_pos := hub(g)
	var goal := H.target(n)
	var hover := nearest(g,g.north.pointer) if held==3 else -1
	var predicted := posmod(hover+H.sweep(n,k),12) if hover>=0 else -1
	for j in 12:
		var at := hub(g,j)
		var ink: Color = h.MINT if j==goal else h.GOLD if j==H.gold(n) else h.WHITE
		h.draw_circle(at,19,h.INK)
		h.ring(at,19,ink)
		h.label(at.x-18,at.y+6,str(hour(j)),17,ink,true,36)
		if j==goal and j==H.gold(n): h.ring(at,21,h.GOLD)
		if j==predicted: h.ring(at,25,h.MINT if j==goal else Color.SALMON)
		if j==hover: h.ring(at,23,h.GOLD)
	h.ring(hub_pos,32,h.GOLD if k<0 else h.MINT)
	if held>=0:
		var src := hub_pos if held==3 else tray(held).get_center()
		var dst: Vector2 = g.north.pointer if hover<0 else hub(g,hover)
		if hover>=0: dst = dst.move_toward(src,32.)
		if dst.distance_to(src)>5: g.north.arrow(h,src,dst)
	h.panel(802,116,422,553,h.INK,h.EDGE,18)
	h.label(824,157,"Watch %d   •   %s"%[n/3+1,H.NAME[focus]],24,h.GOLD,true)
	h.label(824,197,"Arrive at %d   •   %.1f input turns"%[hour(goal),H.turns(n)],20,h.MINT,true)
	h.label(824,230,"+8 trade for leaving at %d"%hour(H.gold(n)) if n==0 else "Relay the last arrival at %d for +8 trade"%hour(H.gold(n)),18,h.GOLD)
	if next<H.SIZE:
		var ready := H.fitted(s,next%3)
		var heading := "Choose a pair   •   280M brass to start"
		if running: heading = "Next   •   %s   •   %d → %d"%[H.NAME[next%3],hour(H.gold(next)),hour(H.target(next))]
		h.label(824,276,heading,18,h.WHITE,true)
		for j in 3:
			var y := tray(j).position.y
			var ink: Color = h.MINT if ready==j else h.GOLD if held==j else h.EDGE
			h.panel(824,y,377,64,h.PANEL,ink,12)
			var t: int = H.TEETH[j]
			var delta := H.sweep(next,j)%12
			h.label(840,y+26,"%d → %d     %s%d h"%[t,60-t,"+" if delta>=0 else "",delta],18,h.WHITE,true)
			var load := H.load_for(s,next,j)
			var rpm: float = s.Rain.forecast(s,load-H.load_at(s)).z*absf(H.feed(s,next%3))*H.gain(j)
			h.label(840,y+49,"%.1f N·m feed   •   %.1f rpm hand"%[load,rpm],16,h.FAINT)
			if ready==j: h.label(1107,y+26,"Staged" if running else "Fitted",16,h.MINT,true)
	if running:
		var u := H.progress(s)
		var rpm: float = s.Honey.rpm(s)*absf(H.feed(s,focus))*H.gain(k)
		h.label(824,564,"Sending   %d%%   •   %.1f rpm"%[u*100.,rpm],20,h.MINT,true)
		h.draw_rect(Rect2(824,585,376,8),h.EDGE)
		h.draw_rect(Rect2(824,585,376*u,8),h.MINT)
		tip = "Drag the next pair to the hub to prepare the next clock" if next<H.SIZE else "Sending the final signal"
		if rpm<.01: tip = "Stalled   •   Select Reduction"
	else:
		var status := "Gold departure   •   Teal arrival"
		if k>=0:
			tip = "Drag from the hub to a departure hour   •   Land on %d"%hour(goal)
			status = "Start + offset = arrival"
			if n<3: status = "Start at %d to arrive at %d"%[hour(H.launch(n,k)),hour(goal)]
			if hover>=0: status = "Leave at %d   →   Arrive at %d"%[hour(hover),hour(predicted)]
		h.label(824,564,status,19,h.MINT,true)
	h.label(824,632,"+6 trade per signal   •   F1 for controls",17,h.WHITE)
	return [title,notice if notice and order==n else tip]
