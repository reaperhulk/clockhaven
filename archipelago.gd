extends Node3D
## Sky districts share the island's materials, with a separate rigid batch for
## each suspended platform. Only the rotors, orbit rings and bridges move.
const Batch = preload("res://batch.gd")
const Metal = preload("res://metalwork.gd")
const UP = Vector3.UP
const GOLD = "d69b4d"
const SLATE = "26374c"
const TEAL = "126474"
const RED = "a34427"
const LIGHT = "ffdb73"
const AZURE = "54ebed"
const ANCHOR = Vector3(10.22,0.64,-5.91)
const WEST = 1
const EAST = 2
const CROWN = 4
var stage := -1
const OUTER = [Vector3(-11.36,0.64,5.54),Vector3(11.36,0.64,5.54),Vector3(0,0.64,-12.64)]
const State = preload("res://kingdom.gd")
const Assembly = preload("res://assembly.gd")
var lifts := {}
# Each active lift has its own shaft angle, including hand-driven work.
var finishes := {}
var drives := {}
var roof_pins := {}
var finial_key: Node3D
var docks := {}
var celestial_axis: Node3D
var outer := preload("res://outer.gd").new()
var hinges := []
var fleet: Array[Node3D] = []
var sky_lanes: Node3D
var lane_origin := 0.0
var unfolding := false
var lane_finish: Finish
const LANE_STROKE := PI
const LANE_RADIUS := 8.36
# 0.23 units between the keel and the uppermost foundation ribs.
const RAIL_Y := -0.158
const RAIL_HEIGHT := 0.06
const SHOE := 0.08
const HULL_BASE := -0.045
var spinners := []
var city: Node3D
const RACE_Y := -0.083
const SOCKET_PAIR = State.Train.SOCKET_TEETH
const SOCKET_PITCH := 0.022
const SOCKET_Y := 0.24
const SOCKET_TRAVEL := 0.43
const PIN_DISTANCE := (SOCKET_PAIR.x+SOCKET_PAIR.y)*SOCKET_PITCH
# The axle on each gear extends 0.12 + 1.5 face thicknesses below its center.
const HUB_DROP := 0.12+1.5*SOCKET_PAIR.x*SOCKET_PITCH*0.21
const PIN_DROP := 0.12+1.5*SOCKET_PAIR.y*SOCKET_PITCH*0.21
const FACE := 0.094
# Start the face just inside the race so even the first thin section
# has a mating flank. The underside of the hub stays on the journal.
const PIN_SEAT := RACE_Y-FACE/2+0.005
const PIN_TOP := RACE_Y+0.052
const TERRACE_Y := 0.095
const RACE_TEETH := State.Train.RACE_TEETH
const PINION_TEETH := State.Train.PINION_TEETH
const HUB_DISTANCE := 6.04
const APRON := 0.87
# Cloudspire's tow cage turns past the bridge through the full deck height.
const QUAY_SETBACK := 4.18
const CAM_RATIO := 0.5
const DOCK_RISE := 2.12
const DOCK_SEATED := 3.22
const PITCH := HUB_DISTANCE/(RACE_TEETH+PINION_TEETH)
var pinions := {}
var lines := {}
var branch := 0
var sockets: Array[SocketGears] = []
var deploying := {}
var bridge_finishes := {}
const Finish = preload("res://section_finish.gd")
const BridgeBatch = preload("res://bridge_batch.gd")
var bridge_batches: Array[BridgeBatch.Draw] = []
var repeated: Array[BridgeBatch.Draw] = []
var casting_groups := {}
var overview := false
# Only the comparison renderer builds the optional district instances.
# Normal play avoids their surface scans and per-frame transform uploads.
var compare_instances := "--profile-render" in OS.get_cmdline_user_args()
var group_repeated := false
var batched_stage := 0

func overview_mode(value: bool, instances := false):
	overview = value
	update_bridges()
	if instances or group_repeated:
		assert(compare_instances)
		group_repeated = instances
		update_repeated()

func register_parts(parent: Node3D):
	if not compare_instances or Metal.full_castings: return
	for part in parent.get_children():
		if part is MeshInstance3D: BridgeBatch.collect(casting_groups,part)

func update_repeated():
	for batch in repeated: batch.sync_group(group_repeated)

var traced_region := 0
var trace_originals := {}
var trace_coats := {}

# A completed hoist sends a glint down the seated fork and along the
# rails. Use the same draw in both camera modes, including shared batches.
const RETURN_ANGLE := TAU*.75
var returning := Vector2i.ZERO
var fronts := Vector2.ZERO

func trace_bridge(region: int,state = null):
	if deploying.has(region) or not lines.has(region): region = 0
	var pair := Vector2i.ZERO
	var radii := Vector2.ZERO
	if state and state.levels[3]:
		for i in 2:
			var travel: float = state.branch_travel(3+i)
			if travel<0 or travel>=RETURN_ANGLE or deploying.has(3+i): continue
			pair[i] = state.branch_pair[i]
			radii[i] = lerpf(lines[3+i].ports[0].slide(UP).length()+.95,HUB_DISTANCE-2.,travel/RETURN_ANGLE)
	var changed := region!=traced_region or pair!=returning
	if not changed and fronts==radii: return
	if changed:
		for part in trace_originals: part.material_override = trace_originals[part]
		trace_originals.clear()
		traced_region = region
		returning = pair
		var parts := []
		for id in lines:
			var slot: int = pair[id-3] if id in [3,4] else 0
			if id!=region and not slot: continue
			var line = lines[id]
			parts.append_array([pinions[id].get_child(0),line.winder.get_child(0),
				hinges[id*2-2].get_child(0),hinges[id*2-1].get_child(0)])
			if slot:
				for j in 2: parts.append(line.wheels[slot-1][j].get_child(0))
		if parts: coat_bridges(parts)
	fronts = radii
	if not trace_originals: return
	var center := location(region) if region else Vector3.ZERO
	var direction := Vector2(center.x,center.z).normalized()
	for coat in trace_coats.values():
		if changed:
			coat.set_shader_parameter("bridge_axis",direction)
			coat.set_shader_parameter("return_fork",Vector2(pair)*2.-Vector2(3,3))
		coat.set_shader_parameter("return_front",radii)

func coat_bridges(parts: Array):
	var targets := parts.duplicate()
	for batch in bridge_batches:
		for part in parts:
			if part in batch.parts:
				targets.append(batch)
				break
	for part in targets:
		var original: Material = part.material_override
		if not trace_coats.has(original):
			var coat := ShaderMaterial.new()
			coat.shader = preload("res://bridge_trace.gdshader")
			coat.set_shader_parameter("painted_batch",original==Batch.painted)
			coat.set_shader_parameter("use_mesh_color",original==city.metal)
			coat.set_shader_parameter("polish",0.79)
			coat.set_shader_parameter("east_dock",Vector2(OUTER[1].x,OUTER[1].z).normalized())
			trace_coats[original] = coat
		trace_originals[part] = original
		part.material_override = trace_coats[original]

func update_bridges():
	# Keep individual meshes during the telescoping stroke. The list
	# of exposed bridges is stable between unlocks, even at a stall.
	var next := stage if overview and stage>0 and (stage & CROWN) and deploying.is_empty() else 0
	if batched_stage!=next:
		batched_stage = next
		for batch in bridge_batches: batch.enable(next!=0)
	if next:
		for batch in bridge_batches: batch.sync()

static func unlocked(state) -> int:
	var result := 0
	if state.region_open(1):
		result |= WEST
	if state.region_open(2):
		result |= EAST
	if state.deployment_ready(0):
		result |= CROWN
	for region in range(3,6):
		if state.region_open(region): result |= 1 << region
	return result

func joint(parent, pos):
	var node := Node3D.new()
	parent.add_child(node)
	node.position = pos
	node.set_meta("joint",true)
	return node

func spin(parent, pos, axis, speed):
	var node = joint(parent,pos)
	spinners.append([node,axis,speed,branch])
	return node

# Every pickup is cut to the same module as the central race. The
# radial enamel key marks one tooth even when the spokes alias.
static func pinion(c, parent, direction: Vector3) -> Node3D:
	var wheel = c.group(parent,direction*HUB_DISTANCE+UP*RACE_Y)
	wheel.set_meta("joint",true)
	var face := Metal.new(true)
	var radius := PITCH*PINION_TEETH
	face.rim(radius,PINION_TEETH,FACE,c.COPPER,true)
	face.ring(0,0.226,(PIN_SEAT+PIN_TOP)/2-RACE_Y,PIN_TOP-PIN_SEAT,c.BRASS,24,Metal.SEATED)
	for i in 6:
		face.bar(i*TAU/6,0.21,0.55,0.081,0,0.072,c.EDGE,0,true)
	face.bar(0,0.245,0.515,0.046,0.044,0.016,Color("62fafa"))
	face.attach(wheel,c.metal)
	return wheel

# Telescope out from the rim, lock the fork and then raise the dock.
# The legs stay attached throughout the stroke. The cam samples output
# radians, so a loaded machine really does open the bridge more slowly.
func extend(region: int, travel_angle: float):
	var pin = pinions[region]
	pin.scale.y = maxf(0.001,smoothstep(0.0,0.55,travel_angle))
	pin.position.y = lerpf(PIN_SEAT,RACE_Y,pin.scale.y)
	var u := smoothstep(0.95,1.35,travel_angle)
	var leaves = hinges.slice(2*region-2,2*region)
	var ends := bridge_ends(location(region))
	var line = lines[region]
	var rise_head := smoothstep(0.32,0.95,travel_angle)
	var width := maxf(0.001,smoothstep(0.32,0.74,travel_angle))
	line.base.scale = Vector3(width,maxf(0.001,rise_head),width)
	# The pickup and tower extend at different rates. Move the tower
	# datum with the rising cap, including the compressed first frame.
	var contact := lerpf(PIN_SEAT,PIN_TOP,pin.scale.y)
	line.base.position = line.origin.slide(UP)*(1-width)+UP*(contact-PIN_TOP*line.base.scale.y)
	line.base.visible = rise_head>0
	# The deck clears the teeth. Diagonal trusses begin beyond the
	# overhang so their full sweep stays out of the pinion cylinder.
	ends[0] += line.axis*APRON
	for i in 2:
		leaves[i].visible = u>0.001
		leaves[i].scale = Vector3(1,maxf(0.001,smoothstep(0,0.45,u)),maxf(0.001,u))
	leaves[1].position = ends[0].lerp(ends[1],u)
	line.extend(travel_angle)
	var dock = docks[region]
	var rise := smoothstep(DOCK_RISE,DOCK_SEATED,travel_angle)
	dock.visible = rise>0
	dock.scale = Vector3.ONE*maxf(0.001,rise)
	dock.position = line.dock_anchor.lerp(location(region),dock.scale.x)
	if travel_angle>=DOCK_SEATED:
		if bridge_finishes.has(region):
			bridge_finishes[region].clear()
			bridge_finishes.erase(region)
		deploying.erase(region)
	elif deploying.has(region):
		# One cam powers the entire crossing. The hand grip stays bright
		# and district lifts keep their own independent finishes.
		if not bridge_finishes.has(region):
			var coat := Finish.new()
			var skip := [line.winder]
			for layer in lifts[region]: skip.append(layer[0])
			coat.attach([pin,line.base,line,dock]+leaves,skip)
			bridge_finishes[region] = coat
		bridge_finishes[region].sample(travel_angle/DOCK_SEATED)

