extends RefCounted
const W = preload("res://irrigation.gd")
const Metal = preload("res://metalwork.gd")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const SEA := "164958"
const DEEP := "122f43"
const GOLD := "e7a34e"
const INLAY := "53ebdc"
const TINT := [Color("e85833"),Color("3ccdc0"),Color("ae7ef1")]
const LINK := Rect2(810,366,398,57)
const RAIL := .43
const PIN := .67
var root: Node3D
var fixed := []
var drive_phase := 0.
var heads := []
var rods := []
var cranks := []
var valves := []
var gates := []
var beds := []
var hubs: MultiMesh
var stems: MultiMesh
var inside := false
var side := false
var held := -1
var tapped := -1
var vents := []
var previous := -1
const OPEN = preload("res://audio/bloom.wav")
const RETURN = preload("res://audio/return.wav")
const VENT = preload("res://audio/vent.wav")

func sound(game,listening: bool):
	var now := W.total(game.state)
	if listening and inside and previous>=0 and now>previous:
		game.play_sound(OPEN,-3.)
	previous = now

func origin(map,s) -> Vector3:
	return map.lathe.origin(map,s)+X*19.2

func pivot(i: int) -> Vector3:
	return X*(i-1)*6.4

func blade(tint: Color,kind: int) -> ArrayMesh:
	# A raised central rib and two folded enamel sheets on a brass hinge.
	var m := Metal.new()
	var profile := [[0.,.045,.0],[.14,.085,.025],[.38,.123,.05],[.57,.134,.1],[.66,.028,.15]]
	if kind==0: profile[4] = [.65,.12,.145]
	if kind==2: profile[3] = [.55,.084,.16]
	for k in 4:
		for sign_x in [-1,1]:
			var a: Array = profile[k]
			var b: Array = profile[k+1]
			var p := Vector3(0,a[2]+.044,a[0])
			var q := Vector3(0,b[2]+.044,b[0])
			var u := Vector3(sign_x*a[1],a[2],a[0])
			var v := Vector3(sign_x*b[1],b[2],b[0])
			var color := Color(GOLD) if k==0 else tint.lightened(k*.055)
			var normal := UP*.025
			if sign_x<0:
				m.quad(p,q,v,u,color)
				m.quad(u-normal,v-normal,q-normal,p-normal,Color(GOLD))
				m.quad(u,v,v-normal,u-normal,Color(GOLD))
			else:
				m.quad(p,u,v,q,color)
				m.quad(q-normal,v-normal,u-normal,p-normal,Color(GOLD))
				m.quad(v,u,u-normal,v-normal,Color(GOLD))
			if k==3:
				if sign_x<0: m.quad(v,q,q-normal,v-normal,Color(GOLD))
				else: m.quad(q,v,v-normal,q-normal,Color(GOLD))
	return m.bake()

func copies(mesh: ArrayMesh, material: Material, count: int) -> MultiMesh:
	var group := MultiMeshInstance3D.new()
	var parts := MultiMesh.new()
	parts.transform_format = MultiMesh.TRANSFORM_3D
	parts.mesh = mesh
	parts.instance_count = count
	group.multimesh = parts
	group.material_override = material
	root.add_child(group)
	return parts

func cast(c):
	var hub := Metal.new()
	hub.shell([[.115,-.22,Color(GOLD)],[.26,-.02,Color(GOLD)],[.23,.012,Color(SEA)]],16)
	hub.disk(.226,.049,.074,Color(SEA),16,true)
	hub.disk(.175,.12,.068,Color(GOLD),16,true)
	hub.disk(.129,.175,.042,Color(INLAY),12,true)
	hubs = copies(hub.bake(),c.metal,18)
	var tube := Metal.new()
	tube.disk(.089,.5,1.,Color(SEA),12,true)
	for k in 6: tube.bar(k*PI/3,.084,.098,.019,.5,1.,Color(GOLD))
	stems = copies(tube.bake(),c.metal,18)

