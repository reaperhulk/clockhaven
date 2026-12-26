extends Node3D
## A second chapter built on the underside of the Meridian arbor.
## Equal modules give each chain a 32:16:16:16:16:32 train.
const Library = preload("res://wheel_library.gd")
const N = preload("res://north.gd")
const Tram = preload("res://tram.gd")
const Works = preload("res://works.gd")
const Batch = preload("res://batch.gd")
const Metal = preload("res://metalwork.gd")
const UP = Vector3.UP
var city
var sites := []
var source: Node3D
const Instances = preload("res://bridge_batch.gd")
var batches: Array[Instances.Draw] = []
var station_batches: Array[Instances.Draw] = []
var grouped := false
var route := PackedInt32Array()
var trace_finish := ShaderMaterial.new()
var installed := []
var previous_build := []
var restoration := preload("res://restoration.gd").new()

# Dawn Gate's travelling collar rides the twelve brass ribs. The lift
# consumes a fixed number of hub radians, so travel also fixes its lead.
const LOWER := 1.10
const UPPER := 2.29
var collar: MeshInstance3D

const FACETS := 24
# Flat-on-flat contact made the slide and rail compete for the same
# depth samples. Allow running clearance on every guide face.
const SLIDE_GAP := 0.003

func cast_collar(rail: float, matched := false) -> ArrayMesh:
	var band := Metal.new(true)
	var bore := (rail+SLIDE_GAP)/cos(PI/FACETS)
	var rim := rail+0.205
	var gold: Color = city.BRASS
	band.shell([
		[bore,-0.15,gold],[rim-0.06,-0.15,gold],[rim,-0.10,gold],
		[rim,-0.06,gold],[rim-0.04,-0.045,city.COPPER],
		[rim-0.04,0.045,Color("5be8da") if matched else Color("164359")],[rim,0.06,city.COPPER],
		[rim,0.10,gold],[rim-0.06,0.15,gold],[bore,0.15,gold],
		[bore,-0.15,city.COPPER]],FACETS)
	return band.bake()

func fit_collar(tower: Node3D, rail: float) -> MeshInstance3D:
	var mesh := Library.lookup("part_collar_%d"%roundi((rail+SLIDE_GAP)*1000),cast_collar.bind(rail))
	var ring: MeshInstance3D = city.mount_casting(tower,mesh)
	ring.rotation.y = PI/FACETS
	ring.position.y = LOWER
	return ring

var return_site := -1
var primer := preload("res://primer.gd").new()
var polish := preload("res://burnish.gd").new()
var assist := preload("res://tower_assist.gd").new()
var hoist_cam := preload("res://tower_cam.gd").new()
var cutter := preload("res://crown_mill.gd").new()
var sunline := preload("res://sunline_view.gd").new()
var hours := preload("res://hours_view.gd").new()
var weir := preload("res://weir_view.gd").new()
var road := preload("res://causeway_view.gd").new()
var engraver := preload("res://engraver.gd").new()
var choir := preload("res://belfry.gd").new()
var span := preload("res://confluence.gd").new()
var gallery := preload("res://luminarium.gd").new()
var junction := preload("res://junction.gd").new()
var highlift := preload("res://highlift.gd").new()
var rain := preload("res://aqueduct.gd").new()
var dial := preload("res://sextant.gd").new()
var loom := preload("res://starloom.gd").new()
var opal := preload("res://opal.gd").new()
var foundry := preload("res://emberfall.gd").new()
var ridge := preload("res://rimeworks.gd").new()
var sunpress := preload("res://sunpress.gd").new()
var fjord := preload("res://fjord.gd").new()
var coast := preload("res://saltglass.gd").new()
var organ := preload("res://windglass.gd").new()
var gale := preload("res://gale.gd").new()
var ice := preload("res://frostmere.gd").new()
var atlas := preload("res://orrery.gd").new()
var arcade := preload("res://arcade.gd").new()
var hive := preload("res://apiary.gd").new()
var garden := preload("res://conservatory.gd").new()
var lathe := preload("res://lathe.gd").new()
var bridge := preload("res://viaduct_view.gd").new()
var yard := preload("res://planetary.gd").new()
var mill := preload("res://mill.gd").new()
var selected := 0
var last_force := 0.0
var held := -1
var selector_down := false
var link_dragged := false
var start := Vector2.ZERO
var pointer := Vector2.ZERO
var detail := false
var following := false
var browsing := false
var dormant: Node3D
var before := -1
var hint := ""
var hint_age := 0.0

func wheel(parent, p, teeth: int, color: Color) -> Node3D:
	# Keep the joint visible and measurable even when the casting is
	# submitted by a MultiMesh instead of its own MeshInstance.
	var joint = city.group(parent,p)
	var m := MeshInstance3D.new()
	m.mesh = city.castings(teeth*0.05,teeth,N.FACE,color,true,true)[1]
	m.material_override = city.metal
	joint.add_child(m)
	return joint

const Frozen = preload("res://dormant.gd")
var pending := {}
var loading := false
var loading_castings := false
var missing_cache := false
var skyline: PackedScene

# Only the packed mesh data loads on a worker. Scene nodes, joint
# registration and material sharing stay on the main thread.
func request_skyline():
	if loading or source or missing_cache: return
	if not ResourceLoader.exists(Frozen.CACHE):
		missing_cache = true
		return
	loading = ResourceLoader.load_threaded_request(Frozen.CACHE,"PackedScene")==OK
	if loading and Library.needs_north():
		loading_castings = ResourceLoader.load_threaded_request(Library.NORTH)==OK

func waiting() -> bool:
	if not loading: return false
	if ResourceLoader.load_threaded_get_status(Frozen.CACHE)==ResourceLoader.THREAD_LOAD_IN_PROGRESS: return true
	return loading_castings and ResourceLoader.load_threaded_get_status(Library.NORTH)==ResourceLoader.THREAD_LOAD_IN_PROGRESS

func prepare_step(c):
	if dormant or visible or missing_cache: return
	if not source and not loading:
		request_skyline()
		if missing_cache or loading: return
	if waiting(): return
	if loading: collect_skyline()
	if not source: begin_drive(c)
	elif sites.size()<N.NAMES.size(): advance_site()
	else: build(c)

func collect_skyline():
	if loading_castings:
		Library.receive_north(ResourceLoader.load_threaded_get(Library.NORTH))
		loading_castings = false
	skyline = ResourceLoader.load_threaded_get(Frozen.CACHE)
	loading = false

func _exit_tree():
	if loading: collect_skyline()

func begin_drive(c):
	city = c
	trace_finish.shader = preload("res://route.gdshader")
	source = wheel(self,N.SOURCE,32,c.BRASS)
	var axle := Metal.new(true)
	axle.ring(0,0.2,0.77,1.54,c.COPPER,16)
	axle.ring(0.2,0.36,0.36,0.16,c.BRASS,16,Metal.SHAFT)
	axle.attach(source,c.metal)

# Keep an incomplete site private. A map jump drains the same steps
# synchronously before exposing the northern train to sync().
func advance_site():
	var i := sites.size()
	if pending.is_empty():
		pending = foundation(i)
	elif pending.tram and not pending.tram.root:
		pending.tram.build(city,pending.base,i)
	elif pending.works and not pending.works.root:
		pending.works.build(self,pending.base,i)
	else:
		finish_site(i,pending)
		sites.append(pending)
		previous_build.append(-1.0)
		pending = {}

# A direct jump to the map can interrupt preparation at any point.
func build(c, baking := false):
	if dormant: return
	if loading: collect_skyline()
	if not source: begin_drive(c)
	while sites.size()<N.NAMES.size(): advance_site()
	if not skyline and not baking and ResourceLoader.exists(Frozen.CACHE):
		skyline = load(Frozen.CACHE)
	if skyline:
		dormant = skyline.instantiate()
		skyline = null
		# Keep the frozen and powered bridge geometry in sync.
		if dormant.get_meta("geometry_version",0)!=Frozen.CACHE_VERSION:
			dormant.free()
			dormant = null
	var cached := dormant!=null
	if not cached: dormant = Frozen.new()
	dormant.name = "Skyline"
	add_child(dormant)
	if cached:
		for layer in dormant.get_children(): dormant.groups[str(layer.name)] = layer
	else:
		dormant.build(self)
	if not baking:
		var groups := {}
		for site in sites:
			for joint in site.chain+[site.hub]:
				var part: MeshInstance3D = joint.get_child(0)
				if not groups.has(part.mesh): groups[part.mesh] = []
				groups[part.mesh].append(part)
			Instances.collect(groups,site.slider.get_child(0))
			if site.tram:
				for cart in site.tram.loads:
					Instances.collect(groups,cart.get_child(0))
		batches = Instances.assemble(self,groups)
		# Only rigid castings with visibility controlled by their parents.
		# Leave the traced rails, sliding counterweights and payloads alone.
		var stations := []
		for site in sites:
			stations.append_array([site.bed,site.beacon])
			if site.works: stations.append(site.works.root)
			if site.tram: stations.append(site.tram.driver)
		station_batches.assign(Instances.districts(self,stations))

# Only the wide map sees every installed district. In a close-up,
# preserve the renderer's ability to cull each drive independently.
func submit(wide: bool, stages: Array):
	if batches.is_empty(): return
	if wide!=grouped or (wide and installed!=stages):
		grouped = wide
		installed = stages.duplicate()
		for batch in batches: batch.enable(wide)
		for batch in station_batches: batch.enable(wide)
	if wide:
		for batch in batches: batch.sync()
		for batch in station_batches: batch.sync()


# The four idlers share a viaduct. Each journal sits on a transverse
# pier. The recessed ends of the parapets leave space for passing carts.
const JOURNALS := [2.4,4.0,5.6,7.2]
func viaduct(rail: Node3D, i: int, enamel: String):
	var stone := "203949"
	var ochre := "ad6736"
	var trim := "eca957"
	var mid := N.STEP*0.5
	city.box(rail,Vector3(0,-0.62,mid),Vector3(1.94,0.26,5.28),stone)
	for d in JOURNALS:
		# The Meridian quay lies 0.69 below the northern courts.
		var depth := 2.42 if i==0 and d>mid else 1.73
		city.box(rail,Vector3(0,-(depth+0.75)*0.5,d),Vector3(1.99,depth-0.75,0.34),stone)
		city.drum(rail,Vector3(0,-0.315,d),0.142,0.35,ochre,-1,12)
		city.drum(rail,Vector3(0,-0.42,d),0.35,0.14,"142535",-1,16)
		city.drum(rail,Vector3(0,-0.316,d),0.27,0.068,trim,-1,16)
		city.drum(rail,Vector3(0,-0.125,d),0.093,0.04,trim,-1,12)
		if d==JOURNALS.back() or d==JOURNALS[1]:
			# Extended journal keeps the sliding input pinion captive.
			city.drum(rail,Vector3(0,0.015,d),0.05,0.25,ochre,-1,12)
	for side in [-1,1]:
		var x: float = side
		# A continuous brass way rests on the four caps at y = -0.141.
		city.box(rail,Vector3(x*SLIDER_AXIS,-.113,mid),Vector3(.122,.056,4.90),trim)
		for end in [2.32,7.28]:
			city.box(rail,Vector3(x*SLIDER_AXIS,-.071,end),Vector3(.17,.14,.06),ochre)
		city.box(rail,Vector3(x,-0.567,mid),Vector3(0.18,0.404,5.06),ochre)
		city.box(rail,Vector3(x,-0.359,mid),Vector3(0.235,0.072,5.06),trim)
		city.box(rail,Vector3(x,-0.267,mid),Vector3(0.184,0.112,5.06),enamel)
		for d in JOURNALS:
			city.box(rail,Vector3(x,-0.668,d),Vector3(0.225,0.94,0.204),enamel)
			city.box(rail,Vector3(x,-0.178,d),Vector3(0.254,0.074,0.24),trim)
			city.box(rail,Vector3(x*1.099,-0.842,d),Vector3(0.051,0.48,0.085),trim)
		for j in 3:
			var center: float = JOURNALS[j]+0.8
			for end in [-1,1]:
				var brace = city.box(rail,Vector3(x*0.93,-0.895,center+end*0.415),Vector3(0.109,0.122,0.77),ochre)
				brace.rotation.x = end*0.57

# One casting carries both shoes. The inner edges stay outside the
# 0.90 tooth tips, even as the copper pinion lowers between them.
const SLIDER_AXIS := 1.05
# Recess the stops inside the end posts to clear passing freight.
const SLIDER_START := 7.03
const SLIDER_END := 2.57
func cast_slider(pair: Node3D):
	for side in [-1,1]:
		var x: float = side*SLIDER_AXIS
		city.box(pair,Vector3(x,-.045,0),Vector3(.23,.08,.426),"e7a049")
		city.box(pair,Vector3(x,.018,0),Vector3(.207,.046,.37),"143048")
		for dz in [-.146,.146]:
			city.box(pair,Vector3(x,.063,dz),Vector3(.21,.044,.058),"ffcd72")
		city.drum(pair,Vector3(x,.064,0),.101,.046,"f6b64c",-1,12)
		city.drum(pair,Vector3(x,.116,0),.079,.058,"68ffea",.048,12)

# Both strokes end at zero linear velocity. The relay seats at the
# middle stop and the last stroke locks the train to the new district.
static func shoe_position(i: int, travel: float) -> float:
	var relay := N.relay_angle(i)
	if travel<=relay:
		return lerpf(SLIDER_START,JOURNALS[1],smoothstep(0.,relay,travel))
	return lerpf(JOURNALS[1],SLIDER_END,smoothstep(relay,N.link_work(i),travel))

# During a tower lift the shoes retrace the same clear rails. The
# outboard stop is also the load cam, including on weighted lifts.
static func tower_position(s,i: int) -> float:
	var stop := N.change_at(s,i)
	var travel := 1.-smoothstep(stop,N.work(s,i),s.north_left) if s.north_left>stop else smoothstep(0.,stop,s.north_left)
	return lerpf(SLIDER_END,SLIDER_START,travel)

const ENAMEL = ["227b82","b64420","127485","954827","197f70","8f3956","345693","be6a28","256658","604190"]

func cast_bed(bed: Node3D, tram: bool):
	if tram:
		city.drum(bed,-UP*0.794,0.24,0.804,"18344a",-1,16)
	else:
		city.drum(bed,-UP*0.773,1.83,0.836,"18344a",1.8,16)
	city.drum(bed,-UP*0.35,1.81,0.04,"a46c39",-1,32)
	city.drum(bed,-UP*0.23,0.26,0.26,city.GOLD)

func foundation(i: int) -> Dictionary:
	var base = city.group(self,N.center(i))
	var line := N.center(N.PARENT[i])-N.center(i)
	var unit := line.normalized()
	var tone: String = ENAMEL[i]
	var bed = city.group(base,Vector3.ZERO)
	# Only the shaft bearing is round. The masonry continues into the street.
	var tram: Tram
	if i in Tram.ROUTES:
		tram = Tram.new()
	city.mount_structure(bed,"bed_tram" if tram else "bed_tower",cast_bed.bind(tram!=null))
	var link = city.group(base,Vector3.ZERO)
	var rail = city.group(link,Vector3.ZERO)
	rail.rotation.y = atan2(unit.x,unit.z)
	city.mount_structure(rail,"rail_%d"%i,viaduct.bind(i,tone))
	var slider = city.group(rail,Vector3.BACK*SLIDER_START)
	city.mount_structure(slider,"bridge_shoes",cast_slider)
	var chain := []
	for k in 4:
		var pin := wheel(base,unit*JOURNALS[3-k],16,city.COPPER if k%2==0 else city.BRASS)
		chain.append(pin)
	var hub := wheel(base,Vector3.ZERO,32,city.BRASS)
	var tower = city.group(base,Vector3.ZERO)
	return {"tram":tram,"works":Works.new() if i>0 else null,"phase":0.0,"base":base,
		"bed":bed,"link":link,"rail":rail,"slider":slider,"chain":chain,"hub":hub,"tower":tower}

func cast_shell(i: int, height: float, r: float) -> ArrayMesh:
	var tone: String = ENAMEL[i]
	var sides := 8 if i%2 else 12
	var shell := Metal.new(true)
	var casing := Color("194859") if i%2==0 else Color("70331f")
	var edge := Color("ca8e4d")
	shell.ring(0.24,r,0.54,0.12,edge,sides)
	shell.ring(0.42,r*0.92,0.76,0.34,casing,sides)
	shell.ring(0.24,r+0.05,height-0.61,0.16,edge,sides)
	shell.ring(0.41,r,height-0.47,0.12,Color(tone),sides)
	for j in sides:
		var a := TAU*j/sides
		shell.bar(a,r-0.21,r,0.16,(height+0.24)/2,height-1.58,casing)
		shell.bar(a,r-0.06,r+0.045,0.067,(height+0.24)/2,height-1.58,edge)
	if height>4.0:
		shell.ring(0.72,r+0.034,height*0.62,0.135,edge,sides)
		shell.ring(0.72,r,height*0.62-0.21,0.275,Color(tone),sides)
	return shell.bake()

func cast_spindle(i: int, height: float) -> ArrayMesh:
	var tone: String = ENAMEL[i]
	var drum := Metal.new(true)
	drum.ring(0,0.24,(height-0.28)/2,height-0.28,city.COPPER,16)
	for j in 4:
		drum.ring(0.24,0.35,0.43+j*(height-1.48)/3,0.11,city.BRASS,16,Metal.SHAFT)
	drum.ring(0,1.22,height-0.20,0.16,city.BRASS,32)
	drum.ring(0,1.12,height-0.06,0.12,Color(tone),32)
	return drum.bake()

func finish_site(i: int, site: Dictionary):
	var tower: Node3D = site.tower
	var base: Node3D = site.base
	# A keyed lantern surrounds the moving shaft. An open cage
	# leaves the toothed rim visible and the inspection ports open.
	var height: float = [3.16,2.76,3.78,4.71,4.94,3.55,3.34,2.43,2.46,6.74][i]
	var r := 0.87 if i in [7,8] else (1.22 if i==9 else 1.05)
	city.mount_casting(tower,Library.lookup("part_tower_%d"%i,cast_shell.bind(i,height,r)))
	var weight: MeshInstance3D
	if i==0: collar = fit_collar(tower,r+0.045)
	else:
		weight = fit_collar(tower,r+0.045)
		weight.hide()
	var spindle = city.group(base,Vector3.ZERO)
	city.mount_casting(spindle,Library.lookup("part_spindle_%d"%i,cast_spindle.bind(i,height)))
	var beacon = city.group(base,UP*height)
	city.mount_structure(beacon,"lens_%d"%i,cast_beacon.bind(i))
	var rim: MeshInstance3D = city.mount_casting(beacon,Library.lookup("part_lens_rim",cast_lens_rim))
	rim.rotation.y = PI/RIM_FACETS
	site.rim = rim
	site.merge({"matched":false,"collar_rail":r+0.045,"plain":weight.mesh if weight else null,"weight":weight,"height":height,"spindle":spindle,"beacon":beacon})

# The sleeve slides up the long spokes' guide rails. Align a flat
# with each rail on the 3, 4, 5 and 6 post models.
const RIM_FACETS := 60
const RIM_LOW := .21
const RIM_HIGH := .60
const RIM_RADIUS := 1.60
const RAIL := 1.52

func cast_lens_rim() -> ArrayMesh:
	var ring := Metal.new(true)
	var bore := (RAIL+SLIDE_GAP)/cos(PI/RIM_FACETS)
	var gold: Color = city.BRASS
	ring.shell([
		[bore,-.086,gold],[1.66,-.086,gold],[1.70,-.06,city.COPPER],
		[1.70,-.038,gold],[1.70,.036,Color("157476")],[1.66,.086,gold],
		[bore,.086,gold],[bore,-.086,city.COPPER]],RIM_FACETS)
	for j in 30:
		var a := TAU*j/30
		var index := j%5==0
		ring.bar(a,1.546,1.646,.064 if index else .026,.091,.01,Color("79f4dc") if index else city.INK)
		if index: ring.bar(a,1.695,1.724,.108,0,.084,city.EDGE)
	return ring.bake()

func cast_beacon(beacon: Node3D, i: int):
	var crown := Metal.new(true)
	var rays := 6+2*(i%4)
	crown.ring(0,0.24,0.35,0.7,city.BRASS,12)
	crown.ring(0.89,1.04,0.78,0.18,city.BRASS,36)
	for j in rays:
		crown.bar(j*TAU/rays,0.19,1.38 if j%2 else 1.56,0.13,0.76,0.12,city.EDGE)
		if j%2==0:
			crown.bar(j*TAU/rays,1.41,RAIL,.092,.41,.58,city.COPPER)
			crown.bar(j*TAU/rays,1.39,1.62,.13,.08,.08,city.BRASS)
	# A different instrument at each depth of the tree. Their bases
	# are keyed to the wheel, including the tall final astrolabe.
	var light: String = "54ebed" if i%2==0 else city.LIT
	if i in [2,4,6,8]:
		var size := 0.62+0.049*i
		city.drum(beacon,UP*1.20,0.35,0.78,light,size,8)
		city.drum(beacon,UP*1.63,size+0.035,0.09,city.GOLD,-1,8)
		city.drum(beacon,UP*2.15,size,0.96,light,0.06,8)
		for j in 8:
			var a := TAU*j/8
			var spar = city.box(beacon,city.ring_point(a,(size+0.06)/2,2.15),Vector3(0.05,Vector2(size-0.06,0.96).length(),0.06),city.GOLD)
			spar.rotation = Vector3(-atan2(size-0.06,0.96),a,0)
	elif i in [1,3,5,7]:
		for j in 3:
			crown.ring(0,0.83-j*0.16,0.89+j*0.29,0.14,city.COPPER,12)
			city.drum(beacon,UP*(1.04+j*0.29),0.68-j*0.16,0.16,light,-1,12)
		city.drum(beacon,UP*1.98,0.43,0.56,city.GOLD,0.12,8)
	else:
		city.drum(beacon,UP*1.22,0.22,0.8,city.GOLD,-1,12)
		city.drum(beacon,UP*1.94,0.69,0.7,light,0.48,12)
		city.drum(beacon,UP*2.63,0.48,0.68,city.GOLD,0.03,12)
		for j in (3 if i==9 else 1):
			var hoop := Metal.new()
			var radius := 1.12+0.15*j
			hoop.ring(radius-0.078,radius,0,0.092,city.BRASS if j!=1 else city.COPPER,48)
			var ring := hoop.attach(beacon,city.metal)
			ring.position.y = 1.92
			ring.rotation = Vector3(PI/2,j*PI/3,0)
	crown.attach(beacon,city.metal)

func sync(s):
	dormant.sync(s,city.districts)
	restoration.sync(s,sites)
	source.visible = s.complete(5)
	source.rotation.y = fmod(s.shafts[4],TAU)
	for i in sites.size():
		var site: Dictionary = sites[i]
		var parent: int = N.PARENT[i]
		var build: float = s.north[i]+N.fraction(s,i)
		if build==0 and previous_build[i]==0: continue
		var needs_seating: bool = previous_build[i]<1.
		var was_linking: bool = previous_build[i]>0 and needs_seating
		previous_build[i] = build
		var angle: float = s.shafts[4] if parent<0 else sites[parent].phase
		# Keep the sleeping casting at its baked angle. Remove the
		# parent's whole-tooth offset before applying this branch's own.
		var key := i*3
		angle -= s.north_seats.get(parent*3,0.0)+s.north_seats.get(key,0.0)
		var dir := N.center(i)-N.center(parent)
		var bearing := atan2(dir.x,dir.z)
		site.chain[0].get_child(0).position.y = N.pickup_height(s,i,0)
		var linking: bool = not s.north[i]
		var travel := N.link_travel(s,i) if linking else 0.
		if linking or needs_seating:
			site.slider.position.z = shoe_position(i,travel) if linking else SLIDER_END
			site.slider.get_child(0).set_instance_shader_parameter("gear_finish",smoothstep(0.,.75,travel) if linking else -1.)
		site.chain[2].get_child(0).position.y = N.pin_height(travel-N.relay_angle(i)) if linking else 0.
		if i>0 and not linking:
			site.slider.position.z = tower_position(s,i) if s.north_site==i and s.north[i]==1 and s.north_left>0 else SLIDER_END
		site.link.visible = build>0
		site.bed.visible = build>0
		for k in 5:
			var teeth := 32 if k==4 else 16
			angle = city.mesh_phase(bearing,angle,32 if k==0 else 16,teeth)
			# Until the second copper idler drops, the final three wheels
			# stay at their initial phase, including any tooth offsets.
			if k==2 and linking and travel<N.relay_angle(i):
				angle -= 2*N.direction_at(i)*travel
			var part: Node3D = site.hub if k==4 else site.chain[k]
			if linking or was_linking:
				var tint := smoothstep(0.,1.35,travel-(N.relay_angle(i) if k>=2 else 0.))
				part.get_child(0).set_instance_shader_parameter("gear_finish",tint if linking else -1.)
			part.rotation.y = fmod(angle,TAU)
			part.visible = build>0
		site.phase = angle
		# A sleeve can clamp at any angle. The press and mint mesh
		# directly with the hub, so they can only index by whole teeth.
		var sleeve: float = s.north_seats.get(key+1,0.0)
		var beacon: float = angle+s.north_seats.get(key+2,0.0)
		if site.tram:
			site.tram.sync(beacon,build>2)
			site.tram.sync_load(s)
			if not s.relays.is_empty() or site.tram.sections:
				site.tram.sync_relay(s)
				site.tram.sync_comb(s)
				if s.windows or site.tram.rose_count: site.tram.sync_window(s)
		if site.works:
			site.works.wheel.position.y = N.pickup_height(s,i,1)
			site.works.sync(city,angle+sleeve,build>1)
			site.works.sync_tooling(city,s,i,detail and i==selected and build>2)
			if i==9:
				site.works.sync_quadrants(city,s)
				site.works.sync_cams(city,s)
			var lod := 0 if detail and i==selected else 1
			if site.works.wheel.mesh!=site.works.meshes[lod]: site.works.wheel.mesh = site.works.meshes[lod]
		if i==0: collar.position.y = lerpf(LOWER,UPPER,clampf(build-1,0,1))
		if site.weight:
			# An ordinary collar rises with the tower. A western weight
			# descends to the unloading stop. An eastern one rides up
			# with the tower before the lens picks it up at halfway.
			if site.matched!=N.minted(s,i):
				site.matched = N.minted(s,i)
				site.weight.mesh = cast_collar(site.collar_rail,true) if site.matched else site.plain
			site.weight.visible = build>1
			var rise := clampf(build-1,0,1)
			if N.balanced(s,i):
				rise = 1.-clampf((build-1)/.55 if i%2 else (build-2.5)*2,0,1)
			site.weight.position.y = lerpf(LOWER,site.height-.87,rise)
		site.tower.visible = build>1
		site.spindle.visible = build>1
		site.beacon.visible = build>2
		site.spindle.rotation.y = fmod(angle+sleeve,TAU)
		site.tower.rotation.y = site.spindle.rotation.y
		site.beacon.rotation.y = fmod(beacon,TAU)
		site.rim.position.y = lerpf(RIM_LOW,RIM_HIGH,clampf((build-2)/N.rim_fraction(i),0,1))
	mill.sync(self,s)
	yard.sync(self,s)
	bridge.sync(self,s)
	lathe.sync(self,s)
	garden.sync(self,s)
	hive.sync(self,s)
	arcade.sync(self,s)
	atlas.sync(self,s)
	ice.sync(self,s)
	gale.sync(self,s)
	cutter.sync(self,s)
	organ.sync(self,s)
	coast.sync(self,s)
	fjord.sync(self,s)
	sunpress.sync(self,s)
	ridge.sync(self,s)
	foundry.sync(self,s)
	opal.sync(self,s)
	loom.sync(self,s)
	dial.sync(self,s)
	rain.sync(self,s)
	highlift.sync(self,s)
	junction.sync(self,s)
	gallery.sync(self,s)
	span.sync(self,s)
	choir.sync(self,s)
	engraver.sync(self,s)
	road.sync(self,s)
	weir.sync(self,s)
	hours.sync(self,s)
	sunline.sync(self,s)
	# Active parts need individual materials until restoration finishes.
	submit(browsing and not detail and s.north_left==0,s.north)

func point(game, i: int) -> Vector2:
	return game.sun_point() if i<0 else game.screen_point(N.center(i))

func grip_point(game, i: int) -> Vector2:
	if i<0: return point(game,i)
	var height: float = [0.0,0.0,sites[i].height,sites[i].height+1.14][game.state.north[i]]
	return game.screen_point(N.center(i)+UP*height)

func available(s) -> int:
	if s.north_site>=0: return s.north_site
	if N.ready(s,selected): return selected
	for i in N.NAMES.size():
		if N.ready(s,i): return i
	return 9 if s.north[9]==3 else 0

var reveal_start := 0.0
var wide_lens := Vector2.ZERO

# Size and pitch for the current chapter. Look over the tower at Meridian,
# then leave space for the first link from the sun to Dawn Gate.
func map_lens(s) -> Vector2:
	if on_map(s,5): return Vector2(69.0,1.19)
	if s.complete(5) and not s.north[0]: return Vector2(61.0,0.925)
	return Vector2(56.0,0.705)

# Relative bearing and elevation for each tower lift. Look from the
# opposite bank at the Mint and Foundry to see past the tower roof.
const TOWER_VIEWS := [
	Vector2(0,1.02),Vector2(0,.96),Vector2(PI,1.40),Vector2(PI,1.03),
	Vector2(.15,1.32),Vector2(.05,1.23),Vector2(0,1.30),Vector2(.17,1.12),
	Vector2(.21,1.22),Vector2(.1,1.40)
]

# Project the swept envelopes onto the final camera plane just once
# per flight. Keep the driven table as well as the four grips between
# the header and footer, independent of table diameter and tower height.
func tower_bounds(site: Dictionary, right: Vector3, up: Vector3) -> Rect2:
	var work: Works = site.works
	var offset := work.root.position
	var parts := [[site.chain[0].position,.95],[site.chain[3].position,.95],
		[Vector3.ZERO,1.7],[UP*site.height,1.26],[offset,work.radius+.14]]
	if work.radial:
		parts.append([offset+offset.normalized()*3+UP*4.4,.7])
	var bounds := Rect2()
	for part in parts:
		var v: Vector3 = part[0]
		var center := Vector2(v.dot(right),v.dot(up))
		bounds = bounds.merge(Rect2(center,Vector2.ZERO).grow(part[1]))
	return bounds

