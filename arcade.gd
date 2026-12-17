extends RefCounted
const H = preload("res://honey.gd")
const UP := Vector3.UP
const Z := Vector3.BACK
const GOLD := "efb956"
const NAVY := "132945"
const JADE := "166167"
const GLAZE := ["ed6452","35d9ce","ad82f2","f7b647"]
const LINK := Rect2(815,338,397,52)
var root: Node3D
var wheels := []
var drive_phase := 0.
var lamps := []
var casings := []
var restoring := ShaderMaterial.new()
var inside := false
var side := false
var held := -1
var cards := []

func socket(i: int) -> Vector3:
	return Vector3((i%6-4)*3.2,1.42,-22.4-3.2*(i/6))

func lantern(c,base,i: int):
	var shade = c.group(base,Vector3.ZERO)
	var body = c.group(shade,Vector3.ZERO)
	var cage = c.group(shade,Vector3.ZERO)
	var roof = c.group(shade,Vector3.ZERO)
	var tint: String = GLAZE[(i+i/6)%4]
	var h := 1.26+.18*(i%3)+.44*(i/6)
	c.drum(body,UP*.13,.32,.26,GOLD,.55,12)
	c.drum(body,UP*.36,.53,.23,NAVY,.89,12)
	c.drum(body,UP*.49,.93,.09,GOLD,.93,12)
	c.drum(body,UP*.61,.69,.17,JADE,.46,12)
	var glow = c.drum(cage,UP*(.68+h*.5),.44,h,tint,.65,12)
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://lamp.gdshader")
	glass.set_shader_parameter("glass",Color(tint))
	glow.material_override = glass
	c.drum(roof,UP*(.68+h),.69,.11,GOLD,.69,12)
	c.drum(roof,UP*(.79+h),.76,.15,NAVY,.97,12)
	c.drum(roof,UP*(.88+h),1.02,.065,GOLD,1.02,12)
	c.drum(roof,UP*(1.03+h),.96,.25,JADE,.48,12)
	c.drum(roof,UP*(1.36+h),.48,.42,JADE,.135,12)
	c.drum(roof,UP*(1.59+h),.19,.10,GOLD,.19,12)
	c.drum(roof,UP*(1.77+h),.17,.26,tint,.055,8)
	c.drum(roof,UP*(1.98+h),.07,.18,GOLD,0.,8)
	for j in 12:
		var a: float = j*TAU/12
		var v := Basis(UP,a)*Z
		var w := Basis(UP,a+TAU/12)*Z
		var foot := v*.49+UP*.55
		var head := v*.74+UP*(h+.83)
		var rail := NAVY if j%2 else GOLD
		var bridle := foot.lerp(head,.53)
		c.drum(cage,bridle,.064,.123,GOLD,.042,8)
		var bar = c.box(cage,(foot+head)*.5,Vector3(.056,foot.distance_to(head),.07),rail)
		bar.rotation = Vector3(atan2(.25,h+.28),a,0)
		var b := w*.69+UP*(h+.7)
		var rafter = c.box(cage,(bridle+b)*.5,Vector3(.038,bridle.distance_to(b),.045),GOLD)
		rafter.basis = Basis(Quaternion(UP,(b-bridle).normalized()))
		for pair in [[v*.985+UP*(h+.91),v*.497+UP*(h+1.15)],[v*.497+UP*(h+1.15),v*.14+UP*(h+1.585)]]:
			var rib = c.box(roof,(pair[0]+pair[1])*.5,Vector3(.034,pair[0].distance_to(pair[1]),.037),GOLD)
			rib.basis = Basis(Quaternion(UP,(pair[1]-pair[0]).normalized()))
	for piece in [body,cage,roof]: preload("res://batch.gd").bake(piece,false,c.metal)
	var brass := []
	for part in shade.find_children("*","MeshInstance3D",true,false):
		if part.material_override!=glass:
			part.material_override = restoring
			brass.append(part)
	casings.append({"brass":brass,"cage":cage,"roof":roof,"height":h,"glass":glass})
	lamps.append(shade)

func build(map):
	var c = map.city
	restoring.shader = preload("res://restoring.gdshader")
	restoring.set_shader_parameter("painted_batch",true)
	restoring.set_shader_parameter("starting_warmth",.15)
	root = c.group(map,Vector3.ZERO)
	var base = c.group(root,Vector3.ZERO)
	c.box(base,Vector3(0,.64,-19.2),Vector3(.94,.32,6.4),JADE)
	for j in 2:
		var p := Vector3(-4.8,.64,-22.4-j*3.2)
		c.box(base,p,Vector3(17.2,.32,.94),JADE)
		for d in [-1,1]: c.box(base,p+Z*.45*d+UP*.17,Vector3(17.2,.065,.09),GOLD)
	for j in 6:
		c.box(base,Vector3((j-4)*3.2,.64,-24),Vector3(.68,.29,3.2),NAVY)
	for i in range(-1,12):
		var p := socket(i) if i>=0 else Vector3(0,1.42,-19.2)
		var g = map.wheel(root,p,32,c.BRASS if (i+i/6)%2 else c.COPPER)
		wheels.append(g)
		c.drum(base,p-UP*.505,.33,.59,GOLD)
		c.drum(base,p-UP*1.33,.51,.98,NAVY,.42,12)
		c.drum(base,p-UP*1.88,.56,.16,GOLD,.55,12)
		c.drum(base,p-UP*2.21,.14,.52,JADE,.46,12)
		if i>=0: lantern(c,g,i)
	map.Batch.bake_upright(base,c.metal)

