extends RefCounted
const P = preload("res://mosaic.gd")
const R = P.R
const M = preload("res://metalwork.gd")
const GLASS := [Color("49fada"),Color("55bbff"),Color("b990ff"),Color("ff759a"),Color("ff9952"),Color("ffea78")]
const GOLD := Color("ffc356")
const DARK := Color("173767")
const U := Vector3.UP
const HELP := Rect2(930,625,124,49)
const DESIGN := Rect2(392,100,496,80)
const SWITCH := Rect2(901,102,221,72)
var held_ray := -1
const VIEW := Rect2(218,625,148,49)
var halo: Node3D
var panes: MeshInstance3D
var fitted := -1
var crowned := -1
var jewels := []
var levers := []
var punches := []
var last_distance := -1.
var visited := 0
var hint := -1
var clutch_ray := -1
var heard_ray := -1
var heard_cams := 0

# Establish a baseline on entry. Never play contacts from a previous
# lap, a saved trip, or a camera visit to another part of the railway.
func listen(v,g) -> int:
	var s = g.state
	if not v.inside or v.close!=-1 or not P.ready(s) or not R.active(s):
		heard_ray = -1
		return 0
	var w: Dictionary = s.fleet.mosaic
	var tripped := P.automatic(w) & int(w.get("released",0))
	var fresh := tripped & ~heard_cams if heard_ray==P.count(s) else 0
	heard_ray = P.count(s)
	heard_cams = tripped
	for i in 8:
		if fresh&(1<<i):
			g.play_sound(g.LATCH,-13.,v.guide(g,R.lane(i)).x,1.16 if i<6 else .87)
	return fresh


static func center(c) -> Vector3:
	return c.districts.location(5)+U*4.01

# The Sun belongs to the central city, which can be loaded and viewed
# before the industrial skyline is streamed in.
func sync_sun(c,s):
	if not P.ready(s):
		if halo:
			halo.queue_free()
			halo = null
			fitted = -1
		return
	if not halo:
		halo = c.group(c,center(c))
		var frame := M.new()
		frame.ring(2.96,3.1,0.,.14,GOLD,96)
		frame.ring(3.1,3.16,-.012,.095,DARK,96)
		for j in 8:
			var a := PI*j/4.
			frame.bar(a,2.335,3.09,.09,-2.488,.10,GOLD)
			frame.bar(a,2.99,3.09,.09,-1.254,2.368,GOLD)
			frame.bar(a,2.965,3.115,.145,-.25,.12,DARK)
		frame.attach(halo,c.metal)
		panes = MeshInstance3D.new()
		panes.material_override = c.metal
		halo.add_child(panes)
	var total: int = s.fleet.mosaic.get("crowns",[]).size()
	if fitted==P.count(s) and crowned==total: return
	crowned = total
	fitted = P.count(s)
	if not fitted: return
	var m := M.new()
	for i in fitted:
		# Lay opposite rays in pairs, filling all eight lantern bays in turn.
		var sector: int = [0,4,2,6,1,5,3,7][i%8]*6+i/8
		var a := sector*TAU/48.
		var b := a+TAU/48.
		var pattern := P.stamp(s.fleet.mosaic.log[i])
		var length := 1.08+.145*absf(sector%6-2.5)
		m.strip(m.radial(a,3.16+length),m.radial(b,3.16+length),3.16,0.,.08,GOLD)
		# Two small enamel inlays on the top face of the inner bezel.
		for heavy in 2:
			if not s.fleet.mosaic.log[i]&(64<<heavy): continue
			var angle := (a+b)*.5+(.029 if heavy else -.029)
			m.bar(angle,2.964,3.098,.136,.088,.036,DARK)
			m.bar(angle,2.98,3.082,.098,.122,.032,GLASS[3+heavy])
		if i in s.fleet.mosaic.get("crowns",[]):
			var tip := 3.16+length
			m.strip(m.radial(a+.003,tip+.17),m.radial(b-.003,tip+.17),tip,0.,.08,GOLD)
			m.strip(m.radial(a+.024,tip+.14),m.radial(b-.024,tip+.14),tip+.03,.064,.048,GLASS[0])
		for j in 6:
			var r := 3.16+length*(j+.5)/6.
			var color: Color = GLASS[j] if pattern&(1<<j) else DARK
			var edge := length/12.-.017
			var p := m.radial(a+.006,r+edge)
			var q := m.radial(b-.006,r+edge)
			m.strip(p,q,r-edge,.065,.05,color)
			var points := [p.normalized()*(r-edge),q.normalized()*(r-edge),q,p]
			for k in 4: points[k] += U*.09
			var gem := m.radial((a+b)*.5,r)+U*.144
			m.quad(points[0].lerp(gem,.95),points[1].lerp(gem,.95),points[2].lerp(gem,.95),points[3].lerp(gem,.95),color)
			for k in 4:
				var left: Vector3 = points[k]
				var right: Vector3 = points[(k+1)%4]
				m.quad(left,right,right.lerp(gem,.95),left.lerp(gem,.95),color.lightened(.09) if k==1 else color)
	panes.mesh = m.bake()

