extends RefCounted
## Merge rigid pieces in their common parent's coordinates. An articulated
## branch keeps its own local origin, so changing the joint still moves it.

static func bake(root: Node3D):
	var batches := {}
	collect(root, Transform3D.IDENTITY, batches)
	for material in batches:
		var part := MeshInstance3D.new()
		part.mesh = batches[material].commit()
		part.material_override = material
		if material is StandardMaterial3D and material.emission_enabled:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(part)

static func collect(parent: Node3D, basis: Transform3D, batches: Dictionary):
	for child in parent.get_children():
		if child.has_meta("joint"):
			continue
		var pose: Transform3D = basis * child.transform
		if child is MeshInstance3D:
			var mat = child.material_override
			if not batches.has(mat):
				var surface := SurfaceTool.new()
				surface.begin(Mesh.PRIMITIVE_TRIANGLES)
				batches[mat] = surface
			batches[mat].append_from(child.mesh, 0, pose)
			child.free()
		else:
			collect(child, pose, batches)
			if child.get_child_count() == 0:
				child.free()
