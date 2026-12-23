extends RefCounted
const P = preload("res://prism.gd")
const M = preload("res://metalwork.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const GOLD := Color("f6b856")
const SEA := Color("126479")
const INK := Color("12223d")
const ICE := Color("95eaf0")
const GLASS := [Color("ffae42"),Color("51f1bd"),Color("ce94ff")]
const LENGTH := [6,4,6]
const COOL := Rect2(1018,129,190,42)
const LINK := Rect2(814,540,392,49)
var inside := false
var close := false
var root: Node3D
var piers: Node3D
var rocks: MeshInstance3D
var lines := []
var output_phase := 0.
var lenses := []
var lamps := []
var spray := []
var glaze := []
var beams := []
var ray_material := []
var halo: MeshInstance3D
var held := -1
const SWEEP := TAU/3.
var piece := -1
var origin_angle := 0.
var sweep := 0.
var off_rim := false
var tapped := false
var stage := -1
var focus := 1
var prior := -1
var feedback := ""
var until := 0

static func offset(map) -> Vector3:
	return map.coast.site(33)

static func port(map,k: int) -> Vector3:
	return map.coast.site(P.PORT[k])-offset(map)

static func bed(map,k: int) -> Vector3:
	return port(map,k)-Z*(3.2*LENGTH[k]+.8)

static func peak(i: int) -> Vector3:
	var a := (i%6-2.5)*.44
	var outer := i%2==1
	var side := -1. if i<6 else 1.
	return Vector3(side*(3.+(i%6)*3.08),0.,-28.4+absf(a)*4.-(5. if outer else 0.))

func beacon(c,base,i: int):
	var p := peak(i)
	var height := 1.1+(i*5%7)*.37
	var foot = c.group(base,p)
	c.drum(foot,U*(-2.35),.42,4.6,INK,1.93,7)
	c.drum(foot,U*.016,1.91,.18,SEA,1.74,7)
	c.drum(foot,U*.18,1.63,.19,GOLD,1.61,7)
	c.drum(foot,U*(.29+height*.5),1.29,height,SEA,.83,12)
	c.drum(foot,U*.48,1.37,.12,GOLD,1.35,12)
	c.drum(foot,U*(height+.18),1.01,.16,GLASS[i%3],1.01,12)
	for j in 6:
		var r = c.group(foot,Vector3.ZERO)
		r.rotation.y = j*PI/3.
		c.drum(r,U*(height*.49+.31)+Z*1.151,.128,height*.98,GOLD,.079,6)
		var pane = c.box(r,U*(height*.55+.28)+Z*1.07,Vector3(.39,height*.51,.087),INK)
		pane.rotation.x = -.41/height
	var seat := height+.35
	c.drum(foot,U*seat,1.23,.24,GOLD,1.23,12)
	c.drum(foot,U*(seat+.18),1.16,.14,INK,1.06,12)
	for side in [-1,1]:
		c.drum(foot,U*(seat+1.09)+X*1.095*side,.104,1.76,GOLD,.08,8)
		c.drum(foot,U*(seat+2.03)+X*1.095*side,.16,.45,SEA,.0,6)
	var lamp = c.group(root,p+U*(seat+.25))
	c.drum(lamp,U*.55,.055,1.1,GLASS[i%3],.92,8)
	c.drum(lamp,U*1.35,.92,.5,ICE,.66,8)
	c.drum(lamp,U*2.16,.66,1.12,GLASS[i%3],0.,8)
	c.drum(lamp,U*1.1,.96,.082,GOLD,.96,8)
	c.drum(lamp,U*1.58,.7,.086,GOLD,.7,8)
	c.drum(lamp,U*2.77,.08,.27,c.LIT,.0,6)
	lamps.append(lamp)
	var cone := CylinderMesh.new()
	cone.radial_segments = 16
	cone.cap_bottom = false
	cone.cap_top = false
	cone.top_radius = .095
	cone.bottom_radius = 1.26
	cone.height = 10.
	var beam := MeshInstance3D.new()
	beam.mesh = cone
	beam.material_override = ray_material[i%3]
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beam)
	var direction := Vector3(p.x*.021,1.,-.46).normalized()
	beam.basis = Basis(Quaternion(-U,direction))
	beams.append(beam)

