extends RefCounted
## Geometry in the lifting nut's local frame. Each sleeve origin is
## the top face of its collar. Positive relative yaw advances the screw.
const Metalwork = preload("res://metalwork.gd")
const UP := Vector3.UP
const GOLD := Color("e2a54c")
const BORE := 0.117
const FACETS := 24

# The thrust bearing runs between the stationary pedestal and the
# underside of the rotating copper hub. Keep the spacing independent
# of the tooth LOD and the number of extended mast sections.
const JOURNAL := .046
const SEAT := .17
const TRACK := .182
const BALL := .029
const PITCH := .094
const LID := TRACK+2*BALL
const BALLS := 8

static func bearing_cage() -> ArrayMesh:
	var m := Metalwork.new()
	var center := TRACK+BALL
	for j in 32:
		var enamel := Color("58eee1") if j==0 else Color("20606a")
		m.strip(m.radial(TAU*j/32,.136),m.radial(TAU*(j+1)/32,.136),.127,center,.011,enamel)
	for i in BALLS:
		var angle := TAU*i/BALLS
		var origin := m.radial(angle,PITCH)+UP*center
		# Unmarked steel balls are rotationally symmetric. Bake them
		# into the moving cage and shade with radial normals.
		var lo := m.vertices.size()
		for row in 7:
			var t := PI*(row/6.-.5)
			var hi := m.vertices.size()
			for j in (1 if row in [0,6] else 10):
				var normal := m.radial(TAU*j/10,cos(t))+UP*sin(t)
				m.vertices.append(origin+normal*BALL)
				m.normals.append(normal)
				m.colors.append(Color("fff1c5"))
			if row>0:
				for j in 10:
					var k := (j+1)%10
					if row==1: m.indices.append_array([lo,hi+j,hi+k])
					elif row==6: m.indices.append_array([lo+j,hi,lo+k])
					else: m.indices.append_array([lo+j,hi+j,hi+k,lo+j,hi+k,lo+k])
			lo = hi
		m.bar(angle+PI/BALLS,.064,.131,.009,center,.010,GOLD,0,false,true)
	return m.bake()

static func sleeve(i: int, lead: float, base_length: float) -> ArrayMesh:
	var m := Metalwork.new(true)
	var facets := clampi(ceili(lead/0.018),FACETS,192)
	var radius := 0.125-0.015*i
	var inner := radius-0.008 if i<4 else 0.0
	var length := base_length if i==0 else 0.50
	var wall := Color("337276") if i%2 else Color("8e4528")
	m.ring(inner,radius,-(length+0.036)/2,length-0.036,wall,facets)
	for j in facets:
		var color := Color("64e8de") if j==0 and i<4 else GOLD
		m.strip(m.radial(TAU*j/facets,radius+0.012),m.radial(TAU*(j+1)/facets,radius+0.012),inner,-0.018,0.036,color)
	if i:
		# Sample on the same generators as the wall so the ridge meets
		# even the flats. Leave runout above and below the working stroke.
		var steps := maxi(1,floori(0.44*facets/lead))
		var flank := UP*0.010
		for j in steps:
			var p := m.radial(TAU*j/facets,1)
			var q := m.radial(TAU*(j+1)/facets,1)
			var a := p*radius-UP*(0.047+j*lead/facets)
			var b := q*radius-UP*(0.047+(j+1)*lead/facets)
			var c := b+q*0.005
			var d := a+p*0.005
			m.quad(a+flank,b+flank,c,d,Color("ffd583"))
			m.quad(d,c,b-flank,a-flank,GOLD)
	return m.bake()

# The seams, hoops and cloth share vertices along each boundary, including
# at the sharply curved ends where cylindrical bands would leave gaps.
static func point(t: float, angle: float, raise_by: float) -> Vector3:
	var radius := 0.0 if absf(t)==PI/2 else (0.98+raise_by)*cos(t)
	return Vector3((1.9+raise_by)*sin(t),radius*cos(angle),radius*sin(angle))

# Four adjoining silk panels share the center of a compass rose.
# Split each panel along the rays so the stitching follows the cloth
# and has no second surface fighting it at a distance.
static func compass(m, panel: Array, center: int, color: Color):
	var o: Vector3 = panel[center]
	var x: Vector3 = panel[(center+1)%4]
	var corner: Vector3 = panel[(center+2)%4]
	var y: Vector3 = panel[(center+3)%4]
	var a := o.lerp(x,0.84)
	var b := o.lerp(y,0.84)
	var inside := o.lerp(corner,0.19)
	var edge := o.lerp(corner,0.31)
	var ax := o.lerp(x,0.96)
	var by := o.lerp(y,0.96)
	m.quad(o,a,inside,b,Color("ffe195") if center%2 else GOLD)
	m.quad(a,ax,edge,inside,Color("742423"))
	m.quad(inside,edge,by,b,Color("742423"))
	m.quad(ax,x,corner,edge,color)
	m.quad(edge,corner,y,by,color)

static func envelope() -> ArrayMesh:
	var m := Metalwork.new()
	var ribs := [-1.56,-1.18,-0.75,0.0,0.75,1.18,1.56]
	var sections := [-PI/2,-1.43,-1.30,-1.16]
	for k in ribs.size():
		var x: float = ribs[k]
		var t := asin(x/1.90)
		for d in [-0.024,-0.015,0.015,0.024]: sections.append(t+d)
		if k+1<ribs.size(): sections.append((t+asin(ribs[k+1]/1.90))/2)
	sections.append_array([1.16,1.30,1.43,PI/2])
	var silk := [Color("972f26"),Color("ae4231"),Color("a13928"),Color("882621")]
	var seams := []
	for j in 32:
		var angle := TAU*j/32
		if j%16 in [7,9]: seams.append(angle-0.028)
		seams.append(angle)
	seams.append(TAU)
	for i in sections.size()-1:
		var t: float = sections[i]
		var u: float = sections[i+1]
		var end := i<2 or i>=sections.size()-3
		var band := (i-4)%5 if i>=4 and i<sections.size()-5 else -1
		for k in seams.size()-1:
			var a: float = seams[k]
			var b: float = seams[k+1]
			var j := floori((a+b)*16/TAU)
			var color: Color = silk[j%4]
			if j%16 in [7,8]: color = Color("105263")
			if b-a<0.04: color = Color("ffc560")
			if end or band in [0,1,2]: color = GOLD if band!=1 else Color("ffcf72")
			var l := 0.012 if band in [1,2] else 0.0
			var r := 0.012 if band in [0,1] else 0.0
			var p := point(t,a,l)
			var q := point(u,a,r)
			var v := point(u,b,r)
			var w := point(t,b,l)
			var upper := j in [4,5,26,27]
			if band in [3,4] and upper:
				var first := j in [4,26]
				var center := (2 if first else 1) if band==3 else (3 if first else 0)
				compass(m,[p,q,v,w],center,color)
			elif i==0 or i==sections.size()-2:
				m.cap(w,p,q,v,Vector3.LEFT if i==0 else Vector3.RIGHT,color,-1)
			else:
				m.quad(p,q,v,w,color)
	return m.bake()
