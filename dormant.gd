extends Node3D
const CACHE := "res://frozen.scn"
const N = preload("res://north.gd")
const District = preload("res://archipelago.gd")
## Frozen layers use the final mesh positions and a single unlit finish.
## Only the live game owns motion, input, income, lights and shadows.
var chalk := ShaderMaterial.new()
var groups := {}
var sources := {}

func _init():
	chalk.shader = preload("res://dormant.gdshader")

func collect(root: Node3D, key: String):
	if not root.visible: return
	key = sources.get(root,key)
	if root is MeshInstance3D and root.mesh and not root.mesh is QuadMesh:
		append(key,root.mesh,root.global_transform)
	elif root is MultiMeshInstance3D and root.multimesh:
		if root is District.SocketGears:
			for wheel in root.wheels: append(key,wheel.get_child(0).mesh,wheel.global_transform)
	for child in root.get_children():
		if child is Node3D: collect(child,key)

func append(key: String, mesh: Mesh, pose: Transform3D):
	if mesh.get_surface_count()==0: return
	if not groups.has(key):
		var batch := SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		groups[key] = batch
	groups[key].append_from(mesh,0,pose)

func bake():
	for key in groups:
		var arrays: Array = groups[key].commit_to_arrays()
		for slot in range(Mesh.ARRAY_TANGENT,Mesh.ARRAY_INDEX):
			arrays[slot] = null
		var model := ArrayMesh.new()
		model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var part := MeshInstance3D.new()
		part.name = key
		part.mesh = model
		part.material_override = chalk
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
		groups[key] = part
	sources.clear()

func build(map):
	var full := preload("res://kingdom.gd").new()
	full.levels = [5,5,5,1]
	full.projects = [3,3,4,4,4]
	full.couplings.fill(1)
	full.north.fill(3)
	map.sync(full)
	for i in map.sites.size():
		var site = map.sites[i]
		if site.tram: sources[site.tram.root] = "beacon%d"%i
		if site.works: sources[site.works.root] = "tower%d"%i
		sources[site.tower] = "tower%d"%i
		sources[site.spindle] = "tower%d"%i
		sources[site.beacon] = "beacon%d"%i
		collect(site.base,"link%d"%i)
	var replica := preload("res://island.gd").new()
	add_child(replica)
	replica.build(full)
	replica.wheel_detail(15)
	replica.tick(0,full)
	var docks = replica.districts
	for i in range(1,6):
		var label := "bridge%d"%i
		for part in [docks.docks[i],docks.lines[i],docks.lines[i].base,docks.pinions[i],docks.hinges[2*i-2],docks.hinges[2*i-1]]:
			sources[part] = label
		for j in docks.lifts[i].size():
			sources[docks.lifts[i][j][0]] = "lift%d-%d"%[i,j]
	for i in 4: sources[replica.sites[i]] = "site%d"%i
	# The tower rises with the Skyport. Only the sky lanes wait
	# for the Great Bell to engage.
	sources[replica.citadel] = "site2"
	sources[replica.village] = "site1"
	sources[docks.sky_lanes] = "site3"
	collect(replica,"plate")
	replica.free()
	bake()

# A short stroke retires the full-height model as the lift unfolds.
# Base it on actual hoist rotation so long jobs do not linger in preview.
const RELEASE := PI/2
var fades := {}

func preview(key: String, fraction: float):
	var layer: MeshInstance3D = groups[key]
	layer.visible = fraction<1.0
	if fraction<=0 or fraction>=1.0:
		if fades.has(key):
			layer.material_override = chalk
			fades.erase(key)
		return
	if not fades.has(key):
		var depth := ShaderMaterial.new()
		depth.shader = preload("res://lift_preview.gdshader")
		depth.render_priority = 10
		var paint := depth.duplicate() as ShaderMaterial
		paint.render_priority = 11
		depth.next_pass = paint
		layer.material_override = depth
		fades[key] = paint
	fades[key].set_shader_parameter("opacity",1.0-smoothstep(0,1,fraction))

func sync(s):
	if groups.is_empty(): return
	groups.plate.visible = not s.levels[0] and not s.jobs.has(0)
	for i in 4:
		groups["site%d"%i].visible = not s.levels[i] and not s.jobs.has(i)
	for i in range(1,6):
		groups["bridge%d"%i].visible = not s.region_open(i)
		var live: int = s.projects[i-1]
		var release := 0.0
		if s.assembling(i+3):
			var travel: float = s.prepared[i-1]
			if s.jobs.has(i+3):
				var job: Dictionary = s.jobs[i+3]
				travel = job.angle-job.left
			# Faster eras may need less than a quarter turn.
			release = maxf(travel/RELEASE,s.progress(i+3)*10.0)
		for j in s.PROJECTS[i-1].size():
			var key := "lift%d-%d"%[i,j]
			if not groups.has(key): continue
			if j==live: preview(key,release)
			elif fades.has(key): preview(key,1.0 if j<live else 0.0)
			else: groups[key].visible = j>live
	for i in s.north.size():
		# Once the drive moves, only the live model owns this stage.
		var stage: int = s.north[i]+int(N.fraction(s,i)>0)
		groups["link%d"%i].visible = stage<1
		groups["tower%d"%i].visible = stage<2
		groups["beacon%d"%i].visible = stage<3
