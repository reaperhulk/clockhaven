extends RefCounted
const F = preload("res://twinfalls.gd")
const HOIST_STOP = preload("res://audio/catch.wav")
const PRIME = preload("res://audio/return.wav")
const FILL = preload("res://audio/spill.wav")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const DARK := Color("12293c")
const GOLD := Color("f9b756")
const EDGE := Color("ffe298")
const HUES := [Color("22ded7"),Color("ff9142")]
const PAINT := [Color("26637c"),Color("942f44"),Color("2c8170"),Color("785890")]
const ENTRY := Rect2(483,605,314,56)
const SLIDER := Vector2(418,559)
const PLATE := Rect2(1013,615,197,53)
var root: Node3D
var sites := []
var current := -1
var heard := -1
var note := ""
var pressed_site := -1
var link_source := -1
var first_crank := -1
var remove_side := -1
var pressed_basin := -1
var bypass_side := -1

func origin(e,n: int,k: int) -> Vector3:
	return e.tile(F.street(n,k),14)

func center(e,n: int) -> Vector3:
	return (origin(e,n,0)+origin(e,n,1))*.5

# Each style is baked once. The lift pivot and its reveal remain local.
var halls := {}

func hall(map,parent,n: int,j: int,key: Array):
	if halls.has(key):
		var copy: Node3D = halls[key].duplicate(0)
		parent.add_child(copy)
		copy.visible = true
		return copy
	var c = map.city
	var body = c.group(parent,Vector3.ZERO)
	var tone: Color = PAINT[(n/7+j)%4]
	var top := 1.5+.47*(2-absi(2-j))
	c.drum(body,U*.14,1.55,.28,DARK,-1,8)
	c.drum(body,U*.35,1.59,.14,GOLD,-1,8)
	c.drum(body,U*((top+.42)*.5),1.24,top-.42,tone,-1,8)
	for i in 8:
		var a := TAU*(i+.5)/8.
		var p := Z.rotated(U,a)
		var window = c.box(body,p*1.15+U*((top+.42)*.5),Vector3(.54,top-.75,.12),HUES[(j+n)%2])
		window.rotation.y = a
		c.drum(body,Z.rotated(U,TAU*i/8.)*1.31+U*((top+.42)*.5),.066,top-.42,EDGE,-1,8)
	c.drum(body,U*(top+.07),1.54,.14,GOLD,-1,8)
	c.drum(body,U*(top+.41),1.55,.54,tone,1.16,8)
	c.drum(body,U*(top+.73),1.23,.10,GOLD,-1,8)
	c.drum(body,U*(top+.83),1.14,.1,DARK,-1,12)
	# Enamel rosette, raised hour markers and a stepped brass finial.
	var face := preload("res://metalwork.gd").new(true)
	var enamel: Color = HUES[(j+n)%2]
	face.disk(1.055,top+.914,.068,EDGE,24,true)
	face.disk(.965,top+.959,.022,DARK,24,true)
	face.disk(.66,top+.989,.038,enamel,24,true)
	for i in 12:
		var a := TAU*i/12.
		var major := i%3==0
		face.bar(a,.69 if major else .75,.918,.108 if major else .068,top+.994,.048,GOLD)
		if i%2==0: face.bar(a,.29,.596,.07,top+1.025,.034,EDGE)
	face.disk(.285,top+1.073,.13,GOLD,12,true)
	face.disk(.201,top+1.174,.072,DARK,12,true)
	face.attach(body,c.metal)
	c.drum(body,U*(top+1.445),.155,.47,EDGE,.04,8)
	map.Batch.bake_upright(body,c.metal)
	halls[key] = body
	return body

# The sleeve axis points from the pipe toward the crank. The outer wall,
# brass collars and bore share edges so the rod enters an open mouth.
const MOUTH := .82
const STOP := -.46
const BORE := .16
const ROD_REACH := 1.46
const PIN_RADIUS := .165
const PISTON_RADIUS := .11
const COLLAR_START := .18
const COLLAR_END := .27
const RAIL_OFFSET := .31
const RAIL_WIDTH := .075
const PIPE_Z := 1.85
const RAIL_Z := 2.19
const RAIL_TOP := .42
const BEAM_BOTTOM := .505
const BEAM_TOP := 1.055
const PIER_Z := 1.58
const PIER_DEPTH := .41
var barrel: ArrayMesh

func sleeve() -> ArrayMesh:
	if barrel: return barrel
	var m := preload("res://metalwork.gd").new()
	m.disk(.36,STOP-.06,.12,GOLD,12,false)
	m.shell([[.36,STOP],[.33,STOP+.04,EDGE],[.33,.32,DARK],
		[.36,.35,GOLD],[.36,.43,GOLD],[.33,.46,EDGE],[.33,.67,DARK],
		[.37,.71,GOLD],[.37,.79,GOLD],[.34,MOUTH,EDGE],
		[.19,MOUTH,GOLD],[BORE,MOUTH-.03,EDGE],[BORE,STOP,DARK]],12)
	barrel = m.bake()
	return barrel