static func lane_color_travel(stroke: float) -> float:
	var turn := clampf(stroke/LANE_STROKE,0,1)
	return turn*turn

# The carrier is keyed directly to the race. A half-turn of the output
# unfolds it below the keel, then the lift locks at full extension.
func open_lanes(stroke: float):
	unfolding = stroke<LANE_STROKE
	# The rails, keel and hulls all ride the same carrier. Use output
	# angle so a stopped train holds its tint, including after a reload.
	if unfolding:
		if not lane_finish:
			lane_finish = Finish.new()
			lane_finish.attach([sky_lanes])
		# The first part of the stroke is mostly hidden beneath the
		# deck. Keep more of the color change for the exposed rail.
		lane_finish.sample(lane_color_travel(stroke))
	elif lane_finish:
		lane_finish.clear()
		lane_finish = null
	var radius := smoothstep(0,LANE_STROKE*0.8,stroke)
	var depth := smoothstep(0,LANE_STROKE,stroke)
	sky_lanes.scale = Vector3(maxf(0.001,radius),maxf(0.001,depth),maxf(0.001,radius))
	sky_lanes.visible = depth>0.001
	# The masts must pass outside the deck before they rise.
	var launch := smoothstep(LANE_STROKE*0.6,LANE_STROKE,stroke)
	for vessel in fleet:
		vessel.visible = launch>0.001
		vessel.scale.y = maxf(0.001,launch)
		vessel.position.y = RAIL_Y+RAIL_HEIGHT/2+(SHOE-HULL_BASE)*vessel.scale.y

func deployment_origins() -> Dictionary:
	var starts := deploying.duplicate()
	if unfolding: starts[0] = lane_origin
	return starts

func deploy(motion: float):
	if unfolding: open_lanes(motion-lane_origin)
	for i in deploying.keys(): extend(i,CAM_RATIO*(motion-deploying[i]))

func tick(race_angle: float, state, shafts: Array, turns: Array):
	# The starter has no exposed pickup or district spinner. Refresh
	# sets the stage before the first tick of bridge deployment.
	if stage==0: return
	var output: int = state.clutch_output() if state.clutch_fitted() else 0
	if output!=clutch_seat and clutch_lamp:
		clutch_seat = output
		clutch_lamp.set_shader_parameter("tint",Color("37ffe6" if output==3 else "ffd059" if output==4 else "ffab36"))
	# The 144-tooth race steps back up to each 18-tooth pickup. The
	# right-angle drive reverses sign into the horizontal shaft frame.
	var pickup: float = race_angle*State.trains[0][0].steps[State.Train.BRANCH]
	var motion := -pickup
	for i in lines:
		if not pinions[i].visible: continue
		pinions[i].rotation.y = fmod(lines[i].phase+pickup,TAU)
		lines[i].head.rotation.y = pinions[i].rotation.y
		lines[i].winder.rotation.y = -fmod(city.crank_angle,TAU)
		if lines[i].visible:
			var input: int = 0 if state.parked_rim(i) else state.couplings[i-1]
			if i==1 and state.test_input(): input = state.test_input()
			lines[i].tick(motion,turns[i-1],input,state.output_slot(i),shafts[i-1],state.roller_ready(i),city.time,state.payment_shift and state.order==i,i==1 and state.sun_die)
			if i==1 and state.test_slot:
				var fork: int = state.test_slot-1
				lines[i].shafts[fork].position.z *= clampf(state.test_remaining*state.LOCAL[fork].x/TAU,0.,1.)
	update_bridges()
	for item in spinners:
		if not item[0].is_visible_in_tree(): continue
		var spin_angle: float = shafts[item[3]-1] if item[3] else motion
		item[0].quaternion = Quaternion(item[1],fmod(spin_angle*item[2],TAU))

# The collar covers the outside of the fixed race, below the rotating
# shoulder. Only the installed district needs a casting.
var roller_collar: MeshInstance3D
var collar_site := 0

func sync_collar(region: int):
	if is_instance_valid(roller_collar): roller_collar.free()
	collar_site = region
	if not region: return
	var radius: float = city.RADII[region+3]+.035
	var band := Metal.new(true)
	band.ring(radius,radius+.042,.205,.064,Color(AZURE),72)
	for j in 36:
		band.bar(j*TAU/36,radius+.042,radius+.063,.062,.205,.064,Color(GOLD))
	roller_collar = band.attach(docks[region],city.metal)

# A bank of guided weights on the fixed drum race. Leave the inward
# sector clear of the input shafts. All guides share one draw, all
# descending shoes another. Only the loaded cam moves the weights.
var ballast := {}

# Five gas cells carry the open arc around the outer edge, away from
# the drive bridge. The frame, slings and envelopes share one draw.
var tenders := {}
var tender_meshes := {}

func gas_cell(m,center: Vector3,paint: Color):
	var start: int = m.vertices.size()
	var gold := Color(GOLD)
	m.shell([[.001,0.,gold],[.135,0.,gold],[.135,.065,Color(SLATE)],
		[.096,.09,gold],[.096,.25,gold],[.145,.25,gold],[.145,.285,Color(LIGHT)]],16)
	for j in 16:
		var a := TAU*j/16
		var b := TAU*(j+1)/16
		var silk := paint.lightened(.08) if j%2 else paint
		for step in 12:
			var lo := -1.18+2.4*step/12
			var hi := lo+.2
			var tint := gold if step in [0,5,11] else Color(SLATE) if step==6 else silk
			var down := UP*(.785+.54*sin(lo))
			var up := UP*(.785+.54*sin(hi))
			for seam in [false,true]:
				var u := a if seam else a+.038
				var v := a+.038 if seam else b
				m.quad(m.radial(u,.37*cos(lo))+down,m.radial(u,.37*cos(hi))+up,
					m.radial(v,.37*cos(hi))+up,m.radial(v,.37*cos(lo))+down,gold if seam else tint)
	m.shell([[.128,1.292,gold],[.128,1.32,gold],[.065,1.36,paint],[.04,1.404,gold],[.001,1.404,Color(LIGHT)]],16)
	for i in range(start,m.vertices.size()): m.vertices[i] += center

# The Zodiac pinion sweeps across Meridian's third sector. Start one
# sector beyond it and tighten the spacing so all 13 shoes still fit.
func rig_angle(site: int,step: float) -> float:
	var dock: Node3D = docks[site]
	var facing := atan2(-dock.position.x,-dock.position.z)
	return facing+lerpf(4. if site==5 else 2.,14.,step/12.)*TAU/16.

func rig_mesh(site: int) -> ArrayMesh:
	if tender_meshes.has(site): return tender_meshes[site]
	var r: float = city.RADII[site+3]
	var rail := Metal.new()
	for i in 48:
		var a := rig_angle(site,i/4.)
		var b := rig_angle(site,(i+1)/4.)
		rail.strip(rail.radial(a,r+.56),rail.radial(b,r+.56),r+.43,1.02,.082,Color(GOLD))
	for j in 13:
		var a := rig_angle(site,j)
		rail.bar(a,r+.128,r+.156,.028,.6135,.653,Color(LIGHT))
		rail.bar(a,r+.098,r+.62,.085,.9595,.039,Color(TEAL))
		rail.bar(a,r+.108,r+.18,.075,.31,.046,Color(GOLD))
		if j%3==0: gas_cell(rail,rail.radial(a,r+.495)+UP*1.061,Color(RED if j%2 else TEAL))
	tender_meshes[site] = rail.bake()
	return tender_meshes[site]

func sample_tender(site: int,job: Dictionary):
	var frame: Node3D = ballast[site].get_parent()
	var down: float = job.get("flight",0.)/State.FLIGHT_TIME
	frame.position.y = down*down*(9.+22.*down**8)
	if not job.has("flight") and not job.has("departure"):
		if tenders.has(site):
			tenders[site].free()
			tenders.erase(site)
		return
	if not tenders.has(site):
		var tender := MeshInstance3D.new()
		tender.mesh = rig_mesh(site)
		tender.material_override = city.metal
		frame.add_child(tender)
		tenders[site] = tender
	var up: float = 1.-job.get("departure",State.DEPARTURE_TIME)/State.DEPARTURE_TIME
	tenders[site].position.y = up*up*(11.+24.*up**8)

func fit_weights(site: int):
	var dock: Node3D = docks[site]
	var r: float = city.RADII[site+3]
	var guides := Metal.new()
	var shoes := Metal.new()
	for j in 13:
		var a := rig_angle(site,j)
		guides.bar(a,r-.05,r+.206,.115,.268,.038,city.BRASS)
		guides.bar(a,r+.078,r+.112,.078,-.046,.59,city.BRONZE)
		guides.bar(a,r+.072,r+.21,.16,-.361,.04,city.BRASS)
		shoes.bar(a,r+.112,r+.22,.26,0,.17,Color(TEAL))
		for y in [-.07,.07]:
			shoes.bar(a,r+.22,r+.232,.26,y,.03,Color(GOLD))
		shoes.bar(a,r+.232,r+.244,.056,0,.17,Color(LIGHT))
		shoes.bar(a,r+.244,r+.25,.036,0,.052,Color(AZURE))
	var frame := guides.attach(dock,city.metal)
	var blocks := shoes.attach(frame,city.metal)
	ballast[site] = blocks

