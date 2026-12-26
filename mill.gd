extends RefCounted
## Harbor's 32-tooth hub powers a row of four equal wheels. A clutch
## connects the last arbor to three pairs on separate levels. Each
## output drives a 16:22:16 take-off to the bobbin at the rear.
const S = preload("res://silk.gd")
const N = preload("res://north.gd")
const Metal = preload("res://metalwork.gd")
const GOLD := "d49747"
const BLUE := "10314b"
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const GAP := 2.4
const STEP := .54
const TURN := .23
const BEARING := PI/2+TURN
const PALETTE := ["17aaa3","f0bb65","a04138","629eae","70346c","59c0a8","ec9047","3262a1","e55041","6fcdcc","d79538","9c72be"]
var root: Node3D
var fixed := []
var drive_phase := 0.
var gears := []
var takeoffs := []
var rolls := []
var guides := []
var strands := []
var weights := []
var silks := []
var weave := -1
var meshes := {}
var patina := []
var lamps := []
var last_finish := -2.
var coupling: Node3D
var parts := []
var holding := 0
var shift_pair := 0
var seated := false
var threaded := 0
var lace_choice := {}
var refresh_at := 0
var pattern := -1
var previous := Vector2.ZERO

func eye(game,idx: int) -> Vector2:
	var spindle := idx if pattern%2==0 else 2-idx
	return spool(game,spindle)

func spool(game,spindle: int) -> Vector2:
	return game.screen_point(rolls[spindle].to_global(Vector3(0,2.99,0)))

func draw_thread(game,p: Vector2):
	if holding not in [4,5,6]: return
	if holding==4 and not seated:
		var seat := center(game,0)
		if seat.distance_to(Geometry2D.get_closest_point_to_segment(seat,previous,p))>46:
			previous = p
			return
		seated = true
		previous = seat
	var s = game.state
	if (holding==5 and pattern!=S.count(s)) or (holding in [4,6] and pattern!=s.silk.size()):
		holding = 0
		return
	# Consume crossings in order even when one mouse event spans both pins.
	while threaded<3:
		var pin := eye(game,threaded) if holding!=6 else center(game,threaded)
		var hit := Geometry2D.get_closest_point_to_segment(pin,previous,p)
		if pin.distance_to(hit)>33: break
		previous = hit
		threaded += 1
		game.play_sound(game.SEAT,-12.,pin.x)
	previous = p
	if holding==5 and threaded==3: refresh_choice(s)

func refresh_choice(s):
	var now := Time.get_ticks_msec()
	if now<refresh_at: return
	refresh_at = now+200
	lace_choice = S.lace_offer(s,pattern)

func lace_marks(h):
	var game = h.game
	if holding not in [4,5,6]: pattern = S.count(game.state)
	if holding==4:
		var hub := center(game,0)
		var first := eye(game,0)
		var u := hub.direction_to(first)
		h.draw_line(hub+19*u,first-18*u,h.GOLD if threaded else h.MINT,3,true)
		h.draw_line(clutch(game),hub+hub.direction_to(clutch(game))*19,h.GOLD,3,true)
	for j in 3:
		var p := eye(game,j)
		var on := holding in [4,5] and threaded>j
		var tint: Color = h.GOLD if j==0 and not on else h.MINT
		if on and j>0:
			var last := eye(game,j-1)
			h.draw_line(last.move_toward(p,17.),p.move_toward(last,17.),h.GOLD,4,true)
		h.draw_circle(p,16,tint if on else h.INK)
		h.ring(p,17,tint)
		h.label(p.x-16,p.y+6,str(j+1),16,h.INK if on else tint,true,32)
	if holding in [4,5]:
		var start := eye(game,threaded-1) if threaded else center(game,0)
		if start.distance_to(game.north.pointer)>18.:
			h.draw_line(start.move_toward(game.north.pointer,17.),game.north.pointer,h.GOLD,3,true)

static func origin() -> Vector3:
	return N.center(6)+X.rotated(UP,TURN)*12.8

