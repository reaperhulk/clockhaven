extends RefCounted
const P = preload("res://peal.gd")
const M = preload("res://metalwork.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const GOLD := Color("f9b953")
const BLUE := Color("132843")
const SEA := Color("0d716c")
const IVORY := Color("fff3bf")
const TEAL := Color("54ffde")
const PAINT := [Color("008878"),Color("aa4532"),Color("4556aa"),Color("924a88"),Color("106a90")]
const LINK := Rect2(449,584,382,64)
const PITCH := 3.4
const FACE := 5.82
var inside := false
var wide := false
var focus := 0
var root: Node3D
var drums := []
var cache := {}
var held := -1
var stage := -1
var notice := ""
var until := 0
var players := []
var beat := -1
var heard := -1
var draft := 0
var previous := Vector2.ZERO
const STRIP := Rect2(891,473,306,88)
const SWEEP := 14

var rotating := []
var batches := []

func ungroup():
	for batch in batches:
		batch.enable(false)
		batch.free()
	batches.clear()

func axis(map,i: int) -> Vector3:
	return map.gallery.axis(map,i*6+5)+X*6.4

func gear(map,p: Vector3,t: int,brass: bool):
	var c = map.city
	var wheel = map.wheel(root,p,t,c.BRASS if brass else c.COPPER)
	wheel.get_child(0).material_override = map.junction.lighting
	map.junction.attach(wheel,Vector3.ZERO,map.junction.witness(t))
	rotating.append(wheel)
	return wheel

func wheel_face(i: int) -> Mesh:
	var m := M.new(true)
	var enamel: Color = PAINT[i]
	m.shell([[.2,-.46,BLUE],[.9,-.36,GOLD],[1.32,-.28,enamel],[2.3,-.23,GOLD],[2.49,-.12,BLUE],[2.49,-.03,GOLD],[2.42,0.,BLUE]],48)
	m.disk(2.425,-.017,.034,BLUE,48,true)
	m.ring(.62,1.53,.022,.04,enamel,48)
	m.ring(.5,.64,.038,.08,GOLD,32)
	m.ring(1.48,1.57,.048,.055,GOLD,48)
	m.ring(2.32,2.38,.036,.06,GOLD,48)
	m.shell([[.53,0.,GOLD],[.44,.16,BLUE],[.3,.22,GOLD],[.18,.37,IVORY],[0.,.41,TEAL]],24)
	for j in 12:
		var a := PI/2-j*P.STEP
		m.bar(a,.78,1.42,.09,.069,.045,GOLD,.15)
		m.bar(a+.13,.68,1.19,.057,.072,.044,IVORY,.18)
		m.bar(a+P.STEP*.5,1.54,2.35,.045,.045,.072,GOLD)
		for k in 4: m.bar(a+P.STEP*k/4.,2.38,2.47,.04,.035,.043,IVORY if k else GOLD)
		var first := m.vertices.size()
		m.ring(.14,.246,.063,.109,GOLD if j%2==0 else TEAL,16)
		for k in range(first,m.vertices.size()): m.vertices[k] += Z.rotated(U,a)*1.95
	return m.bake()

func stamp(accent: bool):
	var m := M.new(true)
	m.disk(.133,.19,.38,GOLD,12,true)
	m.disk(.193,.348,.094,BLUE,16,true)
	m.disk(.166,.414,.065,IVORY if accent else TEAL,16,true)
	return m.bake()

func bell(i: int):
	var m := M.new()
	m.shell([[.81,.028,BLUE],[.868,-.014,GOLD],[.868,.087,IVORY],[.68,.223,GOLD],[.5,.65,GOLD],[.467,.978,PAINT[i]],[.26,1.146,GOLD],[.124,1.16,BLUE],[.12,1.43,GOLD]],32)
	m.ring(.705,.81,.155,.072,PAINT[i],32)
	m.ring(.461,.553,.804,.081,GOLD,32)
	for j in 12: m.bar(j*TAU/12,.475,.537,.06,.91,.207,IVORY)
	return m.bake()

func post(c,parent,p: Vector3,top: float):
	c.drum(parent,p+U*((top+2.85)*.5),.155,top-2.85,GOLD)
	c.drum(parent,p+U*3.04,.344,.36,BLUE)
	c.drum(parent,p+U*3.26,.267,.093,GOLD)

# Four equal meshes join each pair of drums. The shallow bend absorbs
# variations in gallery spacing without stretching a single pitch circle.
func join(map,i: int,frame) -> Array:
	var train := []
	var a := axis(map,i-1)
	var step := (axis(map,i)-a)/4.
	var bias := step.cross(U).normalized()*sqrt(PITCH*PITCH-step.length_squared())
	var last := a
	for j in range(1,5):
		var pos := a+step*j+bias*mini(j,4-j)
		var part = gear(map,pos+U*5.,34,j%2==0)
		train.append(part)
		if j<4: post(map.city,frame,pos,5.15)
		var bridge = map.city.box(frame,(last+pos)*.5+U*2.86,Vector3(.69,.32,3.44),SEA)
		bridge.rotation.y = atan2(pos.x-last.x,pos.z-last.z)
		last = pos
	return train

func build(map,s,i: int):
	var c = map.city
	var p := axis(map,i)
	var frame = c.group(root,Vector3.ZERO)
	var k: int = s.fleet.peal.gears[i]
	var t: int = s.Cross.TEETH[k]
	var start := p-X*6.4
	var mid := p-X*3.2
	var first = gear(map,start+U*3.74,t,true)
	var second = gear(map,mid+U*3.74,64-t,false)
	var third = gear(map,mid+U*4.36,32,true)
	var fourth = gear(map,p+U*4.36,32,false)
	var top: float = map.span.level(i*10+9)+.30
	c.drum(frame,start+U*(3.82+top)*.5,.121,3.82-top,GOLD)
	c.box(frame,mid+U*3.4,Vector3(6.4,.18,.69),SEA)
	c.box(frame,mid+U*3.51,Vector3(6.4,.05,.49),GOLD)
	post(c,frame,mid,4.61)
	post(c,frame,p,5.65)
	c.drum(frame,p+U*4.68,.353,.18,BLUE)
	c.drum(frame,p+U*4.68,.366,.04,GOLD)
	var train := join(map,i,frame) if i else [gear(map,p+U*5.,34,true)]
	var drum = c.group(root,p+U*FACE)
	map.junction.attach(drum,Vector3.ZERO,wheel_face(i))
	if not cache:
		for j in 2: cache[j] = stamp(j==0)
	var pins := []
	for j in 12:
		var pos := Z.rotated(U,PI/2-j*P.STEP)*1.95
		pins.append(map.junction.attach(drum,pos,cache[j%2]))
	var tower := p+X*4.5
	c.box(frame,p+X*2.43+U*2.86,Vector3(4.92,.32,.68),GOLD)
	c.drum(frame,tower+U*3.,1.55,.49,BLUE)
	c.drum(frame,tower+U*3.29,1.42,.17,GOLD)
	c.drum(frame,tower+U*4.52,1.24,2.35,PAINT[i])
	for j in 12:
		var a := TAU*j/12
		var foot := tower+Z.rotated(U,a)*1.235
		c.drum(frame,foot+U*4.55,.077,2.35,GOLD)
	for y in [3.51,5.56,5.81]: c.drum(frame,tower+U*y,1.42,.12,GOLD)
	for side in [-1,1]:
		var col: Vector3 = tower+Z*side*1.13
		c.drum(frame,col+U*6.87,.11,2.12,SEA)
		for y in [5.96,7.76]: c.drum(frame,col+U*y,.18,.18,GOLD)
	c.box(frame,tower+U*7.887,Vector3(.38,.21,2.68),GOLD)
	map.junction.attach(root,tower+U*6.42,bell(i))
	var rocker = c.group(root,p+U*6.48+X*2.925)
	c.drum(frame,p+X*2.925+U*4.73,.128,3.61,SEA)
	c.box(rocker,-X*.11,Vector3(1.40,.115,.112),GOLD)
	var weight = c.group(rocker,X*.223)
	c.drum(weight,Vector3.ZERO,.092,.217,TEAL)
	for side in [-1,1]: c.drum(weight,U*.105*side,.104,.039,GOLD)
	c.drum(rocker,-X*.81-U*.13,.116,.35,IVORY)
	c.drum(rocker,X*.596+U*.097,.103,.106,BLUE)
	map.Batch.bake_upright(frame,c.metal)
	var seal = c.group(root,tower+U*3.59)
	var band := M.new(true)
	for j in 11: band.ring(1.23,1.34,.16*j,.089,IVORY if j%3==0 else GOLD,32)
	band.attach(seal,c.metal)
	drums.append({"input":first,"idler":second,"driver":third,"output":fourth,"teeth":t,"train":train,"wheel":drum,"pins":pins,"rocker":rocker,"weight":weight,"seal":seal,"mask":-1})

func sync(map,s):
	if not P.open(s) or not P.built(s):
		if root:
			ungroup()
			rotating.clear()
			root.queue_free()
			root = null
			drums.clear()
		return
	if not root: root = map.city.group(map,Vector3.ZERO)
	# Reassigning the transform dirties every descendant, including
	# Eastworks, the Crown Line and the entire Skybridge network.
	var origin: Vector3 = map.span.root.position
	if root.position!=origin: root.position = origin
	while drums.size()<P.built(s): build(map,s,drums.size())
	var phase := P.phase(s)
	var link = null
	var angle := 0.
	for i in drums.size():
		var d: Dictionary = drums[i]
		var input: float = map.span.gears[9+10*i].phase
		d.input.rotation.y = fmod(input,TAU)
		var mid: float = map.city.mesh_phase(PI/2,input,d.teeth,64-d.teeth)
		d.idler.rotation.y = fmod(mid,TAU)
		d.driver.rotation.y = fmod(mid,TAU)
		var output: float = map.city.mesh_phase(PI/2,mid,32,32)
		d.output.rotation.y = fmod(output,TAU)
		# A friction collar takes the already normalized output. Its
		# upper half is keyed to the shared train at the mesh phase.
		for gear in d.train:
			if link:
				var step: Vector3 = gear.position-link.position
				angle = map.city.mesh_phase(atan2(step.x,step.z),angle,34,34)
			else: angle = output
			gear.rotation.y = fmod(angle,TAU)
			link = gear
		d.phase = angle
		d.wheel.rotation.y = fmod(phase,TAU)
		var mask := P.voice(s,i)
		if mask!=d.mask:
			for j in 12: d.pins[j].visible = bool(mask&(1<<j))
			d.mask = mask
		var current := roundi(phase/P.STEP)
		var offset := absf(phase-current*P.STEP)
		d.rocker.rotation.z = -.13*(1.-smoothstep(.137,.213,offset)) if mask&(1<<posmod(current,12)) else 0.
		var travel := 0.
		if P.active(s) and P.row(s)==i and s.fleet.peal.assisted:
			var remaining: float = s.fleet.peal.stop*s.Rime.ratio(s)-phase
			travel = smoothstep(0.,.24,minf(phase-s.fleet.peal.engaged_at,remaining))
		d.weight.position.x = .223+.163*travel
		var levels := int((P.count(s)+4-i)/5)
		var extra := P.progress(s) if P.active(s) and i==P.row(s) and P.count(s)<P.SIZE else 0.
		d.seal.visible = levels+extra>0.
		d.seal.scale.y = maxf(.001,(levels+extra)/P.SCORES)

	if inside and wide and drums.size()==P.ROWS:
		if not batches: batches = map.Instances.districts(map,rotating,true)
		for batch in batches: batch.sync_group(true)
	elif batches: ungroup()

func sound(g,i: int,j: int):
	if g.state.muted: return
	g.chamber.feature()
	# Keep separate tails so a light offbeat cannot lower the volume
	# of a strong strike that is still ringing.
	# A gold hammer excites the upper octave as well as the body.
	while players.size()<15:
		var channel := AudioStreamPlayer.new()
		channel.bus = g.effects_bus
		channel.stream = g.BELL if players.size()<10 else preload("res://audio/sky_bell0.wav")
		channel.max_polyphony = 2
		channel.volume_db = -14. if players.size()<5 else -20.
		channel.pitch_scale = pow(2.,P.NOTES[players.size()%5]/12.)
		g.add_child(channel)
		players.append(channel)
	players[i+5*(j%2)].play()
	if j%2==0: players[10+i].play()

func tick(g,delta: float):
	var s = g.state
	if not inside:
		beat = -1
		heard = -1
		return
	var n := P.count(s)
	if n!=heard:
		if heard>=0 and n>heard: g.play_sound(g.LATCH,-10.)
		heard = n
		if not wide and focus!=P.row(s): g.north.view_belfry(g)
	var now := floori(P.phase(s)/P.STEP)
	if P.active(s) and beat>=0 and now>beat and delta>0 and delta<.18:
		for index in range(maxi(beat+1,now-1),now+1):
			var j := posmod(index,12)
			for i in drums.size():
				if P.voice(s,i)&(1<<j): sound(g,i,j)
	beat = now

func center(g) -> Vector2:
	var map = g.north
	return g.screen_point(map.span.root.global_position+axis(map,focus)+U*(FACE+.12))

func hammer(g) -> Vector2:
	return g.screen_point(drums[focus].rocker.global_position)

func hole(g,i: int) -> Vector2:
	return g.screen_point(drums[focus].pins[i].global_position+U*.12)

func socket(g,p: Vector2) -> int:
	var result := -1
	var best := 49.
	for i in 12:
		var distance := p.distance_to(hole(g,i))
		if distance<best:
			result = i
			best = distance
	return result

func handle(g) -> Vector2:
	var map = g.north
	return g.screen_point(map.span.root.global_position+axis(map,focus)-X*6.4+U*3.74)

func card(k: int) -> Rect2:
	return Rect2(827,235+111*k,368,91)

func score_card(k: int) -> Rect2:
	return Rect2(830+186*(k%2),227+62*(k/2),173,50)

func cell(j: int) -> Vector2:
	return STRIP.position+Vector2(25.5+51*(j/2),22+44*(j%2))

func mark(g,p: Vector2):
	var j := 2*floori((p.x-STRIP.position.x)/51.)+int(p.y>=STRIP.get_center().y)
	if not P.pairs(stage)&(1<<j) or draft&(1<<j): return
	draft = (draft & ~(3<<(j/2*2))) | (1<<j)

func sweep(g,p: Vector2):
	if stage!=P.count(g.state) or not inside or wide: return
	var before := draft
	# Interpolate even when the pointer jumps several columns in one event.
	if STRIP.has_point(previous) and STRIP.has_point(p):
		var steps := ceili(previous.distance_to(p)/12.)
		for i in range(1,steps): mark(g,previous.lerp(p,float(i)/steps))
	if STRIP.has_point(p):
		mark(g,p)
		if before!=draft: sound(g,focus,int(p.y>=STRIP.get_center().y))
	previous = p

func press(g,p: Vector2) -> bool:
	held = -1
	var s = g.state
	if not inside:
		if g.north.span.inside and not g.north.span.wide and P.open(s) and LINK.has_point(p):
			held = 20
			return true
		return false
	stage = P.count(s)
	if wide: held = 21
	elif P.active(s):
		if P.ready(s) and hammer(g).distance_to(p)<55:
			if P.assist(s):
				g.play_sound(g.SEAT,-11.)
				g.save()
			else:
				notice = "Catch a raised pin when the ring turns teal"
				until = Time.get_ticks_msec()+850
		return true
	elif stage==P.SIZE:
		for i in P.SCORES:
			if score_card(i).has_point(p): held = 30+i
	elif P.built(s)<=focus:
		if handle(g).distance_to(p)<54: held = 12
	elif STRIP.has_point(p):
		held = SWEEP
		until = 0
		draft = s.fleet.peal.pins
		previous = p
		sweep(g,p)
	elif center(g).distance_to(p)<58: held = 13
	else: held = socket(g,p)
	return true

func release(g,p: Vector2):
	var action := held
	held = -1
	var s = g.state
	if action==20 or action==21:
		if action==21 or LINK.has_point(p): g.north.view_belfry(g)
		return
	if action<0 or not inside or stage!=P.count(s) or P.active(s): return
	until = 0
	if action==SWEEP:
		if not STRIP.has_point(p): return
		sweep(g,p)
		if draft==s.fleet.peal.pins: return
		if not P.arrange(s,draft):
			notice = "Finish the Apiary queue"
			until = Time.get_ticks_msec()+1800
			return
	elif action>=30:
		if not score_card(action-30).has_point(p) or not P.replay(s,action-30): return
	elif action==12:
		var k := -1
		for j in 3:
			if card(j).has_point(p): k = j
		if k<0: return
		if not P.install(s,k):
			notice = "Match the common shaft at 1×" if k!=1-P.input(s,focus) else "Need %dM brass"%(P.PRICE[k]/1000000)
			until = Time.get_ticks_msec()+2200
			return
		g.north.view_belfry(g)
	else:
		var j := socket(g,p) if action==13 else action
		if j<0 or (action!=13 and p.distance_to(g.north.start)>37.): return
		if not P.pin(s,j):
			notice = "Finish the Apiary queue" if s.Honey.pending(s) else "Choose a lit socket"
			until = Time.get_ticks_msec()+1800
			return
		if P.voice(s,focus)&(1<<j): sound(g,focus,j)
	g.play_sound(g.SEAT,-11.)
	g.save()

func overlay(h) -> Array:
	var g = h.game
	var s = g.state
	var n := P.count(s)
	var title := "Belfry   •   %d / 55 voices"%n
	if wide: return [title,"Five galleries   •   Tap or press V to return"]
	var help := "V to survey the line"
	var live := P.active(s)
	var score: int = n/5 if n<P.SIZE else maxi(0,s.fleet.peal.replay)
	h.panel(802,124,418,523,h.PANEL,h.EDGE,19)
	h.label(828,167,"Belfry",28,h.WHITE,true)
	h.label(994,165,"%d / 55 voices"%n,18,h.MINT,false,203)
	if n==P.SIZE and not live:
		h.label(812,205,"Choose a score to hear it again",18,h.GOLD,false,396)
		for i in P.SCORES:
			var r := score_card(i)
			h.panel(r.position.x,r.position.y,r.size.x,50,h.INK,h.EDGE,10)
			h.label(r.position.x,r.position.y+32,P.NAMES[i],17,h.WHITE,true,r.size.x)
		var link: Rect2 = g.north.engraver.LINK
		h.panel(link.position.x,link.position.y,link.size.x,link.size.y,h.INK,h.GOLD,10)
		h.label(link.position.x,link.position.y+32,"Engrave [6]  →",16,h.GOLD,true,link.size.x)
		h.label(812,629,"+%d trade   •   Celestial engraver unlocked"%P.reward(s),17,h.MINT,false,396)
		return ["Belfry complete   •   11 scores","6 for the celestial engraver   •   V for overview"]
	if P.built(s)<=focus:
		var power := P.input(s,focus)
		var a := handle(g)
		h.draw_circle(a,32,h.INK)
		h.ring(a,35,h.GOLD)
		h.cog(a,20,h.GOLD)
		h.label(814,209,"Gallery %d   •   %.2f× input"%[focus+1,s.Cross.factor(power)],20,h.MINT,true,392)
		for k in 3:
			var r := card(k)
			var t: int = s.Cross.TEETH[k]
			var tint: Color = h.GOLD if held==12 and r.has_point(g.north.pointer) else h.EDGE
			h.panel(r.position.x,r.position.y,r.size.x,91,h.INK,tint,12)
			h.label(844,r.position.y+36,"%d → %d teeth"%[t,64-t],20,h.WHITE,true)
			h.label(1061,r.position.y+36,"%dM brass"%(P.PRICE[k]/1000000),17,h.GOLD)
			h.label(844,r.position.y+69,"%.2f× output"%s.Cross.factor(power+k-1),18,h.MINT)
		h.label(812,601,"Common shaft requires 1×",19,h.GOLD,false,396)
		if held==12: g.north.arrow(h,a,g.north.pointer)
		help = "Drag the gold hub to the pair that gives 1× output"
	else:
		h.label(817,211,"%02d   •   %s"%[score+1,P.NAMES[score]],23,h.GOLD,true,388)
		for i in 5:
			var y := 262+i*45
			var mask := draft if i==focus and held==SWEEP else P.voice(s,i)
			h.label(822,y,"Bell %d"%(i+1),16,h.WHITE if i==focus else h.FAINT)
			for j in 12:
				var pos := Vector2(901+24*j,y-6)
				var tint: Color = h.GOLD if j%2==0 else h.MINT
				h.draw_circle(pos,6,tint if mask&(1<<j) else h.EDGE)
				if i==focus and not live and P.missing(n,mask)&(1<<j): h.ring(pos,8,tint)
				if live and posmod(beat,12)==j: h.ring(pos,10,h.WHITE if mask&(1<<j) else h.FAINT)
		if live:
			var v: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
			h.label(818,512,"%.1f / %.1f N·m   •   %.1f rpm"%[v.x,v.y,s.Honey.rpm(s)*s.Rime.ratio(s)],18,h.MINT,false,386)
			h.draw_rect(Rect2(835,544,350,7),h.EDGE)
			h.draw_rect(Rect2(835,544,350*P.progress(s),7),h.GOLD)
			h.label(817,602,"Playing" if n==P.SIZE else "Bell %d   •   +%d trade"%[focus+1,2+P.accents(s.fleet.peal.pins)],20,h.WHITE,true,386)
			help = "Stalled   •   Press 1 for Reduction or A for governor" if v.z<=0. else "Each pin lifts the hammer   •   V for overview"
			if P.ready(s):
				var target := hammer(g)
				h.ring(target,30,h.MINT if P.contact(s) else h.GOLD)
				help = "Tap the hammer on teal to lighten the load   •   V for overview"
			elif n<P.SIZE and v.z>0. and s.fleet.peal.assisted:
				help = "Counterweight engaged   •   48% less drum load"
		else:
			var pins: int = draft if held==SWEEP else s.fleet.peal.pins
			var missing := P.missing(n,pins)
			for j in 12:
				var p := hole(g,j)
				if held==SWEEP and pins&(1<<j):
					h.draw_circle(p,17,h.GOLD if j%2==0 else h.MINT)
					h.label(p.x-16,p.y+6,str(1+j/2),16,h.INK,true,32)
				if not (missing&(1<<j)): continue
				h.draw_circle(p,17,h.INK)
				h.ring(p,20,h.GOLD if j%2==0 else h.MINT)
				h.label(p.x-16,p.y+6,str(1+j/2),16,h.WHITE,true,32)
			var a := center(g)
			h.draw_circle(a,31,h.INK)
			h.cog(a,21,h.GOLD)
			if held==13: g.north.arrow(h,a,g.north.pointer)
			h.label(814,493,"+1 trade",16,h.GOLD,true,76)
			h.label(814,537,"Light",16,h.MINT,true,76)
			var needed := P.pairs(n)
			for j in 12:
				var q := cell(j)
				var tint: Color = h.GOLD if j%2==0 else h.MINT
				if not needed&(1<<j):
					h.draw_circle(q,3,h.EDGE)
					continue
				var on := bool(pins&(1<<j))
				h.panel(q.x-23,q.y-20,46,40,tint if on else h.INK,tint,9)
				h.label(q.x-23,q.y+6,str(1+j/2),18,h.INK if on else tint,true,46)
			var quote := P.quote(s,pins)
			var estimate := "If the rest are teal" if missing else "Ready to cast"
			h.label(812,589,"%s   •   +%d trade"%[estimate,2+P.accents(pins)],17,h.WHITE,true,396)
			h.label(812,620,"%.1f / %.1f N·m   •   %s"%[quote.x,quote.y,"%.1f rpm"%(quote.z*s.Rime.ratio(s)) if quote.z>0 else "Would stall"],17,h.MINT if quote.z>0 else h.GOLD,false,396)
			help = "Sweep one pin per number or tap the drum   •   Gold adds trade, teal saves torque"
			if held==SWEEP:
				help = "Release to set pins   •   Pull away to cancel" if missing else "Release to cast   •   Pull away to cancel"
				if not STRIP.has_point(g.north.pointer): help = "Release to cancel"
	if Time.get_ticks_msec()<until: help = notice
	return [title,help]
