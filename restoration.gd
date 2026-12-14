extends RefCounted
## Every part engaged by the same operation shares one gray overlay.
## Its opacity follows shaft travel, including stalls and restored saves.
const N = preload("res://north.gd")
var site_id := -1
var stage := -1
var parts: Array[MeshInstance3D] = []
var finish := ShaderMaterial.new()

func _init():
	finish.shader = preload("res://restore.gdshader")

func start(site):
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
	attach(roots)

func attach(roots: Array):
	for root in roots:
		for mesh in root.find_children("*","MeshInstance3D",true,false):
			mesh.material_overlay = finish
			parts.append(mesh)

func clear():
	for part in parts: part.material_overlay = null
	parts.clear()

func sync(s, sites: Array):
	var id: int = s.north_site if s.north_left>0 else -1
	var level: int = s.north[id] if id>=0 else -1
	if id!=site_id or level!=stage:
		clear()
		site_id = id
		stage = level
		if id>=0: start(sites[id])
	if id>=0: finish.set_shader_parameter("progress",N.fraction(s,id))