# Each row is fed from the aisle between the two ranks of pots. The
# riser occupies the narrow gap between the middle and right pots.
const RISER := .935
func distribute(c,body,i: int):
	var bed = c.group(body,pivot(i))
	var tint: Color = TINT[i]
	c.box(bed,Vector3(RISER,.397,-9.67),Vector3(.117,.114,1.86),tint)
	c.box(bed,Vector3(0,.397,-10.6),Vector3(3.74,.125,.135),tint)
	for k in [-1,0,1]:
		var x: float = 1.87*k
		for side_z in [-1,1]:
			c.box(bed,Vector3(x,.397,-10.6+side_z*.136),Vector3(.115,.113,.272),tint)
		c.drum(bed,Vector3(x,.411,-10.6),.133,.202,GOLD,.133,10)
		c.drum(bed,Vector3(x,.531,-10.6),.097,.038,DEEP,.097,8)
	for z in [-9.09,-10.08,-10.6]:
		c.drum(bed,Vector3(RISER,.413,z),.107,.203,GOLD,.107,8)

func garden(c,body,i: int):
	var count: int = [7,9,8][i]
	var leaves := copies(blade(TINT[i],i),c.metal,count*6)
	for j in 6:
		var p := pivot(i)+Vector3(1.87*(j%3-1),.31,-9.58-2.04*(j/3))
		var pot = c.group(body,p)
		c.drum(pot,UP*.06,.76,.12,GOLD,.81)
		c.drum(pot,UP*.18,.74,.12,SEA,.68)
		c.drum(pot,UP*.26,.63,.04,GOLD)
		c.drum(pot,UP*.29,.57,.02,DEEP)
		for k in 12:
			var t := k*PI/6
			c.drum(pot,Z.rotated(UP,t)*.485+UP*.318,.031,.04,GOLD,.031,6)
		beds.append({"id":beds.size(),"count":count,"petals":leaves,"value":-1.,"pos":p})

func bloom(b: Dictionary,amount: float):
	if b.value==amount: return
	b.value = amount
	var lift := .59+.74*smoothstep(0.,.82,amount)
	b.cap = b.pos+UP*lift
	hubs.set_instance_transform(b.id,Transform3D(Basis.IDENTITY,b.cap))
	stems.set_instance_transform(b.id,Transform3D(Basis.IDENTITY.scaled(Vector3(1,lift-.52,1)),b.pos+UP*.30))
	var spread := lerpf(-1.13,.15,smoothstep(.14,1.,amount))
	var count: int = b.count
	for j in count:
		var axis := Basis(UP,TAU*j/count)
		var pose := Transform3D(axis*Basis(X,spread),b.cap+axis*Z*.228)
		b.petals.set_instance_transform((b.id%6)*count+j,pose)

func foot(c,body,p: Vector3):
	c.drum(body,p-UP*.34,.59,.38,SEA,.85,12)
	c.drum(body,p-UP*.61,.64,.16,GOLD,.64,12)
	c.drum(body,p-UP*1.28,.30,1.18,DEEP,.49,12)
	c.drum(body,p-UP*1.92,.40,.10,GOLD)
	c.drum(body,p-UP*2.22,.025,.5,INLAY,.30,10)
	for j in 6:
		var rib = c.group(body,p)
		rib.rotation.y = j*PI/3
		c.box(rib,Vector3(0,-1.24,.43),Vector3(.067,1.08,.073),GOLD)