func build(map):
	var c = map.city
	root = c.group(map,Vector3.ZERO)
	for tint in GLASS:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://prism_ray.gdshader")
		mat.set_shader_parameter("tint",tint)
		ray_material.append(mat)
		var polish := StandardMaterial3D.new()
		polish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		polish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		polish.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		polish.albedo_color = Color(tint,.29)
		glaze.append(polish)
	var base = c.group(root,Vector3.ZERO)
	piers = base
	var rock := M.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 323
	halo = MeshInstance3D.new()
	# The same falloff as the beacon rays, starting on the coloured inlay.
	var ring := CylinderMesh.new()
	ring.cap_bottom = false
	ring.cap_top = false
	ring.top_radius = 1.58
	ring.bottom_radius = 1.82
	ring.height = 10.
	halo.mesh = ring
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.rotation.x = PI
	halo.scale.y = .35
	root.add_child(halo)
	for i in P.TOTAL:
		beacon(c,base,i)
		for j in 12:
			var a := Z.rotated(U,TAU*j/12)
			var p := peak(i)+a*rng.randf_range(1.6,2.52)-U*2.72
			map.coast.shoal(rock,p,rng.randf_range(.38,.93),rng.randf_range(1.65,3.85),[INK,SEA,Color("358e94")][j%3],a*.24,6)
	# A rugged shelf between the towers. A continuous brass gallery
	# carries the optics down the ridge to the central polishing bed.
	for j in 64:
		var x := (j-32)*.68
		var p := Vector3(x,-6.,-28.5+absf(x)*.18)
		map.coast.shoal(rock,p,rng.randf_range(1.58,3.3),rng.randf_range(4.4,5.46),[INK,SEA,Color("224060")][j%3],-Z*.54,7)
	rocks = rock.attach(root,c.metal)
	var junction := bed(map,1)-Z*6.
	c.drum(base,junction-U*2.56,.39,3.38,INK,1.72,8)
	c.drum(base,junction-U*.654,1.7,.41,GOLD,1.52,8)
	c.drum(base,junction-U*.39,1.39,.16,SEA,1.4,8)
	c.drum(base,junction+U*.03,1.17,.75,INK,.78,8)
	c.drum(base,junction+U*.46,.86,.18,GOLD,.82,8)
	c.drum(base,junction+U*.82,.68,.55,c.LIT,.08,8)
	for i in P.TOTAL:
		var p := peak(i)
		var q := peak(i-1) if i%6 else bed(map,1)-Z*6.
		var rail = c.group(base,(p+q)*.5-U*.96)
		rail.rotation.y = atan2(p.x-q.x,p.z-q.z)
		var span := p.distance_to(q)
		c.box(rail,Vector3.ZERO,Vector3(1.31,.46,span),SEA)
		for side in [-1,1]:
			c.box(rail,X*.56*side+U*.24,Vector3(.114,.16,span),GOLD)
	for k in 3:
		var train := []
		var p := port(map,k)
		for j in LENGTH[k]:
			var end: bool = j==LENGTH[k]-1
			p -= Z*(4. if end else 3.2)
			var wheel = map.wheel(root,p,48 if end else 32,c.BRASS if j%2 else c.COPPER)
			train.append(wheel)
			c.box(base,p+Z*(2. if end else 1.6)-U*1.29,Vector3(1.21,.62,4. if end else 3.2),INK)
			c.drum(base,p-U*.639,.212,1.18,GOLD,.21,12)
			c.drum(base,p-U*1.08,.86,.37,SEA,.64,8)
			if not end: c.drum(wheel,U*.173,.19,.19,GOLD,.12,8)
		lines.append(train)
		var frame = c.group(base,p)
		c.drum(frame,-U*2.71,.62,3.76,INK,3.19,12)
		c.drum(frame,-U*.79,3.25,.19,GOLD,3.23,12)
		c.drum(frame,-U*.544,3.01,.32,SEA,2.97,12)
		for j in 12:
			if j==0 or j==6 or (k==2 and j==3): continue
			var fork = c.group(frame,Vector3.ZERO)
			fork.rotation.y = j*TAU/12
			c.drum(fork,Z*2.81-U*.09,.131,.58,INK,.116,6)
			c.drum(fork,Z*2.81+U*.27,.152,.21,GLASS[k],.1,6)
		# The stationary lap touches the stone outside the glass sweep.
		c.drum(frame,-Z*2.81+U*.59,.215,1.98,INK,.199,8)
		c.drum(frame,-Z*2.81+U*1.59,.28,.26,GOLD,.28,8)
		c.box(frame,-Z*2.25+U*1.51,Vector3(.34,.23,1.1),SEA)
		c.drum(frame,-Z*1.706+U*1.195,.172,.83,GOLD,.124,8)
		c.drum(frame,-Z*1.706+U*.733,.23,.15,INK,.22,10)
		var mist = c.group(root,p-Z*1.706+U*.686)
		c.drum(mist,Vector3.ZERO,.425,.095,ICE,.315,12)
		c.drum(mist,U*.322,.106,.65,c.LIT,.051,8).position.x = .25
		spray.append(mist)
		var platen = train.back()
		var stone := M.new(true)
		stone.disk(.48,.24,.34,GOLD,16,true)
		stone.disk(2.06,.48,.18,INK,32,true)
		stone.ring(1.86,2.1,.58,.124,GOLD,32)
		stone.ring(1.44,1.74,.592,.072,GLASS[k],32)
		for j in 12:
			stone.bar(j*PI/6,.61,1.42,.116,.62,.083,GOLD,.33)
		stone.attach(platen,c.metal)
		var blanks := []
		for tint in GLASS:
			var glass = c.group(platen,U*.688)
			c.drum(glass,U*.38,1.18,.76,tint,1.295,8)
			c.drum(glass,U*.95,1.295,.38,ICE,.97,8)
			c.drum(glass,U*1.47,.97,.66,tint,.29,8)
			blanks.append(glass)
		lenses.append(blanks)
	c.box(base,bed(map,1)-Z*3.-U*.96,Vector3(1.31,.46,6.),SEA)
	map.Batch.bake_upright(base,c.metal)
	for lamp in lamps: map.Batch.bake_upright(lamp,c.metal)
	for blanks in lenses:
		for blank in blanks: map.Batch.bake_upright(blank,c.metal)

