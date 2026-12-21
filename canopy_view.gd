extends RefCounted
const C = preload("res://canopy.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const GOLD := Color("ffc976")
const DARK := Color("153142")
const AQUA := Color("54e9dc")
const ROSE := Color("ff92aa")
const BLOOM := [Color("ff858e"),Color("ffbd42"),Color("ba8cff"),Color("fff2ce")]
const ENTRY := Rect2(468,610,344,54)
const VIEW := Rect2(978,656,222,38)
const HINT := Rect2(80,656,176,38)
var root
var pulse
var second_pulse
const BLUE := Color("78ccff")
var trees := []
var channels := {}
var bases := {}
var focus := 0
var heard := -1
var hint := -1
var note := ""
var twins := {}

func center(v,n: int) -> Vector3:
	return v.falls.center(v.east,n)+U*7.

func point(g,n: int) -> Vector2:
	var v = g.north.sunline
	return g.screen_point(v.root.to_global(center(v,n)))

func base(v,map,n: int):
	if bases.has(n): return
	var c = map.city
	var body = c.group(root,center(v,n))
	for side in [-1.,1.]:
		var p: Vector3 = X*side*9.09
		var inlet: Vector3 = p+Z*side*2.19
		c.box(body,p+Z*side*1.09-U*6.48,Vector3(.39,.37,2.2),DARK)
		c.drum(body,inlet-U*6.51,.24,.38,GOLD,-1,8)
		c.drum(body,p-U*3.82,.29,6.3,DARK,-1,10)
		for y in [-6.66,-5.74,-1.46,-.94]:
			c.drum(body,p+U*y,.42,.24,GOLD,-1,10)
		c.drum(body,p-U*.84,.45,.48,DARK,.68,8)
	c.box(body,-U*.71,Vector3(18.9,.42,1.05),DARK)
	c.box(body,-U*.48,Vector3(18.9,.06,.89),GOLD)
	c.drum(body,-U*.24,1.85,.74,DARK,2.,12)
	c.drum(body,U*.15,2.,.15,GOLD,-1,12)
	c.drum(body,U*.26,1.77,.1,AQUA,-1,12)
	c.drum(body,U*.36,.93,.17,DARK,-1,12)
	c.drum(body,U*.51,.79,.14,GOLD,-1,12)
	c.drum(body,U*.67,.6,.28,Color("238d9b"),.37,12)
	if twins.has(n):
		for side in [-1.,1.]:
			var nozzle: Vector3 = X*side*1.12
			c.drum(body,nozzle+U*.51,.18,.40,GOLD,-1,8)
			c.drum(body,nozzle+U*.78,.16,.14,BLUE,.12,8)
	for j in 12:
		var fin := X.rotated(U,j*TAU/12.)
		c.drum(body,fin*1.42+U*.34,.08,.13,GOLD,-1,6)
	map.Batch.bake_upright(body,c.metal)
	bases[n] = body

func link(v,map,a: int,b: int):
	var key := mini(a,b)*28+maxi(a,b)
	if channels.has(key): return
	base(v,map,a)
	base(v,map,b)
	var c = map.city
	var p := center(v,a)
	var end := center(v,b)
	var body = c.group(root,(p+end)*.5)
	if a%7==b%7: body.rotation.y = PI*.5
	var span := p.distance_to(end)-3.5
	c.box(body,-U*.14,Vector3(span,.46,1.37),DARK)
	for side in [-1,1]:
		c.box(body,Z*side*.6+U*.12,Vector3(span,.21,.18),GOLD)
	c.box(body,U*.12,Vector3(span,.11,1.03),AQUA)
	for j in 5:
		c.box(body,X*(j-2)*4.2-U*.23,Vector3(.33,.46,1.52),GOLD)
	map.Batch.bake_upright(body,c.metal)
	channels[key] = body

func plant(v,map,i: int):
	var c = map.city
	var n: int = C.plan(i).goal
	var k := i/28
	var body = c.group(root,center(v,n))
	body.rotation.y = PI*.25+k*PI*.5
	var p := X*(6.5+.42*(n%4))
	c.box(body,p*.5-U*.29,Vector3(p.x,.37,1.32),DARK)
	for side in [-1,1]:
		c.box(body,p*.5-U*.08+Z*side*.59,Vector3(p.x,.17,.17),GOLD)
	c.box(body,p*.5-U*.07,Vector3(p.x,.11,1.),AQUA)
	c.drum(body,p-U*.56,1.45,1.46,Color("126973"),2.68,12)
	c.drum(body,p+U*.17,2.74,.22,GOLD,-1,12)
	c.drum(body,p+U*.33,2.53,.14,DARK,-1,12)
	c.drum(body,p+U*.51,2.41,.26,Color("218570"),2.16,12)
	c.drum(body,p+U*1.55,.31,2.,Color("ae582f"),.17,8)
	var limbs := 5+(n+k)%3
	var rise := .29*((n*3+k)%5)
	for j in limbs:
		var dir := X.rotated(U,j*TAU/limbs+n)
		var ray := dir*(1.38+.22*((n+j*2)%3))+U*(.67+.33*((n+j)%4)+rise)
		var branch = c.drum(body,p+U*1.21+ray*.5,.15,ray.length(),GOLD,.07,6)
		branch.quaternion = Quaternion(U,ray.normalized())
		var leaf := p+U*1.21+ray
		c.drum(body,leaf,.51,.81,Color("187562"),1.12,7)
		c.drum(body,leaf+U*.68,1.12,.55,Color("46b883"),.46,7)
		var bud := leaf+dir*.35+U*.85
		c.drum(body,bud,.56,.49,BLOOM[k],.32,7)
		c.drum(body,bud+U*.33,.18,.19,GOLD,-1,6)
		for l in 5:
			var petal := X.rotated(U,l*TAU/5.+j)
			c.drum(body,bud+petal*.47+U*.18,.12,.31,BLOOM[k],.32,6)
		c.drum(body,p+dir*2.45-U*.19,.065,.88,GOLD,-1,5)
		c.drum(body,p+dir*2.45-U*.83,.06,.53,BLOOM[k],.28,6)
	p += U*rise
	c.drum(body,p+U*3.,1.54,1.44,Color("2b9770"),.67,9)
	c.drum(body,p+U*3.92,.76,.67,BLOOM[k],.26,9)
	c.drum(body,p+U*4.43,.24,.58,GOLD,.02,7)
	map.Batch.bake_upright(body,c.metal)
	trees.append(body)

func sync(v,map,s):
	var done := C.count(s)
	var total := C.index(s)
	if trees.size()>total or (root and not C.open(s)):
		root.queue_free()
		root = null
		bases.clear()
		channels.clear()
		trees.clear()
	if not total: return
	if not root:
		twins.clear()
		for n in 28:
			if C.twin(s,n): twins[n] = true
		root = map.city.group(v.root,Vector3.ZERO)
		second_pulse = map.city.drum(root,Vector3.ZERO,.4,.34,BLUE,.28,10)
		pulse = map.city.drum(root,Vector3.ZERO,.4,.34,Color("fff4a2"),.28,10)
	# Cut away the upper canopy when revisiting the pump shafts.
	root.visible = not v.inside or v.close not in [-3,-4,-5,-6]
	var w: Dictionary = s.fleet.canopy
	while trees.size()<total:
		var i := trees.size()
		var path: Array = w.log[i] if i<done else w.live
		for j in range(1,path.size()): link(v,map,path[j-1],path[j])
		if trees:
			trees.back().visible = true
			trees.back().scale = Vector3.ONE
		plant(v,map,i)
	var f := C.progress(s) if C.active(s) else 1.
	pulse.visible = C.active(s)
	second_pulse.visible = false
	var growth := 1.
	if pulse.visible:
		var turns := C.turns(s,w.live)
		var delivered := f*turns
		var links: int = w.live.size()-1
		var cut: int = w.get("split",0)
		var water := C.sections(s,w.live,cut)
		pulse.position = front(v,w.live,0,cut if cut else links,delivered/water.x)
		if cut:
			second_pulse.visible = delivered<water.y
			pulse.visible = delivered<water.x
			second_pulse.position = front(v,w.live,cut,links,delivered/water.y)
		growth = smoothstep(0.,1.,delivered-turns+1.)
	trees.back().visible = growth>.001
	trees.back().scale = Vector3(1.,maxf(.002,growth),1.)

func front(v,path: Array,start: int,end: int,fraction: float) -> Vector3:
	var x := start+minf(fraction,1.)*(end-start)
	var j := mini(end-1,int(x))
	return center(v,path[j]).lerp(center(v,path[j+1]),x-j)+U*1.08

func view(g,detail := false):
	if not C.open(g.state): return
	focus = C.plan(clampi(C.index(g.state)-1,0,C.SIZE-1)).goal
	note = ""
	hint = -1
	g.north.view_rail(g,-8 if detail else -7)
	g.survey.arrive(g)

func tick(v,g):
	if not v.inside or v.close>-7:
		heard = -1
		return
	if heard>=0 and heard!=C.count(g.state): g.play_sound(g.LATCH,-10.)
	heard = C.count(g.state)

func sweep(v,g,p: Vector2):
	var s = g.state
	if not C.editable(s): return
	for n in 28:
		if point(g,n).distance_to(p)>46.: continue
		var i := C.index(s)
		if C.connect_cell(s,n):
			hint = -1
			note = ""
			g.play_sound(g.SEAT,-13.)
			if i!=C.index(s):
				v.held = -1
				g.play_sound(g.LATCH,-9.)
				g.save()
		elif n==C.plan(i).goal:
			note = "Need 1.25B brass" if s.brass<C.PRICE else "Collect all dew and reach Bloom within the link budget"
		return

func press(v,g,p: Vector2):
	if v.close==-8 or VIEW.has_point(p): v.held = 41
	elif HINT.has_point(p) and C.editable(g.state): v.held = 42
	else:
		v.held = 40
		sweep(v,g,p)
	return true

func release(v,g,k: int,p: Vector2):
	if k==46: view(g)
	if k==41: view(g,v.close==-7)
	if k==40:
		sweep(v,g,p)
		g.save()
	if k==42 and C.editable(g.state):
		var path := C.draft(g.state)
		var solution := C.solve(C.plan(C.index(g.state)),path)
		hint = solution[path.size()] if solution else path[-2]
		note = "Follow the white ring" if solution else "Backtrack to the white ring"

func overlay(v,h) -> Array:
	var g = h.game
	var s = g.state
	var title := "Hanging Gardens   •   %d / 112   •   +%d trade"%[C.count(s),C.reward(s)]
	if v.close==-8: return [title,"V or tap to return to irrigation"]
	if C.editable(s): h.draw_rect(Rect2(0,90,1280,605),Color(.016,.04,.1,.55))
	h.panel(978,656,222,38,h.INK,GOLD,12)
	h.label(978,681,"Inspect   [V]",17,GOLD,true,222)
	if C.count(s)==C.SIZE: return [title,"All four terraces restored   •   Rain Choir   [3]"]
	var msg := "Drawing water from Twinfalls"
	if C.active(s):
		var path: Array = s.fleet.canopy.live
		var f := C.progress(s)
		var span := path.size()-1
		var turns := C.turns(s,path)
		var pumped := minf(1.,f*turns/(turns-1.))
		var cut: int = s.fleet.canopy.get("split",0)
		var water := C.sections(s,path,cut)
		var primary := f*turns/water.x*(cut if cut else span)
		var secondary := f*turns/water.y*(span-cut) if cut else 0.
		for j in span:
			var a := point(g,path[j])
			var b := point(g,path[j+1])
			h.draw_line(a,b,Color("19233a"),11.,true)
			var blue := cut>0 and j>=cut
			var fill := secondary-(j-cut) if blue else primary-j
			var tip := a.lerp(b,clampf(fill,0.,1.))
			var tint := BLUE if blue else AQUA
			h.draw_line(a,tip,tint,6.,true)
			if fill>0. and fill<1.:
				h.draw_circle(tip,11,DARK,true,-1.,true)
				h.draw_circle(tip,8,tint,true,-1.,true)
				h.draw_circle(tip,4,h.WHITE,true,-1.,true)
		h.panel(319,101,642,41,h.INK,AQUA,12)
		h.label(319,128,"%s %d   •   %d%%   •   %.1f turns   •   %.1f N·m   •   %.1f rpm"%["Planting" if pumped>=1. else "Twin feed" if cut and not s.fleet.canopy.has("released") else "Irrigating",C.count(s)+1,f*100,turns,C.load_at(s),s.Honey.rpm(s)*s.Rime.ratio(s)],17,h.WHITE,true,642)
		if s.fleet.canopy.queue: msg = "Next garden queued   •   Automatic changeover"
		if cut and not C.editable(s):
			if pumped>=1.: msg = "Both sections full   •   One shaft turn to plant"
			elif s.fleet.canopy.has("released"): msg = "One section full   •   Its clutch released"
			else: msg = "Two pumps filling separate sections   •   Blue marks the second supply"
	if C.editable(s):
		var i := C.index(s)
		var plan := C.plan(i)
		var draft := C.draft(s)
		msg = "Trace Pump → Bloom   •   Fruit adds 12 trade   •   Tap a previous stop to undo"
		if plan.dew: msg = "Trace Pump → all Dew → Bloom   •   Fruit adds 12 trade   •   Tap to backtrack"
		var ready := C.ready(plan,draft)
		var route := draft+[plan.goal] if ready else draft
		var cut := C.split(s,route)
		if ready:
			var a := point(g,draft.back())
			var b := point(g,plan.goal)
			h.draw_dashed_line(a,b,BLUE if cut else ROSE,4.,10.,true,true)
		var linked := false
		for j in range(1,draft.size()):
			h.draw_line(point(g,draft[j-1]),point(g,draft[j]),DARK,14.,true)
			h.draw_line(point(g,draft[j-1]),point(g,draft[j]),BLUE if cut and j>cut else GOLD,8.,true)
		for j in 28:
			var p := point(g,j)
			var text := "Pump" if j==plan.source else "Bloom" if j==plan.goal else "Dew" if j in plan.dew else "Fruit" if j==plan.gold else "×" if j in plan.blocked else ""
			var tone: Color = ROSE if j==plan.goal else GOLD if j==plan.gold or j in draft else AQUA if text in ["Pump","Dew"] else h.WHITE
			if j in draft and j!=plan.source: text = str(draft.find(j))
			var feeder: bool = j not in plan.blocked and j!=plan.goal and j!=plan.source and C.twin(s,j)
			if feeder:
				linked = true
				if not text: tone = BLUE
			var r := 37 if text.length()>2 else 19 if text else 15
			if text and j not in plan.blocked: h.draw_arc(p,42,0.,TAU,48,tone,2.,true)
			h.panel(p.x-r,p.y-19 if text else p.y-11,2*r,38 if text else 22,h.INK if j not in plan.blocked else Color("9b394b"),tone,11)
			if text: h.label(p.x-r,p.y+6,text,16,tone,true,2*r)
			if feeder:
				var center := p if not text else p+Vector2(0.,-30.)
				if text: h.draw_circle(center,13,DARK)
				for dx in [-5,5]:
					var drop := center+Vector2(dx,2.)
					h.draw_circle(drop,4.,BLUE,true,-1.,true)
					h.draw_colored_polygon(PackedVector2Array([drop+Vector2(-4,0),drop+Vector2(0,-8),drop+Vector2(4,0)]),BLUE)
			if j==hint or j==draft.back(): h.draw_arc(p,47,0.,TAU,48,h.WHITE if j==hint else GOLD,3.,true)
		if linked:
			msg = "Pump → Dew → Bloom   •   Blue drops add a pump   •   Fruit adds 12 trade" if plan.dew else "Pump → Bloom   •   Blue drops add a pump   •   Fruit adds 12 trade"
		if ready:
			var water := C.sections(s,route,cut)
			var solo := C.WATER*(route.size()-1)/C.flow(s,route[0])
			var drive := "Two pumps   •   %.1f → %.1f turns"%[1.+solo,1.+maxf(water.x,water.y)] if cut else "One pump   •   %.1f turns"%(1.+solo)
			msg = "Connect Bloom   •   +%d trade   •   %s"%[19 if plan.gold in draft else 7,drive]
		h.panel(80,656,176,38,h.INK,h.EDGE,12)
		h.label(80,681,"Hint",17,h.WHITE,true,176)
		h.panel(276,656,678,38,h.INK,h.EDGE,12)
		h.label(276,681,"Terrace %d   •   %d links left   •   %.1f measures / turn   •   1.25B brass"%[i/28+1,plan.budget+1-draft.size(),C.flow(s,plan.source)],17,h.WHITE,true,678)
	return [title,note if note else msg]
