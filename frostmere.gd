extends RefCounted
const F = preload("res://thaw.gd")
const M = preload("res://metalwork.gd")
const UP := Vector3.UP
const Z := Vector3.BACK
const X := Vector3.RIGHT
const ORIGIN := Vector3(-6,1.42,-12.8)
const LINK := Rect2(802,407,418,88)
const GOLD := Color("e6ac58")
const NAVY := Color("102c3c")
const COPPER := Color("ae4f2a")
const MINT := Color("57e2df")
const STEAM := Color("ffad68")
const PAINT := [Color("ff7037"),Color("11aba3"),Color("9266db")]
var root: Node3D
var chain := []
var wheels := []
var works := []
var finish := ShaderMaterial.new()
var inside := false
var side := false
var path := []
var held := -1
var cutting := -1
var source := -1
const FEED := ["Kiln   •   −14% route turns","Mill   •   −18% route load","Baths   •   Automatic splits"]
const BENEFIT := ["Kiln   •   −3.6% turns across the valley","Mill   •   −3.2% heating load across the valley","Baths   •   Splits remove 2.5% more ice"]
var yard := preload("res://lockyard.gd").new()

func site(i: int) -> Vector3:
	var xy := F.address(i)
	return (X*xy.x-Z*xy.y)*3.2

func casing(m,kind: int,y: float,tint: Color):
	m.shell([[.23,.45,GOLD],[.77,.45,COPPER],[.93,.58,GOLD],[.93,.66,NAVY],
		[.76,.73,tint],[.65,.8,tint],[.65,y-.2,NAVY],[.80,y-.10,NAVY],
		[.80,y-.03,GOLD],[.72,y,NAVY],[.18,y,NAVY],[.18,.45,NAVY]],12)
	for j in 12:
		var a := TAU*j/12.
		m.bar(a,.61,.688,.26,(y+.59)*.5,y-.96,COPPER if kind==0 else tint.darkened(.40))
		m.bar(a,.64,.7,.18,(y+.59)*.5,y-1.02,NAVY)
		m.bar(a,.665,.717,.124,(y+.59)*.5,y-1.13,Color("ffda78") if j%3!=kind else tint)
		m.bar(a,.69,.722,.145,(y+.59)*.5,.041,NAVY)
		m.bar(a+.26,.62,.698,.052,(y+.58)*.5,y-.89,GOLD)
	m.ring(.155,.232,.35,.33,GOLD,18)
	m.ring(.61,.69,.805,.053,GOLD,24)
	m.ring(.63,.72,y-.21,.07,COPPER,24)
	if kind==0:
		m.shell([[.77,y,GOLD],[.66,y+.14,COPPER],[.44,y+.30,NAVY],[.4,y+.31,GOLD],[.19,y+.31,NAVY]],24)
	elif kind==2:
		m.shell([[.79,y,GOLD],[.84,y+.07,tint],[.57,y+.28,tint],[.30,y+.34,GOLD],[.19,y+.34,NAVY]],16)

func crown(m,kind: int,tint: Color):
	m.shell([[.04,-.095,GOLD],[.3,-.095,NAVY],[.33,.035,GOLD],[.28,.1,NAVY],[.17,.17,tint],[.09,.32,GOLD],[0.,.39,GOLD]],16)
	if kind==0:
		for j in 6:
			var a := TAU*j/6.
			m.bar(a,.23,.74,.14,0.,.07,COPPER,.19)
			m.bar(a,.33,.8,.067,.035,.048,GOLD,.19)
		m.ring(.71,.78,.0,.082,GOLD,30)
		m.ring(.74,.765,.046,.018,tint,30)
	elif kind==1:
		for j in 8:
			var a := TAU*j/8.
			m.bar(a,.22,.95,.071,.02,.084,GOLD)
			m.bar(a,.44,.88,.22,.045,.077,tint,.116)
			m.bar(a,.75,.89,.221,.089,.015,MINT)
	else:
		for j in 3:
			var a := TAU*j/3.
			m.bar(a,.18,.75,.087,0.,.069,GOLD)
			m.bar(a,.53,.76,.18,.04,.11,tint)
			m.bar(a,.59,.68,.098,.115,.06,Color("ffe5b6"))
		m.ring(.63,.67,-.04,.057,GOLD,36)
		m.ring(.49,.512,.024,.045,GOLD,36)

