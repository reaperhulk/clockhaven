extends RefCounted
const D = preload("res://delta.gd")
const Pump = preload("res://delta_pump.gd")
const M = preload("res://metalwork.gd")
const U := Vector3.UP
const Z := Vector3.BACK
const X := Vector3.RIGHT
const OFFSET := Vector3(32,0,-6.4)
const BRASS := Color("e9b85d")
const BROWN := Color("965233")
const BLUE := Color("102b42")
const JADE := Color("18717a")
const AQUA := Color("70f3eb")
const MATERIAL := [Color("ffcf87"),Color("95e5ca"),Color("beabed")]
const PAINT := [Color("21b1bd"),Color("ec7339"),Color("9c79d9")]
const DECK := .42
const LINK := Rect2(802,464,423,49)
const UNDO := Rect2(814,552,183,41)
const CREW := Rect2(1006,552,200,41)
var root: Node3D
var fittings: MeshInstance3D
var line := []
var sites := []
var edges := {}
var inside := false
var wide := false
var focus := 0
const VALVE := 58
const GATES := Rect2(1004,170,204,39)
const VALVE_RADIUS := 17.
var crew_cache := {}
var crew_pump := -1
var valve_site := -1
var valve_on := false
var held := -1
var traced_inlet := -1
var pipe_previous := Vector2.ZERO
var return_site := -1
var source := -1
var target := -1
var prior := -1
var trained_rank := -1
var trained_until := 0
var feedback := ""
var until := 0
var mesh_cache := {}
var batches := []
var small_castings := {}

# A rhombic street grid bends the shoreline without changing pitch distances.
static func site(i: int) -> Vector3:
	var a: Vector2i = D.TILES[i]
	var p := Vector3.ZERO
	for j in absi(a.x):
		p += X.rotated(U,deg_to_rad(([-2.,4.,1.] if a.x>0 else [-4.,-1.,3.])[j]))*6.4*signi(a.x)
	for j in a.y:
		p -= Z.rotated(U,deg_to_rad([7.,-7.,-7.,7.,7.,-7.][j]))*6.4
	return p

static func odd(i: int) -> bool:
	return (D.TILES[i].x+D.TILES[i].y)%2!=0

static func lower(a: int) -> float:
	return 2*DECK if odd(a) else 0.

static func pivot(a: int,i: int,k: int) -> Vector3:
	return site(a)+(site(i)-site(a)).normalized()*(32+D.TEETH[k])*.05

func part(c,parent,key,make: Callable) -> MeshInstance3D:
	if not mesh_cache.has(key): mesh_cache[key] = make.call().bake()
	var node := MeshInstance3D.new()
	node.mesh = mesh_cache[key]
	node.material_override = c.metal
	parent.add_child(node)
	return node

func island(kind: int):
	var m := M.new()
	var color: Color = MATERIAL[kind]
	m.shell([[.13,-3.07,BRASS],[.51,-2.3,BLUE],[1.74,-1.71,JADE],[2.45,-1.46,BROWN],
		[2.71,-1.16,BRASS],[2.71,-.88,BLUE],[2.59,-.71,color.darkened(.51)],[2.52,-.55,BLUE],[2.49,-.51,BROWN]],12)
	m.disk(2.49,-.515,.04,BLUE,12,true)
	m.ring(1.88,2.44,-.475,.05,JADE.darkened(.34),12)
	m.ring(1.74,1.84,-.448,.1,BRASS,24)
	for j in 12:
		m.bar(j*TAU/12,1.91,2.35,.085,-.423,.05,color)
		m.bar(j*TAU/12,.35,1.76,.14,-.42,.14,BROWN)
	m.disk(.43,-.28,.41,BRASS,12,true)
	m.disk(.27,-.08,.24,BLUE,12,true)
	return m

func cap(rank: int):
	var m := M.new()
	var color: Color = PAINT[rank]
	m.disk(.85,.08,.16,BLUE,24,true)
	m.ring(.72,.91,.16,.066,BRASS,24)
	m.shell([[.74,.19,color],[.63,.67,BLUE],[.68,.82,BRASS],[.68,.97,BROWN],[.57,1.,BRASS]],12)
	m.disk(.57,1.,.048,BLUE,12,true)
	for j in 12:
		m.bar(j*TAU/12,.641,.708,.117,.449,.4,color if j%2 else AQUA)
	if rank==0:
		m.disk(.37,1.38,.72,JADE,16,true)
		m.disk(.44,1.77,.095,BRASS,16,true)
		m.ring(.12,.4,1.84,.093,AQUA,16)
		for j in 6:
			m.bar(j*PI/3,.37,1.08,.125,1.43,.45,color,.3)
			m.bar(j*PI/3,.955,1.1,.145,1.693,.075,BRASS,.3)
	elif rank==1:
		m.shell([[.54,1.,BROWN],[.446,1.39,color],[.52,1.46,BRASS],[.52,1.67,BLUE],[.3,1.82,BRASS],[.24,2.41,BROWN],[.356,2.47,BRASS],[.356,2.61,color],[.18,2.61,BRASS],[.18,2.3,BLUE]],12)
		for j in 8:
			m.bar(j*TAU/8,.46,.544,.124,1.28,.3,BRASS)
			m.bar(j*TAU/8,.52,.76,.28,1.566,.16,color)
	else:
		m.disk(.23,1.53,1.05,BRASS,16,true)
		m.disk(.36,2.06,.24,BLUE,16,true)
		m.shell([[.32,2.18,color],[.08,2.63,BRASS],[0.,2.76,AQUA]],12)
		for j in 5:
			m.bar(j*TAU/5,.18,1.33,.14,1.92,.105,BRASS)
			m.bar(j*TAU/5,.57,1.29,.33,2.01,.061,color,.16)
			m.bar(j*TAU/5,1.22,1.31,.32,2.06,.042,BRASS,.16)
	return m

func shoal(m,p: Vector3,r: float,height: float,color: Color,lean: Vector3,sides: int):
	var tip := p+U*height+lean
	for j in sides:
		var a := Z.rotated(U,j*TAU/sides)*r
		var b := Z.rotated(U,(j+1)*TAU/sides)*r
		var u := p.lerp(tip,.7)
		m.quad(p+b,p+a,u+a*.83,u+b*.83,color)
		m.quad(u+b*.83,u+a*.83,tip,tip,color.lightened(.22))

var ground := ShaderMaterial.new()
var drained := PackedFloat32Array()
var last_site := -1
var channels := []
var markers := []

# Reserve the whole swept area of each possible compound gear, including
# the 0.2 pitch shift on either side of a straight-through bearing.
func reserve_channels():
	for i in D.SIZE:
		for j in range(i+1,D.SIZE+1):
			if D.adjacent(j,i):
				channels.append((site(i)+site(j))*.5)

func clear_banks(p: Vector3,r: float) -> bool:
	for center in channels:
		if center.distance_squared_to(p)<(2.12+r)*(2.12+r): return false
	return true

# The turning shafts stay at pitch distance. Carve away the flats between
# them on the bisectors, leaving a narrow channel between neighbouring banks.
func terrace(m,i: int,rng: RandomNumberGenerator):
	var kind: int = D.SOIL[i]
	var p := site(i)
	var color: Color = [Color("eab77d"),Color("76b262"),Color("8476ad")][kind]
	var phase := rng.randf_range(0.,TAU)
	var near := []
	for j in D.SIZE+1:
		var v := site(j)-p
		if i!=j and v.length()<10.: near.append(v)
	var section := []
	var first: int = m.colors.size()
	for j in 24:
		var a := TAU*j/24.
		var ray := Z.rotated(U,a)
		var limit := 4.06
		for v in near:
			var dot: float = ray.dot(v)
			if dot>0.: limit = minf(limit,(v.length_squared()*.5-.83)/dot)
		var radius := minf(limit,3.13+.68*sin(a*2+phase)+.55*cos(a*3-phase)+rng.randf_range(-.27,.27))
		var r := ray*maxf(1.88,radius)
		section.append([p+r-U*1.71,p+r*.98-U*1.31,p+r*.91-U*1.25,p+r*.84-U*1.06,p+r*.8-U*1.01,p+r*.69-U*.87,p-U*.87])
	for j in section.size():
		var a: Array = section[j-1]
		var b: Array = section[j]
		var tones := [BLUE,color.lightened(.24),color.darkened(.46),color,color.darkened(.3),color.lightened(.13)]
		for k in 6:
			m.quad(a[k],a[k+1],b[k+1],b[k],tones[k].darkened(rng.randf_range(.0,.13)))
	for j in range(first,m.colors.size()):
		m.colors[j].a = i/255.

func reclaim(d: Dictionary,u: float,dirty: bool):
	var active: int = d.queue.front().site if d.queue else -1
	var value := smoothstep(0.,1.,u)
	if not dirty and active<0 and last_site==active and drained: return
	if dirty or last_site!=active or not drained:
		drained.resize(D.SIZE)
		drained.fill(0.)
		for i in d.order: drained[i] = 1.
		last_site = active
	if active>=0: drained[active] = value
	ground.set_shader_parameter("drained",drained)

# Follow the outermost station on each ray. Smooth only the gaps between
# adjacent bays, leaving the mouths of the inlets open.
func coast_radii(core: Vector3) -> PackedFloat32Array:
	var radii := PackedFloat32Array()
	radii.resize(180)
	for i in D.SIZE:
		var center := site(i)-core
		center.y = 0.
		for j in radii.size():
			var ray := Z.rotated(U,j*TAU/radii.size())
			var dot := ray.dot(center)
			var square := 5.45*5.45-center.length_squared()+dot*dot
			if dot>0. and square>=0.:
				radii[j] = maxf(radii[j],dot+sqrt(square))
	for pass_index in 6:
		var a := radii.duplicate()
		for j in radii.size():
			radii[j] = maxf(a[j],.5*(a[j-1]+a[(j+1)%a.size()]))
	return radii

