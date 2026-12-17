extends RefCounted
const D = preload("res://delta.gd")
const M = preload("res://metalwork.gd")
const U := Vector3.UP
const Z := Vector3.BACK
const X := Vector3.RIGHT
const OFFSET := Vector3(32,0,-6.4)
const BRASS := Color("e9b85d")
const BROWN := Color("965233")
const BLUE := Color("102b42")
const JADE := Color("18717a")
const AQUA := Color("70f3eb")
const MATERIAL := [Color("ffcf87"),Color("95e5ca"),Color("beabed")]
const PAINT := [Color("21b1bd"),Color("ec7339"),Color("9c79d9")]
const DECK := .42
const LINK := Rect2(802,464,423,49)
const UNDO := Rect2(814,552,392,41)
var root: Node3D
var line := []
var sites := []
var edges := {}
var inside := false
var wide := false
var focus := 0
var held := -1
var source := -1
var target := -1
var prior := -1
var feedback := ""
var until := 0
var mesh_cache := {}
var batches := []

# A rhombic street grid bends the shoreline without changing pitch distances.
static func site(i: int) -> Vector3:
	var a: Vector2i = D.TILES[i]
	var p := Vector3.ZERO
	for j in absi(a.x):
		p += X.rotated(U,deg_to_rad([1.,-2.,2.][j]))*6.4*signi(a.x)
	for j in a.y:
		p -= Z.rotated(U,deg_to_rad([0.,-6.,-4.,6.,5.,-5.][j]))*6.4
	return p

static func odd(i: int) -> bool:
	return (D.TILES[i].x+D.TILES[i].y)%2!=0

static func lower(a: int) -> float:
	return 2*DECK if odd(a) else 0.

static func pivot(a: int,i: int,k: int) -> Vector3:
	return site(a)+(site(i)-site(a)).normalized()*(32+D.TEETH[k])*.05

func part(c,parent,key,make: Callable) -> MeshInstance3D:
	if not mesh_cache.has(key): mesh_cache[key] = make.call().bake()
	var node := MeshInstance3D.new()
	node.mesh = mesh_cache[key]
	node.material_override = c.metal
	parent.add_child(node)
	return node

func island(kind: int):
	var m := M.new()
	var color: Color = MATERIAL[kind]
	m.shell([[.13,-3.07,BRASS],[.51,-2.3,BLUE],[1.74,-1.71,JADE],[2.45,-1.46,BROWN],
		[2.71,-1.16,BRASS],[2.71,-.88,BLUE],[2.59,-.71,color.darkened(.51)],[2.52,-.55,BLUE],[2.49,-.51,BROWN]],12)
	m.disk(2.49,-.515,.04,BLUE,12,true)
	m.ring(1.88,2.44,-.475,.05,JADE.darkened(.34),12)
	m.ring(1.74,1.84,-.448,.1,BRASS,24)
	for j in 12:
		m.bar(j*TAU/12,1.91,2.35,.085,-.423,.05,color)
		m.bar(j*TAU/12,.35,1.76,.14,-.42,.14,BROWN)
	m.disk(.43,-.28,.41,BRASS,12,true)
	m.disk(.27,-.08,.24,BLUE,12,true)
	return m

func cap(rank: int):
	var m := M.new()
	var color: Color = PAINT[rank]
	m.disk(.85,.08,.16,BLUE,24,true)
	m.ring(.72,.91,.16,.066,BRASS,24)
	m.shell([[.74,.19,color],[.63,.67,BLUE],[.68,.82,BRASS],[.68,.97,BROWN],[.57,1.,BRASS]],12)
	m.disk(.57,1.,.048,BLUE,12,true)
	for j in 12:
		m.bar(j*TAU/12,.641,.708,.117,.449,.4,color if j%2 else AQUA)
	if rank==0:
		m.disk(.37,1.38,.72,JADE,16,true)
		m.disk(.44,1.77,.095,BRASS,16,true)
		m.ring(.12,.4,1.84,.093,AQUA,16)
		for j in 6:
			m.bar(j*PI/3,.37,1.08,.125,1.43,.45,color,.3)
			m.bar(j*PI/3,.955,1.1,.145,1.693,.075,BRASS,.3)
	elif rank==1:
		m.shell([[.54,1.,BROWN],[.446,1.39,color],[.52,1.46,BRASS],[.52,1.67,BLUE],[.3,1.82,BRASS],[.24,2.41,BROWN],[.356,2.47,BRASS],[.356,2.61,color],[.18,2.61,BRASS],[.18,2.3,BLUE]],12)
		for j in 8:
			m.bar(j*TAU/8,.46,.544,.124,1.28,.3,BRASS)
			m.bar(j*TAU/8,.52,.76,.28,1.566,.16,color)
	else:
		m.disk(.23,1.53,1.05,BRASS,16,true)
		m.disk(.36,2.06,.24,BLUE,16,true)
		m.shell([[.32,2.18,color],[.08,2.63,BRASS],[0.,2.76,AQUA]],12)
		for j in 5:
			m.bar(j*TAU/5,.18,1.33,.14,1.92,.105,BRASS)
			m.bar(j*TAU/5,.57,1.29,.33,2.01,.061,color,.16)
			m.bar(j*TAU/5,1.22,1.31,.32,2.06,.042,BRASS,.16)
	return m

