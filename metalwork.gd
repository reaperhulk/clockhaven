extends RefCounted
## Bake metalwork into one indexed mesh per moving assembly.
## Rings and toothed rims share a radial profile in the local XZ plane.

var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()

# Cameras stay above the horizon and the sun casts from above. Omit
# downward caps only on parts that always turn about the vertical axis.
# The inspection test rebuilds the same scenes with every face present.
static var full_castings := false
var horizontal: bool

func _init(flat := false):
	horizontal = flat and not full_castings

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color):
	var n := (c-a).cross(b-a).normalized()
	var k := vertices.size()
	for p in [a,b,c,d]:
		vertices.append(p)
		normals.append(n)
		colors.append(color)
	indices.append_array(PackedInt32Array([k,k+1,k+2,k,k+2,k+3]))

# Contiguous strips share the two vertices along the joint of each
# planar cap. Separate end faces keep the machined edges sharp.
var prev_top := -1
var prev_bottom := -1

func cap(a: Vector3,b: Vector3,c: Vector3,d: Vector3,normal: Vector3,color: Color,prev: int) -> int:
	var k := vertices.size()
	var i := k
	var j := k+1
	if prev>=0 and vertices[prev]==a and vertices[prev+1]==d and colors[prev]==color:
		i = prev
		j = prev+1
	else:
		vertices.append(a)
		vertices.append(d)
		k+=2
	vertices.append(b)
	vertices.append(c)
	while normals.size()<vertices.size():
		normals.append(normal)
		colors.append(color)
	# A disk (inner radius zero) has one triangle per sector.
	if a!=b: indices.append_array(PackedInt32Array([i,k,k+1]))
	if c!=d: indices.append_array(PackedInt32Array([i,k+1,j]))
	return k

# Omit only faces fully buried in a mating solid.
const SEATED := 1
const SHAFT := 2
# A flush inlay between solid borders exposes only its front.
const OUTER_WALL := 4
const INLAY := SEATED | SHAFT | OUTER_WALL

func strip(p: Vector3, q: Vector3, inner: float, y: float, h: float, color: Color, buried := 0):
	var a := p.normalized()*inner
	var b := q.normalized()*inner
	var top := Vector3.UP*(y+h*0.5)
	var low := Vector3.UP*(y-h*0.5)
	if not (buried & OUTER_WALL): quad(p+top,q+top,q+low,p+low,color.darkened(0.18))
	if inner>0 and a.is_equal_approx(b):
		# The root and base of an involute may share an angle. Only
		# the outside wall has area on that radial step.
		prev_top = -1
		prev_bottom = -1
		return
	if inner>0 and not (buried & SHAFT): quad(a+low,b+low,b+top,a+top,color.darkened(0.28))
	prev_top = cap(a+top,b+top,q+top,p+top,Vector3.UP,color,prev_top)
	prev_bottom = -1 if horizontal or buried & SEATED else cap(p+low,q+low,b+low,a+low,Vector3.DOWN,color.darkened(0.25),prev_bottom)

func radial(a: float, r: float) -> Vector3:
	return Vector3(sin(a)*r,0,cos(a)*r)

# Consecutive radius, height and finish samples on an open shell.
# Join the courses edge to edge so the glass has no metal behind it.
func shell(profile: Array, sides := 8):
	for j in sides:
		var a := radial(TAU*j/sides,1)
		var b := radial(TAU*(j+1)/sides,1)
		for k in range(1,profile.size()):
			var lo: Array = profile[k-1]
			var hi: Array = profile[k]
			quad(a*lo[0]+Vector3.UP*lo[1],a*hi[0]+Vector3.UP*hi[1],
				b*hi[0]+Vector3.UP*hi[1],b*lo[0]+Vector3.UP*lo[1],hi[2])

func ring(inner: float, outer: float, y: float, h: float, color: Color, count := 64, buried := 0):
	if inner==0 and not full_castings:
		disk(outer,y,h,color,count,horizontal or (buried & SEATED)!=0)
		return
	for i in count:
		strip(radial(TAU*i/count,outer),radial(TAU*(i+1)/count,outer),inner,y,h,color,buried)