func tower(c,i: int):
	var p := site(i)
	var kind: int = F.TYPES[i]
	var tint: Color = PAINT[kind]
	var y: float = 1.45+.19*((i*7+F.BANK[i]/7)%5)+.09*F.thickness(i)+(.42 if kind==0 else 0.)
	var spindle: float = y+[.49,.18,.52][kind]
	var metal := M.new()
	casing(metal,kind,y,tint)
	var house = metal.attach(root,finish)
	house.position = p
	var rotor := M.new()
	crown(rotor,kind,tint)
	rotor.ring(0.,.122,(.12-spindle)*.5,spindle-.12,GOLD,12)
	var joint = rotor.attach(root,finish)
	joint.position = p+UP*spindle
	var ice = c.group(root,p+UP*.52)
	for j in 7:
		var a := j*TAU/7.+i
		var v := Vector3(sin(a),0.,cos(a))
		var h := y*(.43+.21*((j*3+i)%5))
		var gem := M.new()
		var blue := Color("469ebd") if j%2 else Color("7ddaea")
		gem.shell([[.06,0.,NAVY],[.246,.05,blue],[.232,h*.28,Color("367ea5")],
			[.185,h*.68,blue],[.15,h*.74,Color("defeff")],[0.,h,Color("99efff")]],5)
		for vtx in gem.vertices.size():
			var p0: Vector3 = gem.vertices[vtx]
			p0.z += .24*pow(p0.y/h,2.)
			gem.vertices[vtx] = p0
		var part = gem.attach(ice,c.metal)
		part.position = v*1.18
		part.rotation.y = a
	preload("res://batch.gd").bake_upright(ice,c.metal)
	works.append({"joint":joint,"house":house,"ice":ice,"amount":-1.,"top":spindle})


func shelf(c):
	# Waterline below the bronze bearing beds. The lower two courses
	# taper separately so the ice has a rugged silhouette from the side.
	var coast := M.new()
	var core := Vector3(0.,-1.35,-8.)
	var profiles := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 316
	for i in 96:
		var a := TAU*(i+rng.randf_range(-.25,.25))/96.
		var ray := Vector3(12.9*sin(a),0.,10.92*cos(a))
		var r := rng.randf_range(.97,1.053)+.04*sin(7.*a)
		profiles.append([core+ray*r,core+ray*(r+.024)-UP*.26,
			core+ray*r*rng.randf_range(.86,1.)-UP*rng.randf_range(1.,1.9),
			core+ray*r*.71-UP*rng.randf_range(2.4,4.2)])
	for i in profiles.size():
		var p: Array = profiles[i-1]
		var q: Array = profiles[i]
		coast.quad(core,q[0],p[0],core,Color("35768a").darkened(rng.randf_range(.0,.14)))
		for k in 3:
			var blue: Color = [Color("cafbff"),Color("57bad1"),Color("266285")][k]
			coast.quad(p[k],q[k],q[k+1],p[k+1],blue.darkened(rng.randf_range(0.,.24)))
	var glaze := ShaderMaterial.new()
	glaze.shader = preload("res://glacier.gdshader")
	coast.attach(root,glaze)