func shoal(m,p: Vector3,r: float,height: float,color: Color,lean: Vector3,sides: int):
	var tip := p+U*height+lean
	for j in sides:
		var a := Z.rotated(U,j*TAU/sides)*r
		var b := Z.rotated(U,(j+1)*TAU/sides)*r
		var u := p.lerp(tip,.7)
		m.quad(p+b,p+a,u+a*.83,u+b*.83,color)
		m.quad(u+b*.83,u+a*.83,tip,tip,color.lightened(.22))

func lagoon(c):
	# One tidal basin with a radial shelf, a basalt lip and a bank of
	# prisms. Leave an inlet on the south side for the drive from Hall.
	var water := M.new()
	var shore := M.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 321
	var core := -Z*21.6-U*1.339
	var rim := []
	for i in 144:
		var a := TAU*i/144
		var ray := Vector3(signf(sin(a))*pow(absf(sin(a)),.66)*25.,0.,signf(cos(a))*pow(absf(cos(a)),.66)*23.3)
		var swell := 1.+.035*sin(5*a+.55)+.021*cos(13*a)+rng.randf_range(-.023,.023)
		var p := core+ray*swell
		var high := rng.randf_range(.25,.62)
		if p.z>-.8: high = .045
		rim.append([p, p+ray*.019+U*high, p+ray*.047+U*high*.66,
			p+ray*.061-U*rng.randf_range(.5,1.25),p-ray*.04-U*rng.randf_range(1.6,3.)])
		if i%2==0 and p.z< -2.:
			var pt := p+ray*.028
			for j in rng.randi_range(1,4):
				var v := ray.normalized().rotated(U,rng.randf_range(-.9,.9))
				var foot := pt+v*rng.randf_range(.05,.97)
				shoal(shore,foot-U*.6,rng.randf_range(.24,.74),rng.randf_range(1.,2.67),[BLUE,JADE,Color("458689")][j%3],v*.31,6)
	for j in rim.size():
		var a: Array = rim[j-1]
		var b: Array = rim[j]
		var start := water.colors.size()
		water.quad(core,b[0],a[0],core,Color.BLACK)
		water.colors[start+1] = Color.WHITE
		water.colors[start+2] = Color.WHITE
		for k in 4:
			var color: Color = [Color("406675"),BRASS,Color("1c4054"),BLUE][k]
			shore.quad(a[k],b[k],b[k+1],a[k+1],color.darkened(rng.randf_range(.01,.26)))
	for i in D.SIZE:
		var kind: int = D.SOIL[i]
		var p := site(i)
		# Crystals, rushes and rock spurs occupy diagonal gaps outside
		# the spindle streets. Every tip clears the swept tooth cylinders.
		for j in 4:
			if rng.randf()<.33: continue
			var v := Z.rotated(U,PI/4+j*PI/2+rng.randf_range(-.065,.065))
			var foot := p+v*rng.randf_range(3.34,3.85)-U*1.39
			for k in rng.randi_range(3,6):
				var out := v.rotated(U,k*2.4)
				var q := foot+out*(.17+.064*k)
				var h := rng.randf_range(.66,1.5)
				if kind==0:
					shoal(shore,q,.157,h,Color("82dddc") if k%2 else Color("efbf7c"),out*.15,5)
				elif kind==1:
					shoal(shore,q,.094,h*1.38,Color("369572") if k%2 else Color("98bd62"),out*.14,5)
				else:
					shoal(shore,q,.342,h*.81,Color("484365") if k%2 else Color("263b53"),out*.1,6)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://lagoon.gdshader")
	var pool = water.attach(root,mat)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shore.attach(root,c.metal)

