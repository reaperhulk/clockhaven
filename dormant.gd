extends Node3D
const CACHE_VERSION := 13
const CACHE := "res://frozen.scn"
const N = preload("res://north.gd")
const District = preload("res://archipelago.gd")
## Frozen layers use the final mesh positions and a single unlit finish.
## Only the live game owns motion, input, income, lights and shadows.
var chalk := ShaderMaterial.new()
var groups := {}
var sources := {}
var pigments := {}
var last_travel := {}
const Streets = preload("res://streets.gd")

func _init():
	chalk.shader = preload("res://dormant.gdshader")

func collect(root: Node3D, key: String):
	if not root.visible: return
	key = sources.get(root,key)
	if root is MeshInstance3D and root.mesh and not root.mesh is QuadMesh:
		append(key,root.mesh,root.global_transform,root.material_override)
	elif root is MultiMeshInstance3D and root.multimesh:
		if root is District.SocketGears:
			for wheel in root.wheels: append(key,wheel.get_child(0).mesh,wheel.global_transform)
	for child in root.get_children():
		if child is Node3D: collect(child,key)

func append(key: String, mesh: Mesh, pose: Transform3D, mat: Material = null):
	if mesh.get_surface_count()==0: return
	if not groups.has(key):
		var batch := SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		groups[key] = batch
		pigments[key] = PackedColorArray()
	# Preserve the real finishes, including previously merged castings.
	var arrays := mesh.surface_get_arrays(0)
	var colors: PackedColorArray = pigments[key]
	if arrays[Mesh.ARRAY_COLOR]!=null:
		colors.append_array(arrays[Mesh.ARRAY_COLOR])
	else:
		var tint := Color.WHITE
		if mat is StandardMaterial3D: tint = mat.albedo_color
		elif mat is ShaderMaterial and mat.shader==preload("res://patina.gdshader"):
			tint = mat.get_shader_parameter("pigment")
		var flat := PackedColorArray()
		flat.resize(arrays[Mesh.ARRAY_VERTEX].size())
		flat.fill(tint)
		colors.append_array(flat)
	groups[key].append_from(mesh,0,pose)

func bake():
	for key in groups:
		var arrays: Array = groups[key].commit_to_arrays()
		for slot in range(Mesh.ARRAY_TANGENT,Mesh.ARRAY_INDEX):
			arrays[slot] = null
		assert(pigments[key].size()==arrays[Mesh.ARRAY_VERTEX].size())
		arrays[Mesh.ARRAY_COLOR] = pigments[key]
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
	pigments.clear()

func build(map):
	set_meta("geometry_version",CACHE_VERSION)
	var full := preload("res://kingdom.gd").new()
	full.levels = [5,5,5,1]
	full.projects = [3,3,4,4,4]
	full.couplings.fill(1)
	full.north.fill(3)
	map.sync(full)
	# The sleeping tower waits at the lower stop.
	map.collar.position.y = map.LOWER
	for i in map.sites.size():
		var site = map.sites[i]
		if site.weight: site.weight.position.y = map.LOWER
		if site.rim: site.rim.position.y = map.RIM_LOW
		if site.tram: sources[site.tram.root] = "beacon%d"%i
		if site.works: sources[site.works.root] = "tower%d"%i
		sources[site.tower] = "tower%d"%i
		sources[site.spindle] = "tower%d"%i
		sources[site.beacon] = "beacon%d"%i
		# The live link and the next workshop can be at different
		# stages. Park each independent input above its driving wheel.
		var pinion: MeshInstance3D = site.chain[0].get_child(0)
		var relay: MeshInstance3D = site.chain[2].get_child(0)
		relay.position.y = N.PARK
		pinion.position.y = N.PARK
		if site.works: site.works.wheel.position.y = N.PARK
		site.slider.position.z = map.SLIDER_START
		collect(site.base,"link%d"%i)
		site.slider.position.z = map.SLIDER_END
		relay.position.y = 0
		pinion.position.y = 0
		if site.works: site.works.wheel.position.y = 0
	map.collar.position.y = map.UPPER
	var replica := preload("res://island.gd").new()
	add_child(replica)
	replica.districts.preview_build = true
	replica.build(full)
	replica.wheel_detail(15)
	replica.tick(0,full)
	var docks = replica.districts
	for i in range(1,6):
		var label := "bridge%d"%i
		sources[docks.docks[i]] = "dock%d"%i
		for part in [docks.lines[i],docks.lines[i].base,docks.pinions[i],docks.hinges[2*i-2],docks.hinges[2*i-1]]:
			sources[part] = label
		for j in docks.lifts[i].size():
			sources[docks.lifts[i][j][0]] = "lift%d-%d"%[i,j]
	# The windmill and orrery need their piers beneath them.
	for i in [1,2]:
		sources[docks.lifts[i][2][0]] = "lift%d-1"%i
	for i in 4: sources[replica.sites[i]] = "site%d"%i
	# The Bell rides inside the citadel. The fourth site is an empty
	# carriage datum, so its baked layer contains only the sky lanes.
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
var reveal := 1.0
var veil: ShaderMaterial

func transparent_finish() -> ShaderMaterial:
	var depth := ShaderMaterial.new()
	depth.shader = preload("res://lift_preview.gdshader")
	depth.render_priority = 10
	var paint := depth.duplicate() as ShaderMaterial
	paint.render_priority = 11
	depth.next_pass = paint
	return depth