func sample_weights(state):
	for site in ballast.keys():
		if state.jobs.has(site+3):
			var active: Dictionary = state.jobs[site+3]
			if active.get("airlift",false) or active.has("flight"): continue
		tenders.erase(site)
		ballast[site].get_parent().free()
		ballast.erase(site)
	for id in state.jobs:
		var job: Dictionary = state.jobs[id]
		if not job.get("airlift",false) and not job.has("flight"): continue
		var site: int = id-3
		if not ballast.has(site): fit_weights(site)
		sample_tender(site,job)
		if job.has("flight"):
			ballast[site].position.y = .16
			continue
		var split: float = state.LIFTS[id-4][state.projects[id-4]][2]
		var late: bool = state.holding(job.next_drag)>0
		var seated := maxf(job.get("seated_at",0.),split if late else 0.)
		var t := inverse_lerp(seated,1. if late else split,state.progress(id))
		ballast[site].position.y = lerpf(.16,-.25,clampf(t,0.,1.))

func sample_builds(state):
	if ballast or state.deployment_ready(0): sample_weights(state)
	var equipped: int = state.bearing_site if state.bearing_site>=3 else 0
	if state.sun_rollers: equipped = 1
	if state.star_rollers: equipped = 2
	if collar_site!=equipped: sync_collar(equipped)
	# This spindle stays keyed to the buried socket through both
	# strokes. Lower it completely before the pier spreads over the lid.
	var work: float = state.progress(5) if state.projects[1]==1 and state.assembling(5) else 0.0
	var extension := smoothstep(0.16,State.HAND_LIMIT,work)*(1-smoothstep(State.FINIAL_STOP,0.38,work))
	finial_key.visible = extension>0
	finial_key.scale.y = maxf(0.001,extension)
	for region in docks:
		var count: int = state.projects[region-1]
		if region==5 and (count==4 or state.sun_lift(5)): outer.sample_sun(state.progress(8))
		for j in lifts[region].size():
			var part = lifts[region][j]
			var layer: Node3D = part[0]
			var building: bool = j == count and state.assembling(region+3)
			layer.visible = j < count or building
			# Restore shared materials before batching can free its meshes.
			if not building and finishes.has(layer):
				finishes[layer].clear()
				finishes.erase(layer)
			if building:
				var travel: float = state.progress(region+3)
				part[1].sample(travel)
				if not finishes.has(layer):
					var coat := Finish.new()
					# Reveal copper grips, tower tips and ring enamel early.
					coat.early_color = (j==2 and region in [1,2,5]) or (j==1 and region==3)
					coat.attach([layer])
					finishes[layer] = coat
				finishes[layer].sample(travel)
			elif j < count and part[1]:
				part[1].sample(1.0)
				# The seated shutter has the same finish as the surrounding metal.
				if j==1 and region in [1,2,4]:
					layer.get_node("Shutter").get_child(0).material_override = city.metal
				# Terrace roofs share the painted batch with their pendants.
				var combine: bool = (j<=1 and region in [1,2]) or (j==1 and region==4)
				if j==0 and region in [1,2]:
					Batch.bake_upright(layer,row_metal)
					for piece in layer.get_children():
						if piece is MeshInstance3D and piece.material_override==Batch.painted:
							piece.material_override = row_metal
				else:
					Batch.bake_upright(layer,city.metal if combine else null)
				part[1] = null
		var socket = docks[region].get_node("Socket")
		# Meridian leaves the drive exposed beneath the viaduct.
		if region==5: continue
		var tidal: bool = region==3
		var stage_index := 0 if tidal else 1
		var lift := 1.0 if count>stage_index else 0.0
		if count==stage_index and state.assembling(region+3):
			lift = state.progress(region+3)
		socket.position.y = SOCKET_Y-SOCKET_TRAVEL*smoothstep(0,0.12 if tidal else 0.075,lift)
		var jack: Node3D = docks[region].get_node("Jack")
		jack.scale.y = socket.position.y-jack.position.y-HUB_DROP
		# The grate remains open. Solid shutters completely occlude the
		# assembly, so retire its draw calls once the center seal seats.
		socket.visible = tidal or lift<0.16
		jack.visible = socket.visible

func tier(dock, region):
	var layer = joint(dock,Vector3.ZERO)
	lifts[region].append([layer,Assembly.new()])
	return layer

# Attach each operation to the same cam that changes simulated resistance.
func operation(parent, index: int, pivot: Vector3, closed: Vector3, start := 0.0, end := 1.0):
	var root = city.group(parent,pivot)
	root.set_meta("operation",[index,closed,start,end])
	return root

# Distribute repeated buildings along the whole shaft stroke. The last
# unit reaches its installed height as the lift disengages.
func row(parent, pos: Vector3, index: int, count: int):
	var start := State.row_start(index,count)
	return operation(parent,0,pos,Vector3(1,0,1),start,start+State.ROW_SPAN)

func configure_lifts(region):
	for j in lifts[region].size():
		var part = lifts[region][j]
		var spec: Array = State.LIFTS[region-1][j]
		var split: float = spec[2] if spec.size()>2 else 1.0
		var operations: Array = part[0].get_children()
		while not operations.is_empty():
			var node = operations.pop_back()
			# Independent cams can open a nested drum across the deck
			# and raise its spindle on different portions of the stroke.
			for child in node.get_children():
				if child.has_meta("operation"): operations.append(child)
			var op: Array = node.get_meta("operation")
			var a: float = 0.0 if op[0]==0 else split
			var b: float = split if op[0]==0 else 1.0
			part[1].stroke(node,lerpf(a,b,op[2]),lerpf(a,b,op[3]),op[1])

func bearing_track(dock,region: int):
	var radius: float = city.RADII[region+3]
	var track := Metal.new(true)
	track.ring(radius-0.09,radius+0.035,0.205,0.066,Color(city.BRONZE),72)
	track.ring(radius-0.06,radius+0.015,0.243,0.012,city.EDGE,72)
	var foot := 0.045 if region<=2 else (-0.245 if region==4 else -0.135)
	# Leave an open bay for both incoming shafts below the track.
	var facing := atan2(-dock.position.x,-dock.position.z)
	for j in range(2,15):
		var a := facing+TAU*j/16
		track.bar(a,(radius-0.165 if region<=2 else 2.565),radius,0.106,(foot+0.172)/2,0.172-foot,city.BRASS)
	track.attach(dock,city.metal)

# The socket gears have independent phases but share one casting. Keep
# their joints in the drive train and submit all three in a single draw.
class SocketGears extends MultiMeshInstance3D:
	var wheels: Array[Node3D]

	func _init(parts: Array[Node3D]):
		wheels = parts
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.instance_count = wheels.size()
		material_override = wheels[0].get_child(0).material_override
		set_meta("joint",true)
		for wheel in wheels: wheel.get_child(0).hide()

	func sync():
		if not is_visible_in_tree(): return
		var shape: Mesh = wheels[0].get_child(0).mesh
		if multimesh.mesh!=shape: multimesh.mesh = shape
		for i in wheels.size():
			var wheel := wheels[i]
			multimesh.set_instance_transform(i,wheel.get_parent().transform*wheel.transform)

func update_sockets():
	for socket in sockets: socket.sync()

# Prepare the mechanical islands out of sight so that a bridge unlock does
# not have to generate hundreds of meshes on a single gameplay frame.
func prepare():
	city = get_parent()
	for region in range(1,6):
		branch = region
		var center := location(region)
		var dock = city.group(self,center)
		docks[region] = dock
		bearing_track(dock,region)
		lifts[region] = []
		drives[region] = preload("res://dock_drive.gd").new()
		drives[region].build(self,dock,region)
		if region <= 2: platform(dock,-1 if region == 1 else 1,region)
		else: outer.build(self,dock,region)
		# A keyed central wheel and three pinions are visible inside
		# the first ring of houses. They retract before the tower rises.
		var hub = joint(dock,UP*SOCKET_Y)
		hub.name = "Socket"
		if region!=5:
			for i in 3:
				var end = city.ring_point(i*TAU/3,PIN_DISTANCE,-(HUB_DROP+PIN_DROP)/2)
				city.drum(hub,end,0.024,HUB_DROP-PIN_DROP,GOLD)
		var pitch := SOCKET_PITCH
		var socket_speed := State.drum_step(State.Train.SOCKET)
		var pin_speed := State.drum_step(State.Train.SOCKET_PIN)
		var center_wheel = city.gear(hub,Vector3.ZERO,SOCKET_PAIR.x*pitch,SOCKET_PAIR.x,false,socket_speed,0,city.BRASS,true)
		center_wheel.name = "SocketWheel"
		city.gears.back().append(region-1)
		var wheels: Array[Node3D] = []
		for k in 3:
			var azimuth := k*TAU/3
			var phase: float = city.mesh_phase(azimuth,0,SOCKET_PAIR.x,SOCKET_PAIR.y)
			var pin = city.gear(hub,city.ring_point(azimuth,PIN_DISTANCE),SOCKET_PAIR.y*pitch,SOCKET_PAIR.y,false,pin_speed,phase,city.COPPER,true)
			if k==0: pin.name = "SocketPinion"
			city.gears.back().append(region-1)
			wheels.append(pin)
		if not Metal.full_castings:
			var socket := SocketGears.new(wheels)
			sockets.append(socket)
			hub.add_child(socket)
		Batch.bake_upright(hub)
		if region in [1,2,4]: shutter(lifts[region][1][0],region)
		configure_lifts(region)
		var line = preload("res://transmission.gd").new()
		lines[region] = line
		add_child(line)
		line.build(city,bridge_ends(center),PIN_TOP,region)
		if region==4:
			# Seat the stationary track on the bridge's crown, outside
			# the rotating brass shoulder. Grow the dock from this joint.
			line.cradle += UP*line.CROWN_HEIGHT
			var foot: Vector3 = line.cradle-center
			var facing := atan2(foot.x,foot.z)
			var r := foot.slide(UP).length()
			var hanger := Metal.new(true)
			hanger.bar(facing,2.655,r+0.08,0.15,(foot.y+0.036+0.172)/2,0.172-foot.y-0.036,city.BRONZE)
			hanger.bar(facing,2.67,r+0.09,0.17,foot.y+0.018,0.036,city.BRASS)
			hanger.attach(dock,city.metal)
		Batch.bake_upright(dock,city.metal)
		bridge(center,line.base)
		line.base.hide()
		var direction: Vector3 = center.slide(UP).normalized()
		pinions[region] = pinion(city,self,direction)
		pinions[region].hide()
		line.phase = city.mesh_phase(atan2(direction.x,direction.z),0,RACE_TEETH,PINION_TEETH)
		line.hide()
		dock.hide()
		for leaf in hinges.slice(-2): leaf.hide()
	if not Metal.full_castings:
		bridge_batches = BridgeBatch.prepare(self)
	if compare_instances and not Metal.full_castings:
		# Only permanent joints qualify. Clock gears have view-dependent
		# backface culling, so group just the housings and the hands.
		for clock in city.clocks:
			register_parts(clock.dial.get_parent())
			register_parts(clock.minute)
			register_parts(clock.hour)
		for branch in city.takeoffs: register_parts(branch.ring)
		repeated = BridgeBatch.assemble(self,casting_groups)
		casting_groups.clear()
	branch = 0
	sky_lanes = joint(city.distribution,UP*(city.KEEL_Y-RACE_Y))
	lanes()
	sky_lanes.hide()