func build(map):
	var c = map.city
	root = c.group(map,Vector3.ZERO)
	shelf(c)
	finish.shader = preload("res://restoring.gdshader")
	finish.set_shader_parameter("use_mesh_color",true)
	finish.set_shader_parameter("starting_warmth",.08)
	var base = c.group(root,Vector3.ZERO)
	c.box(base,Z*6.4-UP*.92,Vector3(.81,.23,12.8),"154964")
	for j in 3:
		var q := Z*(9.6-3.2*j)
		chain.append(map.wheel(root,q,32,c.BRASS if j%2 else c.COPPER))
		c.drum(base,q-UP*.47,.225,.66,"eaa541")
	for i in F.SIZE:
		var p := site(i)
		var xy := F.address(i)
		wheels.append(map.wheel(root,p,32,c.BRASS if (xy.x+xy.y)%2 else c.COPPER))
		c.drum(base,p-UP*.5,.32,.715,"d19a53",.29,12)
		c.drum(base,p-UP*1.05,1.47,.61,"1d586d",1.51,12)
		c.drum(base,p-UP*1.41,1.23,.15,"dd9c4c",1.42,12)
		for j in i:
			if not F.adjacent(i,j): continue
			var delta := site(j)-p
			var beam = c.box(base,p+delta*.5-UP*.85,Vector3(.71,.29,3.18),"9c6342")
			beam.rotation.y = atan2(delta.x,delta.z)
		tower(c,i)
	map.Batch.bake_upright(base,c.metal)

func sync(map,s):
	if not F.open(s):
		if root: root.hide()
		return
	if not root: build(map)
	root.position = map.atlas.root.position+ORIGIN
	root.show()
	F.init(s)
	var f: Dictionary = s.fleet.ice
	var a: float = map.atlas.drive_phase
	for g in chain:
		a = map.city.mesh_phase(PI,a,32,32)
		g.rotation.y = fmod(a,TAU)
	var even: float = map.city.mesh_phase(PI,a,32,32)
	var odd: float = map.city.mesh_phase(PI/2,even,32,32)
	var turn: float = s.Honey.travel(s)
	var active := F.current(s)
	for i in F.SIZE:
		var xy := F.address(i)
		var flip := (xy.x+xy.y)%2!=0
		wheels[i].rotation.y = fmod(odd if flip else even,TAU)
		var w: Dictionary = works[i]
		var warm: bool = f.axes.has(i)
		w.joint.rotation.y = fmod((turn-f.axes[i])*(1 if flip else -1),TAU) if warm else 0.
		var u := 1. if warm else (F.fraction(s) if i==active else 0.)
		if not warm and f.has("primed"): u = lerpf(F.warmth(f,i,turn),1.,u)
		if w.amount==u: continue
		w.amount = u
		w.ice.visible = not warm
		w.ice.scale.y = maxf(.001,1.-smoothstep(.04,1.,u))
		for part in [w.house,w.joint]: part.set_instance_shader_parameter("gear_finish",smoothstep(.08,.96,u))
	yard.sync(self,map,s)

func point(game,i: int) -> Vector2:
	return game.screen_point(root.global_position+site(i)+UP*works[i].top)

func hit(game,p: Vector2) -> int:
	for i in F.SIZE:
		if point(game,i).distance_to(p)<39: return i
	return -1

func fracture(game,i: int) -> Vector2:
	var angle := (i*3+F.thickness(i))%4*PI*.5
	var p := point(game,i)
	var offset := Vector2(47,47).rotated(angle)
	# Keep the entire drop radius clear of HUD panels and neighboring hubs.
	if p.x+offset.x<34 or p.x+offset.x>747: offset.x *= -1
	if p.y+offset.y<124 or p.y+offset.y>663: offset.y *= -1
	return p+offset

const VALVE := Rect2(987,478,231,43)

func button(k: int) -> Rect2:
	if k>=4: return Rect2(804+(k-4)*105,587,96,46)
	return Rect2(1083+(k%2)*71,319+63*(k/2),61,46)