# Ease back far enough to see the hub drive its neighboring tool.
# Both ends use the regular cameras so Esc can interrupt at any point.
func follow_tool(t: float, game, origin: Vector3, target: Vector3, start: Vector3, finish: Vector3):
	var arc := 4*t*(1-t)
	if sunline.inside and sunline.close in [-13,-10]:
		# Pull out before crossing a row. The shared spindle stays in
		# frame on short transfers, with zero velocity at both ends.
		var span := origin.distance_to(target)
		var pan := smoothstep(0.,1.,t)
		game.focus = origin.lerp(target,pan)
		game.yaw = lerpf(start.x,finish.x,t)
		game.pitch = lerpf(start.y,finish.y,t)+(.98-(start.y+finish.y)*.5)*arc
		game.zoom = lerpf(start.z,finish.z,t)+clampf(span*.76,6.,68.)*arc
		return
	game.focus = origin.lerp(target,t)
	game.yaw = lerpf(start.x,finish.x,t)
	game.pitch = lerpf(start.y,finish.y,t)+(.24 if selected in N.PRESSES else .49)*arc
	var rise := 4.2
	if sunline.inside and sunline.close==-12:
		rise = clampf(origin.distance_to(target)*.34,6.,50.)
	game.zoom = lerpf(start.z,finish.z,t)+rise*arc

func view_yard(game,overlook: bool):
	selected = 0
	yard.overlook = overlook
	frame(game,true,false,false,false,false,Extension.FLEET)

func view_bridge(game,wide: bool):
	selected = 0
	bridge.wide = wide
	frame(game,true,false,false,false,false,Extension.BRIDGE)

func view_lathe(game,close: bool):
	selected = 0
	lathe.close = close
	frame(game,true,false,false,false,false,Extension.LATHE)

func view_garden(game,side: bool):
	selected = 0
	garden.side = side
	frame(game,true,false,false,false,false,Extension.GARDEN)

func view_rail(game,station := -1,follow := false):
	selected = 0
	sunline.close = station
	sunline.note = ""
	frame(game,true,false,follow,false,false,Extension.RAIL)

func view_hours(game,which := -1):
	selected = 0
	hours.focus = which if which>=0 else mini(game.state.Hours.count(game.state),35)%3
	hours.notice = ""
	hours.prior = game.state.Hours.count(game.state)
	frame(game,true,false,false,false,false,Extension.HOURS)
	game.survey.arrive(game)

func view_weir(game,wide := false):
	selected = 0
	weir.wide = wide
	weir.focus = game.state.Weir.index(game.state)
	weir.notice = ""
	frame(game,true,false,false,false,false,Extension.WEIR)

func view_road(game,wide := false):
	selected = 0
	road.wide = wide
	road.focus = game.state.Road.bay(game.state)
	road.notice = ""
	frame(game,true,false,false,false,false,Extension.ROAD)

func view_engraver(game,wide := false):
	engraver.wide = wide
	selected = 0
	engraver.focus = game.state.Etch.station(game.state)
	frame(game,true,false,false,false,false,Extension.ETCH)

func view_belfry(game,wide := false):
	selected = 0
	choir.wide = wide
	choir.focus = game.state.Peal.row(game.state)
	frame(game,true,false,false,false,false,Extension.CHOIR)

func view_sync(game,wide := false):
	selected = 0
	span.wide = wide
	span.link = mini(24,game.state.Sync.count(game.state)/2)
	frame(game,true,false,false,false,false,Extension.SYNC)

func view_optics(game,wide := false,ahead := false):
	selected = 0
	gallery.wide = wide
	gallery.row = game.state.Optics.row(game.state)
	if ahead and game.state.Optics.can_stage_next(game.state): gallery.row += 1
	frame(game,true,false,false,false,false,Extension.OPTICS)

func view_cross(game):
	selected = 0
	junction.focus = mini(game.state.Ballast.bay(game.state),game.state.Cross.tower(game.state))
	frame(game,true,false,false,false,false,Extension.CROSS)

func view_lift(game,wide := false):
	selected = 0
	highlift.wide = wide
	highlift.focus = game.state.Ballast.bay(game.state)
	frame(game,true,false,false,false,false,Extension.LIFT)

func view_rain(game,wide := false):
	selected = 0
	rain.wide = wide
	game.state.Rain.init(game.state)
	rain.focus = mini(29,game.state.Rain.count(game.state))
	frame(game,true,false,false,false,false,Extension.RAIN)

func view_dial(game,wide := false):
	selected = 0
	dial.wide = wide
	game.state.Dial.init(game.state)
	dial.focus = game.state.Dial.bay(game.state)
	frame(game,true,false,false,false,false,Extension.DIAL)

func view_loom(game,wide := false):
	selected = 0
	loom.wide = wide
	game.state.Weave.init(game.state)
	loom.focus = loom.bay(game.state)
	frame(game,true,false,false,false,false,Extension.LOOM)

func view_opal(game,wide := false):
	selected = 0
	opal.wide = wide
	game.state.Orchard.init(game.state)
	opal.focus = game.state.Orchard.row(game.state)
	frame(game,true,false,false,false,false,Extension.OPAL)

func view_ember(game,wide := false):
	selected = 0
	foundry.wide = wide
	game.state.Ember.init(game.state)
	foundry.focus = foundry.row(game.state)
	frame(game,true,false,false,false,false,Extension.EMBER)

func view_rime(game,side := false):
	selected = 0
	ridge.side = side
	game.state.Rime.init(game.state)
	frame(game,true,false,false,false,false,Extension.RIME)

func view_press(game,side := false):
	sunpress.side = side
	selected = 0
	game.state.Helio.init(game.state)
	frame(game,true,false,false,false,false,Extension.HELIO)

func view_prism(game,close: bool):
	selected = 0
	game.state.Prism.init(game.state)
	fjord.close = close
	frame(game,true,false,false,false,false,Extension.FJORD)

func view_delta(game,wide: bool):
	selected = 0
	game.state.Delta.init(game.state)
	coast.wide = wide
	frame(game,true,false,false,false,false,Extension.COAST)

const RIDGE_LINK := Rect2(912,115,330,83)

func ridge_link(h,destination: String,action: String):
	var r := RIDGE_LINK
	h.panel(r.position.x,r.position.y,r.size.x,r.size.y,h.PANEL,h.GOLD,14)
	h.label(r.position.x,r.position.y+35,destination+"   →",21,h.GOLD,true,r.size.x)
	h.label(r.position.x,r.position.y+62,action,16,h.WHITE,false,r.size.x)

func view_organ(game,side: bool):
	selected = 0
	organ.side = side
	game.state.Organ.init(game.state)
	frame(game,true,false,false,false,false,Extension.ORGAN)

func view_gale(game,wide: bool):
	selected = 0
	gale.wide = wide
	game.state.Wind.init(game.state)
	frame(game,true,false,false,false,false,Extension.GALE)

func view_ice(game,side: bool):
	selected = 0
	ice.side = side
	if not side: ice.yard.wide = false
	frame(game,true,false,false,false,false,Extension.ICE)

func view_atlas(game,side: bool):
	selected = 0
	atlas.side = side
	frame(game,true,false,false,false,false,Extension.ATLAS)

func view_arcade(game,side: bool):
	selected = 0
	arcade.side = side
	frame(game,true,false,false,false,false,Extension.ARCADE)

func view_hive(game,side: bool):
	selected = 0
	hive.side = side
	frame(game,true,false,false,false,false,Extension.HIVE)

enum Extension {NONE,RAIL,HOURS,WEIR,ROAD,ETCH,MILL,FLEET,BRIDGE,LATHE,GARDEN,HIVE,ARCADE,ATLAS,ICE,GALE,ORGAN,CUTTER,COAST,FJORD,HELIO,RIME,EMBER,OPAL,LOOM,DIAL,RAIN,LIFT,CROSS,OPTICS,SYNC,CHOIR}

func frame(game, close: bool, cable := false, to_tool := false, play_clock := false, glass := false, extension := Extension.NONE):
	var east := extension==Extension.MILL
	var fleet := extension==Extension.FLEET
	chart.cancel()
	reveal_start = 0.0
	selector_down = false
	primer.reset()
	polish.reset()
	assist.release()
	fitting = false
	freight_drag = false
	pawl_index = -1
	relay_down = -1
	sign_down = -1
	music.cancel()
	works_ui.cancel()
	following = cable and close
	tuning = following and Rounds.available(game.state) and (play_clock or game.state.movements<8)
	glazing = tuning and glass
	cutter.inside = extension==Extension.CUTTER
	cutter.held = -1
	if dial.batches: dial.ungroup()
	rain.inside = extension==Extension.RAIN
	rain.held = -1
	highlift.inside = extension==Extension.LIFT
	highlift.held = -1
	junction.inside = extension==Extension.CROSS
	junction.held = -1
	sunline.inside = extension==Extension.RAIL
	sunline.held = -1
	hours.inside = extension==Extension.HOURS
	hours.held = -1
	weir.inside = extension==Extension.WEIR
	if weir.inside: weir.listen(game.state)
	weir.held = -1
	road.inside = extension==Extension.ROAD
	road.held = -1
	engraver.inside = extension==Extension.ETCH
	engraver.held = -1
	engraver.exhibit = -1
	choir.inside = extension==Extension.CHOIR
	choir.held = -1
	span.inside = extension==Extension.SYNC
	span.held = -1
	gallery.inside = extension==Extension.OPTICS
	gallery.held = -1
	dial.inside = extension==Extension.DIAL
	dial.held = -1
	loom.inside = extension==Extension.LOOM
	loom.held = -1
	opal.inside = extension==Extension.OPAL
	opal.held = -1
	foundry.inside = extension==Extension.EMBER
	foundry.held = -1
	ridge.inside = extension==Extension.RIME
	ridge.held = -1
	sunpress.inside = extension==Extension.HELIO
	sunpress.held = -1
	fjord.inside = extension==Extension.FJORD
	fjord.held = -1
	coast.inside = extension==Extension.COAST
	coast.held = -1
	if not coast.inside:
		coast.source = -1
		coast.target = -1
	organ.inside = extension==Extension.ORGAN
	organ.held = -1
	gale.inside = extension==Extension.GALE
	gale.held = -1
	ice.inside = extension==Extension.ICE
	ice.held = -1
	ice.path.clear()
	atlas.inside = extension==Extension.ATLAS
	atlas.held = -1
	if not atlas.inside: atlas.mask = 0
	arcade.inside = extension==Extension.ARCADE
	arcade.held = -1
	if not arcade.inside: arcade.clear_recipe()
	hive.inside = extension==Extension.HIVE
	hive.held = -1
	if not hive.inside:
		hive.path.clear()
		hive.editing = -1
	garden.inside = extension==Extension.GARDEN
	garden.held = -1
	lathe.inside = extension==Extension.LATHE
	lathe.held = -1
	if not lathe.inside: lathe.close = false
	if not lathe.close: lathe.inspect = -1
	bridge.inside = extension==Extension.BRIDGE
	bridge.held = -1
	yard.inside = fleet
	if not fleet: yard.overlook = false
	yard.held = -1
	mill.inside = east
	mill.holding = 0
	detail = close
	held = -1
	# Remember the job even if it finishes while the player is working.
	return_site = -1
	if close and not following and selected in range(1,9) and game.state.north[selected]==3:
		return_site = game.state.north_site
	var pos := Vector3(-1,0,-13.65)
	if close:
		pos = N.center(selected)+UP*2.0
		if following: pos = pos.lerp(sites[selected].tram.follower.global_position+UP*1.5,0.5)
		elif not game.state.north[selected]: pos = pos.lerp(N.center(N.PARENT[selected])+UP*2.0,0.5)
		elif selected>0: pos += sites[selected].works.root.position*0.43
	game.stop_flight()
	game.flight = game.create_tween().set_parallel()
	game.flight.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not close: wide_lens = map_lens(game.state)
	var tilt := wide_lens.y
	if close: tilt = 1.31 if not game.state.north[selected] else 0.85
	if following: tilt = 1.07
	var size := 19.0 if close else wide_lens.x
	var yaw := 0.0
	# Sight across the rail to clear the parent beacon. Approach from
	# the nearer side so a north-facing map never swings through 180°.
	if close and game.state.north_site==selected and not game.state.north[selected]:
		var span := N.center(N.PARENT[selected])-N.center(selected)
		pos = N.center(selected)+span*.5
		yaw = wrapf(atan2(span.x,span.z),0,PI)-PI/2
		size = 11.6
		tilt = 1.30
	if close and game.state.north_site==selected and game.state.north[selected]==1:
		# Look across the incoming train so the upstream crown and the
		# sleeping beacon both clear the hand's sweep.
		var line := N.center(N.PARENT[selected])-N.center(selected)
		pos = N.center(selected)+line*0.32+UP*1.1
		var view: Vector2 = TOWER_VIEWS[selected]
		yaw = atan2(-line.z,line.x)+view.x
		tilt = view.y
		size = 11.8
		if selected>0:
			var right := Vector3.RIGHT.rotated(UP,yaw)
			var up := UP.rotated(Vector3.RIGHT,-tilt).rotated(UP,yaw)
			var bounds := tower_bounds(sites[selected],right,up)
			var center := bounds.get_center()
			pos = N.center(selected)+right*center.x+up*center.y
			size = maxf(9.2,maxf(bounds.size.y*800/548,bounds.size.x*800/1150))
	if close and game.state.north_site==selected and game.state.north[selected]==2:
		var site: Dictionary = sites[selected]
		if site.works: yaw = wrapf(site.works.angle+PI/2,-PI,PI)
		# Keep the lens clear of the next beacon and the cable terminal.
		if selected==4: yaw += 0.49
		if selected==6: yaw -= 0.27
		if selected==8: yaw += 0.68
		if selected>=3 and (N.balanced(game.state,selected) or game.state.north_delivery>=0):
			pos = N.center(selected)+UP*(site.height*0.5+0.46)+site.works.root.position*0.28
			tilt = 0.64
			size = maxf(9.4,site.height*1.7+3.2)
		else:
			pos = N.center(selected)+UP*(site.height+.48)
			tilt = .72
			size = 7.8
	# Once all three tasks are done, frame the driven tool. Leave the
	# full approach and the pin in view while work is still possible.
	if close and not following and selected>0 and selected<9 and game.state.north[selected]==3:
		var work: Works = sites[selected].works
		pos = work.root.global_position + UP*1.28
		size = 7.3 if work.stations else 12.0
		tilt = 0.97 if work.radial or selected==2 else 0.83
		# Local sight lines clear the neighboring beacons and cable heads.
		yaw = work.angle + [0.0,1.47,0.31,1.42,0.12,0.1,-0.23,0.0,-0.25][selected]
		if work.slide:
			tilt = 1.05
			size = 10.5
			if work.radial:
				yaw = work.angle-.85
				pos += Vector3.BACK.rotated(UP,work.angle)*1.25
	if close and selected==9 and game.state.north[9]==3:
		pos = sites[9].works.root.global_position+Vector3(1.9,4.4,0)
		size = 15.6
		tilt = .64
	if following and Relay.tier(game.state,selected)==3:
		var terminal: Tram = sites[selected].tram
		pos = terminal.follower.global_position+UP*(terminal.height+1.3)
		tilt = .52
		size = 8.2
		yaw = {3:0.,4:0.,7:-1.36,8:1.36}[selected]
		if tuning:
			size = 8.85 if glazing else 6.25
			tilt = 1.43
			yaw = 0.
			pos = terminal.follower.global_position+UP*(terminal.height+.4)+Vector3.RIGHT*(2.79 if glazing else 1.9)
	if east:
		pos = mill.origin()+Vector3(3.15,1.7,-1.58)
		size = 15.75
		tilt = .84
		yaw = 0.
	if fleet:
		pos = yard.origin()+Vector3(4.95,2.65,0.)
		size = 17.6
		tilt = 1.03
		yaw = 0.
		if yard.overlook:
			pos = yard.origin()+Vector3(-.45,2.86,0.)
			size = 14.35
			tilt = .39
			yaw = 1.1
	if bridge.inside:
		pos = bridge.focus(yard,game.state)
		size = maxf(21.,bridge.end(game.state,game.state.Skyway.spans(game.state).size()).length()*.76+10.) if bridge.wide else 19.
		tilt = .87 if bridge.wide else 1.
		yaw = 0. if bridge.wide else bridge.heading(game.state.Skyway.count(game.state))
	if lathe.inside:
		pos = lathe.origin(self,game.state)+UP*.91+Vector3.RIGHT*(0. if lathe.close else 6.35)
		size = 16.6 if lathe.close else 21.
		tilt = 1.555 if lathe.close else 1.22
		yaw = 0.
	if garden.inside:
		pos = garden.origin(self,game.state)+Vector3(7.2,.65,-5.68)
		size = 23.1
		tilt = 1.04
		yaw = 0.
		if garden.side:
			pos = garden.origin(self,game.state)+Vector3(0.,.85,-6.7)
			size = 18.5
			tilt = .51
			yaw = .46
	if hive.inside:
		pos = hive.origin(self,game.state)+Vector3(9.9,1.6,-12.69)
		size = 27.8
		tilt = 1.29
		yaw = 0.
		if hive.side:
			pos = hive.origin(self,game.state)+Vector3(0.,2.3,-12.85)
			size = 15.7
			tilt = .55
			yaw = -.23
	if arcade.inside:
		pos = hive.origin(self,game.state)+Vector3(1.38,1.6,-20.65)
		size = 21.3
		tilt = 1.22
		yaw = 0.
		if arcade.side:
			pos = hive.origin(self,game.state)+Vector3(-4.8,2.4,-23.4)
			size = 13.75
			tilt = .47
			yaw = -.36
	if atlas.inside:
		pos = hive.origin(self,game.state)+atlas.HUB+Vector3(6.32,4.0,.50)
		size = 21.86
		tilt = 1.475
		yaw = 0.
		if atlas.side:
			pos = hive.origin(self,game.state)+atlas.HUB+Vector3(-.8,3.1,.4)
			size = 14.3
			tilt = .47
			yaw = -.36
	if ice.inside:
		pos = hive.origin(self,game.state)+atlas.HUB+ice.ORIGIN+Vector3(7.8,1.9,-8)
		size = 26.6
		tilt = 1.27
		yaw = 0.
		if ice.side:
			pos = hive.origin(self,game.state)+atlas.HUB+ice.ORIGIN+Vector3(0.,.75,-8)
			size = 21.3
			tilt = .52
			yaw = -.41
			if game.state.Locks.open(game.state) and ice.yard.wide:
				pos += Vector3(0.,1.65,-2.35)
				size = 26.4
			elif game.state.Locks.open(game.state):
				pos += Vector3(0.,2.5,-12.)
				size = 13.9
				tilt = .51
				yaw = -.29
	if gale.inside:
		var row := gale.index(game.state)
		var origin: Vector3 = hive.origin(self,game.state)+atlas.HUB+ice.ORIGIN+gale.ORIGIN
		var mid: Vector3 = gale.shaft(row,game.state.Wind.PLAN[row][0])*.5+gale.shaft(row,0)*.5
		size = 16.8
		pos = origin+mid+Vector3(5.,2.6,0.)
		tilt = 1.13
		yaw = 0.
		gale.watching = game.state.Wind.count(game.state) if game.state.Wind.active(game.state) else -1
		if gale.wide and gale.watching>=0:
			var i := gale.watching
			var n: int = game.state.Wind.PLAN[i][0]
			pos = origin+gale.shaft(i,n)+Vector3(-2.2*gale.side(i),gale.height(i,n-1)+2.,0.)
			size = 14.8
			yaw = .57*gale.side(i)
			tilt = .48
		elif gale.wide:
			pos = origin+Vector3(0.,3.6,-25.)
			size = 43.
			yaw = -.34
			tilt = .37
	if cutter.inside:
		pos = cutter.origin()+Vector3(-.64,.36,1.83)
		size = 13.6
		yaw = -PI/2
		tilt = 1.18
	if sunline.inside:
		pos = sunline.root.global_position+Vector3(27.2,2.,0.)
		size = 45.
		yaw = -.035
		tilt = 1.15
		if sunline.close==-13:
			pos = sunline.root.global_position+sunline.line.focus(sunline,game.state)
			yaw = -.18
			tilt = .95
			size = 22. if sunline.line.tuning<0 and game.state.Line.adjoining(game.state) else 16.
			if sunline.line.bridge.inside:
				pos = sunline.root.global_position+sunline.line.bridge.focus(sunline.line,sunline,game.state)
				size = 19.2
				yaw = -.06
				tilt = .93
				if sunline.line.bridge.freight.banner.inside:
					tilt = .54
					yaw = -.025
			elif sunline.line.wide:
				var at: int = game.state.Line.site(game.state)
				if at+1 in sunline.line.STREETS and game.state.Line.stage(game.state)>=1: at += 1
				var width: float = (sunline.line.takeoff(at)+3)*3.4
				var depth: float = sunline.line.depth(at)
				size = maxf(44.,maxf(depth+19.,(width+24.)*.72))
				yaw = -.16
				tilt = .93
				pos = sunline.root.global_position+sunline.line.start(sunline)+Vector3(width*.5-2.,1.,-depth*.5+1.)
				if sunline.line.parade.inside and sunline.line.parade.watch.inside and sunline.line.parade.watch.chimes.inside:
					var s = game.state
					var i: int = s.fleet.beacons.dial
					pos = sunline.root.global_position+sunline.line.axis(sunline,s.Beacons.hub(s,i),3)+Vector3(2.48,19.94+s.Beacons.LEAD*s.Beacons.turns(s,i),0.)
					yaw = 0.
					tilt = 1.24
					size = 9.2
					if s.Beacons.High.inside(s):
						var a: int = s.Beacons.High.SPANS[s.fleet.beacons.high.at]
						pos = sunline.root.global_position+sunline.line.axis(sunline,s.Beacons.hub(s,a),3)+Vector3(10.2,25.,0.)
						size = 23.8
						tilt = .92
						if s.Beacons.High.Stars.Aurora.inside(s):
							pos = sunline.root.global_position+sunline.line.start(sunline)+Vector3(68.,28.95,-32.8)
							size = 89.
							tilt = 1.45
				elif sunline.line.parade.inside and sunline.line.parade.watch.inside and game.state.Beacons.active(game.state):
					var i: int = game.state.fleet.beacons.jack.id
					var hub: int = game.state.Beacons.hub(game.state,i)
					pos = sunline.root.global_position+sunline.line.axis(sunline,hub,3)+Vector3(-1.4,15.5,0.)
					yaw = -.24
					tilt = .57
					size = 12.5
				elif sunline.line.parade.inside and sunline.line.parade.watch.inside and game.state.Beacons.Signals.active(game.state):
					var s = game.state
					var i: int = s.fleet.beacons.relay.id
					var a := sunline.line.axis(sunline,s.Beacons.hub(s,i),3)
					var b := sunline.line.axis(sunline,s.Beacons.hub(s,i+1),3)
					pos = sunline.root.global_position+a.lerp(b,.5)+Vector3.UP*19.
					yaw = 0.
					tilt = .58
					size = 21.
		if sunline.close==-3:
			pos = sunline.root.global_position+sunline.east.tile(game.state.East.index(game.state),17)
			yaw = -.035
			tilt = 1.16
			size = 23.5
		if sunline.close==-9:
			var station: int = game.state.Score.site(game.state,game.state.Score.count(game.state))
			pos = sunline.root.global_position+sunline.canopy.center(sunline,station)+Vector3(5.69,3.28,0.)
			size = 14.65
			yaw = 0.
			tilt = .43
		if sunline.close==-12:
			var first := sunline.canopy.center(sunline,sunline.duet.a)
			var second := sunline.canopy.center(sunline,sunline.duet.b)
			pos = sunline.root.global_position+(first+second)*.5-Vector3.UP*2.35
			size = 25.1
			yaw = atan2(first.z-second.z,second.x-first.x)
			tilt = .61
		if sunline.close in [-7,-10,-11]:
			pos = sunline.root.global_position+sunline.canopy.center(sunline,0)+Vector3(71.4,0.,-35.7)
			if sunline.close==-10 and game.state.Duet.open(game.state): pos.y += 10.6
			size = 124.
			yaw = 0.
			tilt = 1.1
		if sunline.close==-10 and sunline.wire.post.riding:
			pos = sunline.root.global_position+sunline.wire.post.location(sunline,game.state)+Vector3.UP*.5
			size = 14.8
			yaw = -.39
			tilt = .6
		if sunline.close==-10 and sunline.wire.detail:
			var route: Array = sunline.wire.detail
			var start_roof := sunline.wire.roof(sunline,route[0])
			var end_roof := sunline.wire.roof(sunline,route[1])
			pos = sunline.root.global_position+(start_roof+end_roof)*.5-Vector3.UP*1.65
			size = 20.8
			yaw = atan2(start_roof.z-end_roof.z,end_roof.x-start_roof.x)
			# A line looks the same from either side. Avoid flipping the
			# city around when a queued cable runs the other way.
			yaw += .23
			if absf(angle_difference(game.yaw,yaw))>PI*.5: yaw += PI
			tilt = .55
		if sunline.close==-8:
			pos = sunline.root.global_position+sunline.canopy.center(sunline,sunline.canopy.focus)
			size = 24.
			yaw = .25
			tilt = .74
		if sunline.close==-5:
			pos = sunline.root.global_position+sunline.falls.center(sunline.east,game.state.Falls.site(game.state))+Vector3.UP*1.35
			size = 23.6
			yaw = PI*.5
			tilt = 1.03
		if sunline.close in [-4,-6]:
			var tier: int = game.state.East.index(game.state)/8
			var extent: int = mini(7,game.state.East.index(game.state))*7+6
			pos = sunline.root.global_position+Vector3(extent*1.7,0.,-23.8-11.9*tier)
			size = maxf(45.,maxf(extent*2.52,41.+tier*23.))
			yaw = -.13 if sunline.close==-4 else -.092
			tilt = .78
		if sunline.close==-2:
			pos = sunline.mosaic.center(city)
			yaw = -.34
			tilt = 1.14
			size = 11.6
		if sunline.close>=0:
			pos = sunline.root.global_position+sunline.site(sunline.close)+Vector3.UP*3.5
			yaw = .33
			tilt = .64
			size = 17.
	if hours.inside:
		var clock: Dictionary = hours.clocks[hours.focus]
		yaw = hours.yaw(hours.focus)
		pos = clock.root.to_global(clock.hand.position+Vector3(2.15,.7,0.))
		size = 9.
		tilt = 1.19
	if weir.inside:
		pos = dial.root.global_position+weir.middle(self,weir.focus)+Vector3(4.35,5.35,0.)
		size = 18.4
		yaw = -.08
		tilt = .89
		if weir.wide:
			pos = dial.root.global_position+weir.axis(self,2,0)+Vector3(0.,4.,-18.)
			size = 78.
			yaw = -.32
			tilt = .92
	if road.inside:
		pos = dial.root.global_position+road.origin(self,road.focus)+Vector3(7.4,4.65,0.)
		size = 14.6
		yaw = -.17
		tilt = 1.06
		if road.wide:
			var length := 6.8*(1+road.focus/5)
			pos = dial.root.global_position+engraver.axis(self,2)+Vector3(3.,3.,-length*.5)
			size = 74.+.54*length
			yaw = -.46
			tilt = .82
	if engraver.inside:
		pos = dial.root.global_position+engraver.axis(self,engraver.focus)+Vector3(0.,6.,0.)
		yaw = 0.
		tilt = 1.29
		size = 14.7
		if engraver.wide:
			pos += Vector3(-6.8*engraver.focus,-1.,5.)
			size = 30.+9.*engraver.focus
			tilt = .94
			yaw = -.32
	if choir.inside:
		var origin: Vector3 = dial.root.global_position
		var center := choir.axis(self,choir.focus)
		yaw = 0.
		tilt = 1.22
		size = 11.7
		pos = origin+center+Vector3(3.47,5.8,0.)
		if game.state.Peal.built(game.state)<=choir.focus:
			pos += Vector3(-6.4,-2.12,0.)
		if choir.wide:
			pos = origin+choir.axis(self,2)+Vector3(-12.,2.,0.)
			size = 76.
			yaw = -1.16
			tilt = .86
	if span.inside:
		var origin: Vector3 = dial.root.global_position
		pos = origin+span.origin(self,span.link)+Vector3(0.,2.,-.12)
		size = 11.7
		tilt = 1.27
		yaw = -.13
		if span.wide:
			pos = origin+highlift.center(self,0)+Vector3(16.,4.,-32.)
			size = 81.
			tilt = .80
			yaw = -.94
	if gallery.inside:
		var origin: Vector3 = dial.root.global_position
		pos = origin+gallery.axis(self,gallery.row*6)+Vector3(16.,1.1,-.2)
		size = 26.7
		tilt = 1.355
		yaw = 0.
		if gallery.wide:
			pos = origin+highlift.center(self,0)+Vector3(16.,4.,-32.)
			size = 81.
			tilt = .80
			yaw = -.94
	if junction.inside:
		pos = dial.root.global_position+junction.origin(self,junction.focus)+Vector3(4.38,.87,2.47)
		size = 11.9
		tilt = 1.335
		yaw = 0.
	if highlift.inside:
		var origin: Vector3 = dial.root.global_position
		pos = origin+highlift.center(self,highlift.focus)+Vector3(4.35,5.21,0.)
		size = 15.6
		tilt = .89
		yaw = 0.
		if highlift.wide:
			pos = origin+highlift.center(self,0)+Vector3(11.,3.,-32.)
			size = 79.
			tilt = .80
			yaw = -.94
	if rain.inside:
		var origin: Vector3 = dial.root.global_position
		pos = origin+rain.axis(self,rain.focus)+Vector3(4.92,1.23,0.)
		size = 16.4
		tilt = 1.15
		yaw = 0.
		if rain.wide:
			pos = origin+rain.anchor(self,0)+Vector3(9.2,0.,-32.)
			size = 80.
			tilt = .99
			yaw = -1.38
	if dial.inside:
		var origin: Vector3 = loom.root.global_position
		pos = origin+dial.center(self,dial.focus)+Vector3(2.75,1.7,0.)
		size = 17.6
		tilt = 1.32
		yaw = 0.
		if dial.wide:
			pos = origin+Vector3(54.,2.,-35.)
			size = 76.
			tilt = .98
			yaw = -1.42
	if loom.inside:
		var origin: Vector3 = opal.root.global_position
		pos = origin+Vector3(54.25,4.16,-3.6-loom.focus*12.8)
		size = 29.8
		tilt = 1.09
		yaw = 0.
		if loom.wide:
			pos = origin+Vector3(46.,2.,-35.)
			size = 75.
			yaw = -1.43
			tilt = 1.05
	if opal.inside:
		var origin: Vector3 = foundry.root.global_position
		pos = origin+opal.inlet(opal.focus)+Vector3(17.9,.86,0.)
		size = 26.
		tilt = .96
		yaw = 0.
		if opal.wide:
			pos = origin+Vector3(17.,1.,-35.)
			size = 96.
			yaw = -1.3
			tilt = 1.
	if foundry.inside:
		var origin: Vector3 = hive.origin(self,game.state)+atlas.HUB+ice.ORIGIN+gale.ORIGIN+organ.OFFSET+coast.OFFSET+fjord.offset(self)+sunpress.offset(self)+ridge.OFFSET+foundry.OFFSET
		pos = origin+Vector3(14.35,1.84,-foundry.focus*6.4-1.44)
		size = 21.2
		tilt = .98
		yaw = 0.
		if foundry.wide:
			var span: float = foundry.row(game.state)*6.4
			pos = origin+Vector3(6.,1.,-span*.5)
			size = maxf(43.,span*1.06+17.)
			tilt = .82
			yaw = -1.06
	if ridge.inside:
		var origin: Vector3 = hive.origin(self,game.state)+atlas.HUB+ice.ORIGIN+gale.ORIGIN+organ.OFFSET+coast.OFFSET+fjord.offset(self)+sunpress.offset(self)+ridge.OFFSET
		pos = origin+Vector3(8.6,1.62,0.)
		size = 29.
		tilt = 1.12
		yaw = 0.
		if ridge.side:
			size = 14.5
			tilt = .71
			yaw = -.6
			pos = origin+UP*2.66
	if sunpress.inside:
		var origin: Vector3 = hive.origin(self,game.state)+atlas.HUB+ice.ORIGIN+gale.ORIGIN+organ.OFFSET+coast.OFFSET+fjord.offset(self)+sunpress.offset(self)
		pos = origin+Vector3(4.95,.46,-.27)
		size = 17.
		tilt = 1.19
		yaw = 0.
		if sunpress.side:
			size = 17.8
			tilt = .57
			yaw = -.52
			pos = origin+Vector3(-.83,.45,-.45)
	if fjord.inside:
		var origin: Vector3 = hive.origin(self,game.state)+atlas.HUB+ice.ORIGIN+gale.ORIGIN+organ.OFFSET+coast.OFFSET+fjord.offset(self)
		pos = origin+Vector3(13.1,1.,-20.)
		size = 49.
		tilt = .89
		yaw = 0.
		if fjord.close:
			pos = origin+fjord.bed(self,fjord.focus)+UP
			size = 15.
			tilt = .56
			yaw = -.4
	if coast.inside:
		var origin: Vector3 = hive.origin(self,game.state)+atlas.HUB+ice.ORIGIN+gale.ORIGIN+organ.OFFSET+coast.OFFSET
		pos = origin+Vector3(0.,1.,-19.2)+Vector3.RIGHT.rotated(UP,-.18)*15.
		size = 58.
		tilt = 1.18
		yaw = -.18
		if coast.wide:
			pos = origin+coast.site(coast.focus)+UP*1.32
			size = 19.6
			yaw = -.46
			tilt = .59
			if coast.inspecting(game.state):
				var e: Dictionary = coast.edges[coast.focus]
				pos = origin+e.axis+UP*(e.y+.86)+Vector3.BACK.rotated(UP,e.angle)*.55
				size = 6.2
				yaw = e.angle+PI/2+.15
				tilt = .82
	if organ.inside:
		var origin: Vector3 = hive.origin(self,game.state)+atlas.HUB+ice.ORIGIN+gale.ORIGIN+organ.OFFSET
		size = 22.1
		pos = origin+Vector3(6.4,2.,.15)
		tilt = 1.06
		yaw = 0.
		if organ.side:
			pos = origin+Vector3(0.,2.75,-.83)
			size = 18.85
			yaw = -.33
			tilt = .39
	# Unwrap the start, keeping the destination canonical even when
	# the previous and next bearings straddle the back of the map.
	yaw = wrapf(yaw,-PI,PI)
	game.yaw = yaw+angle_difference(yaw,game.yaw)
	if to_tool:
		var start_view := Vector3(game.yaw,game.pitch,game.zoom)
		var end_view := Vector3(yaw,tilt,size)
		var duration := 1.1+absf(game.yaw-yaw)*.35
		if sunline.inside and sunline.close==-12:
			duration = minf(2.6,duration+game.focus.distance_to(pos)*.005)
		if sunline.inside and sunline.close in [-13,-10]:
			duration = clampf(.74+game.focus.distance_to(pos)*.011,.86,1.7)
		game.flight.tween_method(follow_tool.bind(game,game.focus,pos,start_view,end_view),0.,1.,duration)
		return
	game.flight.tween_property(game,"focus",pos,0.78)
	game.flight.tween_property(game,"pitch",tilt,0.78)
	game.flight.tween_property(game,"yaw",yaw,0.78)
	game.flight.tween_property(game,"zoom",size,0.78)
	if not dormant or dormant.reveal<1.0:
		game.flight.tween_method(reveal_map,dormant.reveal if dormant else 0.0,1.0,0.78)

