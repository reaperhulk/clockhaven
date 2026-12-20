extends RefCounted
const E = preload("res://ember.gd")
const M = preload("res://metalwork.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const OFFSET := X*19.2
const DROP := 5.46
const RISE := .53
const THROW := .32
const FACE := 1.879
const STRIKE := FACE+THROW
var glass: ShaderMaterial
const OXIDE := Color("99412e")
const INK := Color("182438")
const SLATE := Color("244357")
const GILT := Color("ffc674")
const COPPER := Color("c26c3c")
const COOL := Color("4be6ed")
const FIRE := Color("ff8938")
const COLOR := [Color("af3723"),Color("177578"),Color("62548e"),Color("b45b21")]
const LINK := Rect2(814,521,392,48)
const UNDO := Rect2(814,532,392,42)
var root: Node3D
var inside := false
var wide := false
var held := -1
var prior := -1
var sounded := -1
var feed := []
var spine := []
var shops := []
var floors := []
var installed := []
var stock := {}
var picks := []
var notice := ""
var until := 0
var focus := -1

static func row(s) -> int:
	return mini(11,E.count(s)/5)

static func socket(i: int,j: int) -> Vector3:
	# Slightly stagger the shaft lines. A pair always spans exactly
	# three units even across bends in the street.
	var at := -Z*i*6.4
	for k in j:
		var tilt: float = [.19,-.24,.12,-.17,.23][k]+.014*sin(float(i))
		at += X.rotated(U,tilt)*3.
	return at

static func shaft(n: int) -> Vector3:
	return socket(n/5,n%5+1)+U*RISE*(n%5+1)

static func kiln(n: int) -> Vector3:
	return shaft(n)-Z*3.07

func bridge(map):
	var c = map.city
	var base = c.group(root,Vector3.ZERO)
	# The crossover is below the deepest rock, on a through axle.
	for i in 7:
		var at := X*(i-6)*3.2-U*DROP
		feed.append(map.wheel(root,at,32,c.BRASS if i%2 else c.COPPER))
		c.drum(base,at-U*.37,.18,.72,GILT)
		if i in [0,6]:
			c.drum(base,at+U*DROP*.5,.145,DROP,COPPER)
			for k in 5: c.drum(base,at+U*(.38+k),.235,.12,GILT)
	c.box(base,-OFFSET*.5-U*(DROP+.78),Vector3(20.,.26,1.32),INK)
	for side in [-1,1]:
		c.box(base,-OFFSET*.5-U*(DROP+.64)+Z*.62*side,Vector3(20.,.12,.08),GILT)
	map.Batch.bake_upright(base,c.metal)

func spire(k: int) -> Mesh:
	if stock.has(k): return stock[k]
	var m := M.new(true)
	var tint: Color = COLOR[k]
	var pane := Color(COOL if k in [1,2] else FIRE,0.)
	var sides: int = [8,12,6,10][k]
	var h: float = [1.58,1.22,2.36,1.98][k]
	m.shell([[.73,0.,INK],[.79,.12,COPPER],[.79,.22,GILT],[.68,.31,tint],
		[.65,h,SLATE],[.71,h+.1,GILT],[.69,h+.21,tint],[.44,h+.38,COPPER]],sides)
	for j in sides:
		var a := j*TAU/sides
		m.bar(a,.61,.705,.066,h*.5+.15,h-.19,GILT)
		var r := cos(PI/sides)*.665
		m.bar(a+PI/sides,r-.05,r+.035,.23,h*.5+.16,h-.47,INK)
		m.bar(a+PI/sides,r+.035,r+.048,.142,h*.5+.16,h-.55,pane)
		m.bar(a+PI/sides,r+.045,r+.067,.2,h*.5+.1,.048,COPPER)
	if k in [0,3]:
		m.shell([[.44,h+.38,SLATE],[.35,h+.76,tint],[.375,h+.81,GILT],
			[.315,h+.88,INK],[.24,h+1.34,COPPER],[.28,h+1.46,GILT]],sides)
		m.disk(.28,h+1.45,.02,pane,sides,true)
	else:
		m.shell([[.44,h+.38,tint],[.48,h+.52,GILT],[.35,h+.58,tint],
			[.11,h+.91,COPPER],[.095,h+1.14,GILT],[.01,h+1.31,COOL]],sides)
	stock[k] = m.bake()
	return stock[k]

func street(map,i: int):
	var c = map.city
	var base = c.group(root,Vector3.ZERO)
	floors.append(base)
	while spine.size()<=2*i:
		var j := spine.size()
		var at := -Z*j*3.2
		spine.append(map.wheel(root,at,32,c.COPPER if j%2 else c.BRASS))
		c.drum(base,at-U*.57,.21,1.15,COPPER)
		c.drum(base,at-U*1.3,1.04,.55,SLATE,.43,12)
		if j: c.box(base,at+Z*1.6-U*1.23,Vector3(1.5,.44,3.25),SLATE)
	c.drum(base,socket(i,0)+U*.29,.12,.61,GILT)
	for j in 5:
		var n := i*5+j
		var at := shaft(n)
		var last := socket(i,j)
		# Keep streetwork below both the branch and the main shaft.
		var y := -1.19
		var mid := (at+last)*.5
		mid.y = y
		var span = c.group(base,mid)
		span.rotation.y = atan2(at.x-last.x,at.z-last.z)
		c.box(span,Vector3.ZERO,Vector3(2.25,.46,3.12),SLATE)
		for side in [-1,1]: c.box(span,X*1.04*side+U*.26,Vector3(.09,.118,3.11),GILT)
		c.drum(base,at-U*(at.y+1.82),1.2,1.66,INK,.92,12)
		c.drum(base,at-U*(at.y+1.06),1.21,.16,COPPER,1.21,12)
		c.drum(base,at-U*(at.y+.95)*.5,.36,at.y+.95,SLATE,.18,12)
		c.drum(base,at-U*.22,.47,.13,GILT,.41,16)
		# The stationary die starts at the ram's furthest reach.
		var die := at-Z*(STRIKE+.034)
		c.box(base,die+U*1.165,Vector3(.55,.36,.068),OXIDE)
		c.box(base,die+U*.48,Vector3(.27,1.02,.06),COPPER)
		c.box(base,die-Z*.045,Vector3(.49,.15,.20),GILT)
		var foot := kiln(n)
		c.drum(base,foot-U*(foot.y+2.)*.5,.49,foot.y+2.,SLATE,.714,10)
		c.drum(base,foot-U*.11,.815,.22,COPPER,.79,12)
		c.drum(base,foot+U*.023,.79,.046,GILT,.76,12)
		c.drum(base,foot+U*.058,.692,.024,INK,.675,12)
		c.drum(base,foot+U*.083,.42,.026,COLOR[E.kind(n)],.414,12)
		c.drum(base,foot+U*.109,.25,.026,COPPER,.25,12)
		for lug in 6:
			c.drum(base,foot+U*.095+Z.rotated(U,lug*PI/3)*.555,.051,.05,GILT,.042,6)
		c.box(base,Vector3(at.x,y,at.z-1.54),Vector3(1.27,.32,3.18),INK)
		for side in [-1,1]:
			c.box(base,Vector3(at.x+.57*side,y+.17,at.z-1.54),Vector3(.085,.116,3.1),COPPER)
		for k in 3:
			c.drum(base,foot-U*(.53+k*.63),.738-k*.062,.09,GILT,.722-k*.062,12)
	map.Batch.bake_upright(base,c.metal)

func casting(map,n: int,k: int):
	var c = map.city
	var at := shaft(n)
	var prev := socket(n/5,n%5)+U*at.y
	var driver = map.wheel(root,prev,E.TEETH[k],c.COPPER)
	var output = map.wheel(root,at,60-E.TEETH[k],c.BRASS)
	var tower := MeshInstance3D.new()
	tower.mesh = spire(E.kind(n))
	if not glass:
		glass = ShaderMaterial.new()
		glass.shader = preload("res://terrace.gdshader")
		glass.set_shader_parameter("painted_batch",true)
	tower.material_override = glass
	tower.position = kiln(n)+U*.123
	root.add_child(tower)
	var axle: Node3D
	var ram: Node3D
	# One casting for the district, with separate moving joints.
	if shops:
		axle = shops[0].axle.duplicate()
		output.add_child(axle)
		ram = shops[0].ram.duplicate()
		ram.position = at+U*1.165
		root.add_child(ram)
	else:
		axle = c.group(output,Vector3.ZERO)
		c.drum(axle,U*.48,.105,1.,GILT)
		c.drum(axle,U*.94,.49,.12,INK,.51,20)
		c.drum(axle,U*1.02,.49,.054,COPPER,.46,20)
		c.drum(axle,U*1.054,.416,.01,SLATE,.416,24)
		c.drum(axle,U*1.069,.175,.02,GILT,.16,8)
		c.drum(axle,U*1.18+Z*THROW,.055,.25,GILT,.055,10)
		c.drum(axle,U*1.32+Z*THROW,.083,.052,COOL,.072,10)
		map.Batch.bake_upright(axle,c.metal)
		# The crankpin slides across a slotted crosshead. The ram moves
		# along the street normal and never rotates with the wheel.
		ram = c.group(root,at+U*1.165)
		for side in [-1,1]:
			c.box(ram,Z*.112*side,Vector3(.91,.155,.09),GILT)
			c.box(ram,X*.417*side,Vector3(.076,.154,.14),SLATE)
		c.box(ram,-Z*.94,Vector3(.14,.118,1.60),SLATE)
		c.box(ram,-Z*1.74,Vector3(.49,.27,.21),COPPER)
		c.box(ram,-Z*(FACE-.017),Vector3(.45,.22,.034),GILT)
		map.Batch.bake_upright(ram,c.metal)
	return {"a":driver,"b":output,"axle":axle,"ram":ram,"tower":tower,"teeth":E.TEETH[k],
		"angle":atan2(at.x-prev.x,at.z-prev.z),"at":at}

func rebuild(map,s):
	var f: Dictionary = s.fleet.ember
	# Installed gears idle on the common shaft until their die takes load.
	var visible_count: int = f.parts.size()
	while floors.size()<=row(s): street(map,floors.size())
	for i in floors.size(): floors[i].visible = i<=row(s)
	for j in spine.size(): spine[j].visible = j<=2*row(s)
	var common := 0
	while common<mini(visible_count,shops.size()) and installed[common]==f.parts[common]: common += 1
	while shops.size()>common:
		var old: Dictionary = shops.pop_back()
		for key in ["a","b","ram","tower"]: old[key].queue_free()
	for i in range(common,visible_count): shops.append(casting(map,i,f.parts[i]))
	# Once installed, the Orchard overview owns visibility while it
	# groups these towers. Never reshow individual meshes on each tick.
	for n in shops.size(): shops[n].tower.visible = n<=f.done
	installed = f.parts.duplicate()
	picks = E.options(installed)
	prior = f.done

func sync(map,s):
	if not E.open(s):
		if root: root.hide()
		return
	E.init(s)
	if not root:
		root = map.city.group(map,Vector3.ZERO)
		bridge(map)
	root.show()
	root.position = map.ridge.root.position+OFFSET
	var f: Dictionary = s.fleet.ember
	if f.done!=prior or installed!=f.parts: rebuild(map,s)
	var phi := float(s.Rime.angles(s)[0])
	for i in feed.size():
		if i: phi = map.city.mesh_phase(PI/2,phi,32,32)
		feed[i].rotation.y = fmod(phi,TAU)
	var branch := phi
	var theta := phi
	for j in spine.size():
		if j: theta = map.city.mesh_phase(PI,theta,32,32)
		spine[j].rotation.y = fmod(theta,TAU)
	for n in shops.size():
		var unit: Dictionary = shops[n]
		if n%5==0: phi = branch
		unit.a.rotation.y = fmod(phi,TAU)
		phi = map.city.mesh_phase(unit.angle,phi,unit.teeth,60-unit.teeth)
		unit.b.rotation.y = fmod(phi,TAU)
		unit.phase = phi
		unit.ram.position.z = unit.at.z+THROW*cos(phi)
		if n>f.done: continue
		var u := 1. if n<f.done else E.progress(s)
		unit.tower.scale.y = .002+.998*smoothstep(0.,1.,u)

func card(k: int) -> Rect2:
	return Rect2(812,241+52*k,394,45)

func target(game,n: int) -> Vector2:
	return game.screen_point(root.global_position+shaft(n)+U*.18)

func hearth(game,n: int) -> Vector2:
	return game.screen_point(root.global_position+kiln(n)+U*1.05)

func press(game,p: Vector2) -> bool:
	held = -1
	var s = game.state
	if not inside:
		if game.north.ridge.inside and not game.north.ridge.side and E.open(s) and LINK.has_point(p):
			held = 50
			return true
		return false
	if wide:
		held = 51
		return true
	for k in 5:
		if E.fits(s) and card(k).has_point(p):
			held = k
			return true
	for k in 4:
		if game.north.organ.button(k+4).has_point(p): held = 10+k
	if UNDO.has_point(p): held = 20
	if outlet_open(s) and hearth(game,E.count(s)).distance_to(p)<40:
		held = 200+E.count(s)
	elif E.ready(s) and target(game,E.count(s)).distance_to(p)<43:
		held = 100+E.count(s)
	return true

func outlet_open(s) -> bool:
	if not E.pressure(s): return false
	for id in range(E.count(s),s.fleet.ember.parts.size()):
		if E.accepts(s,id): return true
	return false

func receiver(game,p: Vector2) -> int:
	var s = game.state
	for id in range(E.count(s),s.fleet.ember.parts.size()):
		if E.accepts(s,id) and target(game,id).distance_to(p)<46.: return id
	return -1

func warn(message: String):
	notice = message
	until = Time.get_ticks_msec()+2400

func release(game,p: Vector2):
	var k := held
	held = -1
	if k==50:
		if LINK.has_point(p): game.north.view_ember(game)
		return
	if k==51:
		game.north.view_ember(game)
		return
	if k<0 or not inside: return
	var s = game.state
	var f: Dictionary = s.fleet.ember
	if k>=200:
		var to := receiver(game,p)
		if not E.divert(s,k-200,to): return
		warn("Steam engaged   •   42% less load" if to==f.done else "Steam stored   •   22%% less load on machine %d"%(to%5+1))
	elif k>=100:
		if hearth(game,k-100).distance_to(p)>46 or not E.quench(s,k-100): return
		warn("Quenched   •   38% less load")
	elif k==20:
		if not UNDO.has_point(p) or not E.refund(s): return
	elif k>=10:
		if not game.north.organ.button(k-6).has_point(p): return
		if k==13: s.Honey.allocate(s,0)
		else:
			if s.Honey.shifting(s): s.Honey.allocate(s,0)
			s.Honey.shift(s,k-10)
	else:
		var n: int = f.parts.size()
		if not E.fits(s):
			warn("All sockets booked" if n%5==0 else "Queue full   •   Let the current machine finish")
			return
		var choices := E.options(f.parts)
		if choices[k]<=0:
			warn(["Pair already fitted","Outside the required speed range","Blocks a later machine"][choices[k]+2])
			return
		if target(game,n).distance_to(p)>50:
			warn("Drag the gear pair onto the gold socket")
			return
		if not E.fit(s,k):
			warn("Wait for the Apiary to finish" if s.Honey.pending(s) else "Each pair costs 1.5M brass")
			return
		notice = ""
	game.play_sound(game.SEAT if k<5 else game.LATCH,-6.)
	game.save()

func steam_guide(h,n: int) -> String:
	var g = h.game
	var s = g.state
	var source := hearth(g,n)
	var dragging := held==200+n
	var selected := receiver(g,g.north.pointer) if dragging else -1
	if dragging:
		var end: Vector2 = g.north.pointer
		if selected>=0: end = target(g,selected)
		if source.distance_to(end)>53.: g.north.arrow(h,source.move_toward(end,40.),end,h.MINT)
	for id in range(n,s.fleet.ember.parts.size()):
		if not E.accepts(s,id): continue
		var p := target(g,id)
		h.ring(p,33,h.MINT if id==selected else h.GOLD)
		if dragging:
			var before := E.estimate(s,id,false)
			var after := E.estimate(s,id,true)
			var time := "−%.1f s"%maxf(0.,before-after) if is_finite(before) else "Start"
			if not is_finite(after): time = "Stall"
			h.panel(p.x-46,p.y-81,92,32,h.INK,h.MINT if id==selected else h.GOLD,10)
			h.label(p.x-46,p.y-59,time,16,h.WHITE,true,92)
	h.panel(source.x-41,source.y-18,82,36,h.INK,h.MINT,14)
	h.label(source.x-41,source.y+6,"Steam",17,h.MINT,true,82)
	if dragging:
		if selected==n: return "Steam now   •   42% less load for the remaining turns"
		if selected>=0: return "Store on %d   •   22%% less load   •   Estimate assumes quench at 30%%"%(selected%5+1)
		return "Gold rings show estimated seconds saved   •   Release elsewhere to cancel"
	if not E.accepts(s,n): return "Drag Steam to a queued crank   •   This machine is already charged"
	if s.fleet.ember.parts.size()==n+1: return "Drag Steam back to the gold crank to cut its load by 42%"
	return "Drag Steam to a gold crank   •   Assist now or store for a queued casting"

func overlay(h) -> Array:
	var g = h.game
	var s = g.state
	var f: Dictionary = s.fleet.ember
	var n := E.count(s)
	var i := row(s)
	var next: int = f.parts.size()
	var title := "Emberfall   •   Street %d / 12   •   %d furnaces"%[i+1,n]
	if wide: return [title,"V or tap to return to the gear train"]
	var tip := "Drag a gear pair to the gold socket   •   Each pair fits once per street"
	var free := E.fits(s)
	var can := E.ready(s)
	var cold: bool = f.cold
	for j in 5:
		var id := i*5+j
		var p := target(g,id)
		if id==n and E.active(s):
			h.draw_arc(p,47,-PI/2,TAU*E.progress(s)-PI/2,50,h.MINT if cold else h.GOLD,5,true)
			if can:
				h.ring(p,31,h.MINT)
				h.ring(hearth(g,n),30,h.GOLD)
		if id>=n:
			var tint: Color = h.GOLD if id==next and free else (h.MINT if id<next else h.FAINT)
			if id>=next:
				h.draw_circle(p,23,h.INK)
				h.ring(p,23,tint)
				h.label(p.x-23,p.y+6,str(j+1),18,tint,true,46)
			var label: String = E.MARK[E.kind(id)]
			if id<next:
				label = "%d%%"%(100*E.progress(s)) if id==n else "Queued"
			if f.get("steam",{}).has(id):
				h.ring(p,32,h.MINT)
				if id>n: label = "Charged"
			var x := p.x-52
			h.panel(x,p.y+54,104,33,h.INK,tint,10)
			h.label(x,p.y+77,label,16,tint,true,104)
	if held in range(5) and free:
		g.north.arrow(h,card(held).get_center(),g.north.pointer,h.GOLD)
	if held>=100 and n==held-100: g.north.arrow(h,target(g,n),g.north.pointer,h.MINT)
	h.panel(791,116,440,550,h.INK,h.EDGE,20)
	h.label(812,155,"Emberfall",26,h.WHITE,true)
	var info := "All twelve streets restored" if n==60 else "Casting   •   %d / %d slots in use"%[next-n,E.capacity(s)]
	var caption := "Machine           Gears              Output           State"
	if free:
		var m := E.kind(next)
		info = "%s   •   %.2f–%.2f × inlet speed"%[E.MARK[m],E.LOW[m],E.HIGH[m]]
		caption = "Teeth             Output                Best gears"
	elif n<60: tip = "Waiting for a socket   •   V for district view"
	else: tip = "All sixty furnaces lit   •   V for district view"
	h.label(812,192,info,19,h.GOLD,true)
	h.label(812,226,caption,16,h.FAINT)
	for k in 5:
		var box := card(k)
		var y := box.position.y
		if not free:
			var id := i*5+k
			var tint: Color = h.MINT if id<n else (h.GOLD if id==n else h.FAINT)
			h.panel(812,y,394,45,h.PANEL,h.GOLD if id==n else h.EDGE,10)
			h.label(824,y+28,E.MARK[E.kind(id)],16,tint,true)
			if id<next:
				var a: int = E.TEETH[f.parts[id]]
				h.label(930,y+28,"%d → %d"%[a,60-a],16,tint)
				h.label(1038,y+28,"%.2f×"%(E.relative(f.parts,id)*E.gain(f.parts[id])),16,tint)
				var status := "Running" if id<n else ("%d%%"%(E.progress(s)*100) if id==n else "Queued")
				if id>n and f.get("steam",{}).has(id):
					status = "Charged"
					tint = h.MINT
				h.label(1121,y+28,status,16,tint)
			else: h.label(930,y+28,"Open when slot clears",16,h.FAINT)
			continue
		var possible: bool = k<picks.size() and picks[k]>0
		var color: Color = h.MINT if possible else h.FAINT
		h.panel(812,y,394,45,h.PANEL,h.GOLD if k==held else (color if possible else h.EDGE),10)
		h.label(824,y+28,"%d → %d"%[E.TEETH[k],60-E.TEETH[k]],17,color,true)
		if k<picks.size() and picks[k]!=-2:
			var r := E.relative(f.parts,next)*E.gain(k)
			h.label(927,y+28,"%.2f×"%r,17,color)
			var desc := "Out of range" if picks[k]<0 else "Blocks later"
			if possible:
				var v := E.forecast(s,next,r)
				desc = "%.1f / %.1f N·m  ~%ds"%[v.x,v.y,roundi(v.z)]
			h.label(990,y+28,desc,15,color,false,212)
		else: h.label(961,y+28,"In use",16,color)
	var booking := "V to see the entire district" if n==60 else "1.5M per pair   •   %d / %d booked"%[next-n,E.capacity(s)]
	h.label(813,521,booking,16,h.FAINT)
	if next-n>1:
		h.panel(814,532,392,42,h.PANEL,h.EDGE,10)
		var charged: bool = f.get("steam",{}).has(next-1)
		h.label(814,559,"Refund last pair and vent steam" if charged else "Refund last pair",17,h.WHITE,false,392)
	elif E.active(s):
		var v: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
		h.label(814,560,"Drive   %.1f / %.1f N·m   •   %.1f rpm"%[v.x,v.y,v.z],17,h.MINT)
	elif n==60:
		h.panel(814,532,392,42,h.PANEL,h.GOLD,10)
		h.label(814,559,"Opal Orchard   [O]",17,h.GOLD,true,392)
	else: h.label(814,559,"Five pairs return to 1× speed",17,h.MINT)
	for k in 4:
		var box: Rect2 = g.north.organ.button(k+4)
		var on: bool = s.Honey.shifting(s) if k==3 else k==s.Honey.gear(s)
		var ink: Color = h.GOLD if on else h.WHITE
		h.panel(box.position.x,box.position.y,box.size.x,box.size.y,h.PANEL,ink if on else h.EDGE,11)
		h.label(box.position.x,box.position.y+29,["24 → 40","32 → 32","40 → 24","Auto"][k],16,ink,false,box.size.x)
	if can and held not in range(5): tip = "Drag the teal crank to the hot furnace to quench it"
	if n>=5 and cold and E.progress(s)<.6 and held<0:
		var source := hearth(g,n)
		h.ring(source,30,h.EDGE)
		h.draw_arc(source,30,-PI/2,TAU*clampf((E.progress(s)-.3)/.3,0.,1.)-PI/2,36,h.MINT,4,true)
		if not free: tip = "Building steam   •   At 60%, drag from the furnace to a crank"
	if outlet_open(s) and (held<0 or held==200+n):
		tip = steam_guide(h,n)
	if E.active(s) and s.Honey.forecast(s,s.Honey.gear(s)).z<=0.: tip = "Stalled   •   Select 24 → 40 and press 1"
	if n<60 and held<0 and notice and Time.get_ticks_msec()<until: tip = notice
	return [title,tip]
