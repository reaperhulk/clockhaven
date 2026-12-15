extends Node3D
## The nearest powered arbor owns the masonry and its brass service path.
const N = preload("res://north.gd")
const District = preload("res://archipelago.gd")
const Batch = preload("res://batch.gd")
const CACHE = "res://streets.scn"
const Metal = preload("res://metalwork.gd")
var progress := []
var dial := []
var meters := [-1.0,-1.0,-1.0]
const BANKS = [0,11,12]
func display(index: int, value: float):
	if meters[index]==value: return
	meters[index] = value
	for part in get_child(BANKS[index]).get_children():
		part.material_override.set_shader_parameter("reading",value)


# Reserve the first third of the fade for the incoming drive.
const DOCK_TRAVEL := 1.0/3.0
static func travel(s, i: int, docks = null) -> float:
	var fraction := 0.0
	if i==0:
		if s.levels[0]: fraction = 1.0
		elif s.jobs.has(0): fraction = s.progress(0)
	elif i<6:
		if s.projects[i-1]: fraction = 1.0
		elif s.region_open(i):
			var approach := 1.0
			if docks and docks.deploying.has(i):
				approach = clampf(District.CAM_RATIO*(s.output_angle-docks.deploying[i])/District.DOCK_SEATED,0,1)
			var lift: float = s.progress(i+3) if s.assembling(i+3) else 0.0
			fraction = lerpf(DOCK_TRAVEL*approach,1.0,lift)
	else:
		var k := i-6
		fraction = 1.0 if s.north[k] else N.fraction(s,k)
	return fraction

# Register each engraved bed against the same spindle and table as
# Northreach. Set this at load time so existing street bakes still work.
func register_beds():
	for i in N.NAMES.size():
		var p := N.center(i)
		var axis := (N.center(N.PARENT[i])-p).normalized()
		var offset := N.table_offset(i) if i>0 else Vector3.ZERO
		var radius := N.table_radius(i) if i>0 else 0.0
		for part in get_child(6+i).get_children():
			var mat: ShaderMaterial = part.material_override
			mat.set_shader_parameter("bed",Vector4(p.x,p.z,axis.x,axis.z))
			mat.set_shader_parameter("work_table",Vector3(offset.x,offset.z,radius))
		dial.append(-1.0)

func sync(s, docks = null):
	if dial.is_empty(): register_beds()
	for i in N.NAMES.size():
		var steps: float = s.north[i]+N.fraction(s,i)
		if dial[i]==steps: continue
		dial[i] = steps
		for part in get_child(6+i).get_children():
			part.material_override.set_shader_parameter("stages",steps)
	display(0,s.reserve/s.CAPACITY)
	# Warm the next bank lamp while the beacon seats. The economic
	# bonus still arrives only after the last turn.
	for bank in [1,2]:
		var units := float(N.bonus(s,bank))
		var i: int = s.north_site
		if i>=1 and i<=8 and i%2==bank%2 and s.north[i]==2:
			units += smoothstep(0.8,1.0,N.fraction(s,i))
		display(bank,units*0.25)
	for i in get_child_count():
		var fraction := travel(s,i,docks)
		if i==progress.size(): progress.append(-1.0)
		if progress[i]==fraction: continue
		progress[i] = fraction
		for part in get_child(i).get_children():
			part.material_override.set_shader_parameter("link_progress",fraction)

# Cut one continuous city into service courts. Each bisector belongs to
# two neighborhoods. Their setbacks leave narrow service channels.
func court(anchors: Array, index: int) -> Array:
	var a: Vector2 = anchors[index]
	# One coastline, cut only by service channels. Each court stays convex.
	var cell := [Vector2(-26,-10),Vector2(-25,-21),Vector2(-25,-34),Vector2(-21,-37),
		Vector2(-10,-38),Vector2(3,-38),Vector2(13,-36),Vector2(18,-32),Vector2(23,-19),
		Vector2(25,-7),Vector2(22,1),Vector2(16,8),Vector2(12,11),Vector2(5,12),
		Vector2(-6,12),Vector2(-14,10),Vector2(-19,6),Vector2(-24,1),Vector2(-26,-5)]
	for j in anchors.size():
		if j==index: continue
		var delta: Vector2 = anchors[j]-a
		var normal := delta.normalized()
		var limit := delta.length()*0.5-0.14
		var result := []
		for k in cell.size():
			var p: Vector2 = cell[k-1]
			var q: Vector2 = cell[k]
			var d := normal.dot(p-a)-limit
			var e := normal.dot(q-a)-limit
			if (d<0)!=(e<0): result.append(p.lerp(q,d/(d-e)))
			if e<0: result.append(q)
		cell = result
	return cell