# Share one depth and color pair across the skyline while zooming.
# Retiring lifts have their own opacity, updated by sync immediately after.
func set_reveal(amount: float):
	if reveal==amount: return
	var swap := (reveal==1.0)!=(amount==1.0)
	reveal = amount
	if reveal<1.0:
		if not veil: veil = transparent_finish()
		veil.next_pass.set_shader_parameter("opacity",reveal)
	if swap:
		for key in groups:
			if not fades.has(key):
				groups[key].material_override = chalk if reveal==1.0 else veil

# The camera can cross a sleeping roof on its way to a working rim.
# Cut away only the focused lifts. Keep the shaft-driven handoff independent.
const CUTAWAY_TIME := 0.32
var cutaways := [0.0,0.0,0.0,0.0,0.0]

func focus_lifts(region: int, delta: float):
	for i in cutaways.size():
		var target := 1.0 if region==i+1 else 0.0
		cutaways[i] = move_toward(cutaways[i],target,delta/CUTAWAY_TIME)

func preview(key: String, fraction: float, cutaway := 0.0):
	var layer: MeshInstance3D = groups[key]
	layer.visible = fraction<1.0 and cutaway<1.0
	if not layer.visible or (fraction<=0 and cutaway<=0):
		if fades.has(key):
			layer.material_override = chalk if reveal==1.0 else veil
			fades.erase(key)
		return
	if not fades.has(key):
		var depth := transparent_finish()
		layer.material_override = depth
		fades[key] = depth.next_pass
	fades[key].set_shader_parameter("opacity",reveal*(1.0-smoothstep(0,1,fraction))*(1.0-smoothstep(0,1,cutaway)))

# Hand fitting and motor travel use the same output radians. Continue
# from the held angle across cancellation, funding and save restoration.
func release_fraction(s, id: int) -> float:
	var travel: float
	var stroke: float
	if s.jobs.has(id):
		var job: Dictionary = s.jobs[id]
		stroke = job.angle
		travel = stroke-job.left
	elif id<4:
		travel = s.seated[id]
		if travel<=0: return 0.0
		stroke = s.seat_limit(id)/s.SEAT_LIMIT
	else:
		travel = s.prepared[id-4]
		if travel<=0: return 0.0
		stroke = s.hand_stop(id-3)/s.HAND_LIMIT
	# Faster eras may need less than a quarter turn.
	return travel/minf(RELEASE,0.1*stroke)

# The unbuilt stories pick up muted pigment from the working foundation.
# Per-instance values survive both opacity passes and zoom material swaps.
func tint(s, ward: int, docks):
	var turn := Streets.travel(s,ward,docks)
	if last_travel.get(ward,-1.0)==turn: return
	last_travel[ward] = turn
	var amount := smoothstep(0,1,turn)
	# The shaft feeding each link brings light onto its still-gray gears.
	# Ease out the static shadows before the live mesh takes their place.
	if ward==5:
		groups["link0"].set_instance_shader_parameter("upstream",amount)
	elif ward>=6:
		for i in range(1,N.PARENT.size()):
			if N.PARENT[i]==ward-6:
				groups["link%d"%i].set_instance_shader_parameter("upstream",amount)
	var keys := []
	if ward==0: keys = ["site1","site2","site3"]
	elif ward<6:
		keys.append("dock%d"%ward)
		for j in s.PROJECTS[ward-1].size(): keys.append("lift%d-%d"%[ward,j])
	else: keys = ["tower%d"%(ward-6),"beacon%d"%(ward-6)]
	for key in keys:
		if groups.has(key): groups[key].set_instance_shader_parameter("warmth",amount)

func sync(s, docks = null):
	if groups.is_empty(): return
	for ward in 6+s.north.size(): tint(s,ward,docks)
	for i in 3:
		var amount := 1.0 if s.levels[i] else release_fraction(s,i)
		preview("site%d"%i,amount)
		if i==0: preview("plate",amount)
	# These deployments begin after the workshop finishes. Follow the
	# actual carrier and bridge cams, including a pause under load.
	var lanes := 1.0 if s.levels[2]>=3 else 0.0
	if docks and docks.unfolding:
		lanes = (s.output_angle-docks.lane_origin)/RELEASE
	preview("site3",lanes)
	for i in range(1,6):
		var cam: float = District.DOCK_SEATED if s.region_open(i) else 0.0
		if docks and docks.deploying.has(i):
			cam = District.CAM_RATIO*(s.output_angle-docks.deploying[i])
		preview("bridge%d"%i,cam/RELEASE)
		# Keep the sleeping skyline supported until the live platform
		# rises beneath it. Older local bakes have a single bridge mesh.
		var dock := "dock%d"%i
		if groups.has(dock):
			preview(dock,inverse_lerp(District.DOCK_RISE,District.DOCK_SEATED,cam))
		var live: int = s.projects[i-1]
		var release := release_fraction(s,i+3) if live<s.PROJECTS[i-1].size() else 1.0
		for j in s.PROJECTS[i-1].size():
			var key := "lift%d-%d"%[i,j]
			if not groups.has(key): continue
			if j<live: preview(key,1.0)
			else: preview(key,release if j==live else 0.0,cutaways[i-1])
	for i in s.north.size():
		# Once the drive moves, only the live model owns this stage.
		var stage: int = s.north[i]+int(N.fraction(s,i)>0)
		groups["link%d"%i].visible = stage<1
		groups["tower%d"%i].visible = stage<2
		groups["beacon%d"%i].visible = stage<3
