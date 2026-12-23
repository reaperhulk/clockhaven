extends RefCounted
const MATURE = preload("res://audio/resonator.wav")
const PLANT = preload("res://audio/plant.wav")
const GRAFT = preload("res://audio/graft.wav")
const OPAL = preload("res://audio/opal.wav")
const MATCHED = preload("res://audio/opal_match.wav")
const O = preload("res://orchard.gd")
const E = preload("res://emberfall.gd")
const M = preload("res://metalwork.gd")
const U := Vector3.UP
const Z := Vector3.BACK
const X := Vector3.RIGHT
const GOLD := Color("efae51")
const BRASS := Color("ffda7e")
const BARK := Color("743f35")
const LAKE := Color("104354")
const GREEN := Color("159c84")
const PALETTE := [Color("fb6793"),Color("ff9933"),Color("46cef1")]
const HEIGHT := [1.9,2.17,2.88]
const LINK := Rect2(814,532,392,42)
const UNDO := Rect2(814,515,392,42)
var root: Node3D
var inside := false
var wide := false
var held := -1
const EXTEND := 104
const PRESS := 105
const CUT := 108
const REEL := 109
var cloth := -1

class PressTimes:
	var state: Array
	var gains := {}
	func forecast(trial):
		var baseline: float = trial.orchard_time()
		if not is_finite(baseline): return
		var n := O.count(trial)
		for dest in range(n+1,trial.fleet.orchard.trees.size()):
			if not O.waiting(trial,dest) or not O.paired(trial,dest,O.fruit(trial,n)): continue
			var manual: float = trial.orchard_time(dest)
			if is_finite(manual): gains[dest] = baseline-manual

var comparison := []
var gains := {}
var request := -1
var pending: PressTimes
var refresh := 0.

func finish_request():
	if request<0: return
	WorkerThreadPool.wait_for_task_completion(request)
	request = -1
	if pending.state==comparison: gains = pending.gains
	pending = null

func compare(s,dt: float):
	if request>=0 and WorkerThreadPool.is_task_completed(request): finish_request()
	var n := O.count(s)
	if wide or not O.early(s) or not O.automatic(s,O.fruit(s,n)) or not s.couplings[4]:
		comparison = []
		gains = {}
		return
	var o: Dictionary = s.fleet.orchard
	var current := [n,o.trees.slice(n),o.grafts.slice(n),o.auto,o.get("weights",{}).duplicate(),
		o.get("polished",{}).duplicate(),s.drive,s.governor,s.Honey.gear(s),s.Honey.shifting(s),s.reserve>0.,s.queued_winds]
	if current!=comparison:
		comparison = current
		gains = {}
		refresh = 0.
	refresh -= dt
	if request>=0 or refresh>0.: return
	refresh = .5
	pending = PressTimes.new()
	pending.state = current
	request = WorkerThreadPool.add_task(pending.forecast.bind(s.simulation_copy()),false,"Orchard queue")

func advantage(n: int,dest: int) -> float:
	return gains.get(dest,NAN) if comparison and comparison[0]==n else NAN


func reel(j: int) -> Rect2:
	return Rect2(149+304*j,206,294,54)

func dial(k: int) -> Rect2:
	return Rect2(149+203*k,113,192,55)
var origin := -1
var limit := 0
var preview_wheels := []
var preview_count := 0
var focus := -1
var heard := -1
var heard_delivery := -1
var wheels := []
var batches := []
var starts := []
var terraces := []
var meshes := {}
var counterweights := {}
var glass: ShaderMaterial
var slots := []
var layout := []
var prior := -1
var loaded := {}
var picked_at := -1
var graft_at := -1
var notice := ""
var until := 0

static func inlet(i: int) -> Vector3:
	return E.shaft(5*i+4)+U*E.RISE

static func step(at: Vector3,n: int,source: int,teeth: int) -> Vector3:
	var span := .05*(source+teeth)
	var bend := .82 if n/6%2 else -.82
	var dz := bend*(sin(PI*(n%6+1)/6.)-sin(PI*(n%6)/6.))
	return at+X*sqrt(span*span-dz*dz)+Z*dz

# Shape each leaf as two facets with a raised midrib.
func leaf(m,base: Vector3,a: float,length: float,width: float,rise: float,tint: Color):
	var axis := Z.rotated(U,a)
	var side := X.rotated(U,a)*width
	var end := base+axis*length+U*rise
	var mid := base.lerp(end,.49)
	var ridge := mid+U*width*.55
	for signum in [-1,1]:
		var p: Vector3 = mid+side*signum
		var col := tint if signum>0 else tint.darkened(.24)
		# Use the raised midrib as the shared edge of both facets.
		m.quad(p,base,ridge,end,col)
		m.quad(p,end,ridge,base,col)

func jewel(m,at: Vector3,r: float,tint: Color):
	var start: int = m.vertices.size()
	m.shell([[.001,-r,tint],[r*.87,-r*.45,tint],[r,.09*r,tint],
		[.7*r,.75*r,tint],[.001,r,tint]],7)
	for j in range(start,m.vertices.size()): m.vertices[j] += at

func crown(k: int,pollen: int,picked := false) -> Mesh:
	var id := k*4+pollen+1+12*int(picked)
	if meshes.has(id): return meshes[id]
	var m := M.new()
	var tone: Color = PALETTE[k]
	var fruit := Color(PALETTE[pollen],.015) if pollen>=0 else BRASS
	var height: float = HEIGHT[k]
	m.shell([[.34,0.,LAKE],[.38,.14,GOLD],[.25,.24,BARK],[.145,.53,GOLD],
		[.085,height-.17,BARK],[.105,height,GOLD]],10)
	var layers := 5 if k==2 else 3
	for layer in layers:
		var y := .48+layer*(height-.65)/layers
		var radius: float = [.82,1.12,1.46][k]*(1.-.13*layer)
		var arms := 7 if k==2 else 5
		m.ring(.08,.172,y,.08,GOLD,12)
		for j in arms:
			var a := j*TAU/arms+layer*2.39
			var radial := Z.rotated(U,a)
			var base := radial*.11+U*y
			m.bar(a,.105,radius*.69,.067,y,.063,GOLD)
			var end := radial*radius*.65+U*y
			if k==2:
				for l in [-1,0,1]:
					leaf(m,base,a+.23*l,radius-.08,.165*radius,-.22,LAKE.lerp(tone,.32+layer*.12))
			else:
				for side in [-1,1]:
					leaf(m,base,a+side*.31,radius*.91,radius*.22,.18,GREEN if k else tone.darkened(.4))
				if not k:
					for l in 5: leaf(m,end,a+l*TAU/5,.26,.092,.18,tone.lightened(.12*layer))
				else:
					leaf(m,end,a,.32,.185,.32,GREEN.lightened(.2))
			var place := end+U*(.12 if not k else -.104)
			jewel(m,place,.133 if k==1 else .082,fruit if pollen>=0 or k!=1 else tone)
	m.ring(.04,.23,height,.08,GOLD,10)
	if not picked: jewel(m,U*(height+.17),.184,fruit if pollen>=0 else tone)
	meshes[id] = m.bake()
	return meshes[id]

func rim(m,p: Vector3,q: Vector3,inset: Vector3):
	for edge in [[.12,.02,BRASS],[.02,-.24,LAKE],[-.24,-.31,GOLD],[-.31,-1.04,BARK]]:
		m.quad(p+U*edge[0],q+U*edge[0],q+U*edge[1],p+U*edge[1],edge[2])
	m.quad(p+U*.12,p+U*.12+inset,q+U*.12+inset,q+U*.12,LAKE)
	m.quad(p+inset,p+inset+U*.12,q+inset+U*.12,q+inset,GOLD)