func reveal_map(amount: float):
	# A streaming flight can already be partway through the easing curve
	# when the skyline appears. Fade over the remaining part of the flight.
	if not dormant:
		reveal_start = amount
	elif reveal_start>0.0 and reveal_start<1.0:
		dormant.set_reveal(clampf(inverse_lerp(reveal_start,1.0,amount),0.0,1.0))
	else:
		dormant.set_reveal(amount)

func open_map(game):
	enter(game,false,true)

func enter(game, close := false, stream := false):
	game.remember_view()
	var initial: float = dormant.reveal if dormant and dormant.is_visible_in_tree() else 0.0
	browsing = true
	quote_age = 0
	governor_age = 0
	game.abort_drag()
	game.ledger = false
	game.inspecting = false
	game.region = 0
	game.yaw = wrapf(game.yaw,-PI,PI)
	before = game.state.north_site
	# The wide flight uses a fixed destination. Start it while the two
	# resources load. Close inspections need the actual workshop joints.
	if stream and not close and not dormant:
		request_skyline()
		if loading or source:
			frame(game,false)
			return
	finish_entry(game,initial,close)
	frame(game,close)

func finish_entry(game, initial: float, close: bool):
	if not dormant: build(game.island)
	dormant.set_reveal(initial)
	dormant.show()
	selected = N.resume_site(game.state) if close else available(game.state)
	if selected<0: selected = available(game.state)
	# Batch membership depends on each joint being visible in the tree.
	show()
	sync(game.state)

const DIES = [preload("res://audio/die0.wav"),preload("res://audio/die1.wav")]

func tick(game, delta: float):
	if pawl_index>=0: track_pawl(game)
	cutter.listen(game)
	if coast.inside:
		var n: int = game.state.Delta.count(game.state)
		if coast.prior>=0 and n>coast.prior:
			coast.station_finished(game)
		coast.prior = n
	else:
		coast.prior = -1
		coast.trained_rank = -1
	if fjord.inside or fjord.prior>=0: fjord.track_light(game,delta)
	if fjord.inside:
		fjord.compare(game.state,delta)
		var n: int = game.state.Prism.count(game.state)
		if fjord.prior>=0 and n>fjord.prior: game.play_sound(game.BELL,-8.)
		fjord.prior = n
	else: fjord.prior = -1
	if sunpress.inside:
		sunpress.compare(game.state,delta)
		var n: int = game.state.Helio.count(game.state)
		if sunpress.prior>=0 and n>sunpress.prior: game.play_sound(game.BELL,-8.)
		sunpress.prior = n
	else: sunpress.prior = -1
	if ice.inside and game.state.Locks.active(game.state):
		var n: int = game.state.fleet.ice.raising.hits
		if ice.yard.heard>=0 and n>ice.yard.heard: game.play_sound(game.LATCH,-13.)
		ice.yard.heard = n
	else: ice.yard.heard = -1
	choir.tick(game,delta)
	hours.chorus.tick(game,delta)
	sunline.tick(game)
	if hours.inside:
		var done: int = game.state.Hours.count(game.state)
		if done==hours.prior+1: game.play_sound(game.BELL,-10.)
		hours.prior = done
		if not game.state.Chorus.ready(game.state) and hours.focus!=mini(done,35)%3: view_hours(game)
	if weir.inside:
		var cue := weir.listen(game.state)
		if cue: game.play_sound(cue,-5. if weir.wide else 0.)
		if not weir.wide and weir.focus!=game.state.Weir.index(game.state): view_weir(game)
	if road.inside and not road.wide and road.focus!=game.state.Road.bay(game.state): view_road(game)
	if engraver.inside and not engraver.wide and engraver.focus!=game.state.Etch.station(game.state): view_engraver(game)
	if span.inside:
		span.preview_pair(game)
		var n: int = game.state.Sync.count(game.state)
		if span.link!=mini(24,n/2) and not span.wide: view_sync(game)
		if span.heard>=0 and n>span.heard: game.play_sound(game.BELL if n%2==0 else game.LATCH,-11.)
		span.heard = n
	else: span.heard = -1
	if gallery.inside:
		var n: int = game.state.Optics.count(game.state)
		var active_row: int = game.state.Optics.row(game.state)
		if gallery.row!=active_row and not (gallery.row==active_row+1 and game.state.Optics.can_stage_next(game.state)):
			view_optics(game,gallery.wide)
		if gallery.heard>=0 and n>gallery.heard: game.play_sound(game.BELL,-11.)
		var trips: int = game.state.fleet.get("optics",{}).get("trips",0)
		if gallery.heard_pads>=0 and trips>gallery.heard_pads and not gallery.wide:
			game.play_sound(game.LATCH,-12.,640.,1.14)
		gallery.heard_pads = trips
		gallery.heard = n
	else:
		gallery.heard = -1
		gallery.heard_pads = -1
	if junction.inside:
		var s = game.state
		var n: int = s.Cross.count(s)
		if junction.focus!=mini(s.Ballast.bay(s),s.Cross.tower(s)): view_cross(game)
		if junction.heard>=0 and n>junction.heard: game.play_sound(game.BELL,-10.)
		junction.heard = n
	else: junction.heard = -1
	if highlift.inside:
		var n: int = game.state.Ballast.count(game.state)
		if highlift.focus!=game.state.Ballast.bay(game.state): view_lift(game,highlift.wide)
		if highlift.heard>=0 and n>highlift.heard: game.play_sound(game.BELL,-9.)
		highlift.heard = n
	else: highlift.heard = -1
	if rain.inside:
		var n: int = game.state.Rain.count(game.state)
		if rain.focus!=mini(29,n): view_rain(game,rain.wide)
		if rain.heard>=0 and n>rain.heard: game.play_sound(game.BELL,-9.)
		if rain.pending_sound>=0 and rain.heard==n and game.state.Rain.sent(game.state,rain.pending_sound/3):
			game.play_sound(rain.SPILL,-8.)
		rain.pending_sound = game.state.Rain.valve(game.state)
		rain.heard = n
	else:
		rain.heard = -1
		rain.pending_sound = -1
	if dial.inside:
		if dial.focus!=game.state.Dial.bay(game.state): view_dial(game,dial.wide)
		var n: int = game.state.Dial.count(game.state)
		if dial.heard>=0 and n>dial.heard: game.play_sound(game.BELL,-9.)
		dial.heard = n
	else: dial.heard = -1
	if loom.inside:
		loom.compare(game.state,delta)
		if loom.focus!=loom.bay(game.state): view_loom(game,loom.wide)
		var n: int = game.state.Weave.count(game.state)
		if loom.heard>=0 and n>loom.heard: game.play_sound(game.BELL,-8.)
		loom.heard = n
	else: loom.heard = -1
	if opal.inside:
		if opal.focus!=game.state.Orchard.row(game.state): view_opal(game,opal.wide)
	opal.listen(game)
	if opal.inside: opal.compare(game.state,delta)
	if foundry.inside:
		foundry.compare(game.state,delta)
		if foundry.focus!=foundry.row(game.state): view_ember(game,foundry.wide)
		if foundry.sounded>=0 and game.state.Ember.count(game.state)>foundry.sounded: game.play_sound(game.BELL,-8.)
		foundry.sounded = game.state.Ember.count(game.state)
	else: foundry.sounded = -1
	if bridge.inside or bridge.task>=0: bridge.compare(game.state,delta)
	if ridge.inside:
		ridge.compare(game,delta)
		var n: int = game.state.Rime.count(game.state)
		if ridge.prior>=0 and n>ridge.prior: game.play_sound(game.BELL,-8.)
		ridge.prior = n
	else: ridge.prior = -1
	organ.listen(game,delta)
	gale.listen(game)
	if gale.inside and gale.wide:
		var live: int = game.state.Wind.count(game.state) if game.state.Wind.active(game.state) else -1
		if live!=gale.watching: view_gale(game,true)
	if not dormant:
		if waiting(): return
		# Spread joint registration across the flight, leaving instantiation
		# and the first sync their own update. Never show a partial train.
		if sites.size()<N.NAMES.size() and game.flight and game.flight.is_running():
			if loading: collect_skyline()
			if not source: begin_drive(game.island)
			var stop := mini(sites.size()+2,N.NAMES.size())
			while sites.size()<stop: advance_site()
			return
		finish_entry(game,0.0,false)
	dormant.focus_lifts(0,delta)
	var s = game.state
	# A lift can finish while the player watches. Wait for any earlier
	# flight or gesture to finish, keeping the saved return pivot intact.
	if not detail and wide_lens!=map_lens(s) and not (game.flight and game.flight.is_running()):
		var dragging := die_source>=0 or held>=0 or assist.held or selector_down or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		if not dragging and not game.controls_open and not game.display.opened:
			frame(game,false)
	if dormant.reveal<1.0 and not (game.flight and game.flight.is_running()):
		dormant.set_reveal(1.0)
	assist.receipt -= delta
	hint_age -= delta
	quote_age -= delta
	governor_age -= delta
	tower_age -= delta
	chart.tick(game,delta)
	trip_refresh -= delta
	trip_time -= delta
	var load := N.force(s,s.north_site) if s.north_left>0 else 0.0
	if last_force>0 and load>0 and load!=last_force:
		game.play_sound(game.HEAVIER if load>last_force else game.LIGHTER)
	last_force = load
	if before>=0 and s.north_site<0:
		game.play_sound(game.FINISH)
		game.save()
		game.record_splits()
		hint = N.NAMES[before]+"   •   "+(N.reward(s,before) if s.north[before]==3 else N.STAGES[s.north[before]-1]+" complete")
		hint_age = 2
		# A lift can finish after the player has moved to another site.
		# Never steal that inspection or release a cart under the pointer.
		var at_lift := detail and selected==before
		var new_tool: bool = before>0 and before<9 and s.north[before]==3
		if not detail or (at_lift and not new_tool): selected = available(s)
		if new_tool:
			var task := "Prime valves" if before in N.PRESSES else "Burnish coins"
			hint = N.NAMES[before]+" lit   •   "+task+" at the gold ring"
			hint_age = 5
		if before in [3,4] and s.north[before]==3:
			hint += "   •   A for governor"
			hint_age = 5
		assist.release()
		if at_lift:
			if new_tool: frame(game,true,false,true)
			else: frame(game,s.north[before]<3)
	before = s.north_site
	var table: Works
	var listening: bool = not s.muted and not game.controls_open and delta>0 and delta<=0.15
	if listening and detail and not following and selected>0 and s.north[selected]==3:
		if N.PLAN[selected][2]=="mint" and not (game.flight and game.flight.is_running()):
			table = sites[selected].works
	var origin := table.rotor_angle if table else 0.0
	if s.fleet: bridge.flight(s,delta)
	sync(s)
	if coast.inside and coast.held==56 and coast.inspecting(s):
		var fraction := coast.stroke(game,pointer)
		if s.Delta.doubled(s): fraction = 1.-fraction
		coast.edges[coast.focus].valve.position.y = lerpf(coast.Pump.OPEN,coast.Pump.CLOSED,fraction)
	garden.sound(game,listening)
	primer.tick(game,delta)
	polish.tick(game,delta)
	if table:
		var face := table.strike_since(origin)
		if face>=0:
			var speed := absf(table.rotor_angle-origin)/delta
			game.play_sound(DIES[face],linear_to_db(clampf(speed/2.0,0.2,1.0)))

# Workshop rings follow the tool, leaving its tower free for the next link.
# Every segment represents one valve or coin station.
const WorkshopRing = preload("res://workshop_ring.gd")
const TOOL_RING := WorkshopRing.RADIUS
var tool_rings := WorkshopRing.new()

func tool_point(game, i: int) -> Vector2:
	# Keep the Mint clear of the projecting Exchange cable terminal.
	return game.screen_point(sites[i].works.root.global_position+UP*(1.65 if i==2 else 1.))

func tool_counts(s, i: int) -> Vector2i:
	if i in N.PRESSES: return Vector2i(N.primed(s,i),N.valves(i))
	return Vector2i(N.finished(s,i),N.PLAN[i][3])

# Drag between the two finished machines. A click still inspects the
# workshop, and none of the drives change before a valid drop.
const Relay = preload("res://relay.gd")
const CamMap = preload("res://cam_map.gd")
var die_source := -1

func die_at(game, p: Vector2) -> int:
	var s = game.state
	if detail or Rounds.available(s) or s.north_site>=0 or not s.primed or s.burnished.is_empty(): return -1
	for press in N.PRESSES:
		if not N.paired(s,press): continue
		for i in [press,press+1]:
			if i%2 and Relay.unlocked(s): continue
			if p.distance_to(tool_point(game,i))<=21: return i
	return -1

func die_partner(source: int) -> int:
	return source+1 if source%2 else source-1

func crown_drop(game) -> bool:
	return pointer.distance_to(tool_point(game,9))<=39

func quadrant_tip(s, press: int) -> Array:
	var progress := N.quadrant_progress(s,press)
	var pair := "%s + %s"%[N.NAMES[press],N.NAMES[press+1]]
	if progress==1.: return [pair+"   •   Crown quadrant fitted","Both tools active   •   +2 N·m and +50% base value per blank"]
	var cutter: int = s.quadrants[press].source
	return [pair+"   •   Crown quadrant   %d%%"%floori(progress*100),
		"%s   •   %d / 6 leaves   •   Visit Crown to speed up fitting"%[N.NAMES[cutter],floori(progress*6)] if s.couplings[4] else "Press 1 to connect the drive"]

func die_tip(game, source: int) -> Array:
	var s = game.state
	var target := die_partner(source)
	var press := mini(source,target)
	if s.quadrants.has(press): return quadrant_tip(s,press)
	if N.can_route(s,source) and s.couplings[4] and (die_source<0 or die_at(game,pointer)!=target):
		var price: int = N.QUADRANT_COST[N.PRESSES.find(press)]
		var action := "Release" if die_source>=0 and crown_drop(game) else "Drag to Crown"
		if s.brass<price: return ["Crown quadrant   •   %dk brass"%(price/1000),"Save more brass to keep both tools   •   Drag to partner to switch"]
		return ["%s → Crown   •   %dk brass   •   %d turns"%[N.NAMES[source],price/1000,N.quadrant_turns(source)],
			action+" to keep both tools   •   Drag to partner to switch"]
	var title := "%s → %s"%[N.NAMES[source],N.NAMES[target]]
	var reward := "Coin dies   •   +50% base value per blank" if source%2 else "Valve seats   •   +2 N·m at motor"
	if source==1: reward = "+50% per blank   •   Weights   2 N·m tower / 4 N·m lens"
	var verb: String = "Drag to "+N.NAMES[target]
	if not s.couplings[4]: return [title,"Press 1 to connect the drive"]
	if s.die_orders.has(press):
		var progress := N.die_progress(s,press)
		if progress<1.:
			var cutter: int = s.die_orders[press].source
			var turns := N.die_turns(cutter)
			return ["%s   •   Cutting %s   %d%%"%[N.NAMES[cutter],"coin dies" if cutter%2 else "valve seats",floori(100*progress)],
				"%.1f of %d turns   •   The workshop can run during another lift"%[turns*progress,turns]]
		if N.tooled(s,target):
			return [title+"   •   Fitted","%s   •   Drag back to switch"%reward]
		verb = "Replace "+("seats" if source%2 else "dies")
	if die_source>=0 and die_at(game,pointer)==target:
		verb = "Release to cut" if not s.die_orders.has(press) else verb+" on release"
	return [title+"   •   %d turns"%N.die_turns(source),reward+"   •   "+verb]

func tooling_line(s, i: int) -> String:
	var press := mini(i,die_partner(i))
	if not N.paired(s,press):
		var count := tool_counts(s,i)
		if count.x<count.y: return ""
		var partner := die_partner(i)
		return "Finish "+N.NAMES[partner]+" to unlock coin dies and valve seats"
	if not s.die_orders.has(press):
		return "Kingdom map   •   Drag between %s and %s to cut dies or valve seats"%[N.NAMES[press],N.NAMES[press+1]]
	var cutter: int = s.die_orders[press].source
	var progress := N.die_progress(s,press)
	if progress<1.:
		return "%s cutting %s   •   %d%%"%[N.NAMES[cutter],"coin dies" if cutter%2 else "valve seats",floori(100*progress)]
	if s.quadrants.has(press): return quadrant_tip(s,press)[0]
	if N.can_route(s,i): return "Drag this gear to the Crown on the map to keep both tools"
	var bonus := "Coin dies   •   +50% base value per blank" if cutter==press else "Valve seats   •   +2 N·m at motor"
	if cutter==1: bonus = "Mint dies   •   +50% and lighter lifts"
	return bonus+"   •   Reverse on map to switch"

func draw_pairs(h, hover: int):
	var game = h.game
	var s = game.state
	if s.north[9]==3 and (N.can_route(s,hover) or not s.quadrants.is_empty()):
		var center := tool_point(game,9)
		if N.can_route(s,hover):
			var p := tool_point(game,hover)
			arrow(h,p.move_toward(center,23),center.move_toward(p,32),h.GOLD,false)
			h.draw_circle(center,29,h.INK)
			h.cog(center,17,h.GOLD)
			if die_source>=0 and crown_drop(game): h.draw_circle(center,36,h.WHITE,false,2,true)
		for j in 4:
			var angle := PI*.5*j-PI*.5+.05
			var done := N.quadrant_progress(s,N.PRESSES[j])
			h.draw_arc(center,26,angle,angle+1.47,16,h.FAINT,4,true)
			if done>0: h.draw_arc(center,26,angle,angle+1.47*done,16,h.MINT,5,true)
	for press in N.PRESSES:
		if not N.paired(s,press): continue
		var progress := N.die_progress(s,press)
		var cutter: int = s.die_orders[press].source if s.die_orders.has(press) else -1
		if not s.quadrants.has(press) and hover in [press,press+1] and cutter!=hover and (cutter<0 or progress==1.):
			var a := tool_point(game,hover)
			var b := tool_point(game,die_partner(hover))
			var tint: Color = h.MINT if hover%2 else h.GOLD
			arrow(h,a.move_toward(b,23),b.move_toward(a,24),tint,false)
			if die_source>=0:
				h.draw_circle(pointer,14,h.INK)
				h.cog(pointer,11,tint)
		for i in [press,press+1]:
			var p := tool_point(game,i)
			var tint: Color = h.GOLD if i%2 else h.MINT
			var active := N.tooled(s,i)
			h.draw_circle(p,16,h.INK,true,-1,true)
			h.draw_circle(p,15,tint if active or hover==i else h.FAINT,false,2,true)
			h.cog(p,10,tint if active or cutter<0 else h.FAINT)
			if active: h.draw_circle(p,18,tint,false,2,true)
			if cutter==i and progress<1.:
				h.draw_arc(p,18,-PI/2,TAU*progress-PI/2,40,h.MINT,4,true)
			if die_source>=0 and i==die_partner(die_source) and not s.quadrants.has(press):
				h.draw_circle(p,21,h.WHITE,false,2,true)

func unfinished_source(s) -> int:
	var live: int = s.north_site
	if not detail or following or selected!=live or live not in range(3,9): return -1
	if N.recovery(s)!=N.Shift.NONE or not s.couplings[4]: return -1
	var source_site: int = N.PARENT[live]
	if s.north[source_site]!=3: return -1
	var count := tool_counts(s,source_site)
	return source_site if count.x<count.y else -1

func draw_source(h, site: int):
	var s = h.game.state
	var count := tool_counts(s,site)
	var reward := "+%.3f N·m per valve"%N.valve_gain(s) if site in N.PRESSES else "+%s brass/turn per blank"%h.amount(N.station_gain(s,site))
	h.panel(28,104,286,62,h.INK,h.EDGE,14,"visit_shop")
	h.draw_mesh(tool_rings.mesh(h,count,true),null,Transform2D(0.,Vector2(60,135)))
	h.label(92,129,"Visit "+N.NAMES[site]+"   •   %d/%d →"%[count.x,count.y],17,h.GOLD,true)
	h.label(92,151,reward,14,h.MINT)

func draw_return(h):
	var s = h.game.state
	var status := "Stage complete"
	var stage: int = s.north[return_site]
	if s.north_site==return_site:
		if s.north_left>0:
			status = "%s   %d%%"%[N.STAGES[stage],floori(100*N.fraction(s,return_site))]
		else:
			var shortfall: int = ceili(N.price(s,return_site)-s.brass)
			status = h.amount(shortfall)+" brass short" if shortfall>0 else "Awaiting freight"
	elif stage==3: status = "Beacon lit"
	elif stage==0: status = "Link available"
	else: status = N.STAGES[stage]+" next"
	h.panel(895,30,156,48,h.PANEL,h.MINT,12,"work_back")
	h.label(895,50,"← "+N.NAMES[return_site],16,h.WHITE,true,156)
	h.label(895,70,status,14,h.MINT,false,156)

func draw_workshops(h, hovered: int):
	var s = h.game.state
	for i in range(1,9):
		if s.north[i]!=3: continue
		var count := tool_counts(s,i)
		if count.x==count.y: continue
		var p := tool_point(h.game,i)
		h.draw_mesh(tool_rings.mesh(h,count,hovered==i),null,Transform2D(0.,p))

# One finished station opens a bridge handle. Freight waits for the
# whole workshop, when its main handle is free.
func workshop_ready(s, bridge := false) -> bool:
	if not detail or following or selected<1 or selected>8 or s.north_site>=0: return false
	if s.north[selected]!=3 or not s.jobs.is_empty() or s.planned_job()>=0: return false
	var count := tool_counts(s,selected)
	if bridge: return count.x>0
	return count.x==count.y

func workshop_shipping(s) -> bool:
	return selected in Tram.ROUTES and not s.freight.has(selected) and workshop_ready(s)

func workshop_links(s) -> PackedInt32Array:
	var exits := PackedInt32Array()
	if selected>4 or not workshop_ready(s,true): return exits
	for i in range(1,N.PARENT.size()):
		if N.PARENT[i]==selected and s.north[i]==0 and N.ready(s,i): exits.append(i)
	return exits

func workshop_pin(game) -> Vector2:
	var work: Works = sites[selected].works
	if selected in N.PRESSES:
		if held>=0 and primer.bridge_tip>=0 and not workshop_ready(game.state):
			return game.screen_point(work.valve_tip(primer.bridge_tip))
		return primer.pin(game,work)
	return game.screen_point(work.root.to_global(UP*Works.LAMP_HEIGHT))

func hub_capacity(s) -> float:
	var gear: float = s.gearing(s.couplings[4])
	return (s.shaft_capacity(s.drive)/gear if gear else 0.)+assist.torque(s)

func workshop_gears(game, dest: int) -> bool:
	return detail and selected in range(1,5) and dest in range(3,9) and N.PARENT[dest]==selected and not game.state.governor

func workshop_socket(game, dest: int, pair: int) -> Rect2:
	var box := workshop_sign(game,dest)
	return Rect2(box.position+Vector2(152*(pair-1),box.size.y+6),Vector2(146,64))

func draw_workshop_gears(h, dest: int, tint: Color):
	var game = h.game
	var cam = game.dawn
	var box := workshop_sign(game,dest)
	var pos: Vector2 = pointer if held>=0 else h.mouse
	var choice: int = cam.socket(game,dest,pos)
	var price := N.price(game.state,dest)
	var terms: String = h.amount(price)+" brass" if game.state.brass>=price else h.amount(ceili(price-game.state.brass))+" short"
	h.panel(box.position.x,box.position.y,298,box.size.y,h.PANEL if box.has_point(pos) else h.INK,tint,14)
	h.label(box.position.x,box.position.y+22,N.NAMES[dest]+"   •   "+terms,18,tint,true,298)
	h.label(box.position.x,box.position.y+44,"Lit in Reduction   •   "+cam.fork_gain[dest],15,h.WHITE,false,298)
	var unlock := "Auto shift down under load"
	if dest==4: unlock = "Auto shift up on light loads"
	if dest in [5,7]: unlock = "Prime valves for more torque"
	if dest in [6,8]: unlock = "Polish blanks for more brass"
	h.label(box.position.x,box.position.y+66,unlock,15,h.MINT,false,298)
	var current = cam.workshop_current[dest]
	var outlook := "Finish current job first"
	if is_finite(current.finish):
		outlook = "Keep gears   •   Lit in "+h.duration_text(current.finish)
	elif current.stalled_stage>=0:
		var stage: String = "Lens" if current.stalled_stage==2 else N.STAGES[current.stalled_stage]
		outlook = "%s stalls   •   %s vs %s N·m"%[stage,String.num(current.stall_capacity,2),String.num(current.stall_load,2)]
	h.label(box.position.x,box.position.y+88,outlook,15,h.WHITE if is_finite(current.finish) else h.CORAL,false,298)
	for pair in [1,2]:
		var q = cam.fork_quotes[Vector2i(dest,pair)]
		var area := workshop_socket(game,dest,pair)
		var x := area.position.x
		var y := area.position.y
		h.panel(x,y,146,64,h.PANEL if pair==choice else h.INK,tint if pair==choice else h.EDGE,14)
		cam.pair_mark(h,Vector2(x+23,y+32),pair,tint)
		h.label(x+46,y+25,"Reduction" if pair==1 else "Timed shift",16,tint,true)
		h.label(x+46,y+47,"Lit "+h.duration_text(q.finish) if is_finite(q.finish) else "Stalled",15,h.WHITE)

func workshop_sign(game, dest: int) -> Rect2:
	# The neighboring plate lies outside the close camera. Project its
	# bearing from the center of the view onto the safe play area.
	var center := Vector2(640,400)
	var ray := center.direction_to(point(game,dest))
	if workshop_gears(game,dest):
		var reach := minf(460./maxf(.001,absf(ray.x)),199./maxf(.001,absf(ray.y)))
		var anchor := (center+ray*reach).round()
		# Keep the lamp and the turning crank clear even at steep bearings.
		anchor.x = 640 + (1 if ray.x>=0 else -1)*maxf(233.,absf(anchor.x-640))
		# During early expansion the drag starts at an outer valve. Keep
		# the sockets away from every valve throughout its full stroke.
		if selected in N.PRESSES and not workshop_ready(game.state):
			anchor.x = 1099 if ray.x>=0 else 181
		return Rect2(anchor-Vector2(149,89),Vector2(298,100))
	var edge := minf(496./maxf(.001,absf(ray.x)),243./maxf(.001,absf(ray.y)))
	return Rect2((center+ray*edge).round()-Vector2(96,31),Vector2(192,62))