func lagoon(c):
	# One tidal basin with a radial shelf, a basalt lip and a bank of
	# prisms. Leave an inlet on the south side for the drive from Hall.
	var water := M.new()
	var shore := M.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 321
	var core := -Z*21.6-U*1.339
	var rim := []
	var radii := coast_radii(core)
	for i in radii.size():
		var a := TAU*i/radii.size()
		var ray := Z.rotated(U,a)*radii[i]
		var swell := 1.+.018*sin(5*a+.55)+.013*cos(13*a)+rng.randf_range(-.016,.016)
		var p := core+ray*swell
		var high := rng.randf_range(.25,.62)
		if p.z>-.8: high = .045
		rim.append([p, p+ray*.019+U*high, p+ray*.047+U*high*.66,
			p+ray*.061-U*rng.randf_range(.5,1.25),p-ray*.04-U*rng.randf_range(1.6,3.)])
		var outlet := false
		for id in [31,33,35]:
			var port := site(id)
			if p.z<port.z and absf(p.x-port.x)<3.4: outlet = true
		if i%2==0 and p.z< -2. and not outlet:
			var pt := p+ray*.028
			for j in rng.randi_range(1,4):
				var v := ray.normalized().rotated(U,rng.randf_range(-.9,.9))
				var foot := pt+v*rng.randf_range(.05,.97)
				shoal(shore,foot-U*.6,rng.randf_range(.24,.74),rng.randf_range(1.,2.67),[BLUE,JADE,Color("458689")][j%3],v*.31,6)
	for j in rim.size():
		var a: Array = rim[j-1]
		var b: Array = rim[j]
		var start := water.colors.size()
		water.quad(core,b[0],a[0],core,Color.BLACK)
		water.colors[start+1] = Color.WHITE
		water.colors[start+2] = Color.WHITE
		for k in 4:
			var color: Color = [Color("406675"),BRASS,Color("1c4054"),BLUE][k]
			shore.quad(a[k],b[k],b[k+1],a[k+1],color.darkened(rng.randf_range(.01,.26)))
	reserve_channels()
	var land := M.new()
	for i in D.SIZE:
		terrace(land,i,rng)
		var kind: int = D.SOIL[i]
		var p := site(i)
		# Crystals, rushes and rock spurs occupy diagonal gaps outside
		# the spindle streets. Every tip clears the swept tooth cylinders.
		for j in 4:
			if rng.randf()<.33: continue
			var v := Z.rotated(U,PI/4+j*PI/2+rng.randf_range(-.065,.065))
			var foot := p+v*rng.randf_range(3.34,3.85)-U*1.39
			for k in rng.randi_range(3,6):
				var out := v.rotated(U,k*2.4)
				var q := foot+out*(.17+.064*k)
				var h := rng.randf_range(.66,1.5)
				if not clear_banks(q+U*1.39,[.31,.24,.45][kind]): continue
				if kind==0:
					shoal(shore,q,.157,h,Color("82dddc") if k%2 else Color("efbf7c"),out*.15,5)
				elif kind==1:
					shoal(shore,q,.094,h*1.38,Color("369572") if k%2 else Color("98bd62"),out*.14,5)
				else:
					shoal(shore,q,.342,h*.81,Color("484365") if k%2 else Color("263b53"),out*.1,6)
	ground.shader = preload("res://terraces.gdshader")
	land.attach(root,ground)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://lagoon.gdshader")
	var pool = water.attach(root,mat)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shore.attach(root,c.metal)

func journal(kind: int):
	var m := M.new(true)
	if kind==0:
		m.disk(.183,.23,.91,BRASS,12,true)
		m.disk(.248,.705,.104,BLUE,8,true)
		m.disk(.12,.791,.104,BRASS,8,true)
	elif kind==1:
		m.disk(.207,.195,2.698,BRASS,16,true)
	else:
		var y := (kind-2)*DECK*2
		m.disk(.192,y*.5-.72,y+1.23,BROWN,12,true)
		m.disk(.396,-1.18,.23,BRASS,12,true)
	return m

func blank(kind: int):
	var m := M.new(true)
	var facets: int = [6,12,8][kind]
	m.shell([[1.3,-1.31,BLUE],[1.61,-.62,BLUE],[1.59,-.48,MATERIAL[kind].darkened(.64)],
		[1.4,-.32,BLUE],[1.54,-.305,BROWN]],facets)
	m.disk(1.54,-.24,.13,BLUE,facets,true)
	m.disk(1.213,-.16,.065,MATERIAL[kind].darkened(.37),12,true)
	m.disk(.93,-.09,.111,BLUE,12,true)
	for j in kind+1:
		m.bar((j-kind*.5)*.8,.28,.71,.16,.009,.084,MATERIAL[kind])
	return m

func clear_batches():
	for batch in batches:
		batch.enable(false)
		batch.free()
	batches.clear()
	small_castings.clear()

func batch_draws(map):
	clear_batches()
	var groups := {}
	# These parts share immutable mesh resources. Comparing the resources
	# avoids reading vertex arrays back during a clutch handoff.
	for edge in edges.values():
		for part in edge.root.find_children("*","MeshInstance3D",true,false):
			if not groups.has(part.mesh): groups[part.mesh] = []
			groups[part.mesh].append(part)
	for stamp in sites:
		if not stamp.visible: continue
		var blank = stamp.get_child(0)
		if not groups.has(blank.mesh): groups[blank.mesh] = []
		groups[blank.mesh].append(blank)
	batches = map.Instances.assemble(map,groups)
	# A row of short piles or aqueducts costs fewer triangles than one
	# detailed gear. Keep these grouped during street inspection as well.
	# The valve follows the pointer after this batch update in close view.
	for key in [22,23,30,31,32,39,40,42,60,61,98,102,106]:
		if mesh_cache.has(key): small_castings[mesh_cache[key]] = true

func build(map):
	var c = map.city
	root = c.group(map,Vector3.ZERO)
	lagoon(c)
	for j in 4:
		var marker := part(c,root,41,flow)
		marker.hide()
		markers.append(marker)
	var base = c.group(root,Vector3.ZERO)
	for j in 10:
		var p := -Z*3.2*(j-9) if j>=8 else X*3.2*(j-7)+Z*6.4
		line.append(map.wheel(root,p,32,c.BRASS if j%2 else c.COPPER))
		c.drum(base,p-U*.45,.23,.79,BRASS)
		c.box(base,p-U*.94-(X if j<8 else -Z)*1.6,Vector3(3.2,.31,.75) if j<8 else Vector3(.75,.31,3.2),JADE)
		if j<9:
			c.drum(base,p-U*.86,.55,.42,BLUE)
			c.drum(base,p-U*1.36,.09,.65,BROWN,.5)
	c.drum(line.back(),U*.26,.71,.44,JADE,.53,12)
	c.drum(line.back(),U*.55,.46,.18,BRASS,.37,12)
	for i in D.SIZE+1:
		var p := site(i)
		var kind: int = D.SOIL[i] if i!=D.GATE else 0
		if i==D.GATE:
			part(c,base,kind,island.bind(kind)).position = p
			continue
		var stamp = c.group(root,p)
		part(c,stamp,30+kind,blank.bind(kind))
		sites.append(stamp)
	map.Batch.bake_upright(base,c.metal)

func causeway():
	var m := M.new(true)
	m.bar(0.,-1.82,1.82,1.36,-1.02,.66,BLUE)
	m.bar(0.,-1.82,1.82,.96,-.626,.134,JADE)
	for side in [-1,1]:
		m.bar(side*PI/2,.51,.62,3.64,-.61,.23,BRASS)
		for j in 9:
			var start := m.vertices.size()
			m.bar(side*PI/2,.22,.52,.068,-.53,.06,BROWN)
			for k in range(start,m.vertices.size()): m.vertices[k].z += .18*(j-4)
	return m

# A diversion follows a separate watercourse beside the gear train.
# End fittings sit on piles so a neighbour can help while the bank rises.
func conduit():
	var m := M.new(true)
	m.bar(PI/2,.79,1.09,2.46,-.409,.217,JADE)
	m.bar(PI/2,.87,1.01,2.46,-.29,.04,AQUA)
	for side in [-1,1]:
		var start := m.vertices.size()
		m.bar(PI/2,.77,1.41,.045,-.225,.14,JADE)
		for j in range(start,m.vertices.size()): m.vertices[j].z += -1.16+.067*side
	for side in [-1,1]:
		var start := m.vertices.size()
		m.disk(.254,-.964,1.18,BLUE,8,true)
		m.disk(.27,-.39,.15,BRASS,8,true)
		for j in range(start,m.vertices.size()):
			m.vertices[j] += X*.94+Z*side*.97
	return m

# A flat gate slides sideways into the track on the downstream pile.
# Its top stays below the lowest gear face. The last flow marker
# stops short of the slot even with the wider discharge pulse.
func gate():
	var m := M.new(true)
	m.bar(PI/2,.786,1.094,.061,-.207,.116,BRASS)
	m.bar(PI/2,.84,1.04,.052,-.14,.018,BLUE)
	return m

func flow():
	var m := M.new(true)
	m.bar(PI/2,.743,1.137,.174,-.253,.083,AQUA)
	m.bar(PI/2,.759,1.121,.084,-.201,.026,BRASS)
	return m

func connect_site(map,job: Dictionary):
	var c = map.city
	var i: int = job.site
	var a: int = job.parent
	var k: int = job.pair
	var p := pivot(a,i,k)
	var v := site(i)-site(a)
	var y := lower(a)
	var group = c.group(root,Vector3.ZERO)
	var foundation = part(c,group,D.SOIL[i],island.bind(D.SOIL[i]))
	foundation.position = site(i)
	var crossing = part(c,group,39,causeway)
	crossing.position = (site(a)+site(i))*.5
	crossing.rotation.y = atan2(v.x,v.z)
	var pair = c.group(group,p+U*y)
	var hub = c.group(group,site(i))
	var lower_gear = map.wheel(pair,Vector3.ZERO,D.TEETH[k],c.COPPER)
	var upper_gear = map.wheel(pair,U*DECK,64-D.TEETH[k],c.BRASS)
	var output = map.wheel(hub,U*(y+DECK),32,c.COPPER)
	var drive = map.wheel(hub,U*lower(i),32,c.BRASS)
	part(c,pair,20,journal.bind(0))
	part(c,hub,21,journal.bind(1))
	var tier := 2+int(odd(a))
	part(c,group,20+tier,journal.bind(tier)).position = p
	var tower := part(c,hub,10+job.rank,cap.bind(job.rank))
	tower.position = U*1.54
	edges[i] = {"root":group,"pipes":[],"gates":[],"outlet":-1,"foundation":foundation,"crossing":crossing,
		"pair":pair,"hub":hub,"tower":tower,"lower":lower_gear,"upper":upper_gear,"output":output,"drive":drive,"angle":atan2(v.x,v.z),"teeth":D.TEETH[k],"axis":p,"y":y}
	sites[i].hide()