# One uninterrupted water surface under all the beds. Both sides
# share the same world-space wave field, including unplanted rows.
func basin(c):
	var pool := M.new(true)
	var bank := M.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://lagoon.gdshader")
	var previous := []
	for j in 109:
		var z := 3.8-j*.73
		var width := 24.95+1.15*sin(z*.32)+.55*cos(z*.76)+.19*sin(z*2.9)
		var inset := maxf(0.,absf(z+35.5)-36.4)
		var outer := width-inset*.27
		var inner := 15.97+inset*.35
		var section := [Vector3(inner,.56,z),Vector3(outer+11.6,.56,z),
			Vector3(outer+13.,.56,z),Vector3(outer+14.52,.56,z)]
		if j:
			for k in 3:
				var tint := Color([.49,.74,.94][k],0.,0.)
				pool.quad(previous[k],section[k],section[k+1],previous[k+1],tint)
			rim(bank,previous.back(),section.back(),-X*.185)
			rim(bank,section.front(),previous.front(),X*.185)
		if j==0: rim(bank,section.front(),section.back(),-Z*.185)
		if j==108: rim(bank,section.back(),section.front(),Z*.185)
		if j%3==1:
			var center: Vector3 = section.back()-X*.74
			var start := bank.vertices.size()
			var h := .49+.27*cos(float(j))
			bank.shell([[.43,-.55,LAKE],[.36,.05,GOLD],[.28,h,GREEN],[.29,h+.07,GOLD],
				[.37,h+.13,LAKE],[.061,h+.53,PALETTE[j%5%3]]],8)
			for k in range(start,bank.vertices.size()): bank.vertices[k] += center
			jewel(bank,center+U*(h+.58),.095,BRASS)
		previous = section
	var water = pool.attach(root,mat)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bank.attach(root,c.metal)

# The beds follow the same bend as the shafts. Leave room for any
# legal wheel order and a continuous open channel between the banks.
func terrace(map,i: int):
	var c = map.city
	var bed = c.group(root,inlet(i))
	var m := M.new()
	var bend := .82 if i%2 else -.82
	var edge := Color("254055")
	var moss := Color("316c58")
	var water := Color("178993")
	var profile := [[-1.8,-3.15,LAKE],[-2.04,-2.44,edge],[-2.04,-2.31,GOLD],
		[-2.12,-1.89,LAKE],[-2.12,-1.81,BRASS],[-1.86,-1.81,moss],
		[-1.83,-1.99,LAKE],[-1.38,-1.99,water],[-1.38,-1.79,LAKE],
		[-1.24,-1.79,GOLD],[-1.14,-1.86,GREEN.darkened(.33)],
		[1.14,-1.86,moss],[1.24,-1.79,GREEN.darkened(.33)],[1.38,-1.79,GOLD],
		[1.38,-1.99,LAKE],[1.83,-1.99,water],[1.86,-1.81,LAKE],[2.12,-1.81,moss],
		[2.12,-1.89,BRASS],[2.04,-2.31,LAKE],[2.04,-2.44,GOLD],[1.8,-3.15,edge]]
	var previous := []
	for j in 25:
		var x := 1.4+.84*j
		var z := bend*sin(PI*x/19.2)
		var section := []
		for p in profile: section.append(Vector3(x,p[1],z+p[0]))
		if j:
			for k in range(1,section.size()):
				m.quad(previous[k-1],section[k-1],section[k],previous[k],profile[k][2])
		if j==24 or not j:
			for k in range(1,section.size()):
				var a: Vector3 = section[k-1]
				var b: Vector3 = section[k]
				var mid := Vector3(x,-2.72,z)
				if j: m.quad(mid,a,a.lerp(b,.5),b,edge)
				else: m.quad(mid,b,a.lerp(b,.5),a,edge)
		if j%3==1:
			for side in [-1,1]:
				var at := Vector3(x,-1.76,z+side*1.97)
				c.drum(bed,at,.113,.21,GOLD,.074,8)
				c.drum(bed,at+U*.146,.076,.09,BRASS,.033,6)
		previous = section
	c.box(bed,X*.93-U*2.31,Vector3(1.49,.74,1.62),LAKE)
	map.Batch.bake_upright(bed,c.metal)
	m.attach(bed,c.metal)
	# Walkways cross the open water at alternating intervals, beneath
	# the tree bearings and above the highest water level.
	if i:
		var spans = c.group(bed,Vector3.ZERO)
		for x in [4.+1.1*sin(i*1.3),14.+3.*cos(i*.81)]:
			var wave := sin(PI*x/19.2)
			var a := bend*wave+1.96
			var b := inlet(i-1).z-inlet(i).z-bend*wave-1.96
			var mid := Vector3(x,-2.19,(a+b)*.5)
			c.box(spans,mid,Vector3(.64,.16,b-a),BARK)
			for side in [-1,1]:
				c.box(spans,mid+X*.29*side+U*.14,Vector3(.068,.19,b-a),GOLD)
			var ties := ceili((b-a)/.29)
			for t in ties:
				c.box(spans,mid+U*.097+Z*((t+.5)/ties-.5)*(b-a),Vector3(.51,.05,.095),BRASS)
		map.Batch.bake_upright(spans,c.metal)
	terraces.append(bed)

const SEED := .20
const SEAT := .254
const HUB_TOP := .15*1.385 # North gear face × bushing height
const RING_BORE := .43
const RING_SIDES := 24

func build(map,n: int,k: int):
	var c = map.city
	var at: Vector3 = slots[n]
	var prev: Vector3 = slots[n-1] if n%6 else inlet(n/6)
	var fixed = c.group(root,at)
	var r: float = O.TEETH[k]*.05
	var arm = c.group(fixed,(prev-at)*.5-U*1.26)
	var bearing := atan2(at.x-prev.x,at.z-prev.z)
	arm.rotation.y = bearing
	var span := at.distance_to(prev)
	c.box(arm,Vector3.ZERO,Vector3(1.18,.44,span),LAKE)
	for side in [-1,1]:
		c.box(arm,X*.53*side+U*.245,Vector3(.081,.081,span),BRASS)
		for j in 4: c.box(arm,X*.58*side+Z*span*(j-1.5)*.2,Vector3(.106,.28,.112),GOLD)
	c.drum(fixed,-U*2.1,r*.58,2.13,LAKE,r*.76,12)
	c.drum(fixed,-U*1.06,r*.89,.19,GOLD,r*.9,16)
	c.drum(fixed,-U*.78,r*.9,.43,GREEN.darkened(.4),r*.87,16)
	c.drum(fixed,-U*.545,r*.865,.071,LAKE,-1,16)
	c.drum(fixed,-U*.32,.192,.59,GOLD)
	for j in 9:
		var pos := Z.rotated(U,j*TAU/9)*r*.7
		c.drum(fixed,pos-U*.425,.063,.172,GOLD,.052,6)
	map.Batch.bake_upright(fixed,c.metal)
	var gear = map.wheel(root,at,O.TEETH[k],c.COPPER if n%2 else c.BRASS)
	var collar: Node3D
	if wheels:
		collar = wheels.front().collar.duplicate()
		gear.add_child(collar)
	else:
		collar = c.group(gear,Vector3.ZERO)
		# The rotating tray seats on the gilt hub, above the spokes.
		c.drum(collar,U*(HUB_TOP+SEAT)*.5,.66,SEAT-HUB_TOP,LAKE,.65,24)
		map.Batch.bake_upright(collar,c.metal)
	var tree := MeshInstance3D.new()
	tree.material_override = glass
	tree.position.y = SEAT
	gear.add_child(tree)
	wheels.append({"fixed":fixed,"collar":collar,"gear":gear,"tree":tree,"pollen":-2,"bearing":bearing,"weight":-1})

