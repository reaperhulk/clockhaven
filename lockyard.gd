extends RefCounted
const L = preload("res://locks.gd")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const GOLD := "ebad56"
const BLUE := "124561"
const TRIM := ["e16932","25d8cc","a681f7"]
var root: Node3D
var gears := []
var gates := []
var pistons := []
var selected := 0
var draft := []
var options := []
var hint := -1
var last := []
var planning := false
var wide := false

func build(b,map):
	var c = map.city
	root = c.group(b.root,Vector3.ZERO)
	var base = c.group(root,Vector3.ZERO)
	for k in 3:
		var p: Vector3 = b.site(27+k)-Z*3.2
		var rotor = map.wheel(root,p,32,c.BRASS if k==1 else c.COPPER)
		gears.append(rotor)
		c.box(base,p-UP*.94+Z*1.6,Vector3(.95,.38,3.2),GOLD)
		c.drum(base,p-UP*1.03,1.56,.76,BLUE,1.55,24)
		c.drum(base,p-UP*.35,.32,.62,GOLD)
		c.drum(rotor,UP*.15,.22,.23,GOLD)
		c.drum(rotor,UP*.4,.69,.39,BLUE,.61)
		for j in 8:
			var a := j*TAU/8
			c.drum(rotor,UP*.61+(X*cos(a)+Z*sin(a))*.52,.067,.08,GOLD)
		c.drum(rotor,UP*.71,.34,.21,GOLD)
		c.drum(base,p+UP*1.18,.39,.75,BLUE)
		for h in [.89,1.51]: c.drum(base,p+UP*h,.43,.1,GOLD)
		var piston = c.group(root,p+UP*1.56)
		c.drum(piston,UP*.5,.227,1.,"a9e9ec")
		pistons.append(piston)
		map.Batch.bake_upright(rotor,c.metal)
		c.box(base,p-UP*1.04-Z*1.47,Vector3(3.19,.65,1.93),BLUE)
		c.box(base,p-UP*.74-Z*2.29,Vector3(3.19,.16,.27),GOLD)
		for sign0 in [-1,1]:
			var col: Vector3 = p+X*sign0*1.32-Z*1.64
			c.drum(base,col+UP*2.47,.245,7.5,BLUE,.21,10)
			for j in 7: c.drum(base,col+UP*(1.57+j*.75),.275,.125,GOLD)
			c.drum(base,col+UP*6.46,.271,.79,TRIM[k],0.,8)
		c.box(base,p+UP*6.25-Z*1.64,Vector3(2.2,.14,.35),GOLD)
		c.box(base,p+UP*6.-Z*1.64,Vector3(2.66,.36,.45),BLUE)
		# Enamel fanlights sit entirely above the gate's upper travel stop.
		var crest := p+UP*6.16-Z*1.64
		for j in 13:
			var angle := (j-6)*PI/16.
			var radial := UP*cos(angle)+X*sin(angle)
			var rib = c.box(base,crest+radial*.59,Vector3(.18,.61,.19),TRIM[k] if j%2 else BLUE)
			rib.rotation.z = -angle
			var cap = c.box(base,crest+radial*.9,Vector3(.177,.084,.26),GOLD)
			cap.rotation.z = -angle
		for side in [-1.,1.]:
			for j in 6:
				c.drum(base,p+X*side*1.32+UP*(1.62+.75*j)-Z*1.64,.255,.06,TRIM[k])
		for j in 3:
			var boss = c.drum(base,crest+Z*(.20+.08*j),[.40,.32,.207][j],.095,[GOLD,BLUE,TRIM[k]][j],-1,12)
			boss.rotation.x = PI*.5
		var gate = c.group(root,p)
		gates.append(gate)
		c.drum(gate,Vector3.ZERO,.4,.31,GOLD)
		c.box(gate,-Z*.86,Vector3(.4,.28,1.52),BLUE)
		for y in [-1.45,0.]:
			c.box(gate,UP*y-Z*1.64,Vector3(2.05,.2,.31),GOLD)
		for j in 9:
			c.box(gate,X*(j-4)*.23-UP*.72-Z*1.64,Vector3(.17,1.28,.2),TRIM[k] if j%2 else BLUE)
		for j in 7:
			for y in [-1.45,0.]:
				var stud = c.drum(gate,X*(j-3)*.28+UP*y-Z*1.469,.05,.04,BLUE,-1,8)
				stud.rotation.x = PI*.5
		map.Batch.bake_upright(gate,c.metal)
	map.Batch.bake_upright(base,c.metal)