func sync(map,s):
	if not D.open(s):
		if drained:
			last_site = -1
			drained.clear()
		if root: root.hide()
		if batches: clear_batches()
		source = -1
		target = -1
		return
	D.init(s)
	if not root: build(map)
	root.position = map.organ.root.position+OFFSET
	root.show()
	var d: Dictionary = s.fleet.delta
	var n := D.count(s)+int(D.active(s))
	var dirty := n!=edges.size() or not batches
	if n<edges.size():
		clear_batches()
		for i in edges:
			edges[i].root.queue_free()
			sites[i].show()
		edges.clear()
	reclaim(d,D.progress(s),dirty)
	for marker in markers: marker.hide()
	var phi: float = map.organ.banks[3].rotation.y
	for j in 10:
		phi = map.city.mesh_phase(PI/2 if j<8 else PI,phi,32,32)
		line[j].rotation.y = fmod(phi,TAU)
	# Recover whole turns before crossing a non-unit ratio. Otherwise
	# the idler jumps a fraction of a tooth at each 2π wrap.
	var travel: float = s.Honey.travel(s)
	phi += TAU*roundf((travel-phi)/TAU)
	var phase := {D.GATE:phi}
	for j in n:
		var working := j==D.count(s)
		var job: Dictionary = d.queue.front() if working else d.links[d.order[j]]
		var i: int = job.site
		if not edges.has(i): connect_site(map,job)
		var edge: Dictionary = edges[i]
		if job.help and not edge.has("rod"):
			Pump.build(self,map.city,edge)
			dirty = true
		var dry: bool = job.help.is_empty() and job.has("pipe")
		while edge.pipes.size()<(1 if dry else job.help.size()):
			var helper := site(job.pipe if dry else job.help[edge.pipes.size()])
			var axis := site(i)-helper
			var pipe := part(map.city,edge.root,40,conduit)
			pipe.position = helper+axis*.5
			pipe.rotation.y = atan2(axis.x,axis.z)
			edge.pipes.append(pipe)
			var blade := part(map.city,edge.root,42,gate)
			blade.transform = pipe.transform.translated_local(-Z*1.16)
			edge.gates.append(blade)
			dirty = true
		if edge.outlet!=job.get("outlet",-1):
			edge.outlet = job.get("outlet",-1)
			for k in edge.pipes.size():
				var slide := .31 if edge.outlet==job.help[k] else 0.
				edge.gates[k].transform = edge.pipes[k].transform.translated_local(X*slide-Z*1.16)
		if working:
			for k in job.help.size():
				var pipe: MeshInstance3D = edge.pipes[k]
				for pulse in (2 if job.get("boost",false) else 1):
					var marker: MeshInstance3D = markers[k+pulse*2]
					marker.show()
					marker.scale.z = 1.7 if edge.outlet==job.help[k] else 1.
					marker.rotation.y = pipe.rotation.y
					var offset := fposmod(travel*D.ratio(job.rank)/PI+.5*pulse,1.)
					marker.position = pipe.position + pipe.basis.z*(.92-1.84*offset)
		var mid: float = map.city.mesh_phase(edge.angle,phase[job.parent],32,edge.teeth)
		var out: float = map.city.mesh_phase(edge.angle,mid,64-edge.teeth,32)
		phase[i] = out
		edge.phase = out
		edge.pair.rotation.y = fmod(mid,TAU)
		edge.hub.rotation.y = fmod(out,TAU)
		if edge.has("rod"): Pump.sync(edge,working and job.get("boost",false))
		var u := D.progress(s) if working else 1.
		edge.foundation.position.y = -1.18*(1.-smoothstep(0.,.44,u))
		edge.crossing.position.y = -.88*(1.-smoothstep(0.,.23,u))
		edge.tower.scale.y = .025+.975*smoothstep(0.,1.,u)

	if inside and inspecting(s):
		var pump: Dictionary = edges[focus]
		if not fittings: fittings = part(map.city,root,63,Pump.fittings)
		fittings.transform = Transform3D(Basis(U,pump.angle),pump.axis+U*pump.y)
		fittings.show()
	elif fittings: fittings.hide()
	if dirty: batch_draws(map)
	for batch in batches:
		batch.sync_group(inside and (not wide or small_castings.has(batch.multimesh.mesh)))

func inspecting(s) -> bool:
	return wide and D.auxiliary(s) and s.fleet.delta.queue[0].site==focus and edges.has(focus) and edges[focus].has("rod")

func handle(g,height := Pump.OPEN) -> Vector2:
	var e: Dictionary = edges[focus]
	return g.screen_point(e.valve.get_parent().to_global(Z*Pump.STEM+U*(height+Pump.KNOB)))

func stroke(g,p: Vector2) -> float:
	var direction := -1. if D.doubled(g.state) else 1.
	var top := handle(g)
	var bottom := handle(g,Pump.CLOSED)
	return clampf((p.y-g.north.start.y)*direction/maxf(1.,bottom.y-top.y),0.,1.)

func inspection(h,s) -> Array:
	var g = h.game
	var on := D.doubled(s)
	var current: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
	var state := "Both pumps" if on else "Bypass open"
	var action := "Lift the teal valve to bypass" if on else "Push the teal valve down to engage"
	if not on and current.z<=0.: action = "Stalled   •   Return to select 24 → 40"
	var quote := D.preview(s)
	var alt := "1×" if on else "2×"
	var label := "Preview   •   %s   •   %s   •   %.1f / %.1f N·m"%[alt,estimate(s,quote,true),quote.x,quote.y]
	var ink: Color = h.CORAL if quote.z<=0 else h.MINT
	h.panel(420,106,440,45,h.INK,ink,14)
	h.label(420,135,label,18,ink,true,440)
	var center: Vector2 = g.screen_point(edges[focus].valve.to_global(U*Pump.KNOB))
	h.ring(center,34,h.MINT)
	var dir := Vector2.UP if on else Vector2.DOWN
	g.north.arrow(h,center+dir*40.,center+dir*78.,h.MINT,false)
	if held==56:
		action = "Release to shift" if stroke(g,g.north.pointer)>=.62 else "Keep pulling up" if on else "Keep pushing down"

	var title := "%s   •   %.1f / %.1f N·m   •   %s"%[state,current.x,current.y,estimate(s,current,false)]
	return [title,action+"   •   V to return"]

func estimate(s,quote: Vector3,change: bool) -> String:
	var seconds := D.flow_time(s,quote.z,change)
	return "%d s"%ceili(seconds) if is_finite(seconds) else "stall"

func lever(g,job: Dictionary) -> Vector2:
	# Project the layshaft, keeping its drop zone clear of both hubs.
	var e: Dictionary = edges[job.site]
	return g.screen_point(root.global_position+e.axis+U*(e.y+1.21))

func pump_hint(h,s,job: Dictionary,current: Vector3,quote: Vector3,returning: bool) -> String:
	var g = h.game
	var on := D.doubled(s)
	var dest := lever(g,job)
	var tap: bool = held==VALVE and valve_site==job.site and valve_on==on
	var aim: bool = on_valve(g,g.north.pointer) if tap else held==job.site and dest.distance_to(g.north.pointer)<20.
	var tint: Color = h.MINT if on else h.GOLD
	if returning and not tap and not aim:
		h.draw_circle(dest,12,h.INK)
		h.cog(dest,10,tint)
	else:
		h.draw_circle(dest,15,h.INK)
		h.ring(dest,16,h.WHITE if aim else tint)
		h.label(dest.x-17,dest.y+5,"1×" if on else "2×",14,tint,true,34)
	if tap and not aim: return "Release to cancel"
	if aim and on and D.salvage(s)>0: return "Bypass loses %s brass   •   Drag gold to the arrow instead"%h.amount(D.salvage(s))
	if held!=job.site and not tap:
		if on:
			if D.screen_ready(job)<1.:
				return "Brass screen ready at %d%%   •   Keep both pumps running"%ceili(D.screen_ready(job)*100.)
			return "Tap 1× to bypass" if job.has("outlet") else "At 55%, drain with both pumps to collect brass"
		if quote.z<=0.: return "2× would stall   •   Keep one pump"
		if 2.*quote.z<=current.z: return "One pump finishes sooner"
		if not job.has("outlet") and D.progress(s)<.55:
			return "Tap 2×   •   Drain at 55%% for %s brass"%h.amount(D.price(job.site)/5)
		return "Tap 2× on the shaft to run both pumps"
	var before := estimate(s,current,false)
	var after := estimate(s,quote,true)
	return "%s   •   %s → %s   •   %.1f / %.1f N·m"%["Bypass" if on else "Both pumps",before,after,quote.x,quote.y]

func point(game,i: int) -> Vector2:
	return game.screen_point(root.global_position+site(i)+U*(1.63 if edges.has(i) else .24))

func hit(game,p: Vector2) -> int:
	for i in D.SIZE+1:
		if point(game,i).distance_to(p)<34: return i
	return -1

func card(k: int) -> Rect2:
	return Rect2(813,219+k*78,395,68)

func on_valve(game,p: Vector2) -> bool:
	var s = game.state
	if target>=0 or not D.auxiliary(s): return false
	var job: Dictionary = s.fleet.delta.queue.front()
	return edges.has(job.site) and edges[job.site].has("rod") and lever(game,job).distance_to(p)<=VALVE_RADIUS

func at_return(game,p: Vector2,site: int) -> bool:
	if return_site<0: return false
	if site==return_site: return true
	var s = game.state
	return D.active(s) and s.fleet.delta.queue[0].site==return_site and on_valve(game,p)

func tracing(s) -> bool:
	if held<0 or target>=0 or not D.active(s): return false
	var job: Dictionary = s.fleet.delta.queue[0]
	return held==job.site and not job.help and not job.has("pipe") and not D.gates(s) and D.progress(s)<.55

# With the inlet already linked, carrying the gear back along that
# shaft lays a return pipe. Crossing the site first avoids accidental
# orders when the direct line from the card runs over the inlet.
var fitting := false
var crossed_site := false
var crossed_source := false
var fit_until := 0
var fit_times := Vector3(INF,INF,INF)

func can_fit_pipe(s,k: int) -> bool:
	if k not in range(3) or target<0 or source<0 or D.active(s) or D.gates(s): return false
	if not D.possible(s,source,target) or D.rank_at(s,source)+k-1 not in range(3): return false
	return s.brass>=D.price(target) and not s.Honey.pending(s)

func fitting_times(s,k: int) -> Vector3:
	var times := Vector3(INF,INF,INF)
	if not can_fit_pipe(s,k): return times
	var base = s.simulation_copy()
	if not D.submit(base,source,target,k): return times
	for mode in 3:
		var trial = base.simulation_copy()
		if mode and not D.lay_pipe(trial,target,source,mode==2): continue
		times[mode] = trial.advance_station()
	return times