# A rewind can keep every district open while undoing an individual
# lift. Its baked layer no longer has movable parts to assemble again.
func rewound_lift(state) -> bool:
	for region in lifts:
		var count: int = state.projects[region-1]
		if count<lifts[region].size() and not lifts[region][count][1]: return true
	return false

func refresh(state, animate: bool):
	var next := unlocked(state)
	if stage >= 0 and ((stage & next) != stage or rewound_lift(state)):
		trace_bridge(0)
		# Central joints survive a rewind. Restore their original draws
		# before freeing the district renderer that owns the instances.
		for batch in repeated: batch.enable(false)
		repeated.clear()
		for child in get_children(): child.free()
		deploying.clear()
		bridge_finishes.clear()
		spinners.clear()
		hinges.clear()
		lane_finish = null
		sky_lanes.free()
		unfolding = false
		fleet.clear()
		collar_site = 0
		ballast.clear()
		tenders.clear()
		docks.clear()
		lines.clear()
		pinions.clear()
		sockets.clear()
		bridge_batches.clear()
		batched_stage = 0
		finishes.clear()
		lifts.clear()
		drives.clear()
		roof_pins.clear()
		stage = -1
	# Rebuild from the post-offline output angle. No camera flight on load.
	var saved: Dictionary = state.saved_deployments if stage<0 else {}
	if stage == -1: prepare()
	if stage != next:
		for region in range(1,6):
			var dock: Node3D = docks[region]
			if not state.region_open(region) or dock.visible or deploying.has(region): continue
			dock.show()
			pinions[region].show()
			var line = lines[region]
			line.show()
			line.base.show()
			var leaves := hinges.slice(2*region-2,2*region)
			for leaf in leaves: leaf.show()
			if animate or saved.has(region):
				deploying[region] = saved.get(region,state.output_angle)
				extend(region,CAM_RATIO*(state.output_angle-deploying[region]))
		if next & CROWN and (stage<0 or not (stage & CROWN)):
			lane_origin = saved.get(0,state.output_angle)
			open_lanes(state.output_angle-lane_origin if animate or saved.has(0) else LANE_STROKE)
		saved.clear()
		stage = next
	sample_builds(state)

static func location(region: int) -> Vector3:
	if region >= 3: return OUTER[region-3]
	return ANCHOR * Vector3(-1 if region==1 else 1,1,1)

# The key rises through the shutter after the socket retracts.
const KEY_ARM := 0.88
const KEY_FACE := 0.32

func make_finial_key(lid):
	finial_key = spin(lid,Vector3.ZERO,UP,State.drum_step(State.Train.SOCKET))
	finial_key.name = "FinialKey"
	var m := Metal.new(true)
	m.ring(0,0.104,0.06,0.12,city.COPPER,24)
	m.ring(0,0.162,0.15,0.06,city.BRASS,24)
	m.ring(0,0.093,0.197,0.034,city.INK,16)
	m.bar(0,0.14,KEY_ARM,0.098,0.15,0.056,city.BRASS)
	m.bar(0,0.26,0.78,0.038,0.186,0.016,city.INK)
	m.bar(PI,0.13,0.46,0.16,0.15,0.056,city.COPPER)
	m.attach(finial_key,city.metal)
	var handle := Metal.new(true)
	handle.ring(0,0.117,0.15,0.074,city.COPPER,16)
	handle.ring(0,0.068,0.212,0.05,city.INK,16)
	handle.ring(0,0.101,0.27,0.066,Color(AZURE),16)
	handle.ring(0,0.076,0.3115,0.017,city.EDGE,16)
	handle.attach(finial_key,city.metal).position = Vector3.BACK*KEY_ARM
	Batch.bake_upright(finial_key)

# Each course advances the seam by one facet. Its brass edge and the
# two neighboring panels partition the same surface without overlays.
func iris_course(lid: Metal, i: int, course: int, inner: float, radius: float):
	var u := lid.radial(i*TAU/32,1)
	var v := lid.radial(((i+1)%32)*TAU/32,1)
	var a := u*inner
	var b := v*inner
	var c := v*radius
	var d := u*radius
	var sector := posmod(i-course,32)
	var dark := Color("123043")
	var bright := Color("147177")
	var tint := bright if sector%8<4 else dark
	if sector%4:
		lid.cap(a,b,c,d,UP,tint,-1)
		return
	var edge := b.lerp(c,.82)
	var lip := a.lerp(d,.18)
	lid.cap(a,b,edge,edge,UP,tint,-1)
	lid.cap(a,edge,c,lip,UP,city.BRASS,-1)
	lid.cap(lip,lip,c,d,UP,dark if sector%8==0 else bright,-1)

# Collapse the leaves against the inside of the bore. The shaft and
# shutter use absolute travel, even on the Observatory's split cam.
var shutter_metal: ShaderMaterial
func shutter(layer: Node3D, region: int):
	var spec: Array = State.LIFTS[region-1][1]
	var split: float = spec[2] if spec.size()>2 else 1.0
	var y := 0.095 if region<=2 else 0.085
	var root = operation(layer,0,UP*y,Vector3.ONE,0.075/split,0.15/split)
	root.name = "Shutter"
	var lid := Metal.new(true)
	var radii := [.17,.34,.55,.79,1.04]
	for i in 32:
		var u := lid.radial(i*TAU/32,1)
		var v := lid.radial(((i+1)%32)*TAU/32,1)
		lid.strip(u*.115,v*.115,.055,-.012,.024,city.BRASS,Metal.OUTER_WALL)
		lid.cap(u*.115,v*.115,v*.17,u*.17,UP,city.INK,-1)
		for course in radii.size()-1:
			iris_course(lid,i,course,radii[course],radii[course+1])
		lid.cap(u*1.04,v*1.04,v*1.07,u*1.07,UP,city.EDGE,-1)
		lid.cap(u*1.07,v*1.07,v*1.18,u*1.18,UP,city.COPPER if i%4==0 else city.INK,-1)
		lid.cap(u*1.18,v*1.18,v*1.21,u*1.21,UP,city.BRASS,-1)
		lid.cap(u*1.21,v*1.21,v*outer.BORE,u*outer.BORE,UP,Color(SLATE),-1)
	if not shutter_metal:
		shutter_metal = city.metal.duplicate()
		shutter_metal.set_meta("color_stroke",Vector2(.075,.15))
	lid.attach_folded(root,shutter_metal,root,outer.BORE)
	if region==2:
		# Link the top of the recessed socket axle to the key. A round
		# journal fits the 0.055 bore with a small running clearance.
		var axle_top: float = SOCKET_Y-SOCKET_TRAVEL+0.02+1.5*city.gear_height(SOCKET_PAIR.x*SOCKET_PITCH)
		var shaft = operation(layer,0,UP*axle_top,Vector3(0,1,0),0.15/split,0.16/split)
		shaft.name = "KeyJournal"
		city.drum(shaft,UP*(y-axle_top)/2,0.053,y-axle_top,SLATE,-1,32)
		make_finial_key(root)
	else:
		var plug = operation(layer,0,UP*(y-0.024),Vector3(0,1,0),0.15/split,0.16/split)
		city.drum(plug,UP*0.012,0.055,0.024,SLATE,-1,32)

# Leave a clear bay for the drive pillar on the near edge of the terrace.
const HOUSES := State.ROW_HOUSES
const GLASS := Color("ffdb7300")
const BLUE_GLASS := Color("69ebff00")
const SPIRE_GLASS := Color("ffdb7304")
const LANTERN_GLASS := Color("69ebff04")
const TERRACE_SHADER = preload("res://terrace.gdshader")
var row_metal: ShaderMaterial

# Keep the flush lens inside the mounting plane of the next lift.
func roof_socket(m: Metal, radius: float, y: float, height: float, glass: Color):
	m.ring(radius*.75,radius,y,height,city.BRASS,8,Metal.SEATED|Metal.SHAFT)
	m.ring(radius*.57,radius*.75,y,height,city.INK,8,Metal.INLAY)
	m.ring(radius*.22,radius*.57,y,height,glass,8,Metal.INLAY)
	for i in 8:
		m.strip(m.radial(i*PI/4,radius*.22),m.radial((i+1)*PI/4,radius*.22),0,y,height,city.EDGE,Metal.INLAY)

const BAY := 0.54
const MILL_PITCH := 1.12
const DOME_KEYS := 4
const DOME_BASE := 0.095
const DOME_PITCH := 1.035
const DOME_Y := 1.994
const DOME_GRIP := Vector3(0,2.17,1.19)
const PAIR := State.Train.ROOF_TEETH

func house(index: int, side: int) -> Vector3:
	var angle := lerpf(BAY,TAU-BAY,float(index-1)/(HOUSES-1))
	var p: Vector3 = city.ring_point(angle,1.62)
	p.y = 0.44+0.15*(index%3)+maxf(0,-p.z)*0.56
	# Step the ninth Sunwheel roof below the rear pinion and its bracket.
	if side<0 and index==9: p.y -= 0.42
	# Keep the back row below the shallowest sightline from the
	# rotating roof keys. Move the socket and its finial together.
	if side>0 and index%2:
		p.y = minf(p.y,DOME_GRIP.y+0.04-LANTERN_SEAT-lantern_rise(index)-0.41)
	return p

const LANTERN_SEAT := 0.42
const STEEPLE_SEAT := 0.31

static func steeple_height(index: int) -> float:
	return 0.92+0.17*(index%3)

# The spire unfolds radially from its roof socket during the first
# quarter of its own lift. Both dimensions follow the same shaft.
func spire_mount(parent):
	var cam: Array = parent.get_meta("operation")
	return operation(parent,0,Vector3.ZERO,Vector3(0,1,0),cam[2],lerpf(cam[2],cam[3],.25))