func sync(map,s):
	if not P.open(s):
		if root: root.hide()
		return
	P.init(s)
	if not root: build(map)
	root.position = map.coast.root.position+offset(map)
	root.show()
	var f: Dictionary = s.fleet.prism
	var powered := P.powered_bed(s)
	halo.visible = powered>=0 and f.lit<P.TOTAL
	if halo.visible:
		halo.position = bed(map,powered)+U*(.628+1.75)
		halo.material_override = ray_material[powered]
	for k in 3:
		var phi: float = map.coast.edges[P.PORT[k]].phase
		for j in LENGTH[k]:
			phi = map.city.mesh_phase(PI,phi,32,48 if j==LENGTH[k]-1 else 32)
			lines[k][j].rotation.y = fmod(phi,TAU)
		if k==2: output_phase = phi
		var bed: Array = f.beds[k]
		spray[k].visible = not bed.is_empty() and k==f.water
		for j in 3:
			var lens = lenses[k][j]
			lens.visible = not bed.is_empty() and P.kind(s,bed[0])==j
			if lens.visible:
				lens.scale.y = .21+.79*P.progress(s,bed[0])
				var j0 := P.treatment(s,bed[0])
				var overlay = glaze[j0%3] if j0>=0 else null
				var glass = lens.get_child(0)
				if glass.material_overlay!=overlay: glass.material_overlay = overlay
	var u := 0.
	for i in P.size(s): u += P.progress(s,i)/P.size(s)
	for j in P.TOTAL:
		lamps[j].visible = j<f.lit or (j==f.lit and u>0.)
		lamps[j].scale.y = 1. if j<f.lit else maxf(.001,u)
		beams[j].visible = j<f.lit
		if beams[j].visible: beams[j].position = lamps[j].position+U*2.86-beams[j].basis.y*5.

func point(game,k: int) -> Vector2:
	return game.screen_point(root.global_position+bed(game.north,k)+U*.87)

func card(i: int) -> Rect2:
	return Rect2(813+(i%2)*202,213+(i/2)*73,194,65)

func pin(k: int) -> Rect2:
	return Rect2(813+k*202,479,194,46)

func lamp_point(game,j: int) -> Vector2:
	return game.screen_point(lamps[j].global_position+U*1.42)

func light_at(game,p: Vector2) -> int:
	var best := 32.
	var which := -1
	for j in P.count(game.state):
		var dist := p.distance_to(lamp_point(game,j))
		if dist<best:
			best = dist
			which = j
	return which

func tag_point(game,k: int) -> Vector2:
	return point(game,k)+Vector2([-111.,-101.,86.][k],78.)

func tag_at(game,p: Vector2) -> int:
	for k in 3:
		var height := 77 if P.linked(game.state,k)>=0 else 53
		if Rect2(tag_point(game,k)-Vector2(66,26),Vector2(132,height)).has_point(p): return k
	return -1

# Only flash new pulses while looking at the Fjord. A loaded save
# or a camera return should never replay an old hit.
var fired := 0
var flashes := {}
func track_light(game,dt: float):
	var s = game.state
	var n := P.count(s)
	if not inside or n!=prior: flashes.clear()
	for k in flashes.keys():
		flashes[k].age += dt
		if flashes[k].age>=.85: flashes.erase(k)
	var mask := 0
	if inside and n<P.TOTAL:
		var f: Dictionary = s.fleet.prism
		for j in f.get("light",{}).values(): mask |= 1<<j
		if n==prior and mask!=fired:
			for k in 3:
				if not f.beds[k]: continue
				var i: int = f.beds[k][0]
				var j := P.treatment(s,i)
				if j<0 or fired & (1<<j): continue
				flashes[k] = {"lamp":j,"age":0.,"quick":j%3==P.kind(s,i)}
				if j==P.linked(s,k): game.north.organ.sound(game,17,j%3,-13.)
	fired = mask

func show_light(h):
	for k in flashes:
		var ray: Dictionary = flashes[k]
		var u: float = ray.age/.85
		var a := lamp_point(h.game,ray.lamp)
		var b := point(h.game,k)
		var tint: Color = GLASS[ray.lamp%3]
		var alpha := 1.-u
		var end := a.lerp(b,minf(1.,u*5.))
		h.draw_line(a,end,Color(tint,.32*alpha),10,true)
		h.draw_line(a,end,Color(h.WHITE,alpha),2,true)
		h.draw_circle(end,5,h.WHITE)
		h.ring(b,39.+28.*u,tint,alpha)
		if held<0:
			h.panel(b.x-53,b.y-16,106,32,h.INK,tint,12)
			h.label(b.x-53,b.y+6,"−62% turns" if ray.quick else "−70% load",16,tint,true,106)

func guide(h,s,beam: Dictionary) -> String:
	if not P.active(s) or not P.count(s): return ""
	var g = h.game
	var choices := []
	for j in P.count(s):
		if P.available(s,j): choices.append(j)
	if not choices: return ""
	if held in range(60,72) and not P.linking(s):
		g.north.arrow(h,lamp_point(g,held-60),g.north.pointer,GLASS[(held-60)%3])
	var offered := false
	var early := false
	for k in 3:
		var bed: Array = s.fleet.prism.beds[k]
		if bed and P.treatment(s,bed[0])<0 and not P.charged(s,P.linked(s,k)): early = true
		if not P.ready(s,k): continue
		offered = true
		var p := point(g,k)
		var ink: Color = GLASS[P.kind(s,bed[0])]
		h.ring(p,43,ink)
		if held in range(60,72) and P.available(s,held-60):
			var quick := (held-60)%3==P.kind(s,bed[0])
			h.panel(p.x-57,p.y-16,114,32,h.INK,ink,10)
			h.label(p.x-57,p.y+6,"−62% turns" if quick else "−70% load",16,ink,false,114)
	if not offered: return "At 20%, drag a beacon to the glass" if early else ""
	for j in choices:
		var center := lamp_point(g,j)
		h.ring(center,23,GLASS[j%3])
	if held<0 and beam:
		var a := lamp_point(g,beam.lamp)
		var b := point(g,beam.bed)
		var from := a.move_toward(b,24.)
		var to := b.move_toward(a,53.)
		var tint: Color = GLASS[beam.lamp%3]
		h.ring(a,28,tint)
		if a.distance_to(b)>92.:
			g.north.arrow(h,from,to,tint,false)
			h.draw_circle(from.lerp(to,fposmod(float(g.island.time)*.8,1.)),4,h.WHITE)
	if held in range(60,72):
		return "Match the glass for fewer turns   •   Another colour eases torque"
	return "Drag a lit beacon to a ringed bed   •   One pulse per beacon per lens"