func workshop_at(game, exits: PackedInt32Array, p: Vector2) -> int:
	for dest in exits:
		if workshop_sign(game,dest).has_point(p) or game.dawn.socket(game,dest,p): return dest
	return -1

func shipping_sign(game) -> Rect2:
	# Keep the parcel at the edge nearest the cable. Foundry and
	# Exchange can also have an outbound bridge on the same side.
	var anchor := freight_sign(game,selected).get_center()
	var box := Rect2(anchor-Vector2(99,31),Vector2(198,62))
	for dest in workshop_links(game.state):
		var occupied := workshop_sign(game,dest)
		if workshop_gears(game,dest): occupied = occupied.merge(workshop_socket(game,dest,2))
		if occupied.grow(16).intersects(box):
			box.position.y = occupied.end.y+18 if anchor.y<400 else occupied.position.y-80
	return box

func draw_workshop_links(h, exits: PackedInt32Array, focus: int, shipping_box: Rect2, parcel: bool):
	var game = h.game
	var s = game.state
	var pin := workshop_pin(game)
	var radius := 23 if selected in N.PRESSES else 34
	if held>=0:
		var tip := pointer
		if focus>=0 or parcel:
			var box := shipping_box if parcel else workshop_sign(game,focus)
			var pair: int = 0 if parcel else game.dawn.socket(game,focus,pointer)
			if pair: box = workshop_socket(game,focus,pair)
			tip = pin.clamp(box.position,box.end)
		var valid: bool = s.brass>=sites[selected].tram.fare() if parcel else focus>=0
		h.draw_line(pin,tip,h.INK,7,true)
		h.draw_line(pin,tip,h.MINT if valid else h.GOLD,3,true)
	h.draw_circle(pin,radius,h.INK,false,7,true)
	h.draw_circle(pin,radius,h.MINT if held>=0 else h.GOLD,false,3,true)
	if selected in N.PRESSES and not workshop_ready(s):
		h.draw_circle(pin,15,h.INK,true,-1,true)
		h.draw_polyline(PackedVector2Array([pin+Vector2(-8,0),pin+Vector2(-2,6),pin+Vector2(8,-6)]),h.MINT,3,true)
	if not exits.is_empty() and workshop_gears(game,exits[0]): game.dawn.refresh_fork(s,exits)
	for dest in exits:
		var box := workshop_sign(game,dest)
		var tint: Color = h.MINT if focus==dest else h.GOLD
		if workshop_gears(game,dest):
			draw_workshop_gears(h,dest,tint)
			continue
		var x := box.position.x
		var y := box.position.y
		h.panel(x,y,192,62,h.PANEL if focus==dest else h.INK,tint,14)
		h.cog(box.position+Vector2(26,31),14,tint)
		h.label(x+44,y+25,N.NAMES[dest],19,tint,true,140)
		var cost := N.price(s,dest)
		var terms: String = h.amount(cost)+" brass" if s.brass>=cost else h.amount(ceili(cost-s.brass))+" short"
		h.label(x+44,y+48,terms,15,h.WHITE,false,140)

	if shipping_box.has_area():
		var box := shipping_box
		var fare: int = sites[selected].tram.fare()
		var tint: Color = h.MINT if parcel and s.brass>=fare else h.GOLD
		var x := box.position.x
		var y := box.position.y
		h.panel(x,y,198,62,h.PANEL if parcel else h.INK,tint,14)
		draw_parcel(h,box.position+Vector2(24,31),tint)
		h.label(x+41,y+25,"Ship to "+N.NAMES[N.SUPPLIES[selected]],17,tint,true,153)
		var price: String = h.amount(fare)+" brass" if s.brass>=fare else h.amount(ceili(fare-s.brass))+" short"
		h.label(x+41,y+48,price,15,h.WHITE,false,153)

func tool_tip(h, i: int) -> String:
	var s = h.game.state
	var count := tool_counts(s,i)
	var press := i in N.PRESSES
	var work := "%d / %d "%[count.x,count.y]+("valves primed" if press else "stations burnished")
	if count.x==count.y: return work+"   •   Complete until rewind"
	if not s.couplings[4]: return work+"   •   Press 1 to connect the drive"
	if press:
		var gain := N.valve_gain(s)
		return "Inspect press   •   "+work+"   •   +%.3f N·m at hub per valve"%gain
	return "Inspect table   •   "+work+"   •   +%s brass/turn per station"%h.amount(N.station_gain(s,i))

func site_at(game, p: Vector2, radius := 3.3) -> int:
	var best := -1
	var nearest: float = radius*800/game.zoom
	for i in sites.size():
		var a := point(game,i)
		var b: Vector2 = game.screen_point(N.center(i)+UP*(game.state.north[i]*1.6))
		var d: float = p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b) if a!=b else a)
		var hall = sites[i].works
		if hall and (game.state.north[i]>=1 or not game.state.complete(5)):
			d = minf(d,p.distance_to(tool_point(game,i)))
		if d<nearest:
			nearest = d
			best = i
	return best

# The overview is a fixed projection. Keep names in its two margins,
# level with the plate even when the tower extends above that plate.
func site_tag(game, i: int) -> Rect2:
	var p := point(game,i)
	var center := Vector2(204 if i%2 else 1076,p.y)
	if i in [1,2] and gate_source(game.state):
		return Rect2(Vector2(22 if i==1 else 1004,roundf(p.y)-55),Vector2(254,110))
	if i==0:
		center = grip_point(game,i)+Vector2.UP*43
		if game.state.north[i]==2: center.x -= 88
	elif i==9:
		center = p+Vector2(128,-78)
	elif game.state.north[i]==1:
		center.y += 24
	return Rect2((center-Vector2(56,14)).round(),Vector2(112,28))

func gate_source(s) -> bool:
	return s.north_site<0 and s.north[0]==3 and not s.north[1] and not s.north[2]

func tag_at(game, p: Vector2) -> int:
	if detail or not game.state.complete(5): return -1
	if game.state.north[9]==3 and chart.complete(game.state)<4 and site_tag(game,9).has_point(p): return 9
	for i in sites.size():
		if not N.ready(game.state,i) and not (i==0 and gate_source(game.state)): continue
		if site_tag(game,i).has_point(p): return i
	return -1

func draw_tag(h, i: int, color: Color, focus_tag: bool):
	var box := site_tag(h.game,i)
	var p := grip_point(h.game,i) if i==0 or (i==9 and h.game.state.north[9]==3) else point(h.game,i)
	var edge := p.clamp(box.position,box.end)
	var mark := p+p.direction_to(edge)*(15 if i==0 else 36)
	if i>0 and i<9 and h.game.state.north[i]==1:
		mark = p+Vector2(-26 if i%2 else 26,24)
	h.draw_line(edge,mark,h.INK,4,true)
	h.draw_line(edge,mark,color,1.5,true)
	h.draw_circle(mark,5,h.INK,true,-1,true)
	h.draw_circle(mark,3,color,true,-1,true)
	if i in [1,2] and gate_source(h.game.state):
		draw_gate_offer(h,i,box,color,focus_tag)
		if held in [1,2]: h.game.dawn.draw_sockets(h,i,box,color)
		return
	h.panel(box.position.x,box.position.y,112,28,h.INK,color if focus_tag else h.EDGE,10)
	h.label(box.position.x,box.position.y+19,N.NAMES[i],15,color,false,112)

func gate_price(h, s, i: int) -> String:
	var price := N.price(s,i)
	if s.brass>=price: return "Link for "+h.amount(price)+" brass"
	return "Link "+h.amount(price)+"  •  "+h.amount(ceili(price-s.brass))+" short"

func draw_gate_offer(h, i: int, box: Rect2, color: Color, focus: bool):
	var s = h.game.state
	var x := box.position.x
	var y := box.position.y
	var w := box.size.x
	h.panel(x,y,w,box.size.y,h.PANEL if focus else h.INK,color if focus else h.EDGE,15)
	h.label(x,y+25,N.NAMES[i],21,color,true,w)
	h.label(x,y+47,gate_price(h,s,i),15,h.WHITE,false,w)
	h.draw_line(Vector2(x+19,y+56),Vector2(x+w-19,y+56),h.EDGE,1)
	var gain := "Beacon  •  "+N.beacon_gain(s,i)
	var unlock := "Unlocks lens weights" if i==1 else "Unlocks tower weights"
	if held in [1,2]:
		var cam = h.game.dawn
		if cam.socket(h.game,1,pointer) or cam.socket(h.game,2,pointer):
			# Compare the two beacons with the same gearing.
			gain = "Beacon  •  "+cam.fork_gain[i]
		elif N.lift_capacity(s,s.couplings[4])<=N.tower_load(i) and s.reserve<=0 and not s.queued_winds:
			gain = "Tower needs %.1f N·m"%N.tower_load(i)
			unlock = "Drop on a gear below"
	h.label(x,y+77,gain,15,color,false,w)
	h.label(x,y+97,unlock,14,h.FAINT,false,w)

# A projecting terminal cap can overlap the workshop behind it.
# Give that cap priority, then the workshop, then the cable rails.
# Links use the visible name or the plate so a cable never intercepts a drop.
func pick(game, p: Vector2) -> Vector2i:
	var tag := tag_at(game,p)
	if tag>=0: return Vector2i(tag,-1)
	var site := site_at(game,p,2.0)
	var scale_px: float = 800/game.zoom
	for i in Tram.ROUTES:
		if game.state.north[i]!=3: continue
		var line: Tram = sites[i].tram
		var end := line.follower.global_position
		var cap: Vector2 = game.screen_point(end+UP*(line.height+0.4))
		if cap.distance_to(p)<maxf(1.55*scale_px,20.): return Vector2i(-1,i)
		if site>=0: continue
		var a: Vector2 = game.screen_point(line.driver.global_position)
		var b: Vector2 = game.screen_point(end)
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,b,cap))<2*scale_px: return Vector2i(-1,i)
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))<1.25*scale_px: return Vector2i(-1,i)
	if site<0 and not detail:
		for i in sites.size():
			if not game.state.north[i]: continue
			var a: Vector2 = game.screen_point(sites[i].chain[0].global_position)
			var b: Vector2 = game.screen_point(sites[i].chain[3].global_position)
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))<1.1*scale_px:
				return Vector2i(i,-1)
	return Vector2i(site,-1)

# Trace only installed links. The drive tree also determines which
# gears receive motion, so a neighboring branch cannot light by proximity.
func trace(target: int, stages: Array):
	if target>=0 and not stages[target]: target = -1
	if target==(-1 if route.is_empty() else route[-1]): return
	for id in route:
		sites[id].rail.get_child(0).material_override = Batch.painted
	route.clear()
	while target>=0 and stages[target]:
		route.append(target)
		sites[target].rail.get_child(0).material_override = trace_finish
		target = N.PARENT[target]
	route.reverse()

func route_names() -> String:
	var names := PackedStringArray(["Meridian"])
	for i in route: names.append(N.NAMES[i])
	return " → ".join(names)

# The first era's lifts sit south of Northreach. Pick the machinery
# and its caption from the same projection, even in a parallel build.
const LIFT_RADIUS := 43.0

func lift_tag(p: Vector2, region: int) -> Rect2:
	# Keep the shaft and the Dawn Gate preview clear of the label.
	if region==1: return Rect2(p.x-234,p.y-16,186,33)
	if region==2: return Rect2(p.x+48,p.y-16,186,33)
	if region==5: return Rect2(p.x+33,p.y+42,186,33)
	return Rect2(p.x-93,p.y+48,186,33)

# Use the same set of open districts for rendering and picking, including
# the interval before the first pair is fitted and between consecutive lifts.
func on_map(s, region: int) -> bool:
	return s.region_open(region) and not s.complete(region)

func workshop_map(s) -> bool:
	return not s.region_open(1) or (s.complete(1) and not s.region_open(2)) or (s.complete(2) and not s.region_open(3))

func lift_at(game, p: Vector2) -> int:
	var s = game.state
	if detail or s.complete(5): return 0
	for region in range(1,6):
		if not on_map(s,region): continue
		var center: Vector2 = game.screen_point(game.region_point(region))
		if p.distance_to(center)<=LIFT_RADIUS or lift_tag(center,region).has_point(p): return region
	return 0

# The combined load can stop all the lifts, but the torque remaining
# after the other branches are supplied is different at each drum.
func stall_hint(h, region: int, main: bool) -> Array:
	var s = h.game.state
	var plan = s.recovery(0 if main else region)
	var slot: int = s.couplings[region-1]
	var need: float = s.lift_weight(region+3)
	var available: float = s.drum_capacity(region,slot)
	var fmt: String = h.torque_format(available,need)
	var status := "Stalled" if s.speed==0 else "Overloaded"
	var title := "%s   •   %s   •   %s N·m available   •   %s needed" % [
		s.REGIONS[region],status,fmt%available,fmt%need]
	if not need:
		title = "%s   •   %s   •   Shared drive overloaded" % [s.REGIONS[region],status]
	var incoming: String = h.arrival_hint(s,region)
	if incoming: return [title,incoming]
	if plan.main:
		var after: float = s.drum_capacity(region,slot,false)
		var torque: String = h.torque_format(after,need)%after
		var result := "restarts the drive" if plan.restart else "is only the first step"
		return [title,"Click the marked gear or press X   •   %s N·m %s" % [torque,result]]
	var target: int = plan.region
	var action: String = h.stall_warning(s,target)[1]
	return [title,"Select "+s.REGIONS[target]+"   •   "+action]

const SHIFT_RADIUS := 25.0

func can_shift_lifts(s) -> bool:
	if detail: return false
	for id in s.jobs:
		if id>=4 and s.couplings[id-4]: return true
	return false

func selector_tag(p: Vector2) -> Rect2:
	return Rect2(p.x-62,p.y+36,124,33)

func torque_pick(h, p: Vector2) -> bool:
	var s = h.game.state
	if not s.drive or s.complete(5) or not can_shift_lifts(s) or not s.overloaded(): return false
	var center: Vector2 = h.selector_center()
	return p.distance_to(center)<=SHIFT_RADIUS or selector_tag(center).has_point(p)

func draw_selector(h, hover: bool):
	var p: Vector2 = h.selector_center()
	var edge: Color = h.WHITE if hover else h.GOLD
	h.draw_arc(p,SHIFT_RADIUS,0,TAU,48,h.INK,6,true)
	h.draw_arc(p,SHIFT_RADIUS,0,TAU,48,edge,3,true)
	h.draw_line(p+Vector2(0,26),p+Vector2(0,38),edge,2,true)
	var tag := selector_tag(p)
	h.panel(tag.position.x,tag.position.y,tag.size.x,tag.size.y,h.PANEL if hover else h.INK,edge,13)
	h.label(tag.position.x,tag.position.y+22,"Torque  [X]",15,edge,false,tag.size.x)

func branch_offer(s, region: int) -> String:
	var price: int = s.PROJECT_COSTS[region-1][s.projects[region-1]]
	return "%s   •   %s   •   %d brass"%[s.REGIONS[region],s.job_name(region+3),price]

func branch_reward(s, region: int) -> String:
	var before: float = s.base_shaft_capacity()
	var after: float = s.base_shaft_capacity(region)
	var torque := "%.1f → %.1f N·m"%[before,after] if after>before else "%.1f N·m unchanged"%before
	return "+%.1f%% brass per turn   •   Base shaft max %s"%[s.yield_bonus(region),torque]

func compare_branches(h, s):
	h.draw_line(Vector2(640,713),Vector2(640,772),h.EDGE,2)
	for region in [3,4]:
		var x := 32 if region==3 else 650
		h.label(x,733,branch_offer(s,region),20,h.GOLD,true,598)
		h.label(x,762,branch_reward(s,region),16,h.MINT,false,598)

func lift_hint(h, region: int) -> Array:
	var s = h.game.state
	var id := region+3
	var visit: String = "Select "+s.REGIONS[region]
	if s.order==region:
		var left := maxi(0,ceili(s.order_price()-s.brass))
		return ["%s   •   %d brass left to pay" % [s.job_name(id),left],visit+" to inspect the planned lift"]
	if not s.jobs.has(id):
		var cost: int = s.PROJECT_COSTS[region-1][s.projects[region-1]]
		var action := "fit" if s.brass>=cost else "plan"
		var title := "%s   •   %d brass   •   +%.1f%% brass per turn"%[s.job_name(id),cost,s.yield_bonus(region)]
		var tip := visit+" to "+action+" the next gear pair"
		if region==3:
			tip += "   •   Base shaft max %.1f → %.1f N·m"%[s.base_shaft_capacity(),s.base_shaft_capacity(3)]
		return [title,tip]
	if not s.couplings[region-1]:
		return [h.job_status(id)+"   •   Paused",visit+", then fit a gear pair to resume"]
	if s.overloaded(): return stall_hint(h,region,false)
	var running := "%s   •   %s   •   Load %.1f N·m" % [h.job_status(id),h.rpm_text(s.lift_rpm(id)),s.lift_torque(id)]
	return [running,visit+" to inspect the drive"]

func draw_lifts(h, hover: int) -> int:
	var game = h.game
	var s = game.state
	var focus := 0
	var available_region := 0
	for region in range(1,6):
		var id := region+3
		var planned: bool = s.order==region
		if not on_map(s,region): continue
		var p: Vector2 = game.screen_point(game.region_point(region))
		var box := lift_tag(p,region)
		var status: String = h.rpm_text(s.lift_rpm(id)) if s.jobs.has(id) else "Planned"
		var tint: Color = h.GOLD if planned else h.MINT
		if not planned and not s.jobs.has(id):
			if not available_region: available_region = region
			status = "Open"
		elif not planned and not s.couplings[region-1]:
			focus = region
			status = "Paused"
			tint = h.GOLD
		elif not planned and s.overloaded():
			status = "Stalled" if s.speed==0 else "Slowing"
			tint = h.CORAL
		if not focus and (planned or s.jobs.has(id)): focus = region
		var edge: Color = h.WHITE if hover==region else tint
		h.draw_arc(p,LIFT_RADIUS,0,TAU,64,h.INK,6,true)
		h.draw_arc(p,LIFT_RADIUS,0,TAU,64,edge,1.5,true)
		var progress: float = s.progress(id) if s.assembling(id) else 0.0
		if progress>0: h.draw_arc(p,LIFT_RADIUS,-PI/2,TAU*progress-PI/2,64,tint,4,true)
		h.panel(box.position.x,box.position.y,box.size.x,box.size.y,h.PANEL if hover==region else h.INK,edge,13)
		h.label(box.position.x,box.position.y+22,s.REGIONS[region]+"  ·  "+status,15,tint,false,box.size.x)
	if hover: return hover
	if s.overloaded(): return s.recovery(0).region
	return focus if focus else available_region

# The first colored mechanism is also a way back to the working view.
func bench_center(game) -> Vector2:
	return game.screen_point(Vector3(0,0,3))

func bench_tag(center: Vector2, starting: bool) -> Rect2:
	return Rect2(center+Vector2(-82,47 if starting else 92),Vector2(164,34))

# Return to the workshops whenever a new district needs a central upgrade.
func bench_hint(s) -> Array[String]:
	if s.starting():
		var preview := "   •   Select a district to preview it"
		if s.accepts_wind():
			return ["Select the Gearmill bench to wind the drive","Turn the large brass wheel to reach %d brass"%s.cost(0)+preview]
		return ["Select the Gearmill bench to fit the copper gear","Drag the gear from the right post to the gold ring"+preview]
	if s.workshop_order>=0:
		var id: int = s.workshop_order
		var left := maxi(0,ceili(s.cost(id)-s.brass))
		return ["%s planned   •   %d brass left to pay"%[s.job_name(id),left],"Select Workshops to inspect the fitting and help turn the drive"]
	if not s.jobs.is_empty():
		var id: int = s.jobs.keys()[0]
		var status := "%s   •   %.1f rpm   •   %.1f N·m load"%[s.job_name(id),s.lift_rpm(id),s.lift_torque(id)]
		var tip := "Select Workshops to see the assembly"
		if s.overloaded(): tip = "Select Workshops to check the drive load"
		elif s.can_push_roof(id): tip = "Select Workshops and turn the roof wheel faster than the shaft"
		elif s.can_push_gold(id): tip = "Select Workshops and turn the gold wheel counterclockwise to 75%"
		elif s.can_push_carriage(id): tip = "Select Workshops and push the lifting ring along the arrow"
		elif s.accepts_wind(): tip = "Press Space to wind the spring and speed up the lift"
		return [status,tip]
	if s.complete(2):
		return [s.next_goal(),"Workshops   •   Skyport for income or Brassworks for bearings" if not s.bell_supplied() else "Select Workshops and fit the drive gear to the Great Bell"]
	if s.complete(1):
		return [s.next_goal(),"Workshops   •   Gearmill for torque or Brassworks for a local jack" if not s.dock_supplied() else "Select Workshops and build the Skyport"]
	if s.levels[0]==1:
		return [s.next_goal(),"Select Workshops and drag the drive gear to either site"]
	if s.sunwheel_choice():
		var title := "Gearmill 3 or Brassworks 2 opens Sunwheel" if s.levels[1] else "Sunwheel needs the Brassworks and one upgrade"
		return [title,"Select Workshops   •   Gearmill 3 adds torque   •   Brassworks adds brass per turn"]
	return ["Sunwheel needs the Brassworks","Select Workshops and fit the drive gear to the Brassworks"]

func bench_at(game, p: Vector2) -> bool:
	if detail or not workshop_map(game.state): return false
	var center := bench_center(game)
	var delta := (p-center)/Vector2(1,game.view_sine)
	return delta.length()<4.6*800/game.zoom or bench_tag(center,game.state.starting()).has_point(p)

# The Sun and Dawn Gate are only about 60 px apart on the wide map.
# Keep the generous outer hit areas but split their overlap at halfway.
func sun_handle(game, p: Vector2) -> bool:
	var s = game.state
	if s.north_site>=0 or s.north[0] or not s.complete(5): return false
	var sun: Vector2 = game.sun_point()
	var distance := p.distance_to(sun)
	return distance<maxf(41,2.8*800/game.zoom) and distance<p.distance_to(point(game,0))

func inspect_at(game, p: Vector2) -> bool:
	if not detail and game.state.Air.open(game.state) and yard.mark(game).has_point(p):
		view_yard(game,false)
		return true
	if not detail and game.state.Rose.open(game.state) and lathe.MAP.has_point(p):
		view_lathe(game,false)
		return true
	if sunline.inside or hours.inside or weir.inside or road.inside or engraver.inside or yard.inside or bridge.inside or lathe.inside or garden.inside or hive.inside or arcade.inside or atlas.inside or ice.inside or gale.inside or organ.inside or cutter.inside or coast.inside or fjord.inside or sunpress.inside or ridge.inside or foundry.inside or opal.inside or loom.inside or dial.inside or choir.inside or span.inside or gallery.inside or junction.inside or highlift.inside or rain.inside: return false
	if not detail and game.state.Silk.accessible(game.state) and mill.mark(game).has_point(p):
		selected = 0
		frame(game,true,false,false,false,false,Extension.MILL)
		return true
	if mill.inside: return false
	if not detail and sun_handle(game,p):
		selected = 0
		frame(game,true)
		return true
	if bench_at(game,p):
		trace(-1,game.state.north)
		browsing = false
		game.fly_to(0)
		return true
	var region := lift_at(game,p)
	if region:
		trace(-1,game.state.north)
		browsing = false
		game.fly_to(region)
		return true
	var hit := pick(game,p)
	if hit==Vector2i(-1,-1): return false
	selected = maxi(hit.x,hit.y)
	frame(game,true,hit.y>=0)
	return true

func handoff(game, i: int):
	var s = game.state
	assist.release()
	hand_down = false
	hint = N.STAGES[s.north[i]-1]+" complete   •   "+N.STAGES[s.north[i]]+(" engaged" if s.north_left>0 else " waiting for brass")
	hint_age = 2.
	game.play_sound(game.LATCH)
	game.record_splits()
	if browsing and detail and selected==i and not following: frame(game,true)
	elif not browsing: game.hud.notify(hint)
	game.save()

func begin(game, i: int, counterweight := false, shipment := -1):
	var s = game.state
	if N.start(s,i,counterweight,shipment):
		before = i
		hint_age = 0
		selected = i
		game.play_sound(game.SEAT)
		game.save()
		if browsing: frame(game,true)
		else: enter(game,true)
	else:
		hint = "Not enough brass for the counterweight" if counterweight else "Finish the current lift first"
		hint_age = 2

func action(game, id):
	if id in ["city","home"]: chart.cancel()
	fitting = false
	freight_drag = false
	pawl_index = -1
	relay_down = -1
	sign_down = -1
	selector_down = false
	var s = game.state
	assist.release()
	match id:
		"fork_torque":
			if detail or held>=0 or not gate_source(s) or not s.complete(5): return
			update_fork(s)
			if fork_lifts.is_empty(): return
			game.dawn.configure(s,1,game.island.pending_input())
			game.play_sound(game.SHIFT)
			game.save()
		"visit_shop":
			var site := unfinished_source(s)
			if site>=0:
				selected = site
				frame(game,true)
		"work_back":
			if detail and not following and return_site>=0:
				selected = return_site
				frame(game,true)
		"tune_forge","tune_mint":
			var workshop: int = 1 if id=="tune_forge" else 2
			if not detail and s.north[workshop]==3 and s.north_site<0:
				selected = workshop
				frame(game,true)
		"survey": game.act("survey")
		"index":
			if N.ring_complete(s):
				selected = 0
				frame(game,true,false,false,false,false,Extension.CUTTER)
		"city","home":
			trace(-1,s.north)
			browsing = false
			held = -1
			if id=="home": game.act("home")
			else: game.resume_view()
		"wide": frame(game,not detail)
		"reduction","overdrive":
			var slot := 1 if id=="reduction" else 2
			if s.complete(5) and (s.couplings[4]!=slot or s.dawn_return or s.tower_cam or s.lens_cam):
				s.lens_cam = false
				s.tower_cam = false
				s.dawn_return = false
				s.couplings[4] = slot
				game.play_sound(game.SHIFT)
				game.save()
		"auto":
			if s.north[3]!=3 and s.north[4]!=3: return
			if held>=0 and s.north[held]==1: held = -1
			s.tower_cam = false
			s.lens_cam = false
			s.governor = not s.governor
			N.govern(s)
			game.play_sound(game.SHIFT)
			game.save()
		"main":
			if s.complete(5) or can_shift_lifts(s): game.act("shift")
		"spring":
			if not s.starting(): game.act("wind")
		"cancel":
			if s.latched_slot:
				s.latched_slot = 0
				game.play_sound(game.LATCH)
				game.save()
			elif s.north_site>=0 and s.north_left==0:
				var restore: bool = detail and selected==s.north_site and not following
				s.dawn_return = false
				return_site = -1
				s.north_site = -1
				s.north_delivery = -1
				before = -1
				if restore: frame(game,true)
				game.save()

# Both ends of a fork share the same handle. Resolve the destination
# from the pointer on every preview and again on mouse-up.
func link_target(game, grip: int, p: Vector2) -> int:
	var s = game.state
	if grip<0 or s.north[grip] or s.north_site>=0: return -1
	if start.distance_to(p)<18: return -1
	if detail and selected==N.PARENT[grip] and selected>0:
		var exits := workshop_links(s)
		if not exits.is_empty(): return workshop_at(game,exits,p)
	var tag := tag_at(game,p)
	if N.PARENT[grip]==0 and gate_source(s) and not detail:
		for id in [1,2]:
			if game.dawn.socket(game,id,p): return id
	var target := tag if tag>=0 else site_at(game,p)
	if not N.ready(s,target) or s.north[target]: return -1
	if N.PARENT[target]!=N.PARENT[grip]: return -1
	# The two branches may share a handle. Measure progress along the
	# chosen link, not the first one found on press. Margin labels
	# intentionally sit off that axis and are separate drop targets.
	if tag<0:
		var source := grip_point(game,N.PARENT[target])
		var dest := point(game,target)
		if p.distance_to(dest)>=p.distance_to(source): return -1
		if (p-start).dot(source.direction_to(dest))<18: return -1
	return target

var fitting := false
var freight_drag := false
const NEXT_RELAY := Rect2(33,132,249,48)
var relay_down := -1
var pawl_index := -1
var pawl_stage := -1
var caught_at := Vector2.INF

func next_relay(s) -> int:
	if not following or tuning: return -1
	var candidate := -1
	for town in s.relays:
		if town==selected or not pawl_ready(s,town): continue
		if candidate<0 or s.relays[town].finish>s.relays[candidate].finish:
			candidate = town
	return candidate

func follow_relay(game,town: int):
	if town<0 or not pawl_ready(game.state,town): return
	selected = town
	frame(game,true,true)

func pawl_point(game,town: int,index: int) -> Vector2:
	var line: Tram = sites[town].tram
	return game.screen_point(line.pocket(game.state.relays[town].stage,index))

func pawl_ready(s,town: int) -> bool:
	return Relay.waiting(s,town)>0 and not Relay.can_balance(s,town)

# Once the pawl catches, holding the pointer still lets the rotating
# pocket take it along. Pull away to cancel before releasing.
func track_pawl(game):
	var s = game.state
	if pawl_index<0 or not following or not Relay.active(s,selected) or s.relays[selected].stage!=pawl_stage:
		pawl_index = -1
		return
	if pointer.distance_to(caught_at)>28: caught_at = Vector2.INF
	if pointer.distance_to(pawl_point(game,selected,pawl_index))<=28: caught_at = pointer

func guide_pawl(h,base: Vector2) -> String:
	var s = h.game.state
	var i := Relay.seats(s,selected)
	var dst := pawl_point(h.game,selected,i)
	var caught := pawl_index>=0 and caught_at.is_finite()
	freight_mark(h,base,"Pawl %d / 3"%(i+1),h.GOLD,29)
	if pawl_index>=0:
		var tail := dst if caught else pointer
		if base.distance_to(tail)>34: arrow(h,base.move_toward(tail,30),tail,h.MINT,false)
	h.draw_circle(dst,22,Color(h.INK,.62))
	h.ring(dst,22,h.MINT)
	h.ring(dst,9,h.MINT if caught else h.GOLD)
	if caught:
		h.draw_circle(dst,6,h.MINT)
		return "Caught   •   Release to fit   •   Pull away to cancel"
	return "Drag pawl to moving ring   •   %.1f → %.1f N·m"%[Relay.load_at(s,selected),Relay.load_at(s,selected,true)]