func linkage(c,map,arm,z: Vector3,k: int):
	var axis := -z*6.4+U*2.56
	var pin = c.group(arm,axis)
	var cap = c.group(pin,Vector3.ZERO)
	c.drum(cap,-U*.205,.16,.20,GOLD,-1,12)
	c.drum(cap,-U*.067,.59,.094,DARK,-1,20)
	c.drum(cap,-U*.009,.52,.038,GOLD,-1,20)
	# A counterpoise sits opposite the crank pin. Its inset and studs
	# turn with the shaft even when the connecting rod hides the pin.
	c.drum(cap,-Z*.308+U*.025,.17,.03,DARK,-1,12)
	for side in [-1.,1.]:
		c.drum(cap,-Z*.308+X*side*.082+U*.047,.044,.014,EDGE,-1,8)
	c.drum(cap,U*.03,.107,.04,DARK,-1,12)
	c.drum(cap,Z*.42+U*.11,.115,.23,DARK,-1,12)
	map.Batch.bake_upright(cap,c.metal)
	var bar = c.group(arm,axis)
	c.box(bar,Z*1.05,Vector3(.138,.09,2.1),EDGE)
	c.box(bar,Z*1.05+U*.05,Vector3(.062,.01,1.66),DARK)
	for i in 2: c.drum(bar,i*Z*2.1,PIN_RADIUS,.12,GOLD,-1,12)
	map.Batch.bake_upright(bar,c.metal)
	var slide = c.group(arm,axis)
	var piston = c.drum(slide,-z*(ROD_REACH*.5),PISTON_RADIUS,ROD_REACH,EDGE,-1,12)
	piston.rotation.x = PI*.5
	var collar = c.drum(slide,-z*((COLLAR_START+COLLAR_END)*.5),.138,COLLAR_END-COLLAR_START,HUES[k],-1,12)
	collar.rotation.x = PI*.5
	c.drum(slide,U*.084,.12,.14,DARK,-1,12)
	map.Batch.bake_upright(slide,c.metal)
	share(cap.get_child(0),"crank")
	share(bar.get_child(0),"rod")
	share(slide.get_child(0),"slide%d"%k)
	return [pin,bar,slide]

# All 56 pump arms share four input phases (two sides and two street
# parities). Solve each fitted ratio only once for the current shaft pose.
class Stroke:
	var rotation: Vector3
	var rod: Transform3D
	var slide: Vector3

	var sample := -1

	func solve(frame: int,forward: Vector3,origin: Vector3,theta: float):
		sample = frame
		var crank := Z.rotated(U,theta)*.42
		# The connecting rod is rigid. Solve the other end on the slide axis.
		var travel := forward.dot(crank)+sqrt(2.1*2.1-crank.x*crank.x)
		var delta := forward*travel-crank
		rotation = U*theta
		rod = Transform3D(Basis(U,atan2(delta.x,delta.z)),origin+crank)
		slide = origin+forward*travel

var sample := 0
var strokes: Array[Stroke] = []

func _init():
	for i in 4*F.TEETH.size(): strokes.append(Stroke.new())