func sync(v,map,s):
	if not P.ready(s):
		jewels.clear()
		levers.clear()
		punches.clear()
		hint = -1
		return
	var c = map.city
	if not levers:
		last_distance = -1.
		var posts = c.group(v.root,Vector3.ZERO)
		for i in 8:
			var normal := Vector3.BACK*(1. if i<4 else -1.)
			var foot: Vector3 = v.site(i)-normal*4.22-U*.88
			c.drum(posts,foot+U*3.05,.19,6.10,GOLD,-1,12)
			c.drum(posts,foot+U*6.04,.53,.29,DARK,-1,12)
			var arm = c.group(v.root,foot+U*6.3)
			c.drum(arm,Vector3.ZERO,.39,.23,GOLD,-1,12)
			c.box(arm,normal*.94,Vector3(.26,.21,1.17),GOLD)
			var end := normal*1.63
			c.drum(arm,end,.39,.39,GLASS[i%6],-1,12)
			map.Batch.bake_upright(arm,c.metal)
			var punch = c.group(arm,end)
			c.drum(punch,-U*.70,.115,1.40,GOLD,-1,12)
			c.drum(punch,-U*1.4975,.29,.195,DARK,-1,12)
			map.Batch.bake_upright(punch,c.metal)
			punches.append(punch)
			levers.append(arm)
		map.Batch.bake_upright(posts,c.metal)
		c.box(v.car,U*1.31,Vector3(4.72,.35,1.82),GOLD)
		for i in 6:
			var p := Vector3(P.tile(i),1.59,0.)
			c.box(v.car,p,Vector3(.72,.21,1.78),DARK)
			jewels.append(c.box(v.car,p+U*.17,Vector3(.66,.13,1.72),GLASS[i]))
	var w: Dictionary = s.fleet.mosaic
	var distance := R.distance(s)
	if distance==last_distance: return
	last_distance = distance
	for i in 8:
		var active := bool(w.aboard&(1<<i))
		var d := absf(distance-R.delivery(i)+R.LEAD)
		# Park parallel to the track. The ram stays clear of the cab until
		# the first tile is underneath. At full stroke its face is at 3.825.
		levers[i].rotation.y = -PI*.5*(1.+(1.-smoothstep(2.4,5.,d)) if active else 1.)
		punches[i].position.y = 1.20*(1.-P.stroke(i,distance) if active else 1.)
	var bits := P.stamp(w.aboard,distance)
	for j in 6:
		jewels[j].material_override = c.finish_for(GLASS[j] if bits&(1<<j) else DARK)

func toggle_view(v,g):
	if v.close>=0: g.north.view_rail(g)
	elif P.begin(g.state): g.save()
	elif P.ready(g.state):
		g.north.view_rail(g,-2 if v.close==-1 else -1)
		g.survey.arrive(g)
	else: g.north.view_rail(g,0)

func sweep(v,g,p):
	var i: int = v.stop(g,p)
	if i<0:
		for j in levers.size():
			if g.screen_point(levers[j].global_position).distance_to(p)<24: i = j
	if i<0 or visited&(1<<i): return
	visited |= 1<<i
	if P.toggle(g.state,i):
		hint = -1
		g.play_sound(g.SEAT,-10.)

func pull_clutch(v,g,p) -> bool:
	var ready := P.releasable(g.state)
	for i in 8:
		var lane := R.lane(i)
		if ready&(1<<i) and v.guide(g,lane).distance_to(p)<37.:
			clutch_ray = P.count(g.state)
			v.held = 14+lane
			return true
	return false