var sign_down := -1
const Rounds = preload("res://rounds.gd")
var tuning := false
var glazing := false
var works_ui := preload("res://glassworks.gd").new()
var music := preload("res://music_box.gd").new()
var chart := preload("res://polar_chart.gd").new()

func freight_point(game, i: int, terminal: bool) -> Vector2:
	var line: Tram = sites[i].tram
	if terminal: return game.screen_point(line.follower.global_position+UP*(line.height+.5))
	return game.screen_point(line.driver.global_position)

# A sealed parcel, a moving fill and a receipt share one terminal hit area.
func draw_terminal(h, town: int):
	var s = h.game.state
	var p := freight_point(h.game,town,true)
	var booked: bool = s.freight.has(town)
	var color: Color = h.MINT if booked else h.GOLD
	h.draw_circle(p,18,h.INK,true,-1,true)
	if Rounds.available(s) and s.movements<8:
		var row := Rounds.TOWNS.find(town)
		var fitted := Rounds.mask(s,row)!=0
		h.ring(p,18,h.MINT if fitted else h.GOLD)
		h.label(p.x-17,p.y+6,str(row+1),17,h.WHITE if fitted else h.GOLD,false,34)
		return
	if Relay.open(s,town):
		var stage := Relay.tier(s,town)
		var progress := 0.
		if Relay.active(s,town):
			var order: Dictionary = s.relays[town]
			progress = float(Relay.delivered(s,order))/order.count
			h.draw_arc(p,21,-PI/2,TAU*progress-PI/2,48,h.MINT,4,true)
			if pawl_ready(s,town):
				h.ring(p,28,h.MINT)
				for j in Relay.waiting(s,town):
					h.draw_circle(p+Vector2(10*j-5*(Relay.waiting(s,town)-1),-28),4,h.GOLD)
		h.draw_circle(p,17,h.MINT if stage==3 else h.GOLD,false,2,true)
		h.label(p.x-17,p.y+6,"%d/3"%stage,16,h.WHITE,false,34)
		return
	if s.delivered(town):
		if s.returning(town):
			var back: Dictionary = s.freight[town].back
			var progress := clampf((s.shafts[4]-back.departure)/(back.arrival-back.departure),0,1)
			h.draw_arc(p,20,-PI/2,-PI/2-TAU*maxf(.02,progress),48,h.GOLD,3,true)
		h.ring(p,15,color)
		h.draw_polyline(PackedVector2Array([p+Vector2(-7,0),p+Vector2(-2,5),p+Vector2(8,-6)]),color,3,true)
		return
	if booked:
		h.ring(p,15,h.EDGE)
		var fraction: float = s.freight_progress(town)
		if fraction>0:
			h.draw_arc(p,15,-PI/2,TAU*fraction-PI/2,48,color,3,true)
	else:
		h.ring(p,15,color)
	draw_parcel(h,p,color)

func draw_parcel(h,p: Vector2,color: Color):
	h.draw_rect(Rect2(p-Vector2(7,6),Vector2(14,12)),color,false,2,true)
	h.draw_line(p-Vector2(7,2),p+Vector2(7,-2),color,2,true)
	h.draw_line(p-Vector2(0,6),p+Vector2(0,2),color,2,true)

func receipt(game, shaft: float):
	var s = game.state
	var arrivals := PackedStringArray()
	var refund := 0
	for town in s.freight:
		if s.freight[town].has("back"):
			var trip: Dictionary = s.freight[town].back
			if shaft<trip.arrival-1e-8 and trip.get("paid",false): refund += N.rebate(town)
		if shaft<s.freight[town].arrival and s.delivered(town):
			var target: int = N.SUPPLIES[town]
			var reserved: bool = s.north_delivery==town or (s.north_site==target and N.balanced(s,target))
			arrivals.append(N.NAMES[target]+" weight" if reserved or N.needs_weight(s,target) else N.NAMES[town])
	if arrivals.is_empty() and not refund: return
	var text := "Delivered   •   "+", ".join(arrivals)+"   •   %d / 4"%s.deliveries()
	if refund: text = "Carrier home   •   +%d brass"%refund
	if not browsing:
		game.hud.notify(text)
	elif not following and hint_age<=0:
		hint = text
		hint_age = 2.5
	game.save()

func freight_tag(p: Vector2) -> Rect2:
	return Rect2(p-Vector2(58,95),Vector2(116,32))

func freight_hit(game, i: int, terminal: bool, p: Vector2) -> bool:
	var center := freight_point(game,i,terminal)
	return p.distance_to(center)<46 or freight_tag(center).has_point(p)

func freight_mark(h, p: Vector2, text: String, color: Color, radius := 34.):
	var box := freight_tag(p)
	var stem := box.get_center()
	h.draw_line(stem,p+Vector2.UP*radius,h.INK,5,true)
	h.draw_line(stem,p+Vector2.UP*radius,color,2,true)
	h.ring(p,radius,color)
	h.panel(box.position.x,box.position.y,116,32,h.INK,color,12)
	h.label(box.position.x,box.position.y+22,text,16,color,false,116)

# Keep the moving label legible through both bends. Fade the stationary
# ring before its outer stroke touches the label, leader or cart marker.
const DOCK_RADIUS := 29.
const CART_RADIUS := 16.

func dock_visibility(cart: Vector2, dock: Vector2) -> float:
	var tag := freight_tag(cart)
	var edge := dock.clamp(tag.position,tag.end)
	var stem := Vector2(cart.x,clampf(dock.y,tag.end.y,cart.y))
	var gap := minf(dock.distance_to(edge),dock.distance_to(stem)-2.5)
	gap = minf(gap,dock.distance_to(cart)-CART_RADIUS-2.5)
	return smoothstep(5.,45.,gap-DOCK_RADIUS)

func mark_carrier(h, cart: Vector2, dock: Vector2, cargo: String, color: Color):
	var opacity := dock_visibility(cart,dock)
	if opacity>0: h.ring(dock,DOCK_RADIUS,h.MINT,opacity)
	freight_mark(h,cart,cargo,color,CART_RADIUS)

var trip_time := INF
var trip_refresh := 0.0
var trip_key := []

func delivery_time(s, i: int, back := false) -> float:
	var target: float = s.freight[i].back.arrival if back else s.freight[i].arrival
	var key := [i,target,s.drive,s.couplings[4],s.governor,s.north_site,s.queued_winds,s.reserve>0]
	if trip_refresh<=0 or key!=trip_key:
		trip_key = key
		trip_time = s.freight_seconds(i,back)
		trip_refresh = .25
	return trip_time

# The marker follows the bearing to the cable station or the lift.
# Keep it outside the sweep of the pin and the cart label.
func freight_neighbor(s) -> int:
	if music.showing(self,s): return -1
	if not detail or selected<0 or not s.complete(5): return -1
	if following:
		if s.north[9]==3: return 9
		var dest: int = N.SUPPLIES[selected]
		if s.freight.has(selected) and N.needs_weight(s,dest) and N.ready(s,dest):
			return dest
	elif s.north_site<0 and N.ready(s,selected):
		var source := N.supplier(selected)
		if source>=0 and s.north[source]==3 and N.needs_weight(s,selected):
			if not s.delivered(source) or not s.freight[source].has("back") or s.returning(source):
				return source
	return -1

func freight_sign(game, dest: int) -> Rect2:
	var center := Vector2(640,400)
	var aim := point(game,dest) if following else freight_point(game,dest,true)
	var ray := (aim-center).normalized()
	var edge := minf(496./maxf(.001,absf(ray.x)),243./maxf(.001,absf(ray.y)))
	var anchor := center+ray*edge
	# Reserve a corridor for the cart label above a near-vertical run.
	if following and absf(anchor.y-center.y)>240 and absf(anchor.x-center.x)<285:
		anchor.x = center.x+(-285 if ray.x<0 else 285)
	return Rect2(anchor.round()-Vector2(99,23),Vector2(198,46))

func draw_freight_sign(h, dest: int):
	var box := freight_sign(h.game,dest)
	var s = h.game.state
	var booked: bool = following or s.freight.has(dest)
	var tint: Color = h.MINT if booked else h.GOLD
	var aim := point(h.game,dest) if following else freight_point(h.game,dest,true)
	var direction := box.get_center().direction_to(aim)
	var icon := box.position+Vector2(24,23)
	var title := "Visit " if following else ("Follow " if booked else "Ship from ")
	if fitting:
		title = "Fit at "
		if not box.has_point(pointer): tint = h.GOLD
	if not following and s.delivered(dest) and not s.freight[dest].has("back"): title = "Return via "
	h.panel(box.position.x,box.position.y,198,46,h.INK,tint,14)
	h.ring(icon,14,tint)
	h.draw_colored_polygon(PackedVector2Array([icon+direction*10,icon-direction*6+direction.orthogonal()*6,icon-direction*6-direction.orthogonal()*6]),tint)
	h.label(box.position.x+40,box.position.y+29,title+N.NAMES[dest],16,tint,false,153)

func can_fit_shipment(s, source: int) -> bool:
	if not detail or not following or selected!=source or s.north_site>=0 or not N.SUPPLIES.has(source): return false
	var target: int = N.SUPPLIES[source]
	return N.ready(s,target) and N.supplies_stage(s,source,target) and not s.delivered(source)

func cargo_point(game, i: int) -> Vector2:
	var line: Tram = sites[i].tram
	var load_data: Dictionary = game.state.freight[i]
	var height := .27
	if line.payload and line.payload.visible: height += .265*line.payload.scale.y
	return game.screen_point(line.loads[load_data.cart].global_position+UP*height)

func cargo_hit(game, p: Vector2) -> bool:
	if not can_fit_shipment(game.state,selected): return false
	var cart := cargo_point(game,selected)
	return p.distance_to(cart)<=24 or freight_tag(cart).has_point(p)

func freight_overlay(h, i: int) -> String:
	var game = h.game
	var s = game.state
	var line: Tram = sites[i].tram
	var dock := freight_point(game,i,true)
	var base := freight_point(game,i,false)
	var cargo: String = Tram.CARGO[i]
	var target: int = N.SUPPLIES[i]
	var supply := N.needs_weight(s,target)
	var part: String = N.NAMES[target]+(" tower weight" if target%2 else " lens weight")
	if fitting:
		var cart := dock if s.delivered(i) else cargo_point(game,i)
		var box := freight_sign(game,target)
		var over := box.has_point(pointer)
		var end := cart.clamp(box.position,box.end) if over else pointer
		if cart.distance_to(end)>12: arrow(h,cart,end,h.MINT if over else h.GOLD)
		mark_carrier(h,cart,dock,cargo,h.GOLD)
		var verb: String = "Release to reserve" if over else "Drop on "+N.NAMES[target]
		return "%s   •   %s brass for lift   •   Weight included"%[verb,h.amount(N.price(s,target))]
	if s.delivered(i):
		var visit := supply and N.ready(s,target)
		var bonus := "%d brass"%N.rebate(i)
		if s.returning(i):
			var back: Dictionary = s.freight[i].back
			var pos: Vector2 = game.screen_point(line.loads[back.cart].global_position+UP*.27)
			mark_carrier(h,pos,base,"Empty",h.MINT)
			var fraction: float = (s.shafts[4]-back.departure)/(back.arrival-back.departure)
			var status := "Waiting for cart" if fraction<0 else "%d%% home"%floori(100*fraction)
			var seconds := delivery_time(s,i,true)
			var eta := "%.1f s to base"%maxf(.1,seconds) if is_finite(seconds) else "Cable stopped"
			return "%s   •   %s   •   +%s on arrival"%[status,eta,bonus]
		if not s.freight[i].has("back"):
			var ready := line.rpm(s)>=Tram.RETURN_RPM
			var color: Color = h.MINT if ready else h.GOLD
			freight_mark(h,dock,"Return",color)
			freight_mark(h,base,"Home",color)
			if freight_drag and pointer.distance_to(dock)>10: arrow(h,dock,pointer)
			if ready: return "Drag Return to Home   •   "+bonus+"   •   +0.1× on rewind"
			var keys := "Space to boost" if s.drive else "X for Speed"
			if s.couplings[4]!=2: keys = "2 for Overdrive" if s.drive else "X for Speed, then 2 for Overdrive"
			if s.north_site>=0: keys = "Finish the lift to unload the cable"
			return keys+"   •   Drag Return to Home for "+bonus
		freight_mark(h,dock,"Delivered",h.MINT)
		return "Recovered "+bonus+"   •   +0.3× on rewind"+("   •   Click Visit for the lift" if visit else "")
	if s.freight.has(i):
		var cart := cargo_point(game,i)
		mark_carrier(h,cart,dock,cargo,h.GOLD)
		var progress: float = s.freight_progress(i)
		var status := "Waiting to load" if progress<0 else "%d%% delivered"%floori(progress*100.)
		delivery_time(s,i)
		var eta := "%.1f s to dock"%maxf(.1,trip_time) if is_finite(trip_time) else "Shift to clear stall"
		if can_fit_shipment(s,i):
			return "%s   •   %s   •   Drag %s to Visit to reserve the lift"%[part,eta,cargo]
		return "%s   •   %s   •   %s"%[part if supply else cargo,status,eta]
	freight_mark(h,base,"Load",h.GOLD)
	freight_mark(h,dock,"Deliver",h.MINT)
	if freight_drag and pointer.distance_to(base)>10: arrow(h,base,pointer)
	var price: String = h.amount(line.fare())
	if s.brass<line.fare(): return "%s   •   Need %s more brass"%[cargo,h.amount(line.fare()-s.brass)]
	if supply: return "Drag for %s   •   %s brass   •   Saves %s"%[part,price,h.amount(N.weight_cost(target)-line.fare())]
	return "Drag Load to Deliver   •   %s for %s brass   •   Unlock a star chart"%[cargo,price]

var hand_down := false

func input(game, event):
	var s = game.state
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ENTER,KEY_KP_ENTER:
				if s.Falls.open(s): sunline.falls.view(game)
			KEY_G:
				if s.East.open(s): sunline.east.view(game)
			KEY_COMMA:
				if s.Duet.open(s): sunline.score.view(game,true)
			KEY_PERIOD:
				if s.Duet.open(s): sunline.duet.view(game)
			KEY_3:
				if s.Score.open(s): sunline.score.view(game)
			KEY_4:
				if s.Canopy.open(s): sunline.canopy.view(game)
			KEY_V:
				if sunline.inside and sunline.close==-13:
					sunline.line.toggle(sunline,game)
				elif sunline.inside and sunline.close<=-11: sunline.duet.view(game,sunline.close==-12)
				elif sunline.inside and sunline.close<=-9: sunline.score.view(game,sunline.close==-9)
				elif sunline.inside and sunline.close<=-7: sunline.canopy.view(game,sunline.close==-7)
				elif sunline.inside and sunline.close<=-5: sunline.falls.view(game,sunline.close==-5)
				elif sunline.inside and sunline.close<=-3: sunline.east.view(game,sunline.close==-3)
				elif sunline.inside: sunline.mosaic.toggle_view(sunline,game)
				elif hours.inside and s.Chorus.begin(s):
					game.save()
					view_hours(game,0)
				elif weir.inside: view_weir(game,not weir.wide)
				elif road.inside: view_road(game,not road.wide)
				elif engraver.inside: view_engraver(game,not engraver.wide)
				elif choir.inside: view_belfry(game,not choir.wide)
				elif span.inside: view_sync(game,not span.wide)
				elif gallery.inside: view_optics(game,not gallery.wide)
				elif highlift.inside: view_lift(game,not highlift.wide)
				elif rain.inside: view_rain(game,not rain.wide)
				elif dial.inside: view_dial(game,not dial.wide)
				elif loom.inside: view_loom(game,not loom.wide)
				elif opal.inside: view_opal(game,not opal.wide)
				elif foundry.inside: view_ember(game,not foundry.wide)
				elif ridge.inside: view_rime(game,not ridge.side)
				elif sunpress.inside: view_press(game,not sunpress.side)
				elif fjord.inside: view_prism(game,not fjord.close)
				elif coast.inside: view_delta(game,not coast.wide)
				elif organ.inside: view_organ(game,not organ.side)
				elif gale.inside: view_gale(game,not gale.wide)
				elif ice.inside: view_ice(game,not ice.side)
				elif atlas.inside: view_atlas(game,not atlas.side)
				elif arcade.inside: view_arcade(game,not arcade.side)
				elif hive.inside: view_hive(game,not hive.side)
				elif garden.inside: view_garden(game,not garden.side)
				elif lathe.inside: view_lathe(game,not lathe.close)
				elif bridge.inside: view_bridge(game,not bridge.wide)
				elif yard.inside: view_yard(game,not yard.overlook)
				elif following: follow_relay(game,next_relay(s))
			KEY_T:
				if s.Rail.open(s): view_rail(game)
			KEY_0:
				if s.latched_slot: action(game,"cancel")
				elif s.Hours.open(s): view_hours(game)
			KEY_9: game.act("survey")
			KEY_8:
				if s.Weir.open(s): view_weir(game)
			KEY_7:
				if s.Road.open(s): view_road(game)
			KEY_6:
				if s.Etch.open(s): view_engraver(game)
			KEY_5:
				if s.Peal.open(s): view_belfry(game)
			KEY_C:
				if s.Sync.open(s): view_sync(game)
			KEY_S:
				if s.Optics.open(s): view_optics(game)
			KEY_F:
				if s.Cross.open(s): view_cross(game)
			KEY_B:
				if s.Ballast.open(s): view_lift(game)
			KEY_Z:
				if s.Rain.open(s): view_rain(game)
			KEY_Q:
				if s.Dial.open(s): view_dial(game)
			KEY_W:
				if s.Weave.open(s): view_loom(game)
			KEY_O:
				if s.Orchard.open(s): view_opal(game)
			KEY_E:
				if s.Ember.visitable(s): view_ember(game)
			KEY_N:
				if s.Rime.open(s): view_rime(game)
			KEY_H:
				if s.Helio.open(s): view_press(game)
			KEY_L:
				if s.Prism.open(s): view_prism(game,false)
			KEY_D:
				if s.Delta.open(s): view_delta(game,false)
			KEY_U:
				if s.Organ.open(s): view_organ(game,false)
			KEY_Y:
				if s.Wind.open(s): view_gale(game,false)
			KEY_J:
				if s.Ice.open(s): view_ice(game,false)
			KEY_I: action(game,"index")
			KEY_K: action(game,"city")
			KEY_R: action(game,"home")
			KEY_ESCAPE: action(game,"wide" if detail else "city")
			KEY_SPACE:
				if not s.starting(): game.act("wind")
			KEY_A: action(game,"auto")
			KEY_M: game.act("mute")
			KEY_X:
				if s.complete(5): game.act("shift")
				elif can_shift_lifts(s): action(game,"main")
			KEY_1: action(game,"reduction")
			KEY_2: action(game,"overdrive")
		return
	# Rain Choir slides and freight bookings stay interactive during
	# changeover. Freight projects the dock using the current camera.
	var interactive := sunline.inside and (sunline.close==-9 or (
		sunline.close==-13 and (sunline.line.bridge.freight.inside or sunline.line.bridge.crossing(game))))
	if not dormant or (game.flight and game.flight.is_running() and not interactive):
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed: start = event.position
			else:
				var control = game.hud.target(start)
				if control==game.hud.target(event.position):
					if control=="city": action(game,"city")
					elif control=="wide" and detail and dormant: action(game,"wide")
		return
	if event is InputEventMouseMotion:
		pointer = event.position
		if sunline.inside and sunline.close==-13 and game.state.Beacons.High.Stars.inside(game.state):
			var high = sunline.line.parade.watch.chimes.high
			if game.state.Beacons.High.Stars.Aurora.inside(game.state): high.aurora.drag(high,game,pointer)
			else: high.stars.drag(high,game,pointer)
		if sunline.held==91:
			var loom = sunline.line.bridge.freight.banner
			if loom.song.inside: loom.song.sweep(sunline.line.bridge,sunline.line,sunline,game,pointer)
			elif loom.inside: loom.sweep(pointer)
		if sunline.held==40: sunline.canopy.sweep(sunline,game,pointer)
		if sunline.held==37: sunline.falls.sweep(game,pointer)
		if sunline.held==20: sunline.east.sweep(sunline,game,pointer)
		if sunline.held==10: sunline.mosaic.sweep(sunline,game,pointer)
		if loom.inside and loom.held in range(10,13): loom.catch_yarn(game,pointer)
		if gale.inside and gale.held in range(5): gale.hover_pair(game,pointer)
		if pawl_index>=0: track_pawl(game)
		if (held>=0 or die_source>=0 or cutter.held==12) and start.distance_to(pointer)>=9: link_dragged = true
		if selector_down and start.distance_to(pointer)>=9: selector_down = false
		if assist.held: assist.move(game,pointer)
		mill.draw_thread(game,pointer)
		if choir.held==choir.SWEEP: choir.sweep(game,pointer)
		if engraver.held==24: engraver.trace_stops(game,pointer)
		if yard.inside: yard.trace(game,pointer)
		if dial.inside: dial.trace(game,pointer)
		if organ.inside and organ.held==organ.MOUTHS: organ.sweep(game,pointer)
		bridge.trace(game,pointer)
		lathe.trace(game,pointer)
		hive.trace(game,pointer)
		ice.trace(game,pointer)
		if fjord.inside: fjord.trace(game,pointer)
		if coast.inside: coast.trace_pipe(game,pointer)
		if sunpress.inside: sunpress.move(game,pointer)
		chart.move(game,pointer)
		return
	var zoom_delta := 0.0
	if event is InputEventPanGesture: zoom_delta = event.delta.y
	if event is InputEventMagnifyGesture: zoom_delta = 1.0-event.factor
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP: zoom_delta = -1
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: zoom_delta = 1
	if zoom_delta!=0 and die_source<0 and held<0 and not assist.held and not fitting:
		if zoom_delta<0 and not detail:
			if not inspect_at(game,event.position): action(game,"city")
		elif zoom_delta>0 and detail: frame(game,false)
		return
	if not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_LEFT: return
	pointer = event.position
	if event.pressed:
		hand_down = false
		fitting = false
		start = pointer
		link_dragged = false
		sign_down = -1
		selector_down = torque_pick(game.hud,start)
		held = -1
		if selector_down: return
		if game.hud.hits.has("work_shift") and game.hud.hits.work_shift.has_point(start):
			assist.work_press = assist.work_offer
			return
		for key in game.hud.hits:
			if game.hud.hits[key].has_point(start): return
		if sunline.press(game,start) or hours.press(game,start) or weir.press(game,start) or road.press(game,start) or engraver.press(game,start) or choir.press(game,start) or span.press(game,start) or gallery.press(game,start) or junction.press(game,start) or highlift.press(game,start) or rain.press(game,start) or dial.press(game,start) or loom.press(game,start) or opal.press(game,start) or foundry.press(game,start) or ridge.press(game,start) or sunpress.press(game,start) or fjord.press(game,start) or coast.press(game,start) or cutter.press(game,start) or organ.press(game,start) or gale.press(game,start) or ice.press(game,start) or atlas.press(game,start) or arcade.press(game,start) or hive.press(game,start) or garden.press(game,start) or lathe.press(game,start) or bridge.press(game,start) or yard.press(game,start) or mill.press(game,start): return
		if NEXT_RELAY.has_point(start):
			relay_down = next_relay(s)
			if relay_down>=0: return
		if following and pawl_ready(s,selected) and freight_hit(game,selected,false,start):
			pawl_index = Relay.seats(s,selected)
			pawl_stage = s.relays[selected].stage
			caught_at = Vector2.INF
			return
		if following and not tuning and s.movements==8 and start.distance_to(music.hub(game))<=48:
			frame(game,true,true,false,true)
			return
		if works_ui.press(game,start): return
		if music.press(game,start): return
		die_source = die_at(game,start)
		if die_source>=0: return
		var dest := freight_neighbor(s)
		if dest>=0 and freight_sign(game,dest).has_point(start):
			sign_down = dest
			return
		if cargo_hit(game,start):
			fitting = true
			return
		if primer.press(game,start): return
		if polish.press(game,start): return
		if chart.press(game,start): return
		hand_down = assist.press(game,start)
		if hand_down:
			latch_tick = 0
			return
		if following and detail and s.north[selected]==3:
			var back: bool = s.delivered(selected) and not s.freight[selected].has("back")
			var ballast := Relay.can_balance(s,selected)
			if (back or ballast or not s.freight.has(selected)) and freight_hit(game,selected,back or ballast,start):
				freight_drag = true
				return
		if s.north_site>=0: return
		var exits := workshop_links(s)
		if not exits.is_empty() or workshop_shipping(s):
			if selected in N.PRESSES and not workshop_ready(s):
				primer.bridge_tip = primer.bridge_at(game,start)
				if primer.bridge_tip>=0: held = exits[0]
			elif start.distance_to(workshop_pin(game))<=40:
				held = selected if exits.is_empty() else exits[0]
			return
		if gate_source(s) and tag_at(game,start)==0:
			held = 1
			return
		for i in sites.size():
			if not N.ready(s,i): continue
			if i==0 and not s.north[i] and not sun_handle(game,start): continue
			var anchor := grip_point(game,i if s.north[i] else N.PARENT[i])
			if start.distance_to(anchor)<maxf(41,2.8*800/game.zoom):
				held = i
				return
	else:
		if assist.work_press!=Vector4i.ZERO:
			if start.distance_to(pointer)<9 and game.hud.hits.has("work_shift") and game.hud.hits.work_shift.has_point(pointer):
				assist.finish_work_shift(game)
			else: assist.work_press = Vector4i.ZERO
			return
		if relay_down>=0:
			var next := relay_down
			relay_down = -1
			if NEXT_RELAY.has_point(pointer): follow_relay(game,next)
			return
		if pawl_index>=0:
			track_pawl(game)
			if pawl_index>=0 and caught_at.is_finite() and Relay.fit(s,selected,pawl_index):
				game.play_sound(game.LATCH,-4.)
				game.save()
			pawl_index = -1
			return
		if sunline.held>=0:
			sunline.release(game,pointer)
			return
		if hours.held>=0:
			hours.release(game,pointer)
			return
		if weir.held>=0:
			weir.release(game,pointer)
			return
		if road.held>=0:
			road.release(game,pointer)
			return
		if engraver.held>=0:
			engraver.release(game,pointer)
			return
		if choir.held>=0:
			choir.release(game,pointer)
			return
		if span.held>=0:
			span.release(game,pointer)
			return
		if gallery.held>=0:
			gallery.release(game,pointer)
			return
		if junction.held>=0:
			junction.release(game,pointer)
			return
		if highlift.held>=0:
			highlift.release(game,pointer)
			return
		if rain.held>=0:
			rain.release(game,pointer)
			return
		if dial.held>=0:
			dial.release(game,pointer)
			return
		if loom.held>=0:
			loom.release(game,pointer)
			return
		if opal.held>=0:
			opal.release(game,pointer)
			return
		if foundry.held>=0:
			foundry.release(game,pointer)
			return
		if ridge.held>=0:
			ridge.release(game,pointer)
			return
		if sunpress.held>=0:
			sunpress.release(game,pointer)
			return
		if fjord.held>=0:
			fjord.release(game,pointer)
			return
		if coast.held>=0:
			coast.release(game,pointer)
			return
		if cutter.held>=0:
			cutter.release(game,pointer)
			return
		if organ.held>=0:
			organ.release(game,pointer)
			return
		if gale.held>=0:
			gale.release(game,pointer)
			return
		if ice.held>=0:
			ice.release(game,pointer)
			return
		if atlas.held>=0:
			atlas.release(game,pointer)
			return
		if arcade.held>=0:
			arcade.release(game,pointer)
			return
		if hive.held>=0:
			hive.release(game,pointer)
			return
		if garden.held>=0:
			garden.release(game,pointer)
			return
		if lathe.held>=0:
			lathe.release(game,pointer)
			return
		if bridge.held>=0:
			bridge.release(game,pointer)
			return
		if yard.held>=0:
			yard.release(game,pointer)
			return
		if mill.holding:
			mill.release(game,pointer)
			return
		if works_ui.weight>=0 or works_ui.page>=0 or works_ui.pressed>=0:
			works_ui.release(game,pointer)
			return
		if music.dragging or music.pressed>=0:
			music.release(game,pointer)
			return
		if die_source>=0:
			var source := die_source
			die_source = -1
			if link_dragged and start.distance_to(pointer)<9: return
			if start.distance_to(pointer)<9:
				selected = source
				frame(game,true)
			elif N.ring_complete(s):
				if CamMap.route(game,source,pointer):
					hint_age = 0
					game.play_sound(game.SEAT)
					game.save()
			elif (crown_drop(game) and N.route_quadrant(s,source)) or (die_at(game,pointer)==die_partner(source) and N.cut_die(s,source)):
				hint_age = 0
				game.play_sound(game.SEAT)
				game.save()
			return
		# The cart can dock between press and release. Never let a
		# disappearing label send the click to a district underneath.
		if sign_down>=0:
			var dest := sign_down
			sign_down = -1
			if start.distance_to(pointer)<9 and freight_sign(game,dest).has_point(pointer):
				if freight_neighbor(s)==dest:
					if following and dest==9 and s.north[9]==3: chart.chosen = chart.ROUTES.find(selected)
					selected = dest
					hint_age = 0
					frame(game,true,not following)
			return
		if fitting:
			fitting = false
			var dest := freight_neighbor(s)
			if dest>=0 and start.distance_to(pointer)>=9 and freight_sign(game,dest).has_point(pointer):
				begin(game,dest,false,selected)
			return
		if primer.down:
			if workshop_shipping(s) and shipping_sign(game).has_point(pointer):
				primer.cancel()
				held = selected
			else:
				primer.release(game,pointer)
				return
		if polish.down:
			polish.cancel()
			return
		if chart.leaf_press>=0 or chart.held>=0 or chart.pressed_slot>=0:
			chart.release(game,pointer)
			return
		if freight_drag:
			freight_drag = false
			var back: bool = s.delivered(selected)
			if freight_hit(game,selected,not back,pointer):
				var line: Tram = sites[selected].tram
				var sent := Relay.balance(s,selected) if Relay.open(s,selected) else (line.recall(s) if back else line.dispatch(s))
				if sent:
					game.play_sound(game.SEAT)
					game.save()
				return
			if not back or start.distance_to(pointer)>=9: return
		if hand_down or assist.held:
			if assist.try_shift(game) or hoist_cam.drop(game):
				hand_down = false
				return
			var slot := latch_target(game)
			if slot:
				if s.latch(slot):
					game.play_sound(game.LATCH)
					game.save()
				else:
					hint = "Not enough brass for a weight" if slot>2 and s.latch_plan().shortfall else "Lift would stall   •   Try another ratio"
					hint_age = 2.
			hand_down = false
			assist.release()
			return
		var grip := held
		held = -1
		var pressed_selector := selector_down
		selector_down = false
		if workshop_shipping(s):
			var box := shipping_sign(game)
			if box.has_point(pointer):
				if grip>=0 and start.distance_to(pointer)>=18:
					var line: Tram = sites[selected].tram
					if line.dispatch(s):
						game.play_sound(game.SEAT)
						game.save()
						hint_age = 0
						frame(game,true,true)
				elif box.has_point(start) and start.distance_to(pointer)<9:
					hint_age = 0
					frame(game,true,true)
				return
			if grip==selected or box.has_point(start): return
		if start.distance_to(pointer)<9:
			var exits := workshop_links(s)
			if not exits.is_empty() and (grip>=0 or workshop_at(game,exits,start)>=0): return
			if grip>=0 and not s.north[grip] and link_dragged: return
			for key in game.hud.hits:
				if game.hud.hits[key].has_point(start) and game.hud.hits[key].has_point(pointer):
					action(game,key)
					return
			if pressed_selector and torque_pick(game.hud,pointer):
				action(game,"main")
				return
			if following and s.delivered(selected) and freight_hit(game,selected,true,pointer) and freight_hit(game,selected,true,start):
				var target: int = N.SUPPLIES[selected]
				if N.needs_weight(s,target) and N.ready(s,target):
					selected = target
					hint_age = 0
					frame(game,true)
					return
			inspect_at(game,pointer)
			return
		if grip<0: return
		if s.north[grip]==0:
			var target := link_target(game,grip,pointer)
			if target>=0:
				var pair: int = game.dawn.socket(game,target,pointer)
				if pair:
					if not s.jobs.is_empty() or s.planned_job()>=0: return
					game.dawn.configure(s,pair,game.island.pending_input())
				begin(game,target)
		else:
			var slot := socket_at(game,grip)
			if slot: fit_tower(game,grip,slot)
			elif weight_pull(game,grip): begin(game,grip,true)
			elif standard_pull(game,grip): begin(game,grip)