func build(v,map,n: int):
	var c = map.city
	var p := center(v.east,n)
	var frame = c.group(root,p)
	var bank := {"wide":false,"pumps":[],"towers":[],"water":[]}
	# Join the previously completed aqueduct at its two sluices.
	if n%7:
		var joint := -X*11.9
		c.box(frame,joint-U*1.18,Vector3(4.6,.72,4.82),DARK)
		for f in [-1,1]:
			var cross: Vector3 = joint+Z*f*2.19
			c.box(frame,cross+U*.16,Vector3(4.65,.26,.66),DARK)
			c.box(frame,cross+U*.33,Vector3(4.84,.08,.52),HUES[0 if f>0 else 1])
			for side in [-1,1]:
				c.box(frame,cross+U*.35+Z*side*.31,Vector3(4.6,.14,.075),GOLD)
		for j in 7:
			c.box(frame,joint+X*(j-3)*.65-U*.46,Vector3(.58,.72,3.74),PAINT[n/7])
	c.box(frame,-U*.96,Vector3(19.2,1.48,5.18),DARK)
	c.box(frame,-U*.145,Vector3(19.3,.15,5.2),GOLD)
	c.box(frame,-U*.02,Vector3(19.22,.10,5.08),PAINT[n/7])
	for k in 2:
		var sign_z := 1.-2.*k
		var z := Z*sign_z
		var tint: Color = HUES[k]
		var base := origin(v.east,n,k)
		var delta := base-p
		var transfer := delta-z*3.4
		var output := delta-z*6.4
		var arm = c.group(root,base)
		var lift = null
		if n<7 or k==1:
			c.drum(frame,delta+U*.63,.21,.84,GOLD)
			lift = map.wheel(arm,U*1.17,34,c.BRASS)
		var idler = map.wheel(arm,U*1.17-z*3.4,34,c.COPPER)
		c.box(frame,(transfer+delta)*.5+U*.62,Vector3(.82,.39,3.4),DARK)
		c.box(frame,transfer-z*1.5+U*.66,Vector3(.92,.42,3.04),PAINT[n/7])
		c.drum(frame,transfer+U*.93,.22,.24,GOLD)
		c.drum(frame,transfer+U*1.66,.18,.56,GOLD)
		# A stationary bearing shield separates the stacked wheels.
		c.drum(frame,transfer+U*1.62,1.77,.12,DARK,-1,40)
		c.drum(frame,transfer+U*1.69,1.69,.03,PAINT[n/7],-1,40)
		for j in 12:
			c.drum(frame,transfer+U*1.73+Z.rotated(U,j*TAU/12.)*1.56,.046,.05,GOLD,-1,6)
		c.drum(frame,output+U*1.405,.38,1.07,GOLD)
		for j in 3:
			c.drum(frame,output+U*(.99+.19*j),.65,.15,DARK if j==1 else GOLD,-1,12)
		# The inlet sits on top of a lintel spanning the open water.
		# Neither the support pier nor the pipe cuts through the rail.
		var pipe := delta.x*X+z*PIPE_Z
		var pier := delta.x*X+z*PIER_Z
		c.box(frame,pier+U*((BEAM_BOTTOM+.03)*.5),Vector3(.54,BEAM_BOTTOM-.03,PIER_DEPTH),DARK)
		var end := PIER_Z-PIER_DEPTH*.5
		var span := z.dot(output)-end
		c.box(frame,output-z*(span*.5)+U*((BEAM_TOP+BEAM_BOTTOM)*.5),Vector3(.71,BEAM_TOP-BEAM_BOTTOM,span),DARK)
		var stripe := z.dot(output)-.69-PIPE_Z-.38
		c.box(frame,pipe+z*(.38+stripe*.5)+U*(BEAM_TOP+.025),Vector3(.34,.05,stripe),tint)
		c.drum(frame,pipe+U*((BEAM_TOP+2.35)*.5),.28,2.35-BEAM_TOP,DARK,-1,12)
		for y in [BEAM_TOP+.06,1.66,2.14]:
			c.drum(frame,pipe+U*y,.34,.12,GOLD,-1,12)
		var cylinder = c.mount_casting(frame,sleeve())
		cylinder.position = pipe+U*2.67
		cylinder.rotation.x = sign_z*PI*.5
		c.box(frame,pipe+U*3.015,Vector3(.23,.08,.62),tint)
		c.box(frame,z*RAIL_Z+U*.16,Vector3(19.17,.26,.66),DARK)
		for f in [-1,1]: c.box(frame,z*(RAIL_Z+RAIL_OFFSET*f)+U*(RAIL_TOP-.07),Vector3(19.2,.14,RAIL_WIDTH),GOLD)
		var water = c.box(root,p+z*RAIL_Z+U*.33,Vector3(18.96,.08,.52),tint)
		share(water,"canal",true)
		bank.water.append(water)
		var valve = c.drum(root,p+pipe+U*3.12,.25,.13,tint,-1,12)
		var wheels := []
		for j in 2:
			var gear = MeshInstance3D.new()
			arm.add_child(gear)
			gear.material_override = c.metal
			gear.position = U*2.06-z*(3.4+3.*j)
			wheels.append(gear)
		bank.pumps.append({"axis":cylinder.transform.translated(-delta),"valve":valve,"link":linkage(c,map,arm,z,k),"lift":lift,"idler":idler,"pair":wheels,"setting":-2,
			"odd":(v.east.lattice(F.street(n,k),14).x+v.east.lattice(F.street(n,k),14).y)&1})
	for j in 5:
		var foot := X*(j-2)*3.69
		c.drum(frame,foot-U*1.82,1.62,.24,GOLD,-1,12)
		c.drum(frame,foot-U*2.57,.63,1.26,PAINT[n/7],1.54,12)
		c.drum(frame,foot-U*3.27,.56,.14,GOLD,-1,12)
		var style := [absi(2-j),(n/7+j)%4,(n+j)%2]
		var body = hall(map,root,n,j,style)
		body.position = p+foot+U*.03
		var pivot = c.group(root,body.position)
		root.remove_child(body)
		pivot.add_child(body)
		body.position = Vector3.ZERO
		var model = miniature(map,pivot,n,j,style)
		model.visible = false
		bank.towers.append(pivot)
	map.Batch.bake_upright(frame,c.metal)
	sites.append(bank)

# The wide view has roughly ten pixels per pump. Keep the joint and
# orientation, replacing only the casting and its subpixel bevels.
var castings := {}
var repeated := {}
var batches := []
var fixed_meshes := {}
var moving := []
var placed_at: Transform3D


func share(part,key,fixed := false):
	if repeated.has(key): part.mesh = repeated[key]
	else: repeated[key] = part.mesh
	if fixed: fixed_meshes[part.mesh] = true

func ungroup():
	for batch in batches:
		batch.enable(false)
		batch.free()
	batches.clear()
	moving.clear()

func distant(teeth: int,brass: bool,c) -> Mesh:
	var key := teeth if brass else -teeth
	if castings.has(key): return castings[key]
	var m := preload("res://metalwork.gd").new(true)
	var tint: Color = c.BRASS if brass else c.COPPER
	var r := teeth*.05
	m.disk(r-.105,0.,.14,tint,teeth,true)
	for i in teeth:
		var a := TAU*i/teeth
		m.quad(m.radial(a-1.75/teeth,r-.12)+U*.071,m.radial(a+1.75/teeth,r-.12)+U*.071,
			m.radial(a+.93/teeth,r+.095)+U*.071,m.radial(a-.93/teeth,r+.095)+U*.071,tint)
	m.disk(.28,.092,.04,DARK,8,true)
	m.bar(0.,.28,r-.13,.115,.082,.023,HUES[0])
	castings[key] = m.bake()
	return castings[key]