func build(map):
	var c = map.city
	root = c.group(map,origin())
	var bed = c.group(root,Vector3.ZERO)
	var bridge = c.group(root,Vector3.ZERO)
	bridge.rotation.y = TURN
	# The rail ends underneath the last Harbor bearing. The overhanging
	# mill floor carries the outboard journals and the silk bobbins.
	c.box(bridge,Vector3(-6.2,-.49,0),Vector3(10.,.28,1.06),BLUE)
	for side in [-1,1]:
		c.box(bridge,Vector3(-6.2,-.38,side*.56),Vector3(10.,.15,.08),GOLD)
	for n in 4:
		var pos := X.rotated(UP,TURN)*(n-3)*3.2
		fixed.append(map.wheel(root,pos,32,c.BRASS if n%2 else c.COPPER))
		c.drum(bed,pos-UP*.23,.27,.24,GOLD)
		c.drum(bed,pos-UP*.83,.44,.40,BLUE)
		c.drum(bed,pos-UP,.50,.075,GOLD)
	map.Batch.bake_upright(bridge,c.metal)
	for layer in [[-.94,.52,11.,6.95,BLUE],[-.60,.16,11.25,7.2,GOLD],[-.435,.17,11.,7.0,"185053"]]:
		c.box(bed,Vector3(3.6,layer[0],-1.44),Vector3(layer[2],layer[1],layer[3]),layer[4])
	coupling = c.group(root,UP*.265)
	c.drum(coupling,Vector3.ZERO,.36,.13,BLUE)
	c.drum(coupling,UP*.08,.29,.03,GOLD)
	c.drum(bed,UP*.25,.11,.5,GOLD)
	for i in 3:
		var p := X*GAP*(i+1)
		var level := STEP*(i+1)
		for dx in [-GAP,0.]:
			var joint := Node3D.new()
			root.add_child(joint)
			joint.position = p+X*dx+UP*level
			joint.add_child(MeshInstance3D.new())
			joint.get_child(0).material_override = c.metal
			gears.append(joint)
		for j in 3:
			var base := p-Z*1.9*j
			c.drum(bed,base+UP*.86,.105,2.42,GOLD)
			c.drum(bed,base-UP*.23,.37,.24,BLUE)
			c.drum(bed,base-UP*.08,.34,.06,GOLD)
			if j:
				c.drum(bed,base+UP*.89,.14,1.88,BLUE)
				for height in [.06,1.60,1.81]:
					c.drum(bed,base+UP*height,.18,.076,GOLD)
			takeoffs.append(map.wheel(root,base+UP*2.16,22 if j==1 else 16,c.COPPER if j==1 else c.BRASS))
		var roll = c.group(root,p-Z*3.8+UP*2.16)
		var casting := Metal.new(true)
		var gold := Color("ffca67")
		var teal := Color("0a4653")
		casting.disk(.19,1.38,2.76,gold,24,true)
		for end in [.30,2.64]:
			casting.ring(.19,1.005,end,.13,teal,48)
			casting.ring(.945,1.025,end+.08,.03,gold,48)
			casting.ring(.19,.38,end+.093,.056,gold,24)
			casting.ring(.72,.75,end+.078,.026,Color("68ede3"),48)
			for j in 16:
				casting.bar(j*PI/8,.39,.71,.042,end+.082,.034,Color(GOLD),.125)
				casting.bar(j*PI/8,.805,.91,.056,end+.082,.034,gold)
		casting.shell([[.4,2.76,gold],[.33,2.85,gold],[.26,2.85,teal],[.15,2.98,Color("65efff")]],16)
		casting.disk(.15,2.99,.02,Color("a1f9ff"),16,true)
		casting.attach(roll,c.metal)
		rolls.append(roll)
		build_guide(c,bed,roll,i)
		silks.append([])
	# Carved enamel apron and brass rails.
	for side in [-1,1]:
		var x: float = 3.6+5.32*side
		c.box(bed,Vector3(x,-.30,-1.44),Vector3(.12,.10,6.88),GOLD)
		for z in [-4.68,1.8]:
			c.drum(bed,Vector3(x,-.10,z),.21,.30,BLUE)
			c.drum(bed,Vector3(x,.09,z),.24,.08,GOLD)
			c.drum(bed,Vector3(x,.24,z),.15,.22,"54ebed",.02)
	for z in [-4.71,1.81]:
		c.box(bed,Vector3(3.6,-.305,z),Vector3(10.24,.09,.10),GOLD)
		for k in 42:
			c.box(bed,Vector3(-1.32+.24*k,-.325,z+.18*signf(-z)),Vector3(.044,.05,.18),GOLD)
	for k in 3:
		var x := GAP*(k+1)
		c.box(bed,Vector3(x,-.324,-1.75),Vector3(1.75,.052,5.19),BLUE)
		for side in [-1,1]:
			c.box(bed,Vector3(x+side*.92,-.32,-1.75),Vector3(.045,.06,5.19),GOLD)
	# Pair of enamel clock towers supporting the back corners.
	for x in [-1.15,8.86]:
		var base := Vector3(x,-.35,-3.6)
		for course in [[.15,.64,.30,BLUE],[.36,.67,.12,GOLD],[1.04,.55,1.24,BLUE],[1.75,.62,.18,GOLD],[2.08,.44,.48,"54ebed"],[2.39,.64,.14,GOLD]]:
			c.drum(bed,base+UP*course[0],course[1],course[2],course[3],-1,12)
		c.drum(bed,base+UP*3.12,.62,1.32,"126378",.085,12)
		c.drum(bed,base+UP*3.88,.09,.20,GOLD)
		for k in 8:
			c.drum(bed,base+UP*1.39+Z.rotated(UP,k*PI/4)*.554,.047,1.94,GOLD,-1,8)
	for i in 9:
		var x := -1.2+i*1.2
		c.box(bed,Vector3(x,-1.16,2.02),Vector3(.82,.93,.21),BLUE)
		c.box(bed,Vector3(x,-1.17,2.14),Vector3(.48,.56,.035),"54ebed")
		c.box(bed,Vector3(x,-1.53,2.16),Vector3(.68,.07,.08),GOLD)
		c.box(bed,Vector3(x,-1.74,2.02),Vector3(.80,.22,.21),GOLD)
	map.Batch.bake_upright(bed,c.metal)
	for t in S.TEETH:
		for tint in [c.COPPER,c.BRASS]:
			meshes[[t,tint]] = c.castings(t*.05,t,N.FACE,tint,true,true)[0]

