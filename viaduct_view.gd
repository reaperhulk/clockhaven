extends RefCounted
const S = preload("res://skyway.gd")
const UP := Vector3.UP
const X := Vector3.RIGHT
const SEA := "14465b"
const GILT := "f6bf65"
const COPPER := "a84b32"
const LINK := Rect2(810,595,399,50)
var root: Node3D
var inlet := []
var drive_phase := 0.
var decks := []
var inside := false
var wide := false
var held := -1
var toast := ""
var ships := []
var ropes := []
var block: Node3D
var cable: Node3D
var crossed := 0
var approach := [0.,0.,0.]

static func bearing(n: int) -> float:
	return PI/2-S.COURSE[n]

static func length_of(k: int) -> float:
	return .1*(32+S.TEETH[k])

static func end(s,n: int) -> Vector3:
	var p := X*6.4
	for j in n:
		p += Vector3.BACK.rotated(UP,bearing(j))*length_of(S.spans(s)[j].gear)
	return p

func focus(yard,s) -> Vector3:
	var n := S.count(s)
	if wide: return yard.origin()+end(s,S.spans(s).size())*.5
	var j := mini(n,S.LOAD.size()-1)
	return yard.origin()+end(s,j)+Vector3.BACK.rotated(UP,bearing(j))*3.8+X*4.65

func pier(c,parent,p: Vector3,high: float,shade: String):
	var h = c.group(parent,p)
	c.drum(h,-UP*.28,.48,.2,GILT)
	c.drum(h,-UP*.54,.62,.32,shade,.87,12)
	c.drum(h,-UP*.76,.68,.12,GILT)
	c.drum(h,-UP*(.82+high*.5),.37,high,SEA,.56,12)
	for i in 8:
		var r = c.group(h,Vector3.ZERO)
		r.rotation.y = i*PI/4
		c.box(r,Vector3(0,-.82-high*.5,.44),Vector3(.075,high,.11),GILT)
	c.drum(h,-UP*(.92+high),.57,.2,GILT)
	c.drum(h,-UP*(1.38+high),.05,.72,shade,.5,12)

func rail(c,parent,span: float,shade: String):
	c.box(parent,Vector3(0,-.51,span*.5),Vector3(1.06,.32,span),SEA)
	for side in [-1,1]:
		for height in [-.33,-.70]:
			c.box(parent,Vector3(side*.55,height,span*.5),Vector3(.08,.08,span),GILT)
		for j in range(1,ceili(span*2)):
			c.box(parent,Vector3(side*.55,-.51,j*.5),Vector3(.10,.28,.21),shade)
		for j in 16:
			var z := span*(j+.5)/16
			var height := 1.35*pow(2*z/span-1.,2.)
			c.box(parent,Vector3(side*.39,-.67-height*.5,z),Vector3(.15,height+.07,span/16),SEA)
			c.box(parent,Vector3(side*.39,-.73-height,z),Vector3(.21,.10,span/16),GILT)

func create(map):
	var c = map.city
	root = c.group(map.yard.base,Vector3.ZERO)
	var body = c.group(root,Vector3.ZERO)
	body.rotation.y = PI/2
	rail(c,body,6.4,COPPER)
	for j in [1,2]:
		pier(c,body,Vector3.BACK*3.2*j,1.6,COPPER)
		inlet.append(map.wheel(root,X*3.2*j,32,c.COPPER if j==1 else c.BRASS))
	map.Batch.bake_upright(body,c.metal)
	block = c.group(root,Vector3.ZERO)
	c.drum(block,Vector3.ZERO,.22,.16,GILT)
	c.drum(block,UP*.14,.13,.12,"74ffee")
	cable = c.drum(root,Vector3.ZERO,.063,1.,GILT)
	for i in 3:
		var ship = c.group(root,Vector3.ZERO)
		for j in 4:
			var part := MeshInstance3D.new()
			part.material_override = c.metal
			part.position.y = map.yard.fittings[i][j].position.y-.38
			ship.add_child(part)
		ships.append(ship)
		ropes.append(c.drum(root,Vector3.ZERO,.036,1.,GILT))

func stretch(rope: Node3D,bolt: Vector3,tip: Vector3):
	var span := tip-bolt
	rope.position = bolt+span*.5
	rope.basis = Basis(Quaternion(UP,span.normalized())).scaled_local(Vector3(1.,span.length(),1.))