func miniature(map,parent,n: int,j: int,key: Array):
	if repeated.has(key):
		var part := MeshInstance3D.new()
		part.mesh = repeated[key]
		part.material_override = map.city.metal
		parent.add_child(part)
		return part
	var m := preload("res://metalwork.gd").new(true)
	var top := 1.5+.47*(2-absi(2-j))
	var tone: Color = PAINT[(n/7+j)%4]
	m.shell([[1.55,0.],[1.55,.42,GOLD],[1.21,.42,DARK],[1.21,top,tone],
		[1.55,top+.14,GOLD],[1.16,top+.78,tone],[1.,top+.83,GOLD]])
	m.disk(1.,top+.85,.04,HUES[(n+j)%2],8,true)
	m.disk(.23,top+1.,.26,GOLD,8,true)
	var model := m.attach(parent,map.city.metal)
	share(model,key,true)
	return model

func detail(map,bank,wide: bool):
	if bank.wide==wide: return
	bank.wide = wide
	for tower in bank.towers:
		tower.get_child(0).visible = not wide
		tower.get_child(1).visible = wide
	for pump in bank.pumps:
		for j in 2:
			var node = pump.lift if j==0 else pump.idler
			if node:
				node.get_child(0).mesh = distant(34,j==0,map.city) if wide else map.city.castings(1.7,34,.15,map.city.BRASS if j==0 else map.city.COPPER,true,true)[1]
		pump.setting = -2

func gears(map,bank,k: int,setting: int,inputs: Array):
	var pump: Dictionary = bank.pumps[k]
	var beta := PI if k==0 else 0.
	var phase: float = inputs[pump.odd]
	if pump.lift: pump.lift.rotation = U*fmod(phase,TAU)
	phase = map.city.mesh_phase(beta,phase,34,34)
	var idler := U*fmod(phase,TAU)
	pump.idler.rotation = idler
	if pump.setting!=setting:
		pump.setting = setting
		for part in pump.link: part.visible = setting>=0
		for j in 2:
			var part = pump.pair[j]
			part.visible = setting>=0
			if setting<0: continue
			var teeth: int = F.TEETH[setting] if j==0 else 60-F.TEETH[setting]
			part.mesh = distant(teeth,j==0,map.city) if bank.wide else map.city.castings(teeth*.05,teeth,.15,map.city.BRASS if j==0 else map.city.COPPER,true,true)[1]
	if setting<0: return
	var key: int = 4*setting+2*k+pump.odd
	var parts: Array = pump.link
	var stroke := strokes[key]
	if stroke.sample!=sample:
		var driver: int = F.TEETH[setting]
		var output := fmod(float(map.city.mesh_phase(beta,phase,driver,60-driver)),TAU)
		stroke.solve(sample,-Z if k==0 else Z,parts[0].position+U*.11,output)
	pump.pair[0].rotation = idler
	pump.pair[1].rotation = stroke.rotation
	parts[0].rotation = stroke.rotation
	parts[1].transform = stroke.rod
	parts[2].position = stroke.slide

# One travelling pair serves all 28 waterworks. The hydraulic ram tracks
# the filled fraction and holds its height when its clutch is released.
var hoists := []

func make_hoist(map,k: int):
	var c = map.city
	var mount = c.group(root,Vector3.ZERO)
	var base = c.group(mount,Vector3.ZERO)
	c.box(base,-Z*(1.-2.*k)*.34-U*.55,Vector3(.84,.38,.68),DARK)
	c.drum(base,U*.32,.41,1.36,DARK,-1,12)
	for y in [-.27,.18,.94]: c.drum(base,U*y,.45,.12,GOLD,-1,12)
	map.Batch.bake_upright(base,c.metal)
	var ram = c.drum(mount,U,.18,1.,GOLD,-1,12)
	var cargo = c.group(mount,Vector3.ZERO)
	c.box(cargo,U*.07,Vector3(1.08,.14,1.2),DARK)
	c.box(cargo,U*.18,Vector3(1.,.08,1.12),GOLD)
	c.box(cargo,U*.57,Vector3(.88,.7,1.),PAINT[k])
	for side in [-1,1]:
		c.box(cargo,U*.57+Z*.32*side,Vector3(.92,.76,.09),EDGE)
		c.box(cargo,U*.57+X*.28*side,Vector3(.09,.78,1.04),GOLD)
	c.drum(cargo,U*.96,.195,.08,HUES[k],-1,8)
	map.Batch.bake_upright(cargo,c.metal)
	hoists.append({"mount":mount,"cargo":cargo,"ram":ram})

func lift_freight(v,map,n: int,w: Dictionary,fill: float):
	var lifting: bool = w and w.live and w.live[2]>=6
	if lifting and not hoists:
		for k in 2: make_hoist(map,k)
	for k in hoists.size():
		var lift: Dictionary = hoists[k]
		lift.mount.visible = lifting
		if not lifting: continue
		lift.mount.position = center(v.east,n)+(Z*3.2-X*1.8)*(1.-2.*k)
		var travel: float = w.bypass_at if w.get("bypass",-1)==k else fill
		var height := .18+1.84*travel
		lift.ram.scale.y = height
		lift.ram.position.y = 1.+height*.5
		lift.cargo.position.y = 1.+height