# In close view the two sockets sit below the horizontal standard/weight
# stroke. Use the same bounds for drawing, hover and mouse-up, including
# sparse drags with no motion events.
func tower_pin(game, i: int) -> bool:
	var s = game.state
	return detail and selected==i and i>=0 and s.north_site<0 and s.north[i]==1 and not s.governor and N.ready(s,i)

func tower_socket(game, i: int, slot: int) -> Rect2:
	var origin := grip_point(game,i)
	var center := Vector2(origin.x+(-103 if slot==1 else 103),minf(646,origin.y+155))
	return Rect2(center-Vector2(94,34),Vector2(188,68))

func socket_at(game, i: int) -> int:
	if tower_pin(game,i):
		for slot in [1,2]:
			if tower_socket(game,i,slot).has_point(pointer): return slot
	return 0

var tower_times := [INF,INF]
var tower_key := []
var tower_age := 0.

func preview_tower(s, i: int):
	var key := ["tower",i,s.drive,s.couplings[4],s.queued_winds,s.reserve>0,s.primed,s.brass>=N.price(s,i),s.planned_job(),s.jobs.size()]
	if tower_age>0 and tower_key==key: return
	for slot in [1,2]:
		tower_times[slot-1] = s.north_seconds(slot,s.drive,i)
	tower_key = key
	tower_age = .25

func draw_sockets(h, i: int):
	var game = h.game
	var s = game.state
	var pick := socket_at(game,i)
	var origin := grip_point(game,i)
	preview_tower(s,i)
	for slot in [1,2]:
		var box := tower_socket(game,i,slot)
		var eta: float = tower_times[slot-1]
		var color: Color = h.MINT if is_finite(eta) else h.GOLD
		var rim: Color = color if pick==slot else h.EDGE
		var end := box.get_center()
		h.draw_line(origin,end,h.INK,6,true)
		if pick==slot: h.draw_line(origin,end,color,4,true)
		else: h.draw_dashed_line(origin,end,color,2,7,true,true)
		h.panel(box.position.x,box.position.y,188,68,h.PANEL if pick==slot else h.INK,rim,16)
		h.cog(end-Vector2(68,0),16 if slot==1 else 12,color)
		var name := "Reduction" if slot==1 else "Overdrive"
		var capacity := N.lift_capacity(s,slot)
		var time: String = h.duration_text(eta) if is_finite(eta) else "Stall"
		h.label(end.x-45,end.y-5,name,17,color,true,132)
		h.label(end.x-45,end.y+18,"%.1f N·m · %s"%[capacity,time],14,h.WHITE,false,132)

func fit_tower(game, i: int, slot: int):
	var s = game.state
	# Re-evaluate at release. A queued wind may have charged the spring.
	if not is_finite(s.north_seconds(slot,s.drive,i)):
		hint = "Tower would stall   •   "+("Press X for Torque" if s.drive else "Try Reduction")
		hint_age = 2
		return
	var old: int = s.couplings[4]
	s.couplings[4] = slot
	begin(game,i)
	if s.north_site!=i: s.couplings[4] = old

func standard_pull(game, i: int) -> bool:
	if game.state.north[i]==2: return start.y-pointer.y>maxf(26,1.9*800/game.zoom)
	var travel := pointer-start
	if tower_pin(game,i) and pointer.y>=grip_point(game,i).y+80: return false
	return travel.x>maxf(27,1.9*800/game.zoom)

func weight_pull(game, i: int) -> bool:
	if (detail and selected!=i) or not N.can_balance(game.state,i): return false
	if tower_pin(game,i) and pointer.y>=grip_point(game,i).y+80: return false
	var travel := start-pointer
	return travel.x>maxf(27,1.9*800/game.zoom) and absf(travel.y)<travel.x

func arrow(h, a: Vector2, b: Vector2, tint := Color.TRANSPARENT, dot := true):
	if tint==Color.TRANSPARENT: tint = h.MINT
	var dir := (b-a).normalized()
	var edge := dir.orthogonal()*7
	h.draw_line(a,b,h.INK,7,true)
	h.draw_dashed_line(a,b,tint,3,8,true,true)
	h.draw_colored_polygon(PackedVector2Array([b+dir*4,b-dir*10+edge,b-dir*10-edge]),tint)
	if dot:
		h.draw_circle(a,9,h.INK)
		h.draw_circle(a,6,tint)

var latch_offer = null
var latch_key := []
var latch_tick := 0

func dragging_latch(game) -> bool:
	return assist.held and game.state.latch_ready() and assist.local(game,pointer).length()>1.5

func latch_target(game) -> int:
	if not assist.held or not game.state.latch_ready() or not assist.available(game): return 0
	if pointer.distance_to(start)<50: return 0
	var weighted := false
	if dragging_latch(game) and pointer.x>=312 and pointer.y>=711:
		refresh_latch(game.state,game.state.north_site)
		weighted = latch_offer.weight>=0
	for slot in range(1,5 if weighted else 3):
		if Rect2(34+139*(slot-1),711,134,63).has_point(pointer): return slot
	return 0

func draw_latch_ratio(h, slot: int):
	var x := 34+139*(slot-1)
	var eta: float = latch_offer.times[slot-1]
	var selected_slot := latch_target(h.game)==slot
	var armed: bool = h.game.state.latched_slot==slot
	var color: Color = h.GOLD if armed else (h.MINT if is_finite(eta) else h.CORAL)
	var name: String = h.PAIRS[(slot-1)%2]
	if slot>2: name += " + weight"
	h.panel(x,711,134,63,h.PANEL if selected_slot else h.INK,h.WHITE if selected_slot else color,12)
	var s = h.game.state
	if s.north[s.north_site]==0 and is_finite(eta) and not armed:
		var lit: float = latch_offer.lit[slot-1]
		h.label(x,728,name,13 if slot>2 else 15,color,false,134)
		h.label(x,747,"Tower "+h.duration_text(eta),14,h.WHITE,false,134)
		h.label(x,766,"Lit "+h.duration_text(lit) if is_finite(lit) else "Beacon stalls",14,h.MINT if is_finite(lit) else h.CORAL,false,134)
		return
	h.label(x,736,name,13 if slot>2 else 15,color,false,134)
	var note: String = "Lit "+h.duration_text(eta) if is_finite(eta) else "Stall"
	if slot>2 and latch_offer.shortfall: note = "Need brass"
	h.label(x,760,"Cancel" if armed else note,14,h.WHITE,false,134)

func refresh_latch(s, i: int):
	var stage: int = s.north[i]
	var cost := N.stage_price(i,stage+1)
	var key := [i,stage,s.tower_cam,assist.held,N.tooled(s,2),s.couplings[4],s.drive,s.governor,s.queued_winds,s.reserve>0,s.brass>=cost,s.brass>=cost+N.weight_cost(i)]
	if key!=latch_key or Time.get_ticks_msec()>=latch_tick:
		latch_key = key
		latch_offer = s.latch_plan(assist.held)
		latch_tick = Time.get_ticks_msec()+(150 if assist.held else 500)

func draw_latch(h, i: int):
	var game = h.game
	var s = game.state
	var step: int = s.north[i]+1
	var cost := N.stage_price(i,step)
	var task: String = N.STAGES[step]
	if not s.latch_ready():
		h.panel(34,681,270,22,h.INK,h.EDGE,9)
		var cue := "Turn gear to queue "+task
		if i>0 and step==2 and not s.governor and not s.drive and s.couplings[4]==1:
			cue = "Turn for shift + beacon queue"
		h.label(34,696,cue,15,h.GOLD,false,270)
		h.draw_rect(Rect2(48,699,242,3),h.EDGE)
		h.draw_rect(Rect2(48,699,242*s.latch_work/s.LATCH_WORK,3),h.GOLD)
		return
	refresh_latch(s,i)
	if dragging_latch(game):
		var center := assist.center(game)
		h.draw_arc(center,assist.radius(game),0,TAU,48,h.GOLD,3,true)
		var end := pointer if pointer.y<=680 else center.lerp(pointer,clampf((680.-center.y)/maxf(1,pointer.y-center.y),0.,1.))
		h.draw_line(center,end,h.INK,5,true)
		h.draw_dashed_line(center,end,h.MINT,2,7,true,true)
	var status: String = "Drag down to compare weights" if latch_offer.weight>=0 else "Drag gear to a ratio below"
	var slot := latch_target(game)
	var option: int = slot if slot else s.latched_slot
	if option:
		var pair: String = h.PAIRS[(option-1)%2]
		var weighted := option>2
		if weighted: cost += maxi(0,latch_offer.weight)
		status = pair+" queued   •   [0] Cancel"
		if weighted: status = pair+" + weight   •   [0] Cancel"
		if slot: status = pair+"   •   Release to queue"
		if slot and s.latched_slot==slot: status = "Release to cancel"
		elif weighted and latch_offer.shortfall>0: status = h.amount(ceilf(latch_offer.shortfall))+" brass short at handoff"
		elif not is_finite(latch_offer.times[option-1]): status = "Stall   •   Choose another ratio"
	h.panel(34,681,508,22,h.INK,h.MINT,9)
	h.label(34,697,status,15,h.MINT,false,270)
	h.label(304,697,"Next  ·  %s  ·  %s brass"%[task,h.amount(cost)],15,h.WHITE,false,238)