func hit(game,p: Vector2) -> int:
	for k in 3:
		if p.distance_to(point(game,k))<55: return k
	return -1

func trace(game,p: Vector2):
	if held not in range(80,83) or off_rim: return
	var v := p-point(game,held-80)
	var step := angle_difference(origin_angle+sweep,v.angle())
	if v.length()<18. or v.length()>85. or absf(step)>PI*.45:
		off_rim = true
		return
	sweep += step
	if absf(sweep)>.15: tapped = false

# Forecast off the input thread. The worker owns its simulation and
# results until joined. A new drag invalidates even a same-card replay.
class BedTimes:
	var key: Array
	var values := PackedFloat64Array()
	var drives := PackedVector3Array()
	func calculate(trial,i: int):
		for k in 3:
			var quote = trial.prism_forecast(i,k)
			values.append(quote.seconds)
			drives.append(quote.drive)

var times := PackedFloat64Array()
var drives := PackedVector3Array()
var refresh := 0.
var quote_key := []
var serial := 0
var request := -1
var pending: BedTimes

func finish_request():
	if request<0: return
	WorkerThreadPool.wait_for_task_completion(request)
	request = -1
	if pending.key==quote_key and held>=0:
		times = pending.values
		drives = pending.drives
	pending = null

func compare(s,dt: float):
	if request>=0 and WorkerThreadPool.is_task_completed(request): finish_request()
	if held<0 or held>=P.size(s) or stage!=P.count(s): return
	var f: Dictionary = s.fleet.prism
	var paid: bool = f.cut.has(held) or s.brass>=P.price(s,held)
	var key := [serial,stage,held,f.beds[0].size(),f.beds[1].size(),f.beds[2].size(),
		s.drive,s.governor,s.couplings[4],s.Honey.gear(s),s.Honey.shifting(s),
		s.reserve>0.,s.queued_winds,paid]
	if key!=quote_key:
		quote_key = key
		times.clear()
		refresh = 0.
	refresh -= dt
	if request>=0 or refresh>0. or not paid or P.progress(s,held)>=1.: return
	refresh = .25
	pending = BedTimes.new()
	pending.key = key
	var work := pending.calculate.bind(s.simulation_copy(),held)
	request = WorkerThreadPool.add_task(work,false,"Prism bed times")

func comparison(h,s,aim: int) -> Array:
	var f: Dictionary = s.fleet.prism
	var old := P.location(s,held)
	if P.progress(s,held)>=1.: return ["Polished","Choose an unfinished facet"]
	if not f.cut.has(held) and s.brass<P.price(s,held):
		return ["Need %s more brass"%h.amount(ceili(P.price(s,held)-s.brass)),"Release away from the beds to cancel"]
	if times.size()!=3: return ["Comparing beds","Hold over a bed to preview"]
	var best := 0
	for k in range(1,3):
		if times[k]<times[best]: best = k
	if aim<0:
		if old>=0: return ["Move glass to another bed","Progress stays with the glass   •   Tap the card to lift"]
		return ["Compare the three beds","Times include all assigned glass   •   Release away to cancel"]
	var name := "%s   •   %.1f turns left"%[P.GLASS[aim],(1.-P.progress(s,held))*P.turns(s,aim,held)]
	if old!=aim and f.beds[aim].size()>=P.capacity(s):
		return [name,"Bed full   •   Try another bed"]
	if is_inf(times[aim]): return [name,"Drive would stop   •   Release away to cancel"]
	var time: String = h.duration_text(times[aim])
	if old==aim: return [name,"Keep here   •   All assigned glass in ~"+time]
	var verb := "Move" if old>=0 else "Fit"
	if f.beds[aim]: verb = "Queue #%d"%(f.beds[aim].size()+1)
	if old>=0 and is_finite(times[old]):
		return [name,"%s   •   All glass   ~%s → ~%s"%[verb,h.duration_text(times[old]),time]]
	if times[aim]>times[best]+.1:
		return [name,"%s   •   %s saves ~%s"%[verb,P.GLASS[best],h.duration_text(times[aim]-times[best])]]
	return [name,verb+"   •   Fastest   •   All assigned glass in ~"+time]

func press(game,p: Vector2) -> bool:
	held = -1
	if not inside:
		var entrance: Rect2 = game.north.RIDGE_LINK if game.north.coast.wide else LINK
		if game.north.coast.inside and P.open(game.state) and entrance.has_point(p):
			held = 50
			return true
		return false
	serial += 1
	times.clear()
	refresh = 0.
	until = 0
	stage = P.count(game.state)
	if close:
		held = 51
		return true
	if stage<P.TOTAL and COOL.has_point(p):
		held = 52
		return true
	for i in P.size(game.state):
		if card(i).has_point(p): held = i
	if stage>=2 and stage<P.TOTAL:
		for k in 2:
			if pin(k).has_point(p): held = 20+k
	for k in 4:
		if game.north.organ.button(4+k).has_point(p): held = 30+k
	if P.linking(game.state):
		var tag := tag_at(game,p)
		if tag>=0 and P.linked(game.state,tag)>=0:
			held = 90+tag
			return true
	if P.active(game.state) or P.linking(game.state):
		var j := light_at(game,p)
		if j>=0:
			held = 60+j
			return true
	var k := hit(game,p)
	if k>=0:
		held = 10+k
		var v := p-point(game,k)
		if v.length()>=28. and P.can_finish(game.state,k):
			held = 80+k
			piece = game.state.fleet.prism.beds[k][0]
			origin_angle = v.angle()
			sweep = 0.
			off_rim = false
			tapped = true
	if held in range(6): compare(game.state,0.)
	return true