# Inset one narrow pane per face between dark metal shoulders.
# Partition the shell itself to avoid laying glass over the wall.
func light_slots(m: Metal, foot: Vector2, head: Vector2, glass: Color):
	for i in 8:
		var a := m.radial(i*PI/4,1)
		var b := m.radial((i+1)*PI/4,1)
		var lo := a*foot.x+UP*foot.y
		var hi := a*head.x+UP*head.y
		for edge in [.33,.67,1.0]:
			var axis := a.lerp(b,edge)
			var next_lo := axis*foot.x+UP*foot.y
			var next_hi := axis*head.x+UP*head.y
			m.quad(lo,hi,next_hi,next_lo,glass if edge==.67 else city.INK)
			lo = next_lo
			hi = next_hi

func steeple(parent, index: int):
	var h := steeple_height(index)-STEEPLE_SEAT
	var m := Metal.new(true)
	m.shell([[0.124,0.0],[0.124,0.046,city.BRASS],[0.109,0.056,city.EDGE]])
	light_slots(m,Vector2(.109,.056),Vector2(.109,h-.51),SPIRE_GLASS)
	m.shell([[0.109,h-0.51],[0.144,h-0.48,city.BRASS],
		[0.144,h-0.38,SPIRE_GLASS],[0.198,h-0.35,city.EDGE],
		[0.198,h-0.32,city.BRASS],[0.04,h-0.068,Color(city.ROOF)],
		[0.024,h-0.048,city.EDGE]])
	m.disk(0.024,h-0.024,0.048,SPIRE_GLASS,8,true)
	m.attach(spire_mount(parent),city.metal if preview_build else row_metal).name = "Steeple%d"%index

func sun_roof(parent, h: float, index: int):
	var m := Metal.new(true)
	m.shell([[0.23,0.0],[0.268,0.032,city.BRASS],[0.268,0.064,city.EDGE],
		[0.18,0.216,Color(RED)],[0.18,0.236,city.COPPER],
		[0.14,0.278,Color(RED)]])
	if index%2: roof_socket(m,.14,.294,.032,GLASS)
	else:
		m.disk(0.14,0.294,0.032,city.BRASS,8,true)
		m.shell([[0.13,STEEPLE_SEAT],[0.025,0.445,Color(RED)]])
		m.disk(0.025,0.4575,0.025,GLASS,8,true)
	facade(m,parent,h,"SunRoof%d"%index)

# The house supports a glazed cupola. Its flat brass button is the
# mounting face for the later Observatory finial.
func lantern_roof(parent, h: float, index: int):
	var m := Metal.new(true)
	m.shell([[0.224,0.0],[0.267,0.035,city.BRASS],[0.267,0.062,city.EDGE],
		[0.173,0.18,Color(TEAL)],[0.175,0.204,city.BRASS],
		[0.148,0.216,city.INK],[0.148,0.322,BLUE_GLASS],
		[0.177,0.336,city.EDGE],[0.107,0.39,Color(TEAL)]])
	roof_socket(m,.107,.405,.03,BLUE_GLASS)
	facade(m,parent,h,"Cupola%d"%index)

func facade(m, parent, h: float, label: String):
	for i in m.vertices.size(): m.vertices[i] += UP*h
	# Both faces share this mesh with the roof. Inlay the windows
	# into the facade to leave the socket and the outer rim clear.
	var wall := Color("6a4740")
	var levels := maxi(1,roundi(h/0.46))
	for side in [-1,1]:
		var x := Vector3.RIGHT*float(side)
		var z := Vector3.BACK*float(side)
		var edge := x*0.235-z*0.26
		m.quad(edge,edge+z*0.52,edge+UP*h+z*0.52,edge+UP*h,wall)
		for level in levels:
			var base := z*0.26+UP*(h*level/levels)
			var floor_h := h/levels
			var sill := base+UP*(floor_h*0.2)
			var lintel := base+UP*(floor_h*0.8)
			var band := base+UP*(floor_h-0.032)
			var top := base+UP*floor_h
			var half := x*0.235
			m.quad(base-half,sill-half,sill+half,base+half,wall)
			m.quad(lintel-half,band-half,band+half,lintel+half,wall)
			m.quad(band-half,top-half,top+half,band+half,city.BRASS)
			var cuts := [-0.235,-0.16,-0.075,0.075,0.16,0.235]
			for j in 5:
				var a := x*float(cuts[j])
				var b := x*float(cuts[j+1])
				m.quad(sill+a,lintel+a,lintel+b,sill+b,GLASS if j%2 else wall)
	var corners := [Vector3(-0.235,h,-0.26),Vector3(0.235,h,-0.26),Vector3(0.235,h,0.26),Vector3(-0.235,h,0.26)]
	m.quad(corners[0],corners[1],corners[2],corners[3],city.INK)
	if not row_metal:
		row_metal = ShaderMaterial.new()
		row_metal.shader = TERRACE_SHADER
		row_metal.set_shader_parameter("painted_batch",true)
		row_metal.set_shader_parameter("paint_by_rise",true)
	m.attach(parent,city.metal if preview_build else row_metal).name = label

static func lantern_rise(index: int) -> float:
	return 0.09+0.17*(index%3)

func lantern_spire(parent, index: int):
	var rise := lantern_rise(index)
	var m := Metal.new(true)
	light_slots(m,Vector2(.096,0),Vector2(.078,rise),LANTERN_GLASS)
	m.shell([[0.078,rise],[0.126,rise+0.035,city.BRASS],
		[0.126,rise+0.146,LANTERN_GLASS],[0.149,rise+0.17,city.EDGE],
		[0.026,rise+0.37,Color(TEAL)]])
	m.disk(0.026,rise+0.39,0.04,LANTERN_GLASS,8,true)
	m.attach(spire_mount(parent),city.metal if preview_build else row_metal).name = "Finial%d"%index

var preview_build := false

func platform(base, side, region):
	var dock = base
	var paint := RED if side < 0 else TEAL
	city.drum(dock,-UP*1.85,0.14,1.25,SLATE,0.96,32)
	city.drum(dock,-UP*1.2,1.04,0.14,GOLD,-1,32)
	city.drum(dock,-UP*0.855,1.08,0.55,paint,1.93,32)
	outer.drive_well(self,dock,region,paint)
	dock = tier(base,region)
	for i in range(1,HOUSES+1):
		var p := house(i,side)
		var h := p.y-TERRACE_Y
		p.y = TERRACE_Y
		var block = row(dock,p,i-1,HOUSES)
		block.rotation.y = atan2(p.x,p.z)
		if side>0:
			lantern_roof(block,h,i)
			continue
		sun_roof(block,h,i)

	for i in 8:
		var pendant = row(dock,city.ring_point(i*PI/4,2.005,-0.58),i,8)
		city.drum(pendant,-UP*0.23,0.065,0.46,GOLD,-1,6)
		city.drum(pendant,-UP*0.70,0.005,0.48,LIGHT if side<0 else AZURE,0.064,6)
	# On the sleeping map each spire fades with its terrace roof.
	# In play the second lift installs it on the finished roof.
	var terrace = dock
	dock = tier(base,region)
	var caps = terrace if preview_build else dock
	for i in range(1,HOUSES+1,2):
		var p := house(i,side)
		if side < 0:
			var cap = row(caps,p+UP*STEEPLE_SEAT,(i-1)>>1,8)
			steeple(cap,i)
		else:
			var lantern = operation(caps,0,p+UP*LANTERN_SEAT,Vector3(1,0,1),i*0.035,0.46+i*0.035)
			lantern_spire(lantern,i)
	if side>0:
		# Lay the roof out on the deck as the last lanterns seat.
		# The spindle starts rising just before the high-load cam.
		var deck = operation(dock,0,UP*DOME_BASE,Vector3(0,1,0),0.76,1.0)
		deck.name = "Footing"
		var rise = operation(deck,1,Vector3.ZERO,Vector3(1,0,1),State.DOME_CAM)
		dock = rise
	else:
		# The winding socket has to retract before the central pier rises.
		var deck = operation(dock,0,UP*0.095,Vector3(0,1,0),0.16,0.30)
		deck.name = "Footing"
		dock = operation(deck,0,Vector3.ZERO,Vector3(1,0,1),State.PIER_START,1.0)
	dock = city.group(dock,-UP*0.095)
	var pier_top := 1.95 if side<0 else 1.935
	var pier = city.drum(dock,UP*((TERRACE_Y+pier_top)/2),0.98,pier_top-TERRACE_Y,SLATE,0.68,10)
	pier.name = "PierBody"
	if side<0:
		var crown := Metal.new(true)
		# Leave the rays flush with the rim so the mill can seat on top.
		crown.ring(0.835,0.95,2.0,0.1,city.BRASS,32)
		crown.ring(0.345,0.835,1.988,0.076,Color(TEAL),32)
		for i in 32:
			var long_ray := i%2==0
			crown.bar(i*TAU/32,0.38 if long_ray else 0.60,0.80,
				0.045 if long_ray else 0.025,2.038,0.024,city.EDGE if long_ray else city.COPPER)
		crown.ring(0.27,0.345,2.0,0.1,city.EDGE,32)
		crown.ring(0.18,0.27,2.0,0.1,city.INK,32)
		crown.disk(0.18,2.0,0.1,Color(AZURE),32,true)
		crown.attach(dock,city.metal).name = "PierCrown"
	for y in [1.25,1.83]:
		city.drum(dock,UP*y,0.95,0.1,GOLD,-1,10)
	for i in 10:
		var p: Vector3 = city.ring_point(i*TAU/10,0.77,1.54)
		city.drum(dock,p,0.054,0.46,LIGHT,-1,6)
	if side>0:
		roof_shaft(dock,DOME_PITCH,DOME_Y-0.053)
		observatory(dock)
	else:
		roof_shaft(dock,MILL_PITCH,2.05)
	dock = tier(base,region)
	if side < 0:
		dock.rotation.y = 0.60
		windmill(dock)
	else:
		orrery(dock)

# The shaft rises with the pier. On Sunwheel the pinion and collar
# are fitted together on the next lift, above the completed journal.
func roof_shaft(parent, pitch: float, top: float):
	var height := top-TERRACE_Y
	var axis := Vector3.BACK*pitch*(1+State.Train.ROOF_RATIO)
	var post = spin(parent,axis+UP*TERRACE_Y,UP,1.0)
	post.name = "RoofArbor"
	var shaft := Metal.new(true)
	shaft.ring(0,0.092,height/2,height,city.COPPER,12)
	for i in 4:
		shaft.bar(i*PI/2,0.09,0.102,0.035,height/2,height-0.34,city.EDGE)
	shaft.attach(post,city.metal)
	for y in [TERRACE_Y,top-0.16]:
		var bearing := Metal.new(true)
		bearing.ring(0.098,0.16,0.08,0.16,city.INK,16)
		for band in [0.025,0.135]:
			bearing.ring(0.16,0.18,band,0.032,city.BRASS,16)
		bearing.attach(parent,city.metal).position = axis+UP*y