func trace(game,p: Vector2):
	if held==13:
		yard.trace_cam(game.state,hit(game,p))
		return
	if held==12:
		yard.trace_pipe(self,game,p)
		return
	if held!=8: return
	var i := hit(game,p)
	if i<0 or (path and path.back()==i): return
	if path.size()==1 and i==source: path.clear()
	elif path.size()>1 and path[-2]==i: path.pop_back()
	elif F.valid(game.state,path+[i],source):
		path.append(i)
		game.play_sound(game.SEAT,-10.)

func press(game,p: Vector2) -> bool:
	if not inside: return false
	held = -1
	if side:
		held = 15 if game.state.Wind.open(game.state) and game.north.RIDGE_LINK.has_point(p) else 10
		return true
	if game.state.Locks.open(game.state) and (p.x<780 or p.y<576):
		yard.press(self,game,p)
		return true
	if game.state.fleet.ice.has("valve") and VALVE.has_point(p):
		held = 17
		return true
	for k in 8:
		if button(k).has_point(p):
			held = k
			return true
	var i := hit(game,p)
	if i==-1: return true
	var s = game.state
	if s.fleet.ice.queue and i==s.fleet.ice.queue[0]:
		held = 11
		cutting = i
	elif F.current(s)==i and s.fleet.ice.get("steam",false):
		held = 16
		cutting = i
	elif F.can_cut(s) and F.current(s)==i:
		held = 9
		cutting = i
	elif F.available(s,i):
		held = 8
		source = i
		path = []
	elif F.valid(s,[i]):
		held = 8
		source = -1
		path = [i]
		game.play_sound(game.SEAT,-9.)
	return true

func release(game,p: Vector2):
	if held==12 and yard.threading: yard.trace_pipe(self,game,p)
	var k := held
	held = -1
	var s = game.state
	if k==17:
		if VALVE.has_point(p) and F.toggle_valve(s):
			game.play_sound(game.SHIFT,-6.)
			game.save()
		return
	if k==16:
		if F.prime(s,cutting,hit(game,p)):
			game.play_sound(game.LATCH,-6.)
			game.save()
		return
	if k==15:
		if s.Wind.open(s) and game.north.RIDGE_LINK.has_point(p): game.north.view_gale(game,false)
		return
	if k==14:
		yard.drop_pressure(self,game,p)
		return
	if k==13:
		yard.drop_cam(self,game,p)
		return
	if k==10:
		if s.Locks.open(s): yard.wide = not yard.wide
		game.north.view_ice(game,s.Locks.open(s))
		return
	if k==11:
		if not s.fleet.ice.queue or s.fleet.ice.queue[0]!=cutting or hit(game,p)!=cutting: return
		s.fleet.ice.queue = []
		s.fleet.ice.erase("next_source")
		game.play_sound(game.SEAT,-8.)
	elif k==9:
		if p.distance_to(fracture(game,cutting))>30 or not F.split(s,cutting): return
		game.play_sound(game.LATCH,-6.)
	elif k==8:
		if not path or hit(game,p)!=path.back() or not F.launch(s,path,source): return
		game.play_sound(game.LATCH,-6.)
	else:
		if k<0 or k==12 or not button(k).has_point(p): return
		if k<4:
			if not F.key(s,k/2,1 if k%2 else -1): return
		elif k==7:
			if not s.Honey.allocate(s,0): return
		else:
			if s.Honey.shifting(s): s.Honey.allocate(s,0)
			s.Honey.shift(s,k-4)
		game.play_sound(game.SHIFT,-7.)
	game.save()

func emblem(h,p: Vector2,kind: int,filled: bool):
	var ink: Color = PAINT[kind].lightened(.36)
	h.draw_circle(p,15,h.INK,true,-1,true)
	if filled: h.draw_circle(p,15,ink,false,2,true)
	match kind:
		0:
			h.draw_colored_polygon(PackedVector2Array([p+Vector2(0,-11),p+Vector2(8,2),p+Vector2(4,8),p+Vector2(-4,8),p+Vector2(-8,2)]),ink)
			h.draw_circle(p+Vector2(0,4),3,h.INK,true,-1,true)
		1:
			for j in 4:
				var v := Vector2.UP.rotated(PI*j*.5)
				h.draw_line(p,p+v*10,ink,2,true)
				h.draw_line(p+v*5,p+v*9+v.orthogonal()*4,ink,4,true)
		2:
			for j in [-3,3]:
				var line := PackedVector2Array()
				for x in 17: line.append(p+Vector2(x-8,j+sin(x*PI/8.)*2))
				h.draw_polyline(line,ink,2,true)