func sync(b,map,s):
	if not L.open(s):
		if root: root.hide()
		last.clear()
		draft.clear()
		selected = 0
		return
	if not root: build(b,map)
	root.show()
	for g in 3:
		gears[g].rotation.y = fmod(map.city.mesh_phase(PI,b.wheels[27+g].rotation.y,32,32),TAU)
		gates[g].position.y = 1.84+.62*(L.levels(s)[g]+L.progress(s,g))
		pistons[g].scale.y = gates[g].position.y-1.56
	var f: Dictionary = s.fleet.ice
	var status := [L.count(s),f.get("raising",{}).get("gate",-1),f.has("waiting"),s.Honey.pending(s)]
	if status==last: return
	last = status
	if not L.active(s) or f.has("waiting"): planning = false
	if not available(s,selected):
		draft.clear()
		for g in 3:
			if available(s,g):
				selected = g
				break
	refresh(s)

func available(s,g: int) -> bool:
	var f: Dictionary = s.fleet.ice
	return L.levels(s)[g]<6 and not f.has("waiting") and not s.Honey.pending(s) and (not L.active(s) or f.raising.gate!=g)

func refresh(s):
	options.clear()
	hint = -1
	if not available(s,selected): return
	var n: int = L.levels(s)[selected]
	for i in 30:
		if L.accepts(selected,n,draft,i) and L.solve(selected,n,draft+[i],L.LIMIT[n]):
			options.append(i)

func button(g: int) -> Rect2:
	return Rect2(802+g*143,177,133,54)

func add(b,game,i: int):
	if i<0: return
	var s = game.state
	if draft.size()>1 and i==draft[-2]:
		draft.pop_back()
	elif i in options: draft.append(i)
	else: return
	game.play_sound(game.SEAT,-10.)
	if i>=27:
		if L.submit(s,selected,draft):
			game.play_sound(game.LATCH,-6.)
			game.save()
		draft.clear()
		b.held = -1
		sync(b,game.north,s)
	refresh(s)

func press(b,game,p: Vector2):
	var s = game.state
	if s.Wind.open(s) and game.north.gale.LINK.has_point(p):
		game.north.view_gale(game,false)
		return
	for g in 3:
		if button(g).has_point(p) and available(s,g):
			selected = g
			planning = L.active(s)
			draft.clear()
			refresh(s)
			return
	if L.active(s) and not planning:
		if L.relieve(s,b.hit(game,p)):
			game.play_sound(game.LATCH,-9.)
			game.save()
		return
	if not available(s,selected): return
	if Rect2(802,405,202,49).has_point(p):
		draft.clear()
		planning = false
		refresh(s)
		return
	if Rect2(1021,405,202,49).has_point(p) and options:
		var n: int = L.levels(s)[selected]
		for m in range(draft.size()+1,L.LIMIT[n]+1):
			var route := L.solve(selected,n,draft,m)
			if route:
				hint = route[draft.size()]
				break
		return
	b.held = 12
	add(b,game,b.hit(game,p))