# Only the approach and departure are eased. The pier itself follows
# the shaft, including deceleration and complete stops.
func flight(s,delta: float):
	var mask: int = S.spans(s).back().mask if S.working(s) else 0
	for i in 3:
		approach[i] = move_toward(approach[i],1. if mask & (1<<i) else 0.,delta/.55)

func rig(map,s):
	var line := S.spans(s)
	var active := S.working(s)
	block.visible = active and line.back().mask!=0
	cable.visible = block.visible
	if block.visible:
		var seat: Vector3 = decks.back().out.position
		block.position = seat+UP*.96
		stretch(cable,seat+UP*(decks.back().beam.position.y-.2),block.position)
	for i in 3:
		var tied: bool = active and (line.back().mask & (1<<i))!=0
		var ship: Node3D = ships[i]
		var rope: Node3D = ropes[i]
		ship.visible = tied or (approach[i]>0. and not decks.is_empty())
		rope.visible = tied
		for j in 4:
			var part: MeshInstance3D = map.yard.fittings[i][j]
			part.visible = not ship.visible
			if tied: ship.get_child(j).mesh = part.mesh
		if not ship.visible: continue
		var deck: Vector3 = decks.back().out.position
		var offset := Vector3(2.48*(i-1),0.,-1.55 if i!=1 else -3.)
		var rise := 11.*(1.-smoothstep(0.,1.,approach[i]))
		ship.position = deck+offset+UP*(1.35+S.fraction(s)+rise)
		stretch(rope,block.position,ship.position)

func eye(game,i: int) -> Vector2:
	return game.screen_point(ships[i].global_position+UP*2.6)

func trace(game,p: Vector2):
	if held!=7 or crossed>=3 or not S.can_link(game.state): return
	if eye(game,crossed).distance_to(p)<=42:
		crossed += 1
		game.play_sound(game.SEAT,-13.)

func add_span(map,s,n: int):
	var c = map.city
	var k: int = S.spans(s)[n].gear
	var p := end(s,n)
	var q := end(s,n+1)
	var shade: String = [COPPER,"21877d","544485"][k]
	var foot = c.group(root,p)
	foot.rotation.y = bearing(n)
	var beam = c.group(foot,Vector3.ZERO)
	var span := length_of(k)*.5
	var first = c.group(foot,Vector3.ZERO)
	rail(c,first,span,shade)
	map.Batch.bake_upright(first,c.metal)
	var second = c.group(beam,Vector3.BACK*(span+.48))
	rail(c,second,span-.48,shade)
	pier(c,beam,Vector3.BACK*length_of(k),2.+.35*(n%3),shade)
	map.Batch.bake_upright(beam,c.metal)
	var axle = c.group(foot,Vector3.BACK*length_of(k)*.5)
	pier(c,axle,Vector3.ZERO,1.,shade)
	c.drum(axle,UP*.29,.28,.16,GILT)
	c.drum(axle,UP*.56,.18,.38,shade)
	c.drum(axle,UP*.78,.25,.08,GILT)
	map.Batch.bake_upright(axle,c.metal)
	var drum = map.wheel(root,p.lerp(q,.5),S.TEETH[k],c.COPPER)
	c.box(drum,Vector3(0,.84,.14),Vector3(.082,.04,.21),"87fff0")
	var out = map.wheel(root,q,32,c.BRASS)
	var cap = c.group(out,Vector3.ZERO)
	var rise := .32+.18*(n%3)
	c.drum(cap,UP*.25,.36,.16,GILT)
	c.drum(cap,UP*(.33+rise*.5),.27,rise,shade,.27,8)
	for j in 8:
		var vane = c.group(cap,Vector3.ZERO)
		vane.rotation.y = j*PI/4.
		c.box(vane,Vector3(0,.33+rise*.5,.272),Vector3(.083,rise*.75,.032),"83f4ef")
	c.drum(cap,UP*(.38+rise),.33,.10,GILT)
	c.drum(cap,UP*(.65+rise),.34,.44,shade,.05,8)
	c.drum(cap,UP*(.91+rise),.058,.08,GILT)
	map.Batch.bake_upright(cap,c.metal)
	decks.append({"drum":drum,"out":out,"foot":foot,"beam":beam,"k":k})