func roof_pinion(parent, pitch: float, center: float, face: float, angle := 0.0, speed := 1.0):
	var r := pitch*State.Train.ROOF_RATIO
	var wheel = joint(parent,city.ring_point(angle,pitch+r,center))
	var phase: float = city.mesh_phase(angle,0,PAIR.y,PAIR.x)
	city.gears.append([wheel,speed,phase,false,branch-1])
	var m := Metal.new(true)
	m.rim(r,PAIR.x,face,city.COPPER,true)
	m.ring(0.59*r,0.71*r,0,face*0.8,city.BRASS,24)
	for i in 6:
		m.bar(i*TAU/6,0.092,0.60*r,0.042,0,face*0.7,city.EDGE)
	m.ring(0,0.096,0,face,city.INK,12)
	m.ring(0,0.059,face/2+0.009,0.018,city.BRASS,6,Metal.SEATED)
	m.bar(0,0.098,0.58*r,0.036,face*0.35+0.008,0.016,Color(AZURE))
	m.attach(wheel,city.metal)
	return wheel

# A fixed spindle supports the orrery through the opening in the
# rotating roof. The entire assembly telescopes with the same cam.
func observatory(dock):
	roof_pins[branch] = roof_pinion(dock,DOME_PITCH,DOME_Y,0.106)
	roof_pins[branch].name = "RoofPinion"
	city.drum(dock,UP*2.085,0.396,0.30,SLATE,-1,24)
	city.drum(dock,UP*2.28,0.445,0.09,GOLD,-1,32)
	var seat := Metal.new(true)
	seat.ring(0.43,0.64,1.942,0.014,city.BRASS,36,Metal.SEATED)
	seat.attach(dock,city.metal)
	var roof = spin(dock,Vector3.ZERO,UP,State.trains[0][1].steps[State.Train.ROOF])
	roof.name = "Dome"
	var dial := Metal.new(true)
	dial.rim(DOME_PITCH,PAIR.y,0.106,city.BRASS,true)
	dial.ring(0.48,DOME_PITCH*(1.0-3.65/PAIR.y),0.005,0.10,city.INK,72)
	for i in 4:
		var outer := 0.946-i*0.115
		var y := 0.055+i*0.049
		dial.ring(0.48,outer,y+0.0245,0.049,Color(TEAL),36)
		dial.ring(outer-0.021,outer,y+0.056,0.014,city.COPPER,36)
		for j in 12:
			dial.bar(j*TAU/12,outer-0.115,outer-0.02,0.102 if j==0 else 0.046,
				y+0.061,0.024,Color(AZURE) if j==0 else city.EDGE)
	dial.ring(0.48,0.547,0.267,0.032,city.BRASS,36)
	# Each key clears the passing pinion. A quarter turn between
	# keys keeps one whole lifting stroke on the near side.
	for i in DOME_KEYS:
		var angle := i*TAU/DOME_KEYS
		dial.bar(angle,0.862,0.925,0.085,0.103,0.060,city.BRASS)
		dial.bar(angle,0.862,1.13,0.085,0.148,0.03,city.BRASS)
		dial.bar(angle,1.13,1.25,0.12,0.154,0.044,Color(AZURE) if i==0 else city.EDGE)
	dial.attach(roof,city.metal).position.y = DOME_Y

const SAIL_HEIGHT := 4.17
const WINDLASS_ARM := 1.06
const WINDLASS_FACE := 2.145
const WINDLASS_KEYS := 6

const MILL_REACH := MILL_PITCH*(1+State.Train.ROOF_RATIO)
const MILL_HOUSING_RADIUS := 0.74
const MILL_SEAT := 2.05
const MILL_FACE := 0.07
const MILL_CAP := 2.85
const MITER_HALF := 0.148
const MITER_TEETH := State.Train.MITER_TEETH
const RISER_BASE := 2.138

func mount_miter(node: Node3D, vertical: bool, offset: Vector3):
	var part := MeshInstance3D.new()
	var key := "miter_riser" if vertical else "miter_sail"
	part.mesh = city.Library.lookup(key,city.miter_casting.bind(vertical,SAIL_HEIGHT-RISER_BASE if vertical else MITER_HALF))
	part.material_override = city.metal
	node.add_child(part)
	part.position = offset

# The outgoing spindle crosses the apex. Both gears contact on the
# rear side of the post, reversing rotation into the sail shaft.
func sail_drive(dock, seat, train, collar: int) -> float:
	var output: int = train.mesh(collar,PAIR.y,PAIR.x)
	var miter: int = train.mesh(output,MITER_TEETH,MITER_TEETH)
	var angle: float = dock.rotation.y+PI
	var pin = roof_pinion(seat,MILL_PITCH,0.035,0.07,angle,train.speeds[output])
	pin.name = "SailPinion"
	var support := Metal.new()
	support.bar(angle,0.91,MILL_REACH,0.145,-0.083,0.092,city.BRONZE)
	support.attach(seat,city.metal)
	var foot: Vector3 = city.ring_point(angle,MILL_REACH)
	city.drum(seat,foot-UP*0.0185,0.114,0.037,GOLD,-1,16)
	var rear := Vector3.FORWARD*MILL_REACH
	var rise = operation(dock,0,rear+UP*RISER_BASE,Vector3(1,0,1),0.50,1.0)
	var post = spin(rise,Vector3.ZERO,UP,train.speeds[output])
	post.name = "SailRiser"
	var apex := UP*(SAIL_HEIGHT-RISER_BASE)
	mount_miter(post,true,apex)
	var cross_shaft = city.group(rise,apex)
	cross_shaft.basis = Basis(Vector3.RIGHT,Vector3.BACK,Vector3.DOWN)
	var driven = spin(cross_shaft,Vector3.ZERO,UP,train.speeds[miter])
	driven.name = "SailMiter"
	mount_miter(driven,false,Vector3.ZERO)
	var start := MITER_HALF-MILL_REACH
	var drive = operation(dock,1,Vector3(0,SAIL_HEIGHT,start),Vector3(1,1,0),0.0,SAIL_CAM)
	drive.name = "SailShaft"
	var bearing = city.group(drive,Vector3.ZERO)
	bearing.basis = Basis(Vector3.RIGHT,Vector3.BACK,Vector3.DOWN)
	var axle = spin(bearing,Vector3.ZERO,UP,train.speeds[miter])
	axle.name = "SailAxle"
	var rod := Metal.new()
	var span := 0.97-start
	rod.ring(0,0.092,span/2,span,city.BRONZE,16)
	rod.bar(0,0.091,0.102,0.037,span/2,span-0.26,city.EDGE)
	for y in [0.06,span-0.06]:
		rod.ring(0.092,SLEEVE_RADIUS,y,0.12,city.BRASS,16,Metal.SHAFT)
	rod.attach(axle,city.metal)
	return train.speeds[miter]

# Leave a through bore even for the larger leading collar as the
# horizontal shaft extends. The square outer bearing seats both cones.
func sail_housing(tower):
	var height := SAIL_HEIGHT-2.05
	var depth := 0.17
	var low := height-depth-1.285
	var high := 2.535-height-depth
	var taper := (MILL_HOUSING_RADIUS-0.035)/1.25
	city.drum(tower,UP*(1.285+low/2),MILL_HOUSING_RADIUS,low,RED,MILL_HOUSING_RADIUS-taper*low,12)
	city.drum(tower,UP*(2.535-high/2),0.035+taper*high,high,RED,0.035,12)
	var box := Metal.new()
	var corners := PackedVector3Array()
	for i in 24:
		var v := box.radial(i*TAU/24,depth)
		corners.append(v*(depth/maxf(absf(v.x),absf(v.z))))
	for i in 24:
		box.strip(corners[i-1],corners[i],0.14,0,0.72,Color(TEAL))
	for side in [-1,1]:
		box.ring(0.14,0.168,side*0.385,0.05,city.BRASS,24)
		for y in [-0.30,0.30]:
			box.bar(side*PI/2,depth,depth+0.012,0.34,y,0.034,city.BRASS)
		box.bar(side*PI/2,depth,depth+0.012,0.029,0,0.55,city.COPPER)
		box.bar(side*PI/2,depth+0.012,depth+0.027,0.114,0,0.114,city.EDGE)
	var mount: Node3D = joint(tower,UP*height)
	mount.name = "SailJournal"
	mount.rotation.x = PI/2
	box.attach(mount,city.metal)

var sail_hub: Node3D
var clutch_lamp: ShaderMaterial
var clutch_seat := 0
const SAIL_CAM := State.SAIL_CAM
const SLEEVE_RADIUS := 0.125
# The 24-sided hub must cover the 16-sided sleeve even at mid-chord.
const FOLDED_HUB := 0.127
const SAIL_ROOT := 0.13
const SAIL_TIP := Vector3(0,0.155,1.83)

# A single raised brass rail binds the eight shutter ends together.
# Its two feet sit on the outer corners of the first and last slats.
func sail_rail(m: Metal,axis: Vector3,side: Vector3):
	var span := (axis+side*.125)*(.162*7+.145)
	var foot := axis*.59+side*(.0425+.195+.59*.125)+UP*.115
	var a := foot-side*.042
	var b := a+side*.010+UP*.021
	var c := foot-side*.008+UP*.021
	m.quad(a,b,b+span,a+span,city.BRASS)
	m.quad(b,c,c+span,b+span,city.EDGE)
	m.quad(c,foot,foot+span,c+span,city.COPPER)
	m.quad(foot,a,a+span,foot+span,city.BRONZE)
	m.quad(a,foot,c,b,city.BRASS)
	m.quad(b+span,c+span,foot+span,a+span,city.BRASS)

