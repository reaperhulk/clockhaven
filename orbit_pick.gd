extends RefCounted
## Pick an orbit pivot only on Shift-click. Test the visible castings
## directly so the moving kingdom needs no extra collision bodies.
const Bridge = preload("res://bridge_batch.gd")
const District = preload("res://archipelago.gd")

var origin: Vector3
var end: Vector3
var found := false
var offset: Vector3

func pick(root: Node3D, camera: Camera3D, point: Vector2) -> Vector3:
	found = false
	origin = camera.project_ray_origin(point)
	offset = camera.global_basis.x*(camera.size/800.0*0.01)
	end = origin+camera.project_ray_normal(point)*camera.far
	visit(root)
	return end if found else camera.project_position(point,32)

func visit(node: Node):
	if node is Node3D and not node.visible: return
	if node is MeshInstance3D and node.mesh and not node.mesh is QuadMesh:
		probe(node.mesh,node.global_transform,node)
	elif node is Bridge.Draw:
		# The original joints are hidden when batched. Use the same live
		# transforms as the renderer without reading instances back from
		# the GPU (the headless renderer does not retain them).
		for part in node.live: probe(node.multimesh.mesh,part.global_transform)
	elif node is District.SocketGears:
		for wheel in node.wheels: probe(node.multimesh.mesh,wheel.global_transform)
	elif node is MultiMeshInstance3D and node.multimesh:
		var group: MultiMesh = node.multimesh
		var count := group.visible_instance_count
		if count<0: count = group.instance_count
		for i in count:
			probe(group.mesh,node.global_transform*group.get_instance_transform(i))
	for child in node.get_children(): visit(child)

func probe(mesh: Mesh, pose: Transform3D, part: MeshInstance3D = null):
	if not mesh or pose.basis.determinant()==0: return
	var inverse := pose.affine_inverse()
	var a := inverse*origin
	var b := inverse*end
	if mesh.get_aabb().intersects_segment(a,b)==null: return
	var surface: TriangleMesh
	if part and part.get_blend_shape_count()==1 and part.get_blend_shape_value(0)>0:
		# The live folded wheel has one indexed surface and a single
		# normalized target. The installed profile would fill empty space.
		var data := mesh.surface_get_arrays(0)
		var folded: PackedVector3Array = mesh.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX]
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var weight := part.get_blend_shape_value(0)
		var faces := PackedVector3Array()
		for i in data[Mesh.ARRAY_INDEX]: faces.append(vertices[i].lerp(folded[i],weight))
		surface = TriangleMesh.new()
		if not surface.create_from_faces(faces): return
	else:
		surface = mesh.generate_triangle_mesh()
	if not surface: return
	var hit := surface.intersect_segment(a,b)
	# A ray exactly on a shared triangle edge can miss both faces.
	# Probe a hundredth of a pixel beside it, only up to the nearest
	# hit so a deeper surface can never replace the visible one.
	var step := inverse.basis*offset
	var limit: Vector3 = hit.position if hit else b
	var adjacent := surface.intersect_segment(a+step,limit+step)
	if adjacent or hit:
		end = pose*(adjacent.position-step if adjacent else hit.position)
		found = true
