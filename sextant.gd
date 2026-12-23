extends RefCounted
const A = preload("res://astrolabe.gd")
const M = preload("res://metalwork.gd")
const Y = preload("res://planetary.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const GOLD := Color("ebaa51")
const SEA := Color("14636f")
const INK := Color("162740")
const LIGHT := Color("fff493")
const RUBY := Color("c84b35")
const JEWEL := [Color("53edd6"),Color("ffa85c"),Color("bb91ff"),Color("ff697b"),Color("87ccff"),Color("ffe276")]
const LINK := Rect2(812,521,395,52)
const LEVEL := 1.52
var root: Node3D
var inside := false
var wide := false
var held := -1
var crossed := false
var last_point := Vector2.ZERO
var focus := -1
var heard := -1
var units := []
var batches := []
var stamp := -1

func pin(map,i: int,j: int) -> Vector3:
	var n := i*6+5
	return map.loom.shaft(map,n,j)+X*.05*(32+map.loom.W.teeth(n,j))

func center(map,i: int) -> Vector3:
	# Put the outer 68T race exactly five units from the 32T ring drive.
	return pin(map,i,1)+X*sqrt(25.-3.2*3.2)+Z*3.2

# Each clasp follows the static bezel, clear of the moving pointer.
# Share the two castings across all twelve stars on a dial.
func star_mesh(i: int,clasp: bool) -> ArrayMesh:
	var jewel := M.new(true)
	jewel.shell([[.189,0.,SEA],[.234,.134,JEWEL[i]],[.101,.322,LIGHT],[.003,.414,LIGHT]],8)
	for l in 4: jewel.bar(l*PI*.5,.115,.31,.057,.135,.047,LIGHT)
	if clasp:
		for angle in [PI/2,-PI/2]:
			jewel.bar(angle,.18,.89,.19,.086,.084,GOLD)
			jewel.bar(angle,.245,.86,.122,.147,.04,JEWEL[0])
			for edge in [-1,1]:
				jewel.bar(angle,.27,.7,.036,.13,.035,LIGHT,.146*edge)
	return jewel.bake()

func build(map,i: int):
	var c = map.city
	var fixed = c.group(root,Vector3.ZERO)
	var p := center(map,i)
	var input := []
	var top := []
	for j in 2:
		var pos := pin(map,i,j)
		var lift := 1.08 if j else .54
		input.append(map.wheel(root,pos,32,c.BRASS))
		top.append(map.wheel(root,pos+U*lift,32,c.COPPER))
		c.drum(fixed,pos+U*(lift-.76)*.5,.17,lift+.89,GOLD)
		c.box(fixed,pos-X*1.62-U*.94,Vector3(4.8,.35,1.19),SEA)
		var cap := M.new(true)
		cap.disk(.57,.17,.19,INK,24,true)
		cap.ring(.43,.59,.285,.063,GOLD,32)
		cap.disk(.38,.32,.16,JEWEL[2*j+i%2],8,true)
		cap.bar(0,.13,.35,.071,.425,.054,LIGHT)
		cap.attach(top[j],c.metal)
	# Solve the circle intersection for a 24T idler between the two axles.
	var a := pin(map,i,0)
	var span := p-a
	var u := span.normalized()
	var t := (span.length_squared()+2.8*2.8-2.4*2.4)/(2.*span.length())
	var axis := a+u*t+u.cross(U)*sqrt(2.8*2.8-t*t)
	var idler = map.wheel(root,axis+U*.54,24,c.BRASS)
	var drive = map.wheel(root,p+U*.54,24,c.COPPER)
	c.drum(fixed,axis-U*.09,.138,1.56,GOLD)
	c.drum(fixed,p+U*.31,.185,2.49,SEA)
	var outer = c.group(root,p+U*1.08)
	var race := MeshInstance3D.new()
	race.mesh = c.cast_race(3.4,68,c.COPPER)
	race.material_override = c.metal
	outer.add_child(race)
	var bearing := M.new(true)
	bearing.ring(3.225,3.277,.239,.245,SEA,96)
	bearing.attach(outer,c.metal)
	var deck := p+U*LEVEL
	var sun = map.wheel(root,deck,24,c.BRASS)
	var ring = c.group(root,deck)
	var rim := MeshInstance3D.new()
	rim.mesh = Y.annulus()
	rim.material_override = c.metal
	ring.add_child(rim)
	var carrier = c.group(root,deck)
	var planets := []
	var frame := M.new(true)
	for j in 3:
		var theta := j*TAU/3.
		var pos := Z.rotated(U,theta)*2.1
		planets.append(map.wheel(carrier,pos,18,c.COPPER))
		c.drum(carrier,pos+U*.225,.132,.357,SEA,-1,12)
		c.drum(carrier,pos+U*.46,.162,.126,GOLD,.083,10)
		frame.bar(theta,.2,2.21,.156,.28,.117,GOLD)
		frame.bar(theta,.21,1.96,.083,.35,.031,SEA)
	frame.disk(.44,.356,.233,SEA,32,true)
	frame.disk(.32,.568,.226,GOLD,24,true)
	frame.disk(.22,.735,.151,JEWEL[i],8,true)
	frame.bar(0.,.23,3.64,.15,.601,.1,RUBY)
	frame.bar(0.,.3,3.76,.067,.664,.033,LIGHT)
	for side in [-1,1]: frame.bar(.042*side,3.14,3.74,.099,.62,.085,GOLD,-.16*side)
	frame.attach(carrier,c.metal)
	var plate := M.new(true)
	plate.disk(3.8,-.875,.34,INK,96,true)
	plate.ring(3.74,3.92,-.81,.21,GOLD,96)
	plate.ring(3.68,4.39,1.79,.19,SEA,120)
	plate.ring(3.64,3.72,1.84,.19,GOLD,120)
	plate.ring(4.35,4.43,1.867,.21,GOLD,120)
	for k in 120:
		plate.bar(TAU*k/120,3.72,4.05 if k%5==0 else 3.88,.038,1.909,.053,LIGHT if k%5==0 else GOLD)
	# The engraved sky plate lies between the countershaft and planets.
	plate.ring(.21,3.136,1.232,.108,INK,120)
	for r in [1.13,1.59,2.63,2.81]:
		plate.ring(r,r+.026,1.293,.014,SEA,96)
	for j in 72:
		var a1 := TAU*j/72
		plate.bar(a1,2.68,2.87 if j%6==0 else 2.76,.037,1.305,.028,GOLD if j%6==0 else SEA)
		var r := 1.4+1.08*fposmod(j*.618,1.)
		plate.bar(a1,r,r+.051,.041,1.304,.027,LIGHT if j%5==0 else JEWEL[i])
	for j in 12:
		for signum in [-1,1]:
			plate.bar(j*TAU/12,1.38,2.35,.032,1.31,.018,SEA,.63*signum)
			plate.bar((j+.5)*TAU/12,2.44,2.59,.085,1.31,.018,GOLD)
	var stars := []
	var castings := [star_mesh(i,false),star_mesh(i,true)]
	for k in 12:
		var theta := TAU*k/12.
		var port := p+Z.rotated(U,theta)*4.12
		if k not in [3,7,8,10,11]:
			c.drum(fixed,p+Z.rotated(U,theta)*3.782+U*.5,.119,2.45,GOLD,-1,10)
		c.drum(fixed,port+U*1.96,.267,.15,GOLD,.222,12)
		c.drum(fixed,port+U*2.055,.199,.06,INK,-1,12)
		var star = c.group(root,port+U*2.086)
		star.rotation.y = theta
		var jewel := MeshInstance3D.new()
		jewel.mesh = castings[0]
		jewel.material_override = c.metal
		star.add_child(jewel)
		stars.append(star)
	var base = c.group(fixed,p)
	plate.attach(base,c.metal)
	c.drum(fixed,p-U*2.18,1.94,2.33,SEA,3.27,32)
	c.drum(fixed,p-U*3.29,2.06,.219,GOLD,-1,32)
	map.Batch.bake_upright(fixed,c.metal)
	units.append({"input":input,"top":top,"idler":idler,"drive":drive,"outer":outer,
		"sun":sun,"ring":ring,"carrier":carrier,"planets":planets,"stars":stars,"castings":castings,"clasps":0,
		"output_phase":0.,"last_sun":INF,"last_ring":INF,"lit":-1,"forming":false})

func mesh(map,a,b,phase: float,src: int,dst: int) -> float:
	var axis: Vector3 = b.position-a.position
	var phi: float = map.city.mesh_phase(atan2(axis.x,axis.z),phase,src,dst)
	b.rotation.y = fmod(phi,TAU)
	return phi

func ungroup():
	for batch in batches:
		batch.enable(false)
		batch.free()
	batches.clear()

func sync(map,s):
	if not map.loom.root:
		if batches: ungroup()
		if root:
			root.queue_free()
			root = null
			units.clear()
		return
	A.init(s)
	if not root: root = map.city.group(map,Vector3.ZERO)
	root.position = map.loom.root.position
	# Each pair of loom outputs has its own dormant dial. Only the
	# clutch inputs turn until the weavers release the finished sky.
	while units.size()<map.loom.inlets.size()/2:
		if batches: ungroup()
		build(map,units.size())
	var done := A.count(s)
	var current := done/12
	var setting: bool = A.active(s) and s.fleet.dials.mode==2
	var open := A.open(s)
	for i in units.size():
		var b: Dictionary = units[i]
		var n := i*6+5
		for j in 2:
			var prev = map.loom.stations[n*2+j]
			var phi := mesh(map,prev.gear,b.input[j],prev.phase,map.loom.W.teeth(n,j),32)
			b.top[j].rotation.y = fmod(phi,TAU)
			if j: b.output_phase = mesh(map,b.top[j],b.outer,phi,32,68)
			else:
				phi = mesh(map,b.top[j],b.idler,phi,32,24)
				mesh(map,b.idler,b.drive,phi,24,24)
		# A free input shaft keeps spinning even with its clutch open.
		# Only the output assembly can reuse its last physical position.
		var phase := A.angles(s,i) if open else [0.,0.,0.]
		if b.last_sun!=phase[0] or b.last_ring!=phase[1]:
			b.last_sun = phase[0]
			b.last_ring = phase[1]
			b.sun.rotation.y = fmod(phase[0],TAU)
			b.ring.rotation.y = fmod(phase[1],TAU)
			b.carrier.rotation.y = fmod(phase[2],TAU)
			for j in 3:
				b.planets[j].rotation.y = fmod(map.city.mesh_phase(j*TAU/3,phase[0]-phase[2],24,18),TAU)
		var lit := clampi(done-i*12,0,12)
		var forming := setting and i==current
		var changed: bool = b.lit!=lit or b.forming!=forming
		if changed:
			b.lit = lit
			b.forming = forming
			for j in 12:
				var star = b.stars[A.socket(i*12+j)]
				star.visible = j<lit or (forming and j==lit)
				star.scale.y = 1.
		if open and (changed or (forming and not b.clasps & (1<<(A.socket(done)%6)) and A.balanced(s))):
			var axes: Dictionary = s.fleet.dials.get("axes",{})
			for axis in axes:
				if b.clasps & (1<<axis) or axes[axis]>=i*12+lit+int(forming): continue
				# Both sockets must have reached this dial's lift.
				var pair := 0
				for j in lit+int(forming):
					if A.socket(i*12+j)%6==axis: pair += 1
				if pair!=2: continue
				if batches: ungroup()
				for socket in [axis,axis+6]:
					b.stars[socket].get_child(0).mesh = b.castings[1]
				b.clasps |= 1<<axis
		if forming: b.stars[A.socket(done)].scale.y = maxf(.001,A.fraction(s))

	if (inside and wide) or (map.loom.inside and map.loom.wide):
		if not batches: batches = map.Instances.districts(map,[root,map.loom.root] if inside else [root])
		for batch in batches: batch.sync_group(true)
	elif batches: ungroup()

func port(g,j: int) -> Vector2:
	var i := A.bay(g.state)
	return g.screen_point(root.global_position+pin(g.north,i,j)+U*(1.48 if j else .94))

func target(g,ahead := 0) -> Vector2:
	var n := A.count(g.state)+ahead
	return g.screen_point(units[n/12].stars[A.socket(n)].global_position)

func hub(g) -> Vector2:
	return g.screen_point(units[A.bay(g.state)].carrier.global_position+U*.6)

func inlet(g) -> Vector2:
	var pos: Vector3 = g.north.rain.anchor(g.north,A.bay(g.state))
	return g.screen_point(root.global_position+pos+U*.316)

func weight(g) -> Vector2:
	var n := A.count(g.state)
	return g.screen_point(units[n/12].stars[(A.socket(n)+6)%12].global_position)

func hit(g,p: Vector2) -> int:
	for j in 2:
		var center := port(g,j)
		if center.distance_to(p)<35 or Rect2(center-Vector2(100,16),Vector2(64,32)).has_point(p): return j
	return -1

func trace(g,p: Vector2):
	if crossed or held not in [0,1] or wide: return
	var s = g.state
	if stamp!=A.count(s) or not A.can_link(s) or A.active(s) or s.fleet.dials.trim: return
	var socket := target(g)
	var near := Geometry2D.get_closest_point_to_segment(socket,last_point,p)
	crossed = near.distance_to(socket)<=25.
	last_point = p

func press(g,p: Vector2) -> bool:
	crossed = false
	last_point = p
	held = -1
	if not inside:
		if g.north.loom.inside and not g.north.loom.wide and A.open(g.state) and LINK.has_point(p):
			held = 50
			return true
		return false
	stamp = A.count(g.state)
	if wide:
		held = 51
		return true
	for k in 4:
		if g.north.organ.button(k+4).has_point(p): held = 30+k
	if held<0 and stamp<A.SIZE:
		held = hit(g,p)
		if A.pair_lift(g.state) and not A.balanced(g.state) and p.distance_to(weight(g))<30: held = 21
		if A.inlet_ready(g.state) and not A.inlet_open(g.state,A.bay(g.state)) and p.distance_to(hub(g))<30: held = 22
		if A.planned(g.state)>=0 and p.distance_to(target(g,1))<23: held = 20
	return true

func release(g,p: Vector2):
	var k := held
	held = -1
	var s = g.state
	if k==50:
		if LINK.has_point(p): g.north.view_dial(g)
		return
	if k==51:
		g.north.view_dial(g)
		return
	if not inside or k<0: return
	if k==22:
		if stamp/12!=A.count(s)/12 or inlet(g).distance_to(p)>34 or not A.divert(s): return
		g.play_sound(g.north.rain.SPILL,-7.,p.x)
		g.save()
		return
	if stamp!=A.count(s): return
	if k==21:
		if target(g).distance_to(p)>32 or not A.balance(s): return
	elif k==20:
		if A.planned(s)<0 or p.distance_to(target(g,1))>=23 or not A.plan(s,-1): return
	elif k>=30:
		if not g.north.organ.button(k-26).has_point(p): return
		if k==33: s.Honey.allocate(s,0)
		else:
			if s.Honey.shifting(s): s.Honey.allocate(s,0)
			s.Honey.shift(s,k-30)
	else:
		var d: Dictionary = s.fleet.dials
		var join := hit(g,p)==1-k
		if A.can_plan(s) and p.distance_to(target(g,1))<29:
			if not A.plan(s,k): return
		elif join and A.active(s):
			if not A.arm(s): return
		elif d.trim:
			if not join or not A.engage(s,2): return
		elif crossed and join and target(g).distance_to(p)>32:
			if not A.engage(s,k,true): return
		elif target(g).distance_to(p)>32 or not A.engage(s,k):
			return
	g.play_sound(g.LATCH,-6.)
	g.save()

# Sample the pointer's remaining shaft travel in the dial plane.
# Project two basis vectors once, retaining the ellipse at oblique angles.
func route(g,mode: int) -> PackedVector2Array:
	var s = g.state
	var i := A.bay(s)
	var base: Vector3 = units[i].carrier.global_position+U*.6
	var origin: Vector2 = g.screen_point(base)
	var right: Vector2 = g.screen_point(base+X*3.47)-origin
	var down: Vector2 = g.screen_point(base+Z*3.47)-origin
	var start: float = A.angles(s,i)[2]
	var arc := A.remaining(s,mode)
	var steps := maxi(3,ceili(absf(arc)*14.))
	var path := PackedVector2Array()
	for k in steps+1:
		var theta := start+arc*k/steps
		path.append(origin+right*sin(theta)+down*cos(theta))
	return path

# Viewed from above, rotation about +Y carries the downward index right.
func indicator(h,p: Vector2,theta: float,color: Color):
	var axis := Vector2(sin(theta),cos(theta))
	h.draw_circle(p,19,h.INK)
	h.draw_arc(p,18,0.,TAU,40,h.EDGE,2.,true)
	for i in 12:
		var tick := Vector2.DOWN.rotated(i*TAU/12.)
		h.draw_line(p+tick*14.,p+tick*17.,h.FAINT,1.,true)
	h.draw_line(p,p+axis*15.,color,3.,true)
	h.draw_circle(p+axis*15.,3.,color)
	h.draw_circle(p,4.,color)

func overlay(h) -> Array:
	var g = h.game
	var s = g.state
	var d: Dictionary = s.fleet.dials
	var n := A.count(s)
	var title := "Astrolabes   •   Dial %d / 6   •   %d / 72 stars"%[A.bay(s)+1,n]
	if wide: return [title,"V or tap to return to the dial"]
	var tip := "Drag either drive to the gold socket to aim the pointer"
	var preview := -1
	var coach := -1
	if n<12 and not A.active(s) and not d.trim and not A.can_link(s):
		var times := [A.estimate(s,0),A.estimate(s,1)]
		if times[0]!=times[1]: coach = int(times[1]<times[0])
	var planning: bool = A.active(s) and (d.trim or d.armed) and n%12!=11
	var setting: bool = d.trim or (n>=24 and A.active(s) and not d.armed)
	if A.active(s):
		tip = "Aiming   •   The pointer stops just ahead of the star"
		if d.armed: tip = "Fine motion armed   •   Both drives will engage at the stop"
		elif d.trim: tip = "Setting the star   •   The opposing drives slow the pointer"
		elif setting: tip = "Drag between the two drives to queue fine motion"
		if A.can_plan(s):
			tip = "Drag Sun or Ring to teal to queue the next star for 24M"
			if A.planned(s)>=0:
				tip = "%s next   •   Tap teal to cancel or drag to replace"%["Sun","Ring"][A.planned(s)]
	elif d.trim: tip = "Drag from one drive to the other to set the star"
	if n==A.SIZE: tip = "All 72 stars lit   •   V for the six dials"
	elif not A.active(s) and not d.trim:
		if s.brass<A.PRICE: tip = "Need 24M brass for a star"
		elif s.Honey.pending(s): tip = "Wait for the bee to finish"
		elif A.can_link(s):
			tip = "Drag a drive through gold to the other drive to set the star"
			if held in [0,1] and crossed:
				tip = "Release on %s to queue fine motion"%("Ring" if held==0 else "Sun")
				if not is_finite(A.estimate(s,held)) or not is_finite(A.estimate(s,2)):
					tip = "Cannot link   •   Restore torque or shift to reduction"
	if n<A.SIZE:
		if not A.active(s) and not d.trim:
			preview = held if held in [0,1] else hit(g,h.mouse)
		var mode: int = d.mode if A.active(s) else (2 if d.trim else preview)
		if mode>=0:
			var path := route(g,mode)
			if path[0].distance_to(path[-1])>15.: h.arc_guide(path)
		if planning and (A.can_plan(s) or not A.pair_lift(s) or A.balanced(s)):
			var slot := target(g,1)
			h.ring(slot,19 if A.can_plan(s) else 13,h.MINT)
			if A.can_plan(s):
				h.draw_circle(slot,16,h.INK)
				var queued := A.planned(s)
				h.label(slot.x-16,slot.y+6,["S","R"][queued] if queued>=0 else "+",18,h.MINT,true,32)
				if held in [0,1] and g.north.pointer.distance_to(slot)<29: h.ring(slot,24,h.MINT)
		var end := target(g)
		if A.inlet_ready(s):
			var wheel := inlet(g)
			h.draw_circle(wheel,26,h.INK)
			h.ring(wheel,26,h.MINT)
			if A.inlet_open(s,A.bay(s)):
				for j in [-1,1]: h.draw_circle(wheel+Vector2(10*j,0),8,h.MINT)
				if A.last_lift(s): tip = "Inlet open   •   Rainworks terrace %d starts with two drops"%(A.bay(s)+1)
			else:
				var source := hub(g)
				h.ring(source,22,h.MINT)
				h.label(wheel.x-24,wheel.y+8,"+",26,h.MINT,true,48)
				if held==22 or (held<0 and (not A.pair_lift(s) or A.balanced(s))):
					tip = "Drag center to +   •   Two drops for Rainworks terrace %d"%(A.bay(s)+1)
					var stop: Vector2 = g.north.pointer if held==22 else wheel.move_toward(source,30.)
					if source.distance_to(stop)>32.: g.north.arrow(h,source.move_toward(stop,22.),stop,h.MINT,false)
		if A.pair_lift(s) and held!=22:
			var anchor := weight(g)
			if A.balanced(s):
				if not A.can_plan(s) and not A.last_lift(s): tip = "Counterweight engaged   •   60% less lift torque"
			else:
				h.ring(anchor,22,h.MINT)
				tip = "Drag the opposite star to gold   •   Balance this axis on every dial"
				if held==21:
					if anchor.distance_to(g.north.pointer)>5: g.north.arrow(h,anchor,g.north.pointer,h.MINT)
				else: g.north.arrow(h,anchor,anchor.lerp(end,.24),h.MINT)
		# The opposite label stays clear even when its gear is beside gold.
		if preview>=0 and n<=12 and A.can_link(s) and not crossed and s.brass>=A.PRICE and not s.Honey.pending(s):
			if is_finite(A.estimate(s,preview)) and is_finite(A.estimate(s,2)):
				var label_end := port(g,1-preview)-Vector2(68,0)
				var start := port(g,preview)
				var approach := start.direction_to(end)
				if start.distance_to(end)>68. and start.distance_to(g.north.pointer)<32.:
					g.north.arrow(h,start+approach*24.,end-approach*24.,h.GOLD,false)
				# Approach the label vertically so the port cannot hide the arrow.
				var corner := label_end+Vector2(0,62 if preview==0 else -62)
				var edge := end+end.direction_to(corner)*21.
				h.draw_line(edge,corner,h.INK,7,true)
				h.draw_dashed_line(edge,corner,h.MINT,3,8,true,true)
				g.north.arrow(h,corner,label_end+Vector2(0,21 if preview==0 else -21),h.MINT,false)
				tip = "Drag through gold to the %s label to set the star"%("Ring" if preview==0 else "Sun")
		h.draw_circle(end,23,Color(1.,.72,.16,.23))
		h.ring(end,17,h.GOLD)
		h.draw_circle(end,6,h.GOLD)
		for j in 2:
			var point := port(g,j)
			var color: Color = h.MINT if setting or d.mode==j or preview==j else h.WHITE
			if coach==j and preview<0: color = h.GOLD
			h.ring(point,23,color)
			h.panel(point.x-100,point.y-16,64,32,h.INK,color,11)
			h.label(point.x-102,point.y+6,"Sun" if not j else "Ring",17,color,true,68)
		if held in [0,1]:
			var start := port(g,held)
			if crossed:
				g.north.arrow(h,start,end,h.MINT)
				start = end
				h.ring(port(g,1-held),30,h.MINT)
			if start.distance_to(g.north.pointer)>5.: g.north.arrow(h,start,g.north.pointer,h.MINT)
		elif setting and not A.active(s): g.north.arrow(h,port(g,0),port(g,1),h.MINT)
	h.panel(791,116,440,550,h.INK,h.EDGE,20)
	h.label(812,156,"Astrolabes",27,h.WHITE,true)
	var payout := "24M brass   •   +%s brass / turn"%h.amount(s.North.trade_gain(s,.4))
	h.label(812,192,payout if n<A.SIZE else "Six constellations restored",19,h.GOLD,true)
	var phase := A.angles(s,A.bay(s))
	var rpm := A.speeds(s)
	var live := A.active(s)
	for j in 3:
		var y := 211+86*j
		var engaged: bool = live and (j==2 or d.mode==2 or d.mode==j)
		var selected: bool = preview==j or (not live and d.trim and j==2)
		var ink: Color = h.MINT if engaged or selected else h.WHITE
		h.panel(812,y,395,76,h.PANEL,ink if engaged or selected else h.EDGE,11)
		indicator(h,Vector2(843,y+38),phase[j],h.GOLD if j==2 else ink)
		h.label(875,y+29,["Sun   •   24T","Ring   •   60T","Pointer"][j],18,ink,true)
		var sub := "Ready for fine motion" if n<A.SIZE else "At rest"
		var detail := ""
		if live:
			sub = "Locked" if not engaged else "%.2f rpm"%absf(rpm[j])
			if rpm[j]!=0.: sub += "   •   "+("CW" if rpm[j]<0. else "CCW")
			if d.mode==j: detail = "%d%%"%int(A.fraction(s)*100.)
			elif d.armed and j==2: detail = "Armed"
		elif n<A.SIZE and d.trim==(j==2):
			var f := A.forecast(s,j)
			var eta := A.seconds(s,j,f.z)
			sub = "%.1f / %.1f N·m input"%[f.x,f.y] if s.couplings[4] else "Drive disconnected"
			detail = "~%.1fs"%eta if is_finite(eta) else "Stall" if s.couplings[4] else "Off"
		elif j==2 and n<A.SIZE:
			var fine := A.estimate(s,2)
			sub = "Both drives for fine motion"
			detail = "~%.1fs"%fine if is_finite(fine) else "Stall"
		h.label(875,y+56,sub,16,h.FAINT)
		h.label(1092,y+39,detail,18,h.GOLD,false,104)
	var k_now: int = s.Honey.gear(s)
	var v: Vector3 = s.Honey.forecast(s,k_now)
	var teeth: int = s.Honey.TEETH[k_now]
	var drive := "Input   %.1f / %.1f N·m   •   %d → %d"%[v.x,v.y,teeth,64-teeth]
	h.label(812,509,drive if s.couplings[4] else "Drive disconnected",17,h.MINT)
	var text := "Hover over a drive to preview its path"
	if n<12 and not live and not d.trim:
		var sun := A.estimate(s,0)
		var ring := A.estimate(s,1)
		if is_finite(sun) and is_finite(ring) and absf(sun-ring)>=.1:
			sun = snappedf(sun,.1)
			ring = snappedf(ring,.1)
			text = "%s saves ~%.1fs on this approach"%["Sun" if sun<ring else "Ring",absf(sun-ring)]
	if preview>=0:
		var direction := "Clockwise" if preview==0 else "Counterclockwise"
		text = "%s   •   %.1f° to the stop"%[direction,rad_to_deg(A.distance(s,preview))]
	if A.active(s):
		text = "Fine motion   •   Both drives engaged" if d.trim else "Aiming   •   "+("Sun" if d.mode==0 else "Ring")+" engaged"
		if planning:
			var times := []
			for j in 2:
				var eta := A.upcoming(s,j)
				times.append("~%.1fs"%eta if is_finite(eta) else "stall")
			text = "Next (teal)   •   Sun %s   •   Ring %s"%times
			if A.planned(s)>=0:
				if s.brass<A.PRICE: tip = "Need 24M at the stop   •   Tap teal to cancel"
				elif not is_finite(A.upcoming(s,A.planned(s))) or not is_finite(A.estimate(s,2)):
					tip = "Next drive would stall   •   Shift or tap teal to cancel"
		if A.pair_lift(s) and (not A.balanced(s) or not A.can_plan(s)):
			var load := A.lift_load(s)
			var status := "Balanced" if A.balanced(s) else "Pair stars"
			text = "%s   •   Lift %.0f → %.1f N·m"%[status,load,load*.4]
		if v.z<=0.: tip = "Stalled   •   Shift to 24 → 40 and press 1"
	elif n==A.SIZE: text = "All stars seated"
	elif d.trim: text = "Connect both drives to finish"
	if n<A.SIZE:
		if not s.couplings[4]: tip = "Drive disconnected   •   Press 1 to engage Reduction"
		elif not live and not s.Honey.pending(s) and (d.trim or s.brass>=A.PRICE):
			if not is_finite(A.estimate(s,2)): tip = "Fine motion would stall   •   Try Auto or press 1 for reduction"
			elif preview>=0 and not is_finite(A.estimate(s,preview)): tip = "This drive would stall   •   Try Auto or press 1 for reduction"
	if n==A.SIZE:
		h.panel(812,523,395,52,h.PANEL,h.GOLD,11)
		h.label(812,556,"Irrigate the terraces   •   Rainworks [Z]",17,h.GOLD,true,395)
	else: h.label(812,539,text,17,h.MINT if planning else h.FAINT)
	if A.pair_lift(s):
		var lesson := "Counterweights   %d / 6 axes   •   Auto on later dials"%d.get("axes",{}).size()
		if A.last_lift(s) and A.balanced(s): lesson = "Rainworks terrace %d   •   One drop per bank"%(A.bay(s)+1)
		h.label(812,572,lesson,16,h.GOLD)
	elif n<24:
		var unlock := "Dial 3   •   Faster routes teach auto fine motion"
		if n<12:
			unlock = "Fast stars   %d / 3   •   Unlock a single stroke"%A.practice(s)
			if A.can_link(s): unlock = "Unlocked   •   Link both drives in one stroke"
			elif (live or d.trim) and d.efficient: unlock = "Fast route   •   Set this star for %d / 3"%(A.practice(s)+1)
		h.label(812,572,unlock,16,h.GOLD)
	elif n<A.SIZE:
		var lesson := "Faster routes   %d / 12   •   Auto from dial 5"%d.lessons
		if A.automatic(s): lesson = "Fine motion runs automatically"
		elif n<36 and d.lessons==12: lesson = "Dial 4   •   Queue the next star on teal"
		elif d.lessons==12: lesson = "Auto fine motion unlocks at dial 5"
		h.label(812,572,lesson,16,h.GOLD)
	for k in 4:
		var box: Rect2 = g.north.organ.button(k+4)
		var on: bool = s.Honey.shifting(s) if k==3 else k==s.Honey.gear(s)
		var ink: Color = h.GOLD if on else h.WHITE
		h.panel(box.position.x,box.position.y,box.size.x,box.size.y,h.PANEL,ink if on else h.EDGE,11)
		h.label(box.position.x,box.position.y+29,["24 → 40","32 → 32","40 → 24","Auto"][k],16,ink,false,box.size.x)
	return [title,tip]