func sync(map,s):
	if H.count(s)<18:
		if root: root.hide()
		return
	if not root: build(map)
	root.position = map.hive.root.position
	root.show()
	var a: float = map.city.mesh_phase(PI,map.hive.drive_phase,32,32)
	wheels[0].rotation.y = fmod(a,TAU)
	var phase: float = map.city.mesh_phase(PI,a,32,32)
	var n := H.lit(s)
	var fraction := 0.
	if H.running(s):
		var h: Dictionary = s.fleet.hive
		fraction = (h.index+(h.leg+H.fraction(s))/(H.current(s).path.size()+1))/H.slots(n)
	for i in 12:
		# The even loops close on the same tooth phase along both rows.
		var offset: int = absi(i%6-4)+i/6
		var angle := phase
		for j in offset: angle = map.city.mesh_phase(PI/2,angle,32,32)
		wheels[i+1].rotation.y = fmod(angle,TAU)
		if i==8: drive_phase = angle
		var rise := 1. if i<n else (fraction if i==n else 0.)
		var fixture: Dictionary = casings[i]
		if fixture.get("rise",-1.)==rise: continue
		fixture.rise = rise
		lamps[i].position.y = .24
		var stroke := lerpf(.09,1.,smoothstep(0.,1.,rise))
		fixture.cage.position.y = .68*(1.-stroke)
		fixture.cage.scale.y = stroke
		fixture.roof.position.y = fixture.height*(stroke-1.)
		var finish := smoothstep(0.,.75,rise)
		fixture.glass.set_shader_parameter("intensity",finish)
		for part in fixture.brass: part.set_instance_shader_parameter("gear_finish",finish)

func control(i: int) -> Rect2:
	match i:
		0: return Rect2(808,467,176,46)
		1: return Rect2(1168,467,52,46)
		2: return Rect2(1000,467,52,46)
	return Rect2(808+140*(i-3),582,132,50)

func hit(game,p: Vector2) -> int:
	for j in 18:
		if p.distance_to(game.north.hive.cap(game,j))<27: return j
	return -1

func lamp(game,i: int) -> Vector2:
	return game.screen_point(lamps[i].to_global(UP*(1.5+casings[i].height+casings[i].roof.position.y)))

func press(game,p: Vector2) -> bool:
	if not inside: return false
	held = -1
	if side:
		held = 50
		return true
	for i in 6:
		if control(i).has_point(p):
			held = 20+i
			return true
	if game.state.Stars.open(game.state) and game.north.atlas.LINK.has_point(p):
		held = 51
		return true
	var charged := H.source(game.state)
	if charged>=0 and lamp(game,charged).distance_to(p)<46:
		held = 30+charged
		return true
	held = hit(game,p)
	return true

func release(game,p: Vector2):
	var start := held
	held = -1
	var s = game.state
	if start==51:
		if game.north.atlas.LINK.has_point(p): game.north.view_atlas(game,false)
		return
	if start==50:
		game.north.view_arcade(game,false)
		return
	if start>=30:
		if not H.running(s) or lamp(game,H.lit(s)).distance_to(p)>52 or not H.assist(s,start-30): return
		game.play_sound(game.LATCH,-5.)
	elif start>=20:
		var i := start-20
		if not control(i).has_point(p): return
		if i<3:
			if not H.allocate(s,[0,1,-1][i]): return
		elif H.shifting(s) or not H.shift(s,i-3): return
		game.play_sound(game.SHIFT,-6.)
	else:
		var n := H.batch(s)
		if n>=12 or n-H.lit(s)>H.buffer_size(s) or start!=hit(game,p): return
		if start in cards: cards.erase(start)
		elif H.fits(n,cards+[start]): cards.append(start)
		else: return
		if H.program(s,cards):
			game.play_sound(game.LATCH,-4.)
			cards.clear()
		else: game.play_sound(game.SEAT,-10.)
	game.save()

func button(h,i: int,title: String,active: bool,available: bool):
	var r := control(i)
	var ink: Color = h.GOLD if active else (h.MINT if available else h.FAINT)
	h.panel(r.position.x,r.position.y,r.size.x,r.size.y,h.INK,ink if available else h.EDGE,10)
	h.label(r.position.x,r.position.y+30,title,17,ink,true,r.size.x)

