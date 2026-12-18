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
const VIEW := Rect2(1033,126,157,47)
const STRIDE := .78
var root: Node3D
var bays := []
var lead := []
var selected := -1
var previous := -1
var seen := -1
var wide := false
var notice := ""
var held := -1

func start(v) -> Vector3:
	return v.east.tile(39,20)

# Even pitch spacing keeps all takeoffs in phase with Eastworks.
const STREETS := [0,5,13,22,30,37]
func street(n: int) -> int:
	return STREETS.bsearch(n,false)-1

func takeoff(n: int) -> int:
	return 2+6*street(n)

func axis(v,n: int,j: int) -> Vector3:
	return start(v)+X*(takeoff(n)+j)*3.4-Z*6.8*(n-STREETS[street(n)]+1)

func focus(v,s) -> Vector3:
	return axis(v,L.site(s),1)+Vector3(1.7,1.,0.)

func socket(v,g) -> Vector2:
	var s = g.state
	var p := axis(v,L.site(s),L.next_stage(s)+1)+U*STRIDE*(L.next_stage(s)+1)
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

func build_bay(v,map,n: int):
	var c = map.city
	var body = c.group(root,Vector3.ZERO)
	var bed = c.group(body,Vector3.ZERO)
	var shade: Color = PAINT[(n/4)%PAINT.size()]
	var gears := []
	for i in 2:
		var p := axis(v,n,0)+Z*3.4*(1-i)
		rail(map,bed,p,-Z)
		gears.append(map.wheel(body,p,34,c.COPPER if not i else c.BRASS))
		register(gears.back(),34,i==1)
	var p := axis(v,n,1)+X*1.7
	c.box(bed,p-U*1.22,Vector3(13.7,.53,5.32),shade)
	c.box(bed,p-U*.90,Vector3(13.74,.11,5.36),GOLD)
	c.box(bed,p-U*.69,Vector3(13.65,.31,5.29),INK)
	for sign in [-1,1]:
		c.box(bed,p-U*.46+Z*sign*2.51,Vector3(13.58,.15,.18),GOLD)
		for i in 15:
			var q: Vector3 = p+Z*sign*2.69+X*.87*(i-7)
			c.box(bed,q-U*1.16,Vector3(.12,.54,.12),GOLD)
	for j in 4:
		var seat := axis(v,n,j)
		if j==0:
			c.drum(bed,seat-U*.38,1.34,.31,shade,1.13,32)
			c.drum(bed,seat-U*.18,.36,.13,GOLD,-1,16)
			c.drum(bed,seat+U*.39,.15,1.32,INK,-1,16)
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
	bays.append({"body":body,"gears":gears,"stack":stack,"pairs":[]})

# Each size and metal has one draw. Keep the actual joint transforms
# authoritative even when the camera switches to the distant castings.
var groups := {}
var batched := false

func distant(v) -> bool:
	if not wide or v.close!=-13 or not v.inside: return false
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

func sync(v,map,s,angle: float):
	if not L.open(s):
		if root:
			root.queue_free()
			root = null
			bays.clear()
			lead.clear()
			groups.clear()
			batched = false
		return
	var at := L.site(s)
	if lead.size()<takeoff(at): extend(v,map,at)
	while bays.size()<=at: build_bay(v,map,bays.size())
	var c = map.city
	var other: float = c.mesh_phase(PI/2,angle,34,34)
	for i in lead.size(): lead[i].rotation.y = fmod(other if i%2==0 else angle,TAU)
	var ready := L.count(s)
	var active := L.active(s)
	var fraction := L.progress(s)
	for n in bays.size():
		var b: Dictionary = bays[n]
		b.gears[0].rotation.y = fmod(other,TAU)
		b.gears[1].rotation.y = fmod(angle,TAU)
		var phase := angle
		for j in 3:
			var id := 3*n+j
			var pct := clampf(ready+fraction-id,0.,1.)
			b.stack[j].visible = pct>.0001
			b.stack[j].scale.y = maxf(.0001,pct)
			if id>=ready+int(active): continue
			var k: int = s.fleet.line.parts[id] if id<ready else s.fleet.line.k
			var t: int = L.TEETH[k]
			if j==b.pairs.size():
				var rise := U*(j+1)*STRIDE
				var driver = map.wheel(b.body,axis(v,n,j)+rise,t,c.BRASS)
				var driven = map.wheel(b.body,axis(v,n,j+1)+rise,68-t,c.COPPER)
				register(driver,t,true)
				register(driven,68-t,false)
				b.pairs.append([driver,driven])
			b.pairs[j][0].rotation.y = fmod(phase,TAU)
			phase = c.mesh_phase(PI/2,phase,t,68-t)
			b.pairs[j][1].rotation.y = fmod(phase,TAU)
			if j==2: b.stack[j].rotation.y = fmod(phase,TAU)

	present(v,map)

func enter(v,g,overview := false):
	if not L.open(g.state): return
	selected = -1
	seen = L.count(g.state)
	previous = L.site(g.state)
	notice = ""
	wide = overview
	g.north.view_rail(g,-13)
	g.survey.arrive(g)

func tick(v,g):
	if not v.inside or v.close!=-13: return
	var s = g.state
	if L.count(s)!=seen:
		g.play_sound(g.FINISH if L.stage(s)==0 else g.LATCH,-8.)
		seen = L.count(s)
		selected = -1
		notice = ""
	if L.site(s)!=previous:
		previous = L.site(s)
		g.north.view_rail(g,-13)