func v(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x,y,p.y)

# Architectural blocks occupy disjoint strips of each convex court.
# Run a profile from the paving up its outer wall and across the roof.
func gallery(m: Metal, c: Vector2, a: Vector2, b: Vector2, section: Array):
	for i in range(1,section.size()):
		var f = section[i-1]
		var t = section[i]
		var p := v(c.lerp(a,f[0]),f[1]-3.14)
		var q := v(c.lerp(b,f[0]),f[1]-3.14)
		var r := v(c.lerp(b,t[0]),t[1]-3.14)
		var s := v(c.lerp(a,t[0]),t[1]-3.14)
		m.quad(p,q,r,s,t[2])
		if f[0]!=t[0]:
			m.quad(v(Vector2(p.x,p.z),-3.14),p,s,v(Vector2(s.x,s.z),-3.14),Color("192931"))
			m.quad(q,v(Vector2(q.x,q.z),-3.14),v(Vector2(r.x,r.z),-3.14),r,Color("192931"))

func arcade(m: Metal, c: Vector2, a: Vector2, b: Vector2, id: int, edge: int):
	var length := a.distance_to(b)
	if length<0.7: return
	var d := absf((a-c).cross((b-a).normalized()))
	var ink := Color("102334")
	var bronze := Color("996339")
	var brass := Color("c79350")
	var glow := Color("d88b3e")
	var paint := Color("23606a") if id%2 else Color("754030")
	var slate := Color("294352")
	var n := maxi(1,roundi(0.61*length))
	var inside := 1.24/d
	for i in n:
		var l := a.lerp(b,(i+0.03)/n)
		var r := a.lerp(b,(i+0.97)/n)
		if id in [3,4]:
			# Leave a clear approach to the dial house and spring arc.
			var pier := Vector2(signf(c.x)*7.78,7.22)
			var bounds := PackedVector2Array([c.lerp(l,inside),c.lerp(l,0.68),c.lerp(r,0.68),c.lerp(r,inside)])
			var blocked := Geometry2D.is_point_in_polygon(pier,bounds)
			for j in bounds.size():
				var closest := Geometry2D.get_closest_point_to_segment(pier,bounds[j-1],bounds[j])
				if closest.distance_to(pier)<1.94 or absf(bounds[j].x)<7.0: blocked = true
			if blocked: continue
		var phase := (i+edge*3+id)%5
		var h := 0.51+0.10*phase
		var stop := 0.44+0.022*(phase%3)
		if inside>=stop-0.04: continue
		gallery(m,c,l,r,[[stop,0],[stop,h*0.24,ink],[stop,h*0.31,bronze],
			[stop,h-0.20,slate],[stop,h-0.12,glow],[stop,h-0.05,ink],[stop,h,brass],
			[stop-0.016,h,brass],[inside+0.014,h+0.23,paint],[inside,h+0.23,bronze],[inside,0,ink]])
		gallery(m,c,l,r,[[0.68,0],[0.68,0.11,slate],[0.68,0.16,bronze],
			[0.665,0.16,bronze],[0.61,0.29,slate],[0.61,0,ink]])
		for side in [0.0,0.89]:
			gallery(m,c,l.lerp(r,side),l.lerp(r,side+0.11),[[0.602,0],[0.602,0.048,bronze],[0.51,0.048,brass],[0.51,0,ink]])

func seat(m: Metal, c: Vector2):
	var first := m.vertices.size()
	m.shell([[1.21,0.0],[1.21,0.16,Color("283945")],[1.15,0.22,Color("b67942")],
		[1.09,0.88,Color("224653")],[1.09,0.94,Color("d19143")],[0.76,1.07,Color("29384a")],
		[0.76,1.15,Color("81512a")],[0.4,1.15,Color("b47936")]],32)
	m.disk(0.4,1.2275,0.155,Color("b78641"),32,true)
	for i in range(first,m.vertices.size()): m.vertices[i] += v(c,-3.14)

