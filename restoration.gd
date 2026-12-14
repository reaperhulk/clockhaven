extends RefCounted
## One funded operation at a time. The front follows completed shaft
## travel including stalls, reloads and changes of drive ratio.
const N = preload("res://north.gd")
const Finish = preload("res://restore.gdshader")
var site_id := -1
var stage := -1
var parts: Array[MeshInstance3D] = []
var finishes: Array[ShaderMaterial] = []

func coat(roots: Array, a: Vector3, b: Vector3):
	var paint := ShaderMaterial.new()
	paint.shader = Finish
	paint.set_shader_parameter("origin",a)
	paint.set_shader_parameter("direction",(b-a)/(b-a).length_squared())
	finishes.append(paint)
	for root in roots:
		for mesh in root.find_children("*","MeshInstance3D",true,false):
			mesh.material_overlay = paint
			parts.append(mesh)

func start(site, center: Vector3):
	var up := Vector3.UP
	match stage:
		0:
			var parent := N.center(N.PARENT[site_id])
			var along := (center-parent).normalized()
			coat(site.chain+[site.hub,site.rail,site.bed],parent+along*1.5,center+along*1.85)
		1:
			coat([site.spindle,site.tower],center,center+up*site.height)
			if site.works:
				var origin: Vector3 = site.works.root.global_position
				var height := 3.4
				if site.works.slide: height = 2.22+0.65*N.PLAN[site_id][3]
				if site_id==9: height = 4.75
				coat([site.works.root],origin-up*1.2,origin+up*height)
		2:
			var top: Vector3 = center+up*site.height
			var height := 2.26 if site_id%2 else 2.66
			if site_id in [0,9]: height = 3.4
			coat([site.beacon],top,top+up*height)
			if site.tram:
				var end: Vector3 = site.tram.follower.global_position
				var along := (end-center).slide(up).normalized()
				coat([site.tram.root],center-along*1.05,center+along*(site.tram.span+2))

func sync(s, sites: Array):
	var id: int = s.north_site if s.north_left>0 else -1
	var level: int = s.north[id] if id>=0 else -1
	if id!=site_id or level!=stage:
		for part in parts: part.material_overlay = null
		parts.clear()
		finishes.clear()
		site_id = id
		stage = level
		if id>=0: start(sites[id],N.center(id))
	if id<0: return
	var progress := lerpf(-0.05,1.05,N.fraction(s,id))
	for paint in finishes: paint.set_shader_parameter("progress",progress)
