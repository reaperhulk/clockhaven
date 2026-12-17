extends RefCounted
## The wide camera sees the entire bridge network. Group matching
## castings there, but let the renderer cull each part in close views.
## All bridge joints remain independent, including the two clutch paths.
class Draw extends MultiMeshInstance3D:
	var parts: Array[MeshInstance3D] = []
	var live: Array[MeshInstance3D] = []

	func _init(group: Array):
		hide()
		parts.assign(group)
		material_override = parts[0].material_override
		cast_shadow = parts[0].cast_shadow
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = parts[0].mesh
		multimesh.instance_count = parts.size()
		for part in parts: part.mesh = multimesh.mesh

	func enable(value: bool):
		live.clear()
		for part in parts:
			part.visible = not value
			if value and part.get_parent().is_visible_in_tree(): live.append(part)
		multimesh.visible_instance_count = live.size()
		visible = value

	func sync():
		# The archipelago sits at the world origin. Use the original
		# joint matrices without decomposing their rotation or scale.
		for i in live.size():
			multimesh.set_instance_transform(i,live[i].global_transform)

	# Unlike a seated bridge, balloons and tower faces can appear at
	# different points in their cam stroke. Keep individual culling until
	# every joint in a group is exposed.
	func sync_group(overview: bool):
		if overview:
			for part in parts:
				if not part.get_parent().is_visible_in_tree():
					overview = false
					break
		if visible!=overview: enable(overview)
		if overview:
			if multimesh.mesh!=parts[0].mesh: multimesh.mesh = parts[0].mesh
			sync()

static func collect(groups: Dictionary, part: MeshInstance3D):
	# Compare every indexed surface including vertex colors and finish.
	if part.mesh.get_surface_count()!=1: return
	var key := [part.material_override,part.cast_shadow,part.mesh.surface_get_arrays(0)]
	if not groups.has(key): groups[key] = []
	groups[key].append(part)

static func prepare(map) -> Array[Draw]:
	var groups := {}
	for i in map.lines:
		var line = map.lines[i]
		for assembly in [line,line.base,map.pinions[i],map.hinges[2*i-2],map.hinges[2*i-1]]:
			for part: MeshInstance3D in assembly.find_children("*","MeshInstance3D",true,false):
				# The enamel pins change visibility independently of the bridge.
				if part in line.positioners or part==line.punch: continue
				collect(groups,part)
	return assemble(map,groups)

static func assemble(map, groups: Dictionary) -> Array[Draw]:
	var batches: Array[Draw] = []
	for group in groups.values():
		if group.size()<2: continue
		var batch := Draw.new(group)
		map.add_child(batch)
		batches.append(batch)
	return batches

static func districts(map, districts: Array, visible_only := false) -> Array:
	var groups := {}
	for district in districts:
		for part in district.find_children("*","MeshInstance3D",true,false):
			if not part.visible or not part.mesh: continue
			if visible_only and not part.is_visible_in_tree(): continue
			var key := [part.mesh,part.material_override,part.cast_shadow]
			if not groups.has(key): groups[key] = []
			groups[key].append(part)
	return assemble(map,groups)
