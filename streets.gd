extends Node3D
## The nearest powered arbor owns the masonry and its brass service path.
const N = preload("res://north.gd")
const District = preload("res://archipelago.gd")
const Batch = preload("res://batch.gd")
const CACHE = "res://streets.scn"
const Metal = preload("res://metalwork.gd")
var reaches := []
var meters := [-1.0,-1.0,-1.0]
const BANKS = [0,11,12]
func display(index: int, value: float):
	if meters[index]==value: return
	meters[index] = value
	for part in get_child(BANKS[index]).get_children():
		part.material_override.set_shader_parameter("reading",value)


func sync(s):
	display(0,s.reserve/s.CAPACITY)
	display(1,N.bonus(s,1)*0.25)
	display(2,N.bonus(s,2)*0.25)
	for i in get_child_count():
		var distance := -2.0
		if i==0:
			if s.levels[0]>0: distance = 12
		elif i<6:
			if s.region_open(i): distance = 2.0+10.0*s.projects[i-1]/s.PROJECTS[i-1].size()
		else:
			var k := i-6
			var turns: float = s.north[k]+N.fraction(s,k)
			distance = lerpf(-2,12,minf(turns,1.0))
		if i==reaches.size(): reaches.append(-100.0)
		if reaches[i]==distance: continue
		reaches[i] = distance
		for part in get_child(i).get_children():
			if i>=6:
				part.material_override.set_shader_parameter("link_progress",(distance+2.0)/14.0)
			else:
				part.material_override.set_shader_parameter("reach",distance)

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
	for j in shape.size():
		var a: Vector2 = shape[j-1]
		var b: Vector2 = shape[j]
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
			finish.set_shader_parameter("origin",anchors[ward.get_index()])
			finish.set_shader_parameter("bank",BANKS.find(ward.get_index()))
			finish.set_shader_parameter("lantern",part.material_override is StandardMaterial3D)
			part.material_override = finish
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