# Turn the highlight around the journal without changing its clearance.
# The cap dips at the bore and rounds over at the lip. Shade from the
# original local radius so the result follows the shaft through a lift.
func bushing(inner: float, outer: float, y: float, h: float, color: Color, count: int, buried := 0):
	var start := vertices.size()
	ring(inner,outer,y,h,color,count,buried)
	var middle := (inner+outer)*0.5
	for i in range(start,vertices.size()):
		var p := vertices[i]
		var radial := Vector3(p.x,0,p.z)
		var outside := radial.length_squared()>middle*middle
		var axis := radial.normalized()*(1. if outside else -1.)
		var n := normals[i]
		var light: float
		if n.y>0.99:
			normals[i] = (n+axis*(.33 if outside else .42)).normalized()
			light = 1.01 if outside else .48
		elif n.y<-.99:
			continue
		else:
			var top := p.y>y
			normals[i] = (axis+Vector3.UP*(.35 if top else -.15)).normalized()
			light = (.96 if top else .50) if outside else (.48 if top else .28)
		var c := colors[i]
		colors[i] = Color(c.r*light,c.g*light,c.b*light,c.a)

# A solid cap has a single centre. Preserve the triangle order and
# separate side normals, including the last edge at the angular seam.
func disk(radius: float, y: float, h: float, color: Color, count: int, open: bool):
	var up := Vector3.UP*(y+h*0.5)
	var low := Vector3.UP*(y-h*0.5)
	var first := vertices.size()
	for i in (1 if open else 2):
		var offset := low if i else up
		var normal := Vector3.DOWN if i else Vector3.UP
		var tint := color.darkened(0.25) if i else color
		for j in range(-1,count+1):
			vertices.append(offset if j<0 else radial(TAU*j/count,radius)+offset)
			normals.append(normal)
			colors.append(tint)
	var bottom := first+count+2
	for i in count:
		var a := first+1+i
		var b := bottom+1+i
		var p := vertices[a]
		var q := vertices[a+1]
		quad(p,q,Vector3(q.x,low.y,q.z),Vector3(p.x,low.y,p.z),color.darkened(0.18))
		indices.append_array(PackedInt32Array([first,a+1,a]))
		if not open: indices.append_array(PackedInt32Array([b,b+1,bottom]))
	prev_top = -1
	prev_bottom = -1

# Roll an involute off the base circle. A 25° pressure angle keeps the
# smallest (12-tooth) pinion above the undercut limit for full-depth teeth.
const PRESSURE_ANGLE := deg_to_rad(25.0)

static func half_width(teeth: int, pitch: float, radius: float) -> float:
	var base := pitch*cos(PRESSURE_ANGLE)
	var angle := acos(clampf(base/radius,0.0,1.0))
	return (PI/2-0.035)/teeth + tan(PRESSURE_ANGLE)-PRESSURE_ANGLE - (tan(angle)-angle)

# Spherical involute of a straight bevel gear. Roll a great circle off
# the base cone. Scale the same direction onto both ends of the face.
static func cone_roll(polar: float, base: float) -> float:
	var t := acos(clampf(cos(polar)/cos(base),-1,1))
	return t/sin(base)-atan2(sin(t),sin(base)*cos(t))

# Both shafts point away from the apex along local -Y. Pitch cones
# bisect a right angle. The ring of teeth seats on a 0.10 radius boss.
func miter(teeth: int, phase: float, color: Color):
	var pitch := PI/4
	var base := asin(sin(pitch)*cos(PRESSURE_ANGLE))
	var module := 2*sin(pitch)/teeth
	var half := (PI/2-0.035)/teeth+cone_roll(pitch,base)
	var profile: Array[Vector2] = []
	for polar in [pitch-1.25*module,base,lerpf(base,pitch,0.45),pitch,pitch+0.5*module,pitch+module]:
		var width := half-cone_roll(polar,base)
		if polar<base: width += 0.002
		profile.append(Vector2(-width,polar))
	for j in range(profile.size()-1,-1,-1):
		profile.append(Vector2(-profile[j].x,profile[j].y))
	var previous := profile[-1]
	var a := phase+previous.x-TAU/teeth
	var v := radial(a,sin(previous.y))-Vector3.UP*cos(previous.y)
	var foot := radial(a,0.10)
	for i in teeth:
		for point in profile:
			a = phase+i*TAU/teeth+point.x
			var w := radial(a,sin(point.y))-Vector3.UP*cos(point.y)
			var next := radial(a,0.10)
			var shade := color.lightened(0.26) if point.y==previous.y and point.y>pitch else color
			quad(v*0.22,w*0.22,w*0.36,v*0.36,shade)
			quad(foot-Vector3.UP*0.18,next-Vector3.UP*0.18,w*0.22,v*0.22,color)
			quad(next-Vector3.UP*0.30,foot-Vector3.UP*0.30,v*0.36,w*0.36,color.darkened(0.15))
			# Share the exact angular cuts with the end plates. A
			# uniform cylinder leaves slivers of sky between chords.
			strip(foot,next,0,-0.24,0.12,color.darkened(0.2),OUTER_WALL)
			foot = next
			previous = point
			v = w