func masonry(city, block, anchors, id: int):
	var center: Vector2 = anchors[id]
	var shape := court(anchors,id)
	var top := -3.14 if id<6 else -2.45
	var foot := top-2.35-0.46*(id%3)
	var m := Metal.new()
	var slate := Color("1d3441")
	var face := Color("163746") if id%2==0 else Color("20343f")
	var bronze := Color("533c2b")
	var brass := Color("99733a")
	var trim := Color("396470") if id%2==0 else Color("714036")
	var seam := Color("102939")
	if id in range(1,6): seat(m,center)
	for j in shape.size():
		var a: Vector2 = shape[j-1]
		var b: Vector2 = shape[j]
		if id in range(1,6): arcade(m,center,a,b,id,j)
		# The upper plates leave the lower machinery and its pivots clear.
		var layers := [[0.73,foot,seam],[0.88,foot+0.44,slate],[0.89,foot+0.54,bronze],
			[0.93,top-0.76,slate],[0.96,top-0.6,bronze],[1.0,top-0.55,trim],
			[1.0,top-0.4,trim],[1.0,top-0.34,brass],[1.0,top-0.27,slate],
			[0.947,top-0.27,face],[0.933,top-0.27,bronze],[0.927,top-0.48,seam],
			[0.82,top-0.48,seam],[0.805,top-0.29,bronze],[0.771,top-0.21,trim],
			[0.768,top-0.05,trim],[0.75,top,bronze],[0.723,top,slate],
			[0.716,top,bronze],[0.0,top,face]]
		for k in range(1,layers.size()):
			var l = layers[k-1]
			var h = layers[k]
			m.quad(v(center.lerp(a,l[0]),l[1]),v(center.lerp(b,l[0]),l[1]),
				v(center.lerp(b,h[0]),h[1]),v(center.lerp(a,h[0]),h[1]),h[2])
		var length := a.distance_to(b)
		var slots := floori(length/0.69)
		for idx in slots:
			var mark := a.lerp(b,(idx+0.5)/slots)
			var d := center.distance_to(mark)
			var bar = city.box(block,v(center.lerp(mark,0.868),top-0.31),Vector3(0.13,0.115,d*0.148),"3c454e" if idx%4 else "84633a")
			bar.rotation.y = atan2(mark.x-center.x,mark.y-center.y)
		var bays := floori(length/0.88)
		var angle := atan2(b.x-a.x,b.y-a.y)
		for k in bays:
			var p := center.lerp(a.lerp(b,(k+0.5)/bays),0.944)
			var pier = city.group(block,v(p,foot+0.44))
			pier.rotation.y = angle
			var h := top-foot-0.96
			city.box(pier,Vector3.UP*h*0.5,Vector3(0.36,h,0.26),"243a47")
			city.box(pier,Vector3.UP*(h-0.16),Vector3(0.43,0.13,0.34),"ba8245")
			city.box(pier,Vector3.UP*(h*0.44),Vector3(0.375,h*0.57,0.094),"b26d33")
	m.attach(block,city.metal)

# Sector dials are part of the embankment. Their active segments show
# spring storage in front and the two banks' installed capacity at the rear.
func gauge(city, block, origin: Vector3, r: float, start: float, sweep: float, n: int, bank: int):
	var floor = city.group(block,origin)
	for j in n:
		var a := start+sweep*j/n
		var b := start+sweep*(j+1)/n
		var angle := (a+b)*0.5
		var t := Vector3(sin(angle),0,cos(angle))
		var delta := absf(b-a)
		var thick := 1.78 if bank else 0.95
		var y := 0.55 if bank else 0.99
		var rib = city.group(floor,r*t)
		rib.rotation.y = angle
		city.box(rib,Vector3.UP*y*0.5,Vector3((r-0.55)*delta,y,thick),"183448")
		for side in [-1,1]:
			var offset: float = side*(thick/2-0.08)
			city.box(rib,Vector3(0,y,offset),Vector3((r+offset)*delta,0.074,0.15),"ba874e")
		var width := delta*r
		city.box(rib,Vector3.UP*(y+0.046),Vector3(width*0.54,0.082,thick*0.51),"244a57")
		if j%5==0:
			city.box(rib,Vector3.UP*(y+0.112),Vector3(width*0.33,0.05,thick*0.67),city.GOLD)
		if not bank:
			if j%3==0: city.box(rib,Vector3(0,0.49,0.49),Vector3(0.098,0.97,0.14),"c67931")
			city.box(rib,Vector3.UP*(y+0.162),Vector3(width*0.61,0.041,thick*0.48),city.LIT)
		if bank and j%6==3:
			var h := 1.2+2.6*pow(sin(PI*(j+0.5)/n),2)
			city.drum(rib,Vector3.UP*(y+h/2),0.52,h,"593020" if bank==1 else "1a4855",-1,10)
			for f in [0.2,0.65,0.97]:
				city.drum(rib,Vector3.UP*(y+h*f),0.56,0.089,"d59c5a",-1,10)
			city.drum(rib,Vector3.UP*(y+h+0.22),0.54,0.44,"a65c39" if bank==1 else "1a6772",0.23,10)
			city.drum(rib,Vector3.UP*(y+h+0.51),0.19,0.14,city.GOLD,-1,10)
			for side in [-1,1]:
				city.box(rib,Vector3(0,y+h*0.55,side*0.515),Vector3(0.165,h*0.65,0.078),city.LIT)

