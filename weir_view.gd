extends RefCounted
const W = preload("res://weir.gd")
const M = preload("res://metalwork.gd")
const X := Vector3.RIGHT
const U := Vector3.UP
const Z := Vector3.BACK
const GOLD := Color("ffc460")
const DARK := Color("102e49")
const JADE := Color("14787a")
const MINT := Color("69ffe7")
const RED := Color("bc4533")
const TINT := [Color("23619d"),JADE,RED,Color("753b85")]
var inside := false
var wide := false
var focus := 0
var root: Node3D
var rows := []
var bays := []
var held := -1
var order := -1
var staging := false
var notice := ""
var screw: Mesh
const CHANNEL := 6.8
var trough: Mesh
var stream: Mesh
var rings := {}
var batches := []

const SPILL = preload("res://audio/spill.wav")
const SLUICE = preload("res://audio/sluice.wav")
var prior_gate := -1
var poured := false

# Snapshot on entry so restoring a raised gate or returning from the
# map never replays an impact. Listen to travel even while muted.
func listen(s) -> AudioStreamWAV:
	var n := W.count(s)
	var full := W.flow(s,n)>=1.
	var cue: AudioStreamWAV
	if prior_gate>=0 and n==prior_gate+1:
		cue = SLUICE
	elif n==prior_gate and full and not poured:
		cue = SPILL
	prior_gate = n
	poured = full
	return cue

func axis(map,lane: int,tier: int) -> Vector3:
	var p: Vector3 = map.road.origin(map,55+lane)
	for i in 2*tier+2: p -= Z*3.4
	return p

func middle(map,n: int) -> Vector3:
	return axis(map,n%4,n/4)+X*6.8

func spindle() -> Mesh:
	if screw: return screw
	var m := M.new()
	m.disk(.175,2.28,4.16,DARK,16,false)
	m.disk(.185,.085,.38,GOLD,16,false)
	m.disk(.43,.32,.18,GOLD,20,false)
	m.disk(.36,.47,.10,JADE,20,false)
	m.disk(.35,4.32,.16,GOLD,20,false)
	m.disk(.25,4.47,.16,MINT,16,false)
	# At fixed azimuth the nut advances by minus the shaft angle times lead / tau.
	for k in 180:
		var a := m.radial(k*TAU/16.,1.)
		var b := m.radial((k+1)*TAU/16.,1.)
		var lo := U*(.55+W.LEAD*k/16.)
		var hi := lo+U*W.LEAD/16.
		var lip := U*.074
		m.quad(lo+a*.27,lo+a*.27+lip,hi+b*.27+lip,hi+b*.27,GOLD)
		m.quad(lo+a*.17+lip,hi+b*.17+lip,hi+b*.27+lip,lo+a*.27+lip,MINT)
		m.quad(lo+a*.27,hi+b*.27,hi+b*.17,lo+a*.17,RED)
	screw = m.bake()
	return screw

func collar(mass: int) -> Mesh:
	if rings.has(mass): return rings[mass]
	var m := M.new()
	m.ring(.28,.47,0.,.46,JADE,20)
	for f in [-1,1]: m.ring(.28,.52,f*.24,.08,GOLD,20)
	if mass>0:
		for k in mass:
			var y := (k-(mass-1)*.5)*.265
			m.ring(.47,.91,y,.21,TINT[mass-1],24)
			m.ring(.47,.94,y+.105,.044,GOLD,24)
		for k in 12: m.bar(k*TAU/12.,.51,.85,.095,(mass-1)*.1325+.11,.045,MINT if k%3==0 else GOLD)
	rings[mass] = m.bake()
	return rings[mass]

# The beacons sit between rows, outside both tooth envelopes.
func footing(n: int) -> Vector3:
	return Vector3(3.81 if (n+n/4)%2 else -3.81,0.,-3.38)