# A separate travelling eye feeds the front tangent of each reel.
# Each external gear pair reverses its input. Both take-off meshes
# together preserve that direction, so the feed side alternates.
func build_guide(c,bed,roll,i: int):
	var side := N.direction_at(6)*(1. if i%2==0 else -1.)
	var foot: Vector3 = roll.position+X*side+Z*.927-UP*2.16
	c.drum(bed,foot-UP*.22,.17,.26,BLUE)
	c.drum(bed,foot-UP*.06,.17,.06,GOLD)
	c.drum(bed,foot+UP*2.46,.054,4.98,GOLD)
	c.drum(bed,foot+UP*4.98,.097,.10,GOLD,.034)
	var guide = c.group(root,foot)
	var eyelet := Metal.new(true)
	eyelet.ring(.054,.119,0.,.18,Color(BLUE),12)
	for end in [-.108,.108]:
		eyelet.ring(.054,.144,end,.036,Color("ffca67"),12)
	eyelet.attach(guide,c.metal)
	var silk := Metal.new(true)
	silk.ring(.119,.13,0.,.077,Color("86fff8"),12)
	silk.bar(-PI/2*side,.12,1.,.052,0.,.05,Color("86fff8"))
	strands.append(silk.attach(guide,c.finish_for("54ebed")))
	var weight := Metal.new(true)
	weight.ring(.054,.154,-.35,.36,Color("ad5526"),16)
	for level in [-.50,-.35,-.20]:
		weight.ring(.154,.183,level,.077,Color("ffca67"),16)
	weights.append(weight.attach(guide,c.metal))
	guides.append(guide)

# The active band winds up from its lower edge. Merge finished bands
# only at a handoff. Each glass pattern controls the brocade highlights.
func thread(s,i: int,first: int,last: int) -> ArrayMesh:
	var m := Metal.new(true)
	for band in range(first,last):
		var y := (band-first)*.178
		var cells: Array = s.windows[s.Rounds.TOWNS[band%4]][(band/4+i)%4].cells
		m.ring(.19,.94,y+.012,.024,Color("edb963"),48)
		for j in 48:
			var a := TAU*j/48
			var b := TAU*(j+1)/48
			var c := Color(PALETTE[(band+i*4)%12])
			var mark := posmod(j+band*(i+1),8)
			if mark==0: c = s.Glass.COLORS[cells[j/6]]
			elif mark in [1,7]: c = c.lightened(.34)
			m.strip(m.radial(a,.927),m.radial(b,.927),.19,y+.101,.154,c)
	return m.bake()

func wind(s,c,n: int,fraction: float):
	for i in 3:
		if silks[i].is_empty():
			for index in 2:
				var reel := MeshInstance3D.new()
				rolls[i].add_child(reel)
				reel.material_override = c.metal
				silks[i].append(reel)
		var fixed_band: MeshInstance3D = silks[i][0]
		var live: MeshInstance3D = silks[i][1]
		if n!=weave:
			fixed_band.visible = n>0
			if n: fixed_band.mesh = thread(s,i,0,n)
			fixed_band.position.y = .42
			if n<12: live.mesh = thread(s,i,n,n+1)
			live.position.y = .42+n*.178
		live.visible = fraction>0.
		live.scale.y = maxf(.001,fraction)
		guides[i].position.y = rolls[i].position.y+.42+(n+fraction)*.178-.025
	weave = n