# Two vertical dial houses terminate the winding gallery. The light scale
# reads the same fraction of spring travel as the horizontal inlay.
func indicator(city,block,side: float):
	var pier = city.group(block,Vector3(7.78*side,-3.14,7.22))
	pier.rotation.y = side*0.2
	city.box(pier,Vector3.UP*0.46,Vector3(2.8,0.92,1.91),"15334a")
	city.box(pier,Vector3.UP*0.95,Vector3(2.9,0.12,2.01),"bd813c")
	city.box(pier,Vector3.UP*1.88,Vector3(2.46,1.74,1.58),"1f5060")
	for x in [-1,1]:
		city.box(pier,Vector3(x*1.22,2.07,0),Vector3(0.27,2.11,1.77),"804628")
		city.box(pier,Vector3(x*1.22,2.07,0.892),Vector3(0.087,1.76,0.06),"e5ae58")
		city.drum(pier,Vector3(x*1.22,3.48,0),0.28,0.71,"286275",0.04,8)
	var dial = city.group(pier,Vector3(0,2.48,0.69))
	dial.rotation.x = PI/2-0.34
	city.drum(dial,Vector3.ZERO,1.2,0.44,"af7438",-1,36)
	city.drum(dial,Vector3.UP*0.24,1.09,0.04,"142733",-1,36)
	city.drum(dial,Vector3.UP*0.33,0.2,0.11,"cc9140",-1,12)
	for i in 13:
		var a := PI+lerpf(1.98,-1.98,i/12.0)
		var tick = city.box(dial,city.ring_point(a,0.888,0.28),Vector3(0.092 if i%3 else 0.14,0.035,0.202),city.LIT)
		tick.rotation.y = a
	city.box(pier,Vector3.UP*2.97,Vector3(2.65,0.21,1.67),"174757")
	for i in 5:
		city.box(pier,Vector3.UP*(3.15+i*0.13),Vector3(2.15-i*0.28,0.13,1.52-i*0.13),"246275" if i%2 else "1b485b")
	city.drum(pier,Vector3.UP*3.98,0.21,0.49,"e4a34b",0.045,8)

func build(city):
	var anchors := [Vector2.ZERO]
	for i in range(1,6):
		var a := District.location(i)
		anchors.append(Vector2(a.x,a.z))
	for i in N.NAMES.size():
		var a := N.center(i)
		anchors.append(Vector2(a.x,a.z))
	for i in anchors.size():
		var block = city.group(self,Vector3.ZERO)
		block.name = "Ward%d"%i
		masonry(city,block,anchors,i)
	# Foundation ring, below the lowest point of the workshop keel.
	var foundation := get_child(0)
	for j in 96:
		var angle := j*TAU/96
		var tooth = city.box(foundation,city.ring_point(angle,5.12,-2.73),Vector3(0.175,0.20,0.52),"ad7840")
		tooth.rotation.y = angle
		if j%4==0:
			var rib = city.box(foundation,city.ring_point(angle,2.93,-2.45),Vector3(0.16,0.16,2.94),"274051")
			rib.rotation.y = angle
			city.drum(foundation,city.ring_point(angle,4.59,-2.58),0.084,0.10,"eaa84c",-1,8)
	for ring in [[4.93,-2.84,0.43,"344352"],[4.76,-2.60,0.06,"bd804a"],[4.43,-2.55,0.04,"1b3244"]]:
		city.drum(foundation,Vector3.UP*ring[1],ring[0],ring[2],ring[3],-1,96)
	for side in [-1,1]: indicator(city,foundation,side)
	gauge(city,foundation,Vector3(0,-3.14,0),10.3,-0.685,1.37,41,0)
	gauge(city,get_child(11),Vector3(-10,-2.45,-30),6.1,PI-0.48,1.33,25,1)
	gauge(city,get_child(12),Vector3(13.0,-2.45,-24.2),5.55,0.78,1.76,25,2)
	for ward in get_children():
		Batch.bake_upright(ward,city.metal)
		for part in ward.get_children():
			var finish := ShaderMaterial.new()
			finish.shader = preload("res://streets.gdshader")
			finish.set_shader_parameter("bank",BANKS.find(ward.get_index()))
			finish.set_shader_parameter("lantern",part.material_override is StandardMaterial3D)
			part.material_override = finish
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