func fit_hint(h) -> Array:
	var g = h.game
	if Time.get_ticks_msec()>=fit_until:
		fit_times = fitting_times(g.state,held-40)
		fit_until = Time.get_ticks_msec()+250
	var twin := is_finite(fit_times.z) and fit_times.z<fit_times.y
	var inlet := point(g,source)
	var site_hub := point(g,target)
	var p: Vector2 = g.north.pointer
	var phase := fposmod(float(g.island.time),1.)
	pipe_arc(h,site_hub,inlet,h.MINT,phase)
	if crossed_source and twin: pipe_arc(h,inlet,site_hub,h.GOLD,phase)
	for i in 2:
		var pos := site_hub if i else inlet
		var tint: Color = h.GOLD if i else h.MINT
		h.draw_circle(pos,23,h.INK)
		h.ring(pos,24,tint)
		var label := "1×" if not i else "Fit"
		if i and crossed_source: label = "2×" if twin else "×"
		h.label(pos.x-22,pos.y+6,label,17,tint,true,44)
	var labels := PackedStringArray()
	for i in 3:
		var time := fit_times[i]
		labels.append(["Gear only","Pipe","Twin"][i]+" "+(h.duration_text(time) if is_finite(time) else "—"))
	var help := "Release on gold to fit   •   Slide to teal to add a pipe"
	if crossed_source:
		help = "Drop on teal for one pump   •   Return to gold for two" if twin else "Drop on teal for one pump   •   Twin needs more torque"
		if p.distance_to(site_hub)<34: help = "Release for twin pumps at 15%   •   Drain at 55%" if twin else "Release to cancel   •   One pump is faster"
	return ["   •   ".join(labels),help]

# A diversion and a Sluice crew both change torque on a moving shaft.
# Forecast through any pending drain or collection in both branches.
var change_key := []
var change_until := 0
var change_times := Vector2.ZERO
var change_load := 0.

func change_hint(h,s,inlet: int,donor := -1,receiver := -1) -> Array:
	var job: Dictionary = s.fleet.delta.queue.front()
	var key := [job.site,inlet,donor,receiver,D.load_at(s),s.Honey.gear(s),s.drive,job.has("reserve")]
	if key!=change_key or Time.get_ticks_msec()>=change_until:
		change_key = key
		change_until = Time.get_ticks_msec()+200
		var trial = s.simulation_copy()
		if donor<0: D.divert(trial,inlet)
		else: D.lend(trial,donor,receiver)
		change_load = D.load_at(trial)/D.ratio(job.rank)
		change_times = Vector2(s.simulation_copy().advance_station(),trial.advance_station())
	var load := D.load_at(s)/D.ratio(job.rank)
	var title := "Pump load   %.1f → %.1f N·m"%[load,change_load]
	var before: String = h.duration_text(change_times.x) if is_finite(change_times.x) else "stalled"
	var after: String = h.duration_text(change_times.y) if is_finite(change_times.y) else "stalled"
	return [title,"Finish in "+before+" → "+after]

func inlet_drive(s,load: float) -> String:
	var k: int = s.Honey.gear(s)
	if s.Honey.shifting(s) and s.couplings[4]: k = s.Honey.best_gear(s,load)
	var drive: Vector3 = s.Honey.forecast(s,k,load)
	return "%.1f / %.1f N·m"%[drive.x,drive.y]

func trace_pipe(game,p: Vector2):
	var s = game.state
	if fitting and held in range(40,43):
		if not can_fit_pipe(s,held-40): fitting = false
		elif p.distance_to(point(game,target))<34: crossed_site = true
		elif crossed_site and p.distance_to(point(game,source))<34: crossed_source = true
		return
	if not tracing(s): return
	var site := hit(game,p)
	if D.can_help(s,site):
		traced_inlet = site
	elif pipe_previous.distance_squared_to(p)>34.*34.:
		# A fast flick can pass right over the inlet between two events.
		# Require the stroke to cross the inner hub and take the last hit.
		var nearest := INF
		for i in [D.GATE]+s.fleet.delta.order:
			if not D.can_help(s,i): continue
			var center := point(game,i)
			var hit_at := Geometry2D.get_closest_point_to_segment(center,pipe_previous,p)
			var left := hit_at.distance_squared_to(p)
			if hit_at.distance_squared_to(center)<20.*20. and left<nearest:
				nearest = left
				traced_inlet = i
	pipe_previous = p

func press(game,p: Vector2) -> bool:
	fitting = false
	crossed_site = false
	crossed_source = false
	fit_until = 0
	change_until = 0
	pipe_previous = p
	traced_inlet = -1
	return_site = -1
	var s = game.state
	held = -1
	if not inside:
		var entrance: Rect2 = game.north.RIDGE_LINK if game.north.organ.side else LINK
		if game.north.organ.inside and D.open(s) and entrance.has_point(p):
			held = 50
			return true
		return false
	until = 0
	if wide:
		held = 51
		if inspecting(s) and handle(game).distance_to(p)<54: held = 56
		return true
	for k in 3:
		if card(k).has_point(p):
			held = (40 if target>=0 else 53)+k
			fitting = can_fit_pipe(s,k)
			crew_pump = s.fleet.delta.queue[0].site if D.active(s) else -1
			return true
	if target<0 and GATES.has_point(p) and D.count(s)<D.SIZE and D.drains(s)==3:
		held = 59
		return true
	if CREW.has_point(p) and D.count(s)<D.SIZE and D.trained(s)==3:
		held = 57
		return true
	if UNDO.has_point(p):
		held = 43
		return true
	for k in 4:
		if game.north.organ.button(k+4).has_point(p):
			held = 44+k
			return true
	if on_valve(game,p):
		held = VALVE
		valve_site = s.fleet.delta.queue.front().site
		valve_on = D.doubled(s)
		return true
	held = hit(game,p)
	if target<0 and held>=0:
		D.grip_screen(s,held)
		if D.active(s):
			var job: Dictionary = s.fleet.delta.queue[0]
			if job.get("pipe",-1)==held and not job.has("boost") and not job.has("primed"):
				return_site = job.site
	if held<0:
		source = -1
		target = -1
	return true

func release(game,p: Vector2):
	var s = game.state
	var a := held
	var inlet := traced_inlet
	traced_inlet = -1
	held = -1
	if a==50:
		var entrance: Rect2 = game.north.RIDGE_LINK if game.north.organ.side else LINK
		if entrance.has_point(p): game.north.view_delta(game,false)
		return
	if a==59:
		if GATES.has_point(p) and D.toggle_gates(s):
			game.play_sound(game.LATCH,-5.)
			feedback = "Auto gate   •   Divert at 15%, drain at 55%" if D.gates(s) else "Manual gates   •   Existing channels stay open"
			if D.gates(s) and not D.automatic(s) and D.trained(s)==3:
				feedback = "Auto gate on   •   Tap Screen crew to collect brass automatically"
			until = Time.get_ticks_msec()+2200
			game.save()
		return
	if a==57:
		if CREW.has_point(p) and D.toggle(s):
			game.play_sound(game.LATCH,-5.)
			feedback = "Crew collects until all Delta stations are funded" if D.automatic(s) else "Manual collection   •   Drag gold to the full ring"
			until = Time.get_ticks_msec()+2600
			game.save()
		return
	if a==VALVE:
		# A handoff or automatic recovery can occur while the pointer is down.
		if inside and not wide and on_valve(game,p) and D.doubled(s)==valve_on and D.engage(s,valve_site,not valve_on):
			focus = valve_site
			source = -1
			game.play_sound(game.SHIFT,-7.)
			game.save()
		return
	if a==56:
		if inspecting(s) and stroke(game,p)>=.62 and D.engage(s,focus,not D.doubled(s)):
			game.play_sound(game.SHIFT,-7.)
			game.save()
		return
	if a==51:
		game.north.view_delta(game,false)
		return
	if a<0 or not inside: return
	var d: Dictionary = s.fleet.delta
	var i := hit(game,p)
	if a in range(37) and D.release_screen(s,a,i): game.save()
	if at_return(game,p,i):
		if D.return_stroke(s,a,return_site):
			game.play_sound(game.LATCH,-6.)
			game.save()
		return
	if inlet>=0 and i==a:
		if D.lay_pipe(s,a,inlet,true):
			game.play_sound(game.LATCH,-6.)
			game.save()
		return
	if a in range(53,56):
		trained_rank = -1
		if card(a-53).has_point(p) and D.count(s)<D.SIZE:
			game.survey.delta_guild = -1 if game.survey.delta_guild==a-53 else a-53
			game.play_sound(game.LATCH,-7.)
			return
		var donor := a-53
		var receiver := loan_target(s,donor,p,i)
		if receiver>=0:
			var plan := D.transfer(s,donor,receiver)
			until = Time.get_ticks_msec()+2600
			if plan.has("reason"):
				feedback = plan.reason
				return
			if not D.lend(s,donor,receiver): return
			feedback = ("Returned to " if plan.returning else "Lent to ")+D.WORKS[receiver]+"   •   "+benefit(receiver,D.level(s,receiver))
			game.play_sound(game.SEAT,-6.)
			game.save()
			return
		if i in range(D.SIZE):
			var sites := D.crew_sites(s,donor,crew_cache)
			if not sites.has(i): return
			var link: Dictionary = sites[i]
			if D.submit(s,link.src,i,link.pair):
				focus = i
				source = -1
				game.play_sound(game.SEAT,-6.)
				game.save()
		return
	if a in range(40,43):
		var k := a-40
		if target<0: return
		if crossed_site and i==source: crossed_source = true
		if crossed_source:
			if not fitting or not can_fit_pipe(s,k) or i not in [source,target]: return
			var times := fitting_times(s,k)
			if not is_finite(times.y) or (i==target and times.z>=times.y): return
		elif i!=target and not card(k).has_point(p): return
		if D.rank_at(s,source)+k-1 not in range(3):
			feedback = "Outside safe speeds   •   Connect from another neighbour"
			until = Time.get_ticks_msec()+2400
			return
		if not D.submit(s,source,target,k): return
		if crossed_source: D.lay_pipe(s,target,source,i==target)
		focus = target
		source = -1
		target = -1
		game.play_sound(game.SEAT,-6.)
	elif a==43:
		if not UNDO.has_point(p) or not D.refund(s): return
		source = -1
		target = -1
	elif a>=44:
		if not game.north.organ.button(a-40).has_point(p): return
		if a==47: s.Honey.allocate(s,0)
		else:
			if s.Honey.shifting(s): s.Honey.allocate(s,0)
			s.Honey.shift(s,a-44)
		game.play_sound(game.SHIFT,-7.)
	elif target<0 and D.auxiliary(s) and a==d.queue[0].site and lever(game,d.queue[0]).distance_to(p)<20.:
		if not D.engage(s,a,not D.doubled(s)): return
		focus = a
		game.play_sound(game.SHIFT,-7.)
	elif target<0 and D.route_screen(s,a,i):
		game.play_sound(game.SEAT,-6.)
	elif target<0 and D.recover(s,a,i):
		focus = a
		game.play_sound(game.SHIFT,-7.)
	elif target<0 and D.latch(s,a,i):
		game.play_sound(game.LATCH,-6.)
	elif D.drain(s,a,i) or (target<0 and D.lay_pipe(s,a,i)):
		game.play_sound(game.LATCH,-6.)
	elif i>=0 and D.active(s) and i==d.queue.front().site and D.divert(s,a):
		focus = i
		game.play_sound(game.LATCH,-5.)
	elif D.possible(s,a,i):
		source = a
		target = i
		return
	elif i==a:
		if source>=0 and D.possible(s,source,i):
			target = i
		elif D.rank_at(s,i)>=0:
			focus = i
			source = i
			target = -1
		return
	else: return
	game.save()