func press(v,g,p):
	visited = 0
	held_ray = P.index(g.state)
	if v.close==-2 or VIEW.has_point(p): v.held = 11
	elif pull_clutch(v,g,p): return true
	elif g.state.fleet.mosaic.queued: v.held = 19 if HELP.has_point(p) else -1
	elif held_ray>=28 and (DESIGN.has_point(p) or SWITCH.has_point(p)) and P.matched(g.state): v.held = 18
	elif HELP.has_point(p) and held_ray<P.SIZE and not P.matched(g.state): v.held = 12
	elif P.count(g.state)==P.SIZE:
		v.held = 6 if v.stop(g,p)>=0 else 8
	elif v.hub(g,0).distance_to(p)<58: v.held = 13
	else:
		v.held = 10
		sweep(v,g,p)
	return true

func suggest(s) -> int:
	var best := -1
	var cost := 9
	for plan in 1<<P.stations(P.index(s)):
		if P.stamp(plan)!=P.PANELS[P.index(s)]: continue
		var diff: int = plan^s.fleet.mosaic.draft
		var edits := 0
		var next := -1
		for j in 8:
			if diff&(1<<j):
				edits += 1
				next = j
		if edits<cost:
			cost = edits
			best = next
	return best

func release(v,g,k,p):
	var s = g.state
	if k==18 or k==19:
		if held_ray!=P.index(s): return
		if k==18:
			if not P.exchange(s,v.stop(g,p)): return
		elif not HELP.has_point(p) or not P.refund(s,held_ray): return
		hint = -1
		g.play_sound(g.LATCH,-8.,p.x)
		g.save()
	elif k in range(14,18):
		var i: int = v.stop(g,p)
		if P.release_die(s,k-14,i,clutch_ray):
			g.play_sound(g.LATCH,-7.,p.x)
			g.save()
		clutch_ray = -1
	elif k==11 and (v.close==-2 or VIEW.has_point(p)): toggle_view(v,g)
	elif k==12 and HELP.has_point(p) and P.index(s)<P.SIZE: hint = suggest(s)
	elif k==10:
		sweep(v,g,p)
		if visited: g.save()
	elif k==13 and v.hub(g,1).distance_to(p)<58:
		if P.send(s):
			hint = -1
			g.play_sound(g.LATCH,-8.)
			g.save()
		else:
			v.note = "Match the design before sending" if s.brass>=P.PRICE else "Need 1B brass"

func cells(h,x,y,bits,step):
	for j in 6:
		var p := Vector2(x+(j-2.5)*step,y)
		var r: float = step*.36
		h.draw_circle(p,r,GLASS[j] if bits&(1<<j) else h.EDGE)
		h.draw_circle(p,r,h.WHITE if bits&(1<<j) else h.FAINT,false,1.,true)
		if bits&(1<<j): h.draw_circle(p,r*.32,h.INK)

