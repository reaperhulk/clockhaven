extends RefCounted
## Bake flat-shaded metalwork into one indexed mesh per moving assembly.
## Rings and toothed rims share a radial profile in the local XZ plane.

var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color):
	var n := (c-a).cross(b-a).normalized()
	var k := vertices.size()
	for p in [a,b,c,d]:
		vertices.append(p)
		normals.append(n)
		colors.append(color)
	indices.append_array(PackedInt32Array([k,k+1,k+2,k,k+2,k+3]))

func strip(p: Vector3, q: Vector3, inner: float, y: float, h: float, color: Color):
	var a := p.normalized()*inner
	var b := q.normalized()*inner
	var top := Vector3.UP*(y+h*0.5)
	var low := Vector3.UP*(y-h*0.5)
	quad(a+top,b+top,q+top,p+top,color)
	quad(p+low,q+low,b+low,a+low,color.darkened(0.25))
	quad(p+top,q+top,q+low,p+low,color.darkened(0.18))
	quad(a+low,b+low,b+top,a+top,color.darkened(0.28))

func radial(a: float, r: float) -> Vector3:
	return Vector3(sin(a)*r,0,cos(a)*r)

func ring(inner: float, outer: float, y: float, h: float, color: Color, count := 64):
	for i in count:
		strip(radial(TAU*i/count,outer),radial(TAU*(i+1)/count,outer),inner,y,h,color)

# Roll an involute off the base circle. A 25° pressure angle keeps the
# smallest (12-tooth) pinion above the undercut limit for full-depth teeth.
static func half_width(teeth: int, pitch: float, radius: float) -> float:
	var pressure := deg_to_rad(25.0)
	var base := pitch*cos(pressure)
	var angle := acos(clampf(base/radius,0.0,1.0))
	return (PI/2-0.035)/teeth + tan(pressure)-pressure - (tan(angle)-angle)

func rim(r: float, teeth: int, h: float, color: Color, involute := false):
	var unit := r/teeth
	var last := radial(-0.5*TAU/teeth,r-2.5*unit)
	var outline := []
	if involute:
		var flank := []
		var base := r*cos(deg_to_rad(25.0))
		for radius in [r-2.5*unit, maxf(base,r-2.1*unit), r, r+unit, r+2*unit]:
			flank.append(Vector2(-half_width(teeth,r,radius), radius))
		outline.append_array(flank)
		flank.reverse()
		for point in flank:
			outline.append(Vector2(-point.x,point.y))
	else:
		for step in [Vector2(-0.34,-2.5),Vector2(-0.16,1.87),Vector2(0.16,1.87),Vector2(0.34,-2.5)]:
			outline.append(Vector2(step.x*TAU/teeth,r+step.y*unit))
	outline.append(Vector2(PI/teeth,r-2.5*unit))
	for i in teeth:
		for point in outline:
			var next := radial(i*TAU/teeth+point.x,point.y)
			strip(last,next,r-3.65*unit,0,h,color)
			last = next

func bar(angle: float, start: float, end: float, width: float, y: float, h: float, color: Color, skew := 0.0):
	var side := radial(angle+PI/2,width/2)
	var a := radial(angle,start)+Vector3.UP*(y+h/2)
	var b := radial(angle,end)+Vector3.UP*(y+h/2)+radial(angle+PI/2,skew)
	var v := Vector3.UP*h
	var corners := [a-side,a+side,b+side,b-side]
	quad(corners[0],corners[1],corners[2],corners[3],color)
	quad(corners[3]-v,corners[2]-v,corners[1]-v,corners[0]-v,color)
	for i in 4:
		var p: Vector3 = corners[i]
		var q: Vector3 = corners[(i+1)%4]
		quad(p,q,q-v,p-v,color.darkened(0.25))

func attach(parent: Node3D, material: Material) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	parent.add_child(node)
	return node