func board(h,s,d):
	var g = h.game
	var chosen := held if held in range(37) else source
	var active: int = d.queue[0].site if d.queue else -1
	var relief := active>=0 and D.progress(s)>=.15
	var recast := D.recast_site(s) if target<0 else -1
	var pour := target<0 and D.casting(s)
	for j in d.queue.size():
		var job: Dictionary = d.queue[j]
		var p := point(g,job.site)
		if j:
			h.draw_dashed_line(point(g,job.parent),p,h.GOLD,3.,7.,true,true)
			h.draw_circle(p,20,h.INK)
			if job.has("cast"):
				h.ring(p,21,h.MINT)
				h.label(p.x-22,p.y+5,"−20%",13,h.MINT,true,44)
			else:
				h.label(p.x-20,p.y+6,str(j),19,h.GOLD,true,40)
				if pour or recast==job.site:
					h.ring(p,22,h.MINT)
					if d.queue[0].get("mould",-1)==job.site:
						var front: Dictionary = d.queue[0]
						var fill := inverse_lerp(front.screen_at,D.screen_ready(front),D.progress(s)) if front.has("screen_at") else 0.
						h.ring(p,26,h.GOLD,.48)
						h.draw_arc(p,27,-PI/2,TAU*clampf(fill,0.,1.)-PI/2,40,h.GOLD,4,true)
		else:
			if job.has("pipe") and job.help.is_empty():
				var stub := point(g,job.pipe)
				h.draw_dashed_line(stub,p,h.MINT,3.,7.,true,true)
				h.ring(stub,24,h.MINT)
			for a in job.help:
				var inlet := point(g,a)
				var axis := inlet.direction_to(p)
				var from := inlet+axis*19.
				var to := p-axis*34.
				var flow_pos := fposmod(s.Honey.travel(s)*D.ratio(job.rank)/PI,1.)
				h.draw_line(from,to,h.INK,7,true)
				var open: bool = job.get("outlet",-1)==a
				h.draw_line(from,to,h.GOLD if open else h.MINT,5 if open else 3,true)
				if open and D.screen_ready(job)<1.:
					var fill := inverse_lerp(job.screen_at,D.screen_ready(job),D.progress(s))
					h.draw_arc(inlet,26,-PI/2,TAU*clampf(fill,0.,1.)-PI/2,40,h.GOLD,4,true)
				if job.has("reserve") and job.get("outlet",job.get("pipe",-1))==a:
					h.draw_circle(inlet,19,h.INK)
					h.label(inlet.x-23,inlet.y+5,"+20%",14,h.GOLD,true,46)
				if D.draining(s) or (open and D.salvage(s)>0):
					h.draw_circle(inlet,27,h.INK,false,7,true)
					h.ring(inlet,27,h.GOLD)
					h.draw_circle(inlet,18,h.INK)
					g.north.arrow(h,inlet+axis*14.,inlet-axis*6.,h.GOLD,false)
				h.draw_circle(to.lerp(from,flow_pos),5,h.WHITE)
				if D.doubled(s): h.draw_circle(to.lerp(from,fposmod(flow_pos+.5,1.)),5,h.WHITE)
			h.draw_arc(p,34,-PI/2,TAU*D.progress(s)-PI/2,60,h.GOLD,5,true)
	if target>=0:
		var src := point(g,source)
		var dst := point(g,target)
		h.draw_line(src,dst.move_toward(src,23.),h.MINT,4,true)
		h.ring(point(g,target),34,h.MINT)
	for i in D.SIZE+1:
		var p := point(g,i)
		if D.rank_at(s,i)>=0:
			if (relief and D.can_help(s,i)) or i==chosen or (not d.links and not d.queue):
				h.ring(p,29,h.MINT)
			continue
		var near := false
		if chosen>=0: near = D.possible(s,chosen,i)
		else:
			for a in [D.GATE]+d.order:
				if D.adjacent(a,i):
					near = true
					break
			if not near:
				for job in d.queue:
					if D.adjacent(job.site,i):
						near = true
						break
		if near:
			var soil: int = D.SOIL[i]
			h.ring(p,23,MATERIAL[soil])
			h.label(p.x-21,p.y+6,str([7,14,22][soil]),17,MATERIAL[soil],true,42)
	if held in range(37) and D.rank_at(s,held)>=0:
		var end: Vector2 = g.north.pointer
		if held==active and pour:
			var id := hit(g,end)
			if D.mould(s,id): end = point(g,id).move_toward(point(g,held),28.)
		if return_site>=0 and held!=active:
			if hit(g,end)!=return_site: g.north.arrow(h,point(g,held),end,h.GOLD)
		elif traced_inlet>=0 and tracing(s):
			var from := point(g,traced_inlet)
			if from.distance_to(end)>20. and hit(g,end)!=held:
				g.north.arrow(h,from,end,h.GOLD)
		else: g.north.arrow(h,point(g,held),end,h.MINT)

func station_finished(game):
	var s = game.state
	var d: Dictionary = s.fleet.delta
	var rank: int = d.links[d.order.back()].rank
	var count: int = d.levels[rank]
	if D.level(s,rank)>D.staffed(d,rank,count-1):
		trained_rank = rank
		trained_until = Time.get_ticks_msec()+4000
		# Three Windglass voices mark the promotion. Put this guild's
		# pipe in front, and resolve the last crew to the Hall finale.
		var chord := 14+D.level(s,rank)
		for j in 3: game.north.organ.sound(game,chord,j,-6. if j==rank else -12.)
	else: game.play_sound(game.BELL,-8.)

func reward(rank: int,q: Dictionary) -> String:
	if q.before>=3: return "Fully staffed"
	return "%d/3   %s"%[q.step,["−11% load","−10% turns","+1 queue slot"][rank]]

func benefit(rank: int,level: int) -> String:
	return ["−%d%% pump load"%(level*11),"−%d%% turns"%(level*10),"%d queued jobs"%(1+level)][rank]

func cue_points(g,cue: Dictionary) -> PackedVector2Array:
	if cue.kind=="Lend": return PackedVector2Array([card(cue.donor).get_center(),point(g,cue.dst)])
	if cue.has("src"): return PackedVector2Array([point(g,cue.src),point(g,cue.dst)])
	var pos: Vector2
	match cue.kind:
		"Gate": pos = GATES.get_center()
		"Crew": pos = CREW.get_center()
		"Pump": pos = lever(g,g.state.fleet.delta.queue[0])
	return PackedVector2Array([pos,pos])

# The two directions use opposite sides of the shaft so the arrows
# stay clear of the valve. The moving point follows the actual gesture.
func pipe_arc(h,a: Vector2,b: Vector2,tint: Color,phase: float):
	var axis := a.direction_to(b)
	var mid := (a+b)*.5+axis.orthogonal()*68.
	var path := PackedVector2Array()
	for i in 25:
		var u := i/24.
		path.append(a.lerp(mid,u).lerp(mid.lerp(b,u),u))
	h.draw_polyline(path,h.INK,8,true)
	h.draw_polyline(path,tint,3,true)
	var head := path[12]+axis*5.
	var wing := axis.orthogonal()*6.
	h.draw_colored_polygon(PackedVector2Array([head,head-axis*10.+wing,head-axis*10.-wing]),tint)
	if phase>=0. and phase<=1.:
		var p := a.lerp(mid,phase).lerp(mid.lerp(b,phase),phase)
		h.draw_circle(p,7,h.INK)
		h.draw_circle(p,4.5,h.WHITE)

func pipe_route(h,cue: Dictionary,a: Vector2,b: Vector2):
	var first: bool = cue.kind=="Pipe"
	var loop: bool = first and cue.quote.y<cue.quote.x
	var time := fposmod(float(h.game.island.time)*.8,2. if loop else 1.)
	pipe_arc(h,a,b,h.MINT if first else h.GOLD,time)
	if loop: pipe_arc(h,b,a,h.GOLD,time-1.)
	for k in 2:
		var p := a if not k else b
		var gold := first==(k==0)
		var ink: Color = h.GOLD if gold else h.MINT
		var label := "Drag" if k==0 else ("2×" if gold else "1×")
		h.draw_circle(p,23,h.INK)
		h.ring(p,24,ink)
		h.label(p.x-23,p.y+6,label,15 if label=="Drag" else 18,ink,true,46)

