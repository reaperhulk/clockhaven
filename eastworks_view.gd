extends RefCounted
const Metal = preload("res://metalwork.gd")
const E = preload("res://eastworks.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const GOLD := Color("ffbd52")
const DARK := Color("112645")
const MINT := Color("71ffee")
const PAINT := [Color("147779"),Color("a34128"),Color("535494"),Color("2d6592"),Color("995133")]
const NAMES := ["Silk","Garden","Frost","Gale","Salt","Ember","Opal","Crown"]
const VIEW := Rect2(53,608,153,53)
const UNDO := Rect2(1075,608,150,53)
const ENTRY := Rect2(920,625,200,49)
var root: Node3D
var bays := []
var wheels := []
# Maintain insertion order for the route and two independent rotation
# lists for its alternating 34-tooth wheels.
var even_wheels: Array[Node3D] = []
var odd_wheels: Array[Node3D] = []
var previous := -1
var from := -1
var sound := -1
var drag_bay := -1
var proposal := []
var clutch := -1
var selected := -1
var estimate_key := []
var estimate_until := 0
var speeds := Vector2.ZERO

# Continue north from the exposed Sunline spur. Fold every eight streets
# back on the next terrace, leaving a two-pitch alley for the return.
static func lattice(n: int,i: int) -> Vector2i:
	var row := n/8
	var x := (n%8)*7+i%7
	return Vector2i(x if row%2==0 else 55-x,i/7-2-7*(row+1))

static func pos(p: Vector2i) -> Vector3:
	return Vector3(p.x,0,p.y)*3.4

func tile(n: int,i: int) -> Vector3:
	return pos(lattice(n,i))

func at(g,i: int) -> Vector2:
	return g.screen_point(root.to_global(tile(E.index(g.state),i)))

func wheel(map,p: Vector2i):
	var odd := (p.x+p.y)&1
	var node = map.wheel(root,pos(p),34,map.city.BRASS if odd else map.city.COPPER)
	wheels.append([node,odd])
	(odd_wheels if odd else even_wheels).append(node)

# Fold each roof panel between two brass seams. The seams share edges
# with the enamel so no separate trim can flicker through the slopes.
func roof(tone: Color,sides: int) -> ArrayMesh:
	var m = Metal.new(true)
	m.shell([[1.04,0.],[1.25,.04,GOLD],[1.25,.11,DARK],[1.17,.16,GOLD]],sides)
	for i in sides:
		var a := m.radial(TAU*i/sides,1.)
		var b := m.radial(TAU*(i+1)/sides,1.)
		var edge := a*1.17+U*.16
		var crown := a*.37+U*.74
		for f in [.075,.925,1.]:
			var dir := a.lerp(b,f)
			var next_edge := dir*1.17+U*.16
			var next_crown := dir*.37+U*.74
			m.quad(edge,crown,next_crown,next_edge,tone if f==.925 else GOLD)
			edge = next_edge
			crown = next_crown
	return m.bake()

# A turned socket plate sits beneath the 34-tooth wheel. One casting
# is reused across the jig and baked into its single retracting mesh.
func socket_plate() -> ArrayMesh:
	var m = Metal.new(true)
	m.shell([[1.46,-1.07],[1.4,-1.01,Color("ac6d34")],[1.34,-1.01,GOLD],
		[1.27,-1.055,DARK],[.83,-1.055,Color("193651")],[.76,-1.01,Color("bd8547")],
		[.71,-1.01,GOLD]],24)
	for j in 12:
		m.bar(TAU*j/12,1.01 if j%3==0 else 1.14,1.26,.075,-1.04,.03,
			MINT if j%3==0 else Color("bf9760"))
	return m.bake()

func tower(map,p: Vector3,n: int,j: int):
	var c = map.city
	var body = c.group(root,p+U*.21)
	var tone: Color = PAINT[(n+j)%5]
	var sides := 8 if j==0 else 12
	c.drum(body,U*.22,.36,.44,GOLD)
	c.drum(body,U*.51,1.11,.14,DARK,-1,sides)
	c.drum(body,U*.62,1.15,.08,GOLD,-1,sides)
	var levels := E.floors(n,j)
	for k in levels:
		var y := .66+k*.84
		c.drum(body,U*(y+.36),.94,.72,tone,-1,sides)
		c.drum(body,U*(y+.78),1.04,.12,GOLD,-1,sides)
		for a in sides:
			var beta := TAU*(a+.5)/sides
			var lamp = c.box(body,Z.rotated(U,beta)*.937+U*(y+.36),Vector3(.23,.44,.09),MINT if k%2 else GOLD)
			lamp.rotation.y = beta
	var top := .66+levels*.84
	c.mount_casting(body,roof(tone,sides)).position = U*top
	c.drum(body,U*(top+.79),.41,.1,GOLD,-1,sides)
	c.drum(body,U*(top+1.08),.33,.48,DARK,.04,sides)
	c.drum(body,U*(top+1.39),.084,.14,GOLD,-1,8)
	map.Batch.bake_upright(body,c.metal)
	return body

func scaffold(map,n: int,middle: Vector3,shade: Color):
	var c = map.city
	var frame = c.group(root,Vector3.ZERO)
	# Vaulted foundations. A central bridge carries the end gears.
	c.box(frame,middle-U*1.98,Vector3(23.8,1.42,3.1),DARK)
	c.box(frame,middle-U*1.245,Vector3(23.8,.05,3.1),shade)
	for f in [-1,1]:
		var bay: Vector3 = middle+Z*f*1.53
		c.box(frame,bay-U*1.14,Vector3(23.8,.14,.12),GOLD)
		for k in [-1,1]:
			var p: Vector3 = middle+Z*f*4.12+X*k*7.31
			c.drum(frame,p-U*2.82,2.42,3.1,DARK,2.8,16)
			c.drum(frame,p-U*1.245,2.8,.05,GOLD,-1,16)
			c.drum(frame,p-U*1.19,2.69,.06,shade,-1,16)
			var pin: Vector3 = p+X*k*2.03
			c.drum(frame,pin-U*1.08,.41,.16,DARK,-1,8)
			c.drum(frame,pin-U*.96,.28,.08,GOLD,-1,8)
			c.drum(frame,pin-U*.87,.15,.1,MINT,-1,8)
			c.drum(frame,p-U*4.34,2.53,.12,GOLD,-1,16)
		var end: Vector3 = middle+Z*f*6.8
		var r := 2.08+.18*((n+int(f)+2)%5)
		c.drum(frame,end-U*2.055,r,1.59,DARK,-1,32)
		c.drum(frame,end-U*1.23,r,.06,shade,-1,32)
		c.drum(frame,end-U*2.76,r+.06,.16,GOLD,-1,32)
		for k in range(-2,3):
			var edge: Vector3 = end+X*k*3.4
			if k==0: continue
			c.drum(frame,edge-U*2.185,1.62,1.79,DARK,1.76,16)
			c.drum(frame,edge-U*1.247,1.76,.086,shade,-1,16)
			c.drum(frame,edge-U*2.99,1.72,.16,GOLD,-1,16)
			for j in range(-2,3):
				var a := .42*j
				var tip: Vector3 = edge+Vector3(sin(a),0.,f*cos(a))*1.59
				c.drum(frame,tip-U*.91,.052,.6,GOLD,-1,8)
				c.drum(frame,tip-U*.58,.085,.14,MINT,-1,8)
	c.box(frame,middle-U*2.45,Vector3(17.2,2.29,13.62),DARK)
	c.box(frame,middle-U*1.272,Vector3(17.2,.09,13.62),shade.darkened(.32))
	for k in range(-2,3):
		for j in range(-2,3):
			var seat := middle+X*k*3.4+Z*j*3.4
			for dir in [X,Z]:
				if (dir==Z and j==2) or (dir==X and k==2): continue
				c.box(frame,seat+dir*1.7-U*1.13,Vector3(.095,.078,.095)+dir*.86,GOLD)
	var goals := E.targets(n)
	var plate := socket_plate()
	for i in 35:
		var p := tile(n,i)
		if E.blocked(n,i):
			if i%7 in [0,6]: continue
			c.drum(frame,p-U*.79,1.31,.86,DARK,-1,8)
			c.drum(frame,p-U*.32,1.34,.08,GOLD,-1,8)
			c.drum(frame,p-U*.15,1.21,.27,shade,.84,8)
			for f in [-1,1]:
				c.box(frame,p+U*.02,Vector3(1.2,.06,.15),GOLD).rotation.y = PI*.25*f
			continue
		c.mount_casting(frame,plate).position = p
		c.drum(frame,p-U*1.145,1.46,.15,DARK,-1,24)
		c.drum(frame,p-U*1.027,.73,.086,GOLD if i in goals else shade,-1,20)
		c.drum(frame,p-U*.55,.26,.86,GOLD,-1,12)
		c.drum(frame,p-U*.29,.42,.12,DARK,-1,12)
		c.drum(frame,p-U*.86,.53,.21,DARK,-1,16)
		c.drum(frame,p-U*.74,.51,.045,GOLD,-1,16)


	map.Batch.bake_upright(frame,c.metal)
	return frame

const BED := -4.45
const STONE := Color("122539")
const BRONZE := Color("b27238")

# Sweep the street from west to east. Each shaft needs a clear bearing
# below it. A tower spreads its load across a wider section of masonry.
func bearings(n: int,path: Array) -> PackedVector3Array:
	var zones := PackedVector3Array()
	var goals := E.targets(n)
	var center := tile(n,17)
	for i in path:
		var p := tile(n,i)-center
		p.y = 4.7 if i in goals else 3.55
		zones.append(p)
	return zones

func bank(zones: PackedVector3Array,x: float,f: int) -> float:
	var width := 3.55
	for p in zones:
		var r := p.y
		var dx := absf(x-p.x)
		# Continue each arc along its tangent for a smooth shoulder.
		var rise := sqrt(r*r-dx*dx) if dx<.8*r else (r-.8*dx)/.6
		width = maxf(width,p.z*f+rise)
	return minf(width,minf(11.65,3.55+1.65*(11.9-absf(x))))

func foundation(c,frame,n: int,path: Array,shade: Color):
	var m := Metal.new(true)
	var origin := tile(n,17)+U*BED
	var zones := bearings(n,path)
	var last := []
	var slate := Color(shade.lerp(STONE,.47).lerp(PAINT[(n*3+1)%5],.19),.21)
	var fields := [STONE,BRONZE,STONE,shade,BRONZE,GOLD,DARK,BRONZE,slate,
		BRONZE,DARK,GOLD,BRONZE,shade,STONE,BRONZE,STONE]
	for j in 15:
		var x := (j-7)*1.7
		var p := origin+X*x
		var section := []
		for f in [-1,1]:
			var z: Vector3 = Z*f
			var edge := p+z*bank(zones,x,f)
			var rim := [edge-z*1.04-U*3.36,edge-z*.41-U*2.64,edge-z*.41-U*2.41,
				edge-z*.41-U*.64,edge-U*.38,edge-U*.15,edge-z*.24,edge-z*.68,edge-z*.8]
			if f==1: rim.reverse()
			section.append_array(rim)
		if last:
			for k in fields.size():
				m.quad(last[k],section[k],section[k+1],last[k+1],fields[k])
			for k in [2,14]:
				var a: Vector3 = last[k]
				var b: Vector3 = section[k]
				var out := (b-a).cross(U).normalized()*.035
				var delta: Vector3 = section[k+1]-b
				if k==2: out = -out
				var glass := Color("ffd586") if (n+j)%3 else MINT
				m.quad(a.lerp(b,.29)+out+delta*.28,a.lerp(b,.71)+out+delta*.28,
					a.lerp(b,.71)+out+delta*.73,a.lerp(b,.29)+out+delta*.73,glass)
		if j==0 or j==14:
			for k in 6:
				var a: Vector3 = section[k]
				var b: Vector3 = section[k+1]
				var d: Vector3 = section[-1-k]
				var e: Vector3 = section[-2-k]
				if j==14: m.quad(a,d,e,b,fields[k])
				else: m.quad(a,b,e,d,fields[k])
		last = section
	for i in path:
		var seat := tile(n,i)+U*(BED+.045)
		for j in 10:
			var a := m.radial(TAU*j/10,1.)
			var b := m.radial(TAU*(j+1)/10,1.)
			m.quad(seat+a,seat+b,seat+b*1.37,seat+a*1.37,BRONZE)
			m.quad(seat+a*1.37,seat+b*1.37,seat+b*1.48-U*.045,seat+a*1.48-U*.045,DARK)
	m.attach(frame,c.metal)
	if n<8: return
	# Link facing hoists on consecutive terraces under the future pump bed.
	var previous := n/8*8-1-n%8
	var a := tile(previous,E.targets(previous)[0])
	var b := tile(n,E.targets(n)[1])
	var span = c.group(frame,(a+b)*.5+U*(BED-.44))
	span.rotation.y = atan2(a.x-b.x,a.z-b.z)
	var length := a.distance_to(b)
	c.box(span,-U*.75,Vector3(3.4,1.5,length),STONE)
	c.box(span,U*.045,Vector3(2.98,.09,length),shade)
	for f in [-1,1]:
		c.box(span,X*f*1.5+U*.12,Vector3(.24,.24,length),GOLD)
		c.box(span,X*f*.98+U*.1,Vector3(.17,.05,length),MINT)

# Machined beams replace the temporary drilling jig. Leave a half span at
# either end for the next street or turn. Each edge is cast only once.
func truss(map,n: int,path: Array,building: bool):
	var c = map.city
	var frame = c.group(root,Vector3.ZERO)
	var shade: Color = PAINT[n/8]
	if not building: foundation(c,frame,n,path,shade)
	for i in path:
		var p := tile(n,i)
		var depth := 1.4+float((i+n)%3)*.47
		c.drum(frame,p-U*.58,.31,.92,GOLD,-1,12)
		c.drum(frame,p-U*.91,.56,.24,DARK,-1,16)
		c.drum(frame,p-U*1.09,1.31,.14,GOLD,-1,16)
		c.drum(frame,p-U*(1.16+depth*.5),.74,depth,shade,1.29,16)
		c.drum(frame,p-U*(1.24+depth),.82,.16,GOLD,-1,16)
		var foot := -BED-1.32-depth
		c.drum(frame,p+U*(BED+foot*.5),1.05,foot,DARK,.71,12)
		for j in path:
			if i>=j or not E.adjacent(i,j): continue
			var dir := (tile(n,j)-p).normalized()
			strut(c,frame,p,dir,3.4)
		if i==E.SOURCE or i==E.EXIT:
			var dir := X if n/8%2==0 else -X
			if i==E.SOURCE: dir = Z if n%8==0 else -dir
			elif n%8==7: dir = -Z
			if i!=E.EXIT or n+1<E.SIZE: strut(c,frame,p,dir,1.7)
	map.Batch.bake_upright(frame,c.metal)
	if building:
		var bed = c.group(frame,Vector3.ZERO)
		foundation(c,bed,n,path,shade)
		map.Batch.bake_upright(bed,c.metal)
		bed.visible = false
		bays[n].bed = bed
	return frame

func strut(c,frame,p: Vector3,dir: Vector3,length: float):
	var centre := p+dir*(length*.5)-U*1.55
	var side := dir.cross(U)
	var span := dir.abs()*length
	c.box(frame,centre,span+Vector3(0.,.61,0.)+side.abs()*1.09,DARK)
	for f in [-1,1]:
		c.box(frame,centre+side*f*.48+U*.34,span+Vector3(0.,.07,0.)+side.abs()*.11,GOLD)

func add_bay(map,n: int,done: bool):
	var c = map.city
	var frame = c.group(root,Vector3.ZERO)
	var middle := tile(n,17)
	var shade: Color = PAINT[n/8]
	var towers := {}
	if n%8==0:
		for step in range(1,7):
			var p := lattice(n,E.SOURCE)+Vector2i(0,step)
			wheel(map,p)
			var seat := pos(p)
			c.drum(frame,seat-U*.5975,.32,.955,GOLD)
			c.box(frame,seat-U*1.31,Vector3(1.7,.48,3.4),DARK)
			for f in [-1,1]:
				c.box(frame,seat-U*1.06+X*f*.76,Vector3(.1,.11,3.4),GOLD)
		map.Batch.bake_upright(frame,c.metal)
	else: frame.queue_free()
	var goals := E.targets(n)
	for j in 3: towers[goals[j]] = tower(map,tile(n,goals[j]),n,j)
	var deck = null if done else scaffold(map,n,middle,shade)
	var ballast = c.group(root,tile(n,E.cache(n))+U*.215)
	c.drum(ballast,U*.46,.58,.92,DARK,-1,12)
	for k in 3: c.drum(ballast,U*(.16+.3*k),.63,.15,GOLD,-1,12)
	c.drum(ballast,U*.96,.54,.08,MINT,-1,12)
	map.Batch.bake_upright(ballast,c.metal)
	bays.append({"deck":deck,"truss":null,"bed":null,"towers":towers,"ballast":ballast,"installed":0})

func sync(v,map,s,angle: float):
	if not E.open(s):
		if root:
			root.queue_free()
			root = null
			wheels.clear()
			even_wheels.clear()
			odd_wheels.clear()
			distant.clear()
			grouped = -1
			bays.clear()
			previous = -1
		return
	if not root: root = map.city.group(v.root,Vector3.ZERO)
	var current := E.index(s)
	var first := maxi(0,bays.size()-1)
	while bays.size()<=current: add_bay(map,bays.size(),bays.size()<E.count(s))
	for n in range(first,current+1):
		var b: Dictionary = bays[n]
		var path: Array = s.fleet.east.routes[n] if n<E.count(s) else E.path(s)
		if not b.truss and E.EXIT in path:
			b.truss = truss(map,n,path,b.deck!=null)
		if b.deck and b.truss:
			if n<E.count(s):
				# The final tick can be crossed by offline travel. Seat the
				# casting exactly before merging the two rigid meshes.
				b.bed.transform = Transform3D.IDENTITY
				b.bed.visible = true
				map.Batch.bake_upright(b.truss,map.city.metal)
				b.bed = null
				b.deck.queue_free()
				b.deck = null
			elif s.fleet.east.queue[0]==E.EXIT:
				var travel := E.progress(s)
				var spread := smoothstep(0.,.48,travel)
				var pivot := tile(n,E.SOURCE)
				b.bed.visible = spread>.001
				b.bed.scale = Vector3(maxf(.001,spread),1.,maxf(.001,spread))
				b.bed.position = pivot*(Vector3.ONE-b.bed.scale)
				var drop := smoothstep(.45,1.,travel)
				# Retract into the permanent bearing below the exit. The centre
				# of the jig can be open sky between diverging gear paths.
				var fold := smoothstep(.18,1.,drop)
				var anchor := tile(n,E.EXIT)-U*1.96
				var size := Vector3(1.-.999*fold,1.-.999*drop,1.-.999*fold)
				b.deck.position = anchor*(Vector3.ONE-size)
				b.deck.scale = size
		while b.installed>path.size():
			var removed: Array = wheels.pop_back()
			(odd_wheels if removed[1] else even_wheels).pop_back()
			removed[0].queue_free()
			b.installed -= 1
		while b.installed<path.size():
			wheel(map,lattice(n,path[b.installed]))
			b.installed += 1
		for i in b.towers:
			var t := 1. if i in path else 0.
			if n==current and E.active(s):
				var queue: Array = s.fleet.east.queue
				if i in queue: t = E.progress(s) if i==queue[0] else E.second_height(s)
			b.towers[i].visible = t>.001
			b.towers[i].scale.y = maxf(.001,t)
		b.ballast.visible = E.cache(n) in path
		if b.ballast.visible:
			var height := 0.
			if E.caught(s,n): height = s.fleet.east.catches[n]
			elif n in s.fleet.east.weights:
				height = 1. if n<E.count(s) else E.progress(s) if s.fleet.east.queue[0]==E.EXIT else 0.
			b.ballast.scale.y = 1.-.92*height
	# Every right angle adds an integer number of teeth. All driven
	# wheels therefore use just two phases regardless of branch order.
	pose(map,v.inside and (v.close in [-4,-6,-7,-10,-11] or (v.close==-13 and v.line.distant(v))) and current>=4,angle)

# At the full five-terrace view a tooth is under one pixel wide. Retain
# all 34 caps and the enamel index. Skip hidden walls and bevels.
func far_wheel(c,odd: int,teeth := 34,parent: Node3D = root):
	var m := preload("res://metalwork.gd").new(true)
	var tint: Color = c.BRASS if odd else c.COPPER
	var pitch := .05*teeth
	var base := 1.734/teeth
	var tip := .918/teeth
	m.ring(pitch-.41,pitch-.11,.013,.1,tint,teeth)
	for i in teeth:
		var a := TAU*i/teeth
		m.quad(m.radial(a-base,pitch-.12)+U*.064,m.radial(a+base,pitch-.12)+U*.064,
			m.radial(a+tip,pitch+.09)+U*.064,m.radial(a-tip,pitch+.09)+U*.064,tint)
	for i in 8:
		var a := TAU*i/8.
		m.quad(m.radial(a-.21,.32)+U*.06,m.radial(a+.21,.32)+U*.06,
			m.radial(a+.073,pitch-.38)+U*.06,m.radial(a-.073,pitch-.38)+U*.06,GOLD if i else MINT)
	m.disk(.43,0.,.22,GOLD,10,true)
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.mesh = m.bake()
	var part := MultiMeshInstance3D.new()
	part.multimesh = mesh
	part.material_override = c.metal
	parent.add_child(part)
	return part

var distant := []
var grouped := -1

func submit_wheels(mesh: MultiMesh,nodes: Array[Node3D],angle: float):
	var axis := Basis(U,angle)
	for i in nodes.size():
		mesh.set_instance_transform(i,Transform3D(axis,nodes[i].position))

func pose(map,wide: bool,angle: float):
	var opposite := fmod(map.city.mesh_phase(PI,angle,34,34),TAU)
	if not wide:
		if grouped>=0:
			for part in distant: part.visible = false
			for item in wheels: item[0].visible = true
			grouped = -1
		var a := U*angle
		var b := U*opposite
		for node in even_wheels: node.rotation = a
		for node in odd_wheels: node.rotation = b
		return
	# The Crown Line checks the exit joint while its mesh is batched.
	if wheels: wheels.back()[0].rotation.y = opposite if wheels.back()[1] else angle
	if distant.is_empty(): distant = [far_wheel(map.city,0),far_wheel(map.city,1)]
	if grouped!=wheels.size():
		for item in wheels: item[0].visible = false
		for k in 2:
			distant[k].multimesh.instance_count = odd_wheels.size() if k else even_wheels.size()
			distant[k].visible = true
		grouped = wheels.size()
	submit_wheels(distant[0].multimesh,even_wheels,angle)
	submit_wheels(distant[1].multimesh,odd_wheels,opposite)

func view(g,wide := false):
	var v = g.north.sunline
	if not E.open(g.state): return
	previous = E.index(g.state)
	g.north.view_rail(g,-4 if wide else -3)
	g.survey.arrive(g)
	v.note = ""

func tick(v,g):
	if not v.inside or v.close not in [-3,-4]:
		sound = -1
		return
	var s = g.state
	if previous!=E.index(s) and v.close==-3:
		previous = E.index(s)
		g.north.view_rail(g,-3)
	if sound>=0 and sound<E.reward(s): g.play_sound(g.LATCH,-8.)
	sound = E.reward(s)

# At full height a spire projects above the gear plane. Track the
# eaves as the lift rises so its progress arc clears the roof.
func lift_center(g,n: int,i: int) -> Vector2:
	var j := E.targets(n).find(i)
	var roof_y := 1.03+E.floors(n,j)*.84
	return g.screen_point(bays[n].towers[i].to_global(U*roof_y))

func hit(g,p: Vector2) -> int:
	if E.active(g.state) and g.state.fleet.east.queue[0]==E.EXIT:
		if lift_center(g,E.index(g.state),E.EXIT).distance_to(p)<43.: return E.EXIT
	for i in 35:
		if at(g,i).distance_to(p)<47.: return i
	return -1

func sweep(v,g,p: Vector2):
	if drag_bay!=E.count(g.state): return
	var i := hit(g,p)
	if i<0: return
	var s = g.state
	if i!=clutch: clutch = -1
	if i in E.path(s):
		from = i
		return
	if from>=0 and not E.adjacent(from,i):
		# Sparse motion events can cross several sockets in one frame.
		# Only fill straight segments. A corner still requires a waypoint.
		if from/7!=i/7 and from%7!=i%7: return
		var step := signi(i-from)*(1 if from/7==i/7 else 7)
		for j in range(from+step,i,step):
			if j not in E.path(s) and not E.fit(s,j):
				v.note = "Route around the capped shafts" if E.blocked(drag_bay,j) else "Check the next socket and gear cost"
				return
			from = j
	if E.fit(s,i):
		from = i
		v.note = ""
		g.play_sound(g.SEAT,-10.)
	elif i==E.EXIT: v.note = "Connect both towers and finish the first lift before the bridge"
	elif E.blocked(E.index(s),i): v.note = "Route around the capped shafts"
	elif s.brass<E.COST: v.note = "Need 65M brass per gear"
	else: v.note = "Extend from a turning gear, one socket at a time"

func press(v,g,p: Vector2):
	from = -1
	proposal = []
	clutch = -1
	drag_bay = E.count(g.state)
	if v.close==-4 or VIEW.has_point(p): v.held = 21
	elif UNDO.has_point(p): v.held = 22
	elif E.planning(g.state) and PLAN.has_point(p):
		v.held = 28
		selected = -1
		if drag_bay==E.SIZE-1:
			if not E.west_ready(g.state):
				for j in g.state.Falls.available(0):
					if pump_row(j).has_point(p): selected = j
		elif E.planned(g.state)<0:
			for target in E.targets(drag_bay+1).slice(0,2):
				if pin(target).distance_to(p)<22.: selected = target
	elif E.can_arm(g.state) and hit(g,p)==E.cache(drag_bay): v.held = 27
	elif E.can_balance(g.state) and hit(g,p)==E.cache(drag_bay): v.held = 24
	elif E.recoverable(g.state) and hit(g,p)==E.EXIT: v.held = 25
	else:
		var i := hit(g,p)
		if i>=0: proposal = E.branch(g.state,i)
		if proposal:
			v.held = 26
		else:
			v.held = 20
			if i>=0 and i==E.second(g.state): clutch = i
			sweep(v,g,p)
	return true

func release(v,g,k: int,p: Vector2):
	if k==26 and drag_bay==E.count(g.state) and proposal:
		var target := hit(g,p)
		if target==proposal[0] or (target==proposal.back() and proposal.size()==2):
			if E.build(g.state,proposal):
				v.note = ""
				g.play_sound(g.SEAT,-8.)
			elif g.state.brass<E.COST*(proposal.size()-1): v.note = "Need %dM brass for this branch"%(65*(proposal.size()-1))
			elif proposal.back()==E.EXIT: v.note = ""
			else: v.note = "Finish the current job first"
		proposal = []
	elif k==21: view(g,v.close==-3)
	elif k==28 and drag_bay==E.count(g.state) and selected>=0 and pin(E.SOURCE).distance_to(p)<23.:
		var fitted := E.stage_west(g.state,selected) if drag_bay==E.SIZE-1 else E.book(g.state,selected)
		if fitted:
			v.note = ""
			g.play_sound(g.SEAT,-8.)
	elif k==22 and drag_bay==E.count(g.state) and UNDO.has_point(p):
		v.note = ""
		if not E.undo(g.state): v.note = "A seated lift locks the gears leading to it"
	elif k==20 and E.count(g.state)==drag_bay:
		if clutch>=0 and clutch==hit(g,p) and clutch==E.second(g.state) and E.toggle(g.state):
			g.play_sound(g.LATCH,-7.)
		else: sweep(v,g,p)
	elif k==24 and hit(g,p)==E.EXIT and E.count(g.state)==drag_bay and E.balance(g.state):
		v.note = ""
		g.play_sound(g.LATCH,-6.)
	elif k==25 and E.count(g.state)==drag_bay and hit(g,p)==E.cache(drag_bay) and E.catch_weight(g.state):
		v.note = ""
		g.play_sound(g.LATCH,-6.)
	elif k==27 and E.count(g.state)==drag_bay and hit(g,p)==E.cache(drag_bay) and E.toggle_brake(g.state):
		v.note = ""
		g.play_sound(g.LATCH,-6.)
	elif k==23 and ENTRY.has_point(p): view(g)
	g.save()

func landmark(n: int,i: int) -> String:
	if i==E.EXIT: return "Bridge"
	if i==E.cache(n): return "+15"
	if n<8: return "Tower"
	var count := E.floors(n,E.targets(n).find(i))
	return "1 floor" if count==1 else "%d floors"%count

# Each forecast searches the upstream transmissions. Reuse the two
# steady speeds between edits, but refresh for changing spring torque.
func estimate(s,extra: float,moving: bool) -> Vector2:
	var key := [E.count(s),E.second(s),E.path(s).size(),moving,s.drive,s.couplings[4],s.governor,s.Honey.gear(s),s.Honey.shifting(s)]
	var now := Time.get_ticks_msec()
	if key!=estimate_key or now>=estimate_until:
		estimate_key = key
		estimate_until = now+200
		speeds.x = s.Rain.forecast(s,-extra if moving else 0.).z*s.Rime.ratio(s)
		speeds.y = s.Rain.forecast(s,0. if moving else extra).z*s.Rime.ratio(s)
	return speeds

func overlay(v,h) -> Array:
	var g = h.game
	var s = g.state
	var n := E.index(s)
	var title := "Eastworks   •   %d / 40 streets   •   +%d trade"%[E.count(s),E.reward(s)]
	if v.close==-4: return [title,"Tap anywhere or V to return"]
	h.panel(53,608,153,53,h.INK,GOLD,13)
	h.label(53,641,"Survey   [V]",17,GOLD,true,153)
	if E.count(s)==E.SIZE and E.surplus(s)>=s.Falls.LINK_COST:
		return [title,"%d bonus trade   •   Twinfalls   [Enter]   •   %d per second line"%[E.surplus(s),s.Falls.LINK_COST]]
	if E.count(s)==E.SIZE: return [title,"120 lifts restored   •   Twinfalls   [Enter]   •   V to survey the drive"]
	var path := E.path(s)
	var targets := E.targets(n)
	var goal := "Hold a tower to plan its path   •   Or drag from the turning gear"
	if n>=8 and targets[0] not in path and targets[1] not in path:
		goal = "Hold the taller tower first   •   Fewer floors on the second save torque when linked"
	for i in 35:
		if E.EXIT in path or i in path or E.blocked(n,i): continue
		if v.held==26 and i in proposal: continue
		var p: Vector2 = g.screen_point(root.to_global(tile(n,i)-U*1.04))
		var linked := E.allowed(s,i)
		if linked: h.draw_arc(p,31,0,TAU,32,MINT,2.,true)
		if i in targets or i==E.cache(n):
			var caption := landmark(n,i)
			h.panel(p.x-35,p.y-15,70,30,h.INK,GOLD if i!=E.cache(n) else MINT,10)
			h.label(p.x-35,p.y+6,caption,15,h.WHITE,true,70)
	h.panel(1075,608,150,53,h.INK,h.EDGE,13)
	h.label(1075,641,"Clear pump" if E.west_ready(s) else "Refund plan" if E.planned(s)>=0 else "Undo",17,h.WHITE,true,150)
	var info := "%s   •   %02d"%[NAMES[n%8],n+1]
	h.panel(53,133,166,112,h.INK,h.EDGE,14)
	h.label(53,165,info,17,GOLD,true,166)
	h.label(53,195,"65M per gear",16,h.WHITE,false,166)
	h.label(53,224,"%d installed"%path.size(),16,MINT,false,166)
	var earned := E.banked(s)
	# At each row entrance there is no upstream station to prime from.
	var sites: int = s.Falls.LOCKS-s.Falls.LOCKS/s.Falls.ROW
	var links: int = mini(sites,earned/s.Falls.LINK_COST)
	h.panel(1061,258,173,137,h.INK,h.EDGE,14)
	h.label(1061,288,"Twinfalls",17,GOLD,true,173)
	h.label(1061,316,"%d bonus trade"%earned,16,h.WHITE,false,173)
	h.label(1061,345,"1 pump pair" if links==1 else "%d pump pairs"%links,16,MINT,true,173)
	h.label(1061,373,"Extra boosts brass" if links==sites else "%d to next pair"%(s.Falls.LINK_COST-earned%s.Falls.LINK_COST),15,h.WHITE,false,173)
	if E.active(s):
		var p := lift_center(g,n,s.fleet.east.queue[0])
		h.draw_arc(p,47,-PI/2,TAU*E.progress(s)-PI/2,48,DARK,7.,true)
		h.draw_arc(p,47,-PI/2,TAU*E.progress(s)-PI/2,48,MINT,4.,true)
		var rpm: float = s.Honey.rpm(s)*s.Rime.ratio(s)
		h.panel(1061,133,173,112,h.INK,h.EDGE,14)
		h.label(1061,165,"%d%% raised"%(100.*E.progress(s)),17,GOLD,true,173)
		h.label(1061,195,"%.1f rpm"%rpm,16,h.WHITE,false,173)
		h.label(1061,224,"%.1f N·m"%E.load_at(s),16,MINT,false,173)
		goal = "Hold the other tower or +15 to plan another branch"
		if n>=8: goal = "Fit the other tower before this one finishes to unlock Link"
		if E.EXIT in path: goal = "Bridge engaged   •   V to inspect the whole train"
		elif s.fleet.east.queue.size()>1: goal = "Second tower queued   •   Prepare the bridge approach"
		elif targets[0] in path and targets[1] in path: goal = "Connect the bridge now to queue the next street"
	elif targets[0] in path and targets[1] in path: goal = "Connect the bridge to extend the drive to the next street"
	if E.can_balance(s):
		var weight := at(g,E.cache(n))
		h.draw_arc(weight,39,0.,TAU,40,DARK,8.,true)
		h.draw_arc(weight,39,0.,TAU,40,GOLD,3.,true)
		var queued: bool = s.fleet.east.queue[0]!=E.EXIT
		var bridge := at(g,E.EXIT) if queued else lift_center(g,n,E.EXIT)
		h.draw_arc(bridge,40,0.,TAU,40,DARK,7.,true)
		h.draw_arc(bridge,40,0.,TAU,40,GOLD,3.,true)
		if v.held==24: h.draw_line(weight,g.north.pointer,GOLD,3.,true)
		elif queued and E.progress(s)>=.75:
			var dir := weight.direction_to(bridge)
			var tip := bridge-dir*56.
			h.draw_circle(tip-dir*3.,14.,DARK,true,-1.,true)
			g.north.arrow(h,weight+dir*43.,tip,GOLD,false)
		goal = "Queue weight → bridge before the tower finishes, or keep +15 trade" if queued else "Weight → bridge for speed, or keep +15 for a second pump line"
		if n>=E.BRAKE_AT and E.armed(s) and E.reserve(s):
			var mark := 1.-float(E.reserve(s))/E.BONUS
			if queued or E.progress(s)<mark-1e-7:
				goal = "Weight → bridge   •   Brake will save +%d at %d%% lift"%[E.reserve(s),roundi(100.*mark)]
			else:
				goal = "Brake mark passed   •   Send weight for speed or keep +15"
	elif E.recoverable(s) or E.can_arm(s):
		var weight := at(g,E.cache(n))
		var trade := E.recoverable(s) if s.fleet.east.queue[0]==E.EXIT else E.BONUS
		var step := TAU/E.BONUS
		h.draw_circle(weight,34,h.INK,true,-1.,true)
		for i in E.BONUS:
			var a := i*step-PI/2
			h.draw_arc(weight,28,a+.04,a+step-.04,6,GOLD if i<trade else h.EDGE,5.,true)
		h.label(weight.x-22,weight.y+6,"+%d"%trade,18,GOLD,true,44)
		var bridge := lift_center(g,n,E.EXIT)
		if v.held==25: h.draw_line(bridge,g.north.pointer,MINT,3.,true)
		if E.can_arm(s) and v.held!=25:
			var keep := E.reserve(s)
			var tint := MINT if E.armed(s) else GOLD
			h.ring(weight,38,tint)
			var mark := weight+Vector2.UP.rotated(step*keep)*38.
			h.draw_circle(mark,7,DARK)
			h.draw_circle(mark,5,tint)
			h.panel(53,258,166,137,h.INK,tint,14)
			h.label(53,288,"Auto catch" if E.armed(s) else "Weight brake",17,tint,true,166)
			h.label(53,316,"+%d at %d%% lift"%[keep,roundi(100.*(1.-float(keep)/E.BONUS))],16,h.WHITE,false,166)
			h.label(53,345,"Funds next pair" if (earned+keep)/s.Falls.LINK_COST>links else "%d left to pair"%(s.Falls.LINK_COST-keep),16,h.WHITE,false,166)
			h.label(53,373,"Tap to disable" if E.armed(s) else "Tap weight to set",16,tint,false,166)
			goal = "Tap gold dial for auto catch   •   Or pull bridge back by hand"
			if s.fleet.east.queue[0]!=E.EXIT: goal = "Tap gold dial to set the brake before the bridge starts"
			if E.armed(s): goal = "Brake on for future weights   •   Tap the dial to turn off"
		else:
			var rpm := E.catch_rpm(s)
			var forecast := "%.1f rpm"%rpm if rpm>0. else "Stall"
			goal = "Drag bridge → weight   •   +%d trade   •   %s at full load"%[trade,forecast]
	elif E.caught(s,n):
		var kept := E.remaining_trade(s.fleet.east.catches[n])
		var weight := at(g,E.cache(n))
		h.draw_circle(weight,28,DARK,true,-1.,true)
		h.ring(weight,28,MINT)
		h.label(weight.x-26,weight.y+6,"+%d"%kept,18,MINT,true,52)
		goal = "Weight caught   •   +%d trade at completion   •   Full bridge load"%kept
		if links<sites and (earned+kept)/s.Falls.LINK_COST>links:
			goal = "Weight caught   •   +%d trade funds pump pair %d when the bridge opens"%[kept,links+1]
	elif E.balanced(s):
		goal = "Counterweight queued   •   The bridge lifts after this tower" if s.fleet.east.queue[0]!=E.EXIT else "Counterweight engaged   •   Bridge load reduced by 75%"
	if E.second(s)>=0:
		var moving := E.paired(s)
		var pos := at(g,E.second(s))
		var tint := GOLD if moving else MINT
		h.draw_arc(pos,44,0.,TAU,48,DARK,7.,true)
		var height := E.second_height(s)
		if height>0.: h.draw_arc(pos,44,-PI/2,TAU*height-PI/2,48,tint,4.,true)
		h.panel(pos.x-33,pos.y-15,66,30,DARK,tint,10)
		h.label(pos.x-33,pos.y+6,"Split" if moving else "Link",16,tint,true,66)
		if v.held!=26:
			var extra := E.extra_load(s)
			var rates := estimate(s,extra,moving)
			var rpm := rates.x if moving else rates.y
			var saved := E.savings(s,rates.x,rates.y)
			var timing := "Link saves ~%ds"%roundi(saved) if saved>=0. else "Split saves ~%ds"%roundi(-saved)
			if rates.y<=0.: timing = "Link stalls"
			if rates.x<=0.: timing = "Shaft stopped"
			h.panel(53,258,166,166,h.INK,tint,14)
			h.label(53,403,timing,15,h.WHITE,false,166)
			h.label(53,288,"Both lifting" if moving else "Lift together",17,tint,true,166)
			h.label(53,316,"Second   %d%%"%(height*100.),16,h.WHITE,false,166)
			h.label(53,345,"%+.2f N·m"%(-extra if moving else extra),16,tint,false,166)
			h.label(53,373,("Split" if moving else "Link")+"   "+("%.1f rpm"%rpm if rpm>.01 else "Stall"),16,h.WHITE,false,166)
			goal = "Tap Link on the second tower to share the drive   •   Or lift in sequence"
			if E.EXIT in path:
				goal = "Bridge queued   •   Towers finish first   •   Tap Split to pause one" if moving else "Bridge queued   •   Tap Link to resume both hoists"
			elif moving:
				goal = "Both supports ready   •   Hold Bridge and drag to Fit" if E.bridge_ready(s) else "Fit Bridge when both reach 50%   •   Split pauses the second tower"
	if E.planning(s):
		var dragging: bool = v.held==28 and drag_bay==n
		var hint := draw_pump(h,s,dragging) if n==E.SIZE-1 else draw_plan(h,s,n+1,dragging)
		if dragging or (v.held==-1 and not E.can_arm(s) and not E.recoverable(s) and not E.can_balance(s)):
			goal = hint
	if v.held==26 and proposal and drag_bay==n: goal = trace(h,n,proposal)
	return [title,v.note if v.note else goal]

const PLAN := Rect2(1061,405,173,191)

func pin(i: int) -> Vector2:
	return Vector2(1081+22*(i%7),455+24*(i/7))

func pump_row(j: int) -> Rect2:
	return Rect2(1111,443+41*j,111,36)

func draw_pump(h,s,dragging: bool) -> String:
	var ready := E.west_ready(s)
	var pick: int = s.fleet.east.west if ready else selected if dragging else -1
	var ink: Color = MINT if ready else GOLD
	h.panel(1061,405,173,191,h.INK,ink,14)
	h.label(1061,432,"West pump",17,ink,true,173)
	var hub := pin(E.SOURCE)
	h.cog(hub,12,MINT)
	for j in s.Falls.available(0):
		var r := pump_row(j)
		var tint: Color = MINT if s.Falls.matches(s,0,[j,j],4) else Color.SALMON
		h.panel(r.position.x,r.position.y,111,36,DARK,tint if pick==j else h.EDGE,10)
		h.label(r.position.x,r.position.y+24,"%s×  →  %d"%[s.Falls.RATIOS[j],s.Falls.volume(j,4)],16,tint if pick==j else h.WHITE,true,111)
		if pick==j:
			h.ring(hub,17,tint)
			if ready: h.draw_line(hub+Vector2(17,0),r.get_center()-Vector2(55,0),tint,3,true)
			elif r.get_center().distance_to(h.game.north.pointer)>5.:
				h.game.north.arrow(h,r.get_center(),h.game.north.pointer,tint)
	h.label(1061,585,"4 turns   •   Need 4",15,h.WHITE,false,173)
	if ready: return "West ready   •   Fit East in Twinfalls to earn 13 trade on the first fill"
	if pick<0: return "Twinfalls   •   Drag a ratio to teal to pump 4 measures in 4 turns"
	if s.Falls.volume(pick,4)!=4: return "That pumps %d measures   •   Choose a ratio that gives 4"%s.Falls.volume(pick,4)
	return "Release on teal to prepare the west pump   •   4 turns × 1 = 4"

func draw_plan(h,s,n: int,dragging: bool) -> String:
	var booked := E.planned(s)>=0
	var pick := E.planned(s) if booked else selected if dragging else -1
	var route := E.booked(s) if booked else E.blueprint(s,pick)
	var towers := E.targets(n)
	var ink: Color = MINT if booked else GOLD
	h.panel(1061,405,173,191,h.INK,ink,14)
	h.label(1061,432,("Reserved" if booked else "Street")+"   %02d"%(n+1),17,ink,true,173)
	for i in 35:
		if not E.blocked(n,i): h.draw_circle(pin(i),3,h.EDGE,true,-1,true)
	for i in range(1,route.size()):
		h.draw_line(pin(route[i-1]),pin(route[i]),ink,3,true)
	for j in 2:
		var p := pin(towers[j])
		var tint: Color = h.FAINT if route and pick!=towers[j] else ink
		h.draw_circle(p,13,DARK,true,-1,true)
		h.ring(p,13,tint)
		h.label(p.x-13,p.y+6,str(E.floors(n,j)),16,tint,true,26)
	var hub := pin(E.SOURCE)
	h.cog(hub,12,MINT)
	if dragging and route:
		h.ring(hub,17,MINT)
		if pin(pick).distance_to(h.game.north.pointer)>5.:
			h.game.north.arrow(h,pin(pick),h.game.north.pointer,ink)
	var label := "Floors → gear"
	var tip := "Next street   •   Drag a floor count to the teal gear to start early"
	if route:
		var cost := (route.size()-1)*E.COST
		label = "%d gears   %dM"%[route.size()-1,cost/1000000]
		tip = "Release on teal   •   A taller first tower leaves less load for Link"
		if booked: tip = "First tower starts when the bridge opens   •   Refund plan to change"
		elif s.brass<cost: tip = "Need %dM brass to reserve this tower"%(cost/1000000)
	h.label(1061,585,label,15,h.WHITE,false,173)
	return tip

func trace(h,n: int,route: Array) -> String:
	var g = h.game
	var s = g.state
	var goal: int = route.back()
	var anchor: Vector2 = at(g,route[0])
	var over: bool = hit(g,g.north.pointer)==route[0]
	var length := route.size()-1
	var waiting: bool = goal==E.EXIT and not E.bridge_ready(s)
	var ok: bool = s.brass>=E.COST*length and not waiting
	var ink: Color = MINT if ok else Color.SALMON
	for i in length:
		var a := at(g,route[i])
		var b := at(g,route[i+1])
		h.draw_line(a,b,DARK,9,true)
		h.draw_line(a,b,GOLD,3,true)
	for i in range(1,length):
		var p := at(g,route[i])
		h.draw_circle(p,23,DARK)
		h.cog(p,18,GOLD)
	h.ring(anchor,42,ink)
	h.ring(anchor,37,h.WHITE if over else ink)
	h.draw_circle(anchor,25,DARK)
	h.label(anchor.x-28,anchor.y+6,"Fit" if ok else "Wait",16,ink,true,56)
	var tip := at(g,goal)
	h.draw_circle(tip,36,DARK)
	var caption := landmark(n,goal)
	h.label(tip.x-35,tip.y+6,caption,16,GOLD,true,70)
	var load := E.quote(s,route)
	var rpm: float = s.Rain.forecast(s,load-E.load_at(s)).z*s.Rime.ratio(s)
	h.panel(53,258,166,137,h.INK,ink,14)
	h.label(53,288,"1 new gear" if length==1 else "%d new gears"%length,17,GOLD,true,166)
	h.label(53,316,"%dM brass"%(65*length),16,ink,false,166)
	h.label(53,345,"%.2f N·m"%load,16,h.WHITE,false,166)
	h.label(53,373,"%.1f rpm"%rpm,16,h.WHITE,false,166)
	if waiting: return "Link both towers and raise them halfway, or finish the first lift" if n>=8 else "The first tower must finish before the bridge can engage"
	if not ok: return "Need %dM brass   •   Release to cancel"%(65*length)
	if over:
		if goal==E.cache(n): return "Release to fit   •   Save for a pump pair or speed up the bridge"
		if E.cache(n) in route or (goal==E.EXIT and E.cache(n) in E.path(s)):
			return "Release to build   •   +9 trade   •   Keep the weight for +15 at the bridge"
		return "Release to build   •   +9 trade on completion"
	return "Drag to Fit to build   •   Release on empty ground to cancel"