func sync(v,map,s):
	var wide: bool = v.inside and v.close in [-4,-6,-7,-10,-11]
	if batches and (not wide or F.count(s)!=F.SIZE or not root.is_visible_in_tree()): ungroup()
	if not F.open(s):
		if root:
			root.queue_free()
			root = null
			sites.clear()
			hoists.clear()
			halls.clear()
		return
	if not root: root = map.city.group(v.root,Vector3.ZERO)
	var n := F.site(s)
	while sites.size()<=n: build(v,map,sites.size())
	# The 16 Weir idlers and six Sunline meshes cancel in pairs.
	# Keep the original angle unwrapped for nonintegral pump ratios.
	var phase: float = map.road.bays[55].phase
	var inputs := [phase,map.city.mesh_phase(PI,phase,34,34)]
	sample += 1
	var done := F.count(s)
	var live := F.active(s)
	var w: Dictionary = s.fleet.get("falls",{})
	var fill := F.progress(s)
	lift_freight(v,map,n,w,fill)
	for i in sites.size():
		var bank: Dictionary = sites[i]
		detail(map,bank,wide)
		var job: Array = w.log[5*i+4] if i<n or done==F.SIZE else w.live if live else F.draft(s)
		for k in 2:
			var setting: int = job[k]
			if setting<0 and done%5: setting = w.log.back()[k]
			gears(map,bank,k,setting,inputs)
			if bank.has("settled"): continue
			bank.pumps[k].valve.visible = w and w.primed.get(i,-1) in [k,F.BOTH]
			var amount := clampf((done-5*i+fill)/5.,0.,1.)
			bank.water[k].scale.x = maxf(.001,amount)
			bank.water[k].position.x = center(v.east,i).x-9.48*(1.-amount)
			bank.water[k].visible = amount>0.
		if bank.has("settled"): continue
		if i<n or done==F.SIZE: bank.settled = true
		for j in 5:
			var t := clampf(done+fill-(5*i+j),0.,1.)
			bank.towers[j].visible = t>.001
			bank.towers[j].scale.y = maxf(.001,t)

	# A running order can replace gears on either shaft. Only group
	# permanently installed gearboxes, after the last basin seats.
	if wide and done==F.SIZE and root.is_visible_in_tree():
		# Completed towers and canals stay fixed relative to the aqueduct.
		# The batches use world transforms, so refresh them if it moves.
		var first := batches.is_empty()
		if first:
			batches = map.Instances.districts(map,[root],true)
			for batch in batches:
				batch.enable(true)
				if not fixed_meshes.has(batch.multimesh.mesh): moving.append(batch)
		var moved := first or placed_at!=root.global_transform
		if moved: placed_at = root.global_transform
		for batch in (batches if moved else moving): batch.sync()

func view(g,wide := false):
	if not F.open(g.state): return
	current = F.site(g.state)
	note = ""
	g.north.view_rail(g,-6 if wide else -5)
	g.survey.arrive(g)

func tick(v,g):
	if not v.inside or v.close>-5:
		heard = -1
		return
	if current!=F.site(g.state) and v.close==-5:
		current = F.site(g.state)
		g.north.view_rail(g,-5)
		if current%7==0: g.survey.arrive(g)
	if heard>=0 and heard<F.count(g.state):
		g.play_sound(FILL,-8.)
		note = ""
	heard = F.count(g.state)

static func tray(j: int) -> Vector2:
	return Vector2(305+198*j,642)

static func stop(turns: int) -> Vector2:
	return SLIDER+Vector2(111.*turns/2.,0.)

func socket(g,k: int) -> Vector2:
	return g.screen_point(sites[F.site(g.state)].pumps[k].pair[0].global_position)

func outlet(g,k: int) -> Vector2:
	return g.screen_point(sites[F.site(g.state)].pumps[k].pair[1].global_position)

func freight(g,k: int) -> Vector2:
	return g.screen_point(hoists[k].cargo.to_global(U*.64))

func head(g) -> Vector2:
	return g.screen_point(root.to_global(center(g.north.sunline.east,F.site(g.state))+U*2.75))

func crank(g,p: Vector2) -> int:
	for k in 2:
		if outlet(g,k).distance_to(p)<58.: return k
	return -1

func sweep(g,p: Vector2):
	if link_source>=0 or first_crank>=0 or pressed_site!=F.site(g.state) or not F.can_prime(g.state): return
	for k in 2:
		if outlet(g,k).distance_to(p)<38.:
			first_crank = k
			return

func press(v,g,p: Vector2):
	first_crank = -1
	note = ""
	link_source = F.link_source(g.state)
	if v.close==-6 or PLATE.has_point(p): v.held = 35
	elif F.can_prime(g.state) and head(g).distance_to(p)<42.:
		v.held = 37
		pressed_site = F.site(g.state)
	elif F.can_bypass(g.state) and (freight(g,0).distance_to(p)<34 or freight(g,1).distance_to(p)<34):
		v.held = 39
		pressed_basin = F.count(g.state)
		bypass_side = 0 if freight(g,0).distance_to(p)<34 else 1
	elif link_source>=0 and outlet(g,link_source).distance_to(p)<39.:
		v.held = 37
		pressed_site = F.site(g.state)
	elif F.editable(g.state):
		for k in 2:
			if F.draft(g.state)[k]>=0 and socket(g,k).distance_to(p)<60.:
				remove_side = k
				v.held = 29
				return true
		for i in F.available(F.index(g.state)):
			if Rect2(tray(i)-Vector2(90,28),Vector2(180,56)).has_point(p): v.held = 30+i
		if SLIDER.distance_to(p)<40.: v.held = 38 if F.presets(g.state) else 34
	return true