# The counterweight belongs to the wheel, independent of the growing
# crown. Fit or remove it without replacing the gear or resetting phase.
func fit_ring(w: Dictionary,weight: int,polished: bool):
	if w.weight==weight and w.get("polished",false)==polished: return
	w.polished = polished
	if w.has("ring"):
		w.gear.remove_child(w.ring)
		w.ring.free()
		w.erase("ring")
	w.weight = weight
	if weight<0: return
	var key := weight+3*int(polished)
	if not counterweights.has(key):
		var cap := M.new(true)
		cap.ring(RING_BORE,.63,SEAT+.012,.024,GOLD,RING_SIDES,M.SEATED)
		# Low cabochons clear the lowest fir leaves at every growth stage.
		var jewels := 8 if polished else 4
		for i in jewels:
			var start := cap.vertices.size()
			jewel(cap,Z.rotated(U,i*TAU/jewels)*.54,.084,PALETTE[weight] if i%2==0 or not polished else Color("fff7cc"))
			for j in range(start,cap.vertices.size()):
				cap.vertices[j].y = SEAT+.024+.022*(1.+cap.vertices[j].y/.084)
		counterweights[key] = cap.bake()
	var ring := MeshInstance3D.new()
	ring.mesh = counterweights[key]
	ring.material_override = glass
	w.gear.add_child(ring)
	w.ring = ring

func arrange(map,s):
	var o: Dictionary = s.fleet.orchard
	var row := O.row(s)
	while starts.size()<=row:
		terrace(map,starts.size())
		starts.append(map.wheel(root,inlet(starts.size()),32,map.city.BRASS))
	for i in starts.size():
		starts[i].visible = i<=row
		terraces[i].visible = i<=row
	var fitted: int = o.trees.size()
	var keep := 0
	while keep<mini(wheels.size(),fitted) and layout[keep]==o.trees[keep]: keep += 1
	while wheels.size()>keep:
		var old: Dictionary = wheels.pop_back()
		old.fixed.queue_free()
		old.gear.queue_free()
	layout = o.trees.duplicate()
	prior = o.done
	slots.clear()
	var previous := 32
	for i in (row+1)*6:
		var prev: Vector3 = slots.back() if i%6 else inlet(i/6)
		var teeth: int = O.TEETH[layout[i] if i<fitted else O.climate(i)]
		slots.append(step(prev,i,previous if i%6 else 32,teeth))
		previous = teeth
	for n in range(keep,fitted):
		build(map,n,layout[n])
	for n in fitted:
		var w: Dictionary = wheels[n]
		# A long offline step may have completed several queued trees.
		if n<prior: w.tree.scale = Vector3.ONE
		fit_ring(w,O.weight(s,n),O.saving(s,n)==O.POLISHED)
		var picked := O.picked(s,n)
		if w.get("picked",false)!=picked: w.pollen = -2
		w.picked = picked

# Both districts fit in the wide camera. Close views retain per-part
# culling. Never group joints by name or assume they share a phase.
func ungroup():
	for batch in batches:
		batch.enable(false)
		batch.free()
	batches.clear()

func overview(map):
	if not inside or not wide:
		if batches: ungroup()
		return
	if not batches:
		batches = map.Instances.districts(map,[map.foundry.root,root])
	for batch in batches: batch.sync_group(true)

func sync(map,s):
	if not O.open(s):
		if batches: ungroup()
		if root: root.hide()
		return
	O.init(s)
	if not root:
		root = map.city.group(map,Vector3.ZERO)
		basin(map.city)
		glass = ShaderMaterial.new()
		glass.shader = preload("res://terrace.gdshader")
		glass.set_shader_parameter("painted_batch",true)
	root.position = map.foundry.root.position
	root.show()
	var o: Dictionary = s.fleet.orchard
	var cargo: Dictionary = o.get("weights",{})
	if prior!=o.done or layout!=o.trees or loaded!=cargo:
		loaded = cargo.duplicate()
		if batches: ungroup()
		arrange(map,s)
	for i in O.row(s)+1:
		var phi: float = map.foundry.shops[i*5+4].phase
		starts[i].rotation.y = fmod(phi,TAU)
		var source := 32
		for n in range(i*6,mini(i*6+6,wheels.size())):
			var w: Dictionary = wheels[n]
			var teeth: int = O.TEETH[layout[n]]
			phi = map.city.mesh_phase(w.bearing,phi,source,teeth)
			w.phase = phi
			w.gear.rotation.y = fmod(phi,TAU)
			source = teeth
			if w.pollen!=o.grafts[n]:
				if batches: ungroup()
				w.pollen = o.grafts[n]
				w.tree.mesh = crown(layout[n],w.pollen,w.picked)
			if n>=o.done:
				var u := O.progress(s) if n==o.done else 0.
				w.tree.scale = Vector3.ONE*lerpf(SEED,1.,smoothstep(0.,1.,u))

	if held==EXTEND or preview_count: preview_train(map)
	overview(map)

func outlet(g,first: int) -> Vector2:
	if first%6: return point(g,first-1)
	return g.screen_point(root.global_position+inlet(first/6)+U*.46)

func span_length(g,p: Vector2) -> int:
	if held!=EXTEND or not inside or wide or origin!=layout.size(): return 0
	var length := hit(g,p)-origin+1
	return length if length>0 and length<=limit else 0

