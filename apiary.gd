extends RefCounted
const H = preload("res://honey.gd")
const Metal = preload("res://metalwork.gd")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const SEA := "164958"
const DARK := "102b40"
const GOLD := "eab15d"
const CYAN := "54ebed"
const INLET := Vector3(12.8,.74,-6.4)
const EXIT := Vector3(12.8,.74,-9.6)
const HUB := Vector3(0.,4.46,-16.)
const LINK := Rect2(814,562,397,69)
var root: Node3D
var fixed := []
var line := []
var drive_phase := 0.
var left := []
var right := []
var comb := []
var gleam := []
var bee: Node3D
var wings := []
var rail: MeshInstance3D
var spindle: MeshInstance3D
var pivot: Node3D
var inside := false
var side := false
var held := -1
var path := []
var editing := -1

func origin(map,s) -> Vector3:
	return map.garden.origin(map,s)

func cell(i: int) -> Vector3:
	return Vector3(-11.34+1.53*(i%6)+.765*((i/6)%2),1.13,-15.16-1.325*(i/6))

func tube(c,parent,a: Vector3,b: Vector3,r: float,tint):
	var node = c.drum(parent,(a+b)*.5,r,a.distance_to(b),tint)
	node.basis = Basis(Quaternion(UP,(b-a).normalized()))

func insect(c):
	bee = c.group(root,Vector3.ZERO)
	var shell = c.group(bee,Vector3.ZERO)
	var thorax = c.group(shell,Vector3(0,0,-.09))
	thorax.rotation.x = PI/2
	var armor := Metal.new()
	var brass := Color(GOLD)
	var blue := Color(DARK)
	armor.shell([[.04,-.60,blue],[.18,-.49,brass],[.205,-.41,blue],[.24,-.32,brass],
		[.242,-.23,blue],[.228,-.14,brass],[.203,-.08,blue],[.215,0.,brass],
		[.254,.13,brass],[.201,.24,blue],[.155,.27,brass],[.204,.34,brass],
		[.188,.445,blue],[.10,.5,brass],[0.,.54,brass]],18)
	armor.attach(thorax,c.metal)
	c.drum(shell,UP*.247,.127,.073,SEA)
	for sign_x in [-1,1]:
		var eye := Vector3(.15*sign_x,.07,.31)
		c.drum(shell,eye,.074,.116,CYAN,.062)
		var tip := Vector3(.18*sign_x,.20,.525)
		tube(c,shell,eye,tip,.014,GOLD)
		c.drum(shell,tip,.034,.061,GOLD)
		for j in 3:
			var hip := Vector3(.123*sign_x,-.09,.16-j*.17)
			var knee := hip+Vector3(.18*sign_x,-.107,.04-.04*j)
			tube(c,shell,hip,knee,.028,DARK)
			tube(c,shell,knee,knee-UP*.118,.023,GOLD)
		var hinge = c.group(bee,Vector3(.171*sign_x,.13,.03))
		wings.append(hinge)
		var foil := Metal.new()
		var nodes := [Vector3.ZERO,Vector3(.21,0,-.258),Vector3(.66,.054,-.38),Vector3(.84,.082,-.265),Vector3(.82,.078,-.092),Vector3(.52,.044,.084),Vector3(.22,.021,.082)]
		var center := Vector3(.42,.12,-.123)
		center.x *= sign_x
		for v in nodes.size(): nodes[v].x *= sign_x
		for j in nodes.size():
			var a: Vector3 = nodes[j-1]
			var b: Vector3 = nodes[j]
			var mid := a.lerp(b,.5)
			tube(c,hinge,a,b,.016,GOLD)
			tube(c,hinge,a,center,.012,GOLD)
			var tint := Color("9cece4") if j%2==0 else Color("479da9")
			foil.quad(mid,b,center,a,tint)
			foil.quad(mid,a,center,b,tint)
		foil.attach(hinge,c.metal)
		preload("res://batch.gd").bake(hinge,false,c.metal)
	preload("res://batch.gd").bake(shell,false,c.metal)