func warn_player(message: String):
	feedback = message
	until = Time.get_ticks_msec()+2200

func release(game,p: Vector2):
	trace(game,p)
	var a := held
	held = -1
	var s = game.state
	if a==50:
		var entrance: Rect2 = game.north.RIDGE_LINK if game.north.coast.wide else LINK
		if entrance.has_point(p): game.north.view_prism(game,false)
		return
	if a==51:
		game.north.view_prism(game,false)
		return
	if not inside or stage!=P.count(s): return
	var k := hit(game,p)
	var f: Dictionary = s.fleet.prism
	if a==52:
		if not COOL.has_point(p): return
		if not P.toggle(s):
			warn_player("Finish a cooled facet on three lenses to unlock Auto cool")
			return
		warn_player("Auto cool   •   Tap a bed to take over" if P.automatic(s) else "Manual cooling   •   Tap a busy bed")
		game.play_sound(game.LATCH,-6.)
		game.save()
		return
	if a in range(80,83):
		focus = a-80
		if not f.beds[focus] or f.beds[focus][0]!=piece: return
		if tapped and not off_rim: a = 10+focus
		elif Rect2(794,202,435,236).has_point(p): a = 10+focus
	if a in range(80,83):
		if off_rim or absf(sweep)<SWEEP:
			warn_player("Follow the rim for a third of a turn")
			return
		elif not P.polish(s,focus,piece,1 if sweep>0. else -1):
			warn_player("Too heavy   •   Sweep counterclockwise to ease the load")
			return
		else:
			warn_player("Deep cut   •   38% fewer turns, 22% more load" if sweep>0. else "Light cut   •   38% less load")
	elif a in range(90,93):
		if tag_at(game,p)!=a-90 or not P.link(s,a-90,-1): return
		warn_player("Unlinked   •   Drag a beacon to the glass for a single pulse")
	elif a in range(60,72):
		var tag := tag_at(game,p)
		if P.linking(s) and tag>=0:
			if not P.link(s,tag,a-60): return
			game.play_sound(game.LATCH,-6.)
			warn_player("Linked   •   Once per lens at 20%   •   Tap the bed name to unlink")
			game.save()
			return
		if not P.available(s,a-60):
			if P.charged(s,a-60):
				warn_player("Already linked   •   Tap the bed name to free this beacon")
				return
			warn_player("This beacon recharges on the next lens")
			return
		if not P.focus(s,a-60,k):
			warn_player("Aim at untreated glass after 20%")
			return
		focus = k
		warn_player("Matched light   •   62% fewer remaining turns" if (a-60)%3==P.kind(s,f.beds[k][0]) else "Tempered glass   •   70% less polishing load")
	elif a in range(6):
		if P.location(s,a)>=0 and card(a).has_point(p):
			if not P.lift(s,a): return
		elif k>=0:
			if P.location(s,a)==k: return
			if not P.place(s,a,k,true):
				if f.cut.get(a,0.)==1.: warn_player("Facet already polished")
				elif f.beds[k].size()>=P.capacity(s): warn_player("Bed full   •   Tap a card to lift a facet")
				elif s.Honey.pending(s): warn_player("Wait for the Apiary drive to clear")
				else: warn_player("Need more brass to buy the blank")
				return
			focus = k
		else: return
	elif a in range(10,13):
		focus = a-10
		if k==focus:
			if not P.cool(s,k):
				warn_player("Drag a glass blank onto this bed first")
				return
		elif Rect2(794,202,435,236).has_point(p) and f.beds[focus]:
			if not P.lift(s,f.beds[focus][0]): return
		else: return
	elif a in range(20,22):
		if not pin(a-20).has_point(p): return
		if not P.spec(s,a-20):
			warn_player("Three pins maximum" if f.pins[a-20]==3 else "Light two beacons to earn a pin")
			return
	elif a in range(30,34):
		if not game.north.organ.button(a-26).has_point(p): return
		if a==33: s.Honey.allocate(s,0)
		else:
			if s.Honey.shifting(s): s.Honey.allocate(s,0)
			s.Honey.shift(s,a-30)
	else: return
	game.play_sound(game.LATCH if a>=10 else game.SEAT,-6.)
	game.save()

func cut_comparison(h,s,k: int):
	for mode in [-1,1]:
		var quote := P.preview(s,k,piece,mode,true)
		var x := 55 if mode<0 else 410
		var ink: Color = h.MINT if mode<0 else h.GOLD
		var engaged: bool = sweep*mode>.1
		var label := "Light   •   Counterclockwise" if mode<0 else "Deep   •   Clockwise"
		var time := "~%.1f s"%quote.z if is_finite(quote.z) else "Stall"
		h.panel(x,112,340,74,h.PANEL if engaged else h.INK,ink,14)
		h.label(x,140,label,18,ink,true,340)
		h.label(x,168,"%s   •   %.1f / %.1f N·m"%[time,quote.x,quote.y],17,h.WHITE if is_finite(quote.z) else h.CORAL,false,340)