func windmill(dock):
	# The fixed pier ends at 2.05. Unfold the annulus vertically so
	# its bore clears the tower, even during the first cam stroke.
	var seat = operation(dock,0,UP*MILL_SEAT,Vector3(1,0,1),0.0,0.5)
	seat.rotation.y = -dock.rotation.y
	roof_pins[branch] = roof_pinion(seat,MILL_PITCH,MILL_FACE/2,MILL_FACE)
	roof_pins[branch].name = "RoofPinion"
	var train := State.Train.new()
	var rim := train.mesh(State.Train.MOTOR,PAIR.x,PAIR.y)
	var collar = spin(seat,UP*0.035,UP,train.speeds[rim])
	collar.name = "Windlass"
	var plate := Metal.new(true)
	plate.rim(MILL_PITCH,PAIR.y,0.07,city.BRASS,true)
	plate.ring(0.775,MILL_PITCH*(1.0-3.65/PAIR.y),0,0.07,Color(TEAL),72)
	plate.ring(0.79,0.82,0.041,0.012,city.COPPER,72,Metal.SEATED)
	for j in 36:
		var key := j%(36/WINDLASS_KEYS)==0
		var angle := j*TAU/36
		if key:
			# The blue end passes over the driver tips, clear of the mesh.
			plate.bar(angle,0.84,0.99,0.114,0.040,0.010,city.BRASS)
			plate.bar(angle,0.84,1.10,0.114,0.0525,0.015,Color(AZURE))
		else:
			plate.bar(angle,0.92,0.98,0.026,0.0475,0.025,city.BRASS)
	plate.attach(collar,city.metal)
	var tower = operation(dock,0,UP*MILL_SEAT,Vector3(1,0,1))
	city.drum(tower,UP*0.72,0.68,1.44,"d4a86b",0.43,16)
	for i in 12:
		var beam = city.group(tower,Vector3.ZERO)
		beam.rotation.y = i*TAU/12
		city.box(beam,Vector3(0,0.72,0.55),Vector3(0.056,1.46,0.056),city.BRONZE).rotation.x = -0.17
		if i%2:
			city.box(beam,Vector3(0,0.76,0.55),Vector3(0.145,0.42,0.065),LIGHT).rotation.x = -0.17
	for y in [0.10,0.44,1.04,1.36]:
		city.drum(tower,UP*y,0.72-0.17*y,0.065,city.BRONZE,-1,24)
	sail_housing(tower)
	city.drum(tower,UP*(MILL_CAP-0.315/2),0.06,0.315,GOLD)
	var ratio := sail_drive(dock,seat,train,rim)
	# Extrude the retaining cap from the sleeve face. Its full depth
	# seats before the player can take the grip on the extending spar.
	var nose = operation(dock,1,Vector3(0,SAIL_HEIGHT,0.97),Vector3(1,1,0),SAIL_CAM,0.45)
	var hub = operation(nose,1,Vector3.BACK*0.06,Vector3.ONE,SAIL_CAM,1.0)
	sail_hub = hub
	clutch_lamp = glow(hub,UP*0.1,1.35,"ffab36")
	clutch_seat = 0
	hub.rotation.x = PI/2
	var rotor = spin(hub,Vector3.ZERO,UP,ratio)
	rotor.name = "Sails"
	var sails := Metal.new()
	sails.ring(0.39,0.42,0,0.12,city.EDGE,36,Metal.OUTER_WALL)
	sails.ring(0.42,0.49,0,0.12,Color(TEAL),36,Metal.OUTER_WALL|Metal.SHAFT)
	sails.ring(0.49,0.51,0,0.12,city.BRASS,36,Metal.OUTER_WALL|Metal.SHAFT)
	sails.ring(0.51,0.53,0,0.12,city.COPPER,36,Metal.SHAFT)
	# The spars sit on the forward face of both hub and ring. A
	# stepped retaining cap clamps them without crossing the rim.
	var rim_end := sails.vertices.size()
	sails.ring(0,0.19,0,0.12,city.COPPER,24)
	sails.ring(0,0.23,0.1475,0.045,city.COPPER,24,Metal.SEATED)
	sails.ring(0.149,0.197,0.178,0.016,city.EDGE,24,Metal.SEATED)
	sails.ring(0,0.14,0.18,0.02,city.INK,24,Metal.SEATED)
	sails.ring(0,0.092,0.203,0.026,city.BRASS,6,Metal.SEATED)
	# Keep the rear disk wider than the shaft through the whole stroke.
	# Fold the outer ring around it. Each blade packs along its own
	# axis so all eight slats retain their gaps as they telescope.
	var folded := sails.vertices.duplicate()
	for j in folded.size():
		var v := folded[j]
		var scale := SAIL_ROOT/v.slide(UP).length() if j<rim_end else FOLDED_HUB/0.19
		folded[j] = Vector3(v.x*scale,v.y,v.z*scale)
	for i in 6:
		var a := i*TAU/6
		sails.bar(a,0.10,1.96,0.085,0.0925,0.065,city.BRASS)
		var axis := sails.radial(a,1)
		var side := sails.radial(a+PI/2,1)
		for j in 8:
			var r := 0.59+0.162*j
			var tint: Color = city.COPPER if j in [0,7] else (city.EDGE if j%2 else city.BRASS)
			var u := axis*r+side*0.0425+UP*0.115
			var v := u+axis*0.145
			var edge := u+side*(0.195+r*0.125)
			var tip := edge+axis*0.145+side*(0.145*0.125)
			var h := UP*0.045
			# Flush enamel follows the taper. Split the face so the stripe
			# stays attached all the way down to a collapsed blade.
			var a0 := u.lerp(edge,0.53)
			var a1 := v.lerp(tip,0.53)
			var b0 := u.lerp(edge,0.86)
			var b1 := v.lerp(tip,0.86)
			sails.quad(u,a0,a1,v,tint)
			sails.quad(a0,b0,b1,a1,Color(TEAL))
			sails.quad(b0,edge,tip,b1,tint)
			sails.quad(v-h,tip-h,edge-h,u-h,tint.darkened(0.25))
			for pair in [[u,edge],[edge,tip],[tip,v]]:
				sails.quad(pair[0],pair[1],pair[1]-h,pair[0]-h,tint.darkened(0.25))
		sail_rail(sails,axis,side)
		# Six register pins seat on the front of the spars at the rim.
		var pin := sails.vertices.size()
		sails.disk(.039,.141,.032,city.EDGE,8,true)
		sails.disk(.022,.162,.010,city.INK,6,true)
		for j in range(pin,sails.vertices.size()): sails.vertices[j] += axis*.455
		for j in range(folded.size(),sails.vertices.size()):
			var v := sails.vertices[j]
			var reach := 0.10*FOLDED_HUB/0.19 if v.dot(axis)<0.15 else SAIL_ROOT
			folded.append(axis*reach+UP*v.y)
	# One distinct grip stays indexed to the player's hand as it extends.
	sails.bar(0,SAIL_TIP.z-.114,SAIL_TIP.z+.114,.144,SAIL_TIP.y-.015,.03,BLUE_GLASS)
	for j in range(folded.size(),sails.vertices.size()):
		folded.append(Vector3(0,sails.vertices[j].y,SAIL_ROOT))
	Metal.attach_stroke(sails.attach(rotor,city.metal),hub,folded)

# Three enclosed compound outputs leave the central globe. The tires
# run inside the bands, so a band turns in the same sense as its wheel.
const ORBIT_MARKS := [24,36,48]
const ORBIT_REACH := [5.2,0.4,0.0]
const ORBIT_TIRES := [10,12,16]

func orbit_drive(axis: Node3D, i: int, track: float):
	var train := State.Train.new()
	var input := train.mesh(State.Train.MOTOR,[60,48,48][i],12)
	if i==1: input = train.mesh(input,12,12)
	var tire: float = track/ORBIT_TIRES[i]
	var output := train.inner_roller(input,tire,track)
	var rotor = spin(axis,Vector3.ZERO,UP,train.speeds[output])
	rotor.name = "Orbit%d"%i
	# Offset each radial arm behind the wheel. The arm passes through
	# the open part of the smaller orbits for the entire revolution.
	var arm = joint(axis,Vector3.ZERO)
	arm.rotation.y = ORBIT_REACH[i]
	var reach := track-tire
	var carrier := Metal.new()
	carrier.bar(0,0.54,reach,0.042,-0.098,0.052,city.COPPER)
	carrier.bar(0,0.565,reach-0.041,0.017,-0.067,0.010,city.EDGE)
	carrier.attach(arm,city.metal)
	var bearing = city.group(arm,Vector3.BACK*reach)
	city.drum(bearing,-UP*0.098,0.041,0.068,SLATE,-1,16)
	city.drum(bearing,-UP*0.058,0.038,0.012,GOLD,-1,16)
	Batch.bake(arm,false,city.metal)
	var wheel = spin(arm,Vector3.BACK*reach,UP,train.speeds[input])
	wheel.name = "OrbitWheel%d"%i
	var m := Metal.new()
	m.ring(0,0.016,-0.002,0.10,city.BRASS,12)
	m.ring(0.016,tire-0.015,0,0.068,city.COPPER,24,Metal.SHAFT)
	m.ring(tire-0.015,tire,0,0.058,city.INK,24,Metal.SHAFT)
	for side in [-1,1]:
		m.bar(0,0.016,tire-0.016,0.017,side*0.038,0.008,Color(AZURE))
	m.attach(wheel,city.metal)
	return rotor

# A flush gilt stripe shares the top face with the enamel. Keep both
# sides of every tilted band visible even from below the equator.
func orbit_band(m: Metal, r: float, lacquer: Color):
	var top := UP*0.0435
	var stripe := -1
	for i in 96:
		var a := m.radial(TAU*i/96,1.0)
		var b := m.radial(TAU*(i+1)/96,1.0)
		var inside := r-0.058
		var edge := r+0.039
		var rim := r+0.058
		m.quad(a*rim+top,b*rim+top,b*rim-top,a*rim-top,lacquer.darkened(0.18))
		m.quad(a*inside-top,b*inside-top,b*inside+top,a*inside+top,lacquer.darkened(0.28))
		m.prev_bottom = m.cap(a*rim-top,b*rim-top,b*inside-top,a*inside-top,-UP,lacquer.darkened(0.25),m.prev_bottom)
		m.prev_top = m.cap(a*inside+top,b*inside+top,b*edge+top,a*edge+top,UP,lacquer,m.prev_top)
		stripe = m.cap(a*edge+top,b*edge+top,b*rim+top,a*rim+top,UP,city.BRASS,stripe)

const GLOBE_RADIUS := 0.56
const GLOBE_FOOT := 2.565
const GLOBE_RISE := 1.61
const GLOBE_START := 0.22