# Each involute normal is tangent to the base circle. The section
# below that circle extends radially down to the root. Share vertices
# along a curved flank, keeping the crest and root corners sharp.
func flank_edge(p: Vector3, up: Vector3, direction: float, color: Color) -> int:
	var normal := radial(direction,1.0)
	var k := vertices.size()
	vertices.append(p+up)
	vertices.append(p-up)
	normals.append(normal)
	normals.append(normal)
	colors.append(color)
	colors.append(color)
	return k

enum Detail { FULL, DISTANT, DIAL }

func rim(r: float, teeth: int, h: float, color: Color, involute := false, detail := Detail.FULL, seat_apothem := 0.0):
	var unit := r/teeth
	var last := radial(-0.5*TAU/teeth,r-2.5*unit)
	var outline := []
	var directions := PackedFloat64Array()
	if involute:
		var flank := []
		var base := r*cos(PRESSURE_ANGLE)
		# Always sample the root, pitch circle and tip. Small pinions
		# curve more sharply near the base circle and need a fourth
		# point even at a pitch radius of 18 pixels.
		var samples := [r-2.5*unit]
		if detail==Detail.FULL or (detail==Detail.DISTANT and teeth<20):
			samples.append(maxf(base,r-2.1*unit))
		samples.append(r)
		if detail==Detail.FULL: samples.append(r+unit)
		samples.append(r+2*unit)
		for radius in samples:
			flank.append(Vector2(-half_width(teeth,r,radius), radius))
		outline.append_array(flank)
		flank.reverse()
		for point in flank:
			outline.append(Vector2(-point.x,point.y))
		for point in outline:
			var pressure := acos(minf(1.0,base/point.y))
			directions.append(point.x+signf(point.x)*(PI/2-pressure))
	else:
		for step in [Vector2(-0.34,-2.5),Vector2(-0.16,1.87),Vector2(0.16,1.87),Vector2(0.34,-2.5)]:
			outline.append(Vector2(step.x*TAU/teeth,r+step.y*unit))
	outline.append(Vector2(PI/teeth,r-2.5*unit))
	# Keep every contact point on the outer flank. The bore needs only
	# two facets per tooth. Fan each flat cap from the bore at the tooth
	# centre, including radial steps whose endpoints share an angle.
	var up := Vector3.UP*h*0.5
	var bore := r-3.65*unit
	# The seat spans both faces of the tooth ring. Fit the bore
	# inside its narrowest chord, even on 14-sided clock inserts.
	if seat_apothem>0: bore = minf(bore,seat_apothem-0.01*unit)
	var wall := full_castings or seat_apothem==0
	var start := radial(-PI/teeth,bore)
	var root := last
	var left := start
	var paint := color.darkened(0.18)
	var tip := directions.size()/2
	var upper := -1
	var lower := -1
	for i in teeth:
		var angle := i*TAU/teeth
		var mid := radial(angle,bore)
		var right := start if i==teeth-1 else radial(angle+PI/teeth,bore)
		if wall:
			quad(left-up,mid-up,mid+up,left+up,color.darkened(0.28))
			quad(mid-up,right-up,right+up,mid+up,color.darkened(0.28))
		var face := PackedVector3Array([mid,left,last])
		var prior := -1
		for j in outline.size():
			var point: Vector2 = outline[j]
			var next := radial(angle+point.x,point.y)
			if i==teeth-1 and point==outline.back(): next = root
			if involute and j>0 and j!=tip and j<directions.size():
				if prior<0: prior = flank_edge(last,up,angle+directions[j-1],paint)
				var edge := flank_edge(next,up,angle+directions[j],paint)
				indices.append_array(PackedInt32Array([prior,edge,edge+1,prior,edge+1,prior+1]))
				prior = edge
			else:
				quad(last+up,next+up,next-up,last-up,paint)
				prior = -1
			face.append(next)
			last = next
		face.append(right)
		upper = tooth_cap(face,up,color,upper)
		if not horizontal: lower = tooth_cap(face,-up,color.darkened(0.25),lower)
		left = right

