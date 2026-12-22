extends RefCounted
const L = preload("res://crown_line.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const INK := Color("11273d")
const GOLD := Color("ffc568")
const MINT := Color("6aefdf")
const PAINT := [Color("086d72"),Color("a64730"),Color("354c8e"),Color("1f7561"),Color("824561")]
const ENTRY := Rect2(879,636,303,50)
const BACK := Rect2(89,126,151,47)
const SEAL = preload("res://crown_seal.svg")
const VIEW := Rect2(1033,126,157,47)
const ORDERS := Rect2(89,185,151,76)
var hoisting := -1
const REFIT := Rect2(1033,185,157,76)
const STRIDE := .78
var root: Node3D
var bays := []
var lead := []
var selected := -1
var previous := -1
var seen := -1
var wide := false
var scores := false
var parade = preload("res://procession_view.gd").new()
var contours = preload("res://song_map.gd").new()
const LAYER := Rect2(259,126,162,47)
var bridge := preload("res://skybridge_view.gd").new()
var tuning := -1
var planning := -1
var bell_order := false
var return_to_lift := false
var draft := []
var source := -1
var notice := ""
var held := -1

func start(v) -> Vector3:
	return v.east.tile(39,20)

# Even pitch spacing keeps all takeoffs in phase with Eastworks.
const STREETS = L.STREETS
var showing_next := false
var pressed_pair := -1
var scouting := false

func street(n: int) -> int:
	return STREETS.bsearch(n,false)-1

func street_end(n: int) -> int:
	var next := street(n)+1
	return STREETS[next] if next<STREETS.size() else L.SIZE

func depth(n: int) -> float:
	var rows := 0
	for i in street(n)+1:
		rows = maxi(rows,street_end(STREETS[i])-STREETS[i])
	return 6.8*rows

func takeoff(n: int) -> int:
	return 2+6*street(n)

func axis(v,n: int,j: int) -> Vector3:
	return start(v)+X*(takeoff(n)+j)*3.4-Z*6.8*(n-STREETS[street(n)]+1)

func route_point(v,g) -> Vector2:
	var n := L.next_site(g.state) if scouting else L.site(g.state)
	return g.screen_point(v.root.to_global(axis(v,n,0)))

func route_label(hub: Vector2) -> Rect2:
	return Rect2(hub-Vector2(263,21),Vector2(172,42))

func route_hit(v,g,p: Vector2) -> bool:
	var hub := route_point(v,g)
	return hub.distance_to(p)<65. or route_label(hub).has_point(p)

func route_available(s) -> bool:
	return L.crossing(s) or L.last_beacon(s)

func focus(v,s) -> Vector3:
	if tuning>=0: return axis(v,tuning,1)+Vector3(1.7,1.,0.)
	if scouting and L.crossing(s): return axis(v,L.next_site(s),1)+Vector3(1.7,1.,0.)
	var origin := axis(v,L.site(s),1)+Vector3(1.7,1.,0.)
	return origin-Z*2.65 if L.adjoining(s) else origin

func socket(v,g) -> Vector2:
	var s = g.state
	var p := axis(v,L.next_site(s),L.next_stage(s)+1)+U*STRIDE*(L.next_stage(s)+1)
	return g.screen_point(v.root.to_global(p))

func plate(k: int) -> Rect2:
	return Rect2(241+270*k,577,258,93)

func rail(map,node,p: Vector3,dir: Vector3):
	var c = map.city
	var span := dir.abs()*3.4
	var side := dir.cross(U)
	var mid := p-dir*1.7-U*1.2
	c.box(node,mid,span+side.abs()*1.38+U*.48,INK)
	for sign in [-1,1]:
		c.box(node,mid+side*sign*.63+U*.26,span+side.abs()*.11+U*.06,GOLD)
	c.drum(node,p-U*.54,.31,.84,GOLD,-1,16)
	c.drum(node,p-U*.80,.59,.32,INK,.33,16)

func extend(v,map,at: int):
	var c = map.city
	if not root: root = c.group(v.root,Vector3.ZERO)
	var bed = c.group(root,Vector3.ZERO)
	for i in range(lead.size(),takeoff(at)):
		var p := start(v)+X*3.4*(i+1)
		rail(map,bed,p,X)
		lead.append(map.wheel(root,p,34,c.COPPER if i%2==0 else c.BRASS))
		register(lead.back(),34,i%2==1)
	map.Batch.bake_upright(bed,c.metal)

func build_bay(v,map,n: int,spine):
	var c = map.city
	var body = c.group(root,Vector3.ZERO)
	var bed = c.group(body,Vector3.ZERO)
	var shade: Color = PAINT[(n/4)%PAINT.size()]
	var gears := []
	for i in 2:
		var p := axis(v,n,0)+Z*3.4*(1-i)
		rail(map,spine,p,-Z)
		gears.append(map.wheel(body,p,34,c.COPPER if not i else c.BRASS))
		register(gears.back(),34,i==1)
	# The street rail stays fixed. A hinge below the deck keeps every
	# spindle on the outer side of the rail throughout the quarter turn.
	var anchor := axis(v,n,0)
	var hinge := anchor+X*1.70-U*1.50
	for fixed in [true,false]:
		var node = spine if fixed else bed
		var span := 3.42 if fixed else 10.22
		var p := anchor+X*(-.02 if fixed else 6.82)
		c.box(node,p-U*1.22,Vector3(span,.53,5.32),shade)
		c.box(node,p-U*.90,Vector3(span,.11,5.36),GOLD)
		c.box(node,p-U*.69,Vector3(span,.31,5.29),INK)
		for sign in [-1,1]:
			c.box(node,p-U*.46+Z*sign*2.51,Vector3(span-.06,.15,.18),GOLD)
			for i in (4 if fixed else 11):
				var q: Vector3 = p+Z*sign*2.69+X*(.87*(i-1.5) if fixed else .87*(i-5))
				c.box(node,q-U*1.16,Vector3(.12,.54,.12),GOLD)
	for sign in [-1,1]:
		var pin = c.drum(spine,hinge+Z*sign*2.52,.14,.46,GOLD,-1,12)
		pin.rotation.x = PI*.5
	for j in 4:
		var seat := axis(v,n,j)
		if j==0:
			c.drum(spine,seat-U*.38,1.34,.31,shade,1.13,32)
			c.drum(spine,seat-U*.18,.36,.13,GOLD,-1,16)
			c.drum(spine,seat+U*.39,.15,1.32,INK,-1,16)
			continue
		c.drum(bed,seat-U*.32,1.34,.43,shade,1.13,32)
		c.drum(bed,seat-U*.09,1.15,.04,GOLD,-1,32)
		c.drum(bed,seat-U*.055,1.03,.03,INK,-1,32)
		c.drum(bed,seat+U*.05,.39,.18,GOLD,-1,20)
		c.drum(bed,seat+U*mini(3,j+1)*STRIDE*.5,.15,mini(3,j+1)*STRIDE,INK,-1,16)
		if j<3:
			c.drum(bed,seat+U*((j+1)*STRIDE+.19),.15,.38,INK,-1,16)
		for i in 12:
			var a := TAU*i/12.
			c.drum(bed,seat+X.rotated(U,a)*.89-U*.022,.047,.038,GOLD,-1,8)
	map.Batch.bake_upright(bed,c.metal)
	var stack := []
	for j in 3:
		var tier = c.group(body,axis(v,n,3)+U*[.14,1.,2.57][j])
		if j<2:
			var h := .86 if j==0 else 1.05
			var r := 1.35 if not j else 1.10
			c.drum(tier,U*.05,r,.10,GOLD,-1,32)
			c.drum(tier,U*h*.5,r*.82,h-.20,shade,-1,32)
			for i in 12:
				var a := i*TAU/12.
				var frame = c.group(tier,Vector3.ZERO)
				frame.rotation.y = a
				c.box(frame,Z*r*.84+U*h*.5,Vector3(.21,h*.52,.08),c.LIT)
				c.drum(frame,Z*r*.97+U*h*.5,.072,h-.20,INK,-1,10)
			c.drum(tier,U*(h-.05),r,.10,GOLD,-1,32)
		else:
			c.drum(tier,U*.13,.48,.26,shade,.35,20)
			c.drum(tier,U*.3,.81,.08,GOLD,-1,24)
			c.drum(tier,U*1.,.23,1.32,c.LIT,-1,16)
			for i in 6:
				var arm = c.group(tier,Vector3.ZERO)
				arm.rotation.y = TAU*i/6.
				c.drum(arm,Z*.65+U*1.,.07,1.32,GOLD,-1,8)
				c.drum(arm,Z*.65+U*1.15,.13,.25,MINT,-1,8)
			c.drum(tier,U*1.71,.91,.10,GOLD,-1,24)
			var cap := .53+.19*(n%4)
			var sides := [6,12,24][n%3] as int
			c.drum(tier,U*(1.76+cap*.5),.87,cap,shade,.16,sides)
			c.drum(tier,U*(1.81+cap),.23,.10,GOLD,-1,12)
			c.drum(tier,U*(2.07+cap),.17,.42,c.LIT,.01,12)
		map.Batch.bake_upright(tier,c.metal)
		stack.append(tier)
	# The seal rides the beacon spindle above the tip of its roof.
	var badge = c.group(stack[2],U*(2.81+.19*(n%4)))
	c.drum(badge,U*.055,.32,.11,GOLD,-1,12)
	c.drum(badge,U*.156,.23,.092,MINT,.14,12)
	for j in 8:
		var ray = c.group(badge,Vector3.ZERO)
		ray.rotation.y = TAU*j/8.
		var length := .51 if j%2==0 else .30
		c.box(ray,Z*(.31+.5*length)+U*.055,Vector3(.095,.075,length),GOLD)
	map.Batch.bake_upright(badge,c.metal)
	bays.append({"deck":bed,"hinge":hinge,"body":body,"gears":gears,"stack":stack,"pairs":[],"badge":badge})

# Each size and metal has one draw. Keep the actual joint transforms
# authoritative even when the camera switches to the distant castings.
var groups := {}
var batched := false

# One shared casting per bell size. Each instance keeps the local
# transform of its spindle, including partial lifts and refit previews.
var bell_castings := {}

func hoist_bell(map,small: bool) -> MultiMesh:
	var c = map.city
	var node := Node3D.new()
	var bronze: Color = c.COPPER if not small else c.BRASS
	c.drum(node,U*.08,.32,.16,INK,-1,16)
	c.drum(node,U*.21,.24,.10,GOLD,.13,16)
	c.drum(node,U*.32,.78,.12,GOLD,.74,24)
	c.drum(node,U*.45,.74,.14,bronze,.56,24)
	c.drum(node,U*.57,.56,.10,MINT,.51,24)
	c.drum(node,U*.84,.51,.44,bronze,.43,24)
	c.drum(node,U*1.11,.43,.10,GOLD,.32,24)
	c.drum(node,U*1.23,.32,.14,bronze,.12,16)
	c.drum(node,U*1.38,.12,.16,GOLD,-1,12)
	for j in 6:
		var frame = c.group(node,Vector3.ZERO)
		frame.rotation.y = TAU*j/6.
		c.box(frame,Z*.48+U*.81,Vector3(.07,.34,.09),GOLD)
	map.Batch.bake_upright(node,c.metal)
	var casting: MeshInstance3D = node.get_child(0)
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.mesh = casting.mesh
	mesh.instance_count = L.SIZE
	mesh.visible_instance_count = 0
	var part := MultiMeshInstance3D.new()
	part.multimesh = mesh
	part.material_override = casting.material_override
	root.add_child(part)
	node.free()
	return mesh

func distant(v) -> bool:
	if v.close!=-13 or not v.inside: return false
	if not wide and not (bridge.inside and bridge.transfer and bridge.transfer.is_running()): return false
	var camera: Camera3D = v.root.get_viewport().get_camera_3d()
	return camera!=null and camera.size>=40.

func register(node: Node3D,teeth: int,brass: bool):
	var key := Vector2i(teeth,int(brass))
	if not groups.has(key): groups[key] = {"nodes":[],"part":null}
	groups[key].nodes.append(node)

func present(v,map):
	var small := distant(v)
	if not small and not batched: return
	for key in groups:
		var group: Dictionary = groups[key]
		if not group.part:
			group.part = v.east.far_wheel(map.city,key.y,key.x,root)
		var mesh: MultiMesh = group.part.multimesh
		var nodes: Array = group.nodes
		if small!=batched or mesh.instance_count!=nodes.size():
			group.part.visible = small
			mesh.instance_count = nodes.size()
			for node in nodes: node.visible = not small
		if small:
			for i in nodes.size(): mesh.set_instance_transform(i,nodes[i].transform)
	batched = small

# Equivalent gear trains turn at the same rate but may have different
# tooth indexing. Clock the last gear on the hub at zero input angle.
func hub_offset(c,s,n: int,parts: Array) -> float:
	var original: Array = s.fleet.line.get("keyways",{}).get(n,[])
	if original.is_empty():
		if tuning!=n: return 0.
		original = L.installed(s,n)
	var shaft := 0.
	var gear := 0.
	for j in 3:
		var t: int = L.TEETH[original[j]]
		shaft = c.mesh_phase(PI/2,shaft,t,68-t)
		t = parts[j][2]
		gear = c.mesh_phase(PI/2,gear,t,68-t)
	return angle_difference(gear,shaft)

func sync(v,map,s,angle: float):
	if not v.inside or v.close!=-13: tuning = -1
	if not L.open(s):
		bridge.sync(self,v,map,s)
		if root:
			root.queue_free()
			root = null
			drum = null
			bays.clear()
			lead.clear()
			groups.clear()
			bell_castings.clear()
			batched = false
		return
	var at := L.site(s)
	# Mount the new street's idle train while its first platform unfolds.
	var reach := at+int(at+1 in STREETS and L.stage(s)>=1)
	if lead.size()<takeoff(reach): extend(v,map,reach)
	var c = map.city
	while bays.size()<=reach:
		var spine = c.group(root,Vector3.ZERO)
		var end := street_end(bays.size())
		while bays.size()<end: build_bay(v,map,bays.size(),spine)
		map.Batch.bake_upright(spine,c.metal)
	var other: float = c.mesh_phase(PI/2,angle,34,34)
	for i in lead.size(): lead[i].rotation.y = fmod(other if i%2==0 else angle,TAU)
	var ready := L.count(s)
	var active := L.active(s)
	var fraction := L.progress(s)
	for n in bays.size():
		var b: Dictionary = bays[n]
		if n>at or b.has("fold"):
			var fold := clampf(3*n-1-ready-fraction,0.,1.)
			if b.get("fold",-1.)!=fold:
				var turn := Basis(Z,-PI*.5*smoothstep(0.,1.,fold))
				b.deck.transform = Transform3D(turn,b.hinge-turn*b.hinge)
				if fold>0.: b.fold = fold
				else: b.erase("fold")
		b.badge.visible = ready>=3*n+3 and not L.missed(s,n)
		b.gears[0].rotation.y = fmod(other,TAU)
		b.gears[1].rotation.y = fmod(angle,TAU)
		var phase := angle
		var changed := false
		for j in 3:
			var id := 3*n+j
			var pct := clampf(ready+fraction-id,0.,1.)
			b.stack[j].visible = pct>.0001
			b.stack[j].scale.y = maxf(.0001,pct)
			if id>=ready+int(active): continue
			var k: int = s.fleet.line.parts[id] if id<ready else s.fleet.line.k
			if n==tuning: k = draft[j]
			var t: int = L.TEETH[k]
			if j<b.pairs.size() and b.pairs[j][2]!=t:
				var pair: Array = b.pairs[j]
				for side in 2:
					var tooth: int = pair[2] if side==0 else 68-pair[2]
					groups[Vector2i(tooth,1-side)].nodes.erase(pair[side])
					pair[side].visible = false
					pair[side].queue_free()
				b.pairs[j] = []
			if j==b.pairs.size(): b.pairs.append([])
			if b.pairs[j].is_empty():
				changed = true
				var rise := U*(j+1)*STRIDE
				var driver = map.wheel(b.body,axis(v,n,j)+rise,t,c.BRASS)
				var driven = map.wheel(b.body,axis(v,n,j+1)+rise,68-t,c.COPPER)
				register(driver,t,true)
				register(driven,68-t,false)
				b.pairs[j] = [driver,driven,t]
			b.pairs[j][0].rotation.y = fmod(phase,TAU)
			phase = c.mesh_phase(PI/2,phase,t,68-t)
			b.pairs[j][1].rotation.y = fmod(phase,TAU)
			if j==0 and L.bell(s,n):
				if not b.has("bell"):
					var small := L.seal(n)>0
					if not bell_castings.has(small): bell_castings[small] = hoist_bell(map,small)
					b.bell = bell_castings[small]
					b.instance = b.bell.visible_instance_count
					b.bell.visible_instance_count += 1
				var size := .82 if L.seal(n)>0 else 1.
				if L.maintenance(s)==n: pct = L.maintenance_progress(s)
				var radius := maxf(.0001,size*smoothstep(0.,.35,pct))
				var basis := Basis(U,fmod(phase,TAU)).scaled(Vector3(radius,maxf(.0001,pct*size),radius))
				var seat := axis(v,n,1)+U*(2*STRIDE+.38)
				b.bell.set_instance_transform(b.instance,Transform3D(basis,seat))
			if j==2:
				if changed: b.offset = hub_offset(c,s,n,b.pairs)
				b.stack[j].rotation.y = fmod(phase+b.offset,TAU)

	present(v,map)
	sync_drum(map,s)
	bridge.sync(self,v,map,s)

func enter(v,g,overview := false):
	if not L.open(g.state): return
	selected = -1
	seen = L.count(g.state)
	hoisting = L.maintenance(g.state)
	previous = L.site(g.state)
	showing_next = L.adjoining(g.state)
	scouting = false
	notice = ""
	tuning = -1
	planning = -1
	return_to_lift = false
	source = -1
	parade.inside = false
	scores = overview and bridge.freight.banner.song.inside and g.state.Song.count(g.state)==g.state.Song.SIZE
	bridge.inside = false
	bridge.freight.inside = false
	bridge.freight.banner.inside = false
	bridge.freight.banner.song.inside = false
	wide = overview
	g.north.view_rail(g,-13)
	g.survey.arrive(g)

func tick(v,g):
	if not v.inside or v.close!=-13: return
	var s = g.state
	if wide and parade.inside: return parade.tick(g)
	if bridge.inside: return bridge.tick(v,g)
	if hoisting!=L.maintenance(s):
		if hoisting>=0 and L.bell(s,hoisting): g.play_sound(g.BELL,-8.)
		hoisting = L.maintenance(s)
	if L.count(s)!=seen:
		var rang := L.stage(s)==1 and L.bell(s,L.site(s))
		g.play_sound(g.BELL if rang else g.FINISH if L.stage(s)==0 else g.LATCH,-8.)
		seen = L.count(s)
		selected = -1
		notice = ""
	if L.site(s)!=previous or showing_next!=L.adjoining(s):
		previous = L.site(s)
		scouting = false
		showing_next = L.adjoining(s)
		if tuning<0: g.north.view_rail(g,-13)

func latest_missed(s) -> int:
	if not L.active(s) or L.count(s)/3==L.stars(s): return -1
	for n in range(L.count(s)/3-1,-1,-1):
		if L.missed(s,n): return n
	return -1

func open_refit(v,g,n: int,destination := -1):
	if L.maintenance(g.state)>=0 and destination!=L.maintenance(g.state):
		notice = "Finish the current bell first"
		return
	if g.state.Skybridge.busy(g.state):
		notice = "Finish the current haul first"
		return
	tuning = n
	planning = destination
	bell_order = false
	draft = L.installed(g.state,n)
	source = -1
	return_to_lift = L.active(g.state) or destination>=0
	wide = false
	g.north.view_rail(g,-13)

func servicing() -> bool:
	return tuning>=0 and planning==tuning

func visit_order(v,g,n: int):
	if n<0: return
	open_refit(v,g,n,n)
	bell_order = true
	notice = ""

func toggle(v,g):
	if wide and scores: open_song(g,-1)
	else: enter(v,g,not wide and not return_to_lift)

const SHAFT := 67
const DRUM := 68
const COPY := 69
const PLAN := Rect2(56,577,173,93)
const ORDER := Rect2(1051,577,173,93)
const RADIUS := .54
const PULL := 66.
const Metal = preload("res://metalwork.gd")
var drum: MeshInstance3D
var drums := {}

func drum_point(v,g) -> Vector2:
	var s = g.state
	var j := L.stage(s)+1
	return g.screen_point(v.root.to_global(axis(v,L.site(s),j)+U*(j*STRIDE+.21)))

# One stepped winding drum follows the active driven hub. Keep its
# flanges above the spokes and below the rotating beacon foot.
func winding(teeth: int,large: bool) -> Mesh:
	var key := teeth*2+int(large)
	if drums.has(key): return drums[key]
	var m := Metal.new()
	var bore := teeth*.05*.245
	m.ring(bore,RADIUS,.149,.058,INK,32,Metal.SEATED)
	m.ring(RADIUS,RADIUS*L.WIDE,.149,.046,MINT if large else GOLD,32,Metal.SHAFT)
	m.ring(.48,.54,.191,.026,GOLD if large else MINT,32,Metal.SEATED)
	m.ring(.75,.81,.188,.032,GOLD,32,Metal.SEATED)
	for i in 12:
		m.bar(i*TAU/12.,.57,.73,.052,.184,.024,INK if i else Color.WHITE)
	drums[key] = m.bake()
	return drums[key]

func sync_drum(map,s):
	if not L.active(s) or L.site(s)<L.FIRST_DRUM:
		if drum: drum.hide()
		return
	var pair: Array = bays[L.site(s)].pairs[L.stage(s)]
	var gear: Node3D = pair[1]
	if not drum:
		drum = MeshInstance3D.new()
		root.add_child(drum)
		drum.material_override = map.city.metal
	var mesh := winding(68-pair[2],L.wide(s))
	if drum.mesh!=mesh: drum.mesh = mesh
	drum.transform = gear.transform
	drum.visible = gear.visible

func drum_badge(center: Vector2) -> Rect2:
	return Rect2(center+Vector2(-61.,-79.),Vector2(122,32))

func drum_overlay(v,h,s):
	if not L.active(s) or scouting or L.site(s)<L.FIRST_DRUM: return
	var center := drum_point(v,h.game)
	if L.wide(s):
		h.ring(center,38,MINT)
		return
	if not L.available(s): return
	var open := L.progress(s)>=L.PICKUP
	var pulling := held==DRUM and pressed_pair==L.count(s)
	if held>=0 and not pulling: return
	var tint: Color = MINT if open else h.FAINT
	h.ring(center,37,tint)
	var cursor: Vector2 = h.game.north.pointer
	var over: bool = h.mouse.distance_to(center)<=38.
	if pulling:
		h.ring(center,PULL,GOLD)
		if cursor.distance_to(center)>5: h.game.north.arrow(h,center,cursor,GOLD)
	if not pulling and not over:
		if open:
			var badge := drum_badge(center).position
			h.panel(badge.x,badge.y,122,32,h.INK,tint,10)
			h.label(badge.x,badge.y+22,"Borrow %02d"%(L.lender(s)+1) if L.loan(s) else "Pull outward",15,tint,true,122)
		return
	var normal := L.drum_preview(s,false)
	var large := L.drum_preview(s,true)
	var hint := "Pull past the gold ring" if pulling else "One wide drum per station"
	if L.loan(s): hint = "From %02d   •   Keeps your drum"%(L.lender(s)+1) if not s.fleet.line.has("sleeve") else "Lent by station %02d"%(L.lender(s)+1)
	if not open: hint = "Ready at 25% lift"
	elif pulling and cursor.distance_to(center)>=PULL: hint = "Release for 1.5× cable per turn"
	if large.x<=0.: hint = "Drive stopped" if not s.couplings[4] else "Not enough torque"
	elif large.z>=normal.z: hint = "Keep the narrow drum for speed"
	h.panel(82,207,281,144,h.INK,tint,12)
	h.label(96,235,"Wide drum   •   "+L.PART[L.stage(s)],18,tint,true)
	h.label(96,261,"Load   %.2f → %.2f N·m"%[normal.y,large.y],16,h.WHITE)
	var eta := "%.1f → %.1f s"%[normal.z,large.z] if large.x>0. and normal.x>0. else "Stopped"
	h.label(96,285,"Shaft   %.1f → %.1f rpm"%[normal.x,large.x],16,h.WHITE)
	h.label(96,309,"Lift remaining   "+eta,16,h.WHITE)
	h.label(96,334,hint,15,GOLD)
const DIRECTIONS := [Vector2.LEFT,Vector2.DOWN,Vector2.RIGHT]
var grip := Vector2.ZERO

func only_pair(s) -> int:
	var choice := -1
	for k in 3:
		if not L.legal(s,k): continue
		if choice>=0: return -1
		choice = k
	return choice

func shaft_choice(s,p: Vector2) -> int:
	var delta := p-grip
	if delta.length()<12.: return only_pair(s)
	if delta.length()<38. or delta.length()>192.: return -1
	for k in 3:
		if delta.normalized().dot(DIRECTIONS[k])>.72 and L.legal(s,k): return k
	return -1

func drum_hit(v,g,p: Vector2) -> bool:
	var center := drum_point(v,g)
	return center.distance_to(p)<=38. or drum_badge(center).has_point(p)

func press(v,g,p: Vector2) -> bool:
	v.held = 91
	pressed_pair = L.count(g.state)
	if wide and parade.inside and parade.watch.inside and parade.watch.chimes.inside:
		held = 64
		parade.watch.chimes.press(parade.watch,g,p)
		return true
	if bridge.inside:
		bridge.press(self,v,g,p)
		return true
	held = -1
	notice = ""
	if tuning<0 and not wide and L.maintenance(g.state)<0 and g.state.Skybridge.open(g.state) and bridge.ENTRY.has_point(p): held = 60
	elif BACK.has_point(p): held = 3
	elif VIEW.has_point(p): held = 4
	elif wide and g.state.Song.count(g.state)==g.state.Song.SIZE and LAYER.has_point(p): held = 61
	elif wide and scores and parade.ENTRY.has_point(p): held = 62
	elif wide and parade.inside:
		held = 63
		parade.press(self,v,g,p)
	elif wide and scores:
		var street_id := street_at(v,g,p)
		if street_id>=0: held = 70+street_id
	elif wide:
		held = nearest(v,g,p,true)
		if held>=0: held += 10
	elif not L.active(g.state) and (tuning<0 or servicing()) and ORDERS.has_point(p):
		held = 12
	elif L.maintenance(g.state)>=0: return true
	elif servicing() and L.bell(g.state,tuning): return true
	elif tuning>=0:
		if planning>=0 and PLAN.has_point(p) and not servicing(): held = 10
		elif plate(1).has_point(p): held = 8
		elif plate(0).has_point(p): held = 9
		else:
			var j := nearest(v,g,p,false)
			if j>=0: held = 5+j
	elif REFIT.has_point(p) and latest_missed(g.state)>=0: held = 66
	elif not scouting and L.available(g.state) and L.progress(g.state)>=L.PICKUP and drum_hit(v,g,p):
		grip = p
		held = DRUM
	elif route_available(g.state) and route_hit(v,g,p):
		held = 65
	elif not route_available(g.state) or scouting:
		if ORDER.has_point(p) and L.pattern(g.state)>=0:
			held = 11
			return true
		if PLAN.has_point(p) and L.pattern(g.state)>=0:
			held = COPY
			return true
		if selected<0 and L.count(g.state)<L.SIZE*3 and not L.queued(g.state) and p.distance_to(socket(v,g))<=52.:
			grip = p
			held = SHAFT
			return true
		for k in 3:
			if plate(k).has_point(p): held = k
	return true

func release(v,g,p: Vector2):
	var s = g.state
	if bridge.inside: return bridge.release(self,v,g,p)
	var pick := held
	held = -1
	if pick==64: return parade.watch.chimes.release(parade.watch,g,p)
	if pick==60 and bridge.ENTRY.has_point(p): return bridge.enter(self,v,g)
	if pick==3 and BACK.has_point(p):
		v.wire.post.enter(g)
		return
	if pick==4 and VIEW.has_point(p):
		toggle(v,g)
		return
	if wide and pick==61 and LAYER.has_point(p):
		scores = not scores
		parade.inside = false
		if parade.watch.inside and (s.Beacons.active(s) or s.Beacons.Signals.active(s)): g.north.view_rail(g,-13)
		return
	if wide and pick==62 and parade.ENTRY.has_point(p):
		if parade.inside:
			parade.inside = false
			if parade.watch.inside and (s.Beacons.active(s) or s.Beacons.Signals.active(s)): g.north.view_rail(g,-13)
		else: parade.enter()
		return
	if wide and pick==63:
		parade.release(self,v,g,p)
		return
	if wide and scores:
		if pick>=70 and street_at(v,g,p)==pick-70:
			if s.Song.active(s) and s.Song.current(s)/3!=pick-70:
				notice = "Finish the current chorus first"
			else: open_song(g,pick-70)
		return
	if wide:
		if pick>=10 and nearest(v,g,p,true)==pick-10:
			open_refit(v,g,pick-10)
		return
	if pick==12 and ORDERS.has_point(p):
		var running := L.maintenance(s)
		if s.Post.busy(s) and running<0: notice = "Finish the current job before raising a bell"
		elif running<0 or tuning<0: visit_order(v,g,running if running>=0 else L.next_order(s,tuning))
		return
	if L.maintenance(s)>=0 or (servicing() and L.bell(s,tuning)): return
	if tuning>=0:
		adjust(v,g,p,pick)
		return
	if pressed_pair!=L.count(s) or L.count(s)==L.SIZE*3: return
	if pick==DRUM:
		if grip.distance_to(p)<12. or drum_point(v,g).distance_to(p)<PULL: return
		var combine: bool = L.loan(s) and not L.queued(s) and socket(v,g).distance_to(p)<=52.
		if L.widen(s,combine):
			selected = -1
			g.play_sound(g.LATCH,-8.)
			g.save()
		elif combine:
			notice = "Need 65M brass   •   Pull away from the socket to borrow alone" if s.brass<L.COST else "Check torque before borrowing"
		return
	if pick==66 and REFIT.has_point(p):
		var n := latest_missed(s)
		if n>=0: open_refit(v,g,n)
		return
	if route_available(s):
		if pick==65 and route_hit(v,g,p):
			selected = -1
			if L.last_beacon(s): return bridge.enter(self,v,g)
			scouting = not scouting
			g.north.view_rail(g,-13,true)
			return
		if not scouting: return
	if L.next_stage(s)==3: return
	if L.queued(s):
		if pick==2 and plate(2).has_point(p):
			if L.unbook(s):
				g.play_sound(g.SEAT,-14.)
				g.save()
			else:
				var donor := L.workbench(s)
				if donor>=0: open_refit(v,g,donor,L.site(s)+1)
		if pick==1 and plate(1).has_point(p) and L.cancel(s):
			g.play_sound(g.SEAT,-14.)
			g.save()
		return
	if pick==11 and ORDER.has_point(p):
		var donor := L.pattern(s)
		if donor>=0:
			open_refit(v,g,donor,L.next_site(s))
			bell_order = true
		return
	if pick==SHAFT:
		selected = shaft_choice(s,p)
		if selected<0:
			notice = "Pull left for Reduction, down for Direct or right for Overdrive"
			return
	if pick==COPY:
		selected = -1 if selected==COPY and PLAN.has_point(p) else COPY
		if PLAN.has_point(p):
			g.play_sound(g.SEAT,-14.)
			return
	if pick in range(3):
		if not L.legal(s,pick):
			notice = "That pair cannot reach the required ratio"
			return
		selected = -1 if pick==selected and plate(pick).has_point(p) else pick
		if plate(pick).has_point(p):
			g.play_sound(g.SEAT,-14.)
			return
	if selected<0: return
	if pick!=SHAFT and p.distance_to(socket(v,g))>74.:
		selected = -1
		return
	var fitted := L.copy_train(s) if selected==COPY else L.prepare(s,selected) if L.active(s) else L.fit(s,selected)
	if fitted:
		g.play_sound(g.LATCH,-9.)
		selected = -1
		g.save()
	else: notice = "Finish the other job first" if s.Post.busy(s) else "Need 195M brass" if selected==COPY else "Need 65M brass"

func label_ratio(e: int) -> String:
	return ["7:10","1:1","10:7"][e+1]

func overlay(v,h) -> Array:
	if bridge.inside: return bridge.overlay(self,v,h)
	if wide and parade.inside and parade.watch.inside and parade.watch.chimes.inside: return parade.watch.chimes.overlay(parade.watch,h)
	var g = h.game
	var s = g.state
	var n := L.site(s)
	var j := L.stage(s)
	var done := L.count(s)==3*L.SIZE
	var live := L.active(s)
	var title := "Crown Line   •   %d / 42 beacons   •   %d %s   •   +%d trade"%[L.count(s)/3,L.stars(s),"seal" if L.stars(s)==1 else "seals",L.reward(s)]
	var help := "Drag a pair to the ring   •   65M brass per lift   •   +22 trade"
	h.panel(89,126,151,47,h.INK,h.EDGE,12)
	h.label(89,157,"Sky Bells",17,h.WHITE,true,151)
	h.panel(1033,126,157,47,h.INK,h.EDGE,12)
	h.label(1033,157,"Scores" if wide and scores else "Close up" if wide else "Return   [V]" if servicing() else "Lift   [V]" if return_to_lift else "Line   [V]",17,h.WHITE,true,157)
	if wide:
		if s.Song.count(s)==s.Song.SIZE:
			h.panel(259,126,162,47,h.INK,h.MINT,12)
			h.label(259,157,"Gear seals" if scores else "Street music",16,h.MINT,true,162)
			if scores:
				h.panel(89,188,151,47,h.INK,h.GOLD,12)
				h.label(89,219,"Melodies" if parade.inside else "Procession",16,h.GOLD,true,151)
				if parade.inside:
					bridge.freight.banner.song.cache_targets(s)
					if not parade.watch.inside: contours.draw(self,v,h,-1)
					return parade.overlay(self,v,h)
				return score_map(v,h)
		var missing := L.count(s)/3-L.stars(s)
		var over := nearest(v,g,h.mouse,true)
		for i in L.count(s)/3:
			if not L.missed(s,i): continue
			var pt := marker(v,g,i,true)
			var extent := Vector2.ONE*(21. if i==over else 14.)
			h.draw_texture_rect(SEAL,Rect2(pt-extent,extent*2.),false)
		if over>=0: help = "%s   •   Recover this seal for +60 trade"%g.survey.PLACE[over]
		elif missing: help = "Tap a gold ring to recover a seal   •   %d missing"%missing
		else: help = "Surveying the Eastworks drive   •   V to return"
		return [title,notice if notice else help]
	var running := L.maintenance(s)
	if not live and (tuning<0 or servicing()):
		var order := running if running>=0 else L.next_order(s,tuning)
		if order>=0 and order!=tuning:
			var label := "Resume bell" if running>=0 else "Next order" if tuning>=0 else "Missed bells"
			h.panel(89,185,151,76,h.INK,MINT,12)
			h.label(89,214,label,17,MINT,true,151)
			h.label(89,243,"%02d   •   +%d trade"%[order+1,L.bell_pay(order)],15,h.WHITE,false,151)
	if tuning>=0: return bench(v,h,title)
	if running>=0:
		return [title,"Bell %02d   •   %d%%   •   Resume bell to follow the lift"%[running+1,floori(100*L.maintenance_progress(s))]]
	h.panel(282,110,716,83,h.INK,h.EDGE,17)
	var upcoming := n if L.crossing(s) and not scouting else L.next_site(s)
	var across := upcoming!=n
	var location := "%02d   •   %s"%[n+1,g.survey.PLACE[n]]
	if across: location += "   →   %02d   •   %s"%[upcoming+1,g.survey.PLACE[upcoming]]
	h.label(282,143,location,23,GOLD,true,716)
	var rising := live and j==2 and not across
	var task: String = "Next plinth" if across else L.PART[2 if rising else L.next_stage(s)]
	h.label(282,173,"Crown Line restored" if done else "%s input %s   •   Gallery seal %s (+60 trade)   •   Beacon %s"%[task,label_ratio(L.power(s) if rising else L.next_power(s)),label_ratio(L.seal(upcoming)),label_ratio(L.target(upcoming))],18,h.WHITE,false,716)
	if done:
		h.panel(472,588,336,66,GOLD,GOLD,15)
		h.label(472,630,"Skybridges   •   %d / 33"%(s.Skybridge.count(s)/2),21,INK,true,336)
		var bells: int = s.fleet.line.get("bells",[]).size()
		var tally := "%d / %d bells"%[bells,L.SIZE-L.FIRST_ORDER]
		var summary := "V   •   Recover missed seals for +60 trade each" if L.stars(s)<42 else "+%d trade from bells"%s.fleet.line.get("bell_trade",0)
		return [title,notice if notice else tally+"   •   "+summary]
	var missed := latest_missed(s)
	if missed>=0:
		var tint: Color = MINT if held==66 or REFIT.has_point(h.mouse) else GOLD
		h.panel(REFIT.position.x,REFIT.position.y,REFIT.size.x,REFIT.size.y,h.INK,tint,12)
		h.label(1033,214,"Refit   •   %02d"%(missed+1),17,tint,true,157)
		var unlock := missed==n-1 and j<2 and L.stars(s)+1>=L.LENDING and not (j==1 and L.wide(s))
		h.label(1033,243,"+60 & drum" if unlock else "+60 trade",16,MINT,false,157)
	var aim := socket(v,g) if L.next_stage(s)<3 else Vector2.ZERO
	var p := L.progress(s)
	if live:
		var k: int = s.fleet.line.k
		var rpm: float = s.Honey.rpm(s)*s.Rime.ratio(s)*L.ratio(s,k)
		var turns := L.revolutions(s)
		help = "%.1f / %.1f turns   •   %.1f rpm   •   %.2f N·m at hive"%[turns,L.stroke(s)*L.turns(s)/L.travel(s),rpm,L.load_at(s)]
		if L.loan(s) and not L.wide(s):
			title = "Station %02d lends a wide drum   •   Gallery only"%(L.lender(s)+1)
		elif j==0 and L.lender(s)>=0:
			title = "Next gallery   •   Borrow a wide drum from %02d"%(L.lender(s)+1)
		elif j==0 and L.stars(s)<L.LENDING and n>=L.FIRST_DRUM:
			title = "Earn %d seals to borrow gallery drums   •   %d / %d"%[L.LENDING,L.stars(s),L.LENDING]
		if L.wide(s): help = ("From %02d"%(L.lender(s)+1) if L.loan(s) else "Wide")+"   •   "+help
		if L.bell(s,n) and j==0: title = "Raising bell   •   +%d trade when seated"%L.bell_pay(n)
		if L.bell(s,n) and j==1: title = "Bell seated   •   +%d trade   •   Line +%d"%[L.bell_pay(n),L.reward(s)]
		if rpm<=.001: help = "Drive stopped   •   Try Reduction"
		var y := 563 if j<2 or across else 630
		h.panel(302,y-9,676,18,h.INK,h.EDGE,9)
		h.draw_line(Vector2(323,y),Vector2(957,y),h.EDGE,8.,true)
		h.draw_line(Vector2(323,y),Vector2(323+634*p,y),MINT,8.,true)
		if j<2 and not L.queued(s) and L.lender(s)>=0 and (j==0 or not L.wide(s)):
			var mark := L.loan_cue(s)
			var x := 323.+634.*mark
			var color: Color = GOLD if p>=mark else MINT
			h.draw_line(Vector2(x,y-7),Vector2(x,y+7),color,3.,true)
			var caption := "Queue gallery" if j==0 else "Borrow + queue"
			h.panel(x-72,y-41,144,29,h.INK,color,10)
			h.label(x-72,y-21,caption,15,color,true,144)
		h.draw_circle(Vector2(323+634*p,y),8.,GOLD,true,-1.,true)
	drum_overlay(v,h,s)
	var pulling_drum := held==DRUM and pressed_pair==L.count(s)
	if route_available(s):
		var hub := route_point(v,g)
		var caption := "First bridge" if L.last_beacon(s) else "Back to beacon" if scouting else "Street %d"%(street(n)+2)
		var r := route_label(hub)
		var tint: Color = MINT if route_hit(v,g,h.mouse) or held==65 else GOLD
		h.ring(hub,62,tint)
		h.draw_line(r.get_center(),hub-Vector2(62,0),tint,3.,true)
		h.panel(r.position.x,r.position.y,r.size.x,r.size.y,INK,tint,12)
		h.label(r.position.x,hub.y+6,caption,17,tint,true,r.size.x)
		if not scouting and not pulling_drum:
			var action := "Fit bridge drums" if L.last_beacon(s) else "Check reservation" if L.queued(s) else "Plan next street"
			return [title,action+"   •   "+help]
	if across:
		help = "Beacon rising   •   "+help
	if L.queued(s):
		if across:
			h.ring(aim,43,GOLD)
			h.panel(aim.x-58,aim.y-17,116,34,INK,GOLD,12)
			h.label(aim.x-58,aim.y+6,"Reserved",17,GOLD,true,116)
		h.panel(511,577,258,93,h.INK,h.GOLD,14)
		var pending := L.reserved(s)
		h.label(511,606,"%d queued   •   %s next"%[pending,L.NAMES[s.fleet.line.next]],17,GOLD,true,258)
		h.label(511,641,"Refund all   •   %dM"%(65*pending),17,h.WHITE,false,258)
		var donor := L.workbench(s)
		var booked := L.booked(s)
		if donor>=0 or booked:
			h.panel(781,577,258,93,h.INK,MINT,14)
			h.label(781,606,("Reserved %02d" if booked else "Plan station %02d")%(n+2),17,MINT,true,258)
			h.label(781,641,"Refund only this   •   195M" if booked else "Tune a copy of %02d"%(donor+1),16,h.WHITE,false,258)
	elif L.next_stage(s)<3:
		var step := L.next_stage(s)
		if live: help = "Queue "+L.PART[step]+"   •   "+help
		var choice := held if held in range(3) or held==COPY else selected
		var gripping := held==SHAFT and pressed_pair==L.count(s)
		if gripping: choice = shaft_choice(s,g.north.pointer)
		var cue := live and p>=L.cue(s)
		var rim := GOLD if cue else MINT
		h.draw_circle(aim,52.,Color(rim,.15))
		h.draw_circle(aim,52.,rim,false,3.,true)
		h.draw_circle(aim,46.,GOLD,false,1.,true)
		var single := only_pair(s)
		if gripping:
			h.draw_line(aim,g.north.pointer,GOLD,3.,true)
			for k in 3:
				if not L.legal(s,k): continue
				var pos: Vector2 = aim+DIRECTIONS[k]*115.
				var tint: Color = GOLD if k==choice else MINT
				h.panel(pos.x-54,pos.y-19,108,38,INK,tint,13)
				h.label(pos.x-54,pos.y+6,L.NAMES[k],16,tint,true,108)
		else:
			var hint := ("Tap to queue" if live else "Tap to fit") if single>=0 or selected>=0 else "Pull to queue" if cue else "Pull ring"
			if pulling_drum and L.loan(s): hint = "Queue 65M"
			h.panel(aim.x-48,aim.y-16,96,32,INK,rim,11)
			h.label(aim.x-48,aim.y+6,hint,15,rim,true,96)
		if step==2 and L.next_power(s)==L.seal(upcoming) and upcoming<5:
			title = "Light the beacon to save this train for matching stations"
		var template := L.pattern(s)
		if template>=0:
			if not live: help = "Drag a plan to repeat all three lifts, or fit one pair"
			var tint: Color = GOLD if choice==COPY else MINT
			h.panel(PLAN.position.x,577,PLAN.size.x,93,h.INK,tint,14)
			h.label(PLAN.position.x,601,"Copy plan %02d"%(template+1),17,tint,true,173)
			h.label(PLAN.position.x,627,"3 pairs   •   195M",16,h.WHITE,false,173)
			h.label(PLAN.position.x,654,"+126 trade",16,MINT,false,173)
			h.panel(1051,577,173,93,h.INK,GOLD,14)
			h.label(1051,601,"Bell order",17,GOLD,true,173)
			h.label(1051,627,"Tune the hoist",16,h.WHITE,false,173)
			h.label(1051,654,"+%d extra trade"%L.bell_pay(upcoming),16,MINT,false,173)
			if choice==COPY:
				var gears := L.installed(s,template)
				var times := L.plan_times(s,gears)
				var seconds := times[0].x+times[1].x+times[2].x
				h.panel(282,199,716,71,h.INK,h.EDGE,14)
				for j2 in 3:
					var x := 283+238*j2
					var row := times[j2]
					var speed := "%.1f s"%row.x if is_finite(row.x) else "Stall"
					var saving := "Wide saves %.1f s"%row.y if row.y>.05 else "Keep normal drum"
					h.label(x,226,"%s   •   %s"%[L.PART[j2],speed],17,GOLD,true,238)
					h.label(x,253,saving,16,MINT if row.y>.05 else h.FAINT,false,238)
				var duration := "~%.0f s"%seconds if is_finite(seconds) else "Drive stalls"
				title = "3 lifts   •   %s   •   195M brass   •   +126 trade"%duration
				var extra := "Gallery loan + own drum" if upcoming==n and L.lender(s)>=0 else "Wide drum at 25%"
				help = " → ".join([L.NAMES[gears[0]],L.NAMES[gears[1]],L.NAMES[gears[2]]])+"   •   "+extra
		if held==COPY or (held in range(3) and L.legal(s,held)):
			h.draw_line(g.north.pointer,aim,Color(GOLD,.8),3.,true)
			h.draw_circle(g.north.pointer,17.,GOLD,false,4.,true)
		for k in 3:
			var r := plate(k)
			var possible := L.legal(s,k)
			var e := L.next_power(s)+k-1
			var stamp := (L.next_power(s) if step==2 else e)==L.seal(upcoming)
			var color: Color = GOLD if possible and (k==choice or (choice<0 and step==1 and stamp)) else MINT if possible else h.FAINT
			h.panel(r.position.x,577,258,93,h.INK,color if possible else h.EDGE,14)
			h.label(r.position.x,601,"%s  %d → %d   •   %s"%[["←","↓","→"][k],L.TEETH[k],68-L.TEETH[k],L.NAMES[k]],17,color,true,258)
			if not possible:
				h.label(r.position.x,627,"Out of range",17,h.FAINT,false,258)
				continue
			var path := "Seal at beacon" if stamp else "Refit for seal"
			if step==0:
				var follow := L.seal_pair(upcoming,e)
				if follow>=0: path = "Seal via %s"%L.NAMES[follow]
			elif step==2:
				path = "+82 trade with seal" if stamp else "+22 trade"
			h.label(r.position.x,627,label_ratio(e)+"   •   "+path,16,h.WHITE,false,258)
			var forecast := L.preview(s,k)
			var speed := "Reconnect drive" if not s.couplings[4] else "Stall   •   Try Reduction"
			if forecast.y>.001:
				speed = "~%.1f s   •   %.1f rpm"%[60.*L.lift_turns(upcoming,step)/forecast.y,forecast.y]
			h.label(r.position.x,654,speed,16,MINT if forecast.y>.001 else GOLD,false,258)
			if k==choice:
				title = ("Queue " if live else "Fit ")+L.PART[step]+"   •   65M brass   •   +%d trade"%(82 if step==2 and stamp else 22)
				help = "After fitting   •   North shaft %.2f of %.2f N·m"%[forecast.z,forecast.w] if s.couplings[4] else speed
	if L.loan(s) and not L.wide(s) and not L.queued(s) and (pulling_drum or (held==-1 and selected<0)):
		if pulling_drum and g.north.pointer.distance_to(aim)<=52.:
			var k := L.target(n)-L.next_power(s)+1
			var tip := "Release to borrow and queue %s for 65M brass"%L.NAMES[k]
			if s.brass<L.COST: tip = "Need 65M brass   •   Pull away from the socket to borrow alone"
			elif L.drum_preview(s,true).x<=0.: tip = "Not enough torque   •   Release to cancel"
			return [title,tip]
		if pulling_drum: return [title,"Release past gold to borrow   •   On the beacon, also queue its gears for 65M"]
		if L.progress(s)>=L.PICKUP and not notice:
			return [title,"Drag Borrow to the beacon ring to widen and queue for 65M"]
	if pulling_drum and L.loan(s):
		return [title,"Release beyond gold to borrow for this gallery   •   Release inside to cancel"]
	if pulling_drum:
		return [title,"One wide drum per station   •   Release inside the ring to cancel"]
	return [title,notice if notice else help]

func marker(v,g,i: int,overview: bool) -> Vector2:
	var p := axis(v,i,3)+U*4.6 if overview else axis(v,tuning,i)+U*((i+1)*STRIDE+.25)
	return g.screen_point(v.root.to_global(p))

func nearest(v,g,p: Vector2,overview: bool) -> int:
	var best := -1
	var radius := 23. if overview else 68.
	for i in (L.count(g.state)/3 if overview else 3):
		if overview and not L.missed(g.state,i): continue
		var dist := marker(v,g,i,overview).distance_to(p)
		if dist<radius:
			best = i
			radius = dist
	return best

func adjust(v,g,p: Vector2,pick: int):
	if planning>=0 and pick==10 and PLAN.has_point(p):
		bell_order = not bell_order
		g.play_sound(g.SEAT,-14.)
		return
	if pick==9 and plate(0).has_point(p):
		draft = L.installed(g.state,tuning)
		bell_order = servicing()
		source = -1
		return
	if pick==8 and plate(1).has_point(p):
		if planning>=0:
			if bell_order and L.hoist_load(planning,draft[0])>L.HOIST_LIMIT:
				notice = "Hoist overloaded   •   Drag from Plinth to Gallery"
				return
			if servicing():
				if L.retrofit(g.state,tuning,draft):
					hoisting = tuning
					g.play_sound(g.LATCH,-9.)
					g.save()
				else: notice = "Finish the other job first"
				return
			if not L.plan_ahead(g.state,planning,draft,bell_order):
				notice = "Need 195M brass" if g.state.brass<3*L.COST else "Finish the other job first"
				return
			g.play_sound(g.LATCH,-9.)
			g.save()
			enter(v,g)
			return
		if L.refit(g.state,tuning,draft):
			g.play_sound(g.FINISH,-8.)
			g.save()
			enter(v,g,not return_to_lift)
			notice = "Gallery sealed   •   +60 trade"
		else: notice = "Match the gallery speed before fitting"
		return
	if pick not in range(5,8): return
	var dest := nearest(v,g,p,false)
	if dest<0: return
	var start := pick-5
	if start==dest:
		if source<0 or source==dest:
			source = dest if source<0 else -1
			return
		start = source
	source = -1
	if planning>=0 and (start==2 or dest==2):
		notice = "Keep the seal   •   Move teeth between plinth and gallery"
		return
	var trial := L.transfer(draft,start,dest)
	if trial.is_empty():
		notice = "Out of range   •   Move from a larger driver to a smaller one"
		return
	draft = trial
	g.play_sound(g.SEAT,-12.)

func bench(v,h,title: String) -> Array:
	var g = h.game
	if return_to_lift and (planning<0 or L.active(g.state)):
		var s = g.state
		var live := L.active(s)
		var caption := "%02d   •   %s"%[L.site(s)+1,L.PART[L.stage(s)]] if live else "Lift complete"
		var status := "%d%%"%floori(100*L.progress(s)) if live else "Ready"
		if L.queued(s): status += "   •   queued"
		h.panel(REFIT.position.x,REFIT.position.y,REFIT.size.x,REFIT.size.y,h.INK,MINT,12)
		h.label(1033,214,caption,16,h.WHITE,true,157)
		h.label(1033,243,status,16,MINT,false,157)
	var e := L.gallery(draft)
	var target := L.seal(tuning)
	var ready := e==target
	h.panel(264,110,752,85,h.INK,h.EDGE,14)
	if servicing():
		h.label(264,143,"Bell order %02d   •   %s"%[tuning+1,g.survey.PLACE[tuning]],21,GOLD,true,752)
		if L.bell(g.state,tuning):
			if L.maintenance(g.state)!=tuning:
				h.label(264,174,"Bell seated   •   +%d trade"%L.bell_pay(tuning),18,MINT,true,752)
				return [title,"Choose the next order or press V to return" if L.next_order(g.state)>=0 else "All available bells seated   •   V to return"]
			var pct := L.maintenance_progress(g.state)
			h.label(264,174,"Raising bell   •   %d%%   •   %.2f N·m at hive"%[floori(100*pct),L.load_at(g.state)],18,MINT,false,752)
			h.panel(302,610,676,18,h.INK,h.EDGE,9)
			h.draw_line(Vector2(323,619),Vector2(957,619),h.EDGE,8.,true)
			h.draw_line(Vector2(323,619),Vector2(323+634*pct,619),MINT,8.,true)
			return [title,"Lift stopped   •   Check the drive" if g.state.Honey.rpm(g.state)<=.001 else "The bell earns +%d trade when it seats"%L.bell_pay(tuning)]
		h.label(264,174,"Seal and beacon locked   •   +%d trade   •   No brass cost"%L.bell_pay(tuning),18,MINT,false,752)
	elif planning>=0:
		h.label(264,143,"Plan %02d   •   %s   •   Copy of %02d"%[planning+1,g.survey.PLACE[planning],tuning+1],21,GOLD,true,752)
		h.label(264,174,"Seal locked at %s   •   Beacon %s   •   +%d trade"%[label_ratio(target),label_ratio(L.target(planning)),126+(L.bell_pay(planning) if bell_order else 0)],18,MINT,false,752)
	else:
		h.label(264,143,"Refit   •   "+g.survey.PLACE[tuning],22,GOLD,true,752)
		h.label(264,174,"Gallery   %s → %s     •     Beacon locked at %s"%[label_ratio(e),label_ratio(target),label_ratio(L.target(tuning))],18,MINT if ready else h.WHITE,false,752)
	for i in 3:
		var p := marker(v,g,i,false)
		var tint: Color = GOLD if source==i or held==5+i else MINT
		if planning>=0 and i==2: tint = h.FAINT
		h.draw_circle(p,43.,tint,false,3.,true)
		h.draw_circle(p,22.,INK)
		h.label(p.x-22,p.y+7,str(L.TEETH[draft[i]]),18,tint,true,44)
		h.panel(p.x-52,p.y+48,104,31,INK,tint,10)
		h.label(p.x-52,p.y+70,L.PART[i],16,h.WHITE,false,104)
		if held==5+i: h.draw_line(p,g.north.pointer,GOLD,3.,true)
	if planning>=0: return plan_panel(h,g.state)
	for i in 2:
		var r := plate(i)
		var color: Color = h.WHITE if not i else GOLD if ready else h.FAINT
		h.panel(r.position.x,577,258,93,h.INK,color,14)
		h.label(r.position.x,632,"Reset preview" if i==0 else "Fit seal   •   +60 trade",18,color,true,258)
	h.panel(781,577,258,93,h.INK,h.EDGE,14)
	h.label(781,612,"Preview   •   driver teeth",16,h.WHITE,true,258)
	h.label(781,645,"28     ⇄     34     ⇄     40",18,MINT,true,258)
	var help := "Drag a step to the beacon to slow the gallery" if e>target else "Drag a step from the beacon to speed up the gallery"
	if ready: help = "Speeds matched   •   Fit the seal or press V to discard"
	return [title,notice if notice else help]

func plan_panel(h,s) -> Array:
	# Both downstream speeds are fixed. Compare all valid first lifts
	# with the same reflected load replacement used on the live picker.
	var base := L.installed(s,tuning)
	var speeds := []
	var best: int = draft[0]
	var minimum := INF
	for k in 3:
		var rpm := L.projection(s,planning,0,k-1,1.,bell_order).y
		var seconds := 60.*L.lift_turns(planning,0)/rpm if rpm>.001 else INF
		speeds.append("%.1f s"%seconds if is_finite(seconds) else "Stall")
		if bell_order and L.hoist_load(planning,k)>L.HOIST_LIMIT: continue
		if L.seal_pair(planning,k-1)>=0 and seconds<minimum:
			minimum = seconds
			best = k
	var action := "Reserve" if L.active(s) else "Fit"
	var load := L.hoist_load(planning,draft[0])
	var blocked := bell_order and load>L.HOIST_LIMIT
	var tint: Color = GOLD if bell_order else MINT
	if not servicing():
		h.panel(56,577,173,93,h.INK,tint,14)
		h.label(56,602,"Remove bell" if bell_order else "Add bell",17,tint,true,173)
		h.label(56,629,"+%d trade"%L.bell_pay(planning),16,h.WHITE,false,173)
		h.label(56,653,"+%.1f N·m load"%L.bell_load(planning),15,tint,false,173)
	h.panel(241,577,258,93,h.INK,h.WHITE,14)
	var baseline: String = speeds[base[0]]
	if bell_order:
		var normal_rpm := L.projection(s,planning,0,base[0]-1).y
		baseline = "%.1f s"%(60.*L.lift_turns(planning,0)/normal_rpm) if normal_rpm>.001 else "Stall"
	h.label(241,608,"Installed   •   %d teeth"%L.TEETH[base[0]] if servicing() else "Original   •   %s"%baseline,18,h.WHITE,true,258)
	h.label(241,641,"Reset preview",16,h.WHITE,false,258)
	h.panel(511,577,258,93,h.INK,GOLD,14)
	h.label(511,608,"Hoist overloaded" if blocked else "Raise bell" if servicing() else "%s   •   195M brass"%action,18,GOLD,true,258)
	h.label(511,641,"Hoist   %.2f of %.1f N·m"%[load,L.HOIST_LIMIT] if bell_order else "Three pairs   •   +126 trade",16,h.WHITE,false,258)
	h.panel(781,577,258,93,h.INK,MINT,14)
	h.label(781,608,"Plinth   •   Over limit" if blocked else ("Lift   •   %s" if servicing() else "Plinth   •   %s")%speeds[draft[0]],18,MINT,true,258)
	h.label(781,641,"Fastest   •   %d teeth"%L.TEETH[best] if is_finite(minimum) else "Check drive",16,h.WHITE,false,258)
	var help := "Drag from Gallery to Plinth to increase the driver by six teeth" if best>draft[0] else "Drag from Plinth to Gallery to reduce the driver by six teeth"
	if best==draft[0]: help = "Fastest sealed plinth   •   V to discard" if is_finite(minimum) else "Drive stopped   •   Check the coupling and torque"
	if blocked: help = "Drag from Plinth to Gallery to reduce hoist torque"
	var heading := "Bell uses the plinth’s spare groove   •   Wide drum available later" if bell_order else "Tune the plinth   •   Original station stays intact"
	if servicing(): heading = "Tune the installed gears   •   Hoist limit 6 N·m"
	return [heading,notice if notice else help]

func open_song(g,i: int):
	parade.inside = false
	wide = false
	scores = false
	bridge.inside = true
	bridge.freight.inside = true
	bridge.freight.banner.inside = true
	bridge.freight.banner.song.entry(g,i)

# Anchor each contour and its hit area to the actual plane of the cloth.
func score_point(v,g,i: int,k: int,row: int) -> Vector2:
	var pair := bridge.B.ends(i)
	var local: Vector3 = bridge.origin(self,v,pair.x)+Vector3(g.state.Song.note_x(k),bridge.loom.row_y(row),.11)
	return g.screen_point(v.root.to_global(local))

func street_at(v,g,p: Vector2) -> int:
	var best := -1
	var distance := 19.
	for i in bridge.B.LINKS:
		var a := score_point(v,g,i,0,1)
		var b := score_point(v,g,i,6,2)
		var gap := Geometry2D.get_closest_point_to_segment(p,a,b).distance_to(p)
		if gap<distance:
			best = i
			distance = gap
	return best

func score_map(v,h) -> Array:
	var g = h.game
	var s = g.state
	var f = bridge.freight.banner.song
	f.cache_targets(s)
	var hover := street_at(v,g,h.mouse)
	var perfect := 0
	var info := "Tap a melody to revise it   •   Mint marks a perfect chorus"
	for i in bridge.B.LINKS:
		var job: Dictionary = s.fleet.songlines.parts[3*i+2]
		var done: bool = job.bonus==f.targets[i]
		if done: perfect += 1
		if hover==i:
			var pair := bridge.B.ends(i)
			info = "%s → %s   •   %d / %d   •   %d bells"%[g.survey.PLACE[pair.x],g.survey.PLACE[pair.y],job.bonus,f.targets[i],s.Song.M.bits(job.accents)]
	contours.draw(self,v,h,hover)
	return ["Songlines   •   %d / 33 perfect choruses"%perfect,notice if notice else info]