func orrery(dock):
	# Raise the plinth first. The orbits and spindle expand from the
	# same socket so no ring has to pass through a deployed shaft.
	var foot = operation(dock,0,UP*2.325,Vector3(1,0,1),0,0.22)
	city.drum(foot,UP*0.09,0.36,0.18,SLATE,0.235,24)
	city.drum(foot,UP*0.21,0.26,0.06,GOLD,-1,24)
	var frame = operation(dock,0,UP*GLOBE_FOOT,Vector3.ZERO,GLOBE_START,1)
	frame.name = "Armillary"
	var pivot := UP*GLOBE_RISE
	city.drum(frame,UP*0.55,0.09,1.1,GOLD)
	for y in [0.08,0.84,1.01]:
		city.drum(frame,UP*y,0.14,0.055,SLATE,-1,16)
	var globe = city.group(frame,pivot)
	globe.name = "StarGlobe"
	glow(globe,Vector3.ZERO,3.6,AZURE,0.0)
	var core := SphereMesh.new()
	core.radial_segments = 32
	core.rings = 15
	core.height = 1.0
	# Cabochons sit on the face, clear of the continuous running surface.
	var jewel := SphereMesh.new()
	jewel.is_hemisphere = true
	jewel.radius = 0.077
	jewel.height = 0.077
	jewel.radial_segments = 16
	jewel.rings = 6
	var enamel := ShaderMaterial.new()
	enamel.shader = preload("res://celestial.gdshader")
	var sphere := MeshInstance3D.new()
	sphere.mesh = core
	globe.add_child(sphere)
	sphere.material_override = enamel
	sphere.scale = Vector3.ONE*(2*GLOBE_RADIUS)
	for i in 3:
		var axis = city.group(frame,pivot)
		axis.rotation.x = [0.21,1.15,-0.86][i]
		axis.rotation.z = [0.0,0.7,1.12][i]
		var r := 0.88+0.29*i
		var rotor = orbit_drive(axis,i,r-0.058)
		var m := Metal.new()
		var lacquer: Color = [Color("13646e"),Color("98363d"),Color("233759")][i]
		orbit_band(m,r,lacquer)
		var marks: int = ORBIT_MARKS[i]
		for j in marks:
			if j==marks/4: continue
			var major := j%(marks/12)==0
			m.bar(TAU*j/marks,r-0.05 if major else r,r+0.039,0.043 if major else 0.024,
				0.052,0.017,city.EDGE if major else city.BRASS)
		var start := m.vertices.size()
		m.ring(0,0.038,0.0535,0.020,city.COPPER,16)
		for v in range(start,m.vertices.size()): m.vertices[v].x += r
		m.attach(rotor,city.metal)
		city.part(rotor,jewel,Vector3(r,0.0635,0),["ff8f45","8fe6e4","ffda82"][i])

static func bridge_ends(center: Vector3) -> PackedVector3Array:
	var direction := Vector3(center.x,0,center.z).normalized()
	var a := direction*HUB_DISTANCE+UP*0.14
	var setback := 3.79 if center.length()>12 else 3.26
	if center==OUTER[1]: setback = QUAY_SETBACK
	var b := center-direction*setback-UP*0.50
	return PackedVector3Array([a,b])

func bridge(center: Vector3, base: Node3D):
	var ends := bridge_ends(center)
	var a := ends[0].move_toward(ends[1],APRON)
	var b := ends[1]
	var platform = city.group(base,ends[0])
	platform.basis = Basis.looking_at(b-a,UP,true)
	city.box(platform,Vector3(0,0,0.545),Vector3(0.77,0.17,0.65),SLATE)
	for x in [-0.34,0.34]:
		city.box(platform,Vector3(x,0.087,0.545),Vector3(0.046,0.032,0.65),GOLD)
	for i in 4:
		city.box(platform,Vector3(0,0.095,0.30+0.16*i),Vector3(0.59,0.049,0.136),city.BRONZE)
	Batch.bake(platform)
	var mid := (a+b)/2
	for foot in [a,b]:
		var leaf = joint(self,foot)
		hinges.append(leaf)
		leaf.look_at_from_position(foot,mid,UP,true)
		var span: float = foot.distance_to(mid)
		city.box(leaf,Vector3(0,0,span/2),Vector3(0.87,0.19,span),SLATE)
		# The socket under the outer leaf carries the crossbeam. Its upper
		# surface meets the deck and its underside seats the sliding beam.
		if foot==b:
			city.box(leaf,Vector3(0,-0.1075,0),Vector3(0.46,0.025,0.22),city.BRONZE)
		for x in [-0.4,0.4]:
			city.box(leaf,Vector3(x,-0.41,span/2),Vector3(0.09,0.11,span),GOLD)
			for k in 4:
				var height := 0.42
				var length := span/4
				var brace = city.box(leaf,Vector3(x,-height/2,(k+0.5)*length),Vector3(0.065,0.073,sqrt(height*height+length*length)),city.BRONZE)
				brace.rotation.x = atan2(height,length)*(1 if k%2 else -1)
			city.box(leaf,Vector3(x,0.19,span/2),Vector3(0.06,0.06,span),GOLD)
			# End posts stop at the rail underside and stay on their
			# own leaf through the telescoping stroke.
			for z in [0.04,span/2,span-0.04]:
				city.box(leaf,Vector3(x,0.1275,z),Vector3(0.055,0.065,0.055),GOLD)
		for j in 6:
			city.box(leaf,Vector3(0,0.076,(j+0.5)*span/6),Vector3(0.69,0.085,span/8),city.BRONZE)
		Batch.bake(leaf)

# A shallow turntable rides below the main race. Cast the bronze
# outriggers and the two rail profiles with it in one rotating mesh.
func turntable(band: Metal):
	# The keel covers the top. Sweep a single stepped profile instead
	# of stacking closed cylinders with hidden interior faces.
	band.shell([[4.35,-0.196],[4.35,-0.14,city.COPPER],
		[4.43,-0.14,city.BRASS],[4.43,-0.116,city.BRASS],
		[4.39,-0.116,city.EDGE],[4.39,0,Color(SLATE)]],48)
	for i in 8:
		band.bar(TAU*i/8,4.374,4.408,0.15,-0.065,0.056,Color(AZURE))

func glow(parent, p, size, color, offset := 0.58):
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE*size
	var light := MeshInstance3D.new()
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://halo.gdshader")
	shader.set_shader_parameter("tint",Color(color))
	shader.set_shader_parameter("front_offset",offset)
	light.material_override = shader
	light.mesh = mesh
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light.set_meta("joint",true)
	parent.add_child(light)
	light.position = p
	return shader

# Rigid outriggers carry the two hulls on a common turntable. Keep
# their shoes flush with the upper face of the double brass rail.
func lanes():
	var band := Metal.new(true)
	turntable(band)
	for side in [-1,1]:
		var r: float = LANE_RADIUS+side*0.11
		band.ring(r-0.032,r+0.032,RAIL_Y,RAIL_HEIGHT,city.BRASS,160)
	for i in 96:
		var angle := TAU*i/96
		if i%12==0:
			band.bar(angle,4.32,LANE_RADIUS-0.14,0.128,RAIL_Y,0.048,city.COPPER)
			band.bar(angle,4.438,LANE_RADIUS-0.20,0.046,RAIL_Y+0.033,0.018,city.BRASS)
			band.bar(angle,LANE_RADIUS-0.078,LANE_RADIUS+0.078,0.128,RAIL_Y,0.048,city.COPPER)
		else:
			band.bar(angle,LANE_RADIUS-0.29,LANE_RADIUS-0.142,0.04,RAIL_Y,0.043,city.EDGE)
	band.attach(sky_lanes,city.metal)
	for i in 2:
		var angle := PI*i
		var vessel = joint(sky_lanes,city.ring_point(angle,LANE_RADIUS))
		vessel.rotation.y = angle
		fleet.append(vessel)
		city.box(vessel,UP*(HULL_BASE-SHOE/2),Vector3(0.62,SHOE,0.34),SLATE)
		lantern_ferry(vessel,i)
		Batch.bake_upright(vessel)
		glow(vessel,UP*0.57,1.32,"ff9f33")

# Different enamels make it easy to follow one carrier through a turn.
# All of the trim rides on the hull and bakes into its existing draw.
func lantern_ferry(vessel, index: int):
	var paint := RED if index==0 else TEAL
	city.drum(vessel,UP*0.11,0.28,0.31,paint,0.42,12).scale.x = 1.9
	city.drum(vessel,UP*0.3,0.43,0.08,GOLD,-1,12).scale.x = 1.9
	city.drum(vessel,UP*0.35,0.397,0.02,SLATE,-1,12).scale.x = 1.9
	# Brass stanchions support an oval handrail just inside the gunwale.
	for j in 12:
		var a := TAU*j/12
		var b := TAU*(j+1)/12
		var u: Vector3 = city.ring_point(a,0.362,0.46)*Vector3(1.9,1,1)
		var v: Vector3 = city.ring_point(b,0.362,0.46)*Vector3(1.9,1,1)
		city.box(vessel,u-UP*0.05,Vector3(0.025,0.12,0.025),GOLD)
		var rail = city.box(vessel,(u+v)/2,Vector3(0.024,0.026,u.distance_to(v)+0.012),"f7c772")
		rail.rotation.y = atan2(v.x-u.x,v.z-u.z)
	city.drum(vessel,UP*0.395,0.235,0.07,GOLD,-1,12)
	city.drum(vessel,UP*0.565,0.186,0.27,LIGHT,-1,8)
	for j in 8:
		var a := TAU*j/8
		var frame = city.box(vessel,city.ring_point(a,0.186,0.565),Vector3(0.032,0.27,0.036),SLATE)
		frame.rotation.y = a
	city.drum(vessel,UP*0.72,0.263,0.04,GOLD,-1,12)
	city.drum(vessel,UP*0.844,0.26,0.208,TEAL if index==0 else RED,0.064,12)
	city.drum(vessel,UP*0.97,0.074,0.044,GOLD,-1,8)
	city.drum(vessel,UP*1.037,0.041,0.09,GOLD,0,8)
	for x in [-0.48,0.48]:
		city.drum(vessel,Vector3(x,0.401,0),0.092,0.082,GOLD,-1,8)
		city.drum(vessel,Vector3(x,0.455,0),0.073,0.026,paint,-1,8)
	city.drum(vessel,Vector3(-0.48,0.83,0),0.035,0.724,GOLD,-1,8)
	city.drum(vessel,Vector3(-0.48,1.21,0),0.052,0.036,GOLD,-1,8)
	city.box(vessel,Vector3(-0.692,1.024,0),Vector3(0.37,0.198,0.038),paint)
	city.box(vessel,Vector3(-0.60,1.024,0),Vector3(0.044,0.204,0.044),GOLD)
