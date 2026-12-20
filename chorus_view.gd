extends RefCounted
const C = preload("res://chorus.gd")
const H = preload("res://hours.gd")
const STEP := TAU/12.
const U := Vector3.UP
const Z := Vector3.BACK
var voices := []
var previous := []
var seen := -1
var start := -1.
var note := ""
var hits := [0,0,0]

func mount(map,d,i: int):
	var c = map.city
	var frame = c.group(d.root,Vector3.ZERO)
	var rim := Color("ffbb51")
	c.drum(frame,U*.695,.125,.16,rim)
	c.drum(frame,U*.808,.095,.07,rim)
	var bell = map.highlift.part(c,frame,map.choir.bell(i))
	bell.position = U*.84
	bell.scale = Vector3.ONE*.335
	c.drum(frame,U*1.32,.075,.12,rim,.04,12)
	map.Batch.bake_upright(frame,c.metal)
	d.socket = c.drum(d.root,Vector3.ZERO,.09,.187,Color("122239"))
	d.bell = frame
	d.leaves = 0

# The fixed bezel gains a quarter of its enamel pattern per movement.
# Keep every new part above the input gear, below the lifted bell.
func decorate(map,s,d,i: int):
	var m := preload("res://metalwork.gd").new()
	var edge := Color("ffc969")
	var enamel: Color = [Color("169599"),Color("b93c22"),Color("5944a8")][i]
	for j in C.count(s):
		var a := PI-j*TAU/24.
		var length := 2.60 if j%3 else 2.88
		var gold: bool = s.fleet.chorus.log[j][1][i]==C.accent(j,i)
		var r := m.radial(a,1.)
		var side := U.cross(r)
		var base := r*2.11+U*.44
		var end := r*length+U*.44
		var width := .165 if j%3 else .21
		var left := base.lerp(end,.42)+side*width
		var right := base.lerp(end,.42)-side*width
		var corners := [base,left,end,right]
		var core := base.lerp(end,.44)
		for k in 4:
			var p: Vector3 = corners[k]
			var q: Vector3 = corners[(k+1)%4]
			var v := p.lerp(core,.23)+U*.085
			var w := q.lerp(core,.23)+U*.085
			m.quad(p-U*.09,q-U*.09,q,p,edge.darkened(.25))
			m.quad(p,q,w,v,edge)
			m.quad(v,w,w.lerp(core,.55)+U*.08,v.lerp(core,.55)+U*.08,enamel)
		var up := U*.11825
		m.quad(base.lerp(core,.6535)+up,left.lerp(core,.6535)+up,end.lerp(core,.6535)+up,right.lerp(core,.6535)+up,edge if gold else Color("78f5ff"))
	if d.leaves: d.frieze.mesh = m.bake()
	else:
		d.frieze = map.highlift.part(map.city,d.root,m.bake())
		d.frieze.position = d.hand.position
	d.leaves = C.count(s)

func sync(map,s,d,i: int):
	if not d.has("bell"): mount(map,d,i)
	if d.leaves<C.count(s): decorate(map,s,d,i)
	var j: int = s.fleet.chorus.bells[i]
	var radial := Z.rotated(U,PI-j*STEP)
	d.bell.position = d.hand.position+radial*2.08
	d.socket.position = d.bell.position+U*.711
	var diff := absf(angle_difference(j*STEP,C.tick(s,i)*STEP))
	d.bell.position.y += .11*(1.-smoothstep(0.,.23,diff))

func sound(g,i: int,n: int):
	if g.state.muted: return
	g.chamber.feature()
	while voices.size()<3:
		var channel := AudioStreamPlayer.new()
		channel.bus = g.effects_bus
		channel.stream = g.BELL
		channel.volume_db = -10.
		g.add_child(channel)
		voices.append(channel)
	voices[i].pitch_scale = pow(2.,C.NOTES[mini(3,n/6)][i]/12.)
	voices[i].play()
	hits[i] += 1