func build(map):
	var c = map.city
	root = c.group(map,Vector3.ZERO)
	var body = c.group(root,Vector3.ZERO)
	c.box(body,Vector3(9.6,-.49,0),Vector3(6.4,.24,.93),SEA)
	c.box(body,Vector3(12.8,-.49,-8.),Vector3(.97,.24,16.91),SEA)
	for edge in [-1,1]:
		c.box(body,Vector3(12.8+edge*.48,-.34,-8.),Vector3(.06,.065,16.91),GOLD)
	for j in 4:
		var p := Vector3(9.6,0.,0.) if j==0 else Vector3(12.8,0.,-3.2*(j-1))
		fixed.append(map.wheel(root,p,32,c.COPPER if j%2==0 else c.BRASS))
		c.drum(body,p-UP*.28,.29,.23,GOLD)
		c.drum(body,p-UP*.83,.52,.43,DARK,.69)
	c.drum(body,INLET-UP*.38,.153,.40,GOLD)
	c.drum(body,EXIT-UP*.49,.44,1.03,SEA)
	c.drum(body,EXIT+UP*.33,.144,.50,GOLD)
	for k in 3:
		left.append(map.wheel(root,INLET,H.TEETH[k],c.COPPER))
		right.append(map.wheel(root,EXIT,64-H.TEETH[k],c.BRASS))
	c.box(body,Vector3(6.4,.67,-16),Vector3(13.81,.30,.95),SEA)
	for side_z in [-1,1]:
		c.box(body,Vector3(6.4,.86,-16+.46*side_z),Vector3(13.81,.10,.091),GOLD)
	for j in 7:
		var p := Vector3(12.8,1.42,-9.6-3.2*j) if j<3 else Vector3(12.8-3.2*(j-2),1.42,-16)
		line.append(map.wheel(root,p,32,c.BRASS if j%2==0 else c.COPPER))
		if j>0:
			c.drum(body,p-UP*.49,.34,.57,GOLD)
			c.drum(body,p-UP*1.39,.42,1.17,SEA,.62)
			c.drum(body,p-UP*2.09,.47,.24,GOLD,.57)
	c.drum(body,H.AXLE+UP*2.83,.25,2.45,SEA)
	for y in [1.78,2.,3.88,4.13]: c.drum(body,H.AXLE+UP*y,.335,.104,GOLD)
	c.drum(body,H.AXLE+UP*4.25,.24,.19,DARK)
	c.drum(body,H.DOCK+UP*.53,.72,1.47,SEA,.92,12)
	c.drum(body,H.DOCK+UP*1.34,.97,.15,GOLD,.95,12)
	c.drum(body,H.DOCK+UP*1.54,.86,.25,DARK,.74,12)
	c.box(body,Vector3(-5.7,.28,-16),Vector3(11.4,.36,1.09),DARK)
	for i in 18:
		var p := cell(i)
		c.drum(body,p-UP*.61,.865,.83,DARK,.865,6)
		c.drum(body,p-UP*.087,.868,.185,GOLD,.868,6)
		c.drum(body,p+UP*.044,.777,.088,SEA,.777,6)
		comb.append(c.drum(root,p+UP*.237,.698,.298,"dc792d",.655,6))
		gleam.append(c.drum(root,p+UP*.415,.475,.071,"ffdf74",.49,6))
	map.Batch.bake_upright(body,c.metal)
	rail = c.box(root,HUB,Vector3(.18,.173,1.),GOLD)
	spindle = c.drum(root,HUB,.054,1.,GOLD)
	pivot = c.group(root,HUB)
	c.drum(pivot,Vector3.ZERO,.327,.225,GOLD)
	c.drum(pivot,UP*.16,.243,.102,CYAN)
	insect(c)

func sync(map,s):
	if not H.open(s):
		if root: root.hide()
		return
	if not root: build(map)
	root.position = origin(map,s)
	root.show()
	var a: float = map.garden.drive_phase
	for j in fixed.size():
		a = map.city.mesh_phase(PI/2 if j<2 else PI,a,32,32)
		fixed[j].rotation.y = fmod(a,TAU)
	var k := H.gear(s)
	var travel := H.travel(s)
	for j in 3:
		left[j].visible = j==k
		right[j].visible = j==k
	# The input clutch opens while parked. Each interchangeable pair
	# has its own keyway, so shifting keeps the output arbor in place.
	var driver := travel/H.ratio(k)
	left[k].rotation.y = fmod(driver,TAU)
	right[k].rotation.y = fmod(map.city.mesh_phase(PI,driver,H.TEETH[k],64-H.TEETH[k]),TAU)
	a = -travel
	for j in line.size():
		if j: a = map.city.mesh_phase(PI if j<3 else -PI/2,a,32,32)
		line[j].rotation.y = fmod(a,TAU)
	drive_phase = a
	var n := H.count(s)
	var active := -1
	var fill := 0.
	if H.pending(s):
		var job := H.current(s)
		active = job.cell
		fill = (s.fleet.hive.leg+H.fraction(s))/(job.path.size()+1)
	for i in 18:
		comb[i].visible = i<n or i==active
		var level := maxf(.01,fill) if i==active and i>=n else 1.
		comb[i].scale.y = level
		comb[i].position.y = cell(i).y+.088+.149*level
		gleam[i].visible = H.gold(s)&(1<<i)!=0
	var p := H.DOCK
	var lift := 0.
	if H.pending(s):
		var h: Dictionary = s.fleet.hive
		var u := H.fraction(s)
		p = H.place(h.from).lerp(H.place(h.to),smoothstep(.07,.93,u))
		lift = smoothstep(0.,.30,u)*smoothstep(0.,.30,1.-u)
	bee.position = p+UP*(2.284+lift*.81)
	var span := p-H.AXLE
	var theta := atan2(span.x,span.z)
	bee.rotation.y = theta
	pivot.rotation.y = theta
	rail.position = HUB+span*.5
	rail.rotation.y = theta
	rail.scale.z = span.length()
	var height: float = HUB.y-bee.position.y-.28
	spindle.position = bee.position+UP*(.28+height*.5)
	spindle.scale.y = height
	for i in 2: wings[i].rotation.z = (1 if i else -1)*(.35+.53*sin(travel*3.))