func sync(map,s):
	if s.movements<8:
		if root: root.visible = false
		weave = -1
		return
	if not root:
		build(map)
		for part in root.find_children("*","MeshInstance3D",true,false):
			if part.material_override is ShaderMaterial: patina.append(part)
			else: lamps.append(part)
	if holding in [5,7,9] and pattern!=S.count(s): holding = 0
	root.visible = true
	var a: float = map.sites[6].phase
	for wheel in fixed:
		a = map.city.mesh_phase(BEARING,a,32,32)
		wheel.rotation.y = fmod(a,TAU)
	drive_phase = a
	# The feed wheels stay keyed to Harbor. As each glass pane seats
	# the sleeping frame takes on more of its finished colour.
	if last_finish<1. or not S.open(s):
		var panes := 0
		for line in s.windows.values():
			for order in line: panes += s.Glass.panes(s,order)
		var amount := panes/128.
		if last_finish!=amount:
			for part in patina: part.set_instance_shader_parameter("gear_finish",amount)
			for part in lamps: part.visible = amount==1.
			last_finish = amount
	var n := S.count(s)
	var job := S.current(s)
	var program: Array = job.parts if job else (s.silk.back().parts if n==12 else s.shuttle)
	var travel: float = (s.shafts[4]-job.start) if job else 0.
	var fraction: float = travel/(job.finish-job.start) if job else 0.
	coupling.rotation.y = fmod(a,TAU)
	a = travel*N.direction_at(6)
	var open := S.open(s)
	for i in 3:
		guides[i].visible = open
		var order := i if n%2==0 else 2-i
		strands[i].visible = job and (job.laced or job.has("anchor") or (holding==5 and threaded>order))
		weights[i].visible = job and job.get("keeper",-1)==i
	if open: wind(s,map.city,n,fraction)
	elif weave>=0:
		for bands in silks:
			for band in bands: band.visible = false
		weave = -1
	for i in 3:
		var pair: int = program[i]
		var left: int = S.TEETH[pair-1]
		var right := 48-left
		if parts!=program:
			for side in 2:
				var w: Node3D = gears[2*i+side]
				w.visible = pair!=0
				if pair: w.get_child(0).mesh = meshes[[left,map.city.COPPER] if side==0 else [right,map.city.BRASS]]
		gears[2*i].rotation.y = fmod(a,TAU)
		a = map.city.mesh_phase(PI/2,a,left,right) if pair else 0.
		gears[2*i+1].rotation.y = fmod(a,TAU)
		# The driven wheel keys to its spindle at rest. Its tooth
		# offset belongs to the wheel, never to the shaft on a swap.
		a -= map.city.mesh_phase(PI/2,0.,left,right) if pair else 0.
		var b := a
		for j in 3:
			if j==1: b = map.city.mesh_phase(PI,b,16,22)
			if j==2: b = map.city.mesh_phase(PI,b,22,16)
			takeoffs[3*i+j].rotation.y = fmod(b,TAU)
		rolls[i].rotation.y = fmod(a,TAU)
	if parts!=program: parts = program.duplicate()

const PAIRS := ["Empty","16 → 32","24 → 24","32 → 16"]
const RATIO := ["—","Half","Equal","Double"]
var inside := false
const GLASS := Rect2(44,101,382,50)
var return_town := 8

func mark(game) -> Rect2:
	var p: Vector2 = game.screen_point(origin()+X*2.4+UP*2)
	return Rect2(p-Vector2(77,85) if game.state.Air.open(game.state) else p-Vector2(77,-47),Vector2(154,46))

func tray(i: int) -> Rect2:
	return Rect2(312+(i-1)*222,606,212,70)

func center(game,i: int) -> Vector2:
	return game.screen_point(origin()+X*(i+.5)*GAP+UP*STEP*(i+1))

func clutch(game) -> Vector2:
	return game.screen_point(origin()-X.rotated(UP,TURN)*3.2)

func slot_at(game,p: Vector2) -> int:
	for i in 3:
		if center(game,i).distance_to(p)<66: return i
	return -1

func press(game,p: Vector2):
	if not inside: return false
	var s = game.state
	if not S.open(s) and GLASS.has_point(p):
		holding = 8
		return true
	if keeper(s).distance_to(p)<=32 and not S.can_balance(s):
		var offer := S.upshift_offer(s)
		if offer:
			holding = 9
			shift_pair = offer.pair
			pattern = S.count(s)
			return true
	if S.can_balance(s) and keeper(s).distance_to(p)<=32:
		holding = 7
		pattern = S.count(s)
		return true
	if S.can_thread(s):
		pattern = S.count(s)
		if eye(game,0).distance_to(p)<=33:
			holding = 5
			lace_choice = {}
			refresh_at = 0
			previous = p
			threaded = 1
			return true
	if S.editable(s):
		if S.count(s)>0 and s.shuttle[0] and center(game,0).distance_to(p)<=33 and can_trace(s):
			holding = 6
			pattern = s.silk.size()
			threaded = 1
			previous = p
			return true
		for i in range(1,4):
			if tray(i).has_point(p): holding = i
		if S.open(s) and clutch(game).distance_to(p)<52:
			holding = 4
			seated = false
			previous = p
			pattern = s.silk.size()
			threaded = 0
	return true

func release(game,p: Vector2):
	var armed: int = lace_choice.get("pair",0)
	draw_thread(game,p)
	var pair := holding
	holding = 0
	var slot := slot_at(game,p)
	var s = game.state
	var changed := false
	if pair==8:
		if GLASS.has_point(p):
			game.north.selected = return_town
			game.north.frame(game,true,true,false,true,true)
		return
	if pair==9:
		changed = clutch(game).distance_to(p)<=48 and S.upshift(s,pattern,shift_pair)
	elif pair==7:
		changed = S.balance(s,pattern,spool_at(game,p))
	elif pair==5:
		if threaded==3 and eye(game,2).distance_to(p)<=44:
			changed = S.thread_running(s,pattern)
		elif threaded==3 and armed and clutch(game).distance_to(p)<=48:
			changed = S.lace_and_shift(s,pattern,armed)
	elif pair==6:
		if threaded==3 and slot==2 and S.editable(s):
			var parts_to_fit := S.card(pattern,s.shuttle[0])
			if not S.fault(pattern,S.speed(parts_to_fit)):
				s.shuttle.assign(parts_to_fit)
				changed = true
	elif pair==4:
		if slot==0: changed = S.engage(s)
		elif seated and threaded==3 and eye(game,2).distance_to(p)<=44:
			changed = S.engage(s,true)
	elif slot>=0: changed = S.set_pair(s,slot,pair)
	if changed:
		game.play_sound(game.LATCH if pair==7 else game.SEAT,-8.,p.x)
		game.save()