func pump(c,body,i: int):
	var p := pivot(i)
	var tray = c.group(body,p)
	c.box(tray,Vector3(0,-.48,-5.3),Vector3(.83,.44,10.5),DEEP)
	c.box(tray,Vector3(0,-.21,-5.3),Vector3(.61,.1,10.5),GOLD)
	for edge in [-1,1]:
		c.box(tray,Vector3(1.34*edge,-.39,-5.9),Vector3(.18,.38,8.1),SEA)
		for k in 12:
			c.box(tray,Vector3(1.47*edge,-.095,-2.1-.53*k),Vector3(.13,.49,.12),GOLD)
	c.box(tray,Vector3(0,-.07,-4.99),Vector3(3.13,.32,6.6),SEA)
	for sign_x in [-1,1]:
		c.box(tray,Vector3(sign_x*1.50,.135,-5.),Vector3(.093,.09,6.6),GOLD)
		c.box(tray,Vector3(sign_x*1.23,.29,-2.84),Vector3(.13,.16,2.43),GOLD)
	var vent = c.group(root,p+Vector3(1.22,1.,-7.75))
	c.box(tray,Vector3(1.22,.58,-7.75),Vector3(.11,.94,.11),GOLD)
	c.drum(vent,Vector3.ZERO,.235,.075,DEEP)
	c.box(vent,Vector3(0,.07,0),Vector3(.62,.07,.097),INLAY)
	vents.append(vent)
	var crank = c.group(root,p)
	c.box(crank,Vector3(0,.325,-.46),Vector3(.23,.129,1.18),GOLD)
	c.drum(crank,UP*.24,.18,.12,SEA)
	c.drum(crank,-Z*W.RADIUS+UP*.599,.102,.466,GOLD)
	c.drum(crank,-Z*W.RADIUS+UP*.88,.156,.096,INLAY)
	var rod = c.group(root,p)
	c.box(rod,Vector3.ZERO,Vector3(.174,.12,W.ROD),GOLD)
	c.box(rod,UP*.072,Vector3(.077,.024,W.ROD-.32),SEA)
	for k in [-1,1]: c.drum(rod,Z*(k*W.ROD*.5),.19,.15,SEA)
	var head = c.group(root,p)
	c.box(head,Vector3.ZERO,Vector3(2.47,.182,.24),GOLD)
	c.drum(head,UP*.225,.097,.45,GOLD)
	c.drum(head,UP*.45,.14,.054,INLAY)
	for j in 3:
		var a := X*(j-1)*.76
		c.box(head,a-Z*1.39,Vector3(.106,.118,2.56),GOLD)
		c.box(head,a-Z*2.7,Vector3(.36,.165,.14),INLAY)
		for sign_x in [-1,1]:
			c.box(tray,a+Vector3(sign_x*.242,RAIL,-5.40),Vector3(.079,.36,2.34),GOLD)
		c.box(tray,a+Vector3(0,.26,-5.40),Vector3(.39,.105,2.34),DEEP)
		c.box(tray,a+Vector3(0,.42,-6.61),Vector3(.61,.33,.12),GOLD)
		# The collector is downstream of the swept piston envelope.
		c.box(tray,a+Vector3(0,.407,-6.785),Vector3(.111,.124,.32),SEA)
		c.drum(tray,a+Vector3(0,.631,-6.61),.166,.092,DEEP,.166,10)
		var light = c.drum(root,p+a+Vector3(0,.704,-6.61),.124,.054,INLAY)
		valves.append(light)
	for piece in [head,crank,rod]: preload("res://batch.gd").bake_upright(piece,c.metal)
	heads.append(head)
	cranks.append(crank)
	rods.append(rod)
	for j in 3:
		var point := p+Vector3(0,.51,-7.23-j*.42)
		var joint = c.drum(root,point,.173,.27,INLAY)
		gates.append(joint)
		c.drum(body,point-UP*.19,.205,.105,GOLD)
	c.box(tray,Vector3(0,.391,-6.94),Vector3(1.63,.135,.142),GOLD)
	c.box(tray,Vector3(0,.25,-7.53),Vector3(.18,.1,1.35),GOLD)
	c.drum(tray,Vector3(0,.306,-6.94),.129,.25,SEA,.129,10)