func steam_mark(h,p: Vector2):
	h.draw_circle(p,13,h.INK,true,-1,true)
	for n in [-1,0,1]:
		var line := PackedVector2Array()
		for j in 13: line.append(p+Vector2(5*n+1.25*sin(j*PI/6.),j-6))
		h.draw_polyline(line,STEAM,2,true)

func overlay(h) -> Array:
	var game = h.game
	var s = game.state
	var f: Dictionary = s.fleet.ice
	var n := F.count(s)
	var current := F.current(s)
	var busy := current>=0
	var title := "Frostmere   •   %d / 30 thawed"%n
	if side and s.Locks.open(s):
		if s.Wind.open(s): game.north.ridge_link(h,"Gale Reach   [Y]","Rig wind towers to power the organ")
		title = "North Locks   •   %d / 18 lifts"%s.Locks.count(s)
		var gate: int = s.Locks.primed(s)
		if gate>=0: title += "   •   %s primed"%s.Locks.NAME[gate]
		if s.Locks.active(s) and s.fleet.ice.raising.has("primed"):
			title += "   •   %s −25%% load"%s.Locks.NAME[s.fleet.ice.raising.gate]
		return [title,"Click to switch views   •   V to return to routing"]
	if side: return [title,"Click the valley or press V to return"]
	var help := "Drag from a teal ring to a neighbor   •   F1 for controls"
	var hover := hit(game,game.north.pointer)
	var focus := current if busy else hover
	var tracing := held==8
	var outlets := []
	if f.get("steam",false) and not tracing:
		for i in F.SIZE:
			if F.can_prime(s,current,i): outlets.append(i)
	var savings := {}
	if held==16 or hover in outlets:
		for i in outlets: savings[i] = F.saving(s,i)
	var from: int = source if tracing else f.get("next_source",-1)
	if tracing: focus = path.back() if path else source
	elif not n and not busy: focus = F.GATE
	h.panel(781,111,467,552,h.PANEL,h.EDGE,20)
	var locks := []
	if n==F.SIZE: locks = yard.overlay(self,h)
	else:
		h.label(805,153,"Frostmere",26,h.WHITE,true)
		h.label(1016,152,"%d / 30 thawed"%n,18,h.GOLD,false,198)
		var info := "Choose the next heating route"
		if focus>=0:
			info = "%s   •   Ice %d"%[F.NAMES[F.TYPES[focus]],F.thickness(focus)]
			if busy and held!=8: info += "   •   %d / %d"%[f.index+1,f.path.size()]
			elif focus in f.order: info = F.NAMES[F.TYPES[focus]]+"   •   Restored"
			elif tracing and path:
				var cost := F.budget(s,path,source)
				info = "%.1f turns   •   %.1f N·m peak heating load"%[cost.x,cost.y]
			else: info += "   •   %.1f turns"%F.turns(s,focus,0)
		elif n==F.SIZE: info = "The valley is warm"
		h.label(793,193,info,18,h.MINT,false,442)
		if busy:
			h.draw_rect(Rect2(806,209,415,6),h.EDGE)
			h.draw_rect(Rect2(806,209,415*F.fraction(s),6),h.GOLD)
		for j in 3:
			var ink: Color = PAINT[j].lightened(.43)
			emblem(h,Vector2(821+146*j,242),j,false)
			h.label(839+146*j,248,"%s ×%d"%[F.NAMES[j],f.built[j]],17,ink,true,97)
		h.label(804,298,"Atlas keys",20,h.WHITE,true)
		h.label(965,298,"%d spare   •   −%d%% load"%[F.spare(s),18*F.spare(s)] if F.spare(s) else "All three keys in use",16,h.MINT,false,259)
		h.label(805,348,"Route   •   %d sites"%(1+f.links) if f.links else "Route   •   1 site",17,h.WHITE)
		h.label(805,411,"Lining   •   −%d%% turns"%(14*f.lining) if f.lining else "No lining",17,h.WHITE)
		var tip := "Reassign keys between routes" if n<F.SIZE else "Choose a ratio to tune trade income"
		if busy: tip = "Trace the next route while heating"
		if f.queue: tip = "Tap Q1 to cancel the queued route"
		if tracing:
			if path: tip = "Earn   •   "+BENEFIT[F.TYPES[path.back()]]
			else: tip = "Drag to a neighboring teal ring"
		elif hover>=0 and F.available(s,hover): tip = FEED[F.TYPES[hover]]
		elif busy and not f.queue and f.get("source",-1)>=0: tip = FEED[F.TYPES[f.source]]
		elif not busy and not n: tip = "The first mill keeps the drive turning"
		elif not busy and hover>=0 and hover not in f.order: tip = BENEFIT[F.TYPES[hover]]
		if hover in outlets:
			var where := "This route" if hover in f.path else ("Queue" if hover in f.queue else "Solo")
			tip = "%s   •   %s   •   Save %.2f turns"%[F.NAMES[F.TYPES[hover]],where,savings[hover]]
			if savings[hover]<.01: tip = "Already covered by Auto steam"
		elif outlets:
			tip = "Steam available until this site thaws"
		elif hover>=0 and hover in f.get("primed",{}):
			tip = "Preheated   •   −25% turns on this site"
		if not busy and not tracing:
			for k in 4:
				if not button(k).has_point(game.north.pointer): continue
				var delta := 1 if k%2 else -1
				if delta>0 and not F.spare(s):
					tip = "Free a key with − before adding another"
				elif delta<0 and not (f.links if k<2 else f.lining):
					tip = "No key assigned here"
				else:
					var change := "Route length %d"%[1+f.links+delta] if k<2 else "−%d%% turns"%[14*(f.lining+delta)]
					if k>=2 and f.lining+delta==0: change = "No lining"
					var spare := F.spare(s)-delta
					tip = "Preview   •   "+change+"   •   "+("−%d%% load"%(18*spare) if spare else "Full load")
		if f.has("valve"):
			var colour: Color = h.MINT if f.valve else h.GOLD if f.get("learned",false) else h.WHITE
			h.panel(VALVE.position.x,VALVE.position.y,VALVE.size.x,VALVE.size.y,h.INK,colour,10)
			h.label(VALVE.position.x,506,"Auto steam   •   "+("On" if f.valve else "Off"),17,colour,true,VALVE.size.x)
			if not tracing and (VALVE.has_point(game.north.pointer) or f.get("learned",false)):
				tip = "Auto sends steam when only one site fits"
		h.label(797,463,tip,16,h.FAINT,false,435)
	h.label(805,507,"Clutch",19,h.WHITE,true)
	var load: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
	var speed := "Using %.1f of %.1f N·m   •   %.1f rpm"%[load.x,load.y,load.z] if busy or n else "Parked"
	h.label(797,555,speed,18,h.CORAL if busy and load.z<=0. else h.MINT,false,435)
	for k in range(4 if locks else 0,8):
		var r := button(k)
		var on: bool = s.Honey.shifting(s) if k==7 else k==s.Honey.gear(s)+4
		var enabled: bool = k>=4 or (n<F.SIZE and not busy and (F.spare(s)>0 if k%2 else [f.links,f.lining][k/2]>0))
		var text := "+" if k%2 else "−"
		if k>=4: text = "Auto" if k==7 else "%d → %d"%[s.Honey.TEETH[k-4],64-s.Honey.TEETH[k-4]]
		var ink: Color = h.GOLD if on else (h.WHITE if enabled else h.FAINT)
		h.panel(r.position.x,r.position.y,r.size.x,r.size.y,h.INK,h.GOLD if on else h.EDGE,10)
		h.label(r.position.x,r.position.y+29,text,16 if k>=4 else 21,ink,false,r.size.x)
	if locks:
		if load.z<=0. and s.Locks.active(s): return ["Stalled   •   Engage 24 → 40","Press X for Torque and 1 for Reduction"]
		return locks
	var route: Array = f.path.slice(f.index)
	var next: Array = path if held==8 else f.queue
	var supplier: int = f.get("source",-1)
	if busy and supplier>=0:
		var start := point(game,supplier)
		var ink: Color = PAINT[F.TYPES[supplier]].lightened(.35)
		h.draw_circle(start,22,h.INK,false,7,true)
		h.draw_circle(start,22,ink,false,3,true)
		for ix in f.index+1:
			var end := point(game,f.path[ix])
			var v := start.direction_to(end)
			h.draw_line(start+v*23,end-v*30,h.INK,7,true)
			h.draw_line(start+v*23,end-v*30,ink,3,true)
			start = end
	for i in F.SIZE:
		var p := point(game,i)
		if i in route:
			var ix := route.find(i)
			if ix>0:
				var q := point(game,route[ix-1])
				var v := q.direction_to(p)
				h.draw_line(q+v*33,p-v*33,h.INK,7,true)
				h.draw_line(q+v*33,p-v*33,h.GOLD,3,true)
			h.draw_circle(p,32,h.INK,false,8,true)
			h.draw_circle(p,32,h.GOLD,false,3,true)
			if i!=current:
				h.draw_circle(p,13,h.INK)
				h.label(p.x-15,p.y+6,str(ix+1),16,h.GOLD,true,30)
		elif i in next:
			var ix := next.find(i)
			if ix>0:
				var q := point(game,next[ix-1])
				var v := q.direction_to(p)
				h.draw_line(q+v*32,p-v*32,h.INK,8,true)
				h.draw_line(q+v*32,p-v*32,h.MINT,3,true)
			h.draw_circle(p,31,h.INK,false,7,true)
			h.draw_circle(p,31,h.MINT,false,3,true)
			h.draw_circle(p,18,h.INK)
			h.label(p.x-20,p.y+6,("Q" if busy else "")+str(ix+1),15,h.MINT,true,40)
		elif i==from or (not tracing and F.available(s,i)):
			var tint: Color = PAINT[F.TYPES[i]].lightened(.36)
			if i==from:
				h.draw_circle(p,30,h.INK,false,7,true)
				h.draw_circle(p,30,tint,false,3,true)
				if next:
					var q := point(game,next[0])
					var v := p.direction_to(q)
					game.north.arrow(h,p+v*30,q-v*36,tint,false)
			emblem(h,p,F.TYPES[i],true)
		elif not f.queue and F.valid(s,next+[i],from):
			h.draw_circle(p,31,h.INK,false,8,true)
			h.draw_circle(p,31,h.MINT,false,3,true)
			emblem(h,p,F.TYPES[i],false)
	if f.has("primed"):
		var turn: float = s.Honey.travel(s)
		for i in f.primed:
			if i==current and f.cut: continue
			var dst := point(game,i)
			var warmth := F.warmth(f,i,turn)/F.PREHEAT
			if busy and warmth<1.:
				var src := point(game,current)
				var v := src.direction_to(dst)
				var a := src+v*20
				var b := dst-v*21
				h.draw_line(a,b,h.INK,8,true)
				h.draw_line(a,b,STEAM,3,true)
				steam_mark(h,a.lerp(b,warmth))
			if warmth>0.: h.draw_arc(dst,24,-PI/2,-PI/2+warmth*PI*.5,16,STEAM,4,true)
			if warmth<1.: continue
			if i in route or i in next or F.edge(s,i):
				steam_mark(h,dst+Vector2(21,-21))
			else: steam_mark(h,dst)
	if outlets:
		var src := point(game,current)
		for i in outlets:
			var dst := point(game,i)
			h.draw_circle(dst,36,h.INK,false,7,true)
			h.draw_circle(dst,36,STEAM,false,4,true)
			if held==16:
				var y := dst.y+(35 if dst.y>src.y+45 and dst.y<624 else -35)
				h.panel(dst.x-26,y-13,52,26,h.INK,STEAM,8)
				h.label(dst.x-26,y+6,"%.2f"%savings[i] if savings[i]>.01 else "Auto",15,STEAM,true,52)
				if hover==i: h.draw_circle(dst,24,STEAM,false,3,true)
		if held==16 and cutting==current and game.north.pointer.distance_to(src)>18:
			var end: Vector2 = game.north.pointer
			if hover in outlets:
				var dst := point(game,hover)
				end = dst+dst.direction_to(src)*39
			game.north.arrow(h,src,end,STEAM,false)
		steam_mark(h,src)
	if not busy and not n:
		title = "Start at the teal ring on the first mill"
	elif not busy and n<F.SIZE:
		help = "Drag a small ring to a teal site to lend power   •   F1 for controls"
	if n==F.SIZE:
		help = "Press V to inspect the valley"
	elif s.Honey.pending(s):
		help = "The bee is using the drive   •   Wait for its return"
	elif busy:
		title = "Heating the "+F.NAMES[F.TYPES[current]].to_lower()+"   •   %d%%"%int(F.fraction(s)*100.)
		help = "Ice split   •   Lighter load" if f.cut else "Watch for the ice seam   •   V for a side view"
		if F.can_cut(s):
			help = "Drag from the gold ring to the teal stop to split the ice"
			var p := point(game,current)
			var q := fracture(game,current)
			game.north.arrow(h,p,q)
			h.draw_circle(q,14,h.INK)
			h.ring(q,14,h.MINT)
			if held==9: h.draw_circle(game.north.pointer,8,h.GOLD)
		if F.kind(supplier)==2 and not f.cut:
			var threshold := F.threshold(f.built[2])
			var at := Vector2(806+415*threshold,212)
			h.draw_line(at-Vector2(0,6),at+Vector2(0,6),PAINT[2].lightened(.5),3,true)
			help = "Baths split at %.1f%%"%[100.*threshold]
			if F.can_cut(s):
				var can_save := false
				for i in F.SIZE:
					if F.outlet(s,current,i):
						can_save = true
						break
				help += "   •   Drag to split early or wait for steam" if can_save else "   •   Drag gold to teal to split earlier"
		if outlets:
			help = "Drag steam to an orange ring to cut its turns by 25%"
			if held==16: help = "Orange numbers show turns saved   •   Unplanned sites assume a solo route"
			if held==16 and hover in outlets:
				help = "Release to preheat this site for a later route"
				if hover in next: help = "Release to preheat the queued site   •   The order stays the same"
				elif hover in route: help = "Release to preheat this stop on the current route"
		if f.has("sent"): help = "Auto steam preheated the neighboring "+F.NAMES[F.TYPES[f.sent]].to_lower()
		elif f.get("learned",false): help = "Auto steam unlocked   •   Switch it on to handle single destinations"
		if load.z<=0.:
			title = "Stalled   •   Engage 24 → 40"
			help = "Press X for Torque and 1 for Reduction"
	if held==8:
		title = ("Queue   •   " if busy else "Route   •   ")+"%d / %d works"%[path.size(),1+f.links]
		help = "Retrace to undo   •   Release outside the route to cancel"
		if source>=0:
			title = FEED[F.TYPES[source]]+"   •   %d / %d sites"%[path.size(),1+f.links]
			if not path: help = "The starting building uses no route slot"
	return [title,help]
