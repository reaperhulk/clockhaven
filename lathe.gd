extends RefCounted
const R = preload("res://rose.gd")
const Metal = preload("res://metalwork.gd")
const INK := [Color("5fe3dd"),Color("ff8e57"),Color("b999ff"),Color("ffe08a")]
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const GOLD := Color("e6a550")
const DEEP := Color("122f43")
const ENAMEL := Color("163e4b")
const HEIGHT := 1.14
const TABLE := .76
const LINK := Rect2(808,452,406,61)
const MAP := Rect2(1136,363,128,43)
var root: Node3D
var fixed := []
var drive_phase := 0.
var sun: Node3D
var arm: Node3D
var wheels := []
var pens := []
var etch := []
var plates := []
var inset := []
var paint := {}
var paths := {}
var inside := false
var close := false
var inspect := -1
var seals := []
var held := -1
var chosen := -1
var seen := -1
var traced := 0
var tracing := -1
var oil_ring: MeshInstance3D
var hub: Node3D
var hint := ""

func origin(map,s) -> Vector3:
	return map.yard.origin()+map.bridge.end(s,12)+X*12.8

func stand(i: int) -> Vector3:
	return Vector3(-7.63 if i<3 else 7.63,1.03,3.45*((i%3)-1))

# Two vertices per sample. The shader reveals only the portion already
# traversed by the cutter. Finished plates share the same immutable paths.
func stroke(code: int) -> ArrayMesh:
	if paths.has(code): return paths[code]
	var k := code/3
	var pin := code%3
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var steps: int = R.ORBITS[k]*220
	for i in steps+1:
		var t := TAU*i/220.
		var p := R.point(k,pin,t)
		var side := UP.cross(R.point(k,pin,t+.0001)-R.point(k,pin,t-.0001)).normalized()
		for j in [-1.,1.]:
			tool.set_uv(Vector2(float(i)/steps,j))
			tool.add_vertex(p+side*.022*j)
	paths[code] = tool.commit()
	return paths[code]

func material(slot: int) -> ShaderMaterial:
	if not paint.has(slot):
		var m := ShaderMaterial.new()
		m.shader = preload("res://etching.gdshader")
		m.set_shader_parameter("ink",INK[slot%4] if slot!=8 else Color("86a9ba"))
		m.set_shader_parameter("guide",slot==8)
		paint[slot] = m
	return paint[slot]