func preview_train(map):
	var length := span_length(map.get_parent(),map.pointer)
	for j in range(length,preview_count): preview_wheels[j].hide()
	preview_count = length
	if not length: return
	var prev: Vector3 = inlet(origin/6) if origin%6==0 else slots[origin-1]
	# A full inlet revolution advances a 24-tooth follower by 4/3
	# turns. Preserve the unwrapped phase across the preview handoff.
	var phase: float = map.foundry.shops[origin/6*5+4].phase if origin%6==0 else wheels[origin-1].phase
	var source: int = 32 if origin%6==0 else O.TEETH[layout.back()]
	for j in length:
		if j==preview_wheels.size():
			var wheel = map.wheel(root,Vector3.ZERO,32,map.city.BRASS)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("52f5e1b8")
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.emission_enabled = true
			mat.emission = Color("165854")
			wheel.get_child(0).material_override = mat
			wheel.get_child(0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			preview_wheels.append(wheel)
		var ghost: Node3D = preview_wheels[j]
		var teeth: int = O.TEETH[O.climate(origin+j)]
		var at: Vector3 = slots[origin+j]
		phase = map.city.mesh_phase(atan2(at.x-prev.x,at.z-prev.z),phase,source,teeth)
		ghost.get_child(0).mesh = map.city.castings(teeth*.05,teeth,map.N.FACE,map.city.BRASS,true,true)[1]
		ghost.position = at
		ghost.rotation.y = fmod(phase,TAU)
		ghost.show()
		prev = at
		source = teeth

func listen(g):
	if not inside:
		heard = -1
		return
	var n := O.count(g.state)
	var delivery: int = g.state.fleet.orchard.get("delivery",-1)
	if delivery>=0 and heard==n and heard_delivery!=delivery:
		g.play_sound(MATCHED,-10.,point(g,delivery).x,1.12 if O.saving(g.state,delivery)==50 else 1.)
	heard_delivery = delivery
	if heard>=0 and n>heard:
		if n/6>heard/6:
			g.play_sound(g.BELL,-9.)
		else:
			var kind: int = g.state.fleet.orchard.trees[n-1]
			g.play_sound(MATURE,-10.,point(g,n-1).x,[1.5,1.25,1.][kind])
	heard = n

func card(k: int) -> Rect2:
	return Rect2(812,216+k*68,394,61)

func point(g,i: int) -> Vector2:
	return g.screen_point(root.global_position+slots[i]+U*.46)

func tip_point(g,n: int) -> Vector2:
	var tree: MeshInstance3D = wheels[n].tree
	return g.screen_point(tree.to_global(U*(HEIGHT[layout[n]]+.17)))

func hit(g,p: Vector2) -> int:
	var row := O.row(g.state)
	for i in range(row*6,row*6+6):
		if point(g,i).distance_to(p)<=35: return i
	return -1

func press(g,p: Vector2) -> bool:
	held = -1
	var s = g.state
	if not inside:
		if g.north.foundry.inside and not g.north.foundry.wide and O.open(s) and LINK.has_point(p):
			held = 101
			return true
		return false
	if wide:
		held = 102
		return true
	if O.cloth(s)>=0 and not O.ripe(s):
		for j in 2:
			if reel(j).has_point(p):
				held = REEL+j
				cloth = O.cloth(s)
				return true
	if O.varieties(s)==9 and O.count(s)<O.SIZE:
		for k in 3:
			if dial(k).has_point(p):
				held = PRESS+k
				return true
	if O.fits(s):
		var first: int = s.fleet.orchard.trees.size()
		if (first%6==0 or first>O.count(s)) and not O.ripe(s) and outlet(g,first).distance_to(p)<35:
			limit = O.reach(s)
			if limit:
				origin = first
				held = EXTEND
				return true
		for k in 3:
			if card(k).has_point(p):
				held = 80+k
				return true
	for k in 4:
		if g.north.organ.button(k+4).has_point(p): held = 90+k
	if UNDO.has_point(p): held = 99
	var id := hit(g,p)
	var n := O.count(s)
	graft_at = n
	if id<0 and n%6==0 and O.ready(s):
		for donor in range(n-6,n):
			if point(g,donor).distance_to(p)<=35:
				held = donor
				return true
	if id>=0 and id<O.count(s): held = id
	elif O.early(s) and (id==n or tip_point(g,n).distance_to(p)<26.):
		held = CUT
		picked_at = n
	elif O.ripe(s) and (id==O.count(s) or tip_point(g,O.count(s)).distance_to(p)<32.):
		held = 103
		picked_at = O.count(s)
	return true

func warn(message: String):
	notice = message
	until = Time.get_ticks_msec()+2400

func release(g,p: Vector2):
	var length := span_length(g,p)
	var k := held
	held = -1
	var s = g.state
	if k==101:
		if LINK.has_point(p): g.north.view_opal(g)
		return
	if k==102:
		g.north.view_opal(g)
		return
	if k<0 or not inside: return
	var o: Dictionary = s.fleet.orchard
	notice = ""
	if k in [REEL,REEL+1]:
		if not O.prepare(s,cloth,k-REEL,hit(g,p)):
			warn("Drag a reel to a tree at 30% growth or later")
			return
		g.play_sound(g.SEAT,-7.,p.x)
		g.save()
		return
	if k==CUT:
		var dest := hit(g,p)
		if not O.reserve(s,picked_at,dest):
			if picked_at!=O.count(s) or O.progress(s)>=O.RIPEN:
				warn("Polish closed at 60%   •   The press has already delivered" if picked_at==O.count(s) and O.picked(s,picked_at) else "Polish closed at 60%")
			return
		g.play_sound(g.LATCH,-7.,p.x)
		g.save()
		return
	if k in range(PRESS,PRESS+3):
		var color := k-PRESS
		if not dial(color).has_point(p): return
		if not O.toggle(s,color):
			warn("Start matching grafts in two rows to unlock Auto")
			return
		g.play_sound(g.LATCH,-7.,p.x)
		g.save()
		return
	if k==EXTEND:
		if not length: return
		var price := O.cost(origin,length)
		if not O.extend(s,origin,length):
			warn("Need %dM brass"%[price/1000000] if price>s.brass else "Choose a new socket")
			return
		g.play_sound(PLANT,-6.,p.x)
		g.save()
		return
	if k==103:
		var dest := hit(g,p)
		if not O.send(s,picked_at,dest):
			warn("Drop the opal on a highlighted empty ring")
			return
		var timing := "now" if dest<picked_at else "when growth starts"
		warn("Socket %d   •   %d%% less load %s"%[dest%6+1,O.reduction(dest,O.weight(s,dest)),timing])
		var bloom := dest>picked_at and O.paired(s,dest,O.weight(s,dest))
		if bloom: warn("Socket %d   •   Graft matched   •   %d%% fewer turns"%[dest%6+1,O.BLOOM])
		g.play_sound(MATCHED if bloom or O.weight(s,dest)==O.climate(dest) else OPAL,-7.,point(g,dest).x)
		g.save()
		return
	if k==99:
		if not UNDO.has_point(p) or not O.undo(s): return
		g.play_sound(g.LATCH,-7.,p.x)
	elif k>=90:
		if not g.north.organ.button(k-86).has_point(p): return
		if k==93: s.Honey.allocate(s,0)
		else:
			if s.Honey.shifting(s): s.Honey.allocate(s,0)
			s.Honey.shift(s,k-90)
		g.play_sound(g.SEAT,-6.,p.x)
	elif k>=80:
		if hit(g,p)!=o.trees.size():
			warn("Drag a tree onto the gold socket")
			return
		if not O.plant(s,k-80):
			if not O.stock(s,k-80): warn("Both trees of this kind are planted")
			elif s.Honey.pending(s): warn("Wait for the bee to finish")
			else: warn("Need more brass or a free slot")
			return
		g.play_sound(PLANT,-6.,point(g,o.trees.size()-1).x,[1.12,1.,.89][k-80])
	else:
		var id := hit(g,p)
		if graft_at!=O.count(s):
			warn("The tree matured   •   Choose a new graft")
			return
		if id>graft_at:
			var added := O.spread(s,k,id)
			if not added:
				warn("Discover all nine varieties to graft queued trees" if O.varieties(s)<9 else "Drag to a planted tree without a graft")
				return
			warn("%s pollen   •   %d new grafts"%[O.TREE[o.trees[k]],added])
			g.play_sound(GRAFT,-6.,point(g,id).x,[1.08,1.,.93][o.trees[k]])
			g.save()
			return
		var before := O.varieties(s)
		if not O.graft(s,k,id):
			warn("Drag to another tree after %d%% growth"%O.graft_percent(s))
			return
		var discovered := O.varieties(s)>before
		warn(("New variety   •   " if discovered else "Grafted   •   ")+O.TREE[o.trees[id]]+" × "+O.TREE[o.trees[k]])
		if discovered and O.varieties(s)==9: warn("Catalogue complete   •   Starloom Copy after 2 tapestries")
		elif discovered and O.varieties(s)%3==0: warn("New variety   •   Queue expanded to %d slots"%O.capacity(s))
		g.play_sound(GRAFT,-6.,point(g,id).x,[1.08,1.,.93][o.trees[k]])
	g.save()

func silk_overlay(h,tip: String,prompt: bool) -> String:
	var g = h.game
	var s = g.state
	var index := O.cloth(s)
	if index<0 or (O.ripe(s) and held not in [REEL,REEL+1]): return tip
	var pair := O.dyes(s,index)
	var drag := held in [REEL,REEL+1] and cloth==index
	var tool := held-REEL
	var to := hit(g,g.north.pointer) if drag else -1
	var k := O.fibre(s,to)
	var preview := O.preview_dyes(pair,tool,k) if k>=0 else pair
	for j in 2:
		var box := reel(j)
		var dye: int = preview[j]
		var tint: Color = PALETTE[dye] if dye>=0 else h.GOLD
		var p := box.position
		h.panel(p.x,p.y,box.size.x,box.size.y,h.INK,h.MINT if tool==j else h.EDGE,12)
		# Brass cheeks and a wound core echo the Starloom bobbins.
		for side in [-1,1]:
			h.draw_rect(Rect2(p+Vector2(11,25+15*side),Vector2(35,4)),BRASS)
		h.draw_rect(Rect2(p+Vector2(16,14),Vector2(25,26)),tint)
		for line in 5:
			h.draw_line(p+Vector2(16,19+line*5),p+Vector2(41,14+line*5),Color(h.INK,.45),2.)
		var name: String = "Twist" if j==O.TWIST else "Wax"
		var detail := "⅓ fewer turns" if j==O.TWIST else "40% less torque"
		var yarn: String = s.Weave.YARN[dye] if dye>=0 else "Drag to tree"
		h.label(p.x+57,p.y+22,name+"   •   "+yarn,17,h.MINT if dye>=0 else h.GOLD,true)
		h.label(p.x+57,p.y+43,"Cloth %d   •   "%(index+1)+detail,15,h.WHITE)
	if drag:
		var source := reel(tool).get_center()+Vector2(0,32)
		for id in range(O.row(s)*6,O.count(s)+1):
			var dye := O.fibre(s,id)
			if dye<0: continue
			var p := point(g,id)
			h.ring(p,34,h.MINT if id==to else h.GOLD)
			h.panel(p.x-36,p.y-16,72,32,h.INK,h.GOLD,10)
			h.label(p.x-36,p.y+6,s.Weave.YARN[dye],16,h.WHITE,true,72)
		var end: Vector2 = point(g,to) if k>=0 else g.north.pointer
		if end.distance_to(source)>55.: g.north.arrow(h,source,end.move_toward(source,36.),h.MINT)
		if k<0: return "Drag to a tree at 30% growth or later   •   Release away to cancel"
		if pair[tool]==k: return "Release to remove this finish"
		var action: String = "Swap finishes" if pair[1-tool]==k else O.TREE[k]+" → "+s.Weave.YARN[k]
		if tool==O.TWIST: return action+"   •   %.1f → %.1f turns per bobbin"%[s.Weave.TURNS[k],s.Weave.TURNS[k]*2./3.]
		return action+"   •   %.1f → %.1f N·m per bobbin"%[s.Weave.LOAD[k],s.Weave.LOAD[k]*.6]
	if prompt and held<0:
		var hint := O.silk_hint(s)
		if hint.x>=0:
			h.ring(point(g,hint.y),34,h.GOLD)
			if hint.x==O.WAX:
				var dye := O.fibre(s,hint.y)
				return "Starloom   •   Drag Wax to %s for lighter %s yarn"%[O.TREE[dye],s.Weave.YARN[dye]]
			return "Starloom   •   Drag Twist to a tree at 30% growth or later"
		if pair.x>=0 and pair.y>=0 and not O.early(s): return "Cloth %d ready   •   Drag again to change yarn before the row ends"%(index+1)
	return tip

func overlay(h) -> Array:
	var g = h.game
	var s = g.state
	var o: Dictionary = s.fleet.orchard
	var n := O.count(s)
	var row := O.row(s)
	var next: int = o.trees.size()
	var free := O.fits(s)
	var title := "Opal Orchard   •   Row %d / 12   •   %d trees"%[row+1,n]
	if wide: return [title,"V or tap to return to the orchard"]
	var tip := "Drag a tree to the gold socket   •   Two of each kind per row"
	if not free: tip = "V for orchard view   •   Graft between mature trees to find new varieties"
	if O.active(s) and n%6==0 and free:
		tip = "Queue the next tree while the first one grows"
	if O.active(s) and n>0 and not O.ready(s) and not free:
		tip = "Graft at %d%% growth   •   Drag a mature tree onto the sprout"%O.graft_percent(s)
	if O.ready(s):
		var pollen: int = o.grafts[n]
		if pollen<0: tip = "Drag a mature tree onto the growing tree to graft it"
		else:
			var action := "Queue the next tree" if free else "V for orchard view"
			tip = "%s graft   •   %d%% less torque   •   %s"%[O.TREE[pollen],O.relief(n,pollen),action]
	if n==72:
		tip = "Drag between trees to complete the catalogue   •   V for orchard view"
		if O.varieties(s)==9: tip = "All nine varieties found   •   V for orchard view"
	var across := n%6==0 and O.ready(s)
	if across and o.grafts[n]<0: tip = "Drag a tree from the previous row to graft the first sapling"
	var ripe := O.ripe(s) and held not in [REEL,REEL+1]
	var suggested := O.opal_target(s) if ripe else -1
	var bloom_target := suggested if suggested>n and O.paired(s,suggested,O.fruit(s,n)) else -1
	var aiming := ripe and held==103 and picked_at==n
	var gesture := O.graft_hint(s)
	var pick := gesture.x if gesture.y>=n else -1
	var guide := O.guide(s) if free and held<0 and pick<0 else 0
	var planned := O.planned_pair(s) if not ripe and pick<0 else -1
	var early := O.early(s)
	var reserved: int = o.get("reserved",-1)
	if reserved>=0: planned = reserved
	var length := span_length(g,g.north.pointer)
	var first_pair := n==0 and next==2
	if first_pair and not ripe:
		tip = "Drag the crown opal to the second gear at 60% growth" if not O.picked(s,0) else "Graft the first tree onto the second when it reaches 30%"
	var assist := O.destination(s,n) if O.active(s) else -1
	if assist>=n: assist = -1
	if ripe and held in [-1,103]:
		tip = "Drag the opal to a queued tree   •   Match climate for 40% less load" if not aiming else "Choose a socket   •   Load falls when growth starts"
		var back := false
		var ahead := false
		for i in range(row*6,next):
			if O.returning(s,i): back = true
			if O.waiting(s,i): ahead = true
		if first_pair: tip = "Drag the opal from the crown to the ring on the second gear"
		if back:
			tip = "Drag the opal to a mature tree for help now"
			if ahead: tip = "Drag the opal back for help now or ahead for later"
			elif aiming: tip = "Choose a mature tree to help the growing tree now"
		if not aiming and suggested>=0:
			var when := "now" if suggested<n else "when it grows"
			tip = "Drag the opal to %d   •   %d%% less load %s"%[suggested%6+1,O.reduction(suggested,O.fruit(s,n)),when]
		if bloom_target>=0:
			tip = "Match the opal to graft %d   •   %d%% fewer turns"%[bloom_target%6+1,O.BLOOM]
		if aiming:
			var to := hit(g,g.north.pointer)
			if O.returning(s,to) or O.waiting(s,to):
				var saving := O.reduction(to,O.fruit(s,n))
				var load := O.load_at(s) if to<n else O.demand(s,to,o.trees[to])*(1.-.01*O.relief(to,o.grafts[to]))
				var when := "Now" if to<n else "At socket %d"%[to%6+1]
				tip = "%s   •   %.1f → %.1f N·m   •   −%d%% load"%[when,load,load*(1.-.01*saving),saving]
				if to>n and O.paired(s,to,O.fruit(s,n)): tip += "   •   −%d%% turns"%O.BLOOM
	var multi := gesture.y>n
	if planned>=0 and held<0 and pick<0:
		tip = "Keep %s pollen   •   At 60%% send its opal to socket %d"%[O.TREE[O.fruit(s,n)],planned%6+1]
	if held<0 and not ripe and pick>=0:
		var from := point(g,pick)
		var end := point(g,gesture.y)
		var kind: int = o.trees[pick]
		var reward := "New variety" if not o.book & (1<<(o.trees[n]*3+kind)) else "Known variety"
		tip = "Drag %s to sprout   •   −%d%% load   •   %s"%[O.TREE[kind],O.relief(n,kind),reward]
		if across: tip = "Drag %s up from the row below   •   %s"%[O.TREE[kind],reward]
		if o.grafts[n]>=0: tip = "Graft %s onto the sprout   •   25%% → 43%% less load"%O.TREE[kind]
		if multi: tip = "Drag %s%s to socket %d   •   Graft %d trees"%[O.TREE[kind]," from below" if across else "",gesture.y%6+1,next-n]
		h.draw_circle(from,35,h.INK,false,6,true)
		h.ring(from,35,h.MINT)
		if across:
			h.panel(from.x-32,from.y-15,64,30,h.INK,h.MINT,10)
			h.label(from.x-32,from.y+6,O.TREE[kind],15,h.MINT,true,64)
		if from.distance_to(end)>85.:
			g.north.arrow(h,from.move_toward(end,38.),end.move_toward(from,39.),h.MINT,false)
		if multi:
			h.ring(end,32,h.MINT)
			h.panel(end.x-44,end.y-80,88,29,h.INK,h.MINT,9)
			h.label(end.x-44,end.y-60,"Graft ×%d"%(next-n),16,h.MINT,true,88)
	var group := O.span(s,held,hit(g,g.north.pointer)) if held in range(72) and graft_at==n else []
	var colors := [Color("ff9dbb"),Color("ffcd77"),Color("86e7ff")]
	if across and (o.grafts[n]<0 or held in range(n-6,n)):
		for donor in range(n-6,n):
			var tint: Color = colors[o.trees[donor]]
			h.ring(point(g,donor),30,tint)
	# Keep socket numbers readable along a long drag.
	var hovered := hit(g,g.north.pointer) if held==CUT else -1
	var show_polish := held<0 and planned>=0 and not guide
	if early and reserved<0 and O.automatic(s,O.fruit(s,n)) and O.silk_hint(s).x>=0: show_polish = false
	if early and (held==CUT or show_polish):
		var start := point(g,n)
		h.ring(start,31,h.MINT)
		var end: Vector2 = g.north.pointer if held==CUT else point(g,planned)
		if hovered>n and O.waiting(s,hovered) and O.paired(s,hovered,O.fruit(s,n)): end = point(g,hovered)
		if start.distance_to(end)>70.:
			g.north.arrow(h,start.move_toward(end,33.),end.move_toward(start,35.),h.MINT,false)
	for id in range(row*6,row*6+6):
		var p := point(g,id)
		var tint: Color = h.GOLD if id==next and free else (h.MINT if id<next else h.FAINT)
		var text: String = O.CLIMATE[O.climate(id)]
		if (aiming or (first_pair and ripe)) and (O.returning(s,id) or O.waiting(s,id)):
			var saving := O.reduction(id,O.fruit(s,n))
			tint = h.GOLD if saving==40 else h.MINT
			h.ring(p,31,tint)
			text = "−%d%%"%saving
			h.panel(p.x-34,p.y-72,68,30,h.INK,tint,9)
			h.label(p.x-34,p.y-51,O.CLIMATE[O.climate(id)],15,tint,true,68)
		elif id>=n and (id>n or not O.active(s)):
			if id>=next:
				if id<next+maxi(guide,length): tint = h.MINT
				if id<next+length:
					text = O.TREE[O.climate(id)]
				else:
					h.draw_circle(p,23,h.INK)
					h.ring(p,23,tint)
					h.label(p.x-23,p.y+6,str(id%6+1),18,tint,true,46)
			else:
				text = O.TREE[o.trees[id]]
				var weight := O.weight(s,id)
				if weight>=0:
					h.ring(p,28,colors[weight])
					h.draw_circle(p+Vector2(17,-17),7,colors[weight])
		elif id==n:
			var u := O.progress(s)
			h.draw_arc(p,35,-PI/2,TAU*u-PI/2,48,h.GOLD,4,true)
			if early:
				var mark := Vector2.UP.rotated(TAU*O.RIPEN)
				h.draw_line(p+mark*30.,p+mark*40.,h.MINT,4.,true)
			if O.ready(s): h.ring(p,31,h.MINT)
			text = "%d%%"%(u*100)
		else:
			if id==assist and held<0:
				h.ring(p,32,h.GOLD)
				tint = h.GOLD
			elif not aiming and (O.ready(s) or held in range(72)): h.ring(p,30,colors[o.trees[id]])
			text = O.TREE[o.trees[id]]
		var offer := bloom_target>=0 and id>n and O.waiting(s,id) and O.paired(s,id,O.fruit(s,n))
		var paired := id>n and id<next and O.paired(s,id,O.weight(s,id))
		if held in [REEL,REEL+1]:
			pass # Yarn targets replace all graft and opal callouts during the drag.
		elif offer or paired:
			var y := p.y-(103 if offer and aiming else 76)
			var ink: Color = h.GOLD if offer else h.MINT
			h.ring(p,34,ink)
			if offer and not aiming:
				h.draw_circle(p,14,h.INK)
				h.label(p.x-14,p.y+6,str(id%6+1),17,ink,true,28)
			h.panel(p.x-38,y,76,26,h.INK,ink,8)
			h.label(p.x-38,y+18,"−%d%% turns"%O.saving(s,id),14,ink,true,76)
		elif early and (id==planned or held==CUT) and O.waiting(s,id) and O.paired(s,id,O.fruit(s,n)):
			var tint_cut: Color = h.MINT if id==reserved else h.GOLD
			var gain := advantage(n,id)
			if is_finite(gain) and gain<-.05 and id!=reserved: tint_cut = colors[0]
			h.ring(p,33,tint_cut)
			if id==hovered: h.ring(p,37,h.WHITE)
			h.draw_circle(p,14,h.INK)
			h.label(p.x-14,p.y+6,str(id%6+1),16,tint_cut,true,28)
			h.panel(p.x-38,p.y-78,76,28,h.INK,tint_cut,9)
			var caption := "Polish"
			if is_finite(gain): caption = "%+.1f s"%(-gain) if absf(gain)>=.05 else "Even"
			if id==reserved: caption = "Set 50%"
			h.label(p.x-38,p.y-58,caption,15,tint_cut,true,76)
		elif id==planned and held<0:
			h.ring(p,32,h.MINT)
			h.panel(p.x-42,p.y-78,84,27,h.INK,h.MINT,9)
			h.label(p.x-42,p.y-59,"At 60% → "+str(id%6+1),15,h.MINT,true,84)
		elif id in group or (id>n and id<next and o.grafts[id]>=0 and not ripe):
			var pollen: int = o.trees[held] if id in group else o.grafts[id]
			var ink: Color = colors[pollen]
			var y := p.y-78.
			h.panel(p.x-32,y,64,27,h.INK,ink,9)
			h.label(p.x-32,y+19,"−%d%%"%O.relief(id,pollen),15,ink,true,64)
			if id in group: h.ring(p,31,ink)
		# Leave the path from a previous-row donor to its socket clear.
		if across and pick>=0 and held<0 and id!=n:
			var a := point(g,pick)
			var b := point(g,gesture.y)
			var label := p+Vector2(0,57)
			if Geometry2D.get_closest_point_to_segment(label,a,b).distance_to(label)<40.: continue
		h.panel(p.x-34,p.y+42,68,30,h.INK,tint,9)
		h.label(p.x-34,p.y+63,text,15,tint,true,68)
	if early and (held==CUT or show_polish):
		tip = "Drag the growing gear to %d before 60%%   •   Polish for 50%% fewer turns"%(planned%6+1) if planned>=0 else "Drag to a matching graft before 60%"
		var gain := advantage(n,planned)
		if gain>=.05 and is_finite(gain):
			tip = "Drag to %d before 60%%   •   Save %.1f s over Auto on this queue"%[planned%6+1,gain]
		if held==CUT:
			tip = "Release on a ring   •   Repeat on a set ring to cancel"
			if gains and is_finite(gain): tip = "Release on a ring   •   Red adds time compared with Auto"
			var delta := advantage(n,hovered)
			if hovered==reserved and reserved>=0: tip = "Release to cancel the polish on %d"%(reserved%6+1)
			elif is_finite(delta) and absf(delta)>=.05:
				tip = "Polish %d   •   Queue finishes %.1f s %s than Auto"%[hovered%6+1,absf(delta),"earlier" if delta>0. else "later"]
		elif reserved>=0: tip = "Opal set for %d   •   Delivers at 60%%   •   Repeat the drag to cancel"%(reserved%6+1)
	if ripe:
		var opal := tip_point(g,n)
		var color: Color = colors[O.fruit(s,n)]
		h.ring(opal,17,GOLD)
		# Clear the climate plates of both neighbours during a drag.
		var top := opal.y-58.
		if aiming or first_pair:
			for i in range(maxi(row*6,n-1),mini(next,n+2)):
				if O.returning(s,i) or O.waiting(s,i): top = minf(top,point(g,i).y-110.)
		if bloom_target>=0 or n+1<next and O.paired(s,n+1,O.weight(s,n+1)):
			top = minf(top,point(g,n+1).y-(141 if aiming else 114))
		if top+30<opal.y-21:
			h.draw_line(Vector2(opal.x,top+30),opal-Vector2(0,17),color,2.,true)
		h.panel(opal.x-52,top,104,30,h.INK,color,9)
		h.label(opal.x-52,top+21,O.TREE[O.fruit(s,n)]+" opal",15,color,true,104)
		if held<0 and suggested>=0:
			var dest := point(g,suggested)
			h.ring(dest,30,h.MINT)
			h.draw_circle(dest,15,h.INK)
			h.label(dest.x-15,dest.y+6,str(suggested%6+1),17,h.MINT,true,30)
			g.north.arrow(h,opal,dest.move_toward(opal,21.),h.MINT)
		if aiming:
			g.north.arrow(h,opal,g.north.pointer,color)
			h.draw_circle(g.north.pointer,10,color)
	if guide or (held==EXTEND and origin==next and next<72):
		var start := outlet(g,next)
		var last := next+maxi(guide,length)-1
		var end: Vector2 = point(g,last) if guide or length else g.north.pointer
		h.ring(start,32,h.MINT)
		if guide or length:
			# Leave room above the torque and paired-opal labels.
			var rise := Vector2(0,104 if next>n+1 and (o.grafts[next-1]>=0 or O.weight(s,next-1)>=0) else 58)
			var offset := Vector2(48,0) if rise.y>58 else Vector2.ZERO
			if offset.x:
				h.draw_line(start+Vector2(26,-18),start+offset-Vector2(0,28),h.MINT,2.,true)
				h.draw_line(start+offset-Vector2(0,28),start+offset-rise,h.MINT,2.,true)
			else: h.draw_line(start-Vector2(0,32),start-rise,h.MINT,2.,true)
			h.draw_line(end-Vector2(0,40 if length else 25),end-rise,h.MINT,2.,true)
			g.north.arrow(h,start+offset-rise,end-rise,h.MINT)
		elif start.distance_to(end)>36:
			g.north.arrow(h,start,end,h.MINT)
		if guide:
			tip = "Pull the shaft to socket %d   •   %dM brass   •   Match the climate"%[last%6+1,O.cost(next,guide)/1000000]
		elif length:
			var names := PackedStringArray()
			for i in range(next,next+length): names.append(O.TREE[O.climate(i)])
			var price := O.cost(next,length)
			tip = " + ".join(names)+"   •   %dM brass"%[price/1000000]
			if price>s.brass: tip = "Need %dM brass   •   Choose fewer sockets"%[price/1000000]
		else: tip = "Drag through empty sockets   •   Release away to cancel"
	if held in range(80,83): g.north.arrow(h,card(held-80).get_center(),g.north.pointer,h.GOLD)
	var total := O.varieties(s)
	var preview := -1
	var lost_match := -1
	if total<9 and held<0 and not ripe and pick<0 and not free:
		var pair := gesture
		if pair.x>=0:
			var a := point(g,pair.x)
			var b := point(g,pair.y)
			h.ring(a,34,h.MINT)
			h.ring(b,34,h.GOLD)
			for id in [pair.x,pair.y]:
				var pos := point(g,id)-Vector2(0,52)
				var color: Color = h.MINT if id==pair.x else h.GOLD
				h.draw_circle(pos,14,h.INK)
				h.ring(pos,14,color)
				h.label(pos.x-14,pos.y+6,str(id%6+1),16,color,true,28)
			g.north.arrow(h,a,b.move_toward(a,18.),h.GOLD)
			preview = o.trees[pair.y]*3+o.trees[pair.x]
			tip = "New variety   •   Drag %s at %d onto %s at %d"%[O.TREE[o.trees[pair.x]],pair.x%6+1,O.TREE[o.trees[pair.y]],pair.y%6+1]
	if held in range(72) and graft_at==n:
		var start := point(g,held)
		if start.distance_to(g.north.pointer)>8.: g.north.arrow(h,start,g.north.pointer,h.MINT)
		if O.ready(s) and held>=O.donor_start(n) and held<n:
			var donor: int = o.trees[held]
			var discovery: bool = not o.book & (1<<(o.trees[n]*3+donor))
			tip = "%s graft   •   %d%% less load   •   %s"%[O.TREE[donor],O.relief(n,donor),"New variety" if discovery else "Known variety"]
		var target := hit(g,g.north.pointer)
		for id in range(row*6,mini(n+1,next)):
			if not O.can_graft(s,held,id): continue
			var cell: int = o.trees[id]*3+o.trees[held]
			var fresh: bool = not o.book & (1<<cell)
			if fresh: h.ring(point(g,id),35,h.GOLD)
			if id!=target: continue
			preview = cell
			var result := "Known variety"
			if fresh:
				result = "New variety   •   %d / 9"%(total+1)
				if total==8: result = "Unlock early Starloom Copy"
				elif total%3==2: result = "Unlock slot %d"%(O.capacity(s)+1)
			tip = "%s → %s   •   %s"%[O.TREE[o.trees[held]],O.TREE[o.trees[id]],result]
			if id==n:
				tip += "   •   −%d%% load"%O.relief(n,o.trees[held])
				var match_id := O.planned_pair(s)
				if match_id>=0 and not O.paired(s,match_id,o.trees[held]):
					lost_match = match_id%6+1
					tip = "Load relief %d%% → %d%%   •   Lose the opal match on %d"%[O.relief(n,o.grafts[n]),O.relief(n,o.trees[held]),lost_match]
	if group:
		var matches := 0
		for id in group:
			if O.climate(id)==o.trees[held]: matches += 1
		tip = "%s pollen   •   %d new grafts   •   %d climate matches"%[O.TREE[o.trees[held]],group.size(),matches]
	h.panel(791,116,440,550,h.INK,h.EDGE,20)
	h.label(812,155,"Opal Orchard",25,h.WHITE,true)
	if total==9:
		h.label(994,154,"Copy after 2 tapestries",16,h.GOLD,true,216)
		if n<O.SIZE:
			for k in 3:
				var box := dial(k)
				var stage := O.stamp(s,k)
				var desc := "Match to unlock Polish"
				if stage>0: desc = "Polish   •   1 / 2 rows"
				if stage<0: desc = "Auto on   •   Tap to stop" if O.automatic(s,k) else "Tap for Auto"
				h.panel(box.position.x,113,192,55,h.INK,colors[k],12)
				h.label(box.position.x,135,O.TREE[k]+" press",17,colors[k],true,192)
				h.label(box.position.x,157,desc,15,h.MINT if O.automatic(s,k) else h.WHITE,true,192)
			var info := "Grow matching grafts in two rows to automate that colour"
			if o.has("delivery"):
				var dest: int = o.delivery
				info = "%s → %d   •   %d%% fewer turns"%["Polished opal" if O.saving(s,dest)==50 else "Auto delivery",dest%6+1,O.saving(s,dest)]
			elif reserved>=0: info = "Polish set   •   Opal moves to socket %d at 60%%"%(reserved%6+1)
			elif early and planned>=0:
				info = "Polish before 60% for half the turns"
				if O.automatic(s,O.fruit(s,n)):
					info = "Auto → %d at 60%%   •   Drag early to polish instead"%(planned%6+1)
					if is_finite(advantage(n,planned)): info = "Auto → %d at 60%%   •   Hold the growing gear to compare times"%(planned%6+1)
			h.label(149,194,info,16,h.WHITE,true,598)
	else:
		h.label(1010,154,"%d planting slots"%O.capacity(s),16,h.MINT,true,200)
	var caption := "All twelve rows planted" if n==72 else "Growing   •   %d / %d slots in use"%[next-n,O.capacity(s)]
	if O.active(s):
		var rpm: float = s.Honey.rpm(s)*O.speed(s,o.trees[n])
		var load_text := "%s   %.1f rpm   •   Shaft +%.1f N·m"%[O.TREE[o.trees[n]],rpm,O.load_at(s)]
		if O.weight(s,n)>=0: load_text += "   •   Opal −%d%%"%O.reduction(n,O.weight(s,n))
		if assist>=0: caption = "Socket %d helping now   •   −%d%% load"%[assist%6+1,O.reduction(assist,O.weight(s,assist))]
		h.label(814,584,load_text,16,h.MINT)
	if free:
		var kind := O.climate(next)
		caption = "%s   •   %s needs 21%% fewer turns"%[O.CLIMATE[kind],O.TREE[kind]]
		if not O.stock(s,kind): caption = "%s already planted   •   Choose another tree"%O.TREE[kind]
		if guide: caption = "Pull to %d   •   Plant %d for %dM brass"%[next%6+guide,guide,O.cost(next,guide)/1000000]
		if length: caption = "Plant %d   •   Each needs 21%% fewer turns"%length
	elif O.blooming(s) and assist<0:
		caption = "Matched graft   •   %d%% fewer turns"%O.saving(s,n)
	h.label(812,193,caption,17,h.GOLD)
	if first_pair:
		# The donor cards are empty until the first tree matures.
		var picked := O.picked(s,0)
		var saving := O.reduction(1,o.trees[0])
		var load := O.demand(s,1,o.trees[1])
		var ink: Color = colors[o.trees[0]]
		h.panel(812,216,394,197,h.PANEL,ink,11)
		h.label(831,248,O.TREE[o.trees[0]]+" opal",21,ink,true)
		var status := "Ready to move" if ripe else "Ripens at 60% growth"
		if picked: status = "Fitted to the second gear"
		h.label(831,275,status,17,h.WHITE)
		h.draw_line(Vector2(831,295),Vector2(1186,295),h.EDGE)
		h.label(831,325,"%s   •   %s socket"%[O.TREE[o.trees[1]],O.CLIMATE[O.climate(1)]],18,h.WHITE,true)
		h.label(831,355,"%.1f → %.1f N·m   •   −%d%% load"%[load,load*(1.-saving*.01),saving],18,h.MINT)
		var match_text := "%s opals save 40%% in %s"%[O.TREE[o.trees[0]],O.CLIMATE[o.trees[0]]]
		h.label(831,389,match_text,16,h.GOLD)
	for k in range(0 if first_pair else 3):
		var box := card(k)
		var y := box.position.y
		var left := O.stock(s,k)
		var tint: Color = colors[k] if free and left else h.FAINT
		h.panel(812,y,394,61,h.PANEL,h.GOLD if held==80+k else tint,11)
		if not free:
			var parent := -1
			if O.active(s):
				for id in range(O.donor_start(n),n):
					if o.trees[id]==k: parent = id
			var hint := "Drag between mature trees"
			if O.active(s):
				if parent<0: hint = "No mature donor available"
				elif o.grafts[n]==k: hint = "Grafted on the active tree"
				else: hint = ("Match   •   " if O.climate(n)==k else "")+"%d%% less torque"%O.relief(n,k)
			var info: Color = colors[k] if parent>=0 or n==72 else h.FAINT
			h.label(825,y+23,"%s   •   %d teeth   •   %.2f× speed"%[O.TREE[k],O.TEETH[k],32./O.TEETH[k]],17,info,true)
			h.label(825,y+48,hint,16,info)
			continue
		h.label(825,y+23,"%s   •   %d teeth   •   %dM brass"%[O.TREE[k],O.TEETH[k],O.PRICE[k]/1000000],17,tint,true)
		var sub := "Both planted" if not left else "Queue full"
		if free and left:
			var v := O.forecast(s,next,k)
			sub = "%d left    %.2f×    %.1f / %.1f N·m   ~%ds"%[left,32./O.TEETH[k],v.x,v.y,roundi(v.z)]
		h.label(825,y+48,sub,16,tint)
	h.label(814,443,"Catalogue   %d / 9"%total,18,h.WHITE,true)
	var goal := "%d more for slot %d"%[3-total%3,O.capacity(s)+1]
	var reward := "9 unlock early Starloom Copy"
	if total==9:
		goal = "All varieties found" if n==72 else "Graft a line at 10%"
		reward = "Five planting slots unlocked"
		if multi or group:
			goal = "Graft the whole line"
			reward = "Match opals for −35% turns"
		elif lost_match>=0:
			goal = "Change pollen now?"
			reward = "Socket %d loses %d%% bonus"%[lost_match,50 if reserved>=0 else 35]
		elif planned>=0 or bloom_target>=0:
			var socket := maxi(planned,bloom_target)%6+1
			goal = "%s opal → %d"%[O.TREE[O.fruit(s,n)],socket]
			reward = "Send now for −35% turns" if ripe else "At 60% save 35% of turns"
			if reserved>=0: reward = "Polished   •   −50% turns"
			elif early: reward = "Auto 35%   •   Polish 50%" if O.automatic(s,O.fruit(s,n)) else "Polish early for −50% turns"
		elif O.blooming(s):
			goal = "Matched opal active"
			reward = "Growing in %d%% fewer turns"%O.saving(s,n)
	elif preview>=0 and not o.book & (1<<preview):
		reward = "%s → %s"%[O.TREE[preview%3],O.TREE[preview/3]]
	h.label(814,473,goal,16,h.MINT)
	h.label(814,499,reward,15,h.GOLD)
	h.label(1038,434,"Tree ↓   •   Donor →",15,h.FAINT)
	for i in 3:
		for j in 3:
			var p := Vector2(1080+41*j,451+25*i)
			if preview==i*3+j: h.ring(p,12,h.GOLD)
			h.draw_circle(p,10,colors[i])
			h.draw_circle(p,7,h.INK)
			if o.book & (1<<(i*3+j)): h.draw_circle(p,5,colors[j])
			else: h.draw_circle(p,2,colors[j])
	if next-n>1:
		h.panel(814,515,392,42,h.PANEL,h.EDGE,10)
		h.label(814,542,"Refund last tree",17,h.WHITE,false,392)
	elif O.active(s):
		var v: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
		h.label(814,544,"Drive %.1f / %.1f N·m   •   %.1f rpm"%[v.x,v.y,v.z],17,h.MINT)
	elif n==72:
		h.panel(814,515,392,42,h.PANEL,h.GOLD,10)
		h.label(814,542,"Starloom   [W]",17,h.GOLD,true,392)
	else: h.label(814,544,"Match pollen to climate for lighter loads",16,h.MINT)
	for k in 4:
		var box: Rect2 = g.north.organ.button(k+4)
		var on: bool = s.Honey.shifting(s) if k==3 else k==s.Honey.gear(s)
		var ink: Color = h.GOLD if on else h.WHITE
		h.panel(box.position.x,box.position.y,box.size.x,box.size.y,h.PANEL,ink if on else h.EDGE,11)
		h.label(box.position.x,box.position.y+29,["24 → 40","32 → 32","40 → 24","Auto"][k],16,ink,false,box.size.x)
	tip = silk_overlay(h,tip,not guide and gesture.x<0 and (not early or reserved>=0 or O.automatic(s,O.fruit(s,n))))
	if O.active(s) and s.Honey.forecast(s,s.Honey.gear(s)).z<=0.: tip = "Stalled   •   Select 24 → 40 and press 1"
	if held<0 and notice and Time.get_ticks_msec()<until and not ripe and not guide and gesture.x<0 and planned<0: tip = notice
	return [title,tip]