func can_trace(s) -> bool:
	var page: int = s.silk.size()
	var card := S.card(page,s.shuttle[0])
	return card!=s.shuttle and not S.fault(page,S.speed(card))

func preview(h,s,page: int) -> int:
	h.panel(44,169,305,155,h.INK,h.EDGE,12)
	h.label(57,198,"Pair 1",16,h.WHITE,true)
	h.label(122,198,"N·m",15,h.WHITE,false,53)
	h.label(176,198,"Full load",15,h.WHITE,false,78)
	h.label(254,198,"Threaded",15,h.MINT,false,88)
	var table := S.comparison(s,page)
	for i in range(1,4):
		var row: Dictionary = table.rows[i]
		var y := 198+i*35
		var tint: Color = h.GOLD if s.shuttle[0]==i else h.MINT
		h.label(57,y,RATIO[i],16,tint,true)
		if row.is_empty():
			h.label(138,y,"Above double speed",16,h.FAINT,false,198)
			continue
		h.label(122,y,"%.1f"%row.load,16,h.WHITE,false,53)
		for k in 2:
			var x := 176+78*k
			var seconds: float = row.seconds[k]
			var best: bool = table.best[k]==i
			if best: h.draw_rect(Rect2(x+11,y+5,56,2),h.MINT)
			var label := "%.1f s"%seconds if is_finite(seconds) else ("—" if k else "Stalled")
			h.label(x,y,label,16,h.MINT if best else h.WHITE,best,78)

	return table.best[1]