func overlay(b,h) -> Array:
	var game = h.game
	var s = game.state
	var f: Dictionary = s.fleet.ice
	var busy := L.active(s)
	var n: int = L.levels(s)[selected]
	var ready := available(s,selected) and (not busy or planning)
	h.label(805,151,"North Locks",26,h.WHITE,true)
	h.label(1016,150,"%d / 18 lifts"%L.count(s),18,h.GOLD,false,198)
	for g in 3:
		var r := button(g)
		var ink: Color = h.GOLD if selected==g and ready else (h.WHITE if available(s,g) else h.FAINT)
		h.panel(r.position.x,r.position.y,r.size.x,r.size.y,h.INK,ink,11)
		h.label(r.position.x,r.position.y+33,"%s  %d/6"%[L.NAME[g],L.levels(s)[g]],17,ink,true,r.size.x)
	var info := "All three gates are open"
	if busy: info = "Raising %s   •   %d%%"%[L.NAME[f.raising.gate],L.progress(s,f.raising.gate)*100.]
	elif ready: info = "Start at the teal ring"
	elif s.Honey.pending(s): info = "Waiting for the bee"
	h.label(793,268,info,19,h.MINT,true,442)
	if busy:
		h.draw_rect(Rect2(806,282,415,5),h.EDGE)
		h.draw_rect(Rect2(806,282,415*L.progress(s,f.raising.gate),5),h.GOLD)
	var title := "North Locks   •   %d / 18 lifts"%L.count(s)
	var help := "Press V to inspect the gates"
	if ready:
		var marks: Array = L.MARKS[selected][n]
		title = ("Queue " if busy else "Route to ")+L.NAME[selected]+"   •   %d / %d sites"%[draft.size(),L.LIMIT[n]]
		help = "Tap or drag through the numbers in order to the gold gate"
		h.label(792,323,["West lifts reduce lock torque","Crown lifts reduce turns","East lifts improve trade"][selected],18,h.WHITE,false,444)
		var preview := "Visit mills to ease the load"
		if draft: preview = "So far   •   %.1f turns   •   %.1f N·m"%[L.turns(s,selected,draft),L.torque(s,selected,draft)]
		h.label(792,364,preview,17,h.FAINT,false,444)
		for k in 2:
			h.panel(802+k*219,405,202,49,h.INK,h.EDGE,11)
			h.label(802+k*219,436,"Next step" if k else "Clear path",18,h.WHITE,false,202)
		for j in draft.size()-1:
			var a: Vector2 = b.point(game,draft[j])
			var z: Vector2 = b.point(game,draft[j+1])
			h.draw_line(a,z,h.INK,11,true)
			h.draw_line(a,z,h.MINT,5,true)
		for i in 30:
			var p: Vector2 = b.point(game,i)
			var dest := i==27+selected
			if i in options or i==L.SOURCE[selected] or dest or i in marks or i in draft:
				var color: Color = h.GOLD if dest or i==hint else (h.MINT if i in options or i in draft else h.WHITE)
				var radius := 31 if i in options else 21
				h.draw_circle(p,radius,h.INK)
				h.draw_circle(p,radius,color,false,3,true)
				var caption := "Go" if i==L.SOURCE[selected] else ("▲" if dest else (str(marks.find(i)+1) if i in marks else ""))
				if caption: h.label(p.x-32,p.y+6,caption,18,color,true,64)
				elif i in draft or i==hint: h.draw_circle(p,8,color)
			if f.get("valves",0)&(1<<i):
				h.draw_circle(p+Vector2(17,-19),9,h.INK)
				h.cog(p+Vector2(17,-19),7,h.GOLD)
	elif busy:
		var desc: String = "Queued   •   "+L.NAME[f.waiting.gate] if f.has("waiting") else "Select another gate to queue a lift"
		if not f.has("waiting") and not options: desc = "Last gate   •   "+L.NAME[f.raising.gate]
		h.label(792,337,desc,18,h.WHITE,true,444)
		h.label(792,389,"Valves opened   •   %d / %d"%[f.raising.hits,f.raising.path.size()-1],18,h.MINT,false,444)
		h.label(792,432,"Opened valves remember their timing",16,h.FAINT,false,444)
		var learned := true
		for site in f.raising.path.slice(1):
			if not (f.get("valves",0)&(1<<site)): learned = false
		help = "Automatic valves   •   V to inspect" if learned else "Tap the teal valve ahead of the gold pulse   •   V to inspect"
	elif L.count(s)==18:
		h.label(792,340,"The northern pass is clear",19,h.WHITE,true,444)
		h.panel(803,368,420,83,h.INK,h.GOLD,14)
		h.label(803,418,"Gale Reach   [Y]",23,h.GOLD,true,420)
	if busy:
		if ready: return [title,help]
		var route: Array = f.raising.path
		var at := L.progress(s,f.raising.gate)*(route.size()-1)
		for j in route.size()-1:
			var a: Vector2 = b.point(game,route[j])
			var z: Vector2 = b.point(game,route[j+1])
			h.draw_line(a,z,h.INK,10,true)
			h.draw_line(a,z,h.GOLD,4,true)
			if int(at)==j:
				var p := a.lerp(z,at-j)
				h.draw_circle(p,9,h.INK)
				h.draw_circle(p,6,h.GOLD)
		for site in route.slice(1):
			if f.get("valves",0)&(1<<site):
				var v: Vector2 = b.point(game,site)
				h.draw_circle(v,14,h.INK)
				h.cog(v,11,h.GOLD)
		var i := L.valve(s)
		if i>=0 and not (f.get("valves",0)&(1<<i)):
			var p: Vector2 = b.point(game,i)
			h.draw_circle(p,31,h.INK,false,9,true)
			h.draw_circle(p,31,h.MINT,false,4,true)
			h.draw_circle(p,13,h.INK)
			h.draw_circle(p,8,h.MINT)
	return [title,help]