func build(map):
	var c = map.city
	root = c.group(map,Vector3.ZERO)
	cast(c)
	var body = c.group(root,Vector3.ZERO)
	c.box(body,Vector3(-9.6,-.51,0),Vector3(32.,.29,1.36),DEEP)
	for edge in [-1,1]: c.box(body,Vector3(-9.6,-.33,edge*.66),Vector3(32.,.07,.086),GOLD)
	for j in 8:
		var point := X*3.2*(j-5)
		fixed.append(map.wheel(root,point,32,c.BRASS if j%2 else c.COPPER))
		c.drum(body,point-UP*.265,.36,.197,GOLD)
		c.drum(body,point-UP*.98,.46,.66,SEA,.62)
		c.drum(body,point-UP*1.39,.55,.16,GOLD)
	for j in 3:
		var p := pivot(j)
		for x in [-1.9,1.9]:
			foot(c,body,p+Vector3(x,0,-10.61))
			for z in [-8.9,-12.33]:
				var lantern := p+Vector3(x*1.41,.32,z)
				c.drum(body,lantern+UP*.17,.09,.34,GOLD,.13,8)
				c.drum(body,lantern+UP*.52,.10,.36,INLAY,.10,8)
				c.drum(body,lantern+UP*.80,.16,.2,GOLD,.012,8)
		c.box(body,p+Vector3(0,-.01,-10.61),Vector3(5.84,.43,4.23),DEEP)
		c.box(body,p+Vector3(0,.26,-10.61),Vector3(5.66,.10,4.14),SEA)
		for edge in [-1,1]:
			c.box(body,p+Vector3(2.87*edge,.24,-10.61),Vector3(.084,.14,4.23),GOLD)
			c.box(body,p+Vector3(0,.24,-10.61+2.08*edge),Vector3(5.66,.14,.09),GOLD)
		var pipe_z := -7.23-j*.42
		c.box(body,Vector3(0,.39,pipe_z),Vector3(15.,.11,.14),TINT[j])
		distribute(c,body,j)
		var outlet := Vector3(p.x+RISER,.603,pipe_z)
		c.box(body,outlet,Vector3(.17,.42,.16),GOLD)
		c.box(body,outlet-Z*(8.71+pipe_z)*.5+UP*.15,Vector3(.14,.11,8.71+pipe_z),TINT[j])
		c.box(body,Vector3(outlet.x,.55,-8.74),Vector3(.16,.47,.16),GOLD)
		garden(c,body,j)
		pump(c,body,j)
	map.Batch.bake_upright(body,c.metal)

func sync(map,s):
	if not W.open(s):
		if root: root.hide()
		return
	if not root: build(map)
	root.position = origin(map,s)
	root.show()
	var a: float = map.lathe.drive_phase
	for g in fixed:
		a = map.city.mesh_phase(PI/2,a,32,32)
		g.rotation.y = fmod(a,TAU)
	drive_phase = a
	var w: Dictionary = s.fleet.get("water",{})
	for i in 3:
		var t := W.phase(s.shafts[4],i)
		var h := W.height(t)
		var p := pivot(i)
		var pin := -Z.rotated(UP,fmod(t,TAU))*W.RADIUS
		cranks[i].rotation.y = fmod(t,TAU)
		rods[i].position = p+UP*PIN+(pin-Z*h)*.5
		rods[i].rotation.y = atan2(pin.x,h+pin.z)
		heads[i].position = p+UP*RAIL-Z*h
		vents[i].rotation.y = PI*.5 if w and w.vented & (1<<i) else 0.
		for j in 3:
			valves[i*3+j].visible = not w.is_empty() and w.dest[i]>=0 and j<w.bores[i]
			gates[i*3+j].visible = not w.is_empty() and w.dest[i]==j
		var n: int = 0 if not w else w.beds[i]
		var part: float = W.level(w,i,s.shafts[4])/W.NEED[i][n] if w and n<6 else 0.
		for j in 6:
			bloom(beds[6*i+j],1. if j<n else (part if n==j else 0.))

func intake(game,i: int) -> Vector2:
	return game.screen_point(root.global_position+pivot(i)+Z*1.78)

func receiver(game,j: int) -> Vector2:
	return game.screen_point(root.global_position+pivot(j)-Z*8.21+UP*.39)

func bore(i: int,v: int) -> Rect2:
	return Rect2(815+v*56,255+i*116,50,42)