func finishing_guide(h,s) -> String:
	var offered := false
	if held in range(80,83):
		var bed: Array = s.fleet.prism.beds[held-80]
		if not bed or bed[0]!=piece: return "Facet complete   •   Release to continue"
	for k in 3:
		if not P.can_finish(s,k): continue
		var p := point(h.game,k)
		if held==80+k:
			if off_rim: return "Release and start again on the rim"
			cut_comparison(h,s,k)
			for direction in [-1,1]:
				var ink: Color = h.GOLD if direction>0 else h.MINT
				var end: float = origin_angle+direction*SWEEP
				h.draw_arc(p,40,origin_angle,end,40,h.INK,10,true)
				h.draw_arc(p,40,origin_angle,end,40,ink,2,true)
				h.draw_circle(p+Vector2.from_angle(end)*40.,6,ink)
			var ink: Color = h.GOLD if sweep>0. else h.MINT
			h.draw_arc(p,40,origin_angle,origin_angle+clampf(sweep,-SWEEP,SWEEP),40,ink,7,true)
			var effect := "−38% turns   •   +22% load" if sweep>0. else "−38% load"
			if absf(sweep)<.1: return "Clockwise for fewer turns   •   Counterclockwise for less load"
			return ("Release   •   " if absf(sweep)>=SWEEP else "Keep sweeping   •   ")+effect
		if held>=0: continue
		offered = true
		for direction in [-1,1]:
			var ink: Color = h.GOLD if direction>0 else h.MINT
			var end: float = PI/2+direction*SWEEP
			h.draw_arc(p,38,PI/2,end,32,h.INK,7,true)
			h.draw_arc(p,38,PI/2,end,32,ink,3,true)
			h.game.north.arrow(h,p+Vector2.from_angle(end-direction*.34)*38.,p+Vector2.from_angle(end)*38.,ink,false)
		h.draw_circle(p+Vector2.DOWN*38.,6,h.WHITE)
	return "Sweep rim from white dot   •   Gold saves turns   •   Teal eases load" if offered else ""

func lesson(h,s):
	var f: Dictionary = s.fleet.prism
	var first: bool = f.lit==0
	var headline := "Light the amber beacon"
	var lines := ["Match glass to its bed for fewer turns.","This beacon will help cut the next lens."]
	if first and not P.active(s) and held<0:
		h.ring(point(h.game,0),53,h.GOLD)
	if first and P.active(s):
		headline = "Shape the first lens"
		var k := P.location(s,0)
		lines = ["Tap the bed to cool it and ease the load.","At 45%, sweep from the white dot."]
		if f.water==k: lines[0] = "Coolant cuts this load by 47%."
		if P.finish_mode(s,0): lines[1] = "The finished lens will power a beacon."
	if not first:
		headline = "Amber beacon lit"
		lines = ["At 20%, drag its light to Beryl or Iris.","A different colour cuts facet load by 70%."]
		if P.available(s,0):
			h.ring(lamp_point(h.game,0),27,GLASS[0])
		else:
			lines = ["Pulse used   •   Recharges on the next lens.","Matching light saves 62% of remaining turns."]
	h.label(815,339,headline,20,h.GOLD,true)
	for k in 2: h.label(815,375+29*k,lines[k],17,h.WHITE)
	for k in 2: h.panel(815+k*201,480,191,6,h.GOLD if k<f.lit else h.EDGE,h.EDGE,3)
	h.label(815,516,"First pin   •   %d / 2 beacons"%f.lit,17,h.MINT)

func pin_rack(h,s,info: String):
	var f: Dictionary = s.fleet.prism
	var plan := P.pin_plan(s,held-20) if stage==f.lit else []
	if held in [20,21]:
		if not plan: info = "No pin available for this slot"
		else: info = "Release to fit   •   Slide away to cancel"
	h.label(815,460,info,17,h.FAINT)
	for k in 2:
		var r := pin(k)
		var step := 9 if k==0 else 11
		var label := "Turns" if k==0 else "Load"
		var value: int = f.pins[k]*step
		label += "   −%d%%"%value if value else "   0%"
		if plan and plan[k]!=f.pins[k]:
			label += " → −%d%%"%(plan[k]*step) if plan[k] else " → 0%"
		var tint: Color = h.MINT if held==20+k else (h.GOLD if P.spare(s)>0 else h.EDGE)
		h.panel(r.position.x,r.position.y,194,46,h.PANEL,tint,11)
		h.label(r.position.x,508,label,16 if plan else 18,h.WHITE,false,194)