func mark(parent,slot: int,y: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	parent.add_child(m)
	m.position.y = y
	m.material_override = material(slot)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

# A recessed enamel seal is visible when the cutting head is lifted.
# Each collection has its own petal count and finish.
func seal(i: int) -> ArrayMesh:
	var m := Metal.new(true)
	var pigment: Color = INK[i%4]
	var leaves := 5+i
	m.disk(2.02,.022,.044,ENAMEL,72,true)
	m.ring(1.94,2.03,.06,.036,GOLD,72)
	m.ring(1.77,1.8,.063,.038,GOLD,72)
	m.ring(.37,.47,.075,.06,GOLD,48)
	m.disk(.33,.08,.07,pigment,leaves*2,true)
	for j in leaves:
		var t := j*TAU/leaves
		var step := PI/leaves
		for side in [-1.,1.]:
			var start := m.radial(t,.50)
			var tip := m.radial(t,1.65)
			var edge := m.radial(t+step*.76,1.01)
			var mid := m.radial(t,1.16)
			var light: Color = GOLD if side<0 else pigment
			var high := UP*.15
			var base := UP*.05
			if side<0: edge = m.radial(t-step*.76,1.01)
			if side<0: m.quad(edge+base,start+base,mid+high,tip+base,light)
			else: m.quad(edge+base,tip+base,mid+high,start+base,light)
		m.bar(t+step,1.36,1.6,.054,.079,.06,GOLD)
		for tick in 6:
			m.bar(t+tick*step/3,2.08,2.32 if not tick else 2.18,.035,.046,.08,GOLD)
	return m.bake()

func build(map):
	var c = map.city
	root = c.group(map,Vector3.ZERO)
	var support = c.group(root,Vector3.ZERO)
	c.box(support,Vector3(-6.4,-.55,0.),Vector3(12.8,.38,1.3),"152e40")
	for side in [-1,1]:
		c.box(support,Vector3(-6.4,-.34,.61*side),Vector3(12.8,.04,.074),"f3ba65")
	for j in 4:
		var p := X*3.2*(j-3)
		fixed.append(map.wheel(root,p,32,c.COPPER if j%2==0 else c.BRASS))
		c.drum(support,p-UP*.28,.4,.20,"d5984e")
		c.drum(support,p-UP*1.01,.46,1.18,"173f4b",.68)
		c.drum(support,p-UP*1.72,.45,.24,"f0b761",.58)
	for i in 6:
		var medal := MeshInstance3D.new()
		medal.mesh = seal(i)
		medal.material_override = c.metal
		medal.position.y = TABLE
		root.add_child(medal)
		seals.append(medal)
		var p := stand(i)
		var sign_x := signf(p.x)
		c.box(support,Vector3(sign_x*6.,.43,p.z),Vector3(3.5,.22,.68),"bc8038")
		c.drum(support,p-UP*.4,1.45,.38,"234655",1.55,40)
		c.drum(support,p-UP*.179,1.54,.062,"f3b462",1.54,40)
		c.drum(support,p-UP*.10,1.47,.09,"132c43",1.47,40)
		var collar := Metal.new(true)
		collar.ring(1.32,1.37,-.043,.018,GOLD,48)
		collar.ring(.8,.84,-.043,.018,ENAMEL,48)
		for j in 24:
			collar.bar(j*PI/12,.90,1.25 if j%3==0 else 1.08,.052,-.045,.02,GOLD if j%3==0 else ENAMEL,.12)
		collar.attach(root,c.metal).position = p
		var disk = c.group(root,p)
		var rim := Metal.new(true)
		rim.disk(1.39,-.026,.052,DEEP,48,true)
		rim.ring(1.32,1.4,.03,.058,GOLD,48)
		rim.ring(.45,.49,.024,.044,GOLD,48)
		for j in 12: rim.bar(j*PI/6,.5,.57,.036,.025,.05,GOLD)
		rim.attach(disk,c.metal)
		var jewel = c.drum(disk,UP*.08,.31,.16,"61e0ed",.24,8)
		inset.append(jewel)
		for j in 4:
			var item := mark(disk,j,.013+j*.009)
			item.mesh = stroke(R.target(i*4+j))
			item.scale = Vector3(.245,1.,.245)
		plates.append(disk)
	map.Batch.bake_upright(support,c.metal)
	var bed := Metal.new(true)
	bed.shell([[4.64,.31,DEEP],[5.37,.47,GOLD],[5.61,.54,ENAMEL],[5.74,.66,GOLD],[5.74,.76,DEEP]],96)
	bed.disk(5.74,TABLE-.012,.024,DEEP,96,true)
	bed.ring(5.48,5.54,.78,.04,GOLD,96)
	bed.ring(5.67,5.76,.79,.06,GOLD,96)
	bed.ring(2.42,2.47,.78,.04,GOLD,96)
	for j in 144:
		bed.bar(j*TAU/144,5.56,5.66,.035,.78,.04,GOLD if j%3 else INK[0])
	bed.attach(root,c.metal)
	for j in 5: etch.append(mark(root,j if j<4 else 8,TABLE+.018+j*.01))
	sun = map.wheel(root,UP*HEIGHT,R.SUN,c.BRASS)
	sun.rotation.y = -PI/R.SUN
	hub = c.group(root,UP*HEIGHT)
	c.drum(hub,-UP*.22,.42,.28,"bc8052")
	var face := Metal.new(true)
	face.disk(1.8,.125,.035,ENAMEL,72,true)
	face.ring(.45,.52,.166,.046,GOLD,48)
	face.ring(1.75,1.83,.164,.044,GOLD,72)
	for i in 48:
		face.bar(i*TAU/48,1.32 if i%4==0 else 1.51,1.71,.042,.168,.036,GOLD)
	for i in 12:
		face.bar(i*PI/6,.61,1.17,.13,.166,.036,GOLD,.37)
	face.attach(hub,c.metal)
	var wick := Metal.new(true)
	wick.ring(1.20,1.265,.17,.042,INK[0],72)
	oil_ring = wick.attach(hub,c.metal)
	arm = c.group(root,UP*HEIGHT)
	c.drum(arm,UP*.29,.24,.30,"e09847")
	c.drum(arm,UP*.49,.37,.10,"61e0ed")
	for k in 4:
		var body = c.group(arm,Z*R.center(k))
		var bar = c.group(body,Vector3.ZERO)
		c.box(bar,Vector3(0,.35,-R.center(k)*.5),Vector3(.19,.12,R.center(k)),"ffbd61")
		c.box(bar,Vector3(0,.422,-R.center(k)*.5),Vector3(.085,.024,R.center(k)-.56),"126876")
		c.drum(bar,UP*.28,.14,.31,"ffbf66")
		c.drum(bar,UP*.46,.19,.05,"76f6ea")
		map.Batch.bake_upright(bar,c.metal)
		var wheel = map.wheel(body,Vector3.ZERO,R.TEETH[k],c.COPPER)
		wheels.append(wheel)
		var pen = c.group(wheel,Vector3.ZERO)
		c.drum(pen,-UP*.21,.051,.30,"ffc363")
		c.drum(pen,UP*.16,.093,.08,"75ffff")
		pens.append(pen)

func sync(map,s):
	if not R.open(s):
		if root: root.hide()
		return
	if not root: build(map)
	root.position = origin(map,s)
	root.show()
	var angle: float = map.bridge.drive_phase
	for g in fixed:
		angle = map.city.mesh_phase(PI/2,angle,32,32)
		g.rotation.y = fmod(angle,TAU)
	drive_phase = angle
	var n := R.count(s)
	if seen!=n:
		chosen = -1
		hint = ""
		seen = n
	var active := R.working(s)
	var waiting := n/4>R.mounts(s).size()
	var t := R.turn(s)
	arm.rotation.y = fmod(t,TAU)
	var code := R.target(n) if n<R.SIZE else -1
	var k := code/3 if active else chosen
	hub.visible = not close
	oil_ring.visible = active and R.cuts(s).back().oiled
	arm.visible = not close and k>=0
	sun.visible = not close
	for j in 4:
		wheels[j].get_parent().visible = j==k
	if k>=0:
		wheels[k].rotation.y = fmod(map.city.mesh_phase(0.,sun.rotation.y-t,R.SUN,R.TEETH[k]),TAU)
		pens[k].visible = active
		if active: pens[k].position = -Z*R.radius(k,code%3)
	var page := (n-1)/4 if waiting or n==R.SIZE else n/4
	if close and inspect>=0: page = inspect
	for i in 6: seals[i].visible = close and page==i
	for j in 4:
		var index := page*4+j
		etch[j].visible = index<n or (active and n==index)
		if not etch[j].visible: continue
		etch[j].mesh = stroke(R.target(index))
		etch[j].material_override = material(j+4 if n==index else j)
		if n==index: material(j+4).set_shader_parameter("progress",R.fraction(s))
	etch[4].visible = not waiting and not active and n<R.SIZE and not close
	if etch[4].visible: etch[4].mesh = stroke(code)
	for j in 6:
		plates[j].visible = j<R.mounts(s).size()
		if plates[j].visible:
			inset[j].material_override = map.city.finish_for("ffab4b" if R.mounts(s)[j]==0 else "54ebed")

func gear_box(k: int) -> Rect2:
	return Rect2(807+(k%2)*205,258+(k/2)*86,194,76)

func socket(game) -> Vector2:
	return game.screen_point(root.global_position+Z*(R.center(chosen) if chosen>=0 else 3.6)+UP*(HEIGHT+.43))

func notch(game,j: int) -> Vector2:
	return game.screen_point(root.global_position+X*((j-1)*2.65)+UP*.94+Z*1.28)

func housing(mode: int) -> Rect2:
	return Rect2(807+205*mode,445,194,92)

func jewel(game,j: int) -> Vector2:
	return game.screen_point(root.global_position+stand(j)+UP*.15)

func middle(game) -> Vector2:
	return game.screen_point(root.global_position+UP*HEIGHT)

func eye(game,n: int,i: int) -> Vector2:
	var j := n+i*(1 if n%2==0 else -1)
	return game.screen_point(root.global_position+UP*(HEIGHT+.19)+Z.rotated(UP,j*PI/2)*1.23)

func trace(game,p: Vector2):
	if held!=12 or traced>=4 or R.count(game.state)!=tracing: return
	if p.distance_to(eye(game,tracing,traced))<32:
		traced += 1
		game.play_sound(game.SEAT,-14.)

func press(game,p: Vector2) -> bool:
	if not inside: return false
	var s = game.state
	held = -1
	if game.state.Water.open(s) and not close and game.north.garden.LINK.has_point(p):
		held = 13
		return true
	if close:
		held = 14
		return true
	hint = ""
	if R.working(s) and not R.cuts(s).back().oiled and p.distance_to(eye(game,R.count(s),0))<=32:
		tracing = R.count(s)
		held = 12
		traced = 1
	for i in R.mounts(s).size():
		if p.distance_to(jewel(game,i))<50: held = i+6
	if R.count(s)/4>R.mounts(s).size():
		if p.distance_to(middle(game))<95: held = 5
	elif R.count(s)<R.SIZE and not R.working(s):
		for k in 4:
			if gear_box(k).has_point(p): held = k
		if chosen>=0 and p.distance_to(socket(game))<48: held = 4
	return true

func release(game,p: Vector2):
	var s = game.state
	trace(game,p)
	var from := held
	held = -1
	if from==13:
		if game.north.garden.LINK.has_point(p): game.north.view_garden(game,false)
		return
	if from==14:
		game.north.view_lathe(game,false)
		return
	if from<0: return
	var ok := false
	var n := R.count(s)
	if from==12:
		ok = traced==4 and R.oil(s,tracing)
	elif from<4:
		if p.distance_to(socket(game))<62:
			chosen = from
			ok = true
	elif from>=6 and from<12 and game.north.start.distance_to(p)<10:
		inspect = from-6
		game.north.view_lathe(game,true)
		return
	elif from==4 and n<R.SIZE:
		for j in 3:
			if p.distance_to(notch(game,j))>47: continue
			var goal := R.target(n)
			if chosen!=goal/3: hint = "Try %d petals in %d orbits"%[R.PETALS[goal/3],R.ORBITS[goal/3]]
			elif j!=goal%3: hint = "Set a longer throw" if j<goal%3 else "Set a shorter throw"
			elif s.brass<R.price(n): hint = "Save more brass before cutting"
			else: ok = R.start(s,chosen,j)
	else:
		for mode in 2:
			if housing(mode).has_point(p):
				ok = R.mount(s,R.mounts(s).size() if from==5 else from-6,mode)
	if ok:
		hint = ""
		game.play_sound(game.SEAT,-7.)
		game.save()

func dot(h,p: Vector2,txt: String,tint: Color):
	h.draw_circle(p,26,h.INK)
	h.ring(p,27,tint)
	h.label(p.x-34,p.y+6,txt,16,tint,true,68)

func overlay(h) -> Array:
	var game = h.game
	var s = game.state
	var n := R.count(s)
	var done := R.mounts(s).size()
	var active := R.working(s)
	var waiting := n/4>done
	var name: String = R.NAMES[mini(5,done)]
	var title := "Rose lathe   •   %d of 6 dials"%done
	var help := "Drag a finished dial to Power or Bearings to change its role"
	if close:
		var page := inspect if inspect>=0 else mini(5,done)
		return [R.NAMES[page]+"   •   Rose lathe","Press V or click to return to the lathe"]
	h.panel(784,113,456,550,h.PANEL,h.EDGE,20)
	h.label(809,157,"Rose lathe",27,h.WHITE,true)
	h.label(1022,155,"%d / 6 dials"%done,18,h.MINT,false,190)
	if done==6 or waiting:
		h.label(798,225,"Collection complete" if done==6 else name+" complete",25,h.GOLD,true,424)
		h.label(798,277,"Each dial can tune one system",18,h.WHITE,false,424)
		h.label(798,311,"Power helps turn heavy machinery",17,h.FAINT,false,424)
		h.label(798,342,"Bearings auto-oil one more cut per dial",17,h.FAINT,false,424)
		if waiting:
			title = "Drag the finished dial to Power or Bearings"
			help = "You can move it again from its stand"
			dot(h,middle(game),"Fit",h.GOLD)
		else:
			h.panel(810,366,398,57,h.INK,h.GOLD,12)
			h.label(810,403,"Conservatory   →",20,h.GOLD,true,398)
			title = "Click any dial to inspect its engraving"
	else:
		var goal := R.target(n)
		var k := goal/3
		h.label(809,198,"%s   •   Cut %d of 4"%[name,n%4+1],21,INK[n%4],true)
		h.label(809,233,"%d petals   •   %d orbits   •   %d%% throw"%[R.PETALS[k],R.ORBITS[k],roundi(R.THROW[goal%3]*100)],18,h.WHITE)
		if active:
			var f := R.fraction(s)
			var rpm: float = s.speed*s.ratio(s.drive)*s.gearing(s.couplings[4])*60./TAU
			h.label(805,299,"%d%% engraved"%floori(f*100),24,h.MINT,true,406)
			h.panel(818,320,382,11,h.INK,h.EDGE,5)
			h.draw_rect(Rect2(818,320,382*f,11),INK[n%4])
			h.label(805,372,"%.1f rpm   •   %.1f N·m at the lathe"%[rpm,R.load_at(s)],18,h.WHITE,false,406)
			title = "Cutting "+name+"   •   V to see the inlay"
			help = "Drag a dial to Power for more torque" if rpm>.01 else "Stalled   •   Switch to Torque [X] and Reduction [1]"
			if not R.cuts(s).back().oiled:
				title = "Oil the race   •   Drag through 1 → 2 → 3 → 4"
				help = "One stroke reduces the load by 54% for this cut"
				for j in 4:
					var p := eye(game,n,j)
					if j>0: h.draw_line(eye(game,n,j-1),p,h.INK,4.,true)
				for j in 4:
					var p := eye(game,n,j)
					var tint: Color = h.MINT if held==12 and j<traced else h.GOLD
					h.draw_circle(p,16,h.INK)
					h.ring(p,17,tint)
					h.label(p.x-16,p.y+6,str(j+1),16,tint,true,32)
				if held==12: game.north.arrow(h,eye(game,n,traced-1),game.north.pointer)
			else:
				h.label(806,413,"Oiled   •   54% lighter",16,h.MINT,false,406)
		else:
			for j in 4:
				var b := gear_box(j)
				var tint: Color = h.GOLD if j==chosen else h.MINT
				h.panel(b.position.x,b.position.y,194,76,h.INK,tint if j==chosen else h.EDGE,12)
				h.label(b.position.x,b.position.y+30,"%d teeth"%R.TEETH[j],19,tint,true,194)
				h.label(b.position.x,b.position.y+56,"%d petals · %d orbits"%[R.PETALS[j],R.ORBITS[j]],15,h.WHITE,false,194)
			title = "Match the petal and orbit counts   •   Drag a gear to the socket"
			help = "The dotted line shows the next cut   •   %s brass"%h.amount(R.price(n))
			dot(h,socket(game),"Pin" if chosen>=0 else "+",h.GOLD)
			if chosen>=0:
				title = "Drag the pin to set the throw and begin cutting"
				for j in 3: dot(h,notch(game,j),"%d%%"%roundi(R.THROW[j]*100.),h.MINT)
	for mode in 2:
		var x := housing(mode).position.x
		var tint: Color = h.MINT if mode else h.GOLD
		h.panel(x,445,194,92,h.INK,tint,12)
		h.label(x,477,"Bearings" if mode else "Power",20,tint,true,194)
		h.label(x,509,"−8% line drag" if mode else "+2 N·m",16,h.WHITE,false,194)
	h.label(798,586,"Motor +%d N·m   •   Drag reduced %d%%"%[2*R.bonus(s,0),8*R.bonus(s,1)],18,h.WHITE,false,424)
	h.label(798,626,"V to inspect   •   Esc for the map",16,h.FAINT,false,424)
	if held>=0 and held<12:
		var from: Vector2 = game.north.start
		game.north.arrow(h,from,game.north.pointer)
		if held>=5: title = "Release on Power or Bearings"
	return [title,hint if hint else help]
