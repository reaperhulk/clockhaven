extends Node3D
## A single staggered stone lattice under the whole city. Property follows
## the nearest drive, while streets follow the actual edges of the train.
const N = preload("res://north.gd")
const District = preload("res://archipelago.gd")
const Batch = preload("res://batch.gd")
const CACHE = "res://streets.scn"
const R = 0.91
var reaches := []

func sync(s):
	for i in get_child_count():
		var distance := -2.0
		if i==0:
			if s.levels[0]>0: distance = 12
		elif i<6:
			if s.region_open(i): distance = 2.0+10.0*s.projects[i-1]/s.PROJECTS[i-1].size()
		else:
			var k := i-6
			var turns: float = s.north[k]+N.fraction(s,k)
			distance = minf(12,turns*5.0-2)
		if i==reaches.size(): reaches.append(-100.0)
		if reaches[i]==distance: continue
		reaches[i] = distance
		for part in get_child(i).get_children():
			part.material_override.set_shader_parameter("reach",distance)

func build(city):
	var rng := RandomNumberGenerator.new()
	rng.seed = 84531
	var anchors := [Vector2.ZERO]
	for i in range(1,6):
		var a := District.location(i)
		anchors.append(Vector2(a.x,a.z))
	for i in 10:
		var a := N.center(i)
		anchors.append(Vector2(a.x,a.z))
	for i in anchors.size(): city.group(self,Vector3.ZERO).name = "Ward%d"%i
	for row in range(-29,10):
		for col in range(-19,19):
			var p := Vector2((col+0.5*posmod(row,2))*sqrt(3.0),row*1.5)*R
			var id := 0
			var near := p.length()
			var street := INF
			var south := INF
			for i in range(1,anchors.size()):
				var d: float = p.distance_to(anchors[i])
				if d<near:
					near = d
					id = i
				var other: int = N.PARENT[i-6]+6 if i>=6 else 0
				var gap := p.distance_to(Geometry2D.get_closest_point_to_segment(p,anchors[i],anchors[other]))
				if i>=6: street = minf(street,gap)
				else: south = minf(south,gap)
			var bank := 5.85+0.92*sin(p.x*0.82+p.y*0.24)+0.65*cos(p.y*0.78)+rng.randf_range(-0.67,0.67)
			var inner := Vector2((p.x+0.7)/17.4,(p.y+11)/19.3).length()
			var ridge := Vector2((p.x+9.0)/11.2,(p.y+19.0)/11.8).length()
			if near>bank and minf(inner,ridge)>1 and minf(south,street)>3.6: continue
			# The inactive foundation sits below the rising workshop deck.
			if p.length()<5.6: id = 0
			var block = get_child(id)
			var north := id>=6
			var span := street<1.77
			var top := -2.31 if north else -3.17
			var occupied := near<3.26 or south<1.6 or p.length()<7.1
			for j in range(1,6):
				if p.distance_to(anchors[j])<3.94: occupied = true
			if not occupied and not span:
				top += rng.randf_range(0.07,0.49) if north else rng.randf_range(0.26,1.28)
			var depth := rng.randf_range(0.65,2.38)+top+3.2
			var foot := Vector3(p.x,top,p.y)
			city.drum(block,foot-Vector3.UP*(depth/2+0.12),R*0.69,depth,"193342" if rng.randf()<0.6 else "284355",R*0.994,6)
			city.drum(block,foot-Vector3.UP*0.06,R*0.99,0.12,"354756" if rng.randf()<0.23 else "2c4352",-1,6)
			if occupied or span or rng.randf()<0.11: continue
			city.drum(block,foot+Vector3.UP*0.048,0.755,0.096,"a27547",-1,6)
			foot.y += 0.096
			var pad = city.group(block,foot)
			pad.rotation.y = snappedf(atan2(p.x,p.y+11),PI/6)
			var h := rng.randf_range(0.95,2.97)+(0.0 if north else 1.42)
			if p.y>5 and absf(p.x)<7.0: h = minf(h,1.26)
			var roof: String = ["1c6b74","21516d","913922","a55229","266573"][rng.randi_range(0,4)]
			var wall: String = ["723828","284358","495056","61382c"][rng.randi_range(0,3)]
			if rng.randf()<0.27:
				city.drum(pad,Vector3.UP*h/2,0.52,h,wall,-1,8)
				city.drum(pad,Vector3.UP*(h-0.27),0.535,0.18,city.LIT,-1,8)
				city.drum(pad,Vector3.UP*(h*0.33),0.546,0.084,"b78a53",-1,8)
				city.drum(pad,Vector3.UP*h,0.59,0.13,city.GOLD,-1,8)
				city.drum(pad,Vector3.UP*(h+0.57),0.62,1.02,roof,0.07,8)
				city.drum(pad,Vector3.UP*(h+1.18),0.068,0.22,city.GOLD,-1,6)
			else:
				city.box(pad,Vector3.UP*h/2,Vector3(0.89,h,0.99),wall)
				city.box(pad,Vector3.UP*(h-0.52),Vector3(0.94,0.069,1.025),"c18d53")
				city.box(pad,Vector3.UP*h,Vector3(0.98,0.092,1.08),"c88b44")
				var peak = city.drum(pad,Vector3.UP*(h+0.34),0.752,0.586,roof,0.23,4)
				peak.rotation.y = PI/4
				for sign_x in [-1,1]:
					city.box(pad,Vector3(sign_x*0.206,h-0.27,0),Vector3(0.14,0.24,1.008),city.LIT)
					city.box(pad,Vector3(0,h-0.27,sign_x*0.226),Vector3(0.905,0.24,0.14),city.LIT)
				if h>1.67:
					city.box(pad,Vector3(0,h+0.76,0),Vector3(0.22,0.31,0.24),wall)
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
	for ward in get_children():
		Batch.bake_upright(ward)
		for part in ward.get_children():
			var finish := ShaderMaterial.new()
			finish.shader = preload("res://streets.gdshader")
			finish.set_shader_parameter("origin",anchors[ward.get_index()])
			finish.set_shader_parameter("lantern",part.material_override is StandardMaterial3D)
			part.material_override = finish
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