func tick(g,delta: float):
	var s = g.state
	if not g.north.hours.inside or not C.ready(s):
		previous.clear()
		seen = -1
		return
	var n := C.count(s)
	var w: Dictionary = s.fleet.chorus
	var playing := C.active(s)
	if seen!=n: note = ""
	if playing and (previous.is_empty() or start!=w.start):
		previous = s.fleet.hours.hand.duplicate()
		# Arriving from another district must not replay old strikes.
		if seen<0:
			for i in 3: previous[i] = C.tick(s,i)
	var finished := start>=0 and not playing
	if delta>0 and delta<.18 and not previous.is_empty() and (playing or finished):
		for i in 3:
			var now := C.tick(s,i)
			var step: float = angle_difference(previous[i]*STEP,now*STEP)/STEP
			if C.strikes(previous[i],step,w.bells[i]): sound(g,i,seen if finished else n)
	if playing:
		for i in 3: previous[i] = C.tick(s,i)
	else: previous.clear()
	seen = n
	start = w.start

func row(i: int) -> Rect2:
	return Rect2(821,206+113*i,384,101)

func home(i: int) -> Vector2:
	return row(i).position+Vector2(56,51)

func at(p: Vector2) -> int:
	for i in 3:
		if row(i).has_point(p): return i
	return -1

func press(v,g,p: Vector2):
	v.held = -1
	note = ""
	var s = g.state
	v.order = C.count(s)
	var i := at(p)
	if i>=0: v.held = i
	elif not C.active(s):
		if v.hub(g).distance_to(p)<45: v.held = 3
		elif v.hub(g,s.fleet.chorus.bells[v.focus]).distance_to(p)<44: v.held = 4
		else: note = "Drag the bell around the rim"

func release(v,g,p: Vector2):
	var s = g.state
	var k: int = v.held
	v.held = -1
	if k<0 or v.order!=C.count(s): return
	if k<3:
		var j := at(p)
		if j==k:
			g.north.view_hours(g,k)
			return
		if not C.swap(s,k,j): return
	elif k==4:
		if not C.hang(s,v.focus,v.nearest(g,p)): return
	elif v.hub(g,s.fleet.chorus.bells[v.focus]).distance_to(p)>45: return
	elif not C.matched(s):
		note = "Match all three strike counts first"
		return
	elif not C.play(s):
		note = "Need 480M brass" if s.brass<C.PRICE else "Finish the current order first"
		return
	g.play_sound(g.SEAT,-9.)
	g.save()

func dial(h,s,i: int):
	var p := home(i)
	h.draw_circle(p,40,h.INK)
	h.ring(p,39,h.EDGE)
	for j in 12:
		var r := Vector2.UP.rotated(j*STEP)
		h.draw_circle(p+35*r,2,h.FAINT)
		if j==s.fleet.chorus.bells[i]: h.draw_circle(p+35*r,5,h.GOLD)
	var tip := p+Vector2.UP.rotated(STEP*C.tick(s,i))*30.
	h.draw_line(p,tip,h.MINT,3,true)
	h.draw_circle(p,5,h.MINT)

