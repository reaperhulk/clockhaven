extends RefCounted
## Ten hinged bays share a lattice girder. The panels carry the roof
## cassettes flat until the return cable raises their telescoping posts.
const B = preload("res://skybridge.gd")
const COUNT := 10
const LAND := 1.11
const WIDTH := (B.SPAN-2.*LAND)/COUNT
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const INK := Color("11273d")
const GOLD := Color("ffc568")
const GLASS := [Color("68edde"),Color("ffb259"),Color("8acbff"),Color("ffa196"),Color("bcffc7")]
const STYLES := ["Glasshouse","Foundry","Observatory","Lantern hall","Winter garden"]
const HINGE := .225
const EDGE := .82
const RISE := [.86,1.08,.82,1.03,.88]
var stock := {}
var distant := {}
var feed: ShaderMaterial
const FEED = preload("res://bridge_feed.gdshader")
var moving := []
var current := -1

# Cross-section points across one leaf. Y is height over its post.
func profile(style: int) -> Array:
	match style:
		0: return [Vector2(.075,.40),Vector2(.80,.08)]
		1: return [Vector2(.075,.13),Vector2(.56,.63),Vector2(.80,.08)]
		2: return [Vector2(.075,.46),Vector2(.37,.40),Vector2(.64,.26),Vector2(.80,.08)]
		3: return [Vector2(.075,.58),Vector2(.44,.18),Vector2(.80,.23)]
		_: return [Vector2(.075,.10),Vector2(.51,.11),Vector2(.80,.40)]

func top(c,node,style: int,j: int,side: int,tint: Color,far := false):
	var points := profile(style)
	var lit: Color = GLASS[style]
	var half := WIDTH*.5
	for i in range(1,points.size()):
		var a: Vector2 = points[i-1]
		var b: Vector2 = points[i]
		var mid := (a+b)*.5
		var length := a.distance_to(b)
		var face = c.group(node,side*Z*(mid.x-HINGE)+U*mid.y)
		face.rotation.x = side*atan2(a.y-b.y,b.x-a.x)
		c.box(face,Vector3.ZERO,Vector3(WIDTH-.012,.07,length),tint)
		for x in ([1.] if far else [-1.,1.]):
			c.box(face,X*x*(half-.061)+U*.059,Vector3(.079,.05,length),GOLD)
		if style==2 and i==1:
			# A constellation of inset brass and enamel studs follows the vault.
			for k in [-2,-1,0,1,2]:
				var x: Vector3 = X*k*.328
				var size := .155 if k==0 else .108 if absi(k)==2 else .071
				var stud = c.box(face,x+U*.051,Vector3(size,.032,size),GOLD if k%2 else lit)
				stud.rotation.y = PI/4.
		if length<.39: continue
		c.box(face,U*.048,Vector3(WIDTH-.30,.026,length*.73),INK)
		var panes: int = 1 if far else [3,1,2,1,4][style]
		var step := (WIDTH-.38)/panes
		for k in panes:
			var p := X*step*(k-(panes-1)*.5)+U*.076
			c.box(face,p,Vector3(step-.064,.03,length*.55),lit if (k+j)%3 else GOLD)
	var rim: Vector2 = points.back()
	var prev: Vector2 = points[points.size()-2]
	var seat := lerpf(prev.y,rim.y,(.74-prev.x)/(rim.x-prev.x))
	for x in ([] if far else [-1.,1.]):
		c.drum(node,X*x*(half-.09)+Z*side*(.74-HINGE)+U*seat*.5,.055,seat,GOLD,-1,8)
	c.box(node,Z*side*(rim.x-HINGE)+U*rim.y,Vector3(WIDTH-.012,.09,.08),GOLD)
	var peak: Vector2 = points[0]
	c.box(node,Z*side*(.067-HINGE)+U*peak.y,Vector3(WIDTH-.012,.081,.128),GOLD)

func leaf(map,parent: Node3D,style: int,j: int,side: int,tint: Color) -> Dictionary:
	var c = map.city
	var hinge = c.group(parent,X*WIDTH*(j+.5)+Z*side*HINGE)
	var mid := Z*side*(EDGE-HINGE)*.5
	c.box(hinge,mid-U*.06,Vector3(WIDTH-.012,.12,EDGE-HINGE),tint)
	c.box(hinge,Z*side*(EDGE-HINGE)-U*.06,Vector3(WIDTH-.012,.11,.052),GOLD)
	map.Batch.bake(hinge,false,c.metal)
	var posts = c.group(hinge,Vector3.ZERO)
	for x in [-1.,1.]:
		var foot: Vector3 = X*x*(WIDTH*.5-.09)+Z*side*(.74-HINGE)
		c.drum(posts,foot+U*.5,.05,1.,GOLD,-1,8)
	map.Batch.bake_upright(posts,c.metal)
	var cap = c.group(hinge,Vector3.ZERO)
	top(c,cap,style,j,side,tint)
	map.Batch.bake(cap,false,c.metal)
	return {"hinge":hinge,"posts":posts,"cap":cap,"j":j,"side":side}