func release(v,g,key: int,p: Vector2):
	var s = g.state
	if key==35: view(g,v.close==-5)
	elif key==36: view(g)
	elif key==29:
		if socket(g,remove_side).distance_to(p)<60. and F.remove(s,remove_side):
			g.play_sound(g.SEAT,-12.,p.x)
			g.save()
	elif key==39:
		if pressed_basin==F.count(s) and outlet(g,bypass_side).distance_to(p)<48 and F.bypass(s,pressed_basin,bypass_side):
			g.play_sound(HOIST_STOP,-9.,outlet(g,bypass_side).x)
			g.save()
	elif key==37:
		if link_source>=0:
			var target := outlet(g,1-link_source)
			if target.distance_to(p)<42. and F.link(s,pressed_site,link_source):
				g.play_sound(PRIME,-7.,target.x)
				g.save()
			return
		if pressed_site!=F.site(s): return
		var k := crank(g,p)
		if k<0: return
		var both := first_crank>=0 and first_crank!=k
		if F.prime(s,k,both):
			g.play_sound(PRIME,-8.,outlet(g,k).x)
			g.save()
		elif both: note = "Need 15 Eastworks bonus trade   •   Drag Prime to just one crank"
	elif key in [34,38]:
		for turns in [2,4,6,8]:
			if stop(turns).distance_to(p)>47.: continue
			if F.send(s,turns,key==38):
				g.play_sound(g.LATCH,-8.,p.x)
				g.save()
			else:
				note = "Match both tank volumes" if s.brass>=F.PRICE else "Need 1.65B brass"
				if key==38 and s.brass>=F.PRICE: note = "Pull to a teal stop or fit both gears by hand"
				if F.index(s)<5 and turns!=4: note = "Use 4 input turns for the first waterworks"
			return
	elif key>=30:
		for k in 2:
			if socket(g,k).distance_to(p)<85 and F.fit(s,k,key-30):
				g.play_sound(g.SEAT,-8.,p.x)
				g.save()
				return

func bypass_guide(v,h) -> String:
	var g = h.game
	var s = g.state
	var aiming: bool = v.held==39 and pressed_basin==F.count(s)
	var aligned: bool = aiming and outlet(g,bypass_side).distance_to(g.north.pointer)<48.
	for k in 2:
		if aiming and k!=bypass_side: continue
		var from := freight(g,k)
		var to := outlet(g,k)
		var dir := from.direction_to(to)
		h.ring(from,30,GOLD)
		h.ring(to,42,h.MINT)
		if aligned:
			h.draw_circle(to,38,Color(h.MINT,.24))
			h.ring(to,48,h.MINT)
		elif aiming:
			h.draw_line(from,g.north.pointer,GOLD,3.,true)
		g.north.arrow(h,from+dir*30,to-dir*26,h.MINT,false)
		var pos := from+(Vector2(0.,-59.) if k==0 else Vector2(103.,0.))
		h.panel(pos.x-59,pos.y-17,118,34,h.INK,GOLD,12)
		h.label(pos.x-59,pos.y+6,"−%.1f N·m"%F.saving(s,k),16,GOLD,true,118)
	if aiming:
		var remaining: float = s.fleet.falls.live[2]*(1.-F.progress(s))
		var eta := F.duration(s,remaining,-F.saving(s,bypass_side))
		var load := F.load_at(s)-F.saving(s,bypass_side)
		var time := "~%.1f s left"%eta if is_finite(eta) else "Stalled"
		var cue := "Release to bypass" if aligned else "Drag to teal crank"
		return "%s   •   %.1f N·m   •   %s   •   −%d trade"%[cue,load,time,F.BYPASS_COST]
	return "Drag one crate to its crank   •   Reduce load for %d less trade"%F.BYPASS_COST

func estimate(seconds: float) -> String:
	return "~%.1f s"%seconds if is_finite(seconds) else "Stalled"

func pressure(v,h,t: float) -> String:
	var g = h.game
	var s = g.state
	var point := head(g)
	var aiming: bool = v.held==37 and pressed_site==F.site(s) and link_source<0
	var balance: int = s.East.surplus(s)
	var enough := balance>=F.LINK_COST
	var left := F.COURSES-F.count(s)%F.COURSES
	var detail := "%d bonus trade   •   %d %s here"%[balance,left,"basin left" if left==1 else "basins left"]
	var cue := "Drag Prime to a crank   •   6 trade cuts its load by 75%"
	var line := "Trace both cranks for 6 trade + 15 bonus" if enough else "Prime one pump for 6 trade"
	if aiming:
		var k := crank(g,g.north.pointer)
		var both := first_crank>=0 and k>=0 and first_crank!=k
		var start := point
		if first_crank>=0:
			start = outlet(g,first_crank)
			h.draw_line(point,start,DARK,8.,true)
			h.draw_line(point,start,GOLD,3.,true)
		h.draw_line(start,g.north.pointer,DARK,8.,true)
		h.draw_line(start,g.north.pointer,GOLD,3.,true)
		for j in 2:
			var p := outlet(g,j)
			h.draw_arc(p,42,0.,TAU,48,DARK,8.,true)
			h.draw_arc(p,42,0.,TAU,48,GOLD if first_crank==j else HUES[j],4.,true)
			if j==k: h.ring(p,48,h.MINT if enough or not both else Color.SALMON)
		if both and not enough:
			line = "Need 15 Eastworks bonus trade"
			cue = "Return to the first crank for one pump   •   Release away to cancel"
		elif k>=0:
			var relief := F.prime_relief(s,k)
			if both: relief += F.prime_relief(s,1-k)
			var turns: float = s.fleet.falls.live[2]*(1.-t)
			line = "Both   •   6 trade + 15 bonus   •   %d bonus left"%(balance-F.LINK_COST) if both else "%s pump   •   6 trade"%("West" if k==0 else "East")
			detail = "−%.2f N·m   •   This fill   %s → %s"%[relief,estimate(F.duration(s,turns,0.)),estimate(F.duration(s,turns,-relief))]
			cue = "Release for both   •   Adds a second supply in the Hanging Gardens" if both else "Release for one   •   Continue to the other crank for both" if enough else "Release to prime   •   Release away to cancel"
		else: cue = "Release on a crank to prime   •   Release away to cancel"
	h.panel(point.x-33,point.y-19,66,38,h.INK,GOLD,13)
	h.label(point.x-33,point.y+6,"Prime",16,GOLD,true,66)
	h.panel(387,181,506,64,h.INK,GOLD,12)
	h.label(387,206,line,17,GOLD,true,506)
	h.label(387,230,detail,16,h.WHITE,false,506)
	return cue

