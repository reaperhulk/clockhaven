extends RefCounted
const W = preload("res://weaving.gd")
const M = preload("res://metalwork.gd")
const O = preload("res://orchard.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const GOLD := Color("d89647")
const SUN := Color("ffdb86")
const INK := Color("172842")
const TEAL := Color("215660")
const RED := Color("973d31")
const COLORS := [Color("ec4759"),Color("18baba"),Color("8143db")]
const TEXT := [Color("ff9588"),Color("80f9ed"),Color("d8acff")]
const CARD := Rect2(810,167,398,34)
const LINK := Rect2(814,515,392,42)
const CLOTH_HEIGHT := 1.23
const GAP := .99
var root: Node3D
var inside := false
var wide := false
var focus := -1
var held := -1
var stage := -1
var caught := -1
var offcut := -1
var pickup := -1
var heard := -1
var inlets := []
var stations := []
var batches := []
var meshes := {}
var mounts := []
var notice := ""
var until := 0

# Compare first-band sweeps only. A partly filled loom has independent
# clutch phases and may need a different yarn on each side.
class Links:
	var identity: Array
	var times := {}
	var savings := {}
	var best := -1
	func forecast(trial):
		var finishes := O.dyes(trial,W.count(trial))
		for dye in 3:
			var seconds: float = trial.loom_link_seconds(dye)
			if not is_finite(seconds): continue
			times[dye] = seconds
			if best<0 or seconds<times[best]: best = dye
			if dye==finishes.x or dye==finishes.y:
				var plain: float = trial.loom_link_seconds(dye,true)
				savings[dye] = plain-seconds

var request := -1
var pending: Links
var links: Links
var identity := []
var refresh := 0.

func finish_request():
	if request<0: return
	WorkerThreadPool.wait_for_task_completion(request)
	request = -1
	if pending.identity==identity: links = pending
	pending = null

func compare(s,dt: float):
	if request>=0 and WorkerThreadPool.is_task_completed(request): finish_request()
	var n := W.count(s)
	if wide or n>=6 or not s.couplings[4] or not W.can_sweep(s,0) or W.spool(s,0) or W.card_available(s):
		identity = []
		links = null
		return
	var current := [n,O.dyes(s,n),s.drive,s.governor,s.couplings[4],s.Honey.gear(s),s.Honey.shifting(s),
		s.reserve>0.,s.queued_winds,s.brass>=2*W.PRICE[0],s.brass>=2*W.PRICE[1],s.brass>=2*W.PRICE[2]]
	if current!=identity:
		identity = current
		links = null
		refresh = 0.
	refresh -= dt
	if request>=0 or refresh>0.: return
	refresh = .5
	pending = Links.new()
	pending.identity = current
	request = WorkerThreadPool.add_task(pending.forecast.bind(s.simulation_copy()),false,"First band times")

static func bay(s) -> int:
	return mini(5,W.count(s)/6)

func inlet(map,i: int) -> Vector3:
	var id := i*6+5
	return map.opal.slots[id]+X*.05*(O.TEETH[map.opal.layout[id]]+32)

func shaft(map,n: int,j: int) -> Vector3:
	var base := inlet(map,2*(n/6)+j)
	return base+X*(.05*(32+W.teeth(n-n%6,j))+3.2*(n%6))

func drum(k: int) -> Mesh:
	if meshes.has(k): return meshes[k]
	var m := M.new()
	var tone: Color = COLORS[k] if k>=0 else TEAL
	m.shell([[.29,0.,INK],[.34,.13,GOLD],[.32,.34,TEAL],[.69,.43,GOLD],
		[.74,.51,RED],[.74,.58,SUN],[.48,.65,INK],[.48,1.34,tone],
		[.69,1.4,INK],[.755,1.47,GOLD],[.755,1.55,SUN],[.52,1.61,RED],
		[.46,1.64,GOLD],[.39,1.68,tone],[.18,1.7,tone],[.16,1.84,INK]],24)
	m.disk(.17,1.86,.065,SUN,12,true)
	for i in 8: m.ring(.47,.496,.71+i*.082,.042,tone.lightened(.16),24)
	for i in 8:
		m.bar(i*PI/4,.22,.46,.055,1.702,.047,SUN)
	m.bar(0.,.16,.68,.085,1.755,.08,SUN)
	meshes[k] = m.bake()
	return meshes[k]

func sheet() -> Mesh:
	if not meshes.has(4):
		var m := M.new(true)
		m.quad(-X,X,X+Z,-X+Z,Color.WHITE)
		meshes[4] = m.bake()
	return meshes[4]

func build_bay(map,i: int):
	var c = map.city
	var fixed = c.group(root,Vector3.ZERO)
	for j in 2:
		var p := inlet(map,2*i+j)
		inlets.append(map.wheel(root,p,32,c.BRASS))
		c.drum(fixed,p-U*.51,.193,.94,GOLD)
		c.drum(fixed,p+U*.15,.39,.28,INK,.24,12)
		c.drum(fixed,p+U*.31,.235,.07,SUN,-1,12)
		c.box(fixed,p+X*8.9-U*.95,Vector3(22.45,.38,1.24),TEAL)
		for side in [-1,1]:
			c.box(fixed,p+X*8.9-U*.72+Z*.56*side,Vector3(22.45,.09,.091),GOLD)
	for n in range(i*6,i*6+6):
		var a := shaft(map,n,0)
		var b := shaft(map,n,1)
		var center := (a+b)*.5
		var mid := center+U*CLOTH_HEIGHT
		var depth := a.z-b.z
		mounts.append(mid+U*.18)
		if i and n%6 in [1,4]:
			var prev := shaft(map,n-6,1)
			var anchor := (prev+a)*.5-U*.96
			var span := prev.z-a.z
			c.box(fixed,anchor,Vector3(1.16,.43,span),TEAL)
			for side in [-1,1]:
				c.box(fixed,anchor+X*side*.54+U*.28,Vector3(.1,.16,span),GOLD)
			for k in 15:
				c.box(fixed,anchor+U*.24+Z*(k-7)*.29,Vector3(.98,.06,.19),RED)
		c.box(fixed,center-U*1.14,Vector3(2.97,.51,depth+1.1),INK)
		if n%6:
			c.drum(fixed,center-U*2.38,.515,2.1,TEAL,1.05,8)
			c.drum(fixed,center-U*1.79,.962,.12,GOLD,-1,8)
			c.drum(fixed,center-U*3.37,.59,.15,GOLD,.6,8)
		c.box(fixed,mid-U*.148,Vector3(2.64,.157,depth-1.98),INK)
		for k in 15:
			c.box(fixed,mid-U*.049+X*(k-7)*.17,Vector3(.026,.024,depth-2.),GOLD)
		c.box(fixed,mid-U*.068,Vector3(.13,.093,depth-1.95),TEAL)
		c.box(fixed,mid-U*.06,Vector3(2.64,.11,.166),GOLD)
		for side in [-1,1]:
			var rail: Vector3 = mid+X*side*1.36
			c.box(fixed,rail-U*.042,Vector3(.102,.19,depth-1.88),GOLD)
			c.box(fixed,rail+U*.073,Vector3(.071,.052,depth-1.89),SUN)
			c.drum(fixed,rail-U*1.165,.079,2.21,GOLD,-1,8)
			c.drum(fixed,rail+U*.172,.127,.22,RED,.055,8)
		for j in 2:
			var p := a if j==0 else b
			var teeth := W.teeth(n,j)
			var gear = map.wheel(root,p,teeth,c.COPPER if teeth==28 else c.BRASS)
			c.drum(fixed,p-U*.51,.155,.89,GOLD)
			c.drum(fixed,p+U*.077,.252,.08,GOLD)
			var spin = c.group(root,p+U*.085)
			var spool := MeshInstance3D.new()
			spool.material_override = c.metal
			spin.add_child(spool)
			var cloth := MeshInstance3D.new()
			cloth.mesh = sheet()
			var fabric := ShaderMaterial.new()
			fabric.shader = preload("res://starcloth.gdshader")
			fabric.set_shader_parameter("motif",float(n%6))
			cloth.material_override = fabric
			root.add_child(cloth)
			var reach := depth*.5-GAP-.087
			var dir := Z*(2*j-1)
			var from := Vector3(mid.x,mid.y,p.z)+dir*GAP
			for k in range(-3,4):
				var eye := from+X*.32*k-U*.055
				var feed := p+U*1.16+dir*.422+X*.071*k
				var strand = c.box(fixed,(eye+feed)*.5,Vector3(.032,.032,eye.distance_to(feed)),SUN)
				strand.look_at(root.to_global(eye))
			cloth.position = from
			cloth.scale = Vector3(1.292,1.,reach)
			cloth.rotation.y = PI if not j else 0.
			var bar = c.group(root,from)
			c.box(bar,U*.069,Vector3(2.59,.121,.15),GOLD)
			c.box(bar,U*.136,Vector3(2.42,.034,.083),SUN)
			for side in [-1,1]: c.drum(bar,X*side*1.17+U*.169,.081,.094,RED,.057,8)
			map.Batch.bake_upright(bar,c.metal)
			stations.append({"gear":gear,"spin":spin,"spool":spool,"cloth":cloth,"bar":bar,
				"start":from,"path":dir*reach,"order":[],"tint":-2,"seated":false,"phase":0.})
	map.Batch.bake_upright(fixed,c.metal)

func wind(s,n: int,j: int,unit: Dictionary):
	var w: Dictionary = s.fleet.weaving
	var order: Array = w.threads[n*2+j]
	var finished: bool = n<w.done
	var fill := 3. if finished else W.progress(s,j)
	var dye := -1
	if order:
		dye = order[mini(order.size()-1,int(fill))]
		if order!=unit.order:
			unit.order = order.duplicate()
			for k in order.size():
				unit.cloth.material_override.set_shader_parameter(["first","second","third"][k],COLORS[order[k]])
	if unit.tint!=dye:
		if batches: ungroup()
		unit.spool.mesh = drum(dye)
		unit.tint = dye
	var linked := bool(w.joined & (1<<n))
	if unit.get("linked")!=linked:
		unit.linked = linked
		unit.cloth.material_override.set_shader_parameter("linked",linked)
	var trim := W.edge(s,n)
	if unit.get("edge",-1)!=trim:
		unit.edge = trim
		unit.cloth.material_override.set_shader_parameter("selvedge",float(trim))
	var details := int(bool(w.stitches[0] & (1<<n)))+int(bool(w.stitches[1] & (1<<n)))
	unit.cloth.material_override.set_shader_parameter("stitches",float(details))
	mark_inlays(w,n,unit)
	unit.bar.position = unit.start+unit.path*fill/3.
	unit.cloth.visible = fill>0.
	unit.cloth.material_override.set_shader_parameter("woven",fill)
	var angle := W.angle(s,j) if not finished else TAU*(W.turns(s,n,0)+W.turns(s,n,1)+W.turns(s,n,2))
	unit.spin.rotation.y = fmod(angle*(-1 if n%2==0 else 1),TAU)
	unit.seated = finished

func mark_inlays(w: Dictionary,n: int,unit: Dictionary):
	var accents: Array = w.get("inlays",{}).get(n,[])
	if unit.get("inlaid",0)!=accents.size():
		unit.inlaid = accents.size()
		unit.cloth.material_override.set_shader_parameter("tricolour",W.tricolour(accents))
		var pattern := Vector3.ZERO
		for k in accents.size(): pattern[k] = 1+accents[k]
		unit.cloth.material_override.set_shader_parameter("inlays",pattern)

func ungroup():
	for batch in batches:
		batch.enable(false)
		batch.free()
	batches.clear()

func sync(map,s):
	if not W.open(s):
		if batches: ungroup()
		if root:
			root.queue_free()
			root = null
			inlets.clear()
			mounts.clear()
			stations.clear()
		return
	W.init(s)
	if not root: root = map.city.group(map,Vector3.ZERO)
	root.position = map.opal.root.position
	while inlets.size()<=2*bay(s): build_bay(map,inlets.size()/2)
	var done := W.count(s)
	for row in inlets.size():
		var tree = map.opal.wheels[row*6+5]
		var phi: float = map.city.mesh_phase(PI/2,tree.phase,O.TEETH[map.opal.layout[row*6+5]],32)
		inlets[row].rotation.y = fmod(phi,TAU)
		var source := 32
		var j := row%2
		for n in range(row/2*6,row/2*6+6):
			var unit: Dictionary = stations[n*2+j]
			var teeth := W.teeth(n,j)
			phi = map.city.mesh_phase(PI/2,phi,source,teeth)
			unit.gear.rotation.y = fmod(phi,TAU)
			unit.phase = phi
			source = teeth
			if n<=done and not unit.seated: wind(s,n,j,unit)
			elif n==done-1 and unit.get("inlaid",0)==2:
				mark_inlays(s.fleet.weaving,n,unit)
			elif unit.tint==-2:
				unit.cloth.hide()
				unit.spool.mesh = drum(-1)
				unit.tint = -1

	if inside and wide:
		if not batches: batches = map.Instances.districts(map,[root,map.opal.root])
		for batch in batches: batch.sync_group(true)
	elif batches: ungroup()

func card(k: int) -> Rect2:
	return Rect2(811,207+k*60,397,52)

func strip(j: int) -> Rect2:
	return Rect2(812,396+j*53,313,47)

func undo(j: int) -> Rect2:
	return Rect2(1131,396+j*53,77,47)

func point(g,n: int,j: int) -> Vector2:
	return g.screen_point(root.global_position+shaft(g.north,n,j)+U*1.57)

func post(g,n: int,k: int) -> Vector2:
	return g.screen_point(root.global_position+mounts[n]+X*(2*k-1)*1.36)

func eye(g,n: int) -> Vector2:
	return g.screen_point(root.global_position+mounts[n])

func hit(g,p: Vector2) -> int:
	var n := W.count(g.state)
	if n>=W.SIZE: return -1
	for j in 2:
		if point(g,n,j).distance_to(p)<43: return j
	return -1

# Enter the inner ring deliberately. A release on that same bobbin
# remains a single placement. Merely crossing the cloth is free.
func catch_yarn(g,p: Vector2):
	if wide or caught>=0 or stage!=W.count(g.state) or not W.can_sweep(g.state,held-10): return
	for j in 2:
		if point(g,stage,j).distance_to(p)<29.:
			caught = j
			return

func press(g,p: Vector2) -> bool:
	caught = -1
	offcut = -1
	pickup = -1
	held = -1
	if not inside:
		if g.north.opal.inside and not g.north.opal.wide and W.open(g.state) and LINK.has_point(p):
			held = 50
			return true
		return false
	if wide:
		held = 51
		return true
	stage = W.count(g.state)
	for k in 4:
		if g.north.organ.button(k+4).has_point(p): held = 30+k
	if stage==W.SIZE: return true
	if W.card_available(g.state):
		var source := W.pattern_source(g.state)
		if source/6==stage/6 and eye(g,source).distance_to(p)<34: pickup = source
		if CARD.has_point(p) or pickup>=0:
			held = 52
			return true
	for k in 3:
		if card(k).has_point(p): held = 10+k
	for j in 2:
		if strip(j).has_point(p): held = 20+j
		if undo(j).has_point(p): held = 22+j
	var pass_id := W.shuttle(g.state)
	if pass_id>=0 and post(g,stage,pass_id).distance_to(p)<31:
		held = 40+pass_id
	if held<0: held = hit(g,p)
	if held==1: offcut = W.inlay_slot(g.state)
	return true

func warn(message: String):
	notice = message
	until = Time.get_ticks_msec()+2500

# At a bay change the previous cloth has moved out of view. Carry its
# unfinished seal to the centre of the first loom in the new bay.
func seal_point(g,n: int) -> Vector2:
	return eye(g,n-1 if n%6 else n)

func draw_seal(h,center: Vector2,dyes: Array,missing := -1,preview := false):
	h.draw_circle(center,27,h.INK)
	h.ring(center,26,h.MINT if preview else h.GOLD)
	for i in 3:
		var pos := center+Vector2.UP.rotated(i*TAU/3.)*12.
		if i<dyes.size(): h.draw_circle(pos,7,TEXT[dyes[i]])
		elif preview: h.draw_circle(pos,7,TEXT[missing])
		else: h.ring(pos,7,TEXT[missing])

func release(g,p: Vector2):
	var s = g.state
	var k := held
	held = -1
	if k==50:
		if LINK.has_point(p): g.north.view_loom(g)
		return
	if k==51:
		g.north.view_loom(g)
		return
	if k<0 or not inside: return
	var n := W.count(s)
	var missing := W.missing(s)
	if missing>=0 and p.distance_to(seal_point(g,n))<36:
		var dye := -1
		if k in range(10,13) and stage in [n,n-1]: dye = k-10
		elif k==1 and offcut==2 and stage==n-1: dye = s.fleet.weaving.threads[stage*2+1][2]
		if dye>=0:
			if not W.mend(s,n-1,dye):
				warn("Use %s to complete the rosette"%W.YARN[missing])
				return
			notice = ""
			g.play_sound(g.LATCH,-6.,p.x)
			g.save()
			return
	if stage!=n: return
	var j := hit(g,p)
	notice = ""
	if k==52:
		var auto_inlay := j<0 and eye(g,stage).distance_to(p)<36
		if auto_inlay and stage<W.AUTO_AT:
			warn("Auto inlays from bay 3   •   Drop on either bobbin")
			return
		if auto_inlay: j = 0
		if j<0: return
		if not W.feed_card(s,j,auto_inlay):
			warn("Need 36M brass" if s.brass<W.CARD_PRICE else "Check drive torque and both empty bobbins")
			return
		warn("Link the bobbins to start automatic inlays" if auto_inlay else "Both bobbins threaded   •   Matching yarns cut load by 24%")
	elif k>=40:
		if post(g,stage,41-k).distance_to(p)>34 or not W.stitch(s,k-40): return
		warn("Gold stitch   •   %d%% less tension"%[14*W.embroidery(s)])
	elif k>=30:
		if not g.north.organ.button(k-26).has_point(p): return
		if k==33: s.Honey.allocate(s,0)
		else:
			if s.Honey.shifting(s): s.Honey.allocate(s,0)
			s.Honey.shift(s,k-30)
	elif k>=22:
		if not undo(k-22).has_point(p) or not W.refund(s,k-22): return
	elif k>=20:
		if j!=k-20: return
		if not W.copy_order(s,j):
			warn("Copy after %d tapestries   •   Empty bobbin   •   18M"%W.copy_at(s))
			return
	elif k>=10 and caught>=0 and j==1-caught:
		var dye := k-10
		if not W.sweep(s,dye):
			if s.brass<2*W.PRICE[dye]: warn("Need %dM brass to thread both"%(2*W.PRICE[dye]/1000000))
			elif not W.can_sweep(s,dye): warn("Check both bobbins for a free slot")
			else: warn("Both would stall   •   Try 24 → 40 and press 1")
			return
		warn("Both threaded   •   Matching colours reduce load by 24%")
	elif (k>=10 and caught<0 or k==1 and offcut>=0) and j<0 and eye(g,stage).distance_to(p)<36 and W.inlay_slot(s)>=0:
		var picked_slot := W.inlay_slot(s)
		if k==1 and offcut!=picked_slot: return
		var dye: int = W.spool(s,1)[picked_slot] if k==1 else k-10
		if not W.inlay(s,picked_slot,dye): return
		if W.tricolour(s.fleet.weaving.inlays[stage]):
			if stage<W.SIZE-1: warn("Pattern card woven   •   Double rows on the next tapestry")
			else: warn("Three colours woven   •   Final tapestry")
		elif W.spool(s,1)[picked_slot]==dye: warn("Matched inlay   •   +0.20 trade")
		else: warn("Contrast   •   %d%% less tension on this tapestry"%[W.contrast(s)*s.fleet.weaving.relief])
	elif k>=10:
		if j<0:
			warn("Sweep cancelled" if caught>=0 else "Drag yarn to the upper or lower bobbin")
			return
		var dye := k-10
		if not W.thread(s,j,dye):
			if dye in W.spool(s,j): warn("Use each colour once on each bobbin")
			elif not W.fits(s,j): warn("Bobbin full   •   Wait for the next band")
			elif s.Honey.pending(s): warn("Wait for the bee to finish")
			else: warn("Need more brass")
			return
	elif j==k:
		if not W.brake(s,j):
			warn("Thread both bobbins before braking one")
			return
	elif j>=0:
		if not W.join(s,k):
			warn("Link once both first bands reach %d%%"%roundi(100*W.link_at(stage)))
			return
		warn(link_name(W.edge(s,stage)))
	else: return
	g.play_sound(g.LATCH if k<2 else g.SEAT,-6.)
	g.save()

func link_name(kind: int) -> String:
	if kind==W.BROCADE: return "Brocade   •   −22% load   •   +0.35 trade"
	if kind==W.LIGHT: return "Light trim   •   −34% load"
	return "Linked   •   −22% load"

func pair(s,k: int) -> String:
	var teeth: int = s.Honey.TEETH[k]
	return "%d → %d"%[teeth,64-teeth]

func forecast_hint(s,j: int,dye: int) -> String:
	var f := W.preview(s,j,dye)
	if not s.couplings[4]: return "Drive disconnected   •   Press 1 to engage"
	var speed := "%.1f rpm"%f.z if f.z>0. else "Stall"
	return "%s   •   %.1f / %.1f N·m   •   %s → %s"%[pair(s,int(f.w)),f.x,f.y,"Upper" if j else "Lower",speed]

# An offcut can still pay trade or save tension when it rules out a card.
# Keep the previously earned pattern visible in the explanation.
func card_result(s,dye: int) -> String:
	var n := W.count(s)
	if n==W.SIZE-1: return "Final cloth"
	var used: Array = s.fleet.weaving.get("inlays",{}).get(n,[])
	if dye in used or (used.size()==2 and used[0]==used[1]):
		if n<W.AUTO_AT and W.paired(s,n): return "No renewal"
		return "No card" if W.pattern(s).is_empty() else "Keep card"
	return "New card" if used.size()==2 else "%d/3 colours"%(used.size()+1)

func treatment(s,n: int,dye: int) -> String:
	var finish := "Twist" if O.dyes(s,n).x==dye else "Wax"
	var gain: float = links.savings[dye]
	if not is_finite(gain): return "Orchard %s keeps both bobbins turning"%finish
	return "Orchard %s   •   Link %.1f s sooner"%[finish,gain]

func overlay(h) -> Array:
	var g = h.game
	var s = g.state
	var w: Dictionary = s.fleet.weaving
	var n := W.count(s)
	var title := "Starloom   •   Bay %d / 6   •   %d %s"%[bay(s)+1,n,"tapestry" if n==1 else "tapestries"]
	if wide: return [title,"V or tap to return to the looms"]
	var tip := "Drag yarn onto either gold bobbin   •   Use each colour once per side"
	h.panel(791,116,440,550,h.INK,h.EDGE,20)
	h.label(812,155,"Starloom",26,h.WHITE,true)
	var trade: float = s.North.trade_gain(s,1.)
	if n<W.SIZE:
		var value := "+%s brass / turn"%h.amount(trade*.85) if trade>0 else "+0.85 trade"
		h.label(975,155,"Finish   "+value,16,h.MINT,false,240)
	else: h.label(975,155,"+%.2f total trade"%W.reward(s),16,h.MINT,false,240)
	var sub := "%d slot per bobbin" % W.capacity(s) if n<2 else "%d slots per bobbin"%W.capacity(s)
	if n<2 and W.copy_at(s)==2: sub += "   •   Orchard Copy after 2"
	elif n<2: sub += "   •   2 slots after 2 tapestries"
	elif n<6 and W.copy_at(s)==2: sub += "   •   Orchard Copy 18M"
	elif n<6: sub += "   •   Copy after 6"
	else: sub += "   •   Copy for 18M"
	if n==W.SIZE: sub = "All six bays complete"
	elif w.get("relief",0): sub = "%d slots   •   Inlay load −%d%%"%[W.capacity(s),W.contrast(s)*w.relief]
	var slot := W.inlay_slot(s)
	var card_ready := W.card_available(s)
	var missing := W.missing(s)
	var source := W.pattern_source(s) if card_ready else -1
	var rosette := source>=0 and source/6==n/6
	var reading := card_ready and held==52
	var card_order := W.pattern(s) if reading else []
	if reading and hit(g,g.north.pointer)==1: card_order.reverse()
	var over_seal := missing>=0 and seal_point(g,n).distance_to(g.north.pointer)<36.
	var sweeping := held in range(10,13) and caught>=0 and stage==n and n<W.SIZE and not over_seal
	var opening: bool = links!=null and links.identity[0]==n and not card_ready and W.can_sweep(s,0) and W.spool(s,0).is_empty()
	var across := sweeping and hit(g,g.north.pointer)==1-caught
	var forecast := W.sweep_preview(s,held-10) if across else Vector4.ZERO
	if sweeping:
		var dye := held-10
		var price: int = W.PRICE[dye]/1000000
		h.panel(810,167,398,34,h.PANEL,TEXT[dye],9)
		h.label(821,190,"%s   •   One %dM   •   Both %dM brass"%[W.YARN[dye],price,2*price],17,TEXT[dye],true)
	elif missing>=0:
		h.panel(810,167,398,34,h.PANEL,h.GOLD,9)
		h.label(823,190,"Finish card   •   Add "+W.YARN[missing],17,TEXT[missing],true)
		for i in 2: h.draw_circle(Vector2(1115+i*33,184),10,TEXT[w.inlays[n-1][i]])
		h.ring(Vector2(1181,184),10,TEXT[missing])
	elif card_ready:
		var dyes := card_order if reading else W.pattern(s)
		h.panel(810,167,398,34,h.PANEL,h.MINT,9)
		var name := "Card   •   36M   •   2× once" if n<W.AUTO_AT else "Pattern card   •   36M   •   2× rows"
		h.label(823,190,name,16,h.MINT,true)
		for i in 3: h.draw_circle(Vector2(1115+i*33,184),10,TEXT[dyes[i]])
	elif W.automatic(s):
		var punched: int = w.get("inlays",{}).get(n,[]).size()
		var label := "Auto inlays   %d/3"%punched
		if punched: label += "   +%s/turn"%h.amount(trade*punched*W.PREMIUM) if trade>0 else "   +%.2f trade"%(punched*W.PREMIUM)
		if not w.joined & (1<<n): label = "Link to start auto inlays"
		h.label(812,191,label,16,h.MINT,true)
		for i in 3:
			var center := Vector2(1115+i*33,184)
			h.draw_circle(center,10,TEXT[W.spool(s,1)[i]] if i<punched else h.EDGE)
			if i==punched: h.ring(center,12,h.MINT)
	elif n<W.SIZE and w.joined & (1<<n) and w.get("inlays",{}).get(n,[]).size()<3:
		var accents: Array = w.get("inlays",{}).get(n,[])
		var goal := "3 colours → 2× next cloth" if W.pattern(s).is_empty() else "3 colours → new pattern"
		if n<W.AUTO_AT and W.paired(s,n): goal = "3 colours renew your card"
		if n==W.SIZE-1: goal = "Last inlays   •   Trade or speed"
		elif slot==2 and accents[0]==accents[1]: goal = "Repeat   •   No new card"
		var placed := accents.size()
		var progress := W.inlay_progress(s,placed)
		if slot<0:
			goal = "Inlay %d   •   %d%% ready"%[placed+1,int(100.*progress)]
			if placed==2 and accents[0]!=accents[1] and n<W.SIZE-1:
				goal = "Inlay 3   •   %s for card"%W.YARN[3-accents[0]-accents[1]]
		h.label(812,191,goal,16,h.GOLD,true)
		for i in 3:
			var center := Vector2(1115+i*33,184)
			h.draw_circle(center,10,TEXT[accents[i]] if i<placed else h.EDGE)
			if i==placed and progress>0.: h.draw_arc(center,12,-PI/2,TAU*progress-PI/2,32,h.MINT,3,true)
	elif n<W.SIZE-1 and W.tricolour(w.get("inlays",{}).get(n,[])):
		h.label(812,191,"Pattern woven   •   Double rows next cloth",17,h.MINT,true)
	elif W.paired(s,n) and n<W.AUTO_AT:
		h.label(812,191,"Double rows   •   Auto inlays from bay 3",17,h.MINT,true)
	else: h.label(812,191,sub,17,h.GOLD,true)
	var match_dye: int = W.spool(s,1)[slot] if slot>=0 else -1
	var suggested := W.suggested_inlay(s,slot) if slot>=0 else -1
	for k in 3:
		var box := card(k)
		var y := box.position.y
		h.panel(811,y,397,52,h.PANEL,h.GOLD if held==10+k else TEXT[k],10)
		if slot>=0 and not sweeping and not (held in range(10,13) and hit(g,g.north.pointer)>=0):
			h.label(824,y+22,"%s   •   Free inlay"%W.YARN[k],17,TEXT[k],true)
			var amount := "+%s brass/turn"%h.amount(trade*W.PREMIUM) if trade>0 else "+0.20 trade"
			h.label(824,y+43,amount if k==match_dye else "−%d%% load"%W.contrast(s),15,h.MINT if k==match_dye else h.GOLD,true)
			var result := card_result(s,k)
			h.label(1003,y+32,result,15,h.FAINT if result in ["No card","Keep card"] else h.WHITE,true)
		else:
			var price := "%dM each"%(W.PRICE[k]/1000000)
			if k==missing and (held<0 or over_seal): price = "Free repair"
			h.label(824,y+22,"%s   •   %s"%[W.YARN[k],price],17,TEXT[k],true)
			var silk := O.dyes(s,n)
			var finish := "Twist −⅓ turns" if silk.x==k else ("Wax −40% load" if silk.y==k else "")
			if opening and missing<0:
				var eta := "Link %.1f s"%links.times[k] if links.times.has(k) else ("Need %dM"%(2*W.PRICE[k]/1000000) if s.brass<2*W.PRICE[k] else "Stall")
				h.label(1002,y+22,eta,16,h.MINT if k==links.best else h.WHITE,true,121)
			var stats := "%.1f turns   •   %.1f N·m"%[W.turns(s,mini(n,35),k),W.yarn_load(s,mini(n,35),k)]
			h.label(824,y+43,stats+("" if finish else " at the bobbin"),15,h.WHITE)
			if finish: h.label(991,y+43,finish,15,h.MINT,true,130)
		for j in 2:
			var used := n==W.SIZE or k in W.spool(s,j)
			var p := Vector2(1146+j*35,y+25)
			h.draw_circle(p,14,TEXT[k] if used else h.INK)
			h.label(p.x-14,p.y+6,"↑" if j else "↓",18,h.INK if used else h.WHITE,false,28)
	for j in 2:
		var order := W.spool(s,j)
		var copy := not reading and not sweeping and n>=W.copy_at(s) and order.is_empty() and n<W.SIZE
		var y := strip(j).position.y
		var tint: Color = h.MINT if copy else h.FAINT
		h.panel(812,y,313,47,h.PANEL,tint,10)
		var name := "Upper" if j else "Lower"
		var summary := name
		if n==W.SIZE: summary += "   •   Complete"
		elif sweeping and (across or j==caught): summary += "   •   "+W.YARN[held-10]
		elif reading: summary += "   •   2×"
		elif copy: summary += "   •   Copy"
		elif w.park==j: summary += "   •   Braked"
		elif W.running(s,j): summary += "   •   %d%%"%(100.*W.progress(s,j)/3.)
		else: summary += "   •   %d / 3"%w.cuts[j]
		h.label(824,y+30,summary,16,tint)
		var colors: Array = card_order if reading else w.threads[2*(n-1)+j] if copy or n==W.SIZE else order
		for k in 3:
			var p := Vector2(1035+k*32,y+24)
			h.draw_circle(p,10,TEXT[colors[k]] if k<colors.size() else h.INK)
			if sweeping and (j==caught or across) and k==order.size():
				h.draw_circle(p,7,TEXT[held-10])
				h.ring(p,13,h.GOLD)
			if not copy and k<w.cuts[j]: h.ring(p,13,h.MINT)
		var refundable: bool = order.size()>w.cuts[j]+1
		h.panel(1131,y,77,47,h.PANEL,h.EDGE,10)
		h.label(1131,y+29,"Undo",15,h.WHITE if refundable else h.FAINT,false,77)
		if n==W.SIZE: continue
		var pos := point(g,n,j)
		var ink: Color = h.GOLD if W.fits(s,j) else h.FAINT
		if W.ready(s): ink = h.GOLD if W.style(n,j)==W.BROCADE else h.MINT
		h.draw_circle(pos,36,h.INK,false,8,true)
		h.ring(pos,36,ink)
		var u := W.progress(s,j)
		if u>0: h.draw_arc(pos,41,-PI/2,TAU*u/3.-PI/2,64,h.MINT,4,true)
		# Leave the gilt pointer visible even while the clutch is open.
		var label := "%dT   •   %.1f rpm"%[W.teeth(n,j),W.rpm(s,j)]
		if across and forecast.z>0. and not W.running(s,j):
			label = "%dT   →   %.1f rpm"%[W.teeth(n,j),forecast.z*W.gain(s,n,j)/W.gain(s,n,0)]
			ink = TEXT[held-10]
		if w.park==j: label = "%dT   •   Braked"%W.teeth(n,j)
		if W.ready(s) and n>=6 and not across:
			label = "Light  −34%" if W.style(n,j)==W.LIGHT else "Gold  +0.35"
		var anchor := pos+Vector2(0,-71 if j else 78)
		h.draw_line(pos+Vector2(0,-42 if j else 42),anchor,ink,2.,true)
		h.panel(anchor.x-68,anchor.y-15,136,30,h.INK,ink,10)
		h.label(anchor.x-68,anchor.y+6,label,15,h.WHITE,true,136)
	if n<W.SIZE:
		if rosette:
			var center := eye(g,source)
			draw_seal(h,center,W.pattern(s))
			if held<0 and n<W.AUTO_AT:
				var end := point(g,n,0)
				g.north.arrow(h,center.move_toward(end,30.),end.move_toward(center,39.),h.GOLD)
		if n<6 and held<0 and not w.joined & (1<<n) and W.running(s,0) and W.running(s,1) and not W.ready(s):
			# The cloth meters show full tapestry progress. This mark tracks
			# the earlier moment when the slower bobbin can take a link.
			var mid := point(g,n,0).lerp(point(g,n,1),.5)
			var u := minf(W.progress(s,0),W.progress(s,1))/W.link_at(n)
			h.panel(mid.x-53,mid.y-16,106,32,h.INK,h.EDGE,9)
			h.label(mid.x-53,mid.y+4,"Link %d%%"%int(u*100.),15,h.WHITE,true,106)
			h.draw_line(mid+Vector2(-41,10),mid+Vector2(41,10),h.EDGE,3.,true)
			h.draw_line(mid+Vector2(-41,10),mid+Vector2(-41+82*u,10),h.MINT,3.,true)
		if W.ready(s) and n<6 and held<0:
			var a := point(g,n,0)
			var b := point(g,n,1)
			g.north.arrow(h,a.move_toward(b,43.),b.move_toward(a,43.),h.MINT)
		var pass_id := W.shuttle(s)
		if pass_id>=0 and not sweeping and not (slot>=0 and held in range(10,13)):
			var a := post(g,n,pass_id)
			var b := post(g,n,1-pass_id)
			for p in [a,b]:
				h.draw_circle(p,16,h.INK)
				h.ring(p,16,h.MINT if p==a else h.GOLD)
			g.north.arrow(h,a,g.north.pointer if held>=40 else b,h.MINT)
		if (slot>=0 and held<40 and not sweeping) or (card_ready and n>=W.AUTO_AT and held in [-1,52]):
			var center := eye(g,n)
			var tint: Color = h.MINT if card_ready else TEXT[held-10 if held in range(10,13) else match_dye if held==1 else suggested]
			var points := PackedVector2Array([center+Vector2.UP*21,center+Vector2.RIGHT*21,center+Vector2.DOWN*21,center+Vector2.LEFT*21,center+Vector2.UP*21])
			h.draw_circle(center,25,h.INK,true,-1,true)
			h.draw_polyline(points,tint,3,true)
			h.label(center.x-15,center.y+6,"A" if card_ready else str(slot+1),16,tint,true,30)
		if slot>=0 and held<0 and pass_id<0:
			var start := point(g,n,1) if suggested==match_dye else Vector2(811,card(suggested).get_center().y)
			var end := eye(g,n)
			g.north.arrow(h,start.move_toward(end,31.) if suggested==match_dye else start,end.move_toward(start,26.),TEXT[suggested])
		if held in [0,1]:
			var gold := W.ready(s) and W.style(n,held)==W.BROCADE
			var tint: Color = h.GOLD if gold else h.MINT
			if held==1 and offcut==slot and slot>=0: tint = TEXT[match_dye]
			var end: Vector2 = g.north.pointer
			if held==1 and offcut==slot and slot>=0 and eye(g,n).distance_to(end)<36:
				end = eye(g,n).move_toward(point(g,n,held),25.)
			if held==1 and stage==n-1 and offcut==2 and missing>=0:
				tint = TEXT[w.threads[2*n-1][2]]
			g.north.arrow(h,point(g,stage,held),end,tint)
		elif held in range(10,13):
			var origin := card(held-10).get_center()-Vector2(198,0)
			var tint: Color = TEXT[held-10]
			if sweeping:
				var start := point(g,n,caught)
				var end := point(g,n,1-caught)
				var rim := start.move_toward(origin,30.)
				h.draw_line(origin,rim,h.INK,7,true)
				h.draw_line(origin,rim,tint,3,true)
				h.ring(start,30,tint)
				h.ring(end,30,tint)
				if across:
					var side := (end-start).orthogonal().normalized()*30.
					h.draw_line(start+side,end+side,h.INK,7,true)
					h.draw_line(start+side,end+side,tint,4,true)
				else: g.north.arrow(h,start.move_toward(end,34.),end.move_toward(start,34.),tint)
				if not across and start.distance_to(g.north.pointer)>12.:
					h.draw_line(start,g.north.pointer,tint,3,true)
			else: g.north.arrow(h,origin,g.north.pointer,tint)
		elif held in [20,21]: g.north.arrow(h,strip(held-20).get_center()-Vector2(156,0),g.north.pointer,h.MINT)
	var v: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
	if n<W.SIZE:
		var drive := ("Now   " if sweeping else "Input   ")+"%.1f / %.1f N·m   •   %s"%[v.x,v.y,pair(s,s.Honey.gear(s))]
		h.label(812,530,drive if s.couplings[4] else "Drive disconnected",17,h.MINT)
	var info := "Match yarns to reduce load by 24%"
	if opening:
		info = "Link time if you thread both bobbins"
		if held in range(10,13) and links.savings.has(held-10):
			info = treatment(s,n,held-10)
	if n==W.SIZE:
		info = "All 216 bands woven"
		tip = "Starloom restored   •   V to see all six bays"
	else:
		if W.matching(s): info = "Matching   −24%"
		if w.joined & (1<<n):
			var trim := W.edge(s,n)
			var name := ["Link","Light","Brocade"][trim] as String
			info = ("Match −24%   •   " if W.matching(s) else "")+"%s −%d%%"%[name,W.link_relief(trim)]
		if n>=W.copy_at(s) and (W.spool(s,0).is_empty() or W.spool(s,1).is_empty()): tip = "Drag a Copy strip to its bobbin to repeat the previous pattern"
		if W.running(s,0) and W.running(s,1):
			tip = "Tap a bobbin to brake it"
			if W.fits(s,0) or W.fits(s,1): tip += "   •   Drag yarn to queue the next band"
			elif not (w.joined & (1<<n)):
				var pct := mini(100,int(100.*minf(W.progress(s,0),W.progress(s,1))/W.link_at(n)))
				tip = "When the rings turn teal, drag between them for 22% less load" if n<6 else "Tensioners   %d%%   •   Link when both rings light"%pct
		if w.park>=0: tip = "Tap the braked bobbin to resume both"
		if W.ready(s):
			tip = "Drag between teal bobbins   •   −22% load and unlock inlays"
			if n>=6:
				tip = "Drag between bobbins   •   Start at teal for speed or gold for trade"
				info = "Light trim −34%   •   Brocade −22% and +0.35 trade"
				if trade>0: info = "Light −34%%   •   Gold −22%%   +%s brass / turn"%h.amount(trade*W.BORDER_TRADE)
				if held in [0,1]: tip = link_name(W.style(n,held))+"   •   Release on the other bobbin"
		if W.embroidery(s): info += "   •   Gold −%d%%"%(14*W.embroidery(s))
		if slot>=0:
			tip = "Upper bobbin → diamond   •   Match %s for trade"%W.YARN[match_dye]
			if n<W.SIZE-1 and held<0:
				var used: Array = w.get("inlays",{}).get(n,[])
				if suggested!=match_dye:
					tip = "Drag %s to the diamond   •   Add a missing colour"%W.YARN[suggested]
				elif slot==2 and used[0]!=used[1]:
					tip = "Upper bobbin → diamond   •   Finish the pattern card"
				elif slot<2 and W.pattern(s).is_empty():
					tip = "Upper bobbin → diamond   •   Three colours earn double rows"
		if W.shuttle(s)>=0 and not (slot>=0 and held in range(10,13)): tip = "Draw the shuttle from teal to gold to embroider the cloth"
		if held<0 and slot<0 and not W.ready(s) and W.shuttle(s)<0 and notice and Time.get_ticks_msec()<until: tip = notice
		if W.active(s) and (v.z<=0. or not s.couplings[4]):
			tip = "Stalled   •   Select 24 → 40 and press 1"
			if W.running(s,0) and W.running(s,1): tip = "Stalled   •   Brake one bobbin or use 24 → 40 and press 1"
		if held in range(10,13) and stage==n:
			var j := hit(g,g.north.pointer)
			var dye := held-10
			if slot>=0 and eye(g,n).distance_to(g.north.pointer)<36:
				var gain := "−%d%% load"%W.contrast(s)
				if dye==match_dye: gain = "+%s brass/turn"%h.amount(trade*W.PREMIUM) if trade>0 else "+0.20 trade"
				tip = "Free %s   •   %s   •   %s"%[W.YARN[dye],gain,card_result(s,dye)]
			elif j>=0:
				if dye in W.spool(s,j): tip = "Already used   •   Choose a different colour"
				elif not W.fits(s,j): tip = "Bobbin full   •   Wait for the current band"
				elif s.brass<W.PRICE[dye]: tip = "Need more brass"
				elif W.running(s,j) or w.park==j: tip = "Queue %s   •   %dM brass   •   No load change"%[W.YARN[dye],W.PRICE[dye]/1000000]
				else: tip = forecast_hint(s,j,dye)
		elif held in [20,21] and stage==n and n>=W.copy_at(s):
			var j := held-20
			if not W.spool(s,j).is_empty(): tip = "Copy onto an empty bobbin"
			elif s.brass<18000000: tip = "Copy requires 18M brass"
			elif hit(g,g.north.pointer)==j: tip = forecast_hint(s,j,w.threads[2*(n-1)+j][0])
	if held==1 and offcut==slot and slot>=0:
		var bonus := "+%s brass/turn"%h.amount(trade*W.PREMIUM) if trade>0 else "+0.20 trade"
		tip = "%s   •   %s   •   %s"%[W.YARN[match_dye],bonus,card_result(s,match_dye)]
	if card_ready:
		if held<0 and n<W.AUTO_AT:
			tip = "Drag the %s to either bobbin   •   Half the turns for 36M"%("rosette" if rosette else "card")
		elif held<0: tip = "Drag card to diamond for auto inlays or a bobbin for manual"
		elif held==52:
			var start := eye(g,pickup) if pickup>=0 else Vector2(811,184)
			var end: Vector2 = g.north.pointer
			if n>=W.AUTO_AT and eye(g,n).distance_to(end)<36:
				end = eye(g,n).move_toward(start,25.)
			g.north.arrow(h,start,end,h.GOLD if pickup>=0 else h.MINT)
			var j := hit(g,g.north.pointer)
			tip = "Lower forward, upper reverse   •   Auto inlays from bay 3" if n<W.AUTO_AT else "Diamond auto-matches   •   Lower forward, upper reverse"
			if j>=0 or (n>=W.AUTO_AT and eye(g,n).distance_to(g.north.pointer)<36):
				var f := W.card_preview(s,maxi(0,j))
				var action := "Reverse" if j==1 else "Forward"
				action += "   •   Contrast −18%"
				if j<0:
					action = "Link for +%s brass/turn"%h.amount(trade*3*W.PREMIUM) if trade>0 else "Link for +0.60 trade"
				tip = "%s   •   36M brass   •   %.1f / %.1f N·m"%[action,f.x,f.y]
				if f.z<=0.: tip = "Drive would stall   •   Slide away to cancel"
				elif s.brass<W.CARD_PRICE: tip = "Need 36M brass to thread both bobbins"
	if sweeping:
		var price: int = 2*W.PRICE[held-10]
		var action := "Sweep to %s for %dM"%["lower" if caught else "upper",price/1000000]
		if across:
			tip = "On release   •   %dM brass   •   %.1f / %.1f N·m   •   %s"%[price/1000000,forecast.x,forecast.y,pair(s,int(forecast.w))]
			info = "Matching colours   •   24% less load"
			if opening and links.savings.has(held-10): info = treatment(s,n,held-10)
			if W.running(s,0) or W.running(s,1): info = "Queued yarn saves load when colours align"
			if not W.can_sweep(s,held-10): tip = "No space on both bobbins"
			elif s.brass<price: tip = "Need %dM brass to thread both"%(price/1000000)
			elif forecast.z<=0.: tip = "Both would stall   •   Release to cancel"
		else:
			info = action+"   •   Match −24%"
			if opening: info = treatment(s,n,held-10) if links.savings.has(held-10) else "Matching colours   •   24% less load"
			if hit(g,g.north.pointer)<0: tip = action+"   •   Release away to cancel"
			elif opening and s.brass>=price: tip = action+"   •   Release here for one band"
	elif n<W.SIZE and held<0 and slot<0 and not W.ready(s) and not W.active(s) and not card_ready and missing<0 and n<W.copy_at(s):
		var dye := links.best if opening else W.suggested_yarn(s)
		if dye>=0:
			tip = "Drag %s across both gold rings   •   %dM brass"%[W.YARN[dye],2*W.PRICE[dye]/1000000]
			if n==0 and not W.spool(s,0):
				var start := Vector2(811,card(dye).get_center().y)
				var lower := point(g,n,0)
				g.north.arrow(h,start,lower.move_toward(start,40.),TEXT[dye])
				tip = "Drag %s to the lower ring, then up to the other   •   %dM"%[W.YARN[dye],2*W.PRICE[dye]/1000000]
			h.draw_circle(Vector2(811,card(dye).get_center().y),8,h.INK)
			h.draw_circle(Vector2(811,card(dye).get_center().y),5,TEXT[dye])
		elif not s.couplings[4]: tip = "Drive disconnected   •   Press 1 to engage"
		elif s.brass<2*W.PRICE[0] and not W.spool(s,0): tip = "Thread one bobbin for 4M or both for 8M"
		elif opening: tip = "Pair would stall   •   Use 24 → 40 and press 1 or thread one bobbin"
	if missing>=0 and not sweeping:
		var center := seal_point(g,n)
		var previous: Array = w.inlays[n-1]
		var dragging := held in range(10,13) or (held==1 and offcut==2 and stage==n-1)
		var correct: bool = held==10+missing or (held==1 and w.threads[2*n-1][2]==missing)
		draw_seal(h,center,previous,missing,over_seal and dragging and correct)
		if held<0:
			var start := Vector2(811,card(missing).get_center().y)
			g.north.arrow(h,start,center.move_toward(start,32.),TEXT[missing])
			tip = "Drag %s to the unfinished rosette   •   Earn double rows"%W.YARN[missing]
			info = "Repair before threading   •   No trade bonus"
		elif dragging and over_seal:
			tip = "Release to finish the card   •   No brass spent" if correct else "The missing colour is "+W.YARN[missing]
			info = "Free repair   •   Double rows on this tapestry"
	if n==W.SIZE:
		h.panel(812,521,395,52,h.PANEL,h.GOLD,11)
		h.label(812,553,"Set the stars   •   Astrolabes [Q]",18,h.GOLD,true,395)
	else: h.label(812,562,info,16,h.FAINT)
	for k in 4:
		var box: Rect2 = g.north.organ.button(k+4)
		var on: bool = s.Honey.shifting(s) if k==3 else k==s.Honey.gear(s)
		var ink: Color = h.GOLD if on else h.WHITE
		h.panel(box.position.x,box.position.y,box.size.x,box.size.y,h.PANEL,ink if on else h.EDGE,11)
		h.label(box.position.x,box.position.y+29,pair(s,k) if k<3 else "Auto",16,ink,false,box.size.x)
	return [title,tip]