func girder(map,node: Node3D,style: int):
	var c = map.city
	var span := COUNT*WIDTH
	c.box(node,X*span*.5-U*.075,Vector3(span+.40,.15,.156),INK)
	c.box(node,X*span*.5+U*.016,Vector3(span,.032,HINGE*2.),GOLD)
	var last := Vector3.ZERO
	for j in COUNT+1:
		var t := float(j)/COUNT
		var depth := .41+1.21*pow(absf(2.*t-1.),2.)
		var p := X*WIDTH*j
		c.box(node,p-U*(depth+.15)*.5,Vector3(.072,depth-.15,.072),GOLD)
		var low := p-U*depth
		if j>0:
			var span_bar = c.box(node,(last+low)*.5,Vector3(low.distance_to(last),.104,.122),INK)
			span_bar.rotation.z = atan2(low.y-last.y,WIDTH)
		last = low
		c.drum(node,low-U*.12,.095,.14,GLASS[style],.025,8)
	map.Batch.bake_upright(node,c.metal)

# The lantern starts on the winding drum, a metre before the first
# hinge. Each cam moves only as the lantern traverses its own bay.
static func stroke(drums: Vector2i,distance: float,stage: int) -> float:
	# Unequal drums place each tangent point slightly off the axle.
	var slope: float = (B.RADII[drums.x]-B.RADII[drums.y])/B.SPAN
	var start: float = B.RADII[drums[stage]]*slope
	return distance*sqrt(1.-slope*slope)+(start if stage==0 else -start)

static func locked(distance: float,stage: int) -> int:
	return clampi(floori((distance-LAND-(.94 if stage==0 else 0.))/WIDTH),0,COUNT)

func pose(parts: Array,style: int,stage: int,distance: float):
	for part in parts:
		var edge: float = distance-LAND-WIDTH*part.j
		var turn := smoothstep(WIDTH*.64,WIDTH+.94,edge) if stage==0 else 1.
		part.hinge.visible = stage>0 or edge>0.
		var cut: bool = stage==0 and edge>0. and edge<WIDTH
		if cut or part.get("cut",false):
			if not feed:
				feed = ShaderMaterial.new()
				feed.shader = FEED
				feed.set_shader_parameter("painted_batch",true)
			if cut: feed.set_shader_parameter("feed",edge-WIDTH*.5)
			for piece in [part.hinge,part.cap,part.posts]:
				for child in piece.get_children():
					if child is MeshInstance3D: child.material_override = feed if cut else preload("res://batch.gd").painted
			part.cut = cut
		var lift := smoothstep(0.,WIDTH,distance-LAND-WIDTH*(COUNT-1-part.j)) if stage==1 else float(stage==2)
		part.hinge.rotation.x = part.side*PI*.5*(1.-turn)
		var rise: float = .045+RISE[style]*lift
		part.posts.scale.y = rise
		part.cap.position.y = rise

func panels(map,node,style: int,tint: Color) -> Array:
	var parts := []
	for j in COUNT:
		for side in [-1,1]:
			parts.append(leaf(map,node,style,j,side,tint))
	return parts

# In overview a post is narrower than one pixel. Keep the skylights
# and silhouettes, and use one square strut per bay on each side.
func far_roof(map,style: int,tint: Color) -> Mesh:
	var c = map.city
	var node := Node3D.new()
	var rise: float = .045+RISE[style]
	c.box(node,X*WIDTH*5.-U*.06,Vector3(WIDTH*COUNT,.12,1.64),tint)
	for j in COUNT:
		for side in [-1,1]:
			var base = c.group(node,X*WIDTH*(j+.5)+Z*side*HINGE)
			c.box(base,Z*side*(.74-HINGE)+U*rise*.5,Vector3(.11,rise+.10,.11),GOLD)
			var cap = c.group(base,U*rise)
			top(c,cap,style,j,side,tint,true)
	map.Batch.bake_upright(node,c.metal)
	var mesh: Mesh = node.get_child(0).mesh
	node.free()
	return mesh

func build(map,node,style: int,tint: Color) -> Array:
	var frame = map.city.group(node,X*LAND+U*6.665)
	var complete = map.city.group(node,frame.position)
	if not stock.has(style):
		girder(map,frame,style)
		var parts := panels(map,complete,style,tint)
		pose(parts,style,2,1.)
		map.Batch.bake_upright(complete,map.city.metal)
		stock[style] = [frame,complete]
		distant[style] = far_roof(map,style,tint)
	else:
		for sub in 2:
			var holder = [frame,complete][sub]
			for mesh in stock[style][sub].get_children():
				var part = mesh.duplicate()
				part.visible = true
				holder.add_child(part)
	return [frame,complete]

func update(map,b: Dictionary,index: int,stage: int,distance: float,tint: Color):
	b.roof.visible = stage==2
	if stage==2:
		if current==index:
			for part in moving:
				part.hinge.visible = false
				part.hinge.queue_free()
			moving.clear()
			current = -1
		return
	if current!=index:
		moving = panels(map,b.node,b.street,tint)
		for part in moving: part.hinge.position += b.deck.position
		current = index
	pose(moving,b.street,stage,distance)