func beacon(c,frame,n: int):
	var p := footing(n)
	var height := 5.65+.58*((n*5+n/4)%6)
	var paint: Color = TINT[(n+n/4)%4]
	c.drum(frame,p+U*(height*.5),.71,height,DARK,-1,12)
	c.drum(frame,p+U*2.54,1.16,.46,paint,-1,12)
	c.drum(frame,p+U*2.82,1.21,.13,GOLD,-1,12)
	c.drum(frame,p+U*3.19,.97,.64,paint,.73,12)
	for j in 8:
		var a := j*TAU/8
		var edge := p+Z.rotated(U,a)*.71
		c.drum(frame,edge+U*((height+3.55)/2),.055,height-3.55,GOLD,-1,6)
		var pane = c.box(frame,edge+U*(height-.84),Vector3(.23,.84,.064),Color("ffc36f"))
		pane.rotation.y = a
	for y in [3.55,height-1.44,height-.27,height]:
		c.drum(frame,p+U*y,.83,.11,GOLD,-1,12)
	c.drum(frame,p+U*(height+.15),.98,.18,paint,-1,12)
	c.drum(frame,p+U*(height+.3),1.04,.13,GOLD,-1,12)
	c.drum(frame,p+U*(height+.83),.57,1.,MINT,-1,12)
	for j in 8:
		c.drum(frame,p+U*(height+.84)+Z.rotated(U,j*TAU/8)*.67,.066,1.02,DARK,-1,6)
	c.drum(frame,p+U*(height+1.37),.92,.16,GOLD,-1,12)
	c.drum(frame,p+U*(height+1.93),.97,1.05,paint,.18,12)
	c.drum(frame,p+U*(height+2.45),.25,.18,GOLD,-1,12)
	c.drum(frame,p+U*(height+2.83),.13,.63,GOLD,.02,8)

func extend(map,tier: int):
	var c = map.city
	var frame = c.group(root,Vector3.ZERO)
	var line := []
	for lane in 5:
		var p := axis(map,lane,tier)
		var pair := []
		for j in 2:
			var a := p+Z*(1-j)*3.4
			pair.append(map.wheel(root,a+U*5.,34,c.BRASS if j else c.COPPER))
			map.choir.post(c,frame,a,4.85)
			c.box(frame,a+U*2.88+Z*1.7,Vector3(.9,.32,3.4),DARK)
			for f in [-1,1]:
				c.box(frame,a+U*3.04+Z*1.7+X*f*.41,Vector3(.08,.07,3.4),GOLD)
		line.append(pair)
	map.Batch.bake_upright(frame,c.metal)
	rows.append(line)

# The channel runs above the pier and below the 34-tooth gears.
# Its wet surface extends from the central intake with the screw lift.
func spillway(map,d: Dictionary,side: int):
	if not trough:
		var m := M.new()
		m.bar(PI/2,0.,CHANNEL,.74,0.,.16,DARK)
		m.bar(PI/2,0.,CHANNEL,.67,.085,.032,JADE)
		for k in 9:
			var x := .63+k*.72
			m.bar(PI/2,x,x+.075,.75,.19,.08,GOLD)
		# Seat the intake on the 2.455 water plane and the other
		# end on the lane pier, with room above for the gear train.
		m.disk(.42,-.5025,.845,DARK,16,false)
		m.bar(PI/2,5.56,6.3,.66,-.1225,.085,GOLD)
		m.disk(.54,.04,.24,GOLD,16,false)
		m.disk(.4,.2025,.085,MINT,16,false)
		trough = m.bake()
		m = M.new()
		m.bar(PI/2,0.,CHANNEL,.51,.122,.04,MINT)
		stream = m.bake()
	var pos: Vector3 = d.p+U*3.38+Z*1.62
	d.pipe = map.highlift.part(map.city,root,trough)
	d.flow = map.highlift.part(map.city,root,stream)
	for part in [d.pipe,d.flow]:
		part.position = pos
		part.rotation.y = PI if side==1 else 0.

