extends RefCounted
## Merge rigid pieces in their common parent's coordinates. An articulated
## branch keeps its own local origin, so changing the joint still moves it.
## Store the paint and polish per vertex to share a draw across finishes.
static var painted: ShaderMaterial

# Use only on assemblies whose local Y remains upright throughout play.
static func bake_upright(root: Node3D, metal: ShaderMaterial = null):
	bake(root,not preload("res://metalwork.gd").full_castings,metal)

static func bake(root: Node3D, upright := false, metal: ShaderMaterial = null):
	if not painted:
		painted = ShaderMaterial.new()
		painted.shader = preload("res://patina.gdshader")
		painted.set_shader_parameter("painted_batch",true)
	var batches := {}
	var pigments := PackedColorArray()
	collect(root, Transform3D.IDENTITY, batches, pigments, upright, metal)
	for material in batches:
		var part := MeshInstance3D.new()
		if material == painted:
			var arrays: Array = batches[material].commit_to_arrays()
			assert(arrays[Mesh.ARRAY_VERTEX].size() == pigments.size())
			arrays[Mesh.ARRAY_COLOR] = pigments
			# Patina samples local position. Primitive meshes supply UVs
			# and tangent frames for mapping textures we never use here.
			# Limit this to the painted batch so animated belts retain UVs.
			arrays[Mesh.ARRAY_TEX_UV] = null
			arrays[Mesh.ARRAY_TANGENT] = null
			if upright: skip_bottoms(arrays)
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			part.mesh = mesh
		else:
			part.mesh = batches[material].commit()
		part.material_override = material
		if material is StandardMaterial3D and material.emission_enabled:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(part)

# The orthographic camera always looks down. On upright assemblies,
# even at the shallowest orbit, downward-facing box caps are backfaces.
# Keep all sloped faces, including the facets around drum bases.
static func skip_bottoms(arrays: Array):
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var source: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var indices := PackedInt32Array()
	indices.resize(source.size())
	var n := 0
	for i in range(0,source.size(),3):
		var a := source[i]
		var b := source[i+1]
		var c := source[i+2]
		if normals[a].y < -0.99999 and normals[b].y < -0.99999 and normals[c].y < -0.99999:
			continue
		indices[n] = a
		indices[n+1] = b
		indices[n+2] = c
		n += 3
	if n and n<source.size():
		indices.resize(n)
		arrays[Mesh.ARRAY_INDEX] = indices

static func collect(parent: Node3D, basis: Transform3D, batches: Dictionary, pigments: PackedColorArray, upright: bool, metal: ShaderMaterial):
	for child in parent.get_children():
		if child.has_meta("joint"):
			continue
		var pose: Transform3D = basis * child.transform
		if child is MeshInstance3D:
			# Each drum owns its CylinderMesh. Skip the unseen base before
			# tessellation. Keep both caps on clock faces and horizontal rods.
			if upright and child.mesh is CylinderMesh and pose.basis.y.normalized().is_equal_approx(Vector3.UP):
				child.mesh.cap_bottom = false
			var mat = child.material_override
			if mat==painted or (upright and metal and mat==metal):
				# Completed lifts can contain rigid subassemblies already baked.
				# Keep their per-vertex pigment and polish in the combined mesh.
				# District metal uses alpha one as its exact polish
				# selector. Keep the authored vertex colors and normals.
				var colors: PackedColorArray = child.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
				pigments.append_array(colors)
				mat = painted
			elif mat is ShaderMaterial and mat.shader == painted.shader and mat != painted and not mat.get_shader_parameter("use_mesh_color"):
				var color: Color = mat.get_shader_parameter("pigment")
				color.a = mat.get_shader_parameter("polish")
				var colors := PackedColorArray()
				colors.resize(child.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size())
				colors.fill(color)
				pigments.append_array(colors)
				mat = painted
			if not batches.has(mat):
				var surface := SurfaceTool.new()
				surface.begin(Mesh.PRIMITIVE_TRIANGLES)
				batches[mat] = surface
			batches[mat].append_from(child.mesh, 0, pose)
			child.free()
		else:
			collect(child, pose, batches, pigments, upright, metal)
			if child.get_child_count() == 0:
				child.free()
