extends RefCounted
## One set of pigments per active lift. Keep the normal opaque pass, including
## tool marks and shadows, and return the shared materials before batching.
var originals := {}
var paints := {}
var strokes := {}
var travel := -1.0
var early_color := false

func copy_material(mat: Material) -> Material:
	return mat.duplicate()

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
		if part.has_meta("color_stroke") and mat is ShaderMaterial:
			var local := copy_material(mat)
			strokes[part] = [local,part.get_meta("color_stroke")]
			originals[part] = mat
			part.material_override = local
			continue
		if not paints.has(mat):
			# These unique materials receive live updates during a lift.
			# A duplicate would freeze the belt or the Sun at pickup.
			var live: bool = mat is ShaderMaterial and mat.shader in [
				preload("res://solar.gdshader"),preload("res://race_belt.gdshader")]
			paints[mat] = mat if live else copy_material(mat)
		originals[part] = mat
		part.material_override = paints[mat]

func sample(t: float):
	if travel == t: return
	travel = t
	for part in strokes:
		var stroke: Array = strokes[part]
		var span: Vector2 = stroke[1]
		stroke[0].set_shader_parameter("saturation",smoothstep(span.x,span.y,t))
	var tint := preload("res://assembly.gd").early_rise(t) if early_color else t
	var amount := smoothstep(0,1,tint)
	for mat in paints:
		var paint = paints[mat]
		if paint is ShaderMaterial:
			paint.set_shader_parameter("saturation",amount)
		elif paint is StandardMaterial3D:
			var gray: float = mat.albedo_color.get_luminance()
			paint.albedo_color = Color(gray,gray,gray).lerp(mat.albedo_color,amount)
			paint.emission_energy_multiplier = mat.emission_energy_multiplier*amount

func clear():
	for mat in paints:
		if paints[mat]==mat: mat.set_shader_parameter("saturation",1.0)
	for part in originals:
		var mat: Material = originals[part]
		var paint: Material = strokes[part][0] if strokes.has(part) else paints[mat]
		if part.material_override==paint: part.material_override = mat
	strokes.clear()
	originals.clear()
	paints.clear()
	travel = -1.0
