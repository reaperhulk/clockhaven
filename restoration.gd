extends "res://section_finish.gd"
## Northreach uses the same finish across every part of a single operation.
const N = preload("res://north.gd")
var site_id := -1
var stage := -1

func start(site, weighted: bool):
	var roots := []
	match stage:
		0:
			roots = site.chain+[site.hub,site.rail,site.bed]
		1:
			roots = [site.spindle,site.tower]
			if site.works: roots.append(site.works.root)
		2:
			roots = [site.beacon]
			if site.tram: roots.append(site.tram.root)
			if weighted and site_id%2==0: roots.append(site.weight)
	attach(roots,[site.weight] if site.weight and not weighted else [])

# The street has already warmed both upper stories before they move.
# Start each opaque casting at the same pigment as its sleeping mesh.
func copy_material(mat: Material) -> Material:
	var paint: ShaderMaterial
	if mat is StandardMaterial3D and mat.emission_enabled:
		paint = ShaderMaterial.new()
		paint.shader = preload("res://restoring.gdshader")
		paint.set_shader_parameter("pigment",mat.albedo_color)
		paint.set_shader_parameter("lamp",true)
		paint.set_shader_parameter("glow",mat.emission*mat.emission_energy_multiplier)
	elif mat is ShaderMaterial and mat.shader==preload("res://patina.gdshader"):
		paint = mat.duplicate()
		paint.shader = preload("res://restoring.gdshader")
	else:
		return super.copy_material(mat)
	paint.set_shader_parameter("starting_warmth",0.0 if stage==0 else 1.0)
	return paint

func sync(s, sites: Array):
	var id: int = s.north_site if s.north_left>0 else -1
	var level: int = s.north[id] if id>=0 else -1
	if id!=site_id or level!=stage:
		clear()
		site_id = id
		stage = level
		if id>=0: start(sites[id],N.balanced(s,id))
	if id>=0: sample(N.fraction(s,id))