func journal(kind: int):
	var m := M.new(true)
	if kind==0:
		m.disk(.183,.23,.91,BRASS,12,true)
		m.disk(.248,.705,.104,BLUE,8,true)
		m.disk(.12,.791,.104,BRASS,8,true)
	elif kind==1:
		m.disk(.207,.733,1.622,BRASS,16,true)
	else:
		var y := (kind-2)*DECK*2
		m.disk(.192,y*.5-.72,y+1.23,BROWN,12,true)
		m.disk(.396,-1.18,.23,BRASS,12,true)
	return m

func blank(kind: int):
	var m := M.new(true)
	m.disk(1.54,-.24,.13,BLUE,24,true)
	m.disk(1.213,-.16,.065,MATERIAL[kind].darkened(.37),12,true)
	m.disk(.93,-.09,.111,BLUE,12,true)
	for j in kind+1:
		m.bar((j-kind*.5)*.8,.28,.71,.16,.009,.084,MATERIAL[kind])
	return m

func clear_batches():
	for batch in batches:
		batch.enable(false)
		batch.free()
	batches.clear()

func batch_draws(map):
	clear_batches()
	var groups := {}
	# These parts share immutable mesh resources. Comparing the resources
	# avoids reading vertex arrays back during a clutch handoff.
	for edge in edges.values():
		for part in edge.root.find_children("*","MeshInstance3D",true,false):
			if not groups.has(part.mesh): groups[part.mesh] = []
			groups[part.mesh].append(part)
	batches = map.Instances.assemble(map,groups)

func build(map):
	var c = map.city
	root = c.group(map,Vector3.ZERO)
	lagoon(c)
	var base = c.group(root,Vector3.ZERO)
	for j in 10:
		var p := -Z*3.2*(j-9) if j>=8 else X*3.2*(j-7)+Z*6.4
		line.append(map.wheel(root,p,32,c.BRASS if j%2 else c.COPPER))
		c.drum(base,p-U*.45,.23,.79,BRASS)
		c.box(base,p-U*.94-(X if j<8 else -Z)*1.6,Vector3(3.2,.31,.75) if j<8 else Vector3(.75,.31,3.2),JADE)
		if j<9:
			c.drum(base,p-U*.86,.55,.42,BLUE)
			c.drum(base,p-U*1.36,.09,.65,BROWN,.5)
	c.drum(line.back(),U*.26,.71,.44,JADE,.53,12)
	c.drum(line.back(),U*.55,.46,.18,BRASS,.37,12)
	for i in D.SIZE+1:
		var p := site(i)
		var kind: int = D.SOIL[i] if i!=D.GATE else 0
		part(c,base,kind,island.bind(kind)).position = p
		for j in i:
			if not D.adjacent(i,j): continue
			var v := site(j)-p
			var br = c.group(base,p+v*.5-U*1.57)
			br.rotation.y = atan2(v.x,v.z)
			c.box(br,Vector3.ZERO,Vector3(1.48,.48,3.2),BLUE)
			c.box(br,U*.25,Vector3(1.11,.064,3.21),JADE)
			for d in [-1,1]: c.box(br,X*d*.685+U*.28,Vector3(.123,.19,3.21),BRASS)
		if i==D.GATE: continue
		var stamp = c.group(root,p)
		part(c,stamp,30+kind,blank.bind(kind))
		sites.append(stamp)
	map.Batch.bake_upright(base,c.metal)

func connect_site(map,job: Dictionary):
	var c = map.city
	var i: int = job.site
	var a: int = job.parent
	var k: int = job.pair
	var p := pivot(a,i,k)
	var v := site(i)-site(a)
	var y := lower(a)
	var group = c.group(root,Vector3.ZERO)
	var pair = c.group(group,p+U*y)
	var hub = c.group(group,site(i))
	var lower_gear = map.wheel(pair,Vector3.ZERO,D.TEETH[k],c.COPPER)
	var upper_gear = map.wheel(pair,U*DECK,64-D.TEETH[k],c.BRASS)
	var output = map.wheel(hub,U*(y+DECK),32,c.COPPER)
	var drive = map.wheel(hub,U*lower(i),32,c.BRASS)
	part(c,pair,20,journal.bind(0))
	part(c,hub,21,journal.bind(1))
	var tier := 2+int(odd(a))
	part(c,group,20+tier,journal.bind(tier)).position = p
	var tower := part(c,hub,10+job.rank,cap.bind(job.rank))
	tower.position = U*1.54
	edges[i] = {"root":group,"pair":pair,"hub":hub,"tower":tower,"lower":lower_gear,"upper":upper_gear,"output":output,"drive":drive,"angle":atan2(v.x,v.z),"teeth":D.TEETH[k],"axis":p,"y":y}
	sites[i].hide()