func overlay(v,h) -> Array:
	var g = h.game
	var s = g.state
	var n := F.site(s)
	var i := F.index(s)
	var title := "Twinfalls   •   %d / 140 basins   •   +%d trade"%[F.count(s),F.reward(s)]
	if v.close==-6: return [title,"V or tap to return to the pumps"]
	var w: Dictionary = s.fleet.get("falls",{})
	h.panel(1013,615,197,53,h.INK,GOLD,12)
	h.label(1013,648,"Overview   [V]",17,GOLD,true,197)
	if F.count(s)==F.SIZE: return [title,"Hanging Gardens   [4]   •   Your final gear pairs supply the water"]
	var help := "Drag a gear pair to each marked shaft   •   Each output turn fills one measure"
	if F.editable(s):
		var draft := F.draft(s)
		var goal := F.target(s,i)
		var turns := 4
		var saved := F.presets(s)
		var preview := -1
		if v.held in [30,31,32,33]:
			for k in 2:
				if socket(g,k).distance_to(g.north.pointer)<85.:
					preview = k
					draft = draft.duplicate()
					draft[k] = v.held-30
					saved = {}
					break
		if saved: turns = int(saved.keys().min())
		if v.held in [34,38] and g.north.pointer.x>SLIDER.x+55.: turns = clampi(roundi((g.north.pointer.x-SLIDER.x)/111.),1,4)*2
		if not saved and v.held!=34: turns = F.preview_turns(i,goal,draft)
		if saved.has(turns): draft = saved[turns]
		for k in 2:
			var pos := socket(g,k)
			var tint: Color = HUES[k]
			h.draw_arc(pos,60,0.,TAU,56,tint,3.,true)
			if preview==k or (v.held==29 and k==remove_side): h.ring(pos,66,GOLD)
			var x := 68+904*k
			var amount := F.volume(draft[k],turns) if draft[k]>=0 else 0
			var dy := 26 if F.active(s) else 0
			h.panel(x,116,240,81+dy,h.INK,tint,13)
			if dy: h.label(x,144,"Next   •   Basin %d"%(i+1),15,h.WHITE,false,240)
			h.label(x,148+dy,("West" if k==0 else "East")+"   •   Need %d"%goal[k],18,tint,true,240)
			h.label(x,177+dy,"%s   →   %d at %d turns"%["—" if draft[k]<0 else "%s×"%F.RATIOS[draft[k]],amount,turns],16,h.MINT if goal[k]==amount else Color.SALMON if draft[k]>=0 else h.WHITE,false,240)
		for j in F.available(i):
			var p := tray(j)
			h.panel(p.x-90,p.y-28,180,56,h.INK,GOLD if v.held==30+j else h.EDGE,12)
			h.label(p.x-90,p.y-4,"%s×    %d / %d"%[F.RATIOS[j],F.TEETH[j],60-F.TEETH[j]],17,GOLD,true,180)
			h.label(p.x-90,p.y+18,"%d per %d turns"%[F.volume(j,turns),turns],15,h.WHITE,false,180)
			if v.held==30+j: h.draw_line(p,g.north.pointer,GOLD,3.,true)
		if saved: h.panel(366,462,548,130,h.INK,h.EDGE,16)
		else: h.panel(366,526,548,66,h.INK,h.EDGE,16)
		h.draw_line(SLIDER,stop(8),h.EDGE,6.)
		for value in [2,4,6,8]:
			var p := stop(value)
			var valid := saved.has(value) if saved else F.matches(s,i,draft,value)
			if saved.has(value):
				h.label(p.x-50,521,"+%d trade"%(5+2*value),15,h.MINT,false,100)
			h.draw_circle(p,22,h.MINT if valid else h.EDGE)
			h.label(p.x-21,p.y+6,str(value),18,h.INK if valid else h.WHITE,true,42)
		var pointer: Vector2 = SLIDER
		if v.held in [34,38]: pointer.x = clampf(g.north.pointer.x,SLIDER.x,stop(8).x)
		h.draw_circle(pointer,19,GOLD)
		if pointer.distance_to(stop(turns))<24:
			h.label(pointer.x-19,pointer.y+6,str(turns),18,h.INK,true,38)
		var final_pair := i%F.COURSES==F.COURSES-1
		if saved:
			var caption := "Recall   •   Pull to a teal stop"
			if saved.has(turns):
				var eta := F.seconds(s,draft,turns)
				var time := "~%.1f s"%eta if is_finite(eta) else "Stalled"
				caption = "Recall for basin %d   •   %d turns   •   %.1f N·m   •   %s"%[i+1,turns,F.load_for(s,draft,i/F.COURSES),time]
			h.label(366,488,caption,17,h.MINT,true,548)
			help = "Pull gold to teal to reuse a finished pair   •   Or fit new gears   •   1.65B brass"
		elif -1 not in draft:
			var valid := F.matches(s,i,draft,turns)
			var text := "%d turns   •   +%d trade   •   %s   •   1.65B brass"%[turns,5+2*turns,estimate(F.seconds(s,draft,turns))] if valid else "Both tanks must match at the same stop"
			h.panel(423,475,434,40,h.INK,h.EDGE,12)
			h.label(423,501,text,16,h.MINT if valid else h.WHITE,true,434)
			help = "Pull the gold handle to a teal turn count   •   1.65B brass" if [2,4,6,8].any(func(t): return F.matches(s,i,draft,t)) else "Adjust the gears until both volumes match"
			if i<5: help = "Match the tank volumes at 4 turns, then drag the gold handle to 4"
		if final_pair and -1 not in draft and F.matches(s,i,draft,turns):
			help = "Final pair   •   Gardens get %.1f measures per turn   •   1.65B brass"%F.flow(draft)
		if i==0 and -1 in draft:
			help = "Drag 1× to the %s ring   •   4 turns × 1 = 4 measures"%("west" if draft[0]<0 else "east")
		if not saved and i>=5 and -1 in draft: help = "Set both ratios   •   Drag the handle to preview 2, 4, 6 or 8 turns"
		if preview>=0: help = "Release to fit   •   Drag away to cancel   •   Tap a fitted ring to remove it"
		elif v.held==29: help = "Release on the ring to undo this gear pair"
		elif not saved and i>=5 and draft!=[-1,-1] and not F.matches(s,i,draft,turns):
			help = "Match both volumes at the same stop   •   Tap a ring to undo"
	if n==0 and s.East.surplus(s)>=F.LINK_COST and i<5:
		h.panel(411,186,458,42,h.INK,h.EDGE,12)
		h.label(411,213,"%d Eastworks bonus   •   Pump links at site 2"%s.East.surplus(s),16,GOLD,true,458)
	if F.active(s):
		var t := F.progress(s)
		h.panel(387,107,506,71,h.INK,h.EDGE,14)
		h.label(387,135,"Basin %d   •   %d%%   •   %.1f N·m   •   %.1f rpm"%[F.count(s)+1,t*100,F.load_at(s),s.Honey.rpm(s)*s.Rime.ratio(s)],17,h.WHITE,true,506)
		h.draw_rect(Rect2(412,154,456*t,6),h.MINT)
		if w.queue: help = "Basin %d staged   •   Automatic changeover on the next stop"%i
		var source := F.link_source(s)
		if F.can_prime(s):
			var cue := pressure(v,h,t)
			if w.queue or v.held==37: help = cue
		elif source>=0:
			var k := source
			var start := outlet(g,k)
			var end := outlet(g,1-k)
			var aiming: bool = v.held==37 and pressed_site==n and link_source==k
			var turns: float = w.live[2]*(1.-t)
			var relief := F.relief(s,k)
			var eta := estimate(F.duration(s,turns,-relief))
			var before := estimate(F.duration(s,turns,0.))
			var balance: int = s.East.surplus(s)
			var left := F.COURSES-F.count(s)%F.COURSES
			h.panel(387,181,506,64,h.INK,GOLD,12)
			h.label(387,206,"Drag gold to the other crank   •   %d of %d Eastworks trade"%[F.LINK_COST,balance],17,GOLD,true,506)
			h.label(387,230,"This fill   %s → %s   •   %d %s left here"%[before,eta,left,"basin" if left==1 else "basins"],16,h.WHITE,false,506)
			h.draw_arc(start,36,0.,TAU,48,DARK,9.,true)
			h.draw_arc(start,36,0.,TAU,48,GOLD,4.,true)
			if aiming:
				h.draw_line(start,g.north.pointer,DARK,7.,true)
				h.draw_line(start,g.north.pointer,GOLD,3.,true)
				h.draw_arc(end,42,0.,TAU,48,DARK,8.,true)
				h.draw_arc(end,42,0.,TAU,48,h.MINT,3.,true)
				help = "Release on the other crank   •   −%.1f N·m   •   %d bonus trade left"%[relief,balance-F.LINK_COST]
			elif w.queue: help = "Prime both to feed the Hanging Gardens, or keep the income"
		elif w.primed.get(n,-1)==F.BOTH and w.queue:
			help = "Garden supply linked   •   %d Eastworks bonus trade left"%s.East.surplus(s)
		elif w.primed.has(n) and w.queue:
			help = "%s pump primed   •   Basin %d queued"%["West" if w.primed[n]==0 else "East",i]
		if i==F.SIZE and v.held!=37: help = "Filling the last basin"
		if F.can_bypass(s) and v.held in [-1,39]:
			help = bypass_guide(v,h)
		elif w.has("bypass"):
			h.ring(freight(g,w.bypass),25,h.MINT)
			if (w.queue or i==F.SIZE) and v.held!=37:
				help = "%s hoist bypassed   •   +%d trade on completion"%["West" if w.bypass==0 else "East",5+2*w.live[2]-F.BYPASS_COST]
	else:
		h.panel(428,116,424,53,h.INK,h.EDGE,14)
		h.label(428,149,"Waterworks %d   •   Basin %d of 5"%[n+1,i%5+1],18,h.WHITE,true,424)
	return [title,note if note else help]
