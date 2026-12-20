extends RefCounted
## One antialiased canvas mesh per distinct progress state. The camera
## only changes the center, so a pan never rebuilds the arc geometry.
const RADIUS := 15.
var cache := {}
var vertices := PackedVector2Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()

func arc(radius: float, start: float, end: float, width: float, color: Color, closed := false):
	var steps := ceili((end-start)*radius*.85)
	var half := width*.5
	var clear := Color(color,0.)
	# Cover half a logical pixel on each side of the nominal stroke.
	var radii := [radius-half-.5,radius-half+.5,radius+half-.5,radius+half+.5]
	var first := vertices.size()
	for j in range(0 if closed else -1,steps+(1 if closed else 2)):
		var angle := lerpf(start,end,clampf(float(j)/steps,0.,1.))
		var axis := Vector2.from_angle(angle)
		var offset := Vector2.ZERO
		if not closed:
			if j<=0: offset = axis.orthogonal()*(.5 if j<0 else -.5)
			if j>=steps: offset = axis.orthogonal()*(-.5 if j>steps else .5)
		var begin := vertices.size()
		for k in 4:
			vertices.append(axis*radii[k]+offset)
			colors.append(clear if j<0 or j>steps or k==0 or k==3 else color)
			if begin!=first and k<3:
				var n := begin+k
				indices.append_array(PackedInt32Array([n-4,n-3,n,n,n-3,n+1]))

func mesh(h,count: Vector2i,hover: bool) -> ArrayMesh:
	var key := Vector3i(count.x,count.y,int(hover))
	if cache.has(key): return cache[key]
	vertices.clear()
	colors.clear()
	indices.clear()
	arc(RADIUS,0.,TAU,6.,h.INK,true)
	var pitch := TAU/count.y
	for j in count.y:
		var a := j*pitch-PI/2
		arc(RADIUS,a+.12,a+pitch-.12,4. if hover else 2.5,h.MINT if j<count.x else h.GOLD)
	if hover: arc(RADIUS+5,0.,TAU,1.5,h.WHITE,true)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var ring := ArrayMesh.new()
	ring.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	cache[key] = ring
	return ring