# The previous sector ends at the same root and bore as this one,
# in reverse order. Keep these indices local to a single cap and rim.
func tooth_cap(face: PackedVector3Array, offset: Vector3, color: Color, seam := -1) -> int:
	var k := vertices.size()
	var normal := offset.normalized()
	for i in face.size():
		if seam>=0 and (i==1 or i==2): continue
		vertices.append(face[i]+offset)
		normals.append(normal)
		colors.append(color)
	if seam>=0:
		if offset.y>0:
			indices.append_array(PackedInt32Array([k,seam-1,seam,k,k+1,seam-1]))
		else:
			indices.append_array(PackedInt32Array([k,seam,seam-1,k,seam-1,k+1]))
	var step := 1 if offset.y>0 else 0
	for i in range(k+1,vertices.size()-1):
		indices.append(k)
		indices.append(i+step)
		indices.append(i+1-step)
	return -1 if full_castings else vertices.size()-1

func bar(angle: float, start: float, end: float, width: float, y: float, h: float, color: Color, skew := 0.0, recessed := false, seated_tip := false, seated_base := false):
	var side := radial(angle+PI/2,width/2)
	var a := radial(angle,start)+Vector3.UP*(y+h/2)
	var b := radial(angle,end)+Vector3.UP*(y+h/2)+radial(angle+PI/2,skew)
	var v := Vector3.UP*h
	var corners := [a-side,a+side,b+side,b-side]
	quad(corners[0],corners[1],corners[2],corners[3],color)
	if not horizontal and (not seated_base or full_castings): quad(corners[3]-v,corners[2]-v,corners[1]-v,corners[0]-v,color)
	for i in range(1 if recessed else 0,4):
		if i==2 and seated_tip and not full_castings: continue
		var p: Vector3 = corners[i]
		var q: Vector3 = corners[(i+1)%4]
		quad(p,q,q-v,p-v,color.darkened(0.25))

func bake() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func attach(parent: Node3D, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = bake()
	node.material_override = material
	parent.add_child(node)
	return node

# Open an annular casting from a narrow seat without passing the teeth
# through the center. Only the unfinished casting needs a blend shape.
func attach_folded(parent: Node3D, material: Material, operation: Node3D, radius: float):
	fold_casting(attach(parent,material),operation,radius)

static func fold_casting(part: MeshInstance3D, operation: Node3D, radius: float, fixed_bore := 0.0) -> Array:
	var installed := part.mesh
	var arrays := installed.surface_get_arrays(0)
	var folded: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX].duplicate()
	for i in folded.size():
		var point := folded[i]
		var r := Vector2(point.x,point.z).length()
		# Keep the keyed bore fixed. Leave room for chord sag on
		# the wider, folded blades just outside the spindle.
		if r<=fixed_bore+0.00001: continue
		var scale := radius/r
		folded[i] = Vector3(point.x*scale,point.y,point.z*scale)
	return attach_stroke(part,operation,folded,arrays)

static func attach_stroke(part: MeshInstance3D, operation: Node3D, folded: PackedVector3Array, arrays := []) -> Array:
	var installed := part.mesh
	if arrays.is_empty(): arrays = installed.surface_get_arrays(0)
	var casting := ArrayMesh.new()
	casting.add_blend_shape("Folded")
	casting.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = folded
	shape[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
	casting.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[shape])
	part.mesh = casting
	var pieces: Array = operation.get_meta("casting",[])
	var stroke := [part,installed,casting]
	pieces.append(stroke)
	operation.set_meta("casting",pieces)
	return stroke