func sync(map,s):
	if not D.open(s):
		if root: root.hide()
		if batches: clear_batches()
		source = -1
		target = -1
		return
	D.init(s)
	if not root: build(map)
	root.position = map.organ.root.position+OFFSET
	root.show()
	var d: Dictionary = s.fleet.delta
	var n := D.count(s)+int(D.active(s))
	var dirty := n!=edges.size() or (n>0 and not batches)
	if n<edges.size():
		clear_batches()
		for i in edges:
			edges[i].root.queue_free()
			sites[i].show()
		edges.clear()
	var phi: float = map.organ.banks[3].rotation.y
	for j in 10:
		phi = map.city.mesh_phase(PI/2 if j<8 else PI,phi,32,32)
		line[j].rotation.y = fmod(phi,TAU)
	# Recover whole turns before crossing a non-unit ratio. Otherwise
	# the idler jumps a fraction of a tooth at each 2π wrap.
	var travel: float = s.Honey.travel(s)
	phi += TAU*roundf((travel-phi)/TAU)
	var phase := {D.GATE:phi}
	for j in n:
		var working := j==D.count(s)
		var job: Dictionary = d.queue.front() if working else d.links[d.order[j]]
		var i: int = job.site
		if not edges.has(i): connect_site(map,job)
		var edge: Dictionary = edges[i]
		var mid: float = map.city.mesh_phase(edge.angle,phase[job.parent],32,edge.teeth)
		var out: float = map.city.mesh_phase(edge.angle,mid,64-edge.teeth,32)
		phase[i] = out
		edge.pair.rotation.y = fmod(mid,TAU)
		edge.hub.rotation.y = fmod(out,TAU)
		var u := D.progress(s) if working else 1.
		edge.tower.scale.y = .025+.975*smoothstep(0.,1.,u)

	if dirty: batch_draws(map)
	for batch in batches: batch.sync_group(inside and not wide)

func point(game,i: int) -> Vector2:
	return game.screen_point(root.global_position+site(i)+U*(1.63 if edges.has(i) else .24))

func hit(game,p: Vector2) -> int:
	for i in D.SIZE+1:
		if point(game,i).distance_to(p)<34: return i
	return -1

func card(k: int) -> Rect2:
	return Rect2(813,219+k*78,395,68)

func press(game,p: Vector2) -> bool:
	var s = game.state
	held = -1
	if not inside:
		if game.north.organ.inside and not game.north.organ.side and D.open(s) and LINK.has_point(p):
			held = 50
			return true
		return false
	if wide:
		held = 51
		return true
	if target>=0 or D.count(s)>=9:
		for k in 3:
			if card(k).has_point(p):
				held = (40 if target>=0 else 53)+k
				return true
	if UNDO.has_point(p):
		held = 43
		return true
	for k in 4:
		if game.north.organ.button(k+4).has_point(p):
			held = 44+k
			return true
	held = hit(game,p)
	if held<0:
		source = -1
		target = -1
	return true

func release(game,p: Vector2):
	var s = game.state
	var a := held
	held = -1
	if a==50:
		if LINK.has_point(p): game.north.view_delta(game,false)
		return
	if a==51:
		game.north.view_delta(game,false)
		return
	if a<0 or not inside: return
	var d: Dictionary = s.fleet.delta
	var i := hit(game,p)
	if a in range(53,56):
		for k in 3:
			if not card(k).has_point(p) or k==a-53: continue
			if not D.lend(s,a-53,k):
				feedback = "Need a trained crew, a free loan and room in the other guild"
				until = Time.get_ticks_msec()+2800
				return
			game.play_sound(game.SEAT,-6.)
			game.save()
			return
		return
	if a in range(40,43):
		var k := a-40
		if target<0 or (i!=target and not card(k).has_point(p)): return
		if not D.submit(s,source,target,k): return
		focus = target
		source = -1
		target = -1
		game.play_sound(game.SEAT,-6.)
	elif a==43:
		if not UNDO.has_point(p) or not D.refund(s): return
		source = -1
		target = -1
	elif a>=44:
		if not game.north.organ.button(a-40).has_point(p): return
		if a==47: s.Honey.allocate(s,0)
		else:
			if s.Honey.shifting(s): s.Honey.allocate(s,0)
			s.Honey.shift(s,a-44)
		game.play_sound(game.SHIFT,-7.)
	elif i>=0 and D.active(s) and i==d.queue.front().site and D.divert(s,a):
		game.play_sound(game.LATCH,-5.)
	elif D.possible(s,a,i):
		source = a
		target = i
		return
	elif i==a:
		if source>=0 and D.possible(s,source,i):
			target = i
		elif D.rank_at(s,i)>=0:
			focus = i
			source = i
			target = -1
		return
	else: return
	game.save()

