extends RefCounted
## One set of pigments per active lift. Keep the normal opaque pass, including
## tool marks and shadows, and return the shared materials before batching.
var originals := {}
var paints := {}
var travel := -1.0

func attach(roots: Array, excluded: Array = []):
	# Skip whole dormant districts before walking their individual castings.
	var pending := roots.duplicate()
	while not pending.is_empty():
		var part: Node = pending.pop_back()
		if part in excluded: continue
		if part.get_child_count(): pending.append_array(part.get_children())
		if not part is GeometryInstance3D: continue
		var mat: Material = part.material_override
		if not mat: continue
		if not paints.has(mat): paints[mat] = mat.duplicate()
		originals[part] = mat
		part.material_override = paints[mat]

func sample(t: float):
	if travel == t: return
	travel = t
	var amount := smoothstep(0,1,t)
	for mat in paints:
		var paint = paints[mat]
		if paint is ShaderMaterial:
			paint.set_shader_parameter("saturation",amount)
		elif paint is StandardMaterial3D:
			var gray: float = mat.albedo_color.get_luminance()
			paint.albedo_color = Color(gray,gray,gray).lerp(mat.albedo_color,amount)
			paint.emission_energy_multiplier = mat.emission_energy_multiplier*amount

func clear():
	for part in originals:
		part.material_override = originals[part]
	originals.clear()
	paints.clear()
	travel = -1.0