func show_cue(h,cue: Dictionary):
	var g = h.game
	var points := cue_points(g,cue)
	var a := points[0]
	var b := points[1]
	if cue.has("quote"):
		pipe_route(h,cue,a,b)
		return
	var phase := fposmod(float(g.island.time)*.85,1.)
	if cue.kind=="Lend":
		var box := card(cue.donor).grow(3)
		h.panel(box.position.x,box.position.y,box.size.x,box.size.y,Color.TRANSPARENT,h.MINT,16)
		mark_site(h,b,phase,"Lend")
		return
	if cue.kind=="Link":
		if D.level(g.state,cue.rank)>0:
			var r := card(cue.rank).grow(3)
			h.panel(r.position.x,r.position.y,r.size.x,r.size.y,Color.TRANSPARENT,h.MINT,16)
			mark_site(h,b,phase)
			return
		var start := a.move_toward(b,24.)
		var end := b.move_toward(a,27.)
		h.ring(a,29,h.MINT)
		h.ring(b,28,h.GOLD)
		g.north.arrow(h,start,end,h.MINT,false)
		h.draw_circle(start.lerp(end,phase),4,h.WHITE)
		return
	if not cue.has("src"):
		if cue.kind=="Pump":
			h.ring(a,20.+phase*6.,h.MINT,1.-phase)
		else:
			var box := GATES if cue.kind=="Gate" else CREW
			h.draw_rect(box.grow(4),Color(h.MINT,.55+.4*sin(phase*TAU)),false,2.,true)
		return
	var tint: Color = h.MINT if cue.kind=="Divert" else h.GOLD
	# Bow around the 1×/2× valve, which sits halfway along the shaft.
	var axis := a.direction_to(b)
	var across := axis.orthogonal()
	if (a+b).x<770: across *= -1.
	var mid := (a+b)*.5+across*68.
	var curve := PackedVector2Array()
	for k in 25:
		var u := k/24.
		curve.append(a.lerp(mid,u).lerp(mid.lerp(b,u),u))
	h.draw_polyline(curve,h.INK,7,true)
	h.draw_polyline(curve,tint,2,true)
	var bead := a.lerp(mid,phase).lerp(mid.lerp(b,phase),phase)
	h.draw_circle(bead,7,h.INK)
	h.draw_circle(bead,5,h.WHITE)
	for k in 2:
		var p := points[k]
		var label: String = cue.kind if k else "Drag"
		if k and cue.kind=="Cast": label += " "+str(D.preferred_slot(g.state.fleet.delta.queue))
		if label=="Recover": label = "+20%"
		var width := 56.
		if D.auxiliary(g.state):
			var valve := lever(g,g.state.fleet.delta.queue[0])
			if absf(p.x-valve.x)<47. and absf(p.y-valve.y)<32.:
				p += p.direction_to(valve)*-6.
		var ink: Color = h.GOLD if (k==1)==(cue.kind=="Divert") else h.MINT
		h.panel(p.x-width*.5,p.y-14,width,28,h.INK,ink,13)
		h.label(p.x-width*.5,p.y+5,label,15,ink,true,width)

func mark_site(h,p: Vector2,phase: float,label := "Fit"):
	h.draw_circle(p,28,h.INK)
	h.draw_circle(p,27,h.GOLD,false,4,true)
	h.draw_arc(p,33,phase*TAU,phase*TAU+1.6,24,h.GOLD,3,true)
	h.label(p.x-26,p.y+6,label,17,h.GOLD,true,52)

func crew_drag(h,rank: int,pump: bool) -> Array:
	var g = h.game
	var s = g.state
	var name: String = D.WORKS[rank]
	var pointer: Vector2 = g.north.pointer
	var dst := hit(g,pointer)
	var sites := D.crew_sites(s,rank,crew_cache)
	for i in sites: h.ring(point(g,i),30,h.MINT)
	var home := card(rank).get_center()
	if pointer.x>=791:
		if home.distance_to(pointer)>16: g.north.arrow(h,home,pointer,h.MINT)
		var tip := "Tap to plan   •   Drag to teal to fit gears"
		if pump: tip = "Teal site to fit gears   •   Gold pump to reduce load"
		elif D.count(s)>=9: tip += "   •   Drag to another guild to lend"
		return [name+" crew",tip]
	if not sites.has(dst):
		var reason := "Aim at a teal site   •   Release here to cancel"
		if pump: reason = "Aim at the gold pump to reduce load or a teal site to fit gears"
		if s.fleet.delta.queue.size()>=D.capacity(s): reason = "Queue full   •   Send help to the gold pump" if pump else "Queue full   •   Wait for a pump or refund the last pair"
		elif dst in range(D.SIZE) and D.rank_at(s,dst)<0:
			reason = "No compatible neighbour   •   Try another guild"
			if D.price(dst)>s.brass: reason = "Need %s more brass"%h.amount(ceili(D.price(dst)-s.brass))
		return [name+" crew",reason]
	var link: Dictionary = sites[dst]
	var a := point(g,link.src)
	var b := point(g,dst)
	h.ring(a,26,h.MINT)
	mark_site(h,b,0.,str([7,14,22][D.SOIL[dst]]))
	g.north.arrow(h,a.move_toward(b,26),b.move_toward(a,30),h.GOLD,false)
	var q := D.prospect(s,dst,rank)
	var teeth: int = D.TEETH[link.pair]
	var eta := "~%.0f s at 1×"%q.seconds if q.rpm>0. else "Stall"
	var title := "%s   •   %d → %d   •   %.1f N·m   •   %s"%[name,teeth,64-teeth,q.load,eta]
	var action := "queue" if D.active(s) else "build"
	return [title,"Release to %s for %dM brass   •   %s"%[action,D.price(dst)/1000000,reward(rank,q)]]

func loan_target(s,donor: int,p: Vector2,site: int) -> int:
	if D.count(s)<9: return -1
	for k in 3:
		if k!=donor and card(k).has_point(p): return k
	# A station handoff during the drag must never move a crew to
	# the next pump. Only accept the working hub seen at pickup.
	if donor!=0 and site==crew_pump and D.active(s) and s.fleet.delta.queue[0].site==site:
		return 0
	return -1

func pump_marker(h,s,donor: int) -> bool:
	if donor==0 or not D.active(s) or D.count(s)<9: return false
	var j: Dictionary = s.fleet.delta.queue[0]
	if crew_pump!=j.site: return false
	var plan := D.transfer(s,donor,0)
	if not plan.has("levels"): return false
	var saved := (D.load_at(s)-D.staffed_load(s,plan.levels[0]))/D.ratio(j.rank)
	if saved<=0.: return false
	var p := point(h.game,j.site)
	h.draw_circle(p,27,h.INK)
	h.ring(p,27,h.GOLD)
	h.label(p.x-27,p.y,"−%.1f"%saved,15,h.GOLD,true,54)
	h.label(p.x-27,p.y+16,"N·m",13,h.WHITE,false,54)
	return true

func change_label(k: int,before: int,after: int) -> String:
	if before==after: return "Keep "+benefit(k,before)
	match k:
		0: return "Pump load   %d%% → %d%%"%[100-11*before,100-11*after]
		1: return "Next cuts   %d%% → %d%% turns"%[100-10*before,100-10*after]
		_: return "Queue   %d → %d slots"%[1+before,1+after]

func loan_hint(h,s,a: int,b: int,plan: Dictionary) -> Array:
	if plan.has("reason"): return [plan.reason,"Release to cancel"]
	var action := "Return" if plan.returning else "Lend"
	var title := "Release   •   %s crew to %s"%[action,D.WORKS[b]]
	var help := "Release on the guild   •   Release in the gap to cancel"
	if D.active(s) and plan.levels[0]!=D.level(s,0):
		var quote := change_hint(h,s,-1,a,b)
		help = quote[0]+"   •   "+quote[1]
	elif D.active(s) and (a==1 or b==1):
		help = "Current screw unchanged   •   New turns apply from the next station"
	return [title,help]

func pipe_hint(h,s,rpm: float) -> Array:
	var g = h.game
	var quote := D.pipe_quote(s,rpm)
	var single := "1×   ~%d s"%ceili(quote.x) if is_finite(quote.x) else "1×   stalled"
	var at := hit(g,g.north.pointer)
	var useful := quote.y<quote.x
	var twin := "2×   ~%d s"%ceili(quote.y) if useful else "2× needs more torque"
	var job: Dictionary = s.fleet.delta.queue[0]
	var local := D.load_at(s)/D.ratio(job.rank)*.77
	var title := "Pump   %.1f N·m   •   %s   |   %.1f N·m   •   %s"%[local,single,2.*local,twin]
	var tip := "Drag to a teal neighbour"
	if traced_inlet<0:
		for i in [D.GATE]+s.fleet.delta.order:
			if D.can_help(s,i): h.ring(point(g,i),29,h.MINT)
	else:
		tip = "Release on teal for 1×   •   Return to gold for 2×" if useful else "Release on teal to lay the pipe"
		if at==held:
			tip = "Release for twin pumps now" if D.progress(s)>=.15 else "Release to engage twin pumps at 15%"
			if not useful: tip = "Release to cancel   •   Finish on teal for one pump"
		var origin := point(g,traced_inlet)
		if useful: pipe_arc(h,origin,point(g,held),h.GOLD,fposmod(float(g.island.time),1.))
		h.draw_circle(origin,23,h.INK)
		h.ring(origin,24,h.MINT)
		h.label(origin.x-22,origin.y+6,"1×",18,h.MINT,true,44)
		if useful:
			var p := point(g,held)
			h.draw_circle(p,23,h.INK)
			h.ring(p,24,h.GOLD)
			h.label(p.x-22,p.y+6,"2×",18,h.GOLD,true,44)
	if not is_finite(quote.x):
		tip = "Stalled   •   Fit 24 → 40 and press 1 for Reduction"
	return [title,tip]