func dial(i: int) -> Rect2:
	return Rect2(1050+(i/3)*83,255+(i%3)*116,79,42)

func cup(game,id: int) -> Vector2:
	return game.screen_point(root.to_global(beds[id].cap+UP*.26))

func handle(game,j: int) -> Vector2:
	return receiver(game,j)+Vector2(65,52)

func stop(game,j: int) -> Vector2:
	return handle(game,j)+Vector2(0,98)

func branch(game,j: int) -> Vector2:
	return receiver(game,j)+Vector2(-18,62)

const LATCH := 70
var latch_bed := -1
var latch_count := 0
var latch_from := 0

func lever(game,i: int) -> Vector2:
	return game.screen_point(root.to_global(pivot(i)+UP*.62-Z*4.85))

func setting(w: Dictionary,i: int,choice: Vector3) -> int:
	if choice.z>0. and int(choice.x)==i: return int(choice.y)
	return W.temporary(w,i)

func valid_latch(game,i: int,p: Vector2) -> bool:
	var w: Dictionary = game.state.fleet.water
	if lever(game,i).distance_to(p)>=32. or w.dest[i]!=latch_bed: return false
	if w.beds[latch_bed]!=tapped or w.bores[i]!=latch_from: return false
	return latch_count<latch_from or W.improves(game.state,i,latch_count)

func press(game,p: Vector2) -> bool:
	if not inside: return false
	held = -1
	if side:
		held = 30
		return true
	if game.state.Honey.open(game.state) and game.north.hive.LINK.has_point(p):
		held = 60
		return true
	for id in 18:
		if W.captured(game.state,id)>0 and cup(game,id).distance_to(p)<24:
			held = 40+id
			return true
	for i in 3:
		if W.can_bleed(game.state,i) and handle(game,i).distance_to(p)<31:
			held = 31+i
			tapped = game.state.fleet.water.beds[i]
			return true
		if lever(game,i).distance_to(p)<32. and game.state.fleet.has("water"):
			var w: Dictionary = game.state.fleet.water
			latch_count = setting(w,i,W.suggest(game.state))
			if latch_count:
				latch_bed = w.dest[i]
				tapped = w.beds[latch_bed]
				latch_from = w.bores[i]
				held = LATCH+i
				return true
		if intake(game,i).distance_to(p)<43: held = i
		for v in 4:
			if bore(i,v).has_point(p): held = 3+i*4+v
	for k in 6:
		if dial(k).has_point(p): held = 15+k
	return true

func over_bed(game,p: Vector2,j: int) -> bool:
	var d := p-receiver(game,j)
	return absf(d.x)<=90 and d.y>=-158 and d.y<=38

func release(game,p: Vector2):
	var from := held
	held = -1
	if from<0: return
	if from==60:
		if game.north.hive.LINK.has_point(p): game.north.view_hive(game,false)
		return
	if from==30:
		game.north.view_garden(game,false)
		return
	var s = game.state
	W.init(s)
	var w: Dictionary = s.fleet.water
	var ok := false
	if from>=LATCH:
		var i := from-LATCH
		if valid_latch(game,i,p) and W.latch(s,i,latch_count,latch_bed,tapped):
			game.play_sound(game.LATCH,-7.)
			game.save()
		return
	if from>=40:
		for j in 3:
			var gap := p-branch(game,j)
			if absf(gap.x)<62 and absf(gap.y)<23:
				ok = W.transfer(s,from-40,j,W.overflow(s,from-40,j)>0.)
				break
			if over_bed(game,p,j):
				ok = W.transfer(s,from-40,j)
	elif from>=31:
		var j := from-31
		if stop(game,j).distance_to(p)<41: ok = W.bleed(s,j,tapped)
	elif from<3:
		var normal: int = W.normal_bore(w,from)
		for j in 3:
			if over_bed(game,p,j):
				ok = W.route(s,from,j,normal)
		if intake(game,from).distance_to(p)<35:
			ok = W.route(s,from,from if w.dest[from]<0 else -1,normal)
	elif from<15:
		var i := (from-3)/4
		for v in 4:
			if bore(i,v).has_point(p):
				var j: int = w.dest[i] if w.dest[i]>=0 else i
				var normal: int = W.normal_bore(w,i)
				ok = W.route(s,i,j if v else -1,v if v else normal)
	elif dial(from-15).has_point(p):
		var i := from-15
		ok = s.Rose.mount(s,i,1-s.fleet.mounts[i])
	if ok:
		game.play_sound(RETURN if from>=40 else (VENT if from>=31 else game.SEAT),-5.)
		game.save()