func build(map,n: int):
	var c = map.city
	var p := middle(map,n)
	if rows.size()<=n/4: extend(map,n/4)
	var frame = c.group(root,p)
	c.box(frame,U*2.88,Vector3(12.7,.37,1.22),DARK)
	for f in [-1,1]:
		c.box(frame,U*3.02+Z*f*.6,Vector3(12.7,.12,.09),GOLD)
		c.box(frame,X*f*5.93+U*1.43,Vector3(.84,2.86,6.78),TINT[n%4])
		for j in 3:
			c.box(frame,X*f*5.93+U*(1.89+j*.38),Vector3(.93,.10,6.8),GOLD)
	beacon(c,frame,n)
	var shafts := []
	for j in 3:
		var offset: Vector3 = X*(j-1)*3.4
		map.choir.post(c,frame,offset,4.85)
		c.drum(frame,offset+U*4.81,.47,.16,JADE)
		var shaft = map.highlift.part(c,root,spindle())
		shaft.position = p+offset+U*5.
		shafts.append(shaft)
	map.Batch.bake_upright(frame,c.metal)
	var leaf = c.group(root,p)
	c.box(leaf,-Z*1.31+U*.43,Vector3(8.18,1.51,.31),TINT[n%4])
	for f in [-1,1]:
		map.highlift.part(c,leaf,collar(0)).position = X*3.4*f
		c.box(leaf,X*3.4*f-Z*.87,Vector3(.37,.25,.93),GOLD)
		c.box(leaf,U*(.43+.73*f)-Z*1.31,Vector3(8.35,.14,.42),GOLD)
	for j in range(-5,6):
		var a := X*j*.744-Z*1.112
		c.box(leaf,a+U*.43,Vector3(.09,1.43,.11),GOLD)
		var gem = c.box(leaf,a+U*.64+Z*.06,Vector3(.23,.23,.095),MINT)
		gem.rotation.z = PI/4.
	map.Batch.bake_upright(leaf,c.metal)
	var pan = map.highlift.part(c,root,collar(0))
	var water = c.group(root,p+U*2.38)
	c.box(water,Vector3.ZERO,Vector3(11.,.15,6.79),Color("126295"))
	for j in 15:
		c.box(water,Vector3(sin(j*3.)*4.,.09,j*.43-3.),Vector3(.6+.24*(j%4),.035,.063),MINT)
	map.Batch.bake_upright(water,c.metal)
	bays.append({"leaf":leaf,"pan":pan,"water":water,"gears":[null,null,null],"shafts":shafts,"p":p})

func ungroup():
	for batch in batches:
		batch.enable(false)
		batch.free()
	batches.clear()

func sync(map,s):
	if not W.open(s):
		if root:
			ungroup()
			root.queue_free()
			root = null
			rows.clear()
			bays.clear()
		return
	if not root: root = map.city.group(map.engraver.root,Vector3.ZERO)
	var done := W.count(s)
	if batches and (not inside or not wide or done<W.SIZE): ungroup()
	while bays.size()<=W.index(s): build(map,bays.size())
	# Each tier adds two equal spur meshes per lane, hence the same
	# phase at every takeoff, even after a complete turn of the drive.
	var phases := []
	for lane in 5: phases.append(map.road.bays[55+lane].phase)
	for row in rows:
		for lane in 5:
			for gear in row[lane]:
				phases[lane] = map.city.mesh_phase(PI,phases[lane],34,34)
				gear.rotation.y = fmod(phases[lane],TAU)
	for n in bays.size():
		var d: Dictionary = bays[n]
		var links := 3 if n<done else W.links(s)
		var fraction := 1. if n<done else W.progress(s)
		var turns := W.turns(n)
		var rise := W.LEAD*turns*fraction
		d.water.scale.z = maxf(.001,fraction)
		d.water.visible = fraction>0.
		d.leaf.position = d.p+U*(5.95+rise)
		d.pan.position = d.p+U*(5.95+W.LEAD*turns-rise)
		var mass: int = s.fleet.weir.finished[n][0] if n<done else (s.fleet.weir.mass if links else 0)
		d.pan.mesh = collar(mass)
		var side := W.outlet(s,n)
		if side:
			if not d.has("pipe"): spillway(map,d,side)
			d.flow.scale.x = maxf(.001,W.flow(s,n))
		var phase: float = phases[n%4]
		for j in 3:
			phase = map.city.mesh_phase(PI/2,phase,34,34)
			if not [links&1,links==3,links&2][j]: continue
			var pos: Vector3 = d.p+X*(j-1)*3.4+U*5.
			if not d.gears[j]:
				d.gears[j] = map.wheel(root,pos,34,map.city.BRASS if j==1 else map.city.COPPER)
			d.gears[j].rotation.y = fmod(phase,TAU)
			d.shafts[j].rotation.y = TAU*turns*fraction*(1. if j==1 else -1.)
	if inside and wide and done==W.SIZE:
		if not batches: batches = map.Instances.districts(map,[root],true)
		for batch in batches: batch.sync_group(true)