func overlay(h) -> Array:
	var g = h.game
	var s = g.state
	var d: Dictionary = s.fleet.delta
	var n := D.count(s)
	var title := "Saltglass Delta   •   %d / 36 stations"%n
	if wide:
		if inspecting(s): return inspection(h,s)
		if n==D.SIZE: g.north.ridge_link(h,"Prism Fjord   [L]","Polish lenses for the beacons")
		if edges.has(focus):
			var rank := D.rank_at(s,focus)
			var rpm: float = s.speed*s.ratio(s.drive)*s.gearing(s.couplings[4])*s.Honey.ratio(s.Honey.gear(s))*60/TAU
			title = "%s   •   %.2f× inlet   •   %.1f rpm"%[D.WORKS[rank],D.ratio(rank),rpm*D.ratio(rank)]
		return [title,"V or tap to return to the network"]
	board(h,s,d)
	var help := "Drag the teal hub to a numbered site   •   Numbers show N·m"
	if n: help = "Drag from a live shaft to a numbered neighbour   •   V to inspect"
	if not d.queue and n<D.SIZE and D.drains(s)==3 and not d.has("gates"):
		help = "Auto gate unlocked   •   Tap to automate the inlet and drain"
	elif not d.queue and n<D.SIZE and D.trained(s)==3 and not d.has("crew"):
		help = "Screen crew ready   •   Tap to recover brass until the Delta is funded"
	if n==D.SIZE: help = "Open Prism Fjord   •   Or tap a station and press V to inspect"
	h.panel(791,116,440,550,h.INK,h.EDGE,20)
	h.label(814,158,"Saltglass Delta",26,h.WHITE,true)
	var sub := "Three matching stations train a guild crew"
	if n>=9: sub = "Drag to lend a crew   •   %d / %d on loan"%[d.loans.size(),mini(3,n/9)]
	if target>=0:
		sub = "%s   •   %dM brass   •   Auto, one pump"%[D.TERRAIN[D.SOIL[target]],D.price(target)/1000000]
		help = "Tap or drag a pair   •   Every 3 matching stations train a crew"
	if target<0 and n<D.SIZE:
		var drains := D.drains(s)
		if drains<3:
			sub = "Finish 3 drained sites for auto gates   •   %d / 3"%drains
		else:
			sub = "3 sites per crew" if n<9 else "Lend crew   •   %d / %d"%[d.loans.size(),mini(3,n/9)]
			var color: Color = h.MINT if D.gates(s) else h.GOLD
			h.panel(1004,170,204,39,h.PANEL,color,10)
			h.label(1004,195,"Auto gate   "+("On" if D.gates(s) else "Off"),17,color,true,204)
	h.label(815,196,sub,17,h.FAINT)
	var v: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
	var cue := D.cue(s,v.z) if target<0 and not tracing(s) else {}
	if cue.has("quote") and not D.auxiliary(s) and v.z>0.:
		for k in 2:
			var seconds: float = cue.quote[k]
			var eta := "~%d s"%ceili(seconds) if is_finite(seconds) else "—"
			h.label(1009+k*103,158,"%d× %s"%[k+1,eta],16,h.MINT if k==0 else h.GOLD,true,103)
	var link: Dictionary = {}
	if target>=0:
		link = D.branch(s,g.survey.delta_guild,g.survey.delta_routes)
		if link and (link.src!=source or link.dst!=target): link = {}
	elif not cue:
		link = g.survey.delta_link(s)
		if link: cue = link
	var donor := held-53
	var receiver := -1
	var plan := {}
	if donor in range(3) and n>=9:
		receiver = loan_target(s,donor,g.north.pointer,hit(g,g.north.pointer))
		if receiver>=0: plan = D.transfer(s,donor,receiver)
	var fastest := INF
	var selected := INF
	for k in 3:
		var r := card(k)
		var y := r.position.y
		var rank := D.rank_at(s,source)+k-1 if target>=0 else k
		var ok := rank in range(3)
		var color: Color = PAINT[rank].lightened(.33) if ok else h.FAINT
		var guided: bool = link and (link.pair if target>=0 else link.rank)==k
		var pinned: bool = target<0 and n<D.SIZE and g.survey.delta_guild==k
		var border: Color = h.MINT if guided or pinned else h.EDGE
		if receiver>=0:
			border = h.EDGE
			if k==donor: border = h.GOLD
			if k==receiver: border = h.MINT if plan.has("levels") else h.GOLD
		h.panel(813,y,395,68,h.PANEL if not pinned else h.INK,color if k+40==held else border,13)
		if target<0:
			var level := D.level(s,k)
			h.label(833,y+26,D.WORKS[k]+"   •   %d built"%d.levels[k],19,color,true)
			var perks := ["−%d%% pumping torque"%(11*level) if level else "Train for lighter loads","−%d%% turns needed"%(level*10) if level else "Train for shorter cuts","1 queued job" if not level else "%d queued jobs"%(1+level)]
			if level and n<D.SIZE:
				perks[k] = ["−%d%% load"%(11*level),"−%d%% turns"%(level*10),"%d slots"%(1+level)][k]+"   •   Drag to fit"
			if plan.has("levels") and k in [donor,receiver]:
				perks[k] = change_label(k,level,plan.levels[k])
			elif n>=9 and held<0:
				for loan in d.loans:
					if loan.y==k:
						perks[k] = "Return → "+D.WORKS[loan.x]
						break
			h.label(833,y+52,perks[k],17,h.WHITE)
			for j in 3:
				h.draw_circle(Vector2(1114+32*j,y+23),8,color if j<level else h.EDGE)
			for j in 9: h.draw_circle(Vector2(1097+12*j,y+48),3,color if j<d.levels[k] else h.EDGE)
			continue
		var pair := "%d → %d"%[D.TEETH[k],64-D.TEETH[k]]
		h.label(831,y+26,pair,18,h.WHITE,true)
		if not ok:
			if k+40==held: help = "Outside safe speeds   •   Connect from another neighbour"
			h.label(831,y+52,"Outside safe shaft speeds",16,h.FAINT)
			continue
		var q := D.prospect(s,target,rank)
		fastest = minf(fastest,q.seconds)
		var trains: bool = q.after>q.before
		h.label(918,y+26,D.WORKS[rank],18,color,true)
		h.label(1027,y+26,reward(rank,q),16,h.GOLD if trains else h.FAINT)
		var duration := "~%.0f s"%q.seconds if q.rpm>0 else "Stall"
		h.label(831,y+52,"%.2f×   •   %.1f N·m   •   %.1f rpm   •   %s"%[D.ratio(rank),q.load,q.rpm,duration],16,h.WHITE)
		if k+40==held:
			selected = q.seconds
			title = "%s   •   %.1f turns   •   %.2f× inlet"%[D.WORKS[rank],q.turns,D.ratio(rank)]
			if trains: help = "On completion   •   "+benefit(rank,q.after)+" across the Delta"
			elif q.before==3: help = "Fully staffed   •   Neighbours inherit this shaft speed"
			else: help = "%d more after this for %s across the Delta"%[3-q.step,benefit(rank,q.before+1)]
	if selected<INF:
		var extra := roundi(selected)-roundi(fastest)
		title += "   •   Fastest" if extra==0 else "   •   ~%d s slower"%extra
	var state := "Tap a guild to plan a route"
	if g.survey.delta_guild>=0:
		state = D.WORKS[g.survey.delta_guild]+" route   •   Tap again to clear"
	if target>=0: state = "Hold a gear pair to compare times"
	if d.queue:
		var j: Dictionary = d.queue.front()
		state = "%s   •   %d%%   •   %d / %d queued"%[D.WORKS[j.rank],D.progress(s)*100.,d.queue.size()-1,D.capacity(s)-1]
		if v.z>0:
			var left := "%d s"%ceili(cue.quote.x) if cue.has("quote") and j.has("pipe") else estimate(s,v,false)
			state += "   •   ~"+left
		var second := false
		if target<0:
			if D.progress(s)>=.15 and j.help.size()<2: help = "Drag a teal neighbour to the gold hub to divert water"
			if D.progress(s)<.15:
				help = "At 15% drag a teal hub to gold   •   Cut pump load by 23%"
				if D.gates(s):
					help = "Auto gate opens at 15%"
					if d.queue.size()<D.capacity(s) and n+d.queue.size()<D.SIZE: help += "   •   Prepare another shaft"
			if j.help.size():
				help = "Water diverted   •   %d%% less pumping torque"%D.relief(j)
				if j.help.size()==1:
					for a in [D.GATE]+d.order:
						if D.can_help(s,a):
							second = true
							help = "Divert a second teal hub to cut the load"
							break
			if D.draining(s):
				help = "Gold hub → arrow   •   Fill a %s brass screen"%h.amount(D.price(j.site)/5) if D.doubled(s) else "Drag from the pump to a gold arrow to open the drain"
			if n>=9 and d.loans and D.progress(s)<.15 and D.gates(s): help = "Loan   •   "+D.WORKS[d.loans[0].x]+" to "+D.WORKS[d.loans[0].y]+"   •   Drag back to return"
			if j.has("pipe") and not j.has("outlet"):
				help = "Pipe laid   •   Inlet opens at 15%   •   Drain opens at 55%"
				if j.help: help = "Inlet open   •   Drain opens at 55% for 17% less base load"
		if j.has("recovered") and target<0:
			var action := "Crew recovered" if j.has("automatic") else "Recovered"
			help = "%s %s brass   •   Finish at 1×"%[action,h.amount(j.recovered)]
		if target<0 and j.has("reinvested"):
			help = "Refund cast into parts   •   20% fewer turns on the queued station"
		if target<0 and held==j.site and D.recast_site(s)>=0:
			help = "Release on teal to spend the %s refund   •   Elsewhere to keep it"%h.amount(j.recovered)
		if v.z<=0: help = "Stalled   •   Select 24 → 40 and press 1"
		if target<0 and D.auxiliary(s):
			var quote := D.preview(s)
			var hint := pump_hint(h,s,j,v,quote,cue.has("quote"))
			for slot in 2:
				var change := bool(slot)!=D.doubled(s)
				var output := quote if change else v
				var ink: Color = h.CORAL if output.z<=0 else (h.MINT if slot==0 else h.GOLD)
				var eta := "%d s"%ceili(cue.quote[slot]) if cue.has("quote") else estimate(s,output,change)
				var text := "%d× %s"%[slot+1,eta]
				h.label(1009+slot*103,158,text,16,ink,true,103)
				if not change: h.draw_rect(Rect2(1028+slot*103,163,65,2),ink)
			if (D.gates(s) or j.has("pipe")) and D.doubled(s) and not j.has("outlet") and held<0:
				hint = "Auto drain at 55%   •   Twin pumps fill the screen"
			if held!=VALVE and D.automatic(s) and D.screen_ready(j)<1.:
				hint = "Delta funded   •   Keep both pumps" if D.unfunded(s)==0. else "Crew will collect at %d%%"%ceili(D.screen_ready(j)*100.)
			var salvage := D.salvage(s)
			if held==VALVE: help = hint
			elif salvage and D.automatic(s) and j.has("passed") and held!=j.site:
				help = "Delta funded   •   Crew kept both pumps running"
			elif salvage and (held!=j.site or lever(g,j).distance_to(g.north.pointer)>=20.):
				help = "Gold hub → arrow   •   +%s brass   •   Finish at 1×"%h.amount(salvage)
			elif held==j.site: help = hint
			elif v.z<=0.:
				if D.doubled(s): help = "Stalled   •   Tap 1× or shift to 24 → 40"
			elif not D.draining(s) and not second: help = hint+"   •   V to inspect"
			if D.doubled(s):
				title = "Twin pumps   •   %d / 36 stations"%n
				if v.z>0. and held<0 and not second:
					var advice := D.cast_guide(s)
					if advice: help = advice[0]+"   •   "+advice[1]
				if held==j.site and D.casting(s) and lever(g,j).distance_to(g.north.pointer)>=20.:
					var id := hit(g,g.north.pointer)
					if D.mould(s,id):
						title = D.TERRAIN[D.SOIL[id]]+"   •   20% fewer turns"
						help = "Release to cast instead of collecting %s brass"%h.amount(D.price(j.site)/5)
						if D.unfunded(s)>0. and not D.can_book(s):
							help = "Low funds   •   Casting costs the %s brass refund"%h.amount(D.price(j.site)/5)
						if j.get("mould",-1)==id: help = "Release to cancel casting"
					elif id!=j.get("outlet",-1) or id<0:
						help = "Aim at a teal queue slot   •   Cast parts for 20% fewer turns"
	elif n==D.SIZE: state = "All thirty-six stations running"
	if target<0 and d.queue and d.queue[0].has("reserve"):
		help = "Brass reserved   •   Drag to the outlet again to cancel"
	if target<0 and held<0 and trained_rank>=0 and Time.get_ticks_msec()<trained_until and n<D.SIZE:
		title = D.WORKS[trained_rank]+" crew trained   •   "+benefit(trained_rank,D.level(s,trained_rank))
	if target>=0 and d.queue.size()>=D.capacity(s): help = "Queue full   •   Refund the last pair or let a station finish"
	elif target>=0 and s.brass<D.price(target): help = "Need %s more brass"%h.amount(ceili(D.price(target)-s.brass))
	if link and target>=0 and held<0 and Time.get_ticks_msec()>=until:
		help = "Fit %d → %d for a %s   •   Or choose another pair"%[D.TEETH[link.pair],64-D.TEETH[link.pair],D.WORKS[link.rank]]
	if held in range(53,56):
		help = "Tap to plan   •   Drag between guilds to lend a crew" if n>=9 else "Release to plan a route for this guild"
		if n==D.SIZE: help = "Drag between guilds to lend a crew"
	elif Time.get_ticks_msec()<until: help = feedback
	var fitting_now := fitting and crossed_site and held in range(40,43) and can_fit_pipe(s,held-40)
	if fitting_now: state = "At 15%   •   Drive load / capacity"
	h.label(814,489,state,18,h.GOLD,true)
	if d.queue:
		# A governor upshift can raise the reflected input load even as
		# the water level falls. Show both sides of the transmission.
		var budget := D.pump_budget(s,s.Honey.gear(s))
		h.label(814,527,"Pump %.1f / %.1f   •   Drive %.1f / %.1f N·m"%[budget.x,budget.y,v.x,v.y],16,h.MINT if v.z>0 else h.CORAL)
	elif fitting_now:
		var rank := D.rank_at(s,source)+held-41
		var single := D.effort(s,target,rank)*.77
		h.label(814,527,"1×  %s     2×  %s"%[inlet_drive(s,single),inlet_drive(s,single*2)],16,h.MINT)
	else:
		h.label(814,527,"Drive   %.1f / %.1f N·m   •   %.1f rpm"%[v.x,v.y,v.z],17,h.MINT)
	if n==D.SIZE:
		h.panel(814,540,392,49,h.PANEL,h.GOLD,10)
		h.label(814,571,"Prism Fjord   [L]",19,h.GOLD,true,392)
	else:
		if d.queue.size()>1:
			h.panel(814,552,183,41,h.PANEL,h.EDGE,10)
			h.label(814,579,"Refund last   %dM"%(D.price(d.queue.back().site)/1000000),16,h.WHITE,false,183)
		else:
			var due := D.unfunded(s)
			h.label(814,579,"Delta funded" if due==0. else "Delta needs %s"%h.amount(ceili(due)),16,h.FAINT,false,183)
		var trained := D.trained(s)
		if trained<3:
			h.label(1006,579,"Recoveries   %d / 3"%trained,16,h.FAINT,false,200)
		else:
			var crew: Color = h.MINT if D.automatic(s) else h.WHITE
			h.panel(1006,552,200,41,h.PANEL,crew,10)
			h.label(1006,579,"Screen crew   "+("Auto" if D.automatic(s) else "Off"),16,crew,true,200)
	var gear_eta: Array[float] = []
	if target<0: gear_eta = D.gear_times(s)
	var faster := D.faster_gear(s,gear_eta)
	var shift_to := "1 Reduction" if s.couplings[4]==2 else "2 Overdrive"
	var names := ["24 → 40","32 → 32","40 → 24","Auto"]
	for k in 4:
		var r: Rect2 = g.north.organ.button(k+4)
		var on: bool = s.Honey.shifting(s) if k==3 else k==s.Honey.gear(s)
		var ink: Color = h.MINT if k==faster and k<3 else (h.GOLD if on else h.WHITE)
		h.panel(r.position.x,r.position.y,r.size.x,r.size.y,h.PANEL,ink if on or k==faster and k<3 else h.EDGE,11)
		if gear_eta and k<3:
			h.label(r.position.x,r.position.y+19,names[k],15,ink,true,r.size.x)
			var eta := "~%d s"%ceili(gear_eta[k]) if is_finite(gear_eta[k]) else "Stall"
			h.label(r.position.x,r.position.y+37,eta,15,ink if is_finite(gear_eta[k]) else h.CORAL,false,r.size.x)
		else: h.label(r.position.x,r.position.y+29,names[k],16,ink,false,r.size.x)
	if gear_eta and held in range(44,47):
		var k := held-44
		var budget := D.pump_budget(s,k)
		title = "%s   •   Pump needs %.1f N·m   •   %.1f available"%[names[k],budget.x,budget.y]
		help = "Slide away to cancel   •   This gear would stall"
		if not g.north.organ.button(k+4).has_point(g.north.pointer): help = "Release to cancel"
		elif is_finite(gear_eta[k]):
			var action := "Lock gear and turn Auto off" if s.Honey.shifting(s) else "Release to fit"
			help = "%s   •   %.1f rpm   •   ~%d s left"%[action,budget.z,ceili(gear_eta[k])]
		return [title,help]
	if held in range(53,56):
		var pump := pump_marker(h,s,donor)
		if receiver>=0: return loan_hint(h,s,donor,receiver,plan)
		if n<D.SIZE and D.level(s,donor)>0: return crew_drag(h,donor,pump)
		if card(held-53).get_center().distance_to(g.north.pointer)>16:
			g.north.arrow(h,card(held-53).get_center(),g.north.pointer,h.MINT)
	if fitting_now: return fit_hint(h)
	if held in range(40,43) and g.north.pointer.x<769:
		g.north.arrow(h,Vector2(805,card(held-40).get_center().y),g.north.pointer,h.GOLD)
	if target<0 and held<=D.GATE and not tracing(s):
		if cue and held<0 and (not d.queue or v.z>0.) and (not link or source<0 or source==link.src):
			show_cue(h,cue)
			if Time.get_ticks_msec()>=until:
				if link: help = "   •   ".join(g.survey.link_advice(s,link))
				else: help = cue.action+"   •   "+cue.effect
		elif held>=0 and cue.get("src",-1)==held:
			var p := point(g,cue.dst)
			if cue.has("quote"):
				pipe_arc(h,point(g,held),p,h.GOLD,fposmod(float(g.island.time),1.))
				h.draw_circle(p,23,h.INK)
				h.label(p.x-23,p.y+6,"2×",18,h.GOLD,true,46)
			var aimed: bool = hit(g,g.north.pointer)==cue.dst
			var tint: Color = h.GOLD if aimed else h.MINT
			h.ring(p,31,tint)
			if aimed and link: help = "Release to choose a gear pair"
			elif aimed and cue.kind!="Cast": help = "Release   •   "+cue.effect
	if target<0 and held in range(37) and D.active(s) and D.progress(s)>=.15 and D.can_help(s,held):
		if hit(g,g.north.pointer)==d.queue[0].site:
			var quote := change_hint(h,s,held)
			return [quote[0],"Release to divert   •   "+quote[1]]
	# During a long stroke, show where spare staff can ease the load.
	# Never displace a pipe, gate, recovery or new station suggestion.
	if n>=9 and d.queue and not cue and target<0 and held<0 and Time.get_ticks_msec()>=until and D.progress(s)<.85 and D.level(s,0)<3:
		for k in [2,1]:
			var loan := D.transfer(s,k,0)
			if not loan.has("levels"): continue
			var after := D.pump_change(s,loan.levels[0])
			var r := D.ratio(d.queue[0].rank)
			if after.rpm>v.z*r*1.05:
				help = "Drag %s to gold pump   •   %.1f → %.1f N·m"%[D.WORKS[k],D.load_at(s)/r,after.load]
			break
	if tracing(s): return pipe_hint(h,s,v.z)
	if held>=0 and return_site>=0 and at_return(g,g.north.pointer,hit(g,g.north.pointer)):
		if not d.queue or d.queue[0].site!=return_site:
			return ["Station complete","Release to cancel"]
		var times: Vector2 = cue.quote if cue.has("quote") else D.pipe_quote(s,v.z)
		if times.y>=times.x:
			return ["Keep one pump","Release to cancel   •   Check the drive gear"]
		h.ring(point(g,return_site),30,h.GOLD)
		return ["Release for twin pumps"+(" at 15%" if not d.queue[0].help else " now"),"Time left   •   ~%d s → ~%d s"%[ceili(times.x),ceili(times.y)]]
	if target<0 and d.queue and held==d.queue[0].site and D.salvage(s)>0 and hit(g,g.north.pointer)==d.queue[0].outlet:
		var refund := D.salvage(s)
		var single := estimate(s,D.preview(s),true)
		var remaining := maxf(0.,D.unfunded(s)-refund)
		var funding: String = "Delta funded" if remaining==0 else h.amount(ceili(remaining))+" still needed"
		return ["Release for +%s brass   •   %s"%[h.amount(refund),funding],"Twin pumps   %s left   •   Collect and finish at 1×   %s"%[estimate(s,v,false),single]]
	if target<0 and held<0 and cue.get("kind","")=="Lend":
		title = cue.action
		help = cue.effect+"   •   Keep "+benefit(cue.donor,D.level(s,cue.donor))
	elif target<0 and held<0 and d.queue and d.queue[0].has("primed"):
		help = "Twin pumps at 15%   •   Drain at 55%   •   One pump if torque falls short"
	if faster>=0 and held<0:
		var gear: String = shift_to if faster==3 else names[faster]
		var before: float = gear_eta[s.Honey.gear(s)]
		if is_inf(before):
			var gain := "More torque at the pump"
			if faster<3:
				var current := D.pump_budget(s,s.Honey.gear(s))
				gain = "Pump capacity %.1f → %.1f N·m"%[current.y,D.pump_budget(s,faster).y]
			return ["Stalled   •   Tap "+gear+" to resume pumping",gain+"   •   ~%d s left"%ceili(gear_eta[faster])]
		if not cue or v.x>.8*v.y or faster==3:
			help = "Tap %s   •   ~%d s → ~%d s"%[gear,ceili(before),ceili(gear_eta[faster])]
			if faster!=3: help += "   •   Hold to compare torque"
	if target<0 and held<0 and d.queue and v.z<=0.:
		help = "Stalled   •   Fit 24 → 40 and press 1 for Reduction"
		if D.doubled(s) and D.preview(s).z>0.:
			help = "Stalled   •   Tap 1× on the shaft to halve pump load"
	return [title,help]