func board(h,s,d):
	var g = h.game
	var chosen := held if held in range(37) else source
	var active: int = d.queue[0].site if d.queue else -1
	var relief := active>=0 and D.progress(s)>=.15
	for j in d.queue.size():
		var job: Dictionary = d.queue[j]
		var p := point(g,job.site)
		if j:
			h.draw_dashed_line(point(g,job.parent),p,h.GOLD,3.,7.,true,true)
			h.draw_circle(p,20,h.INK)
			h.label(p.x-20,p.y+6,str(j),19,h.GOLD,true,40)
		else:
			h.draw_arc(p,34,-PI/2,TAU*D.progress(s)-PI/2,60,h.GOLD,5,true)
	if target>=0:
		h.draw_line(point(g,source),point(g,target),h.MINT,4,true)
		h.ring(point(g,target),34,h.MINT)
	for i in D.SIZE+1:
		var p := point(g,i)
		if D.rank_at(s,i)>=0:
			if (relief and D.can_help(s,i)) or i==chosen or (not d.links and not d.queue):
				h.ring(p,29,h.MINT)
			continue
		var near := false
		if chosen>=0: near = D.possible(s,chosen,i)
		else:
			for a in [D.GATE]+d.order:
				if D.adjacent(a,i):
					near = true
					break
			if not near:
				for job in d.queue:
					if D.adjacent(job.site,i):
						near = true
						break
		if near:
			var soil: int = D.SOIL[i]
			h.ring(p,23,MATERIAL[soil])
			h.label(p.x-21,p.y+6,str([7,14,22][soil]),17,MATERIAL[soil],true,42)
	if held in range(37) and D.rank_at(s,held)>=0: g.north.arrow(h,point(g,held),g.north.pointer,h.MINT)