func overlay(h) -> Array:
	var game = h.game
	var s = game.state
	var total := W.total(s)
	var title := "Conservatory   •   %d / 18 flowers"%total
	if side: return [title,"Click the garden or press V to return to the pumps"]
	var w: Dictionary = s.fleet.get("water",{})
	var load: float = s.North.cam_load(s)
	var forecast: Vector2 = s.North.forecast(s,s.couplings[4])
	var stall := load>=forecast.x
	var boost := W.suggest(s)
	var power := W.power_dial(s)
	var pair := W.spare(s)
	if pair.x>=0 and held==-1:
		var src := intake(game,pair.x)
		var dst := receiver(game,pair.y)
		game.north.arrow(h,src.move_toward(dst,24.),dst.move_toward(src,32.),h.MINT,false)
	# Draw both paths under the destination labels so their text and
	# levels stay readable as the pointer crosses them.
	if held in range(40,58):
		var id := held-40
		var source := cup(game,id)
		var aim: Vector2 = game.north.pointer
		for j in 3:
			var gate := branch(game,j)
			var gap := aim-gate
			if absf(gap.x)<62 and absf(gap.y)<23:
				aim = gate.move_toward(source,36.)
			if W.overflow(s,id,j)>0.:
				var other := 3-j-id/6
				game.north.arrow(h,gate,receiver(game,other)+Vector2.DOWN*24,h.MINT,false)
		if aim.distance_to(source)>14: game.north.arrow(h,source,aim,h.GOLD)
	var help := "Drag a numbered pump to a flower bed   •   Use 1–3 cylinders"
	h.panel(784,113,456,550,h.PANEL,h.EDGE,20)
	h.label(809,156,"Conservatory",26,h.WHITE,true)
	h.label(1076,154,"%d / 18 open"%total,16,h.MINT,false,138)
	h.label(794,193,"%.1f / %.1f N·m   •   %.1f rpm"%[load,forecast.x,forecast.y],18,h.CORAL if stall else h.MINT,false,430)
	for i in 3:
		var n: int = w.beds[i] if w else 0
		var dest: int = w.dest[i] if w else -1
		var v: int = w.bores[i] if w else 1
		var wet := W.level(w,i,s.shafts[4]) if w else 0.
		var p := intake(game,i)
		var q := receiver(game,i)
		var tint: Color = h.GOLD if dest<0 else TINT[dest].lightened(.24)
		var color: Color = TINT[i].lightened(.28)
		h.panel(p.x-65,p.y-19,130,38,h.INK,tint,13)
		h.label(p.x-65,p.y+6,"Pump %d"%(i+1),17,tint,true,130)
		h.panel(q.x-84,q.y-22,168,44,h.INK,color,13)
		h.label(q.x-84,q.y+3,"%s   %d/6"%[W.NAMES[i],n],18,color,true,168)
		if n<6:
			h.draw_rect(Rect2(q.x-69,q.y+11,138,4),h.EDGE)
			h.draw_rect(Rect2(q.x-69,q.y+11,138.*wet/W.NEED[i][n],4),color)
			if held in range(40,58) and (held-40)/6!=i:
				var amount := W.captured(s,held-40)
				var need := W.room(s,i)
				var pct: float = 138./W.NEED[i][n]
				h.draw_rect(Rect2(q.x-69+wet*pct,q.y+11,minf(need,amount)*pct,4),h.MINT)
				var excess := W.overflow(s,held-40,i)
				var end := branch(game,i)
				var label := "+%.1f water"%minf(need,amount)
				if excess>0.:
					label = "Split   +%.1f"%excess
				elif amount-need>=.1: label = "Spill %.1f"%(amount-need)
				elif need<=amount: label = "Opens now"
				var d: Vector2 = game.north.pointer-end
				var on := absf(d.x)<62 and absf(d.y)<23
				h.panel(end.x-62,end.y-21,124,42,h.PANEL if on else h.INK,h.MINT if on else (h.GOLD if excess>0. else h.EDGE),12)
				h.label(end.x-62,end.y+6,label,16,h.GOLD if excess>0. else h.MINT,true,124)
		if w and dest>=0:
			var choice := setting(w,i,boost)
			if held==LATCH+i and w.beds[dest]==tapped and latch_bed==dest: choice = latch_count
			if choice>0:
				var pos := lever(game,i)
				var ink: Color = h.MINT if choice>v else h.GOLD
				h.panel(pos.x-34,pos.y-21,68,42,h.INK,ink,16)
				h.label(pos.x-34,pos.y+6,"%d → %d"%[v,choice],17,ink,true,68)
		var y := 239+i*116
		h.label(816,y,"Pump %d   •   %s"%[i+1,"Idle" if dest<0 else W.NAMES[dest]],19,tint,true)
		var force := W.cost(s,i)
		if dest>=0: h.label(1010,y,"%.1f N·m  •  %.0f/min"%[force,forecast.y*v],15,h.WHITE,false,198)
		for k in 4:
			var b := bore(i,k)
			var selected := k==v if dest>=0 else k==0
			var latched := k==v and w and W.temporary(w,i)>0
			var ink: Color = h.MINT if latched else (tint if selected else h.FAINT)
			h.panel(b.position.x,b.position.y,50,42,h.PANEL.lightened(.1) if selected else h.INK,ink if selected or latched else h.EDGE,10)
			if latched:
				var mark := b.position+Vector2(25,45)
				h.draw_colored_polygon(PackedVector2Array([mark,mark+Vector2(-6,7),mark+Vector2(6,7)]),h.MINT)
			h.label(b.position.x,b.position.y+27,str(k) if k else "Off",16,ink,true,50)
		for j in [i,i+3]:
			var b := dial(j)
			var setting: int = s.fleet.mounts[j]
			var ink: Color = h.GOLD if not setting else h.MINT
			if j==power: ink = h.GOLD
			h.panel(b.position.x,b.position.y,79,42,h.INK,ink,10)
			h.label(b.position.x,b.position.y+27,("Auto" if j<3 else "Eco") if setting else "+2 Nm",15,ink,true,79)
	if total==18:
		h.panel(814,562,397,69,h.INK,h.GOLD,14)
		h.label(814,605,"Apiary   →",22,h.GOLD,true,397)
	else:
		h.label(797,575,"Left dial   •   Power or automatic watering",16,h.WHITE,false,430)
		h.label(797,601,"Right dial   •   Power or 25% less load",16,h.WHITE,false,430)
		if pair.x>=0:
			h.label(797,635,"Drag pump %d to %s   •   %.0f water/min total"%[pair.x+1,W.NAMES[pair.y],W.tandem(s,pair.x,pair.y).z],16,h.MINT,true,430)
		elif boost.z>0.:
			h.label(797,635,"Tap pump %d latch   •   %d cylinders   •   ~%.0f/min"%[int(boost.x)+1,int(boost.y),boost.z],16,h.MINT,true,430)
		elif power>=0:
			h.label(797,635,"Last buds   •   Switch pump %d from Auto to +2 N·m"%(power+1),16,h.GOLD,true,430)
		else:
			h.label(797,635,"V for a side view   •   F1 for controls",15,h.FAINT,false,430)
	var release := false
	for i in 3:
		if not W.can_bleed(s,i): continue
		release = true
		var start := handle(game,i)
		var end := stop(game,i)
		h.draw_line(start,end,h.INK,9,true)
		h.draw_line(start,end,h.GOLD,3,true)
		h.draw_circle(end,11,h.INK)
		h.ring(end,11,h.MINT)
		var pos := start
		if held==31+i: pos.y = clampf(game.north.pointer.y,start.y,end.y)
		h.draw_circle(pos,18,h.INK)
		h.ring(pos,18,h.GOLD)
		h.label(pos.x-18,pos.y+6,"↓",20,h.GOLD,true,36)
	var ready := false
	var reserve := -1
	if total<18:
		for id in 18:
			if W.captured(s,id)<=0: continue
			if w.beds[(id/6+1)%3]==6 and w.beds[(id/6+2)%3]==6: continue
			ready = true
			if w.beds.count(6)==2:
				var bed: int = w.beds.find_custom(func(n): return n<6)
				if W.save_cup(s,id,bed): reserve = bed
			var point := cup(game,id)
			h.draw_circle(point,10,h.INK)
			h.ring(point,10,h.MINT)
			h.draw_circle(point,5,h.MINT)
	if held>=LATCH:
		var pump := held-LATCH
		if valid_latch(game,pump,game.north.pointer):
			var next := W.preview(s,pump,latch_count)
			var current := W.preview(s,pump,latch_from)
			title = "Total %.0f → %.0f water/min   •   %.1f / %.1f N·m"%[current.z,next.z,next.x,next.y]
			help = "Release for this bud only   •   Slide away to cancel" if latch_count>latch_from else "Release to restore the original cylinders"
		else: help = "Release to cancel"
	elif held>=40 and held<60:
		var amount := W.captured(s,held-40)
		title = "Return %.1f water to another bed"%amount
		help = "Release on another colour to fill its bud"
		for i in 3:
			if W.save_cup(s,held-40,i):
				title = "Using now spills %.1f of %.1f water"%[amount-W.room(s,i),amount]
				help = "Release away from the beds to save this cup for the next bud"
				break
			if W.overflow(s,held-40,i)>0.:
				help = "Drop on Split to send extra water along the teal arrow"
				break
	elif held in range(31,34):
		title = "Bleed the "+W.NAMES[held-31]+" line"
		var saved := 0.
		for k in 3:
			if w.dest[k]==held-31: saved += W.cost(s,k)*.54
		help = "Pull to the teal stop   •   %.1f → %.1f N·m on the drive"%[load,load-saved]
	elif held in range(3):
		var src := intake(game,held)
		var aim: Vector2 = game.north.pointer
		if src.distance_to(aim)>55.: game.north.arrow(h,src.move_toward(aim,24.),aim.move_toward(src,24.))
		title = "Release over a bed to route pump %d"%(held+1)
		help = "Two pumps can share a bed   •   Tap the pump to close its valve"
		for j in 3:
			if not over_bed(game,game.north.pointer,j): continue
			var next := W.tandem(s,held,j)
			if next.x<=0.: continue
			var pump: int = w.dest.find(j)
			var current := W.preview(s,pump,w.bores[pump])
			title = "Total %.0f → %.0f water/min   •   %.1f / %.1f N·m"%[current.z,next.z,next.x,next.y]
			help = "Release to help water "+W.NAMES[j] if next.z>current.z else "Extra load slows the drive   •   Slide away to cancel"
	elif total==18:
		title = "All eighteen flowers are open"
		help = "V to see the garden from the side"
	elif stall and load>0:
		title = "Overloaded   •   Close a valve or choose fewer cylinders"
		help = "Switch to Torque [X] and Reduction [1] for heavy loads"
	elif release: help = "Pull a gold valve down to ease back pressure until the flower opens"
	elif reserve>=0: help = "Save the drop for the next %s bud to avoid spilling water"%W.NAMES[reserve]
	elif pair.x>=0: help = "Share a bed between pumps for more water per minute"
	elif ready: help = "Drag a teal drop to another bed to reuse its water"
	elif load>0: help = "Auto waters the next flower   •   Eco cuts the pump load"
	return [title,help]