func target(s) -> int:
	if s.Ice.active(s) or s.Stars.active(s) or H.pending(s)>=2: return 18
	if H.count(s)<18: return H.count(s)+H.pending(s)
	if H.pending(s): return 18
	return editing if editing>=0 and not H.gold(s)&(1<<editing) else 18

func socket(game,id: int) -> Vector2:
	return game.screen_point(root.global_position+H.place(id)+UP*1.86)

func cap(game,i: int) -> Vector2:
	return game.screen_point(root.global_position+cell(i)+UP*.38)

func tray(k: int) -> Rect2:
	return Rect2(815,438+61*k,397,54)

func clutch(game) -> Vector2:
	return game.screen_point(root.global_position+INLET+UP*.21)

func hit(game,p: Vector2) -> int:
	for j in 18:
		if p.distance_to(socket(game,j))<25: return j
	return -1

func add(game,id: int):
	if id<0 or id in path or editing<0 or editing>=18: return
	if H.need(editing,path)[id/6]<=0: return
	path.append(id)
	game.play_sound(game.SEAT,-11.)

func trace(game,p: Vector2):
	if held==3: add(game,hit(game,p))

func press(game,p: Vector2) -> bool:
	if not inside: return false
	held = -1
	if side:
		held = 5
		return true
	var s = game.state
	if H.ready(s) and game.north.arcade.LINK.has_point(p):
		held = 6
		return true
	for k in 3:
		if tray(k).has_point(p):
			held = k
			return true
	if H.count(s)==18 and not H.pending(s) and not s.Stars.active(s) and not s.Ice.active(s):
		for j in 18:
			if p.distance_to(cap(game,j))<21 and not H.gold(s)&(1<<j):
				editing = j
				path.clear()
				return true
	if target(s)>=18: return true
	if editing!=target(s):
		editing = target(s)
		path.clear()
	var id := hit(game,p)
	if id>=0:
		if id in path:
			path.resize(path.find(id))
		else:
			held = 3
			add(game,id)
	return true

func release(game,p: Vector2):
	var from := held
	held = -1
	var s = game.state
	if from==6:
		if game.north.arcade.LINK.has_point(p): game.north.view_arcade(game,false)
		return
	if from==5:
		game.north.view_hive(game,false)
		return
	if from in range(3) and not (H.shifting(s) and H.running(s)):
		if (clutch(game).distance_to(p)<56 or tray(from).has_point(p)) and H.shift(s,from):
			sync(game.north,s)
			game.play_sound(game.SHIFT,-6.)
			game.save()
	elif from==3 and editing==target(s) and editing in range(18):
		add(game,hit(game,p))
		if H.submit(s,editing,path):
			path.clear()
			editing = -1
			game.play_sound(game.LATCH,-4.)
			game.save()