func overlay(h) -> Array:
	var g = h.game
	var s = g.state
	var d: Dictionary = s.fleet.delta
	var n := D.count(s)
	var title := "Saltglass Delta   •   %d / 36 stations"%n
	if wide:
		if edges.has(focus):
			var rank := D.rank_at(s,focus)
			var rpm: float = s.speed*s.ratio(s.drive)*s.gearing(s.couplings[4])*s.Honey.ratio(s.Honey.gear(s))*60/TAU
			title = "%s   •   %.2f× inlet   •   %.1f rpm"%[D.WORKS[rank],D.ratio(rank),rpm*D.ratio(rank)]
		return [title,"V or tap to return to the network"]
	board(h,s,d)
	var help := "Drag the teal hub to a numbered site   •   Numbers show N·m"
	if n: help = "Drag from a live shaft to a numbered neighbour   •   V to inspect"
	if n==D.SIZE: help = "Delta restored   •   Tap a station and press V to inspect"
	h.panel(791,116,440,550,h.INK,h.EDGE,20)
	h.label(814,158,"Saltglass Delta",26,h.WHITE,true)
	var sub := "Train a crew for every three stations"
	if n>=9: sub = "Drag to lend a crew   •   %d / %d on loan"%[d.loans.size(),mini(3,n/9)]
	if target>=0:
		sub = "%s   •   %dM brass   •   %.1f turns"%[D.TERRAIN[D.SOIL[target]],D.price(target)/1000000,D.turns(s,target)]
		help = "Drag a pair to the site   •   The next shaft inherits its speed"
	h.label(815,196,sub,17,h.FAINT)
	for k in 3:
		var r := card(k)
		var y := r.position.y
		var rank := D.rank_at(s,source)+k-1 if target>=0 else k
		var ok := rank in range(3)
		var color: Color = PAINT[rank].lightened(.33) if ok else h.FAINT
		h.panel(813,y,395,68,h.PANEL,color if k+40==held else h.EDGE,13)
		if target<0:
			var level := D.level(s,k)
			h.label(833,y+26,D.WORKS[k]+"   •   %d built"%d.levels[k],19,color,true)
			var perks := ["−%d%% pumping torque"%(11*level) if level else "Train for lighter loads","−%d%% turns needed"%(level*10) if level else "Train for shorter cuts","1 queued job" if not level else "%d queued jobs"%(1+level)]
			h.label(833,y+52,perks[k],17,h.WHITE)
			for j in 3:
				h.draw_circle(Vector2(1114+32*j,y+23),8,color if j<level else h.EDGE)
			for j in 9: h.draw_circle(Vector2(1097+12*j,y+48),3,color if j<d.levels[k] else h.EDGE)
			continue
		var pair := "%d → %d"%[D.TEETH[k],64-D.TEETH[k]]
		h.label(831,y+26,pair,18,h.WHITE,true)
		if not ok:
			h.label(831,y+52,"Outside safe shaft speeds",16,h.FAINT)
			continue
		var load := D.effort(s,target,rank)
		var speed := D.output(s,load).z*D.ratio(rank)
		h.label(939,y+26,"%s   •   %.2f×"%[D.WORKS[rank],D.ratio(rank)],18,color,true)
		h.label(831,y+52,"%.1f N·m   •   %.1f rpm   •   ~%.0f s on auto"%[load,speed,60*D.turns(s,target)/maxf(speed,.01)],16,h.WHITE)
	var state := "Waiting for a connection"
	var v: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
	if d.queue:
		var j: Dictionary = d.queue.front()
		state = "%s   •   %d%%   •   %d / %d queued"%[D.WORKS[j.rank],D.progress(s)*100.,d.queue.size()-1,D.capacity(s)-1]
		if target<0:
			if D.progress(s)>=.15 and j.help.size()<2: help = "Drag a teal neighbour to the gold hub to divert water"
			if d.queue.size()==D.capacity(s) and D.progress(s)<.15: help = "Queue full   •   Return the last pair to free a slot"
			if j.help.size(): help = "Water diverted   •   %d%% less pumping torque"%(23*j.help.size())
			if n>=9 and d.loans and D.progress(s)<.15: help = "Loan   •   "+D.WORKS[d.loans[0].x]+" to "+D.WORKS[d.loans[0].y]+"   •   Drag back to return"
		if v.z<=0: help = "Stalled   •   Select 24 → 40 and press 1"
	elif n==D.SIZE: state = "All thirty-six stations running"
	if target>=0 and d.queue.size()>=D.capacity(s): help = "Queue full   •   Refund the last pair or let a station finish"
	elif target>=0 and s.brass<D.price(target): help = "Need %s more brass"%h.amount(ceili(D.price(target)-s.brass))
	if held in range(53,56): help = "Release on another guild   •   Drag back to return the crew"
	elif Time.get_ticks_msec()<until: help = feedback
	h.label(814,489,state,18,h.GOLD,true)
	h.label(814,527,"Drive   %.1f / %.1f N·m   •   %.1f rpm"%[v.x,v.y,v.z],17,h.MINT)
	if d.queue.size()>1:
		h.panel(814,552,392,41,h.PANEL,h.EDGE,10)
		h.label(814,579,"Refund last   •   %dM brass"%(D.price(d.queue.back().site)/1000000),16,h.WHITE,false,392)
	else: h.label(814,580,"Shared clutch",17,h.FAINT)
	for k in 4:
		var r: Rect2 = g.north.organ.button(k+4)
		var on: bool = s.Honey.shifting(s) if k==3 else k==s.Honey.gear(s)
		var ink: Color = h.GOLD if on else h.WHITE
		h.panel(r.position.x,r.position.y,r.size.x,r.size.y,h.PANEL,ink if on else h.EDGE,11)
		h.label(r.position.x,r.position.y+29,["24 → 40","32 → 32","40 → 24","Auto"][k],16,ink,false,r.size.x)
	if held in range(53,56): g.north.arrow(h,card(held-53).get_center(),g.north.pointer,h.MINT)
	if held in range(40,43): g.north.arrow(h,card(held-40).get_center(),g.north.pointer,h.GOLD)
	return [title,help]