func overlay(h) -> Array:
	var game = h.game
	var s = game.state
	var map = game.north
	var current := S.current(s)
	var n := S.count(s)
	var page: int = s.silk.size()
	var enabled := S.editable(s)
	var loose := S.can_thread(s)
	var offer := S.upshift_offer(s) if current and (holding==9 or (not holding and not S.can_balance(s))) else {}
	var job: Dictionary = {} if enabled else s.silk.back()
	var plan: Array = s.shuttle if enabled else job.parts
	var rates := S.speed(plan)
	var selected := page if enabled else page-1
	var feeds: Array = S.FEEDS[selected]
	var target := slot_at(game,map.pointer)
	var fault := S.fault(selected,rates)
	var title := "Drag gear pairs onto the three numbered shafts"
	var help := "Match the three speeds in the ratio above   •   Each pair drives the next"
	var now := "East silk mill"
	var load := S.load_for(selected,rates)
	var best := N.forecast(s,1,load)
	var preparing := not S.open(s)
	var ready: bool = not preparing and enabled and not fault and best.x>load and s.brass>=S.price(selected)
	if current:
		var fill: float = (s.shafts[4]-current.start)/(current.finish-current.start)
		now = "%s   •   %d%%   •   %.1f N·m"%[S.TITLES[n],floori(fill*100),current.load]
		h.draw_rect(Rect2(85,154,300,5),h.EDGE)
		h.draw_rect(Rect2(85,154,300*fill,5),h.MINT)
	if preparing:
		var panes := 0
		for line in s.windows.values():
			for ring in line: panes += s.Glass.panes(s,ring)
		h.draw_rect(Rect2(85,154,300,5),h.EDGE)
		h.draw_rect(Rect2(85,154,300.*panes/128.,5),h.GOLD)
		now = "← Glassworks   •   %d / 128 panes"%panes
	h.panel(44,101,382,50,h.INK,h.GOLD if preparing else h.EDGE,12)
	h.label(44,134,now,20,h.GOLD,true,382)
	var stage := "Plan" if preparing else "Next" if current else "Weave"
	if not enabled: stage = "Queued" if page>n+1 else ("Weaving" if current else "Complete")
	h.panel(833,101,404,50,h.INK,h.EDGE,12)
	h.label(833,133,"%s   •   %s   •   %d ∶ %d ∶ %d"%[stage,S.TITLES[selected],feeds[0],feeds[1],feeds[2]],18,h.WHITE,true,404)
	var rpm: float = s.speed*s.ratio(s.drive)*s.gearing(s.couplings[4])*60/TAU
	if current:
		var spinning := S.speed(current.parts)
		for i in 3:
			var x := 447+i*125
			h.panel(x,101,117,50,h.INK,h.EDGE,11)
			h.label(x,132,"%.1f rpm"%(rpm*spinning[i]),16,h.MINT,false,117)
	if n==12:
		return ["Twelve silks woven   •   Harbor restored","Northern bearing drag reduced by another 18% of its original value"]
	if holding==5 and loose:
		if threaded==3:
			refresh_choice(s)
			if lace_choice:
				lace_marks(h)
				return pull_marks(h,n)
		thread_prompt(h,current,172)
		var when := "now" if S.can_lace(s) else "after one wrap"
		return [S.TITLES[n]+"   •   Trace reels 1 → 2 → 3","Release on 3 for 60% less tension "+when+"   •   Elsewhere cancels"]
	for i in 3:
		var pos := center(game,i)
		var color: Color = h.GOLD if not plan[i] else h.MINT
		if enabled:
			if loose and not holding and not plan[0]:
				h.panel(pos.x-32,pos.y-13,64,26,h.INK,h.EDGE,8)
				h.label(pos.x-32,pos.y+5,"Shaft %d"%(i+1),14,h.FAINT,false,64)
			else:
				h.draw_circle(pos,18,h.INK)
				h.ring(pos,18,color)
				h.label(pos.x-16,pos.y+6,str(i+1),17,color,true,32)
			if holding in [1,2,3,4] and (holding!=4 or i==0): h.ring(pos,49,h.MINT if target==i else h.GOLD)
		var x := pos.x-57
		h.panel(x,529,114,67,h.INK,h.EDGE,13)
		h.label(x,554,PAIRS[plan[i]],17,color,true,114)
		h.label(x,580,("×%s"%String.num(rates[i],3)) if rates[i] else "—",17,h.WHITE,false,114)
	if enabled:
		var suggested := preview(h,s,page)
		if plan[0]: suggested = 0
		if n and plan[0] and can_trace(s):
			title = "Drag from shaft 1 through 2 to 3 to fit the pattern"
			help = "Keep the first pair to set the speed   •   Release on 3"
			if holding==6:
				for j in threaded:
					var a := center(game,j)
					var b: Vector2 = center(game,j+1) if j+1<threaded else map.pointer
					var u := a.direction_to(b)
					if a.distance_to(b)>40: h.draw_line(a+19*u,b-19*u,h.GOLD,4,true)
					h.ring(a,21,h.GOLD)
		elif n and not plan[0]:
			title = "Choose a first pair, then trace 1 → 2 → 3"
		elif n and S.speed(S.card(page,plan[0])).max()>2.:
			title = "Above double speed   •   Slow the first pair"
		if suggested:
			help = "Start with %s on shaft 1 for the quickest threaded weave"%RATIO[suggested]
		for i in range(1,4):
			var box := tray(i)
			var tint: Color = h.GOLD if holding==i or box.has_point(h.mouse) else h.MINT
			h.panel(box.position.x,606,212,70,h.INK,tint,12)
			if i==suggested:
				h.draw_rect(Rect2(box.position.x+24,606,164,4),h.MINT)
			var x := box.position.x
			var r := float(S.TEETH[i-1])*.67
			h.cog(Vector2(x+35,641),r,h.GOLD)
			h.cog(Vector2(x+68,641),32-r,h.MINT)
			h.label(x+91,636,RATIO[i],19,h.WHITE,true,116)
			h.label(x+91,660,PAIRS[i],15,h.FAINT,false,116)
		var p := clutch(game)
		if ready and holding not in [5,9] and not offer:
			h.ring(p,44,h.GOLD)
			if holding!=4 or not seated:
				h.panel(p.x-71,p.y-86,142,35,h.INK,h.GOLD,11)
				h.label(p.x-71,p.y-62,"Clutch → 1",17,h.GOLD,true,142)
		if holding in [1,2,3,4]:
			if holding==4 and seated and ready:
				lace_marks(h)
			else:
				map.arrow(h,p if holding==4 else tray(holding).get_center(),map.pointer)
		if not rates.has(0.) and holding!=6:
			title = "Load %.1f / %.1f N·m   •   %.0f shaft turns   •   %dk brass"%[load,best.x,S.turns(selected,rates),S.price(selected)/1000]
			if fault: help = fault
			elif load>=best.x: help = "Too heavy   •   Slow the first pair or press X for torque"
			elif s.brass<S.price(selected): help = "Waiting for brass"
			else:
				var seconds := S.estimate(s,selected,rates,load)
				help = "Clutch → shaft 1 → reels 1–3"
				if is_finite(seconds):
					help += "   •   %.1f s threaded"%S.threaded_time(s,selected,rates,load,seconds)
				else: help += "   •   Press 1 to carry this load"
				if holding==4 and seated:
					title = "Release on shaft 1 or continue through the reels"
					help = "Trace 1 → 2 → 3 for 60% less tension after one wrap"
					if threaded==3:
						title = "Release on reel 3 to "+("queue" if current else "start")+" threaded"
						help = "Release away from the reels and shaft 1 to cancel"
	else:
		if page>n+1:
			title = S.TITLES[selected]+" queued   •   Automatic handoff"
			help = "Thread set   •   Tension falls after its first wrap" if job.has("anchor") else "The shaft will engage the next set when the silk is wound"
		else:
			title = "Weaving the final silk"
			help = "Finish Aurora to open the Silk fleet"
	if preparing:
		if not fault:
			help = "Gears fitted   •   Engage the clutch after the last pane seats"
		elif rates.has(0.):
			help = "Match the three reel speeds while the glass fires   •   Fitting is free"
	if current and not current.laced and holding in [0,5]:
		var y := 335 if enabled else 200
		if loose:
			thread_prompt(h,current,y)
			if not ready and (not enabled or not plan[0]):
				title = "Drag across the top reels   •   1 → 2 → 3"
				help = "Release on 3 for 60% less tension "+("now" if S.can_lace(s) else "after the first wrap")
		else:
			var speeds := S.speed(current.parts)
			var wrap := clampf((s.shafts[4]-current.start)*speeds.max()/TAU,0.,1.)
			var points := wrap_arc(game,speeds.find(speeds.max()),wrap)
			if wrap>.001:
				h.draw_polyline(points,h.INK,6,true)
				h.draw_polyline(points,h.MINT,3,true)
			h.draw_circle(points[-1],6,h.INK)
			h.draw_circle(points[-1],4,h.GOLD)
			h.panel(44,y,305,60,h.INK,h.EDGE,12)
			var tip := "Thread set   •   −60% after one wrap"
			h.label(44,y+25,tip,15,h.WHITE,false,305)
			h.draw_rect(Rect2(69,y+40,255,5),h.EDGE)
			h.draw_rect(Rect2(69,y+40,255*wrap,5),h.MINT)
	if current and current.has("keeper"):
		h.ring(spool(game,current.keeper),22,h.GOLD)
	elif S.can_balance(s) and holding in [0,7]:
		balance_marks(h,s)
		if not holding and (not enabled or not plan[0]):
			title = "Drag the weight to a reel to ease the load"
			help = "The weight halves that reel’s tension for the rest of this silk"
	if offer or holding==9:
		if holding==9 and offer.get("pair",0)!=shift_pair:
			return ["Shift unavailable   •   Release to cancel","The current weave will keep its ratio"]
		if offer:
			shift_marks(h,s,offer)
			if not holding and (not enabled or not plan[0]):
				title = "Drag the gold cog to the clutch   •   Save ~%.0f s"%(offer.now-offer.after)
				help = "Use %.1f N·m of spare torque to speed up %s"%[offer.load-current.load,S.TITLES[n]]
			if holding==9:
				title = "Release on the clutch to speed up "+S.TITLES[n]
				help = "More torque goes to the reels   •   Release elsewhere to cancel"
	if current and not holding:
		var tip := S.drive_tip(s)
		if tip:
			help = "%s   •   Max %.1f → %.1f N·m   •   Steady %.1f → %.1f rpm"%[N.ACTIONS[tip.shift],tip.before.x,tip.after.x,tip.before.y,tip.after.y]
			return [title,help,tip.shift]
	return [title,help]