func overlay(h):
	var game = h.game
	var s = game.state
	var live: int = s.north_site
	var open: bool = s.complete(5)
	var busy: bool = not dormant or (game.flight and game.flight.is_running())
	var lift := lift_at(game,h.mouse) if not busy else 0
	var selector := not busy and torque_pick(h,h.mouse)
	var hit := pick(game,h.mouse) if dormant and not lift and not selector else Vector2i(-1,-1)
	var hovered := hit.x
	var cable := hit.y
	var overview: bool = not busy and not detail and held<0 and not game.controls_open
	var aiming: bool = held>=0 and not s.north[held]
	var sun_radius: float = h.sun_radius()+5.0 if detail else 21.0
	var target := link_target(game,held,pointer)
	var exits := workshop_links(s) if not busy else PackedInt32Array()
	var shipping := not busy and workshop_shipping(s)
	var shipping_box := shipping_sign(game) if shipping else Rect2()
	var parcel := shipping_box.has_point(pointer if held>=0 else h.mouse)
	var early := held<0 and not exits.is_empty() and not workshop_ready(s)
	var offering := (not exits.is_empty() and not early) or shipping
	var focus_link := target if aiming else workshop_at(game,exits,h.mouse)
	var pin_hover: bool = offering and h.mouse.distance_to(workshop_pin(game))<=40
	var tracing := maxi(hovered,cable) if overview else -1
	if aiming and not detail: tracing = N.PARENT[held]
	trace(tracing,s.north)
	var fork: bool = open and not busy and gate_source(s)
	if fork and aiming and not detail and held in [1,2]: game.dawn.refresh_fork(s)
	if not busy:
		for i in sites.size():
			if detail and selected!=i and (offering or target!=i): continue
			var p := point(game,i)
			var radius: float = 3.1*800/game.zoom
			var bright := N.ready(s,i)
			var color: Color = h.MINT if bright else (h.GOLD if s.north[i]==3 else h.FAINT)
			if fork and i==1: color = h.GOLD
			if aiming and fork and i==0 and not detail:
				draw_tag(h,i,color,false)
			if aiming and (not bright or s.north[i] or N.PARENT[i]!=N.PARENT[held]): continue
			if not detail and (bright or (fork and i==0) or (hovered==i and not open)):
				draw_tag(h,i,color,hovered==i or target==i)
			if aiming and target>=0 and i!=target: continue
			if not detail and live==i and (s.north[i]>0 or s.north_left>0):
				h.draw_arc(p,radius+4,-PI/2,TAU*(s.north[i]+N.fraction(s,i))/3-PI/2,72,h.GOLD,3,true)
			if i==0 and bright and not s.north[i] and live<0:
				if not detail: radius = 19.0
				h.sun_marks(game.sun_point(),sun_radius,h.WHITE if sun_handle(game,h.mouse) else h.GOLD)
			if target==i:
				h.draw_arc(p,radius,-PI/2,TAU-PI/2,56,color,3,true)
			elif live<0 and bright:
				if not s.north[i]:
					var a := grip_point(game,N.PARENT[i])
					if i==0:
						h.sun_marks(p,radius,h.MINT)
						if not aiming: arrow(h,a.move_toward(p,sun_radius),p.move_toward(a,radius),color,false)
					else:
						arrow(h,a,p+(a-p).normalized()*radius*0.58,color)
				else:
					var dir := Vector2.RIGHT if s.north[i]==1 else Vector2.UP
					var stop := grip_point(game,i)
					arrow(h,stop,stop+dir*maxf(39,2.5*800/game.zoom))
					if N.can_balance(s,i):
						var paid: bool = s.brass>=N.price(s,i)+N.weight_price(s,i)
						arrow(h,stop,stop-Vector2.RIGHT*maxf(39,2.5*800/game.zoom),h.GOLD if paid else h.FAINT)
		if assist.available(game):
			if not dragging_latch(game): assist.guide(h)
		elif assist.approaching(game): assist.rising_guide(h)
		if not assist.held and assist.hub_ready(game) and (not assist.available(game) or assist.hub_hit(game,pointer)):
			assist.hub_guide(h)
		if not detail and workshop_map(s):
			var tag := bench_tag(bench_center(game),s.starting())
			h.panel(tag.position.x,tag.position.y,tag.size.x,tag.size.y,h.INK,h.MINT,15)
			h.label(tag.position.x,tag.position.y+23,"Gearmill bench" if s.starting() else "Workshops",16,h.MINT,false,tag.size.x)
		if early:
			if selected in N.PRESSES:
				primer.draw_bridges(h,exits)
				pin_hover = primer.bridge_at(game,h.mouse)>=0
			else: polish.draw_bridges(h,exits)
		elif offering:
			draw_workshop_links(h,exits,focus_link,shipping_box,parcel)
		elif held>=0:
			var socket := socket_at(game,held)
			var weighted := not aiming and not socket and weight_pull(game,held)
			var valid := target>=0
			if not aiming:
				valid = standard_pull(game,held)
				if tower_pin(game,held): draw_sockets(h,held)
				if weighted: valid = s.brass>=N.price(s,held)+N.weight_price(s,held)
			# A name is a larger drop target. Keep the actual connection
			# between arbors and leave the lettering clear of the cog.
			var origin := grip_point(game,N.PARENT[held]) if aiming else start
			var snap: bool = target>=0 and (tag_at(game,pointer)==target or (fork and not detail and target in [1,2]))
			var tip := point(game,target) if snap else pointer
			var tint: Color = h.GOLD if (fork and target==1) or weighted else h.MINT
			if aiming and held==0:
				origin = origin.move_toward(tip,sun_radius)
			elif aiming:
				h.draw_circle(origin,6,tint,true,-1,true)
			if not socket:
				if fork and snap and target in [1,2] and not detail:
					var path := PackedVector2Array([origin])
					for idler in sites[target].chain: path.append(game.screen_point(idler.global_position))
					path.append(tip)
					h.draw_polyline(path,h.INK,7,true)
					h.draw_polyline(path,tint,3,true)
				elif origin!=tip: h.draw_line(origin,tip,tint if valid else h.FAINT,3,true)
				h.draw_circle(tip,12,h.GOLD if valid else h.FAINT,false,3,true)
				if valid: h.cog(tip,10,h.GOLD)
	if fork and aiming and not detail and held in [1,2]:
		game.dawn.draw_pinions(h)
	h.panel(22,20,1236,68,h.INK,h.EDGE,19)
	if game.playtest:
		h.panel(34,30,211,48,h.PANEL,h.GOLD,12,"display")
		h.label(34,60,"Test "+game.elapsed()+"   •   Display",16,h.GOLD,false,211)
	else:
		h.label(48,64,"Northreach" if open or detail else "Kingdom",32,h.WHITE,true)
	if N.ring_complete(s):
		var site: int = game.survey.inspected(self)
		if site<0:
			site = game.survey.access(s).rfind(true)
			if site==26 and s.Ballast.count(s)<180: site = 25
		var chapter := "V" if site>=26 else ("IV" if site>=13 else "III")
		h.label(268,49,"CHAPTER  "+chapter,14,h.GOLD)
		var watching: bool = sunline.line.parade.inside and sunline.line.parade.watch.inside
		h.label(268,71,s.Beacons.Chimes.progress(s) if watching and sunline.line.parade.watch.chimes.inside else "%d / 25 links"%s.Beacons.Signals.count(s) if watching and s.Beacons.count(s)==33 else "%d / 33 lights"%s.Beacons.count(s) if watching else "%d / 33 streets"%s.Parade.count(s) if sunline.line.parade.inside else "%d / 99 voices"%s.Song.count(s) if sunline.line.bridge.freight.banner.song.inside else "%d / 132 bands"%s.Banner.count(s) if sunline.line.bridge.freight.banner.inside else "%d / 99 shipments"%s.Lantern.count(s) if sunline.line.bridge.freight.inside else "%d / 33 spans"%(s.Skybridge.count(s)/2) if sunline.inside and sunline.close==-13 and sunline.line.bridge.inside else "%d / 42 beacons"%[s.Line.count(s)/3] if sunline.inside and sunline.close==-13 else "%d / 78 bells"%s.Post.Music.count(s) if sunline.inside and sunline.close==-10 and sunline.wire.post.opened and sunline.wire.post.bells.opened else "%d / 78 stops"%s.Post.count(s) if sunline.inside and sunline.close==-10 and sunline.wire.post.opened else "%d / 26 cables"%s.Wire.tree(s).size() if sunline.inside and sunline.close==-10 and s.Duet.open(s) else "%d medals"%s.Duet.badges(s) if sunline.inside and sunline.close<=-11 else "%d / 112 scores"%s.Score.count(s) if sunline.inside and sunline.close<=-9 else "%d / 112 gardens"%s.Canopy.count(s) if sunline.inside and sunline.close<=-7 else "%d / 140 basins"%s.Falls.count(s) if sunline.inside and sunline.close<=-5 else "%d / 40 streets"%s.East.count(s) if sunline.inside and sunline.close<=-3 else "%d / 48 rays"%s.Mosaic.count(s) if sunline.inside and s.Mosaic.ready(s) else "%d / 96 floors"%s.Rail.count(s) if sunline.inside else "%d / 24 scores"%s.Chorus.count(s) if hours.inside and s.Chorus.ready(s) else "%d / 36 signals"%s.Hours.count(s) if hours.inside else game.survey.progress(s,site),15,h.FAINT)
	elif open or detail:
		h.label(268,49,"CHAPTER  II" if open else "PREVIEW",14,h.GOLD)
		h.label(268,71,"%d / 10 beacons"%s.north.count(3),15,h.FAINT)
	else:
		var completed := 0
		for district in range(1,6):
			if s.complete(district): completed += 1
		h.label(268,49,"CHAPTER  I",14,h.GOLD)
		h.label(268,71,"%d / 5 districts"%completed,15,h.FAINT)
		var lines := PackedStringArray()
		for id in s.jobs:
			var paused: bool = id>=4 and not s.couplings[id-4]
			lines.append(h.job_status(id)+("   Paused" if paused else ""))
		if lines.is_empty():
			h.label(578,47,"NEXT",13,h.GOLD,false,306)
			var next: String = s.next_goal()
			if s.starting() and not s.accepts_wind(): next = "Fit the Gearmill"
			elif s.workshop_order>=0: next = "Fund the "+s.job_name(s.workshop_order)
			elif s.workshop_choice(): next = "Choose a workshop"
			h.label(578,70,next,15,h.WHITE,false,306)
		elif lines.size()==1:
			h.label(578,47,lines[0],16,h.WHITE,false,306)
			h.draw_rect(Rect2(624,63,214,5),h.EDGE)
			var bar: Color = h.CORAL if s.overloaded() else h.MINT
			var job: int = s.jobs.keys()[0]
			if job>=4 and not s.couplings[job-4]: bar = h.GOLD
			h.draw_rect(Rect2(624,63,214*s.progress(job),5),bar)
		else:
			h.label(578,48,lines[0],15,h.WHITE,false,306)
			h.label(578,70,lines[1] if lines.size()==2 else "%d other lifts"%(lines.size()-1),15,h.FAINT,false,306)
	if not s.levels[0]:
		h.label(435,49,h.balance(h.visible_brass(s))+" brass",19,h.GOLD,true)
		h.label(435,71,"+"+h.amount(s.rate())+" / sec",15,h.MINT)
	else: h.production.header(h,true)
	if return_site>=0 and detail and not following:
		draw_return(h)
	else:
		h.panel(895,32,156,43,h.PANEL,h.EDGE,12,"wide")
		h.label(895,60,"Kingdom [Esc]" if detail else "Inspect",17,h.WHITE,false,156)
	h.panel(1063,32,93,43,h.PANEL,h.EDGE,12,"survey")
	h.label(1063,60,"Goals [9]",16,h.GOLD,false,93)
	h.panel(1163,32,84,43,h.PANEL,h.EDGE,12,"city")
	h.label(1163,60,"Back [K]",16,h.WHITE,false,84)
	var i := selected if detail else available(s)
	if not detail and held<0:
		if hovered>=0: i = hovered
		elif cable>=0: i = cable
	if held>=0: i = target if target>=0 else held
	if live>=0 and not following: i = live
	var level: int = s.north[i]
	var recovery := N.recovery(s)
	var suggested := recovery
	var gear_hint := ""
	var recommend_main := false
	var recommend_slot := 0
	var relay_plans := []
	var goal := "Light the Eternal Sun in Meridian"
	var help := "Restore Clockhaven to drive the northern gears   •   Click a district to inspect it"
	if open:
		var slot: int = s.couplings[4]
		var gear: float = s.gearing(slot)
		var rpm: float = s.speed*s.ratio(s.drive)*gear*60/TAU
		var capacity := hub_capacity(s)
		h.label(764,49,h.rpm_text(rpm),18,h.WHITE)
		h.label(764,71,"%.2f N·m max"%capacity,15,h.MINT)
		if s.north[3]==3 or s.north[4]==3:
			var modes := "Both" if s.north[3]==3 and s.north[4]==3 else ("Reduction" if s.north[3]==3 else "Overdrive")
			h.panel(590,33,160,43,h.PANEL,h.MINT if s.governor else h.EDGE,12,"auto")
			h.label(590,51,"Governor [A]",14,h.WHITE,false,160)
			h.label(590,69,modes if s.governor else "Off",14,h.MINT if s.governor else h.FAINT,false,160)
		if N.ready(s,i):
			var cost := N.price(s,i)
			goal = "%s   •   %s   •   %s brass   •   %.0f N·m"%[N.NAMES[i],N.STAGES[level],h.amount(cost),N.force(s,i)]
			help = ["Drag from the lit hub to a sleeping district","Slide the center pin right to engage the workshop","Pull the center upward to light the beacon"][level]
			if live>=0 and s.north_left==0:
				goal = "%s   •   %s   •   %s brass to go   •   %s N·m required"%[N.NAMES[i],N.STAGES[level],h.amount(cost-s.brass),String.num(N.force(s,i),2)]
				if s.north_delivery>=0:
					var source: int = s.north_delivery
					var cargo: String = "Weight docked" if s.delivered(source) else N.NAMES[source]+" weight in transit"
					var payment: String = h.amount(ceili(cost-s.brass))+" brass short" if s.brass<cost else "Brass ready"
					goal = "%s %s   •   %s   •   %s"%[N.NAMES[i],N.STAGES[level].to_lower(),cargo,payment]
				gear_hint = running_tip(h,i)
				help = "Starts automatically"
				if is_finite(timing.payment): help += " in "+h.duration_text(timing.payment)
				if assist.hub_ready(game) and not assist.held:
					help += "   •   Turn the base gear "+assist.direction(game)
				elif assist.available(game):
					if not assist.held:
						help += "   •   "+assist.instruction(game)
					elif assist.slack>.08:
						help = assist.instruction(game)+" to catch the pawl again"
					else:
						# A 16T approach wheel turns twice per cable sheave turn.
						help = "Hub %.1f rpm   •   "%rpm if assist.at_hub else "Pinion %.1f rpm   •   "%(2*rpm)
						if s.north_delivery>=0 and not s.delivered(s.north_delivery):
							var arc: float = s.freight[s.north_delivery].arrival-s.shafts[4]
							if assist.at_hub: help += "%.2f turns to dock"%maxf(.01,arc/TAU)
							else: help += "%.2f pinion turns to dock"%maxf(.01,arc/PI)
						else:
							help += h.amount(s.rate())+" brass/s toward the lift"
				else: help += "   •   Space winds the spring"
				if gear_hint:
					recommend_main = timing.fast!=s.drive
					if timing.slot!=slot: recommend_slot = timing.slot
				elif is_finite(timing.current):
					gear_hint = "Finish in "+h.duration_text(timing.current)+" with current gears"
			elif live>=0:
				var fraction := N.fraction(s,i)
				goal = "%s   •   %s   %d%%   •   %s N·m required"%[N.NAMES[i],N.STAGES[level],int(fraction*100),String.num(N.force(s,i),2)]
				help = "Space winds   •   X shifts   •   "+N.reward(s,i)+" when lit"
				var stop := N.change_at(s,i)
				if stop>0 and s.north_left>stop+1e-8:
					if level==0:
						help = "Brass sliders approaching the second pair   •   Load rises to %.0f N·m"%N.HUB_LOAD
					elif level==1:
						help = "Load eases at 55%   •   "+("Shift to Overdrive after the chime" if slot==1 else "Overdrive engaged")
					else:
						help = N.lens_advice(s,i)
				elif level==1 and stop>0 and slot==1:
					help = ("Counterweight seated" if N.balanced(s,i) else "Load eased")+"   •   2 for Overdrive"
				elif level==0 and slot==1:
					help = "Light load   •   Press 2 for Overdrive to fit the gears faster"
				if s.governor and level==1 and s.north[4]==3 and stop>0 and s.north_left>stop+1e-8:
					help = "Governor checks for Overdrive at 55%"
				if level==1 and N.balanced(s,i) and fraction<0.55:
					help = "Counterweight descends to 55%   •   "+("2 for Overdrive" if slot==1 else "Overdrive engaged")
				if assist.available(game):
					var turn := assist.instruction(game)
					help = turn+"   •   Up to +6 N·m at the hub"
					if level==2 and i<3: help = turn+"   •   Release and repeat for up to +6 N·m"
					if level==0:
						var relay := N.relay_angle(i)
						var remaining := relay-N.link_travel(s,i)
						var next := "Hub engaged" if slot==2 else "Hub engaged   •   2 for Overdrive"
						if i>0 and not assist.held and assist.axle<0 and remaining<=-N.PITCH: turn = "Turn any bridge gear"
						if remaining>0: next = "Next pair in %.2f pinion turns"%maxf(.01,2.*remaining/TAU)
						help = turn+"   •   "+next
						var torque := "%.0f → %.0f N·m"%[N.PAIR_LOAD,N.HUB_LOAD] if remaining>0 else "%.0f N·m"%N.HUB_LOAD
						goal = "%s   •   Link %d%%   •   Pinion %.1f rpm   •   %s"%[N.NAMES[i],int(fraction*100),2*rpm,torque]
					if level==1 and stop>0 and not assist.held:
						var change := "Load eases at 55%" if fraction<0.55 else "Load eased"
						if fraction<0.55 and N.balanced(s,i): change = "Weight seats at 55%"
						if fraction>=0.55 and slot==1: change += "   •   2 for Overdrive"
						if assist.axle<0 and assist.table_ready(game): turn = "Turn bridge gears or the large rim"
						help = turn+"   •   "+change
					if assist.held and assist.slack>0.08: help = turn+" to catch the pawl again"
				if slot and not s.lens_cam and recovery==N.Shift.NONE and not assist.held and not following and s.north_left<=N.work(s,i):
					var faster := running_tip(h,i)
					if faster:
						gear_hint = faster
						if assist.available(game): help = assist.instruction(game)+" to help the drive"
						else: help = "Space winds the spring"
						recommend_main = timing.fast!=s.drive
						if timing.slot!=slot: recommend_slot = timing.slot
					elif is_finite(timing.current):
						goal += "   •   "+h.duration_text(timing.current)
				if assist.available(game) and assist.table_ready(game):
					if assist.axle==assist.TABLE:
						var teeth: int = sites[i].works.teeth
						goal = "%s   •   Tower %d%%   •   %dT wheel %.1f rpm   •   %.0f N·m load"%[N.NAMES[i],int(fraction*100),teeth,rpm*32/teeth,N.force(s,i)]
						help = assist.instruction(game)+"   •   Drives the 32T hub"
				if assist.hub_ready(game) and not assist.held and not N.engaged(s,i):
					var shift := N.required_shift(s,N.pickup_load(s,i))
					var next := "Upper rim engages at 50%"
					if shift!=N.Shift.NONE: next = N.ACTIONS[shift]+" before 50%"
					if s.governor and slot==2 and N.governor_slot(s,N.pickup_load(s,i))==1:
						next = "Governor shifts at 50%"
					help = "Turn the base gear "+assist.direction(game)+"   •   "+next
				if s.north_left>N.work(s,i):
					help = "Aligning gear teeth   •   %.1f° to engagement"%rad_to_deg(s.north_left-N.work(s,i))
					if N.balanced(s,i) and level==(1 if i%2 else 2):
						help = "Counterweight fitted   •   "+help
				if s.dawn_return and not s.latched_slot:
					goal = "%s   •   Link %d%%   •   Reduction at completion"%[N.NAMES[i],int(fraction*100)]
			elif tower_pin(game,i) and not N.can_balance(s,i):
				preview_tower(s,i)
				var eta: float = tower_times[slot-1]
				help = "Slide right to start   •   Hold the pin to compare gears"
				if is_finite(eta):
					gear_hint = "Tower in "+h.duration_text(eta)+" with current gears"
				else:
					help = "Hold the pin and drag down to a gear"
					gear_hint = "Tower would stall   •   "+N.ACTIONS[N.required_shift(s,N.force(s,i))]
					suggested = N.required_shift(s,N.force(s,i))
			elif level==2 and detail and not N.can_balance(s,i):
				goal = "%s   •   Beacon   •   %s brass   •   %.0f → %s N·m at %d%%"%[N.NAMES[i],h.amount(cost),N.force(s,i),String.num(N.lens_load(i),2),100*N.rim_fraction(i)]
				help = beacon_tip(h,i)
				if not s.governor: suggested = beacon_shift
			else: help += "   •   "+N.reward(s,i)
			if detail and live<0 and level==(1 if i%2 else 2) and not N.can_balance(s,i):
				var source := N.supplier(i)
				if source>=0 and s.north[source]==3:
					var verb := "Wait for" if s.freight.has(source) else "Ship from"
					help = "%s %s to unlock a weight   •   %s for standard"%[verb,N.NAMES[source],"Slide right" if i%2 else "Pull up"]
		else:
			goal = N.NAMES[i]+"   •   "+N.reward(s,i)
			help = "Light every other beacon first" if i==9 else "Restore "+N.NAMES[N.PARENT[i]]+" first"
			if level==3:
				help = "Beacon lit   •   Return to the kingdom to choose the next connection"
				if i>0:
					var rpm_tool: float = rpm*N.tool_ratio(i)
					var action := "%.1f press cycles/min"%rpm_tool
					if N.PLAN[i][2]=="mint":
						var passes := rpm*N.blanks(i)
						action = "%.1f blanks/min"%passes
						if detail and not following:
							var income := N.table_income(s,i)
							goal = "%s   •   %s brass/s from this table"%[N.NAMES[i],h.amount(income)]
							if passes>0: action += "   •   %s brass/blank"%h.amount(60*income/passes)
					if i==9: action = "Polar orrery"
					help = "32 → %d teeth   •   %.1f rpm   •   %s"%[N.PLAN[i][1],rpm_tool,action]
				if not detail and cable==i:
					var line: Tram = sites[i].tram
					var rate := line.passes_per_minute(rpm)
					goal = N.NAMES[i]+"   •   Cable dispatch"
					help = "Cable stopped"
					if rate>0:
						help = "%.1f carriers/min   •   %.1f s per loop"%[rate,60*line.loads.size()/rate]
					help += "   •   Click for freight"
					if s.freight.has(i): help = Tram.CARGO[i]+"   •   Click to follow the carrier"
					var destination: int = N.SUPPLIES[i]
					if N.needs_weight(s,destination):
						var status := "Delivered" if s.delivered(i) else ("In transit" if s.freight.has(i) else "Click to ship")
						help = "%s weight   •   %s"%[N.NAMES[destination],status]
					if s.delivered(i):
						var bonus := "Click to return the cart for +0.1×"
						if s.returning(i): bonus = "Empty cart returning"
						elif s.freight[i].has("back"): bonus = "Cart home   •   +0.3× on rewind"
						help = Tram.CARGO[i]+" delivered   •   "+bonus
	if not route.is_empty() and live<0 and s.north[route[-1]]==3:
		goal = route_names()
		if route[-1]==0: help = "Dawn Gate   •   Select a branch to trace its drive"
	var show_fork: bool = fork and ((aiming and N.PARENT[held]==0) or (overview and hovered<=0 and cable<0))
	if aiming and target<0:
		goal = "Drag to the marked district"
		help = "Release outside a target to cancel"
	elif open and live<0 and not level and N.ready(s,i):
		help = "Drag from "+("Meridian" if i==0 else N.NAMES[N.PARENT[i]])+"   •   "+N.reward(s,i)
		if i==0: help = "Drag the golden sun to Dawn Gate" if detail else "Drag the golden sun to Dawn Gate   •   Click the sun for a closer view"
	var comparing := false
	if busy and not detail and on_map(s,5):
		var info := lift_hint(h,5)
		goal = info[0]
		help = info[1]
	if not open and not detail and not busy:
		var focus := draw_lifts(h,lift)
		if s.drive and can_shift_lifts(s) and s.overloaded(): draw_selector(h,selector)
		if not lift and hovered<0 and on_map(s,3) and on_map(s,4) and s.jobs.is_empty() and s.planned_job()<0:
			comparing = true
		elif focus and hovered<0:
			var info := stall_hint(h,focus,true) if selector else lift_hint(h,focus)
			goal = info[0]
			help = info[1]
	if not detail and workshop_map(s):
		var hint := bench_hint(s)
		goal = hint[0]
		help = hint[1]
	if not open and (detail or hovered>=0):
		goal = N.NAMES[i]+"   •   "+N.reward(s,i)
		help = "Powered by "+("Meridian" if i==0 else N.NAMES[N.PARENT[i]])+"   •   Preview only until the Eternal Sun is lit"
	var governor_hover: bool = h.hits.has("auto") and h.hits.auto.has_point(h.mouse)
	if recovery==N.Shift.NONE and governor_hover:
		goal = "Governor   •   Automatic shifts at load changes"
		help = "Foundry shifts down   •   Exchange shifts up   •   Manual shifts last until the next load"
	if s.north[9]==3 and not detail and hovered<0 and cable<0 and not governor_hover and not selector:
		goal = "Northreach restored   •   Ten beacons lit"
		help = "Click a cable terminal to dispatch freight   •   %d / 4 delivered"%s.deliveries()
		if s.deliveries()==0: help = "Visit the Crown to choose your first star chart"
		elif chart.active(s)>=0: help = "Click the Crown to trace a constellation   •   %d / 4 lit"%chart.complete(s)
		elif chart.complete(s)==4:
			goal = "24 stars lit   •   Four Crown quadrants fitted"
			help = "All eight tools active   •   Choose a guide at the Bell to rewind"
			for press in N.PRESSES:
				if s.quadrants.has(press): continue
				goal = "Crown quadrant   •   %s + %s"%[N.NAMES[press],N.NAMES[press+1]]
				help = "Prime every valve and burnish every blank in this pair"
				if N.paired(s,press): help = "Drag between their gear badges to cut tooling"
				if s.die_orders.has(press): help = "Drag the double-ringed gear to the Crown to keep both tools"
				break
	if overview and hovered==9 and s.north[9]==3:
		help = "Click to inspect the orrery   •   %d / 4 constellations"%chart.complete(s)
	var press_view := primer.active(game)
	if press_view and held<0: primer.draw(h,early)
	var mint_view := polish.active(game)
	if mint_view and held<0: polish.draw(h)
	if overview and open:
		draw_workshops(h,hovered)
		if live>=0 and hovered in range(1,9) and s.north[hovered]==3 and recovery==N.Shift.NONE:
			var count := tool_counts(s,hovered)
			if count.x<count.y:
				help = tool_tip(h,hovered)
				gear_hint = ""
	if overview and open and live<0:
		if s.north[9]<3 and not game.hud.production.opened: draw_exchange(h)
		if hovered>0 and hovered<9 and s.north[hovered]==3 and cable<0:
			help = tool_tip(h,hovered)
			var line := tooling_line(s,hovered)
			if line: help = line
	if overview and open and live<0 and N.ring_complete(s) and N.Index.done(s)==24:
		var source := die_source if die_source>=0 else die_at(game,h.mouse)
		CamMap.draw(h,source)
		if source>=0 or (not governor_hover and not selector and (cable<0 or Relay.unlocked(s)) and hovered!=9):
			var tips := CamMap.tip(h,source)
			goal = tips[0]
			help = tips[1]
	elif overview and open and live<0 and not N.ring_complete(s) and s.primed and not s.burnished.is_empty():
		var source := die_source if die_source>=0 else die_at(game,h.mouse)
		draw_pairs(h,source)
		if source<0 and hovered<0 and cable<0 and not governor_hover and not selector:
			for press in s.quadrants:
				if N.quadrant_progress(s,press)<1.:
					source = s.quadrants[press].source
					break
			for press in s.die_orders:
				if N.die_progress(s,press)<1.:
					source = s.die_orders[press].source
					break
		if source>=0:
			var tips := die_tip(game,source)
			goal = tips[0]
			help = tips[1]
	if not busy and chart.visible(self,s):
		var chart_tip := chart.overlay(h)
		goal = chart_tip[0]
		help = chart_tip[1]
	if not busy and detail and following and s.north[selected]==3:
		var rpm: float = s.speed*s.ratio(s.drive)*s.gearing(s.couplings[4])*60/TAU
		var line: Tram = sites[selected].tram
		var rate := line.passes_per_minute(rpm)
		goal = "%s   •   %.1f carriers/min"%[N.NAMES[selected],rate]
		if rate>0: goal += "   •   %.1f s per loop"%(60*line.loads.size()/rate)
		if music.showing(self,s):
			var tips := works_ui.overlay(h) if glazing else music.overlay(h)
			if not glazing and s.movements==8: works_ui.switch_label(h)
			goal = tips[0]
			help = tips[1]
		elif Relay.open(s,selected):
			var next := next_relay(s)
			if next>=0:
				var p := NEXT_RELAY.position
				h.panel(p.x,p.y,249,48,h.INK,h.MINT,13)
				h.label(p.x,p.y+31,"Pawl   •   %s   [V]"%N.NAMES[next],18,h.MINT,true,249)
			var tips := CamMap.relay_status(s,selected)
			goal = tips[0]
			help = tips[1]
			if Relay.active(s,selected):
				var job: Dictionary = s.relays[selected]
				var dock := freight_point(game,selected,true)
				var base := freight_point(game,selected,false)
				if Relay.can_balance(s,selected):
					freight_mark(h,dock,"Ballast",h.GOLD)
					freight_mark(h,base,"Home",h.MINT)
					if freight_drag and dock.distance_to(pointer)>10: arrow(h,dock,pointer)
					if N.required_shift(s,Relay.torque(s))==N.Shift.NONE:
						help = "Drag Ballast to Home   •   Return a weight to cut this load by 60%"
				elif pawl_ready(s,selected):
					help = guide_pawl(h,base)
				elif job.has("back") and job.back>s.shafts[4] and job.back-s.shafts[4]<=job.half:
					var cart: Vector2 = game.screen_point(line.loads[Relay.cart(job,job.ballast)].global_position+UP*.27)
					mark_carrier(h,cart,base,"Ballast",h.MINT)
			elif s.movements==8:
				h.ring(music.hub(game),31,h.GOLD)
				help = "Select the spire for glassworks and musical replay"
			elif Relay.tier(s,selected)<3: help = "Esc for map   •   Drag a free table gear to this terminal"
		else:
			help = freight_overlay(h,selected)
		if fitting:
			goal = "Fit the weight on arrival   •   Release elsewhere to cancel"
		elif s.delivered(selected) and not s.freight[selected].has("back"):
			var latch := "Return unlocked" if rpm>=Tram.RETURN_RPM else "Return at %d rpm"%Tram.RETURN_RPM
			goal = "%s delivered   •   %.1f rpm   •   %s"%[N.NAMES[selected],floorf(rpm*10)/10,latch]
			if recovery==N.Shift.NONE and live<0 and rpm<Tram.RETURN_RPM:
				recommend_main = not s.drive
				if s.couplings[4]!=2: recommend_slot = 2
	elif overview:
		if s.north[9]==3:
			chart.gallery(h,false)
			if chart.complete(s)<4: draw_tag(h,9,h.GOLD,true)
		for town in Tram.ROUTES:
			if s.north[town]==3: draw_terminal(h,town)
	if overview and s.Silk.accessible(s):
		var tag := mill.mark(game)
		h.panel(tag.position.x,tag.position.y,154,46,h.INK,h.GOLD,19)
		h.label(tag.position.x,tag.position.y+30,"East silk mill",18,h.GOLD,true,154)
		goal = "Harbor   •   %d of 12 silks"%s.Silk.count(s)
		help = "Inspect the East silk mill to set its gears"
	if overview and s.Air.open(s):
		var tag := yard.mark(game)
		h.panel(tag.position.x,tag.position.y,146,43,h.INK,h.MINT,15)
		h.label(tag.position.x,tag.position.y+28,"Silk fleet",18,h.MINT,true,146)
		goal = "Silk fleet   •   %d of 12 parts"%s.Air.total(s)
		help = "Visit the Silk fleet to fit airships for lift or trade"
		if s.Skyway.ready(s):
			goal = "Skyway   •   %d of 12 spans"%s.Skyway.count(s)
			help = "Open Silk fleet to visit the skyway"
		if s.Rose.open(s):
			h.panel(lathe.MAP.position.x,lathe.MAP.position.y,lathe.MAP.size.x,43,h.INK,h.GOLD,15)
			h.label(lathe.MAP.position.x,lathe.MAP.position.y+28,"Rose lathe",18,h.GOLD,true,lathe.MAP.size.x)
			goal = "Rose lathe   •   %d of 6 dials"%s.Rose.mounts(s).size()
			help = "Follow the Skyway to engrave dials"
		if s.Water.open(s):
			goal = "Conservatory   •   %d of 18 flowers"%s.Water.total(s)
			help = "Open Rose lathe to visit the Conservatory"
		if s.Honey.open(s):
			goal = "Apiary   •   %d of 18 cells"%s.Honey.count(s)
			help = "Visit the Conservatory from the Rose lathe"
		if s.Honey.count(s)==18:
			goal = "Lantern Arcade   •   %d of 12 lit"%s.Honey.lit(s)
			help = "Visit the Apiary from the Conservatory"
		if s.Stars.open(s):
			goal = "Star Atlas   •   %d of 24 charted"%s.Stars.count(s)
			help = "Open the Lantern Arcade from the Apiary"
		if s.Ice.open(s):
			goal = "Frostmere   •   %d of 30 thawed"%s.Ice.count(s)
			help = "Press J to fly to Frostmere"
		if s.Locks.open(s):
			goal = "North Locks   •   %d of 18 lifts"%s.Locks.count(s)
			help = "Press J to fly to the locks"
		if s.Wind.open(s):
			goal = "Gale Reach   •   %d of 18 towers"%s.Wind.count(s)
			help = "Press Y to fly to the ridge"
		if s.Organ.open(s):
			goal = "Windglass Hall   •   %d of 18 chords"%s.Organ.count(s)
			help = "Press U to fly to the organ"
		if s.Delta.open(s):
			goal = "Saltglass Delta   •   %d / 36 stations"%s.Delta.count(s)
			help = "Press D to extend the drive into the delta"
		if s.Prism.open(s):
			goal = "Prism Fjord   •   %d / 12 beacons"%s.Prism.count(s)
			help = "Press L to polish the beacon lenses"
		if s.Helio.open(s):
			goal = "Heliograph   •   %d / 24 plates"%s.Helio.count(s)
			help = "Press H to route the light"
		if s.Rime.open(s):
			goal = "Rimeworks   •   %d / 60 lifts"%s.Rime.count(s)
			help = "Press N to operate the ridge crane"
		if s.Ember.open(s):
			goal = "Emberfall   •   %d / 60 furnaces"%s.Ember.count(s)
			help = "Press E to fit gear pairs"
		if s.Orchard.open(s):
			goal = "Opal Orchard   •   %d / 72 trees"%s.Orchard.count(s)
			help = "Press O to plant trees"
		if s.Weave.open(s):
			goal = "Starloom   •   %d / 36 tapestries"%s.Weave.count(s)
			help = "Press W to weave"
		if s.Dial.open(s):
			goal = "Astrolabes   •   %d / 72 stars"%s.Dial.count(s)
			help = "Press Q to set stars"
		if s.Rain.open(s):
			goal = "Rainworks   •   %d / 30 stations"%s.Rain.count(s)
			help = "Press Z to irrigate the terraces"
		if s.Ballast.open(s):
			goal = "Highlift   •   %d / 180 trips"%s.Ballast.count(s)
			help = "Press B to balance the lifts"
			if s.Cross.ready(s): help += "   •   F for Crossdrive"
			if s.Ballast.count(s)==180:
				goal = "Crossdrive   •   %d / 90 pairs"%s.Cross.count(s)
				help = "Press F to fit transmissions" if s.Cross.count(s)<90 else "All transmissions connected"
		if s.Optics.open(s):
			goal = "Luminarium   •   %d / 60 lenses"%s.Optics.count(s)
			help = "Press S to finish lenses"
		if s.Sync.open(s):
			goal = "Confluence   •   %d / 25 links"%(s.Sync.count(s)/2)
			help = "Press C to synchronize the galleries"
		if s.Peal.open(s):
			goal = "Belfry   •   %d / 55 voices"%s.Peal.count(s)
			help = "Press 5 to pin the bells" if s.Peal.count(s)<55 else "6 for the celestial engraver   •   5 for the Belfry"
		if s.Road.open(s):
			goal = "North Causeway   •   %d / 60 arches"%(s.Road.count(s)/2)
			help = "7 for the North Causeway   •   6 for the engraver"
		if s.Weir.open(s):
			goal = "Crown Weir   •   %d / 32 gates"%s.Weir.count(s)
			help = "8 to link the five lanes   •   7 for the causeway"
		if s.Hours.open(s):
			goal = "Kingdom Clocks   •   %d / 36 signals"%s.Hours.count(s)
			help = "0 to set the clocks   •   9 for the kingdom survey"
		if s.Chorus.open(s):
			goal = "Grand Chime   •   %d / 24 scores"%s.Chorus.count(s)
			help = "0 to visit the clocks   •   V there to link them" if not s.Chorus.ready(s) else "0 to play all three clocks"
		if s.Rail.open(s):
			goal = "Sunline   •   %d / 96 floors"%s.Rail.count(s)
			help = "T to dispatch freight   •   0 for the Grand Chime"
	if (overview or chart.visible(self,s)) and not busy and N.ring_complete(s) and N.Index.done(s)<24:
		h.panel(832,575,291,54,h.INK,h.GOLD,16)
		h.label(832,610,"Crown mill   [I]",20,h.GOLD,true,291)
		goal = "Cut four cam plates   •   %d / 24 blanks"%N.Index.done(s)
		help = "Open the Crown mill to prepare the automatic workshops"
	if cutter.inside and not busy:
		var tips := cutter.overlay(h)
		goal = tips[0]
		help = tips[1]
	if sunline.inside and busy and sunline.close==-10 and s.Duet.open(s):
		goal = "Skywire   •   %d / 26 cables"%s.Wire.tree(s).size()
		help = "Inspecting the lanterns" if sunline.wire.detail else "Returning to the grid"
		if sunline.wire.post.opened:
			goal = "Night Post   •   %d / 78 stops"%s.Post.count(s)
			help = "Following the courier" if sunline.wire.post.riding else "Opening the route map"
	if sunline.inside and busy and sunline.close==-12:
		goal = "Duets   •   Pumps %d → %d"%[sunline.duet.a+1,sunline.duet.b+1]
		help = "Following the next performance" if s.Duet.active(s) else "Approaching the music boxes"
	if sunline.inside and busy and sunline.close==-13:
		goal = "Crown Line"
		help = "Following the drive"
	# The score controls stay live across changeovers. Keep the same
	# targets visible while the camera follows the next cylinder.
	if sunline.inside and (not busy or sunline.close==-9 or (sunline.close==-13 and sunline.line.bridge.crossing(game))):
		var tips := sunline.overlay(h)
		if tips.size()==3 and s.Beacons.High.Stars.Aurora.inside(s):
			relay_plans = tips[2]
		goal = tips[0]
		help = tips[1]
	if hours.inside and busy:
		goal = "Kingdom Clocks   •   %d / 36 signals   •   +%d trade"%[s.Hours.count(s),s.Hours.reward(s)]
		help = "Following the shaft to %s"%s.Hours.NAME[hours.focus]
		if s.Chorus.ready(s):
			goal = "Grand Chime   •   %d / 24   •   +%d trade"%[s.Chorus.count(s),s.Chorus.reward(s)]
			help = "Listening to %s"%s.Hours.NAME[hours.focus] if s.Chorus.active(s) else "Visiting %s"%s.Hours.NAME[hours.focus]
	elif hours.inside:
		var tips := hours.overlay(h)
		goal = tips[0]
		help = tips[1]
	if weir.inside and not busy:
		var tips := weir.overlay(h)
		goal = tips[0]
		help = tips[1]
	if road.inside and not busy:
		var tips := road.overlay(h)
		goal = tips[0]
		help = tips[1]
	if engraver.inside and not busy:
		var tips := engraver.overlay(h)
		goal = tips[0]
		help = tips[1]
	if choir.inside and not busy:
		var tips := choir.overlay(h)
		goal = tips[0]
		help = tips[1]
	if span.inside and busy:
		goal = "Confluence   •   %d / 25 links"%(s.Sync.count(s)/2)
		help = "Following the drive to the next spindle"
	if span.inside and not busy:
		var tips := span.overlay(h)
		goal = tips[0]
		help = tips[1]
	if gallery.inside and not busy:
		var tips := gallery.overlay(h)
		goal = tips[0]
		help = tips[1]
	if junction.inside and not busy:
		var tips := junction.overlay(h)
		goal = tips[0]
		help = tips[1]
	if highlift.inside and not busy:
		var tips := highlift.overlay(h)
		goal = tips[0]
		help = tips[1]
	if rain.inside and not busy:
		var tips := rain.overlay(h)
		goal = tips[0]
		help = tips[1]
	if dial.inside and not busy:
		var tips := dial.overlay(h)
		goal = tips[0]
		help = tips[1]
	if loom.inside and not busy:
		var tips := loom.overlay(h)
		goal = tips[0]
		help = tips[1]
	if opal.inside and not busy:
		var tips := opal.overlay(h)
		goal = tips[0]
		help = tips[1]
	if foundry.inside and not busy:
		var tips := foundry.overlay(h)
		goal = tips[0]
		help = tips[1]
	if ridge.inside and not busy:
		var tips := ridge.overlay(h)
		goal = tips[0]
		help = tips[1]
	if sunpress.inside and not busy:
		var tips := sunpress.overlay(h)
		goal = tips[0]
		help = tips[1]
	if fjord.inside and not busy:
		var tips := fjord.overlay(h)
		goal = tips[0]
		help = tips[1]
	if coast.inside and not busy:
		var tips := coast.overlay(h)
		goal = tips[0]
		help = tips[1]
	if organ.inside and not busy:
		var tips := organ.overlay(h)
		goal = tips[0]
		help = tips[1]
	if gale.inside:
		if busy:
			var raised: int = s.Wind.count(s)
			goal = "Gale Reach   •   %d / 18 towers"%raised
			help = "Fit pairs from the drive toward the rotor"
			if raised==s.Wind.SIZE: help = "The ridge is turning   •   Windglass Hall is open"
			elif gale.wide and s.Wind.active(s): help = "Following the lift on tower %d"%(raised+1)
		else:
			var tips := gale.overlay(h)
			goal = tips[0]
			help = tips[1]
	if ice.inside and not busy:
		var tips := ice.overlay(h)
		goal = tips[0]
		help = tips[1]
	if atlas.inside and not busy:
		var tips := atlas.overlay(h)
		goal = tips[0]
		help = tips[1]
	if arcade.inside and not busy:
		var tips := arcade.overlay(h)
		goal = tips[0]
		help = tips[1]
	if hive.inside and not busy:
		var tips := hive.overlay(h)
		goal = tips[0]
		help = tips[1]
	if garden.inside and not busy:
		var tips := garden.overlay(h)
		goal = tips[0]
		help = tips[1]
	if lathe.inside and not busy:
		var tips := lathe.overlay(h)
		goal = tips[0]
		help = tips[1]
	if bridge.inside and not busy:
		var tips := bridge.overlay(h)
		goal = tips[0]
		help = tips[1]
	if yard.inside and not busy:
		var tips := yard.overlay(h)
		goal = tips[0]
		help = tips[1]
	if mill.inside and not busy:
		var tips := mill.overlay(h)
		if tips.size()>2: suggested = tips[2]
		goal = tips[0]
		help = tips[1]
	var preview_link: bool = target>=0 or (not aiming and held<0 and (detail or hovered==i) and not level and N.ready(s,i))
	var neighbor := freight_neighbor(s) if not busy and held<0 and not freight_drag else -1
	if neighbor>=0: draw_freight_sign(h,neighbor)
	var fork_comparison: bool = show_fork and not preview_link and (aiming or hint_age<=0)
	if fork_comparison:
		update_fork(s)
		if held<0 and not fork_lifts.is_empty():
			recommend_main = s.drive
			recommend_slot = 1 if s.couplings[4]!=1 else 0
		elif fork_needs_reduction(): suggested = N.Shift.REDUCTION
	h.panel(22,698,1236,89,h.INK,h.EDGE,20)
	var latch_view: bool = live>=0 and live==i and selected==live and detail and not following and not busy and level<2 and s.north_left>0 and (s.latch_work>0 or assist.available(game))
	var choosing_latch: bool = latch_view and assist.held and s.latch_ready()
	var rescue: bool = not following and not busy and assist.offer_shift(game)
	if rescue or (not busy and not following and assist.showing_result(game)):
		assist.draw_board(h,rescue)
	elif not busy and not assist.held and not game.controls_open and not h.production.opened:
		var source_site := unfinished_source(s)
		if source_site>=0: draw_source(h,source_site)
		elif return_site>=0 and return_site==live: assist.draw_work_shift(h)
	if rescue or h.hits.has("work_shift"):
		suggested = N.Shift.NONE
		recommend_main = timing.fast!=s.drive
		recommend_slot = timing.slot if timing.slot!=s.couplings[4] else 0
	if latch_view and (not rescue or s.latch_ready() or assist.blocked_by(s)<0): draw_latch(h,i)
	if live==i and not following and return_site<0:
		var hand = assist.timing
		if detail and not busy and recovery==N.Shift.NONE and hand.sample_age>0 and hand.saved>=.05 and hand.same_stage(s):
			var x := 550 if latch_view and s.latch_ready() else (312 if latch_view else 34)
			h.panel(x,681,242,22,h.INK,h.MINT,9)
			h.label(x,697,"Hand drive   •   "+h.duration_text(hand.saved)+" saved",15,h.MINT,false,242)
		var saving: bool = s.north_left==0
		var progress: float = s.brass/N.price(s,i) if saving else N.fraction(s,i)
		if s.north_delivery>=0:
			progress = minf(progress,maxf(0.,s.freight_progress(s.north_delivery)))
		h.draw_rect(Rect2(375,769,530,4),h.EDGE)
		h.draw_rect(Rect2(375,769,530*progress,4),h.GOLD if saving else h.MINT)
		var change := N.change_at(s,i)
		if not saving and change>0 and s.north_left>change+1e-8:
			h.draw_rect(Rect2(374+530*(1-change/N.work(s,i)),766,3,10),h.GOLD)
	if open:
		for slot in [1,2]:
			var x: int = 34+139*(slot-1)
			var chosen: bool = s.couplings[4]==slot
			var preview: Vector2
			var speed: String
			var hover: String
			var stalled := false
			if relay_plans:
				var plan: Vector4 = relay_plans[slot]
				chosen = s.Beacons.High.Stars.Aurora.selected(s,relay_plans)==slot
				preview = Vector2(plan.y,plan.z)
				stalled = not is_finite(plan.w)
				speed = "Stall" if stalled else "%.1f s"%plan.w
				hover = "%.1f N·m required   •   %.1f N·m available"%[plan.x,plan.y]
				if s.governor: hover += "   •   A for manual"
			else:
				preview = N.forecast(s,slot)
				stalled = preview.y<=0.
				speed = "Stall" if stalled else h.rpm_text(preview.y)
				hover = "Without spring boost   •   %.2f N·m maximum   •   %s"%[preview.x,speed+" at this load" if not stalled else "Too heavy"]
			var label := "1  Reduction" if slot==1 else "2  Overdrive"
			var recommend: bool = slot==recommend_slot or (slot==1 and suggested in [N.Shift.REDUCTION,N.Shift.BOTH])
			var edge: Color = h.GOLD if recommend else (h.MINT if chosen else h.EDGE)
			if choosing_latch:
				draw_latch_ratio(h,slot)
				continue
			h.panel(x,711,134,63,h.PANEL,edge,12,"reduction" if slot==1 else "overdrive")
			h.label(x,736,label,16,edge if chosen or recommend else h.WHITE,false,134)
			h.label(x,760,"%s N·m · %s"%[String.num(preview.x,2),speed],13,h.GOLD if stalled else h.FAINT,false,134)
			if Rect2(x,711,134,63).has_point(h.mouse):
				gear_hint = ""
				help = hover
		var torque := recommend_main or suggested in [N.Shift.TORQUE,N.Shift.BOTH]
		h.panel(1039,711,92,63,h.PANEL,h.GOLD if torque else h.EDGE,12,"main")
		h.label(1039,736,"Speed" if s.drive else "Torque",15,h.MINT,false,92)
		h.label(1039,760,"Shift [X]",13,h.GOLD if torque else h.FAINT,false,92)
		var cancel: bool = live>=0 and s.north_left==0
		h.panel(1139,711,105,63,h.PANEL,h.EDGE,12,"cancel" if cancel else "spring")
		h.label(1139,748,"Cancel plan" if cancel else "Wind [Space]",14,h.WHITE,false,105)
	var show_lift: bool = (selected==i if detail else hovered==i) and hint_age<=0 and not governor_hover
	var queue_drag := choosing_latch and dragging_latch(game) and pointer.x<600
	if not busy and not following and assist.approaching(game) and assist.selector.visible(s):
		assist.selector.footer(h)
	elif latch_view and not queue_drag and hoist_cam.visible(game):
		hoist_cam.draw(h)
	elif rescue and not queue_drag:
		assist.draw_shift(h)
	elif choosing_latch and dragging_latch(game):
		var target_slot := latch_target(game)
		var next_name: String = N.STAGES[level+1]
		var weighted: bool = latch_offer.weight>=0
		var x := 598 if weighted else 321
		var width := 1031-x
		goal = "Drop on a ratio to queue the "+next_name.to_lower()
		help = "Times include this lift   •   Pay at handoff"
		var outlook := "Lit assumes you start the beacon next" if level==0 else ""
		var tint: Color = h.FAINT
		if weighted:
			draw_latch_ratio(h,3)
			draw_latch_ratio(h,4)
			help = "Delivered weight   •   No extra brass" if not latch_offer.weight else "Weight costs "+h.amount(latch_offer.weight)+" extra at handoff"
		if target_slot:
			if target_slot>2:
				var best := minf(latch_offer.times.x,latch_offer.times.y)
				var eta: float = latch_offer.times[target_slot-1]
				if is_finite(eta) and is_finite(best) and best>eta:
					help = next_name+" "+h.duration_text(best-eta)+" faster   •   "+("Free" if not latch_offer.weight else "+"+h.amount(latch_offer.weight)+" brass")
			goal = "Release for "+next_name+" with "+h.PAIRS[(target_slot-1)%2]
			if target_slot>2: goal += " + weight"
			if s.latched_slot==target_slot: goal = "Release to cancel queued "+next_name
			elif target_slot>2 and latch_offer.shortfall: goal = "Short on brass   •   Plan unchanged"
			elif not is_finite(latch_offer.times[target_slot-1]): goal = "Would stall   •   Plan unchanged"
			var index := target_slot-1
			if s.latched_slot==target_slot or not is_finite(latch_offer.times[index]):
				outlook = ""
			elif not is_finite(latch_offer.lit[index]):
				var action: String = N.ACTIONS[latch_offer.shift[index]]
				outlook = "Beacon stalls   •   "+(action if action else "Change gears")+" after tower"
				tint = h.CORAL
			else:
				var balance: String = h.amount(latch_offer.balance[index])+" brass left"
				outlook = ("If beacon next" if level==0 else "When lit")+"   •   "+balance
				if latch_offer.gap[index]>=1.:
					outlook = "Beacon short "+h.amount(latch_offer.gap[index])+"   •   Wait included"
					tint = h.GOLD
			var alternate: float = latch_offer.alternate[index]
			var lit: float = latch_offer.lit[index]
			if s.latched_slot!=target_slot and is_finite(alternate) and alternate+1.<lit and latch_offer.gap[index]<1.:
				var pair: String = h.PAIRS[latch_offer.ratio[index]-1]
				outlook = "Then "+pair+" for beacon   •   Lit in "+h.duration_text(alternate)
				tint = h.MINT
		h.label(x,725 if outlook else 731,goal,17 if weighted else 19,h.GOLD,true,width)
		h.label(x,744 if outlook else 756,help,15,h.WHITE,false,width)
		if outlook: h.label(x,763,outlook,15,tint,false,width)
	elif governor_hover and live>=0 and recovery==N.Shift.NONE and held<0 and not assist.held:
		draw_governor(h,s,live)
	elif offering and focus_link>=0:
		draw_link_choice(h,focus_link,aiming,"crank pin" if selected in N.PRESSES else "blue lamp")
	elif offering and not parcel and not exits.is_empty() and workshop_gears(game,exits[0]):
		var handle := "crank pin" if selected in N.PRESSES else "blue lamp"
		if selected in N.PRESSES and not workshop_ready(s): handle = "checked valve"
		h.label(321,723,"Drag the "+handle+" to a gear to build the bridge",18,h.GOLD,true,710)
		h.label(321,747,"Reduction for torque   •   Timed shift runs Overdrive until the bridge seats",16,h.MINT,false,710)
		h.label(321,771,"Drop on the name to keep gearing   •   Times include saving and both lifts",15,h.FAINT,false,710)
	elif shipping and not governor_hover:
		var dest: int = N.SUPPLIES[selected]
		var fare: int = sites[selected].tram.fare()
		var handle := "crank pin" if selected in N.PRESSES else "blue lamp"
		var prompt := "Drag the "+handle+" to ship"
		if not exits.is_empty(): prompt += " or build a bridge"
		if parcel:
			prompt = "Release to book the next cart" if held>=0 else "Click to inspect the cable   •   Drag the "+handle+" to ship"
			if s.brass<fare:
				var action := "Hold until teal, then release" if held>=0 else "Click the parcel to inspect"
				prompt = "Need "+h.amount(ceili(fare-s.brass))+" more brass   •   "+action
		elif held>=0: prompt = "Drop on the parcel to ship   •   Release off the signs to cancel"
		var cargo: String = Tram.CARGO[selected]+" for "+N.NAMES[dest]
		if N.needs_weight(s,dest): cargo += "   •   "+("Tower weight" if dest%2 else "Lens weight")
		cargo += "   •   "+h.amount(fare)+" brass"
		if held<0 and not parcel:
			if primer.timer>0: cargo = primer.message
			elif polish.timer>0: cargo = polish.message
		h.label(321,731,cargo,20,h.GOLD,true,710)
		h.label(321,756,prompt,16,h.WHITE,false,710)
	elif offering and (aiming or pin_hover):
		h.label(321,731,"Drag to a district to lay its bridge",20,h.GOLD,true,710)
		h.label(321,756,"Release outside the names to cancel   •   Esc for the kingdom map",16,h.WHITE,false,710)
	elif tower_pin(game,held) and (socket_at(game,held) or not N.can_balance(s,held)):
		var socket := socket_at(game,held)
		var prompt := "Drop on a gear to shift and start   •   Return to center to cancel"
		if socket:
			if is_finite(tower_times[socket-1]):
				var verb := "start" if s.brass>=N.price(s,held) else "reserve"
				prompt = "Release to fit "+("Reduction" if socket==1 else "Overdrive")+" and "+verb+"   •   Center to cancel"
			else:
				prompt = "Would stall   •   Release to cancel   •   "+("Press X for Torque" if s.drive else "Try Reduction")
		elif standard_pull(game,held): prompt = "Release for current gears   •   Center to cancel"
		h.label(321,731,goal,20,h.GOLD,true,710)
		h.label(321,756,prompt,16,h.WHITE,false,710)
	elif press_view and recovery==N.Shift.NONE and not governor_hover:
		primer.footer(h,offering)
	elif mint_view and recovery==N.Shift.NONE and not governor_hover:
		polish.footer(h,offering)
	elif gear_hint and return_site<0 and not governor_hover and hint_age<=0:
		h.label(321,719,goal,18,h.WHITE,true,710)
		h.label(321,740,gear_hint,16,h.GOLD,false,710)
		h.label(321,759,help,15,h.FAINT,false,710)
	elif comparing:
		compare_branches(h,s)
	elif preview_link and not busy and live<0 and not governor_hover and (aiming or hint_age<=0):
		draw_link_choice(h,i,aiming)
	elif fork_comparison and not governor_hover:
		draw_fork(h)
	elif (held==i or show_lift) and N.can_balance(s,i):
		draw_lift_choice(h,i)
	else:
		var warning := recovery!=N.Shift.NONE
		h.label(321,731,hint if hint_age>0 and held<0 and not warning and not chart.visible(self,s) else goal,21,h.GOLD,true,710)
		if warning:
			help = running_tip(h,live) if h.hits.has("work_shift") else N.advice(s)
			if assist.available(game):
				var load: float = N.force(s,live)
				var motor: float = s.shaft_capacity(s.drive)/s.gearing(s.couplings[4])
				var action: String = N.ACTIONS[recovery]
				if assist.held and assist.lens(game) and assist.blocked_by(s)>=0:
					help = "Stalled even with full hand torque   •   "+action
				elif motor<=load and motor+assist.torque(s)>load:
					help = "Hand carrying the load   •   "+action+" for steady power"
				elif motor<=load and motor+2*s.HAND_TORQUE>load:
					help = action+"   •   "+assist.instruction(game)+" to help"
		h.label(321,756,help,16,h.GOLD if warning else h.FAINT,false,710)
	Input.set_default_cursor_shape(Input.CURSOR_DRAG if sunline.held>=0 or hours.held>=0 or weir.held>=0 or road.held>=0 or engraver.held>=0 or choir.held>=0 or span.held>=0 or gallery.held>=0 or junction.held>=0 or highlift.held>=0 or rain.held>=0 or dial.held>=0 or loom.held>=0 or opal.held>=0 or foundry.held>=0 or pawl_index>=0 or ridge.held>=0 or sunpress.held>=0 or fjord.held>=0 or coast.held>=0 or cutter.held>=0 or organ.held>=0 or gale.held>=0 or ice.held>=0 or atlas.held>=0 or arcade.held>=0 or hive.held>=0 or garden.held>=0 or lathe.held>=0 or bridge.held>=0 or yard.held>=0 or mill.holding or works_ui.weight>=0 or works_ui.page>=0 or music.dragging or die_source>=0 or primer.down or polish.down or chart.leaf_press>=0 or chart.held>=0 or freight_drag or fitting or held>=0 or assist.held else (Input.CURSOR_POINTING_HAND if (not busy and (cargo_hit(game,h.mouse) or bridge.hand_hit(game,h.mouse))) or (parcel or pin_hover or assist.hub_hit(game,h.mouse) or (assist.available(game) or assist.approaching(game)) and assist.can_grip(game,h.mouse)) or primer.hit(game,h.mouse) or polish.hit(game,h.mouse)>=0 or polish.can_park(game,h.mouse) or chart.can_start(game,h.mouse) or chart.slot_at(game,h.mouse)>=0 or h.target(h.mouse)!=null or selector or lift or (not busy and (bench_at(game,h.mouse) or sun_handle(game,h.mouse))) or hovered>=0 or cable>=0 or (neighbor>=0 and freight_sign(game,neighbor).has_point(h.mouse)) else Input.CURSOR_ARROW))