func overlay(v,h) -> Array:
	var g = h.game
	var s = g.state
	var w: Dictionary = s.fleet.chorus
	var n := C.count(s)
	var live := C.active(s)
	var encore := n==C.SIZE
	var title := "Grand Chime   •   %d / 24   •   +%d trade"%[n,C.reward(s)]
	var focus: int = v.focus
	var bell: int = w.bells[focus]
	var center: Vector2 = v.hub(g)
	var pointer: Vector2 = g.north.pointer
	var hover: int = v.nearest(g,pointer) if v.held==4 else -1
	var ok := C.matched(s)
	var tip := "Drag a town onto another to swap gears   •   Tap a town to visit"
	h.panel(802,116,422,553,h.INK,h.EDGE,18)
	var name := "Open rehearsal" if encore else "%s   •   %d / 6"%[C.NAMES[n/6],1+n%6]
	h.label(823,156,name,24,h.GOLD,true)
	h.label(823,187,"Tap to visit   •   Drag between rows to swap" if not live else "Tap a town to see its clock",17,h.WHITE)
	var needs_gears := false
	var swap_to := at(pointer) if not live and v.held in range(3) else -1
	var preview: bool = swap_to>=0 and swap_to!=v.held
	for i in 3:
		var changed: bool = preview and i in [swap_to,v.held]
		var k := H.fitted(s,swap_to+v.held-i if changed else i)
		var pair: int = H.TEETH[k]
		var slot: int = hover if i==focus and hover>=0 else w.bells[i]
		var travel := C.sweep(s,i,k)
		var count := C.strikes(s.fleet.hours.hand[i],travel,slot)
		var want := count if encore else C.target(s,i)
		var can := count==want
		if not can:
			for j in 12:
				if C.strikes(s.fleet.hours.hand[i],travel,j)==want: can = true
		needs_gears = needs_gears or not can
		var y := row(i).position.y
		h.panel(821,y,384,101,h.PANEL,h.GOLD if changed else h.MINT if i==focus else h.EDGE,13)
		dial(h,s,i)
		h.label(929,y+29,H.NAME[i],19,h.WHITE,true)
		var status := "Move bell" if can else "Swap gears"
		if live:
			count = C.strikes(s.fleet.hours.hand[i],C.tick(s,i)-s.fleet.hours.hand[i],slot)
			status = "Playing"
		elif count==want: status = "In tune"
		h.label(929,y+57,"%d → %d    •    %s"%[pair,60-pair,status],16,h.FAINT)
		h.label(929,y+84,"%d / %d strikes"%[count,want],17,h.MINT if live or count==want else h.GOLD)
		if not encore and w.bells[i]==C.accent(n,i): h.label(1117,y+84,"+5",17,h.GOLD,true)
	if live:
		tip = "Each pass rings one bell   •   All three hands share the drive"
		h.draw_rect(Rect2(825,569,375,9),h.EDGE)
		h.draw_rect(Rect2(825,569,375*C.progress(s),9),h.MINT)
		if s.Honey.rpm(s)<.01: tip = "Stalled   •   Select Reduction"
	else:
		if not needs_gears: tip = "Move the bell around the rim   •   Teal sockets match the requested count"
		if ok: tip = "Drag hub to bell for rehearsal   •   T to open the Sunline" if encore else "Drag the clock hub to its bell to play   •   480M brass"
		h.ring(center,32,h.MINT if ok else h.EDGE)
		for j in 12:
			var pos: Vector2 = v.hub(g,j)
			var valid := encore or C.forecast(s,focus,j)==C.target(s,focus)
			var gold := not encore and j==C.accent(n,focus)
			var ink: Color = h.GOLD if gold else h.MINT if valid else h.FAINT
			if j!=bell:
				h.draw_circle(pos,15,h.INK)
				h.draw_circle(pos,6 if valid else 3,ink)
			h.ring(pos,29 if j==bell else 16,ink)
			if hover==j: h.ring(pos,34,h.WHITE)
		var text := "+5 trade per gold socket" if not encore else "Try any rhythm   •   No trade cost"
		h.label(825,577,text,18,h.GOLD,true)
	if preview: tip = "Gold frames show the result   •   Release outside the rows to cancel"
	if v.held>=0:
		var src := home(v.held) if v.held<3 else center if v.held==3 else Vector2(v.hub(g,bell))
		if src.distance_to(pointer)>8: g.north.arrow(h,src,pointer)
	var load := C.load_for(s,swap_to,v.held) if preview else C.load_for(s)
	var rpm: float = s.Honey.rpm(s) if live else s.Rain.forecast(s,load).z
	h.label(825,631,"%.1f N·m feed    •    %.1f rpm    •    F1 help"%[load,rpm],16,h.WHITE)
	return [title,note if note else tip]