func overlay(h) -> Array:
	var game = h.game
	var s = game.state
	var n := H.count(s)
	var orders := H.pending(s)
	var id := target(s)
	var title := "Apiary   •   %d of 18 cells"%n
	var help := "V for a side view   •   Esc for the map"
	if side: return [title,"Click the apiary or press V to return"]
	h.panel(792,113,448,550,h.PANEL,h.EDGE,20)
	h.label(816,157,"Apiary",27,h.WHITE,true)
	h.label(933,156,"%d / 18 cells   •   %d gold"%[n,H.stars(s)],18,h.GOLD,false,280)
	var info := "Trace your first route"
	if orders:
		var job := H.current(s)
		var steps: int = job.path.size()+1
		var leg: int = s.fleet.hive.leg
		info = "Cell %d   •   Leg %d of %d"%[job.cell+1,leg+1,steps]
		var v := (leg+H.fraction(s))/steps
		h.draw_rect(Rect2(817,216,392,6),h.EDGE)
		h.draw_rect(Rect2(817,216,392*v,6),h.MINT)
	elif n==18: info = "Every cell is lit"
	elif n: info = "Bee at the hive"
	h.label(810,201,info,19,h.MINT,true,406)
	var origin: Vector2 = socket(game,-1)
	if id<18:
		var left := H.need(id,path)
		h.label(817,256,("Queue cell %d" if orders else "Plan cell %d")%(id+1),19,h.WHITE,true)
		h.label(1010,256,"Gold ≤ %.1f turns"%H.PAR[id],16,h.GOLD,false,200)
		for j in 3:
			var tint: Color = game.north.garden.TINT[j].lightened(.31)
			h.label(810+j*135,291,"%s ×%d"%[s.Water.NAMES[j],left[j]],17,tint,true,135)
		for j in path.size():
			var point := socket(game,path[j])
			h.draw_line(origin,point,h.INK,6,true)
			h.draw_line(origin,point,h.GOLD,2,true)
			origin = point
		for j in 18:
			var point := socket(game,j)
			if j in path:
				h.draw_circle(point,15,h.INK)
				h.ring(point,16,h.GOLD)
				h.label(point.x-16,point.y+6,str(path.find(j)+1),16,h.WHITE,true,32)
			elif left[j/6]>0: h.ring(point,21,h.MINT)
		if held==3: game.north.arrow(h,origin,game.north.pointer)
		var hover := hit(game,game.north.pointer)
		var preview: bool = hover>=0 and hover not in path and left[hover/6]>0
		var cost := H.turns(path+[hover] if preview else path)
		var estimate := "Select flowers in any order"
		if preview: estimate = "Via this flower and home • %.2f turns"%cost
		elif path: estimate = "%.2f turns including return"%cost
		h.label(809,330,estimate,16,h.MINT if cost<=H.PAR[id] else h.CORAL,false,406)
		title = "Trace a route through the marked flowers"
		help = "Drag or tap   •   Tap a numbered flower to undo from there"
	else:
		h.label(810,275,"Next flight queued" if orders==2 else (("Arcade flight" if H.running(s) else "Final route underway") if orders else "Honeycomb complete"),21,h.GOLD,true,406)
		h.label(810,313,"Gold cells reduce flight load by 1.2% each",16,h.FAINT,false,406)
		if n==18 and not orders and not s.Stars.active(s) and not s.Ice.active(s) and H.stars(s)<18:
			title = "Tap a copper cell to retry its route"
			for j in 18:
				if not H.gold(s)&(1<<j): h.ring(cap(game,j),18,h.GOLD)
	if H.ready(s):
		h.panel(815,338,397,52,h.INK,h.GOLD,12)
		h.label(815,372,"Lantern Arcade   →",21,h.GOLD,true,397)
	else: h.label(815,379,"Flight gearing",20,h.WHITE,true)
	h.label(813,414,"Driver → bee",15,h.FAINT,false,118)
	h.label(933,414,"Load / max N·m",15,h.FAINT,false,163)
	h.label(1097,414,"Est. rpm",15,h.FAINT,false,116)
	var stalled := false
	for k in 3:
		var y := tray(k).position.y
		var f := H.forecast(s,k)
		var selected := H.gear(s)==k
		var ink: Color = h.CORAL if orders and f.z<=0. else (h.GOLD if selected else h.MINT)
		if selected: stalled = f.z<=0. and orders>0
		h.panel(815,y,397,54,h.INK,ink if selected else h.EDGE,11)
		h.label(814,y+34,"%d → %d"%[H.TEETH[k],64-H.TEETH[k]],19,ink,true,120)
		h.label(932,y+34,"%.1f / %.1f"%[f.x,f.y],17,h.WHITE,false,164)
		h.label(1097,y+34,"Parked" if not orders else ("Stall" if not f.z else "%.1f"%f.z),17,ink,false,114)
	h.label(806,644,"Auto shift engaged in the Arcade" if H.shifting(s) and H.running(s) else "Tap a pair or drag it to the clutch",15,h.FAINT,false,418)
	if held in range(3):
		h.ring(clutch(game),44,h.GOLD)
		game.north.arrow(h,tray(held).get_center(),game.north.pointer)
	if stalled:
		title = "Stalled   •   Switch to the 24 → 40 pair" if H.gear(s)!=0 else "Stalled   •   Increase drive torque"
		help = "Press X for Torque and 1 for Reduction if the load is still too high"
	return [title,help]