func hub(g,side: int) -> Vector2:
	var d: Dictionary = bays[focus]
	var pos: Vector3 = d.pan.position if side==0 else d.p+X*(-6.8 if side==1 else 6.8)+U*5.
	return g.screen_point(root.to_global(pos))

func stop(g) -> Vector2:
	return g.screen_point(root.to_global(bays[focus].p-X*3.4+U*9.47))

func tray(k: int) -> Rect2:
	return Rect2(823,273+80*(k-1),379,67)

const CLOCKS := Rect2(444,587,392,65)

func press(g,p: Vector2) -> bool:
	if not inside: return false
	held = -1
	notice = ""
	var s = g.state
	if wide: return true
	order = W.count(s)
	staging = W.can_stage(s)
	if order==W.SIZE:
		if CLOCKS.has_point(p): held = 8
		return true
	if W.order(s) and hub(g,1).distance_to(p)<47:
		held = 7
		return true
	if W.can_route(s) and hub(g,0).distance_to(p)<45:
		held = 6
		return true
	for side in [1,2]:
		if not W.links(s)&side and hub(g,side).distance_to(p)<46:
			held = side
			return true
	for k in range(1,4):
		if tray(k).has_point(p):
			if W.links(s): held = k+2
			else: notice = "Connect a lane first"
	return true

func release(g,p: Vector2):
	var k := held
	held = -1
	var s = g.state
	if k<1 or order!=W.count(s): return
	if k==8:
		if CLOCKS.has_point(p): g.north.view_hours(g)
		return
	if k==7:
		if hub(g,1).distance_to(p)<47 and W.cancel(s):
			g.play_sound(g.LATCH,-8.)
			g.save()
		return
	if k==6:
		for side in [1,2]:
			if hub(g,side).distance_to(p)<47 and W.route(s,side):
				notice = ""
				g.play_sound(g.LATCH,-4.)
				g.save()
				return
		return
	if k>2 and W.can_prime(s) and hub(g,1).distance_to(p)<47:
		if not W.prime(s,k-2):
			if not W.order(s): notice = "Need 152M brass to prime both links"
			return
	elif k>2 and staging and stop(g).distance_to(p)<44:
		# A player can still be holding the reserve as the nut passes halfway.
		if W.can_stage(s):
			if not W.stage(s,k-2): return
		elif not W.balance(s,k-2): return
	elif hub(g,0).distance_to(p)>54: return
	elif k<=2:
		if not W.connect_side(s,k):
			notice = "Need 76M brass" if s.brass<W.COST else "Finish the current order first"
			return
	elif not W.balance(s,k-2): return
	g.play_sound(g.SEAT,-8.)
	g.save()

func outlet_tip(h,dst: Vector2,n: int) -> String:
	var g = h.game
	var s = g.state
	var preview := ""
	var help := "Pull the centre weight to a lane to ease the lift"
	if W.joins(s,n,1): help = "Pull the weight left for +6 trade or right for less load"
	elif n%4!=3: help = "Pull the weight right to offer the next gate a trade route"
	for side in [1,2]:
		var point := hub(g,side)
		var join := W.joins(s,n,side)
		var ink: Color = h.GOLD if join else h.MINT
		h.draw_circle(point,33,h.INK)
		h.ring(point,33,ink)
		h.label(point.x-32,point.y-1,"+6" if join else "−30%",17,ink,true,64)
		h.label(point.x-32,point.y+16,"trade" if join else "load",14,h.WHITE,false,64)
		if held==6 and g.north.pointer.distance_to(point)<47:
			h.ring(point,39,h.WHITE)
			g.north.arrow(h,dst.move_toward(point,41),point.move_toward(dst,46),ink,false)
			if join: preview = "Join for +6 trade" if n==W.SIZE-1 else "Join for +6 trade   •   Prime the next gate here"
			else:
				var load := W.load_at(s)
				preview = "Open spillway   •   %.1f → %.1f N·m"%[load,.7*load]
				if side==2 and n%4!=3: preview += "   •   Next gate can join"
		elif held<0:
			var origin := dst.move_toward(point,41)
			g.north.arrow(h,origin,origin.move_toward(point,31),ink,false)
	if held==6 and not preview and g.north.pointer.distance_to(dst)>42:
		g.north.arrow(h,dst.move_toward(g.north.pointer,38),g.north.pointer)
	return preview if preview else help

