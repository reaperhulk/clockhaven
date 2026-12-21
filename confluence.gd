extends RefCounted
const S = preload("res://synchronizer.gd")
const M = preload("res://metalwork.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const LINK := Rect2(445,584,390,65)
const SHIFT := Rect2(456,593,368,58)
const GOLD := Color("eb9c43")
const DARK := Color("152646")
const ENAMEL := Color("00726e")
const LIT := Color("64ffdb")
const IVORY := Color("fff3ba")
var inside := false
var wide := false
var link := 0
var held := -1
var stage := -1
var root: Node3D
var bridges := []
var gears := []
var batches := []
var sleeves := {}
var preview: Node3D
var samples := {}
var choice := -1
var until := 0
var notice := ""
var heard := -1

func origin(map,id: int) -> Vector3:
	return map.gallery.axis(map,S.spindle(id))+3.2*X

func level(n: int) -> float:
	# Offset successive pairs in height. Even at the largest tooth
	# count two wheels in the same plane can never overlap a neighbour.
	return 1.28+.56*(n%4)

func axle(map,n: int,j: int) -> Vector3:
	return origin(map,n/2)+3.2*(n%2+j-1)*X+U*level(n)

func sleeve(map,parent,p: Vector3,top: float,mid: bool):
	var key := [top,mid]
	if not sleeves.has(key):
		var m := M.new(true)
		var base := .39 if mid else .69
		m.disk(.155,(top+base)*.5,top-base,GOLD,20,false)
		m.disk(.322,base+.074,.148,ENAMEL,24,false)
		m.disk(.259,base+.174,.054,IVORY,24,false)
		m.disk(.253,top+.123,.13,DARK,20,false)
		m.disk(.208,top+.215,.059,GOLD,20,false)
		m.disk(.135,top+.275,.071,LIT if mid else IVORY,12,false)
		sleeves[key] = m.bake()
	map.junction.attach(parent,p,sleeves[key])

func build(map,id: int):
	var c = map.city
	var a := origin(map,id)
	var bed = c.group(root,a)
	for d in [-1,1]:
		c.box(bed,U*.27+Z*.366*d,Vector3(3.34,.18,.185),GOLD)
		c.box(bed,U*.369+Z*.366*d,Vector3(3.34,.045,.136),ENAMEL)
		for i in 4:
			c.drum(bed,U*.41+Z*.366*d+X*(i-1.5)*.796,.061,.06,IVORY,-1.,8)
	c.drum(bed,U*.219,.73,.272,DARK,.633,24)
	c.drum(bed,U*.392,.577,.102,GOLD,-1,24)
	map.Batch.bake_upright(bed,c.metal)
	var n := id*2
	if id%5==0: sleeve(map,root,a-X*3.2,level(n),false)
	sleeve(map,root,a,level(n+1),true)
	var right := level(n+1)
	if id%5<4: right = maxf(right,level(n+2))
	sleeve(map,root,a+X*3.2,right,false)
	bridges.append(bed)

func pair_at(map,n: int,k: int,parent: Node3D) -> Dictionary:
	var c = map.city
	var t: int = map.junction.C.TEETH[k]
	var nodes := []
	for j in 2:
		var teeth := t if j==0 else 64-t
		var wheel = map.wheel(parent,axle(map,n,j),teeth,c.COPPER if (n+j)%2 else c.BRASS)
		wheel.get_child(0).material_override = map.junction.lighting
		map.junction.attach(wheel,Vector3.ZERO,map.junction.witness(teeth))
		nodes.append(wheel)
	var lock = c.group(nodes[1],Vector3.ZERO)
	var m := M.new()
	m.ring(.359,.532,.17,.145,ENAMEL,24)
	m.ring(.34,.548,.267,.061,GOLD,24)
	for i in 8: m.bar(i*PI/4,.37,.514,.074,.311,.045,IVORY if i else LIT)
	m.attach(lock,c.metal)
	return {"a":nodes[0],"b":nodes[1],"lock":lock,"teeth":t,"settled":false,"phase":0.}

func turn(map,pair: Dictionary,n: int,phase: float,depth: float) -> float:
	# Lower the engaged pair along splines as its keeper seats.
	if not pair.settled:
		var rise := .15*(1.-smoothstep(0.,.35,depth))
		for j in 2:
			var wheel = pair.a if j==0 else pair.b
			wheel.position = axle(map,n,j)+U*rise
		pair.lock.scale.y = .48+.52*depth
		pair.settled = depth>=1.
	pair.a.rotation.y = fmod(phase,TAU)
	phase = map.city.mesh_phase(PI/2,phase,pair.teeth,64-pair.teeth)
	pair.b.rotation.y = fmod(phase,TAU)
	pair.phase = phase
	return phase

func preview_pair(game):
	choice = -1
	if not preview: return
	preview.hide()
	var s = game.state
	if held!=0 or not inside or wide or stage!=S.count(s): return
	var map = game.north
	choice = option(game,stage,map.pointer)
	if choice<0: return
	var key := 3*(stage%2)+choice
	if not samples.has(key): samples[key] = pair_at(map,stage,choice,preview)
	for k in samples:
		samples[k].a.visible = k==key
		samples[k].b.visible = k==key
	var phi: float = s.Optics.phase(s,stage/10*6) if stage%10==0 else gears[stage-1].phase
	turn(map,samples[key],stage,phi,0.)
	preview.show()

func ungroup():
	for batch in batches:
		batch.enable(false)
		batch.free()
	batches.clear()

func sync(map,s):
	if not S.open(s) or (not inside and not s.fleet.has("sync")):
		if root:
			ungroup()
			root.queue_free()
			root = null
			bridges.clear()
			gears.clear()
			samples.clear()
			preview = null
		return
	if not root:
		root = map.city.group(map,Vector3.ZERO)
		preview = map.city.group(root,Vector3.ZERO)
		preview.hide()
	if held!=0: preview.hide()
	root.position = map.gallery.root.position
	var done := S.count(s)
	var fitted := done+int(S.active(s))
	while bridges.size()<mini(25,1+done/2): build(map,bridges.size())
	while gears.size()<fitted:
		gears.append(pair_at(map,gears.size(),s.fleet.sync.kits[gears.size()],root))
	var phase := 0.
	for n in fitted:
		if n%10==0: phase = s.Optics.phase(s,(n/10)*6)
		phase = turn(map,gears[n],n,phase,S.fraction(s) if n==done else 1.)
	if ((inside and wide) or (map.choir.inside and map.choir.wide)) and done==S.SIZE:
		if not batches: batches = map.Instances.districts(map,[root],true)
		for batch in batches: batch.sync_group(true)
	elif batches: ungroup()

func point(g,n: int,j: int) -> Vector2:
	return g.screen_point(root.global_position+axle(g.north,n,j)+U*.23)

func pin(g,n: int) -> Vector2:
	var pair: Dictionary = gears[n]
	var radius: float = (64-pair.teeth-3.5)*.05*.84
	return g.screen_point(pair.b.to_global(Z*radius+U*.204))

func port(g,n: int,k: int) -> Vector2:
	var p := point(g,n,1)
	if n%2==0: p.y += 89.*(k-1)
	return p

func option(g,n: int,p: Vector2) -> int:
	for k in 3:
		if S.legal(g.state,k) and Rect2(port(g,n,k)-Vector2(83,36),Vector2(166,72)).has_point(p): return k
	return -1

func stalled(s) -> bool:
	return S.active(s) and (not s.couplings[4] or s.Honey.forecast(s,s.Honey.gear(s)).z<=0.)

func press(g,p: Vector2) -> bool:
	held = -1
	var s = g.state
	if not inside:
		if g.north.gallery.inside and not g.north.gallery.wide and S.open(s) and LINK.has_point(p):
			held = 10
			return true
		return false
	if wide:
		held = 11
		return true
	stage = S.count(s)
	if stage==S.SIZE: return true
	if stalled(s) and SHIFT.has_point(p): held = 2
	elif stage%2==0 and S.active(s) and not S.queued(s) and point(g,stage,1).distance_to(p)<48:
		held = 3
	elif point(g,stage,0).distance_to(p)<57: held = 1 if S.active(s) else 0
	return true

func explain(message: String):
	notice = message
	until = Time.get_ticks_msec()+2100

func release(g,p: Vector2):
	var action := held
	if preview: preview.hide()
	held = -1
	var s = g.state
	if action==10 or action==11:
		if action==11 or LINK.has_point(p): g.north.view_sync(g)
		return
	if not inside or action<0: return
	if action==3:
		if not output_box(g,stage).has_point(p): return
		# The input may seat under the pointer during a slow drag.
		var next := S.count(s)
		if next!=stage and (next!=stage+1 or S.active(s)): return
		var k := S.matching(s,s.fleet.sync.kits[stage])
		if not (S.book(s) if next==stage else S.fit(s,k)):
			explain("Finish the Apiary queue" if s.Honey.pending(s) else "Need %dM brass"%(S.PRICE[k]/1000000))
			return
		until = 0
		g.play_sound(g.SEAT,-6.)
		g.save()
		return
	if stage!=S.count(s): return
	until = 0
	if action==2:
		if not SHIFT.has_point(p) or not stalled(s): return
		s.Honey.shift(s,0)
		g.north.action(g,"reduction")
	elif action==1:
		if not S.can_assist(s): return
		if p.distance_to(pin(g,stage))>34:
			explain("Aim for the moving teal pin on the driven wheel")
			return
		if not S.assist(s): return
	else:
		var k := option(g,stage,p)
		if k<0:
			explain("Drag the gold hub to a highlighted ratio")
			return
		if not S.fit(s,k):
			explain("Finish the Apiary queue" if s.Honey.pending(s) else "Need %dM brass"%(S.PRICE[k]/1000000))
			return
	g.play_sound(g.LATCH if action==1 else g.SEAT,-6.)
	g.save()

func output_box(g,n: int) -> Rect2:
	return Rect2(point(g,n+1,1)-Vector2(83,36),Vector2(166,72))

func overlay(h) -> Array:
	var g = h.game
	var map = g.north
	var s = g.state
	var n := S.count(s)
	var title := "Confluence   •   %d / 25 links"%(n/2)
	if wide: return [title,"Tap or press V to follow the drive"]
	if n==S.SIZE:
		h.panel(449,584,382,64,h.INK,h.GOLD,15)
		h.label(449,624,"Belfry   [5]   →",21,h.GOLD,true,382)
		return [title,"+125 trade   •   %d assists   •   Open the Belfry to arrange the bells"%s.fleet.sync.assists]
	var a := point(g,n,0)
	var b := point(g,n,1)
	var pointer: Vector2 = map.pointer if held>=0 else h.mouse
	var live := S.active(s)
	var help := "Drag gold to a ratio   •   +5 trade per link   •   25 unlock the Belfry"
	if n%2: help = "Drag gold to the matching gear on the next spindle"
	title = "Gallery %d   •   Link %d / 25   •   %s"%[1+n/10,1+n/2,"Output" if n%2 else "Input"]
	var current: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
	var goal: float = s.Cross.factor(S.goal(s))
	var start: float = s.Cross.factor(S.input_power(s))
	h.panel(310,110,660,66,h.INK,h.EDGE,15)
	h.label(322,138,"Confluence   •   %.2f× input   →   %.2f× required"%[start,goal],21,h.WHITE,true,636)
	h.label(322,162,"%.1f / %.1f N·m   •   %.1f rpm on the line"%[current.x,current.y,s.Honey.rpm(s)],16,h.MINT,false,636)
	if not live or S.can_assist(s):
		h.draw_circle(a,30,h.INK)
		h.ring(a,36,h.GOLD)
		h.cog(a,20,h.GOLD)
	if not live:
		var aim := option(g,n,pointer)
		for k in 3:
			var valid := S.legal(s,k)
			if n%2 and not valid: continue
			var q := port(g,n,k)
			var tint: Color = h.MINT if valid else h.FAINT
			if k==aim: tint = h.GOLD
			var t: int = s.Cross.TEETH[k]
			var next: float = s.Cross.factor(S.input_power(s)+k-1)
			if held==0 and aim>=0:
				if k!=aim: continue
				h.ring(q,27,h.MINT)
				q = Vector2(640,616)
				help = "Release to fit   •   Pull away to cancel"
				if n%2==0:
					var output := S.matching(s,k)
					var teeth: int = s.Cross.TEETH[output]
					help = "Next %d → %d   •   %dM total   •   Release to buy input only"%[teeth,64-teeth,(S.PRICE[k]+S.PRICE[output])/1000000]
			h.panel(q.x-83,q.y-36,166,72,h.INK,tint,13)
			h.label(q.x-83,q.y-12,"%d → %d   %.2f×"%[t,64-t,next],16,tint,true,166)
			var sub := "Cannot match"
			if valid:
				var quote: Vector3 = s.Rain.forecast(s,S.demand(s,k))
				var rpm: float = quote.z*S.gain(s,k)
				sub = "~%.0f s   •   %dM"%[S.turns(s)*60./rpm,S.PRICE[k]/1000000] if rpm>0. else "Would stall"
				h.label(q.x-83,q.y+27,"%.1f / %.1f N·m"%[quote.x,quote.y],15,h.FAINT,false,166)
			h.label(q.x-83,q.y+8,sub,16,h.WHITE if valid else h.FAINT,false,166)
	else:
		var pct := S.fraction(s)
		h.draw_arc(b,39,-PI/2,-PI/2+TAU*pct,52,h.MINT,5,true)
		var rpm: float = s.Honey.rpm(s)*s.fleet.sync.ratio
		h.panel(416,587,448,75,h.INK,h.EDGE,15)
		h.label(416,617,"%.1f rpm output   •   %d%% seated"%[rpm,int(100*pct)],20,h.WHITE,true,448)
		var mode := "Keeper engaged" if s.fleet.sync.helped else "Turning the collar"
		if S.can_assist(s):
			var target := pin(g,n)
			h.ring(target,25,h.MINT)
			h.draw_circle(target,8,h.MINT)
			help = "Drag the gold hub to the moving teal pin to seat the keeper"
			mode = "Gold → teal pin   •   Half the travel, 45% less load"
		else: help = "Collar travel follows the driven wheel"
		h.label(416,645,mode,16,h.MINT,false,448)
		if n%2==0:
			var k := S.matching(s,s.fleet.sync.kits[n])
			var teeth: int = s.Cross.TEETH[k]
			var box := output_box(g,n)
			var q := box.position
			var paid := S.queued(s)
			var dragging := held==3 and stage==n
			var lit := dragging and box.has_point(pointer)
			var col: Color = h.MINT if paid or lit else h.GOLD
			if not paid:
				h.draw_circle(b,23,h.INK)
				h.cog(b,16,h.GOLD)
				if dragging and b.distance_to(pointer)>25: map.arrow(h,b.move_toward(pointer,24),pointer,h.GOLD,false)
				help = "Drag the middle hub right to queue the matching output"
				if lit: help = "Release to buy output   •   It starts as soon as the input seats"
			elif S.can_assist(s): help = "Output queued   •   Drag gold to the moving teal pin"
			else: help = "Output paid   •   The matching pair starts when the input seats"
			var quote := S.output_quote(s)
			h.panel(q.x,q.y,166,72,h.INK,col,13)
			h.label(q.x,q.y+23,"%d → %d   %.2f×"%[teeth,64-teeth,goal],16,col,true,166)
			h.label(q.x,q.y+44,"Queued" if paid else "Queue   •   %dM"%(S.PRICE[k]/1000000),16,h.WHITE,true,166)
			h.label(q.x,q.y+62,"%.1f / %.1f N·m"%[quote.x,quote.y] if quote.z>0. else "Would stall",15,h.FAINT,false,166)
		if stalled(s):
			h.panel(456,593,368,58,h.PANEL,h.GOLD,12)
			h.label(456,629,"Engage reduction",20,h.GOLD,true,368)
			help = "Stalled   •   Shift into reduction to restore motion"
	if n and not live and n%2==0 and held<0:
		help = "+%d trade   •   Belfry %d / 25   •   Drag gold to a ratio"%[5*(n/2),n/2]
	if held in [0,1] and a.distance_to(pointer)>30: map.arrow(h,a.move_toward(pointer,31),pointer,h.GOLD,false)
	if Time.get_ticks_msec()<until: help = notice
	return [title,help]