func pull_marks(h,n: int) -> Array:
	var hub := clutch(h.game)
	var p: Vector2 = h.game.north.pointer
	var on := p.distance_to(hub)<=48
	var reel := eye(h.game,2).distance_to(p)<=44
	var tint: Color = h.MINT if on else h.GOLD
	var pick := lace_choice
	h.ring(hub,44,tint)
	h.panel(hub.x-89,hub.y-90,178,34,h.INK,tint,10)
	h.label(hub.x-89,hub.y-67,"Release to shift" if on else "Pull to clutch",16,tint,true,178)
	var light := S.torque(h.game.state)*.4
	h.panel(44,172,320,155,h.INK,h.EDGE,12)
	h.label(44,202,S.TITLES[n]+"   •   Choose where to release",17,h.GOLD,true,320)
	h.label(53,233,"Drop",15,h.FAINT,false,137)
	h.label(190,233,"Load",15,h.FAINT,false,85)
	h.label(275,233,"Time left",15,h.FAINT,false,82)
	for i in 2:
		var y := 267+i*36
		var active: bool = on if i else reel
		var color: Color = h.MINT if active else h.WHITE
		h.label(53,y,"Clutch · "+RATIO[pick.pair] if i else "Reel 3",16,color,active,137)
		h.label(190,y,"%.1f N·m"%(pick.load if i else light),16,color,false,85)
		h.label(275,y,"%.1f s"%(pick.after if i else pick.now),16,color,false,82)
	return ["Release on reel 3 to free torque or on the clutch to weave faster","The clutch uses %.1f N·m more to save %.1f s   •   Elsewhere cancels"%[pick.load-light,pick.now-pick.after]]

