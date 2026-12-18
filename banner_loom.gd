extends RefCounted
const M = preload("res://banner.gd")
const B = preload("res://skybridge.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const GOLD := Color("ffc568")
const INK := Color("132640")
const JADE := Color("54ede1")
const EDGE := 1.45
const WIDTH := (B.SPAN-2.*EDGE)/7.
const TOP := 13.50
const BAND := .64
const DYES := [Color("167081"),Color("913354"),Color("364aa0"),Color("19674c"),Color("a94a30")]
var supports := {}
var feed: ShaderMaterial
var wide_count := 0
var cloth: MultiMeshInstance3D

func mast(map,b,n: int,k: int):
	if supports.has(n): return
	var c = map.city
	var node = c.group(b.node,X*(B.SPAN*k))
	# The lower carrier reaches y=10.47. Keep the extension narrow until
	# the spindle clears its cap, then step out into the loom bearings.
	c.drum(node,U*12.61,.074,4.8,GOLD,-1,12)
	c.drum(node,U*10.72,.19,.24,INK,.12,16)
	c.drum(node,U*13.60,.21,.18,GOLD,-1,16)
	c.drum(node,U*15.03,.24,.14,INK,-1,12)
	c.drum(node,U*15.25,.20,.30,GOLD,.035,12)
	map.Batch.bake_upright(node,c.metal)
	supports[n] = node

func build(map,b):
	var c = map.city
	var frame = c.group(b.node,Vector3.ZERO)
	var y: float = 14.+.67*(b.street%2)
	var wheels := []
	for k in 2:
		mast(map,b,b.ends[k],k)
		var r: float = B.RADII[b.drums[k]]
		var drum = c.group(b.node,X*(B.SPAN*k)+U*y)
		c.drum(drum,Vector3.ZERO,r-.025,.134,INK,-1,24)
		for sign in [-1.,1.]: c.drum(drum,U*.092*sign,r+.035,.05,GOLD,-1,24)
		c.drum(drum,U*.14,r*.85,.045,DYES[b.street],-1,24)
		c.box(drum,U*.1715+Z*r*.355,Vector3(.068,.018,.22*r),JADE)
		for p in 4:
			c.drum(drum,U*.1825+Z.rotated(U,p*PI*.5)*r*.64,.075,.04,GOLD if p else JADE,-1,8)
		map.Batch.bake_upright(drum,c.metal)
		wheels.append(drum)
		var x := EDGE-.07 if k==0 else B.SPAN-EDGE+.07
		c.box(frame,X*x+U*12.21,Vector3(.14,2.58,.14),GOLD)
		c.drum(frame,X*x+U*10.83,.135,.18,GOLD,-1,10)
		c.drum(frame,X*x+U*10.64,.028,.20,DYES[b.street],.135,10)
	for sign in [-1.,1.]:
		var normal: Vector3 = X*cos(b.angle)+Z*sign*sin(b.angle)
		var center: Vector3 = X*B.SPAN*.5+U*y+normal*(B.RADII[b.drums.x]+B.RADII[b.drums.y])*.5
		var belt = c.box(frame,center,Vector3(b.run,.052,.05),GOLD)
		belt.rotation.y = sign*(PI*.5-b.angle)
	c.box(frame,U*13.58+X*B.SPAN*.5,Vector3(B.SPAN-.36,.16,.14),INK)
	c.box(frame,U*13.67+X*B.SPAN*.5,Vector3(B.SPAN-.38,.03,.16),GOLD)
	map.Batch.bake_upright(frame,c.metal)
	b.loom = {"y":y,"wheels":wheels,"frame":frame,"rows":[],"shuttle":null}

func panel(c,node,style: int,lit: bool):
	var tint: Color = GOLD if lit else JADE
	c.box(node,Vector3.ZERO,Vector3(WIDTH,BAND,.06),DYES[style])
	for side in [-1.,1.]:
		c.box(node,X*side*.78+Z*.044,Vector3(.79,.054,.026),tint)
		c.box(node,X*side*.49+Z*.045,Vector3(.24,.24,.028),tint).rotation.z = PI*.25
	c.box(node,Z*.045,Vector3(.40,.40,.028),INK).rotation.z = PI*.25
	c.box(node,Z*.075,Vector3(.29,.29,.031),tint).rotation.z = PI*.25
	if lit: c.box(node,Z*.102,Vector3(.115,.115,.030),INK)

func row_y(j: int) -> float:
	return TOP-(j+.5)*BAND

func band(map,b,j: int,pattern: int) -> Node3D:
	var c = map.city
	var row = c.group(b.node,U*row_y(j)+X*B.SPAN*.5)
	if j%2: row.rotation.z = PI
	for k in 7:
		var p = c.group(row,X*WIDTH*(3-k if j%2 else k-3))
		panel(c,p,b.street,pattern&(1<<k)!=0)
	map.Batch.bake(row,false,c.metal)
	return row

func thread(map,b,j: int,pattern: int):
	var c = map.city
	var a: Dictionary = b.loom
	a.shuttle = c.group(b.node,Vector3.ZERO)
	var drop: float = a.y-row_y(j)
	var side := 1. if j%2 else -1.
	# Grip the outside of the return belt, with the needle below the rim.
	a.clamp = c.group(b.node,Vector3.ZERO)
	c.box(a.clamp,Z*side*.105,Vector3(.085,.08,.09),GOLD)
	c.box(a.clamp,Z*side*.043,Vector3(.112,.052,.045),INK)
	map.Batch.bake_upright(a.clamp,c.metal)
	c.box(a.shuttle,Z*side*.108-U*drop*.5,Vector3(.065,drop,.072),GOLD)
	c.box(a.shuttle,Z*side*.115-U*drop*.5,Vector3(.25,.29,.13),INK).rotation.z = PI*.25
	c.box(a.shuttle,Z*side*.115-U*drop*.5,Vector3(.16,.16,.16),GOLD).rotation.z = PI*.25
	c.drum(a.shuttle,Z*side*.095-U*drop,.145,.32,JADE,.08,10)
	map.Batch.bake_upright(a.shuttle,c.metal)
	a.needle = c.group(b.node,Vector3.ZERO)
	c.box(a.needle,Vector3.ZERO,Vector3(.058,.058,1.),GOLD)
	map.Batch.bake_upright(a.needle,c.metal)
	# Use the actual finished band for the moving pass. The local x axis
	# points along the pass on both the outward and return strokes.
	a.weaving = band(map,b,j,pattern)
	if not feed:
		feed = ShaderMaterial.new()
		feed.shader = preload("res://bridge_feed.gdshader")
		feed.set_shader_parameter("painted_batch",true)
	for child in a.weaving.get_children():
		if child is MeshInstance3D: child.material_override = feed

func update(d,map,b,s,i: int):
	if not b.has("loom"): build(map,b)
	var a: Dictionary = b.loom
	for k in 2: a.wheels[k].rotation.y = b.wheels[k].rotation.y
	var count := M.count(s)
	var rows := clampi(count-4*i,0,4)
	if a.rows.size()<rows and a.shuttle:
		for child in a.weaving.get_children():
			if child is MeshInstance3D: child.material_override = map.Batch.painted
		a.rows.append(a.weaving)
		a.erase("weaving")
		a.needle.queue_free()
		a.clamp.queue_free()
		a.shuttle.queue_free()
		a.shuttle = null
	while a.rows.size()<rows:
		var j: int = a.rows.size()
		a.rows.append(band(map,b,j,s.fleet.banner.rows[i*4+j]))
	if rows==4 or i!=count/4 or not M.active(s): return
	if not a.shuttle: thread(map,b,rows,s.fleet.banner.live.pattern)
	var u: float = (b.back if rows%2 else 0.)+M.progress(s)*b.run
	var p: Vector3 = d.path(b,u)
	a.shuttle.position = U*a.y+p
	a.clamp.position = a.shuttle.position
	# The upper loom shares its spindle with a lower drum. Retract the
	# vertical arm until it is outside the largest possible flange.
	var reach := smoothstep(1.22,EDGE,minf(p.x,B.SPAN-p.x))
	a.shuttle.visible = reach>.001
	a.shuttle.scale.y = maxf(.001,reach)
	var z := p.z+(.095 if rows%2 else -.095)
	a.needle.position = Vector3(p.x,row_y(rows),z*.5)
	a.needle.scale.z = absf(z)
	# Only extend across the cloth after clearing the loom's uprights.
	a.needle.visible = p.x>EDGE+.03 and p.x<B.SPAN-EDGE-.03
	feed.set_shader_parameter("feed",(p.x-B.SPAN*.5)*(-1. if rows%2 else 1.))

# A finished banner never changes its weave. Keep a single draw for all
# distant cloth and leave the moving shuttles and close stitches alone.
func overview(d,b,patterns: Array,i: int):
	var a: Dictionary = b.loom
	if not cloth:
		cloth = MultiMeshInstance3D.new()
		var fabric := ShaderMaterial.new()
		fabric.shader = preload("res://banner_distance.gdshader")
		cloth.material_override = fabric
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.use_custom_data = true
		batch.mesh = BoxMesh.new()
		batch.instance_count = B.LINKS
		batch.visible_instance_count = 0
		cloth.multimesh = batch
		d.root.add_child(cloth)
	var mesh := cloth.multimesh
	var center := X*B.SPAN*.5+U*(TOP-2.*BAND)
	var scale := Vector3(7.*WIDTH,4.*BAND,.06)
	mesh.set_instance_transform(i,b.node.transform*Transform3D(Basis.from_scale(scale),center))
	mesh.set_instance_color(i,DYES[b.street])
	var rows := Color()
	for j in 4: rows[j] = float(patterns[4*i+j])/127.
	mesh.set_instance_custom_data(i,rows)
	mesh.visible_instance_count = i+1
	for k in 2:
		var node = supports[b.ends[k]]
		if not node.has_meta("instanced"):
			d.collect(node,"mast",false)
			node.set_meta("instanced",true)
		d.collect(a.wheels[k],"loom-drum"+str(b.drums[k])+":"+str(b.street),true)
	d.collect(a.frame,"loom-frame"+str(b.drums)+":"+str(b.street),false)