# Refresh the visible forecast four times per second and immediately
# when its target, funding status, gears or governor change.
var district_preview
var quote_age := 0.0
var quote_key := []

var fork_routes := []
var fork_lifts := []

func update_fork(s):
	var key := ["fork",s.get_instance_id(),s.motor_torque(),s.dawn_return,s.brass>=N.price(s,1),s.bridge_gears.duplicate(),s.precision_mask,s.drive,s.couplings[4],s.governor,s.queued_winds,s.reserve>0,s.planned_job(),s.jobs.size()]
	if quote_age>0 and quote_key==key: return
	fork_routes = [s.northern_route([1,2]),s.northern_route([2,1])]
	fork_lifts.clear()
	# Only offer a shared shift if it helps whichever district the player
	# chooses. Include saving for the tower and beacon in both forecasts.
	if s.drive or s.couplings[4]!=1:
		var plan = s.simulation_copy()
		plan.dawn_return = false
		for site in [1,2]:
			var q = plan.district_quote(site,false,1)
			if q.finish+2.0>=fork_routes[site-1].first_light:
				fork_lifts.clear()
				break
			fork_lifts.append(q)
	quote_key = key
	quote_age = 0.25

func fork_needs_reduction() -> bool:
	for q in fork_routes:
		if q.shift!=N.Shift.REDUCTION or q.reduced_capacity<=q.stall_load: return false
	return fork_routes.size()==2

func draw_fork_lifts(h):
	var s = h.game.state
	var action := "Shift to Torque" if s.couplings[4]==1 else ("Fit Torque + Reduction" if s.drive else "Fit Reduction")
	h.panel(321,711,236,63,h.PANEL,h.GOLD,12,"fork_torque")
	h.game.dawn.pair_mark(h,Vector2(348,742),1,h.GOLD)
	h.label(369,736,action,15,h.GOLD,true,184)
	h.label(369,759,"%.1f → %.1f N·m   •   Free"%[N.lift_capacity(s,s.couplings[4]),fork_lifts[0].dawn_capacity],14,h.WHITE,false,184)
	for column in 3:
		h.label(568+column*154,720,["Tower load","Current gears","After shift"][column],14,h.FAINT,false,154)
	for row in 2:
		var q = fork_routes[row]
		var y := 744+24*row
		var color: Color = h.GOLD if not row else h.MINT
		h.label(568,y,"%s   %.1f N·m"%[N.NAMES[row+1],fork_lifts[row].dawn_load],15,color,false,154)
		h.label(722,y,h.duration_text(q.first_light) if is_finite(q.first_light) else "Stall",16,color,false,154)
		h.label(876,y,h.duration_text(fork_lifts[row].finish),16,color,true,154)

func draw_fork(h):
	if held<0 and not fork_lifts.is_empty():
		draw_fork_lifts(h)
		return
	var mint = fork_routes[1]
	if not is_finite(mint.weighted_finish) or not is_finite(fork_routes[0].finish) or not is_finite(mint.finish):
		var title := "Drag from Dawn Gate   •   Estimate for both beacons"
		if fork_needs_reduction(): title = "Press 1 for Reduction   •   Torque must exceed the load"
		h.label(321,724,title,18,h.WHITE,true,710)
		h.label(321,747,fork_reward(h,1),16,h.GOLD,false,710)
		h.label(321,770,fork_reward(h,2),16,h.MINT,false,710)
		return
	# All times are cumulative from now. The optional weight goes on
	# the Forge tower, so only its second leg changes.
	var title_line := "Drag from Dawn Gate" if held<0 else "Drop on a cog or district"
	h.label(339,718,title_line,17,h.WHITE,true)
	h.label(606,718,"First lit",14,h.FAINT,false,128)
	h.label(737,718,"Both lit",14,h.FAINT,false,128)
	h.label(870,718,"Brass left",14,h.FAINT,false,132)
	for row in 3:
		var q = fork_routes[0] if row==0 else mint
		var color: Color = h.GOLD if row==0 else h.MINT
		var title := "Forge first" if row==0 else "Mint first"
		if row==2: title = "Mint first + %s Forge weight"%h.amount(N.weight_cost(1))
		var y := 738+row*20
		h.label(339,y,title,16,color)
		h.label(606,y,h.duration_text(q.first_light),16,color,false,128)
		h.label(737,y,h.duration_text(q.weighted_finish if row==2 else q.finish),16,color,false,128)
		h.label(870,y,h.balance(q.weighted_balance if row==2 else q.balance),16,color,false,132)

func fork_reward(h, i: int) -> String:
	var q = fork_routes[i-1]
	var line: String = N.NAMES[i]+" first"
	if is_finite(q.finish):
		return line+"   •   ~"+h.duration_text(q.finish)+"   •   "+h.amount(q.balance)+" brass left"
	if q.stalled_stage<0: return line+"   •   Finish current job first"
	if fork_needs_reduction() and q.stalled_site==i:
		var stage: String = N.NAMES[q.stalled_site]+" "+N.STAGES[q.stalled_stage].to_lower()
		return "%s stalls   •   %.1f N·m load   •   %.1f → %.1f N·m available"%[stage,q.stall_load,q.stall_capacity,q.reduced_capacity]
	return line+"   •   "+N.NAMES[q.stalled_site]+" "+N.STAGES[q.stalled_stage].to_lower()+" stalls   •   "+N.ACTIONS[q.shift]

func link_summary(h, q, i: int, s) -> String:
	var line := "All 3 steps   •   %s brass total"%h.amount(q.total)
	if is_finite(q.finish):
		line += "   •   Lit in "+h.duration_text(q.finish)
		if not q.slot: return line+"   •   %s left"%h.amount(q.balance)
	elif q.stalled_stage>=0:
		var stop: String = "Lens" if q.stalled_stage==2 and i>=3 else N.STAGES[q.stalled_stage]
		line += "   •   "+stop+" stalls"
		if q.stall_load>0:
			var fmt: String = h.torque_format(q.stall_capacity,q.stall_load)
			line = "%s total   •   %s stalls   •   %s available vs %s N·m load"%[h.amount(q.total),stop,fmt%q.stall_capacity,fmt%q.stall_load]
		if not q.slot: return line+"   •   "+N.ACTIONS[q.shift]
	if q.slot:
		var keys := PackedStringArray()
		if q.speed_gear!=s.drive: keys.append("X")
		if q.slot!=s.couplings[4]: keys.append(str(q.slot))
		line += "   •   %s → %s"%[" then ".join(keys),h.duration_text(q.alternative)]
	return line

func draw_link_choice(h, i: int, aiming: bool, handle := ""):
	var s = h.game.state
	var cost := N.price(s,i)
	var paid: bool = s.brass>=cost
	var pair: int = h.game.dawn.socket(h.game,i,pointer) if aiming else 0
	if not aiming and handle and workshop_gears(h.game,i):
		pair = h.game.dawn.socket(h.game,i,h.mouse)
	if pair:
		h.game.dawn.draw_choice(h,i,pair,"" if aiming else handle)
		return
	var key := [i,0,s.drive,s.couplings[4],s.governor,paid,s.queued_winds,s.reserve>0,s.planned_job(),s.jobs.size()]
	if quote_age<=0 or quote_key!=key:
		district_preview = s.district_options(i)
		quote_key = key
		quote_age = 0.25
	var q = district_preview
	var source_name: String = "the Sun" if i==0 else N.NAMES[N.PARENT[i]]
	if handle: source_name = "the "+handle
	var action := "Drag from "+source_name+" to link for"
	if aiming: action = "Release to pay"
	var headline := "%s   •   %s %s brass   •   Load %.0f → %.0f N·m"%[N.NAMES[i],action,h.amount(cost),N.PAIR_LOAD,N.HUB_LOAD]
	if aiming and not paid:
		headline = "%s   •   Release to reserve   •   %s brass short   •   Load %.0f → %.0f N·m"%[N.NAMES[i],h.amount(ceili(cost-s.brass)),N.PAIR_LOAD,N.HUB_LOAD]
	var summary := link_summary(h,q,i,s)
	var reward: String = q.reward if q.reward else N.reward(s,i)
	var caption := "After shifting" if q.slot and not is_finite(q.finish) else "Beacon reward"
	var color: Color = h.MINT if is_finite(q.finish) else h.GOLD
	if not is_finite(q.finish) and q.stalled_stage<0:
		headline = N.NAMES[i]+"   •   Finish the current job first"
	h.label(321,722,headline,18,h.GOLD,true,710)
	h.label(321,746,summary,16,color,false,710)
	var result := caption+"   •   "+reward
	if is_finite(q.weighted_finish):
		result = "%s   •   Pull left at tower for %s weight   •   Lit in %s"%[N.beacon_gain(s,i),h.balance(N.weight_cost(i)),h.duration_text(q.weighted_finish)]
	h.label(321,771,result,16,h.WHITE,false,710)

var weight_wait := INF
var lift_eta := Vector2(INF,INF)
var light_eta := Vector2(INF,INF)
var lift_shifts := [N.Shift.NONE,N.Shift.NONE]
var beacon_hint := ""
var beacon_shift := N.Shift.NONE

# Keep this cache separate from the running shift recommendation so
# hovering does not evict either forecast every frame.
var governor_age := 0.
var governor_key := []
var governor_times := Vector2.INF

func draw_governor(h,s,site: int):
	var key := [site,s.north[site],s.north_left>0,s.north_delivery,s.drive,s.couplings[4],s.governor,s.queued_winds,s.reserve>0,N.force(s,site)]
	if key!=governor_key or governor_age<=0:
		governor_times = s.governor_comparison()
		governor_key = key
		governor_age = .25
	var drive := "Reduction" if s.couplings[4]==1 else "Overdrive"
	var fixed: String = h.duration_text(governor_times.x) if is_finite(governor_times.x) else "stalls"
	var auto: String = h.duration_text(governor_times.y) if is_finite(governor_times.y) else "stalls"
	var caption := "%s %s   •   Time to finish"%[N.NAMES[site],N.STAGES[s.north[site]].to_lower()]
	var action := "A for manual" if s.governor else "A to enable"
	h.label(321,731,caption,21,h.GOLD,true,710)
	h.label(321,756,"Hold %s   %s     •     Governor   %s     •     %s"%[drive,fixed,auto,action],16,h.WHITE,false,710)

var timing

# The hand target and keyboard tip share the same four simulations.
func running_plan(s, i: int, fresh := false):
	var key := ["running",s.get_instance_id(),s.tower_cam,s.lens_cam,i,s.north[i],s.north_left>0,s.north_delivery,s.drive,s.couplings[4],s.governor,s.queued_winds,s.reserve>0,s.primed,s.burnished.duplicate(),N.balanced(s,i),N.force(s,i),s.stall_torque()]
	if fresh or quote_age<=0 or quote_key!=key:
		timing = s.north_timing()
		quote_key = key
		quote_age = .25
	return timing

func running_tip(h, i: int) -> String:
	var s = h.game.state
	running_plan(s,i)
	if not timing.worth_shifting(): return ""
	var keys := PackedStringArray()
	if timing.fast!=s.drive: keys.append("X for Speed" if timing.fast else "X for Torque")
	if timing.slot!=s.couplings[4]: keys.append("1 for Reduction" if timing.slot==1 else "2 for Overdrive")
	var tip := "Press "+", then ".join(keys)+"   •   Finish in "+str(h.duration_text(timing.best))
	if is_finite(timing.current): tip += " instead of "+h.duration_text(timing.current)
	return tip

func beacon_tip(h, i: int) -> String:
	var s = h.game.state
	var key := [i,2,s.drive,s.couplings[4],s.governor,s.brass>=N.price(s,i),s.queued_winds,s.reserve>0]
	if quote_age<=0 or quote_key!=key:
		var quote = s.beacon_quote(i)
		beacon_hint = "Pull up   •   "+N.reward(s,i)
		beacon_shift = quote.north_shift
		if beacon_shift!=N.Shift.NONE:
			var when := "Before the lens" if not s.governor else "Once the gears engage"
			if s.governor and s.couplings[4]==1 and beacon_shift in [N.Shift.REDUCTION,N.Shift.BOTH]:
				when = "After the automatic upshift"
			beacon_hint = "Pull up   •   "+when+"   •   "+N.ACTIONS[beacon_shift]
		elif is_finite(quote.seconds):
			beacon_hint += "   •   Lit in "+h.duration_text(quote.seconds)
			if s.couplings[4]==2:
				var trial = s.simulation_copy()
				trial.couplings[4] = 1
				var reduced: float = trial.beacon_quote(i).seconds
				if reduced+2.<quote.seconds:
					beacon_shift = N.Shift.REDUCTION
					beacon_hint = "Press 1 then pull up   •   Light in %s instead of %s"%[h.duration_text(reduced),h.duration_text(quote.seconds)]
		quote_key = key
		quote_age = 0.25
	return beacon_hint

func draw_lift_choice(h, i: int):
	var game = h.game
	var s = game.state
	var base := N.price(s,i)
	var total := base+N.weight_price(s,i)
	var source := N.supplier(i)
	var supplied := total==base
	var incoming: bool = not supplied and s.freight.has(source)
	var paid: bool = s.brass>=total
	var lens: bool = s.north[i]==2
	var standard := "Pull up" if lens else "Slide right"
	var key := [i,s.north[i],s.drive,s.couplings[4],s.governor,N.tooled(s,2),total,incoming,paid,s.brass>=base,s.queued_winds,s.reserve>0]
	if quote_age<=0 or quote_key!=key:
		for option in 2:
			var quote = s.lift_quote(i,option==1)
			if option: weight_wait = quote.ready
			lift_eta[option] = quote.seconds
			light_eta[option] = quote.finish
			lift_shifts[option] = quote.north_shift
		quote_key = key
		quote_age = 0.25
	var left: bool = held==i and weight_pull(game,i)
	var ordinary: bool = held==i and not left and standard_pull(game,i)
	var tip: String = N.NAMES[i]+"   •   Slide the pin to choose a lift"
	if left or ordinary:
		var balance: float = s.brass-(total if left else base)
		if left and balance<0 and incoming:
			tip = "Hold for brass or the %s delivery   •   Release when gold"%N.NAMES[source]
		elif left and balance<0 and is_finite(weight_wait):
			tip = "Hold left for %s more brass   •   Release when gold   •   Center to cancel"%h.balance(ceili(-balance))
		elif balance<0:
			tip = "Need %s more brass   •   %s for standard"%[h.amount(-balance),standard] if left else "Release to save up   •   %s brass short"%h.amount(-balance)
		elif lift_shifts[int(left)]!=N.Shift.NONE:
			var stop := "Lift stalls" if not lens and is_inf(lift_eta[int(left)]) else "Lens at 50%"
			tip = "%s   •   %s   •   %s brass left   •   Center to cancel"%[stop,N.ACTIONS[lift_shifts[int(left)]],h.amount(balance)]
		else:
			tip = "Release to fit   •   %s brass left   •   Center to cancel"%h.amount(balance)
	elif not paid and is_finite(weight_wait) and is_finite(light_eta.y):
		var gain := light_eta.x-light_eta.y
		if gain>0.5:
			var effect := "avoid a stall" if is_inf(gain) else "light the beacon %s sooner"%h.duration_text(gain)
			tip = "Wait %s, then slide left to %s"%[h.duration_text(maxf(0.1,weight_wait)),effect]
		elif gain < -0.5:
			tip = standard+" now to light the beacon %s sooner"%h.duration_text(-gain)
		else:
			tip = "Similar beacon times   •   "+standard+" to keep the brass"
	elif is_inf(lift_eta.x) and lift_shifts[0]!=N.Shift.NONE:
		tip = ("Standard lens at 50%   •   " if lens else "Standard lift   •   ")+N.ACTIONS[lift_shifts[0]]
		if paid and is_finite(lift_eta.y): tip += "   •   Or slide left"
	elif is_inf(light_eta.x) and is_inf(light_eta.y) and lift_shifts[0]!=N.Shift.NONE:
		tip = N.NAMES[i]+"   •   Beacon lens at 50%   •   "+N.ACTIONS[lift_shifts[0]]
	elif paid and is_finite(lift_eta.y):
		var gain := light_eta.x-light_eta.y
		if absf(gain)>0.5:
			var direction := "Slide left" if gain>0 else standard
			var effect := "avoid a stall" if is_inf(gain) else "light the beacon %s sooner"%h.duration_text(absf(gain))
			tip = "%s   •   %s to %s"%[N.NAMES[i],direction,effect]
		else: tip = N.NAMES[i]+"   •   Similar beacon times   •   "+standard+" to keep the brass"
	if not left and not ordinary:
		if supplied: tip = "%s weight delivered   •   Slide left to fit at no extra cost"%N.NAMES[source]
		elif incoming:
			var arrival := delivery_time(s,source)
			if is_finite(arrival):
				tip = "%s weight in %.1f s   •   Wait to save %s brass"%[N.NAMES[source],maxf(.1,arrival),h.amount(total-base)]
			else: tip = "Cable stopped   •   Shift to resume delivery"
		elif source>=0 and s.north[source]==3:
			tip = "Ship from %s before starting this lift to cover the weight"%N.NAMES[source]
	h.label(321,720,tip,15,h.WHITE,false,710)
	h.draw_line(Vector2(676,730),Vector2(676,774),h.EDGE,2)
	for weighted in [true,false]:
		var x := 324 if weighted else 681
		var cost := total if weighted else base
		var tint: Color = h.GOLD if weighted else h.MINT
		var pending: bool = left if weighted else ordinary
		if weighted and not paid: tint = h.FAINT
		if pending: h.draw_rect(Rect2(x+12,727,320,48),h.PANEL)
		var title := "← Counterweight   %s brass" if weighted else "Standard   %s brass →"
		if lens: title = "← Lens weight   %s brass" if weighted else "Standard   %s brass ↑"
		if weighted and supplied: title = "← Weight included   %s brass"
		if weighted and N.tooled(s,2): title = "← Mint weight   %s brass" if not supplied else "← Mint weight included   %s brass"
		h.label(x,746,title%h.balance(cost),17,tint,true,345)
		var seconds := lift_eta.y if weighted else lift_eta.x
		var light := light_eta.y if weighted else light_eta.x
		var result: String = "Lit in "+h.duration_text(light) if is_finite(light) else "Beacon stalls"
		var load := N.weight_load(i,N.tooled(s,2)) if weighted else (N.lens_load(i) if lens else N.force(s,i))
		var force_text := ("6 → " if lens else "")+String.num(load,2)+" N·m"
		var line := force_text+"   •   "+result
		if weighted and not paid:
			if is_finite(weight_wait):
				if not lens and is_inf(seconds): result = "Lift stalls"
				line = "%s   •   Wait %s   •   %s"%[force_text,h.duration_text(maxf(0.1,weight_wait)),result]
			else: line = "%s   •   %s short"%[force_text,h.amount(total-s.brass)]
		elif not lens:
			if is_finite(seconds):
				line = "%s   •   Lift in %s   •   %s"%[force_text,h.duration_text(seconds),result]
			else: line = "Stall   •   Need more than %.0f N·m"%load
		h.label(x,769,line,16,h.WHITE if pending else h.FAINT,false,345)

# Offer the exchange as soon as a workshop can be tuned. Both routes
# stay open while the player works on the other side of Dawn Gate.
func draw_exchange(h):
	var s = h.game.state
	if s.north[1]!=3 and s.north[2]!=3: return
	var paired := N.paired(s,1)
	var title := "Tune both to exchange tools"
	if paired:
		title = "Drag between the gear badges"
		if s.die_orders.has(1):
			var progress := N.die_progress(s,1)
			title = "Reverse the drag to switch tools" if progress==1. else "Cutting tools   •   %d%%"%floori(100*progress)
	h.panel(32,98,367,88,h.INK,h.EDGE,14)
	h.label(48,120,title,17,h.WHITE,true)
	for i in [1,2]:
		var y := 145 if i==1 else 173
		var color: Color = h.GOLD if i==1 else h.MINT
		if paired:
			var active := N.tooled(s,3-i)
			var name := "Forge → Mint" if i==1 else "Mint → Forge"
			var reward := "+50%/blank + weights" if i==1 else "+2 N·m at motor"
			h.label(48,y,name,15,color,true)
			h.label(175,y,reward,15,h.WHITE)
			if active: h.label(340,y,"Fitted",14,color,true)
			continue
		if s.north[i]!=3:
			h.label(48,y,"Light the "+N.NAMES[i]+" beacon",15,h.FAINT)
			continue
		var count := tool_counts(s,i)
		var id := "tune_forge" if i==1 else "tune_mint"
		var area := Rect2(40,y-19,350,27)
		h.hits[id] = area
		if area.has_point(h.mouse): h.draw_rect(area,h.PANEL)
		h.label(48,y,N.NAMES[i]+"   •   %d/%d"%[count.x,count.y],16,color,true)
		var job := "Prime valves" if i==1 else "Polish blanks"
		h.label(176,y,("Tuned" if count.x==count.y else job)+"   →",16,color)