# The tip is keyed to the fastest rotating flange. Trace the already
# wound part backwards from that tip, following the projected rim.
func wrap_arc(game,i: int,wrap: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var steps := maxi(1,ceili(wrap*48))
	var angle := TAU*wrap*N.direction_at(6)*(-1 if i%2==0 else 1)
	for step in steps+1:
		var offset := Z.rotated(UP,angle*(float(step)/steps-1.))
		points.append(game.screen_point(rolls[i].to_global(UP*2.75+offset*1.075)))
	return points

func thread_prompt(h,current: Dictionary,y: int):
	var game = h.game
	var s = game.state
	var map = game.north
	lace_marks(h)
	var early := not S.can_lace(s)
	var guide := "Thread now   •   Catch on first wrap" if early else "Trace reels 1 → 2 → 3"
	for i in [1,2]:
		if holding==5 and threaded>i: continue
		var a := eye(game,i-1)
		var b := eye(game,i)
		map.arrow(h,a.move_toward(b,22.),b.move_toward(a,23.),h.GOLD,false)
	if holding==5 and threaded==3:
		guide = "Release on 3" if eye(game,2).distance_to(map.pointer)<=44 else "Return to 3 or release to cancel"
	var now := S.time_left(s,current,current.load)
	var after := S.time_left(s,current,.4*current.load)
	if early and is_finite(now) and is_finite(after):
		# Only the turns beyond the catch benefit from lower tension.
		var anchor: float = current.start+TAU/S.speed(current.parts).max()
		var full: float = (anchor-s.shafts[4])/(current.finish-s.shafts[4])
		after = lerpf(after,now,full)
	var detail := "Check the drive gear"
	if is_finite(now) and is_finite(after):
		detail = "Remaining   •   ~%.0f s → ~%.0f s"%[ceilf(now),ceilf(after)]
	h.panel(44,y,305,83,h.INK,h.GOLD,12)
	h.label(44,y+23,guide,15,h.GOLD,false,305)
	h.label(44,y+45,"%.1f → %.1f N·m   •   −60%%"%[current.load,.4*current.load],15,h.MINT,false,305)
	h.label(44,y+67,detail,15,h.WHITE,false,305)

func keeper(s) -> Vector2:
	return Vector2(85,379 if S.editable(s) else 229)

func spool_at(game,p: Vector2) -> int:
	for i in 3:
		if spool(game,i).distance_to(p)<44: return i
	return -1

func balance_marks(h,s):
	var game = h.game
	var from := keeper(s)
	var p: Vector2 = game.north.pointer
	var target := spool_at(game,p) if holding==7 else -1
	var tip := "Pull the weight to a reel"
	var rates := S.speed(S.current(s).parts)
	var detail := "Any reel saves the same torque"
	if rates.max()!=rates.min():
		detail = "Best saving   •   %.1f N·m"%S.relief(s,rates.find(rates.max()))
	if holding==7:
		if from.distance_to(p)>28: game.north.arrow(h,from,p,h.GOLD,false)
		if target>=0:
			var load: float = S.torque(s)
			tip = "%.1f → %.1f N·m"%[load,load-S.relief(s,target)]
			detail = "Release to ease reel %d"%(target+1)
	h.panel(44,from.y-39,305,78,h.INK,h.GOLD,15)
	h.label(119,from.y-6,tip,16,h.GOLD,true,216)
	h.label(119,from.y+20,detail,14,h.WHITE,false,216)
	for i in 3:
		var at := spool(game,i)
		var tint: Color = h.GOLD if target==i else h.MINT
		h.ring(at,32,tint)
		h.panel(at.x-50,at.y+35,100,30,h.INK,tint,10)
		h.label(at.x-50,at.y+56,"−%.1f N·m"%S.relief(s,i),15,tint,false,100)
	if holding==7:
		h.ring(from,28,h.EDGE)
		from = p
	h.draw_circle(from,28,h.INK)
	h.ring(from,28,h.GOLD)
	h.draw_circle(from+Vector2.UP*9,7,h.GOLD,false,4,true)
	h.draw_colored_polygon(PackedVector2Array([from+Vector2(-10,-4),from+Vector2(10,-4),from+Vector2(16,13),from+Vector2(-16,13)]),h.GOLD)

func shift_marks(h,s,offer: Dictionary):
	var from := keeper(s)
	var hub := clutch(h.game)
	var p: Vector2 = h.game.north.pointer
	var on := holding==9 and p.distance_to(hub)<=48
	var tint: Color = h.MINT if on else h.GOLD
	var job := S.current(s)
	h.panel(44,from.y-43,305,86,h.INK,tint,14)
	h.cog(from,24,tint)
	h.label(119,from.y-18,"Now   •   %s → %s"%[RATIO[job.parts[0]],RATIO[offer.pair]],16,tint,true,218)
	h.label(119,from.y+5,"%.1f → %.1f N·m"%[job.load,offer.load],15,h.MINT,false,218)
	h.label(119,from.y+28,"~%.0f s → ~%.0f s left"%[ceilf(offer.now),ceilf(offer.after)],15,h.WHITE,false,218)
	h.ring(hub,44,tint)
	h.panel(hub.x-89,hub.y-90,178,34,h.INK,tint,10)
	h.label(hub.x-89,hub.y-67,"Release to shift" if on else "Drag cog to clutch",16,tint,true,178)
	if holding==9:
		if from.distance_to(p)>30: h.game.north.arrow(h,from,p,tint,false)
		h.cog(p,21,tint)