func priming(h,dst: Vector2,n: int) -> String:
	var g = h.game
	var s = g.state
	var paid := W.order(s)
	var goal := W.target(s,n+1,false)
	var aim: bool = held in range(3,6) and g.north.pointer.distance_to(dst)<47
	h.draw_circle(dst,41,h.INK)
	h.ring(dst,42,h.GOLD if aim else h.MINT)
	h.label(dst.x-41,dst.y-3,"Cancel" if paid else "Prime",16,h.WHITE,true,82)
	h.label(dst.x-41,dst.y+17,"+152M" if paid else "152M",15,h.GOLD,false,82)
	if aim:
		var load := W.load_for(s,n+1,false,held-2)
		var rpm: float = s.Rain.forecast(s,load-W.load_at(s)).z*s.Rime.ratio(s)
		var action := "Replace free" if paid else "Buy both links"
		var effect := "Balanced" if held-2==goal else "Off balance"
		return "%s   •   %s   •   %.1f N·m   •   %.1f rpm"%[action,effect,load,rpm]
	if paid==goal: return "Both links paid   •   Next gate starts with weight %d   •   Tap Cancel for a refund"%paid
	if paid: return "Drag weight %d to the left hub to rebalance the next gate for free"%goal
	return "Drag weight %d to Prime on the left   •   Start the next gate for 152M"%goal