func sync(map,s):
	if not S.ready(s):
		approach.fill(0.)
		if root: root.hide()
		return
	if not root: create(map)
	root.show()
	var last: float = map.yard.drive_phase
	for g in inlet:
		last = map.city.mesh_phase(PI/2,last,32,32)
		g.rotation.y = fmod(last,TAU)
	var line := S.spans(s)
	var mismatch := decks.size()>line.size()
	for j in mini(decks.size(),line.size()):
		if decks[j].k!=line[j].gear: mismatch = true
	if mismatch:
		for d in decks:
			for obj in [d.foot,d.out,d.drum]: obj.queue_free()
		decks.clear()
	while decks.size()<line.size(): add_span(map,s,decks.size())
	for n in decks.size():
		var d: Dictionary = decks[n]
		var teeth: int = S.TEETH[d.k]
		# Keep the full idler phase. Dropping a turn on a 16- or 48-tooth
		# wheel would jump the 32-tooth output by half a turn.
		last = map.city.mesh_phase(bearing(n),last,32,teeth)
		d.drum.rotation.y = fmod(last,TAU)
		last = map.city.mesh_phase(bearing(n),last,teeth,32)
		d.out.visible = line[n].latched
		if d.out.visible: d.out.rotation.y = fmod(last,TAU)
		d.beam.position.y = -4.*(1.-smoothstep(0.,1.,S.fraction(s))) if not d.out.visible else 0.
	drive_phase = last
	rig(map,s)

func card(i: int) -> Rect2:
	return Rect2(808,195+i*83,406,74)

func point(game,k: int,tip := false) -> Vector2:
	var s = game.state
	var n := S.count(s)
	var distance := length_of(k)*(1. if tip else .5)
	var p := root.global_position+end(s,n)+Vector3.BACK.rotated(UP,bearing(n))*distance
	if tip and S.working(s): p.y -= 4.*(1.-smoothstep(0.,1.,S.fraction(s)))
	return game.screen_point(p)

func press(game,p: Vector2) -> bool:
	if not inside: return false
	var s = game.state
	toast = ""
	held = -1
	if wide: held = 9
	elif LINK.has_point(p): held = 8
	elif s.Rose.open(s) and game.north.lathe.LINK.has_point(p): held = 10
	elif S.count(s)<S.LOAD.size():
		if S.spans(s).size()==S.count(s):
			for k in 3:
				if card(k).has_point(p): held = k
		elif S.working(s):
			if S.can_link(s) and eye(game,0).distance_to(p)<42:
				held = 7
				crossed = 1
			for i in 3:
				if card(i).has_point(p): held = i+3
		elif card(0).has_point(p): held = 6
	return true

func release(game,p: Vector2):
	var s = game.state
	trace(game,p)
	var from := held
	held = -1
	var ok := false
	if from==10:
		if game.north.lathe.LINK.has_point(p): game.north.view_lathe(game,false)
		return
	if from==9:
		game.north.view_bridge(game,false)
		return
	if from==8:
		if LINK.has_point(p): game.north.view_yard(game,false)
		return
	if from<0 or S.count(s)>=S.LOAD.size(): return
	if from==7:
		if crossed==3: ok = S.link(s)
	elif from<3:
		if p.distance_to(point(game,from))<60:
			ok = S.place(s,from)
			if not ok: toast = "Save more brass or refit a ship for Trade"
	elif S.spans(s).size()>S.count(s):
		var k: int = S.spans(s).back().gear
		if p.distance_to(point(game,k,true))<65:
			if from==6:
				ok = S.latch(s)
				if ok: game.north.view_bridge(game,S.count(s)==S.LOAD.size())
			else: ok = S.tow(s,from-3)
	if ok:
		game.play_sound(game.SEAT,-6.)
		game.save()

func target(h,p: Vector2,label: String):
	h.draw_circle(p,25,h.INK)
	h.ring(p,27,h.GOLD)
	h.label(p.x-34,p.y+6,label,17,h.WHITE,true,68)

