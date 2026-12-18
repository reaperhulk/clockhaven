extends RefCounted
const C = preload("res://causeway.gd")
const M = preload("res://metalwork.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const GOLD := Color("f3b458")
const TEAL := Color("11676d")
const BLUE := Color("112b46")
const MINT := Color("5fffe6")
const IVORY := Color("ffe599")
const COLORS := [Color("187c89"),Color("a74130"),Color("374d96"),Color("218364"),Color("883e66")]
const THROW := .62
var inside := false
var wide := false
var focus := 0
var root: Node3D
var bays := []
var batches := []
var held := -1
var order := -1
var notice := ""
var castings := {}

func origin(map,n: int) -> Vector3:
	# Bend the road at the couplings. Each wheel is located from the
	# previous arbor to avoid accumulating world-coordinate roundoff.
	var p: Vector3 = map.engraver.axis(map,n%5)
	for row in range(1+n/5):
		var step := approach(row)
		p += step
		p += step
	return p

func approach(row: int) -> Vector3:
	return -Z.rotated(U,[0.,-.18,-.35,-.29,-.1,.24,.31,.32,.23,-.14,-.31,-.35][row])*3.4

# Build each rigid element once, retaining separate joints for the
# moving bridge, press slide and indexed gears.
func part(map,parent,key,make: Callable):
	var c = map.city
	if not castings.has(key):
		var blank = c.group(parent,Vector3.ZERO)
		make.call(blank)
		map.Batch.bake_upright(blank,c.metal)
		var piece = blank.get_child(0)
		castings[key] = [piece.mesh,piece.material_override]
		blank.free()
	return copy_part(parent,key)

func copy_part(parent,key):
	var node := MeshInstance3D.new()
	node.mesh = castings[key][0]
	node.material_override = castings[key][1]
	parent.add_child(node)
	return node

func spine(c,node):
	c.box(node,Vector3(0,3.67,3.4),Vector3(.94,.34,6.8),TEAL)
	for side in [-1,1]:
		c.box(node,Vector3(.465*side,3.79,3.4),Vector3(.068,.14,6.8),GOLD)
	for z in [0.,3.4]:
		var p: Vector3 = Z*z
		c.drum(node,p+U*4.09,.54,.56,BLUE,-1,16)
		c.drum(node,p+U*4.38,.59,.08,GOLD,-1,16)
		c.drum(node,p+U*4.66,.14,.5,GOLD,-1,12)
func base_frame(c,node):
	c.box(node,Vector3(0,1.85,0),Vector3(1.12,3.3,1.62),BLUE)
	for y in [.11,.36,3.24]:
		c.box(node,U*y,Vector3(1.33,.18,1.87),GOLD)
	c.drum(node,U*5.35,.138,.53,GOLD,-1,12)
	c.drum(node,U*5.31,.31,.17,TEAL,-1,16)
	c.drum(node,U*5.43,.32,.06,GOLD,-1,16)

	c.box(node,Vector3(4.4,4.07,0),Vector3(8.8,.23,.72),BLUE)
	for x in [3.2,6.4]:
		var a: Vector3 = X*x
		var y := 6. if x>4. else 5.43
		c.drum(node,a+U*4.13,.68,.4,BLUE,-1,16)
		c.drum(node,a+U*4.37,.71,.10,GOLD,-1,16)
		c.drum(node,a+U*((4.4+y)/2),.45,y-4.4,TEAL,-1,16)
		for k in 10:
			c.drum(node,a+Z.rotated(U,k*TAU/10)*.446+U*((4.4+y)/2),.047,y-4.4,GOLD,-1,6)
		c.drum(node,a+U*y,.54,.12,GOLD,-1,16)
		c.drum(node,a+U*((6.25+y)/2),.13,6.25-y,BLUE,-1,12)
	# Fixed guides outside the largest tooth sweep.
	for f in [-1,1]:
		var p: Vector3 = X*(6.4+f*1.)
		c.drum(node,p+U*4.97,.082,2.13,BLUE)
		c.box(node,p+U*5.99,Vector3(.25,.22,4.83),GOLD)
		for side in [-1,1]:
			c.drum(node,p+U*6.51+Z*side*2.33,.11,1.03,TEAL)
		c.box(node,p+U*6.85,Vector3(.139,.11,4.76),GOLD)

func arch(c,node,lane: int):
	var length := 13. if lane<4 else 9.35
	var tone: Color = COLORS[lane]
	c.box(node,Vector3(.57+length/2,3.71,0),Vector3(length,.43,1.43),tone)
	for side in [-1,1]:
		c.box(node,Vector3(.57+length/2,3.86,.72*side),Vector3(length,.12,.09),GOLD)
	for i in (2 if lane<4 else 1):
		var center := X*(3.2+6.8*i)
		for j in 15:
			var a := PI*(j+.5)/15
			var p := center+Vector3(-2.76*cos(a),.66+2.62*sin(a),0)
			var block = c.box(node,p,Vector3(.59,.49,1.13),GOLD if j%3==1 else tone)
			block.rotation.z = PI*.5-a
			for f in [-1,1]:
				var trim = c.box(node,p+Z*.58*f,Vector3(.43,.17,.06),IVORY)
				trim.rotation.z = block.rotation.z
	c.box(node,X*6.4+U*1.87,Vector3(1.03,3.36,1.56),tone)
	for y in [.19,.40,3.34]:
		c.box(node,X*6.4+U*y,Vector3(1.32,.19,1.72),GOLD)
	for f in [-1,1]:
		for j in 4:
			c.box(node,Vector3(6.4,.91+.62*j,.8*f),Vector3(.49,.31,.056),MINT)
func anvil(c,node):
	c.box(node,Vector3(0.,-1.01,.21),Vector3(2.24,.18,.42),TEAL)
	c.box(node,Vector3(0.,-.51,.06),Vector3(1.29,1.18,.26),BLUE)
	c.box(node,Vector3(0.,.12,.06),Vector3(1.34,.12,.31),GOLD)
	for f in [-1,1]:
		c.box(node,X*f*.55-U*.26+Z*.17,Vector3(.14,.64,.18),TEAL)
	c.box(node,Vector3(0.,-.06,.24),Vector3(.92,.24,.09),GOLD)

func slider(c,node):
	for f in [-1,1]:
		c.box(node,Z*f*.165,Vector3(2.16,.136,.102),GOLD)
		c.box(node,X*f*.831,Vector3(.13,.136,.236),TEAL)
		c.box(node,X*f*1.,Vector3(.30,.12,.52),BLUE)
		c.box(node,X*f*1.+U*.075,Vector3(.24,.038,.35),MINT)
	c.box(node,-Z*.87,Vector3(.17,.126,1.39),GOLD)
	c.box(node,-Z*1.55,Vector3(.96,.22,.18),TEAL)
	c.box(node,-Z*1.67,Vector3(.95,.15,.06),IVORY)

func build(map,n: int):
	var c = map.city
	var p := origin(map,n)
	var fixed = part(map,root,"frame",func(node): base_frame(c,node))
	fixed.position = p
	var rail = part(map,root,"rail",func(node): spine(c,node))
	rail.position = p
	var step := approach(n/5)
	var beta := atan2(step.x,step.z)
	rail.rotation.y = beta-PI
	var bridge = part(map,root,n%5,func(node): arch(c,node,n%5))
	var feed := []
	var prev = map.engraver.beds[n].drive.back() if n<5 else bays[n-5].feed.back()
	feed.append(map.wheel(root,prev.position+step,34,c.COPPER))
	feed.append(map.wheel(root,p+U*5.,34,c.BRASS))
	var die = part(map,root,"anvil",func(node): anvil(c,node))
	die.position = p+Vector3(6.4,7.,-2.65)
	var foil = c.box(root,p+Vector3(6.4,7.,-2.345),Vector3(.81,.29,.03),IVORY)
	var slide = part(map,root,"slider",func(node): slider(c,node))
	var light = c.group(root,p+X*9.24+U*3.92)
	var spire := M.new(true)
	spire.disk(.57,.1,.2,GOLD,16,true)
	spire.shell([[.51,.2,BLUE],[.38,.52,COLORS[n%5]],[.38,1.85,TEAL],[.49,1.94,GOLD],[.46,2.05,MINT],[.46,2.76,MINT],[.55,2.83,GOLD],[.62,2.91,BLUE],[.17,3.71,COLORS[n%5]],[.09,3.78,GOLD],[.01,4.05,IVORY]],12)
	for i in 6: spire.bar(TAU*i/6,.444,.485,.05,1.94,.8,GOLD)
	spire.attach(light,c.metal)
	var crown = c.group(light,Vector3.ZERO)
	var gilding := M.new(true)
	for y in [.66,1.12,1.58,2.85]:
		gilding.ring(.35,.56,y,.126,IVORY,16)
	gilding.disk(.23,3.98,.4,GOLD,12,true)
	gilding.attach(crown,c.metal)
	bays.append({"p":p,"foil":foil,"crown":crown,"beta":beta,"feed":feed,"arch":bridge,"slide":slide,"light":light,"gears":[]})

func mount(map,d,id: int,k: int):
	var c = map.city
	var t: int = C.TEETH[k]
	for j in 2:
		var count: int = 64-t if j else t
		var p: Vector3 = d.p+X*3.2*(id%2+j)+U*(5.65+.65*(id%2))
		var wheel = map.wheel(root,p,count,c.COPPER if j else c.BRASS)
		d.gears.append(wheel)
		if j and id%2:
			var crank = c.group(wheel,Vector3.ZERO)
			d.crank = crank
			c.box(crank,U*.128+Z*THROW*.5,Vector3(.21,.09,THROW),GOLD)
			var pin = c.group(crank,Z*THROW)
			c.drum(pin,U*.227,.15,.25,TEAL)
			c.drum(pin,U*.574,.103,.47,GOLD)
			c.drum(pin,U*.824,.135,.074,MINT)
			d.pin = pin

func ungroup():
	for batch in batches:
		batch.enable(false)
		batch.free()
	batches.clear()

func sync(map,s):
	if not C.open(s):
		if root:
			ungroup()
			root.queue_free()
			root = null
			bays.clear()
		return
	if not root: root = map.city.group(map.engraver.root,Vector3.ZERO)
	var done := C.count(s)
	var fitted := mini(done+1,C.fitted(s))
	if batches and (not inside or not wide or done<C.SIZE*2): ungroup()
	while bays.size()<=C.bay(s): build(map,bays.size())
	var pct := C.progress(s)
	var travel: float = s.Honey.travel(s)
	var ratio: float = s.Rime.ratio(s)
	for n in bays.size():
		var d: Dictionary = bays[n]
		# Fractional output ratios require the full turn count through every upstream mesh.
		var a: float = map.engraver.beds[n].phase if n<5 else bays[n-5].phase
		for gear in d.feed:
			a = map.city.mesh_phase(d.beta,a,34,34)
			gear.rotation.y = fmod(a,TAU)
		d.phase = a
		var rise := clampf(done+pct-2*n,0.,1.)
		d.arch.position = d.p-U*(1.-rise)*4.
		if not batches: d.arch.visible = rise>0.
		var seal := clampf(done+pct-2*n-1,0.,1.)
		d.light.visible = seal>.001
		d.light.scale.y = maxf(.001,seal*(.78+.19*((3*n+n/5)%5)))
		var sliding := fitted>2*n+1
		if not batches: d.slide.visible = sliding
		for j in 2:
			var id: int = 2*n+j
			if id>=fitted: break
			var k: int = s.fleet.road.parts[id]
			if d.gears.size()==2*j: mount(map,d,id,k)
			var t: int = C.TEETH[k]
			d.gears[j*2].rotation.y = fmod(a,TAU)
			a = map.city.mesh_phase(PI/2,a,t,64-t)
			d.gears[j*2+1].rotation.y = fmod(a,TAU)
		if sliding:
			var phase := C.stroke_at(s,n,travel,ratio)
			d.crank.rotation.y = fmod(phase-a,TAU)
			d.slide.position = d.p+X*6.4+U*7.+Z*(cos(phase)*THROW)
			var strike: float = s.fleet.road.strikes[n]
			d.foil.visible = strike>=0. and phase<strike
			d.crown.visible = strike>=0. and phase>=strike
		else:
			d.foil.visible = false
			d.crown.visible = false
	if inside and wide and done==C.SIZE*2:
		if not batches: batches = map.Instances.districts(map,[root],true)
		for batch in batches: batch.sync_group(true)

func card(k: int) -> Rect2:
	return Rect2(827,247+101*k,370,89)

func hub(g,id: int) -> Vector2:
	return g.screen_point(root.to_global(origin(g.north,id/2)+X*(id%2)*3.2+U*(5.65+.65*(id%2))))

func die_point(g) -> Vector2:
	return g.screen_point(root.to_global(origin(g.north,focus)+Vector3(6.4,7.18,-2.54)))

func press(g,p: Vector2) -> bool:
	if not inside: return false
	held = -1
	notice = ""
	var s = g.state
	if not wide and C.foil_available(s) and hub(g,C.count(s)).distance_to(p)<48:
		held = 3
		order = C.count(s)
		return true
	if wide or C.count(s)==2*C.SIZE or (C.active(s) and not C.stage(s)): return true
	for k in 3:
		if card(k).has_point(p):
			order = C.fitted(s)
			if C.legal(s,order,k): held = k
			else: notice = "Choose a pair that can reach the press speed"
	return true

func release(g,p: Vector2):
	var k := held
	held = -1
	var s = g.state
	if k==3:
		if order==C.count(s) and die_point(g).distance_to(p)<48:
			if C.stamp(s):
				g.play_sound(g.SEAT,-10.)
				g.save()
		return
	if k<0 or order!=C.fitted(s) or hub(g,order).distance_to(p)>53: return
	if C.fit(s,k):
		g.play_sound(g.SEAT,-9.)
		g.save()
	else: notice = "Need %dM brass"%[C.COST[k]/1000000] if s.brass<C.COST[k] else "Finish the current order first"

func overlay(h) -> Array:
	var g = h.game
	var s = g.state
	var done := C.count(s)
	var n := C.bay(s)
	var title := "North Causeway   •   %d / 60 arches   •   +%d trade"%[done/2,C.reward(s)]
	if wide: return [title,"Five plate drives   •   V to return to the press"]
	if done==C.SIZE*2: return [title,"8 to build the Crown Weir   •   V to survey the causeway"]
	var id := C.fitted(s)
	var live := C.active(s)
	var waiting := id==done+2
	var select := not live or C.stage(s)
	var target := C.gain(C.target(n))
	var goal := "Lock" if id%2 else "Raise"
	var help := "Drag a pair onto the gold hub   •   A slower first pass earns more trade"
	h.panel(803,116,419,552,h.INK,h.EDGE,17)
	h.label(826,157,"Arch %d   •   Lane %d / 5"%[n/5+1,n%5+1],24,h.GOLD,true)
	h.label(826,194,"Required press speed   %.2f×"%target,19,h.WHITE)
	if select:
		var p := hub(g,id)
		h.ring(p,37,h.GOLD)
		h.ring(p,43,h.GOLD,.6)
		if id%2:
			help = "Drag the matching pair to the second shaft"
			if live: help = "Stage the matching pair now to start the press automatically"
		h.label(826,224,goal+"   •   %.2f output turns"%C.turns(s,id),17,h.MINT)
		for k in 3:
			var rect := card(k)
			var y := rect.position.y
			var valid := C.legal(s,id,k)
			var tint: Color = h.GOLD if held==k else (h.WHITE if valid else h.FAINT)
			h.panel(827,y,370,89,h.PANEL,h.GOLD if held==k else h.EDGE,13)
			h.label(845,y+33,"%d → %d   •   %.2f×   •   %dM brass"%[C.TEETH[k],64-C.TEETH[k],C.gain(C.power(s,id,k)),C.COST[k]/1000000],18,tint,true)
			var line := "Cannot reach the press ratio"
			if valid:
				var load := C.load_for(s,id,k)
				var v: Vector3 = s.Rain.forecast(s,load-C.load_at(s))
				var rpm := v.z*C.ratio(s,id,k)
				line = "%.1f N·m   •   ~%.0f s"%[load,60*C.turns(s,id)/rpm] if rpm>0 else "Would stall"
				if id%2==0: line += "   •   +%d trade"%(7-2*k)
			h.label(845,y+65,line,16,h.MINT if valid else h.FAINT)
		if held in range(3) and card(held).get_center().distance_to(g.north.pointer)>3:
			g.north.arrow(h,card(held).get_center(),g.north.pointer)
	else:
		var press := done%2==1
		var k: int = s.fleet.road.parts[done]
		var rpm: float = s.Honey.rpm(s)*C.ratio(s,done,k)
		h.label(826,272,"Locking the span" if press else "Raising the arch",22,h.MINT,true)
		h.label(826,320,"%d → %d teeth   •   %.1f rpm"%[C.TEETH[k],64-C.TEETH[k],rpm],18,h.WHITE)
		h.label(826,360,"Feed load   %.1f N·m"%C.load_at(s),18,h.WHITE)
		h.label(826,420,"Press staged" if waiting else ("Spindle drives the ram" if press else "Stage the press at 40%"),19,h.GOLD,true)
		help = "V to survey the five lanes"
		if press:
			var strike: float = s.fleet.road.strikes[n]
			if strike<0. and not C.foil_available(s):
				h.label(826,472,"Foil window closed",19,h.FAINT)
			elif strike<0.:
				var src := hub(g,done)
				var dest := die_point(g)
				h.ring(src,32,h.GOLD)
				h.ring(dest,32,h.MINT if C.can_stamp(s) else h.FAINT)
				if held==3 and src.distance_to(g.north.pointer)>4: g.north.arrow(h,src,g.north.pointer)
				help = "Drag from the gold hub to the anvil   •   Release on mint for +3 trade"
				h.label(826,472,"Anvil open" if C.can_stamp(s) else "Wait for the return stroke",19,h.WHITE)
			else:
				h.label(826,472,"Gold crest   •   +3 at completion" if C.stroke(s,n)>=strike else "Foil seated   •   Awaiting strike",18,h.MINT)
		if rpm<.01: help = "Shaft stopped   •   Shift to Reduction or enable the governor"
	if live:
		var pct := C.progress(s)
		h.label(827,584,("Press" if done%2 else "Arch")+"   •   %d%%"%int(pct*100),18,h.MINT)
		h.draw_rect(Rect2(827,602,370,8),h.EDGE)
		h.draw_rect(Rect2(827,602,370*pct,8),h.MINT)
		if done%2==0: h.draw_rect(Rect2(973,598,4,16),h.GOLD)
	else: h.label(827,586,"First pair raises the stonework",18,h.MINT)
	h.label(827,644,"North Causeway   •   V for overview",17,h.FAINT)
	return [title,notice if notice and order==id else help]