func press(v,g,p: Vector2) -> bool:
	v.held = 91
	held = -1
	notice = ""
	if BACK.has_point(p): held = 3
	elif VIEW.has_point(p): held = 4
	elif not wide:
		for k in 3:
			if plate(k).has_point(p): held = k
	return true

func release(v,g,p: Vector2):
	var s = g.state
	var pick := held
	held = -1
	if pick==3 and BACK.has_point(p):
		v.wire.post.enter(g)
		return
	if pick==4 and VIEW.has_point(p):
		enter(v,g,not wide)
		return
	if wide or L.count(s)==L.SIZE*3 or L.next_stage(s)==3: return
	if L.queued(s):
		if pick==1 and plate(1).has_point(p) and L.cancel(s):
			g.play_sound(g.SEAT,-14.)
			g.save()
		return
	if pick in range(3):
		if not L.legal(s,pick):
			notice = "That pair cannot reach the required ratio"
			return
		selected = pick
		if plate(pick).has_point(p):
			g.play_sound(g.SEAT,-14.)
			return
	if selected<0 or p.distance_to(socket(v,g))>74.: return
	if (L.prepare(s,selected) if L.active(s) else L.fit(s,selected)):
		g.play_sound(g.LATCH,-9.)
		selected = -1
		g.save()
	else: notice = "Finish the other job first" if s.Post.busy(s) else "Need 65M brass"

func label_ratio(e: int) -> String:
	return ["7:10","1:1","10:7"][e+1]

func overlay(v,h) -> Array:
	var g = h.game
	var s = g.state
	var n := L.site(s)
	var j := L.stage(s)
	var done := L.count(s)==3*L.SIZE
	var live := L.active(s)
	var title := "Crown Line   •   %d / 42 beacons   •   %d seals"%[L.count(s)/3,L.stars(s)]
	var help := "Drag a gear pair onto the glowing socket"
	h.panel(89,126,151,47,h.INK,h.EDGE,12)
	h.label(89,157,"Sky Bells",17,h.WHITE,true,151)
	h.panel(1033,126,157,47,h.INK,h.EDGE,12)
	h.label(1033,157,"Close up" if wide else "Line   [V]",17,h.WHITE,true,157)
	if wide: return [title,"Surveying the Eastworks drive   •   V to return"]
	h.panel(282,110,716,83,h.INK,h.EDGE,17)
	h.label(282,143,"%02d   •   %s"%[n+1,g.survey.PLACE[n]],23,GOLD,true,716)
	h.label(282,173,"Crown Line restored" if done else "%s   •   Gallery seal %s   •   Beacon needs %s"%[L.PART[j],label_ratio(L.seal(n)),label_ratio(L.target(n))],17,h.WHITE,false,716)
	if done: return [title,"All 42 stations powered   •   +%d trade"%L.reward(s)]
	var aim := socket(v,g) if L.next_stage(s)<3 else Vector2.ZERO
	var p := L.progress(s)
	if live:
		var k: int = s.fleet.line.k
		var rpm: float = s.Honey.rpm(s)*s.Rime.ratio(s)*L.ratio(s,k)
		var turns := L.turns(s)*p
		help = "%.1f / %.1f turns   •   %.1f rpm   •   %.2f N·m at hive"%[turns,L.turns(s),rpm,L.load_at(s)]
		if rpm<=.001: help = "Drive stopped   •   Try Reduction"
		var y := 563 if j<2 else 630
		h.panel(302,y-9,676,18,h.INK,h.EDGE,9)
		h.draw_line(Vector2(323,y),Vector2(957,y),h.EDGE,8.,true)
		h.draw_line(Vector2(323,y),Vector2(323+634*p,y),MINT,8.,true)
		h.draw_circle(Vector2(323+634*p,y),8.,GOLD,true,-1.,true)
	if L.queued(s):
		h.panel(511,577,258,93,h.INK,h.GOLD,14)
		h.label(511,606,"Queued   •   "+L.NAMES[s.fleet.line.next],17,GOLD,true,258)
		h.label(511,641,"Tap to refund 65M",17,h.WHITE,false,258)
	elif L.next_stage(s)<3:
		var step := L.next_stage(s)
		if live: help = "Queue "+L.PART[step]+"   •   "+help
		var choice := held if held in range(3) else selected
		h.draw_circle(aim,52.,Color(MINT,.15))
		h.draw_circle(aim,52.,MINT,false,3.,true)
		h.draw_circle(aim,46.,GOLD,false,1.,true)
		if choice>=0 and L.legal(s,choice):
			help = ("Queue " if live else "Fit ")+L.PART[step]+"   •   %d and %d teeth   •   65M brass"%[L.TEETH[choice],68-L.TEETH[choice]]
			if held>=0:
				h.draw_line(h.mouse,aim,Color(GOLD,.8),3.,true)
				h.draw_circle(h.mouse,17.,GOLD,false,4.,true)
		for k in 3:
			var r := plate(k)
			var possible := L.legal(s,k)
			var e := L.next_power(s)+k-1
			var stamp := step==1 and e==L.seal(n)
			var skip := step<2 and absi(e-L.seal(n))>1-step
			var color: Color = GOLD if possible and (k==choice or stamp) else MINT if possible else h.FAINT
			h.panel(r.position.x,577,258,93,h.INK,color if possible else h.EDGE,14)
			h.label(r.position.x,606,"%d → %d   •   %s"%[L.TEETH[k],68-L.TEETH[k],L.NAMES[k]],17,color,true,258)
			h.label(r.position.x,641,("Seal   •   " if stamp else "No seal   •   " if skip else "Output   ")+label_ratio(e) if possible else "Out of range",17,h.WHITE if possible else h.FAINT,false,258)
	return [title,notice if notice else help]