func overlay(v,h) -> Array:
	var g = h.game
	var s = g.state
	var w: Dictionary = s.fleet.mosaic
	var n := P.index(s)
	var title := "Sunburst   •   %d / 48 rays   •   +%d trade"%[P.count(s),P.earned(s)]
	if v.close>=0: return [title,"%s   •   Tap anywhere or press V to return"%R.STOPS[v.close]]
	if v.close==-2: return [title,"Eternal Sun   •   Tap anywhere or press V to return"]
	var help := "Tap or sweep presses to flip tiles   •   Match both rows   •   V to see the Sun"
	if n<P.SIZE and not w.queued:
		var design: int = P.PANELS[n]
		var dragging: bool = v.held==18 and n==held_ray
		var over: int = v.stop(g,g.north.pointer) if dragging else -1
		var plan := P.alternate(w.draft,over)
		var draft := P.stamp(plan)
		var match_color: Color = h.MINT if design==draft else GOLD
		h.panel(392,100,496,80,h.INK,match_color,16)
		h.label(414,131,"Ray %d"%(n+1),18,GOLD,true)
		h.label(414,163,"Preview",17,h.WHITE)
		cells(h,594,125,design,32)
		cells(h,594,157,draft,32)
		h.label(710,131,"+%d trade   •   1B"%P.bonus(plan) if design==draft else "Match   •   1B to send",16,h.WHITE)
		var load: float = P.weight(plan)*s.Rime.ratio(s)
		var speed: float = s.Rain.forecast(s,load-R.load_at(s)).z*s.Rime.ratio(s)*R.R*TAU/60.
		h.label(710,163,"%.2f N·m   %.1f m/s"%[load,speed],16,match_color)
		for i in P.stations(n):
			var p: Vector2 = v.tag(g,i)
			var on := bool(plan&(1<<i))
			var lit: bool = hint==i or not n and not w.draft and i==2 or (plan^w.draft)&(1<<i) or dragging and i>=6
			var tint: Color = GOLD if lit else h.MINT if on else h.EDGE
			h.panel(p.x-77,p.y-29,154,58,h.INK,tint,12)
			h.label(p.x-77,p.y-5,R.STOPS[i]+("   ON" if on else "   off"),16,tint if on or lit else h.FAINT,true,154)
			cells(h,p.x,p.y+12,P.DIES[i],21)
		if not n and not w.draft: help = "Tap Cedar to flip tile 3   •   Match the two rows"
		elif not n and design!=draft: help = "Keep only Cedar on   •   Tap a lit press to switch it off"
		elif n<6: help = "Tap or sweep the presses   •   Two flips on a tile cancel"
		elif n in [6,16]: help = "Paired presses flip two tiles   •   Flip one again to clear it"
		if hint>=0: help = "Flip the press at "+R.STOPS[hint]
		if design==draft:
			h.panel(149,102,230,72,h.INK,h.MINT,14)
			h.label(149,129,"+%s brass / turn"%h.amount(s.North.trade_gain(s,P.bonus(plan))),17,h.MINT,true,230)
			h.label(149,157,"Crown adds +6 trade",16,h.WHITE,false,230)
			help = "Drag left pulley to right to "+("queue the next ray" if R.active(s) else "send the car")
			for k in 2: h.draw_arc(v.hub(g,k),49,0.,TAU,64,GOLD,3.,true)
			if v.held==13: h.draw_line(v.hub(g,0),g.north.pointer,GOLD,3.,true)
			elif n>=28:
				help = alternatives(v,h,s,plan,dragging,over)
		if draft!=design:
			h.panel(HELP.position.x,625,124,49,h.INK,h.EDGE,12)
			h.label(930,656,"Hint",17,h.WHITE,true,124)
	elif w.queued:
		h.panel(930,625,124,49,h.INK,GOLD,12)
		h.label(930,656,"Refund 1B",16,GOLD,true,124)
		help = "Ray %d queued   •   Refund to edit before departure"%(n+1)
	else: help = "Tap a station to inspect   •   V for the Sun" if not R.active(s) else "Final ray in production"
	var ready := P.releasable(s)
	var service := P.count(s)==P.SIZE
	if w.queued or n==P.SIZE:
		var caption := "Ray %d   •   %d / 48 crowns"%[P.count(s)+1,w.get("crowns",[]).size()]
		if service: caption = "Service the rollers to recover missed crowns" if ready else "All 48 crowns fitted"
		elif w.queued: caption += "   •   Ray %d queued"%(n+1)
		h.panel(395,103,490,48 if service else 80,h.INK,h.EDGE,14)
		if not service:
			var free: int = w.get("released",0)
			var auto := P.automatic(w)
			var next := -1
			var tripped := 0
			var trips := 0
			for i in 8:
				if auto&(1<<i):
					trips += 1
					if free&(1<<i): tripped += 1
				elif next<0 and w.aboard&(1<<i) and not free&(1<<i):
					next = i
			var cue := "Crown ready"
			if next>=0:
				var trained := bool(w.get("trained",0)&(1<<next))
				cue = ("Seal at " if trained else "Teach ")+R.STOPS[next]
				if not ready:
					var p: Vector2 = v.tag(g,next)
					h.panel(p.x-64,p.y-20,128,40,h.INK,GOLD,12)
					h.label(p.x-64,p.y+6,R.STOPS[next],16,GOLD,false,128)
			var status := "Auto   %d / %d"%[tripped,trips] if trips else "Manual"
			h.label(395,165,status+"    •    "+cue,17,h.MINT,false,490)
		h.label(395,133,caption,17,h.WHITE,false,490)
	var pulling: bool = v.held in range(14,18) and clutch_ray==P.count(s)
	if ready:
		for i in 8:
			if not ready&(1<<i): continue
			var lane := R.lane(i)
			if pulling and v.held!=14+lane: continue
			var source: Vector2 = v.guide(g,lane)
			var target: Vector2 = v.tag(g,i)
			var dir := (target-source).normalized()
			h.draw_circle(source,25,h.INK)
			h.ring(source,23,GOLD)
			h.draw_circle(source,10,GOLD)
			h.draw_line(source+dir*25.,target-dir*36.,h.INK,7.,true)
			h.draw_dashed_line(source+dir*25.,target-dir*36.,h.MINT,3.,6.)
			var point := target-dir*32.
			var wing := dir.orthogonal()*8.
			h.draw_colored_polygon(PackedVector2Array([point,point-dir*12.+wing,point-dir*12.-wing]),h.MINT)
			if w.queued or n==P.SIZE:
				h.panel(target.x-77,target.y-26,154,52,h.INK,h.MINT,12)
				h.label(target.x-77,target.y+6,("Service " if service else "Seal " if w.get("trained",0)&(1<<i) else "Teach ")+R.STOPS[i],16,h.MINT,false,154)
			else:
				h.draw_rect(Rect2(target-Vector2(79,31),Vector2(158,62)),h.MINT,false,2.)
		if pulling:
			h.draw_line(v.guide(g,v.held-14),g.north.pointer,GOLD,3.,true)
		if pulling or w.queued or n==P.SIZE or (v.held<0 and hint<0 and not P.matched(s)):
			help = "Gold roller → teal press to shed load   •   Release all for +6 trade"
			if service: help = "Drag each gold hub to its teal stations   •   V to inspect the Sun"
	elif R.active(s) and (w.queued or n==P.SIZE):
		if w.get("released",0)==w.aboard: help = "All presses free   •   Turquoise crown and +6 trade on arrival"
		else: help = "Trained presses release automatically   •   Seal the last by hand"
	h.panel(218,625,148,49,h.INK,GOLD,12)
	h.label(218,656,"Sun   [V]",17,GOLD,true,148)
	h.panel(382,625,534,49,h.INK,h.EDGE,12)
	if R.active(s):
		var d := R.distance(s)
		h.label(396,656,"%.2f N·m"%(P.running_weight(s)*s.Rime.ratio(s)),16,h.WHITE)
		cells(h,573,650,P.stamp(w.aboard,d),25)
		h.label(666,656,"%d%%   •   %.1f m/s"%[100.*d/R.LAP,s.Honey.rpm(s)*s.Rime.ratio(s)*R.R*TAU/60.],17,h.MINT)
		h.draw_rect(Rect2(382,615,534,5),h.EDGE)
		h.draw_rect(Rect2(382,615,534*d/R.LAP,5),h.MINT)
		for i in 8:
			if P.automatic(w)&(1<<i) and d>=P.clear_at(i) and d<P.clear_at(i)+3.:
				var phase := (d-P.clear_at(i))/3.
				h.ring(v.guide(g,R.lane(i)),18.+phase*29.,h.MINT,1.-phase)
			if w.aboard&(1<<i):
				var tick := Vector2(382.+534.*P.clear_at(i)/R.LAP,617.)
				h.draw_circle(tick,7.,h.INK)
				if w.get("released",0)&(1<<i): h.draw_circle(tick,5.,h.MINT)
				elif P.automatic(w)&(1<<i): h.draw_circle(tick,4.,h.MINT,false,2.,true)
				else: h.draw_circle(tick,5.,GOLD)
	else: h.label(382,656,"Presses ready" if n<P.SIZE else "Sunburst restored",17,h.MINT,true,534)
	return [title,v.note if v.note else help]

func alternatives(v,h,s,plan: int,dragging: bool,over: int) -> String:
	var g = h.game
	var draft: int = s.fleet.mosaic.draft
	h.panel(901,102,221,72,h.INK,GOLD,14)
	h.label(901,129,"Switch presses",17,GOLD,true,221)
	h.label(901,157,"Drag ray to Holly or Ivy",16,h.WHITE,false,221)
	if dragging:
		var p: Vector2 = g.north.pointer
		if over in [6,7]:
			p = v.tag(g,over)+Vector2(0,-36)
		var edge := Vector2(402,DESIGN.end.y+1)
		if not DESIGN.has_point(p) and not SWITCH.has_point(p) and edge.distance_to(p)>12:
			g.north.arrow(h,edge,p,GOLD,false)
		if plan!=draft:
			var delta: float = (P.weight(plan)-P.weight(draft))*s.Rime.ratio(s)
			var gain := P.bonus(plan)-P.bonus(draft)
			return "%s   •   %+d trade   •   %+.2f N·m   •   Release to swap"%[R.STOPS[over],gain,delta]
		return "Hold over a heavy press to compare   •   Release elsewhere to cancel"
	return "Pull left pulley to right to "+("queue" if R.active(s) else "send")+"   •   Or compare heavy presses"