func overlay(h) -> Array:
	var g = h.game
	var s = g.state
	var done := W.count(s)
	var title := "Crown Weir   •   %d / 32 gates   •   +%d trade"%[done,W.reward(s)]
	if wide: return [title,"V to return to the gate"]
	if done==W.SIZE:
		h.panel(444,587,392,65,h.INK,h.GOLD,14)
		h.label(444,627,"Kingdom Clocks   [0]   →",21,h.GOLD,true,392)
		return [title,"Eight tiers complete   •   V to survey the waterway"]
	var upper: bool = W.active(s) and s.fleet.weir.upper
	var mass: int = s.fleet.weir.mass if W.links(s) else 0
	var target := W.target(s,done,upper)
	var u := W.progress(s)
	var help := "Drag a gold lane hub to the centre ring   •   76M brass per link"
	var dst := hub(g,0)
	h.ring(dst,35,h.MINT)
	for side in [1,2]:
		if not W.links(s)&side:
			var point := hub(g,side)
			h.ring(point,37,h.GOLD)
			h.draw_circle(point,19,h.INK)
			h.draw_circle(point,13,h.GOLD)
			h.draw_circle(point,6,h.INK)
	if held in range(1,6):
		var src := hub(g,held) if held<3 else tray(held-2).get_center()
		if g.north.pointer.distance_to(src)>4: g.north.arrow(h,src,g.north.pointer)
	h.panel(802,116,422,553,h.INK,h.EDGE,18)
	var aiming: bool = W.can_prime(s) and held in range(3,6) and g.north.pointer.distance_to(hub(g,1))<47
	var gate := done+1 if aiming else done
	var heading := "Tier %d   •   Gate %d / 4"%[gate/4+1,gate%4+1]
	h.label(823,156,("Next   •   " if aiming else "")+heading,24,h.GOLD,true)
	h.label(823,199,"Lower load   %d     →     Upper load   %d"%[W.target(s,gate,false),W.target(s,gate,true)],18,h.WHITE)
	var instruction := "Balance now   %d   •   %s"%[target,"Upper" if upper else "Lower"]
	if aiming: instruction = "Prime with weight %d"%W.target(s,gate,false)
	elif not W.links(s): instruction = "Connect a gold hub first"
	elif mass==target: instruction = "Balanced   •   %s"%("Upper" if upper else "Lower")
	h.label(823,243,instruction,20,h.MINT,true)
	var fitted := W.order(s) if aiming else mass
	for k in range(1,4):
		var y := tray(k).position.y
		var ink: Color = h.MINT if k==fitted else h.GOLD if k==held-2 else h.EDGE
		h.panel(823,y,379,67,h.PANEL,ink,12)
		for j in k:
			h.draw_rect(Rect2(841,y+41-j*13,36,11),TINT[k-1])
			h.draw_rect(Rect2(841,y+41-j*13,36,2),GOLD)
		h.label(891,y+28,"Weight %d"%k,18,h.WHITE,true)
		var load := W.load_for(s,gate,upper and not aiming,k)
		var rpm: float = s.Rain.forecast(s,load-W.load_at(s)).z*s.Rime.ratio(s)
		h.label(891,y+51,"%.1f N·m feed   •   %.1f rpm"%[load,rpm],16,h.FAINT)
		if k==fitted: h.label(1086,y+27,"Paid" if aiming else "Fitted",16,h.MINT,true)
		if not aiming and W.can_prime(s) and k==W.target(s,done+1,false):
			h.label(1144,y+27,"Next",16,h.GOLD,true)
	var status := "Join either lane"
	if W.links(s):
		status = "One lane connected"
		help = "Drag a weight to the centre, then connect the other lane" if not mass else "Connect the second lane to start both screws"
	if W.active(s):
		var rpm: float = s.Honey.rpm(s)*s.Rime.ratio(s)
		status = "Current gate %d%%   •   %.1f rpm"%[u*100.,rpm]
		help = "Drag the matching weight to the centre for a lighter load"
		if mass==target: help = "Balanced   •   +3 trade at the next mark"
		if not upper and done in range(4,8) and mass==target:
			help = "At halfway switch to weight %d   •   +3 trade at the top"%W.target(s,done,true)
		if W.can_stage(s) or (staging and order==done and held in range(3,6)):
			var mark := stop(g)
			var reserve: int = s.fleet.weir.reserve
			h.draw_circle(mark,24,h.INK)
			h.ring(mark,24,h.GOLD)
			h.label(mark.x-22,mark.y+7,str(reserve) if reserve else "+",21,h.GOLD,true,44)
			if not upper and mass==target:
				help = "Stage the upper weight on the gold + before 50%" if not reserve else "Weight %d staged   •   Switches at 50%%"%reserve
				if reserve and reserve!=W.target(s,done,true):
					help = "Weight %d staged   •   Replace with %d before halfway"%[reserve,W.target(s,done,true)]
		if W.can_route(s):
			help = outlet_tip(h,dst,done)
		elif mass==target and W.outlet(s,done):
			help = "Joined streams   •   +6 trade when the gate seats" if W.joins(s,done,W.outlet(s,done)) else "Spillway open   •   30% less water pressure"
		if W.can_prime(s):
			var prime_help := priming(h,hub(g,1),done)
			if mass==target or held in range(3,6): help = prime_help
		if rpm<.01: help = "Stalled   •   Match the weight and select Reduction"
	h.label(825,555,status,20,h.WHITE,true)
	h.draw_rect(Rect2(825,581,375,9),h.EDGE)
	h.draw_rect(Rect2(825,581,375*u,9),h.MINT)
	h.draw_rect(Rect2(1010,576,5,19),h.GOLD)
	var footer := "Balance at 50% and 100%   •   V to survey"
	if W.can_route(s): footer = "Choose a spillway   •   Drag from the centre"
	elif W.can_prime(s):
		footer = "Joined   •   +6 trade   •   Next weight %d"%W.target(s,done+1,false)
		if W.order(s): footer = "Joined   •   +6 trade   •   Weight %d paid"%W.order(s)
	elif W.active(s) and upper and W.outlet(s,done)==2 and done%4!=3: footer = "Next gate   •   Pull left to join for +6"
	h.label(825,632,footer,16,h.GOLD)
	return [title,notice if notice and order==done else help]