func overlay(h) -> Array:
	var game = h.game
	var s = game.state
	var n := S.count(s)
	var line := S.spans(s)
	var title := "Skyway   •   %d / 12 spans"%n
	var help := "Press V to inspect the entire skyway"
	if wide: return [title,"Click the skyway or press V to return"]
	h.panel(784,113,456,550,h.PANEL,h.EDGE,20)
	h.label(812,156,title,26,h.WHITE,true)
	h.panel(810,595,399,50,h.INK,h.MINT,12)
	h.label(810,627,"Silk fleet   •   Refit ships",18,h.MINT,true,399)
	var lift: int = s.Air.total(s,0)/4
	h.label(798,546,"%d Lift   •   %d Trade   •   %d%% off gears"%[lift,3-lift,(3-lift)*20],17,h.GOLD,false,424)
	h.label(798,572,"Refit ships for more torque or lower prices",15,h.FAINT,false,424)
	if n==S.LOAD.size():
		h.panel(808,452,406,61,h.INK,h.GOLD,13)
		h.label(808,490,"Rose lathe   →",21,h.GOLD,true,406)
		h.label(798,285,"The causeway is turning",24,h.GOLD,true,424)
		h.label(798,326,"All twelve spans share the Harbor drive",17,h.WHITE,false,424)
		return [title,help]
	var heading: String = S.NAMES[n]+"   •   "
	if line.size()==n:
		title = heading+"Drag a wheel onto the bearing"
		help = "A smaller wheel turns faster but needs more torque"
		for k in 3:
			var y := card(k).position.y
			var f := S.forecast(s,k,0)
			var price := S.price(s,k)
			var color: Color = h.CORAL if not f.z else h.MINT
			h.panel(808,y,406,74,h.INK,h.GOLD if held==k else h.EDGE,12)
			h.cog(Vector2(844,y+37),13+k*4,h.GOLD)
			h.label(880,y+29,"%d teeth   •   %s brass"%[S.TEETH[k],h.amount(price)],18,h.WHITE if s.brass>=price else h.CORAL,true)
			var speed := "%.1f rpm"%f.z if f.z else "Needs tow"
			h.label(880,y+55,"%.1f / %.1f N·m   •   %s"%[f.x,f.y,speed],16,color)
		h.label(798,486,"%d hoist turns   •   %.0f N·m at the drum"%[S.TURNS[n],S.LOAD[n]],17,h.WHITE,false,424)
		var choice := held if held in range(3) else 1
		target(h,point(game,choice),str(S.TEETH[choice]) if held>=0 and held<3 else "+")
	elif S.working(s):
		var a: Dictionary = line.back()
		var f := S.forecast(s,a.gear,a.mask)
		var p := point(game,a.gear,true)
		target(h,p,"%d%%"%int(S.fraction(s)*100.))
		title = heading+"Tow the rising pier"
		help = "Drag a ship to the pier to reduce the load"
		if not f.z: help = "Tow with Lift ships, switch to Torque [X] and Reduction [1]"
		if S.can_link(s):
			title = "Join the tow lines   •   Ease the load by 58%"
			help = "Drag across the three balloons from left to right in one stroke"
			for i in 3:
				var eyelet := eye(game,i)
				target(h,eyelet,str(i+1))
				if held==7 and i<crossed: h.ring(eyelet,32,h.MINT)
			if held==7: game.north.arrow(h,eye(game,crossed-1),game.north.pointer)
		elif a.harness:
			title = heading+"The ships are pulling together"
			help = "Fit the output wheel when the pier reaches the top"
		for i in 3:
			var tied: bool = a.mask & (1<<i) != 0
			var y := card(i).position.y
			var role: int = s.fleet.roles[i]
			var tint: Color = h.MINT if role else h.GOLD
			h.panel(808,y,406,74,h.INK,tint if not tied else h.EDGE,12)
			h.label(832,y+29,"Ship %d   •   %s"%[i+1,"Trade" if role else "Lift"],19,tint,true)
			var effort := S.effort(s,a.gear,a.mask | (1<<i))
			h.label(832,y+55,("Linked" if a.harness else "Towing") if tied else "Tow to lower the load to %.1f N·m"%effort,16,h.WHITE)
		h.label(798,486,"%.1f / %.1f N·m   •   %.1f hoist rpm"%[f.x,f.y,f.z],18,h.MINT if f.z else h.CORAL,false,424)
	else:
		title = heading+"Connect the next axle"
		help = "Drag the brass wheel onto the outer pier"
		target(h,point(game,line.back().gear,true),"32")
		h.panel(808,195,406,74,h.INK,h.GOLD,12)
		h.cog(Vector2(850,232),21,h.GOLD)
		h.label(891,239,"32 teeth   •   Output",21,h.WHITE,true)
		h.label(798,343,"The pier is seated",23,h.MINT,true,424)
		h.label(798,381,"A second mesh restores the line speed",17,h.WHITE,false,424)
	if held in range(7): game.north.arrow(h,card(held%3).get_center(),game.north.pointer)
	return [title,toast if toast else help]