func overlay(h) -> Array:
	var game = h.game
	var s = game.state
	var lit := H.lit(s)
	var n := H.batch(s)
	var busy := H.running(s)
	var free := H.bearings(s)
	var room := n<12 and n-lit<=H.buffer_size(s)
	var title := "Lantern Arcade   •   %d of 12 lit"%lit
	var help := "Click the arcade or press V to return"
	if side: return [title,help]
	h.panel(784,110,463,552,h.PANEL,h.EDGE,20)
	h.label(807,152,"Lantern Arcade",25,h.WHITE,true)
	h.label(1058,152,"%d / 12 lit"%lit,19,h.GOLD,false,162)
	var info := "Ready for a flight" if lit<12 else "All twelve lanterns alight"
	if busy:
		var index: int = s.fleet.hive.index
		info = "Lamp %d   •   Flight %d of %d   •   %d queued"%[lit+1,index+1,H.slots(lit),n-lit-1]
		var job := H.current(s)
		var t: float = (s.fleet.hive.leg+H.fraction(s))/(job.path.size()+1)
		h.draw_rect(Rect2(811,205,403,5),h.EDGE)
		h.draw_rect(Rect2(811,205,403*(index+t)/H.slots(lit),5),h.MINT)
	h.label(798,192,info,17,h.MINT,false,430)
	help = "V for a side view   •   F1 for controls"
	var hover := hit(game,game.north.pointer)
	var charged := H.source(s)
	if charged>=0:
		var a := lamp(game,charged)
		var b := lamp(game,lit)
		for p in [a,b]:
			h.draw_circle(p,36,h.INK,false,10,true)
			h.draw_circle(p,36,h.MINT if p==a else h.GOLD,false,5,true)
		if held==30+charged and a.distance_to(game.north.pointer)>8: game.north.arrow(h,a,game.north.pointer)
		else: game.north.arrow(h,a,b,h.MINT)
	if room:
		var left := H.remaining(n,cards)
		h.label(807,248,"Lamp %d   •   Choose %d more"%[n+1,H.slots(n)-cards.size()],20,h.WHITE,true)
		for j in 3:
			var color: Color = game.north.garden.TINT[j].lightened(.4)
			h.label(800+140*j,283,"%s ×%d"%[s.Water.NAMES[j],left[j]],17,color,true,140)
		var options := 0
		for i in 18:
			var p: Vector2 = game.north.hive.cap(game,i)
			var chosen := i in cards
			var valid := H.fits(n,cards+[i])
			if valid: options += 1
			h.draw_circle(p,25,h.INK)
			h.ring(p,26,h.GOLD if chosen else (h.MINT if valid else h.EDGE))
			for j in 3:
				var ink: Color = game.north.garden.TINT[j].lightened(.47) if valid or chosen else h.FAINT.darkened(.31)
				h.label(p.x-22+15*j,p.y+6,str(H.NEED[i][j]),16,ink,true,15)
		var details := "Hover over a cell to inspect its route"
		if hover>=0:
			var path: Array = s.fleet.hive.orders[hover].path
			details = "%d flowers   •   %.2f turns   •   %s"%[path.size(),H.turns(path),"Gold" if H.gold(s)&(1<<hover) else "Copper"]
		if options==0: details = "No match • Tap a gold cell to undo"
		h.label(798,324,details,16,h.FAINT,false,430)
		title = "Match the recipe with honeycomb cells"
		help = "Tap a cell to add or remove it   •   The last match starts the flights"
	else:
		if lit==12:
			h.panel(810,240,410,80,h.INK,h.GOLD,12)
			h.label(810,287,"Star Atlas   →",22,h.GOLD,true,410)
		else:
			h.label(797,258,"Queue full" if busy else "The arcade is complete",22,h.GOLD,true,433)
			h.label(797,301,"Add queue slots to plan ahead" if n<12 else "V to inspect the lanterns",17,h.FAINT,false,433)
	h.label(808,382,"Power from lit lamps",20,h.WHITE,true)
	h.label(800,421,"%d on bearings   •   −%d%% flight load"%[free,4*free] if free else "Light a lamp to reduce load" if not lit else "All lamps assigned",17,h.MINT,false,428)
	h.label(800,450,"Auto shift and each queue slot use one lamp",16,h.FAINT,false,428)
	button(h,0,"Auto shift  "+("on" if H.shifting(s) else "off"),H.shifting(s),H.shifting(s) or free>0)
	button(h,1,"+",false,free>0 and H.buffer_size(s)<3)
	button(h,2,"−",false,H.buffer_size(s)>maxi(0,n-lit-1))
	h.label(1052,496,"Queue %d"%H.buffer_size(s),16,h.WHITE,true,116)
	var load := H.forecast(s,H.gear(s))
	var stall := busy and load.z<=0
	var status := "%.1f / %.1f N·m   •   %.1f rpm"%[load.x,load.y,load.z] if busy else "Parked"
	h.label(801,560,status,18,h.CORAL if stall else h.WHITE,false,428)
	for k in 3: button(h,3+k,"%d → %d"%[H.TEETH[k],64-H.TEETH[k]],k==H.gear(s),not H.shifting(s))
	if charged>=0:
		help = "Drag from the teal ring to gold to cut this flight’s load by 32%"
	elif busy and H.current(s).get("boost",false):
		help = "Lamp assist engaged   •   −32% load until the bee returns"
	if stall:
		title = "Stalled   •   Engage 24 → 40 or Auto shift"
		help = "Use X for Torque and 1 for Reduction"
	return [title,help]