func overlay(h) -> Array:
	var game = h.game
	var s = game.state
	var f: Dictionary = s.fleet.prism
	var title := "Prism Fjord   •   %d / 12 beacons"%f.lit
	var tip := "Drag a blank to its colour   •   Other beds need 55% more turns"
	var powered := P.powered_bed(s)
	if powered>=0:
		tip = "Drag another colour to "+P.GLASS[powered]+"   •   25% fewer turns, 35% more load"
	var rpm: float = s.speed*s.ratio(s.drive)*s.gearing(s.couplings[4])*s.Honey.ratio(s.Honey.gear(s))*60/TAU
	if close:
		if f.lit==P.TOTAL: game.north.ridge_link(h,"Heliograph   [H]","Route light through the mirrors")
		return ["%s   •   %.1f rpm"%[P.GLASS[focus],rpm*P.ratio(s,focus)],"V or tap to return"]
	h.panel(791,116,440,550,h.INK,h.EDGE,20)
	h.label(814,158,"Prism Fjord",26,h.WHITE,true)
	if f.lit<P.TOTAL:
		var trained := P.cooled(s)
		var ink: Color = h.MINT if P.automatic(s) else (h.GOLD if trained==3 else h.FAINT)
		var text := "Cool lenses   %d / 3"%trained if trained<3 else ("Auto cool   On" if P.automatic(s) else "Auto cool   Off")
		h.panel(COOL.position.x,COOL.position.y,COOL.size.x,COOL.size.y,h.PANEL,ink,12)
		h.label(COOL.position.x,156,text,17,ink,true,COOL.size.x)
	var subtitle := "Lens %d   •   %d slot%s per bed"%[mini(f.lit+1,12),P.capacity(s),"s" if P.capacity(s)>1 else ""]
	var comparing: bool = stage==f.lit and held in range(P.size(s))
	var aim := hit(game,game.north.pointer) if comparing else -1
	if f.lit==3: subtitle = "Next beacon powers a bed for faster cuts"
	if powered>=0 and f.lit<P.TOTAL: subtitle = P.GLASS[powered]+" powered   •   Try a different colour here"
	if comparing: subtitle = "Time to finish all assigned glass" if times else "Turns remaining on this facet"
	if f.lit==5 and not comparing: subtitle = "Light beacon six to link lights to beds"
	if P.linking(s) and not comparing and not f.has("links"): subtitle = "Auto pulse   •   Drag a beacon to a bed name"
	var unlocked: bool = not comparing and f.lit<P.TOTAL and P.cooled(s)==3 and not f.has("auto_cool")
	if unlocked: subtitle = "Auto cool unlocked   •   Follows the heaviest bed"
	h.label(814,193,subtitle,16 if unlocked else 17,h.GOLD if unlocked else h.FAINT)
	for k in 3:
		var p := point(game,k)
		var bed: Array = f.beds[k]
		var tint: Color = GLASS[k]
		var wet: bool = f.water==k and not bed.is_empty()
		if bed:
			h.draw_arc(p,51,-PI/2,TAU*P.progress(s,bed[0])-PI/2,64,h.GOLD,5,true)
		if wet: h.ring(p,56,h.MINT)
		var line := "%.1f rpm"%(rpm*P.ratio(s,k))
		if comparing:
			line = "%.1f turns"%((1.-P.progress(s,held))*P.turns(s,k,held))
			if times:
				if bed.size()>=P.capacity(s) and P.location(s,held)!=k: line = "Full"
				elif is_inf(times[k]): line = "Stall"
				else: line = "~"+h.duration_text(times[k])
			if k==aim: h.ring(p,54,h.GOLD)
		elif bed:
			line = "%.1f N·m"%P.load_of(s,k,bed[0])
		var tag := tag_point(game,k)
		var boost: bool = k==powered and f.lit<P.TOTAL
		h.panel(tag.x-66,tag.y-26,132,53,h.INK,h.GOLD if boost else (h.MINT if wet else h.EDGE),13)
		if boost:
			h.panel(tag.x-49,tag.y-49,98,23,h.GOLD,h.GOLD,8)
			h.label(tag.x-49,tag.y-32,"Powered",15,h.INK,true,98)
		h.label(tag.x-66,tag.y-4,P.GLASS[k]+("   •   Cool" if wet else ""),16,tint,true,132)
		h.label(tag.x-66,tag.y+18,line,16,h.WHITE,false,132)
		var lamp := P.linked(s,k)
		if P.linking(s) and held in range(60,72):
			var aimed := tag_at(game,game.north.pointer)==k
			h.panel(tag.x-66,tag.y-26,132,53,h.INK,h.GOLD if aimed else h.MINT,13)
			h.label(tag.x-66,tag.y-4,P.GLASS[k],16,tint,true,132)
			h.label(tag.x-66,tag.y+18,"Link here",16,h.GOLD if aimed else h.MINT,false,132)
		elif lamp>=0:
			var lit := P.charged(s,lamp)
			var hue: Color = GLASS[lamp%3] if lit else h.FAINT
			h.panel(tag.x-56,tag.y+26,112,24,h.INK,hue,8)
			var status := "%s 20%%"%P.GLASS[lamp%3] if lit else "%s used"%P.GLASS[lamp%3]
			if lit and bed and P.treatment(s,bed[0])<0:
				status = "−62% turns" if P.kind(s,bed[0])==lamp%3 else "−70% load"
			elif comparing and lit and P.treatment(s,held)<0 and not bed:
				status = "−62% turns" if P.kind(s,held)==lamp%3 else "−70% load"
			h.label(tag.x-56,tag.y+43,status,14,hue,true,112)
			if held==90+k:
				var end := lamp_point(game,lamp)
				game.north.arrow(h,tag.move_toward(end,68.),end,hue)
	for i in P.size(s):
		var r := card(i)
		var x := r.position.x
		var y := r.position.y
		var kind := P.kind(s,i)
		var k := P.location(s,i)
		var done := P.progress(s,i)
		var label := "%dM brass"%(P.price(s,i)/1000000)
		if f.cut.has(i): label = "Lifted   %d%%"%(done*100.)
		if done==1.: label = "Polished"
		if k>=0:
			var slot: int = f.beds[k].find(i)
			label = P.GLASS[k]+("   %d%%"%(done*100.) if slot==0 else "   #%d"%(slot+1))
			if slot==0 and rpm>.1:
				var seconds := ceili(60.*P.turns(s,k,i)*(1.-done)/(rpm*P.ratio(s,k)))
				label += "   ~%ds"%seconds
		var highlight: bool = held==i or (not f.lit and k<0 and held<0)
		h.panel(x,y,194,65,h.PANEL,h.GOLD if highlight else h.EDGE,12)
		h.label(x+14,y+25,"%d   %s"%[i+1,P.GLASS[kind]],18,GLASS[kind],true)
		var mode := P.finish_mode(s,i)
		if mode and done<1.: h.label(x+119,y+25,"Deep" if mode>0 else "Light",15,h.GOLD if mode>0 else h.MINT)
		h.label(x+14,y+50,label,16,h.MINT if done==1. else h.WHITE)
	if f.lit<2:
		lesson(h,s)
	if f.lit==2:
		h.label(815,392,"Next beacon adds a slot to each bed.",17,h.MINT)
	if f.lit>=P.TOTAL:
		h.label(815,305,"Twelve beacons lit",24,h.GOLD,true)
		h.label(815,340,"The passage through the fjord is open.",17,h.WHITE)
		h.panel(814,367,390,48,h.PANEL,h.GOLD,11)
		h.label(814,398,"Heliograph   [H]",18,h.GOLD,true,390)
		tip = "Select a bed and press V to inspect the drive"
	elif P.active(s):
		tip = ("Tap a bed to take over cooling" if P.automatic(s) else "Tap a bed to cool it") + "   •   Drag a card to move it   •   V to inspect"
	var beam := P.pulse(s) if held<0 else {}
	if held<0 or held in range(60,72):
		var prompt := guide(h,s,beam)
		if prompt: tip = prompt
	show_light(h)
	var rim_tip := finishing_guide(h,s)
	if rim_tip: tip = rim_tip
	var info := ""
	if f.lit>=2:
		info = "Tap a bonus to transfer a pin" if not P.spare(s) else "Fit a pin   •   Choose Turns or Load"
	if comparing:
		info = "On drop   •   Torque needed / available"
		if powered>=0 and aim==powered and P.kind(s,held)!=aim:
			info = "Powered cut   •   −25% turns, +35% load"
	if held in range(80,83) and not off_rim:
		info = "Current drive   •   Torque needed / available"
	if f.lit>=2 and f.lit<P.TOTAL: pin_rack(h,s,info)
	elif info and f.lit<2: h.label(815,460,info,17,h.FAINT)
	var v: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
	if P.active(s) and v.z<=0.: tip = "Stalled   •   Choose 24 → 40 and press 1 or lift a facet"
	if held in [20,21] and stage==f.lit:
		title = "Polishing pins   •   Preview"
		tip = "Turns shorten the cut   •   Load eases torque across all three beds"
	if held<0 and f.lit<P.TOTAL:
		var advice := P.advice(s,beam)
		if advice and (not P.active(s) or v.z>0.):
			tip = advice[0]+"   •   "+advice[1]
		if stage==f.lit and Time.get_ticks_msec()<until: tip = feedback
	var preview := aim>=0 and times.size()==3 and drives[aim]!=Vector3.ZERO
	if preview: v = drives[aim]
	var drive_name := "On drop" if preview else "Drive"
	h.label(814,568,"%s   %.1f / %.1f N·m   •   %.1f rpm"%[drive_name,v.x,v.y,v.z],17,h.CORAL if preview and v.z<=0. else h.MINT)
	for k in 4:
		var r: Rect2 = game.north.organ.button(k+4)
		var on: bool = s.Honey.shifting(s) if k==3 else k==s.Honey.gear(s)
		var ink: Color = h.GOLD if on else h.WHITE
		h.panel(r.position.x,r.position.y,r.size.x,r.size.y,h.PANEL,ink if on else h.EDGE,11)
		h.label(r.position.x,r.position.y+29,["24 → 40","32 → 32","40 → 24","Auto"][k],16,ink,false,r.size.x)
	if P.linking(s):
		if held in range(60,72):
			var j := held-60
			var p := lamp_point(game,j)
			var dst := tag_at(game,game.north.pointer)
			var end: Vector2 = game.north.pointer
			if dst>=0:
				var center := tag_point(game,dst)
				var toward := center.direction_to(p)
				end = center+toward*(6.+1./maxf(absf(toward.x)/66.,absf(toward.y)/26.))
			if p.distance_to(end)>12: game.north.arrow(h,p,end,GLASS[j%3])
			if dst>=0:
				title = "%s light → %s bed"%[P.GLASS[j%3],P.GLASS[dst]]
				tip = "Release to link   •   Match glass for −62% turns or mix for −70% load"
				if not P.charged(s,j): tip = "Recharges next lens   •   Release to link"
			elif not P.available(s,j):
				tip = "Drag to another bed name to move this link" if P.charged(s,j) else "Spent   •   Drop on a bed name to link next lens"
			elif hit(game,game.north.pointer)<0:
				tip = "Drop on a bed name to link   •   Drop on ready glass for one pulse"
		elif held in range(90,93): tip = "Release on the bed name to unlink   •   Slide away to keep"
		elif held<0 and not f.has("links") and not P.active(s):
			for j in f.lit: h.ring(lamp_point(game,j),24,GLASS[j%3])
	if comparing:
		if game.north.pointer.x<767.:
			game.north.arrow(h,Vector2(781,card(held).get_center().y),game.north.pointer,GLASS[P.kind(s,held)])
		return comparison(h,s,aim)
	return [title,tip]
