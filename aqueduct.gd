extends RefCounted
const SPILL = preload("res://audio/spill.wav")
const R = preload("res://rainworks.gd")
const M = preload("res://metalwork.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const GOLD := Color("e39b42")
const LIGHT := Color("ffdf89")
const INK := Color("102033")
const SEA := Color("0c6069")
const AQUA := Color("48eff0")
const LEAF := Color("39b690")
const DYE := [Color("53b9ff"),Color("b987ff"),Color("ff626e")]
const LINK := Rect2(812,515,395,60)
var root: Node3D
var inside := false
var wide := false
var focus := -1
var heard := -1
var pending_sound := -1
var held := -1
var stage := -1
var lines := []
var outputs := []
var canals := []
var stations := []
var batches := []
var meshes := {}
var notice := ""
var until := 0

func anchor(map,i: int) -> Vector3:
	return map.dial.units[i].outer.position+X*5.

func axis(map,n: int) -> Vector3:
	return anchor(map,n/5)+X*(1+2*(n%5))*3.2

static func shift(j: int) -> Vector3:
	return Z*(1.-2.*j)

static func bud(id: int) -> Vector3:
	return shift(id/3)*5.32+X*(id%3-1)*1.89+U*1.14

func casting(c,parent,p: Vector3,key: int,metal) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	if not meshes.has(key): meshes[key] = metal.bake()
	part.mesh = meshes[key]
	part.material_override = c.metal
	parent.add_child(part)
	part.position = p
	return part

func flower(map,k: int,gilded := false):
	if meshes.has(k+(5 if gilded else 0)): return null
	var petal := M.new()
	var tint: Color = Color("ffad28") if gilded else DYE[k]
	petal.disk(.081,.46,.92,GOLD,10,true)
	for j in 5:
		map.opal.leaf(petal,U*.24,j*TAU/5.,.52,.132,.27,LEAF if j%2 else SEA)
	petal.shell([[.08,.62,SEA],[.31,.79,LEAF],[.29,.86,GOLD]],12)
	for row in k+1:
		var petals := 6+k
		for j in petals:
			var a := TAU*(j+row*.5)/petals
			var pos := Z.rotated(U,a)*.075+U*(.85+.079*row)
			map.opal.leaf(petal,pos,a,.57-.098*row,.18-.024*row,.16+.116*row,tint.lightened(row*.16))
			map.opal.leaf(petal,pos+U*.044,a,.47-.082*row,.027,.171+.094*row,LIGHT)
	petal.disk(.161,1.04+.088*k,.31,GOLD,12,true)
	petal.disk(.123,1.21+.088*k,.053,DYE[k] if gilded else LIGHT,10,true)
	if gilded:
		petal.ring(.159,.226,1.18+.088*k,.048,LIGHT,16)
		for j in 8:
			var a := TAU*j/8.
			map.opal.leaf(petal,U*.8,a,.74,.105,.18,LIGHT)
	return petal

func rotor():
	if meshes.has(3): return null
	var m := M.new(true)
	m.disk(.83,.025,.142,SEA,36,true)
	m.ring(.735,.852,.127,.069,GOLD,40)
	for j in 9:
		var theta := j*TAU/9
		m.bar(theta,.19,.673,.135,.182,.176,LIGHT if not j else GOLD,.228)
		m.bar(theta,.28,.64,.054,.28,.024,AQUA,.199)
	m.disk(.252,.218,.27,INK,16,true)
	m.disk(.182,.385,.11,LIGHT,8,true)
	return m

func casing():
	if meshes.has(4): return null
	var m := M.new(true)
	m.ring(.89,.995,1.128,.29,SEA,40)
	m.ring(.875,1.018,1.278,.052,GOLD,40)
	m.ring(.88,1.014,.965,.063,GOLD,40)
	m.ring(.173,.94,.934,.051,INK,40)
	for k in 20:
		m.bar(TAU*k/20,.903,.984,.059,1.321,.041,LIGHT if k%5 else AQUA)
	return m

func canal(p: Vector3):
	var m := M.new(true)
	var x := X*15.89
	var z := Z*.639
	m.quad(-x-z,x-z,x+z,-x+z,Color.WHITE)
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://runnel.gdshader")
	m.attach(root,surface).position = p
	canals.append(surface)

func build(map,i: int):
	var c = map.city
	var start := anchor(map,i)
	var fixed = c.group(root,Vector3.ZERO)
	var line := []
	c.box(fixed,start+X*14.63-U*.86,Vector3(31.2,.54,1.34),SEA)
	for k in 10:
		var p := start+X*k*3.2
		line.append(map.wheel(root,p,32,c.COPPER if k%2 else c.BRASS))
		c.drum(fixed,p-U*.33,.158 if k%2 else .24,1.0,GOLD,-1,12)
		if k%2==0:
			c.drum(fixed,p+U*.211,.324,.126,INK,.256,12)
			c.drum(fixed,p+U*.286,.127,.06,LIGHT,-1,8)
	lines.append(line)
	outputs.append(0.)
	for j in 2:
		var pos := start+X*16.+shift(j)*5.32
		c.box(fixed,pos+U*.891,Vector3(31.82,.25,1.48),SEA)
		canal(pos+U*1.039)
		for k in 5:
			var pier := pos+X*(k-2)*6.4
			for signum in [-1,1]:
				var x: Vector3 = pier+X*signum*2.87
				c.drum(fixed,x+U*1.097,.168,.23,GOLD,.124,8)
				c.drum(fixed,x+U*1.252,.097,.113,AQUA,.059,8)
				for side in [-1,1]:
					c.box(fixed,x+Z*side*.669+U*1.143,Vector3(.409,.08,.139),LIGHT)
			c.box(fixed,pier-shift(j)*2.32-U*.589,Vector3(6.35,.21,4.84),SEA)
			for side in [-1,1]:
				c.box(fixed,pier+X*side*2.79-shift(j)*2.19-U*.424,Vector3(.096,.12,4.52),GOLD)
				c.box(fixed,pier+X*side*2.51-shift(j)*2.19-U*.442,Vector3(.047,.09,4.52),GOLD)
		for side in [-1,1]:
			c.box(fixed,pos+Z*.697*side+U*1.057,Vector3(31.82,.117,.102),GOLD)
		for k in 6:
			var foot := pos+X*(k-2.5)*6.33
			c.drum(fixed,foot-U*.732,.346,3.05,SEA,.238,8)
			c.drum(fixed,foot-U*2.23,.402,.22,GOLD,-1,8)
			c.drum(fixed,foot+U*.615,.337,.24,GOLD,-1,8)
	for n in range(i*5,i*5+5):
		var a := axis(map,n)
		var plants := []
		var pumps := []
		var arms := []
		c.box(fixed,a-U*1.03,Vector3(4.92,.71,11.4),INK)
		c.drum(fixed,a-U*1.95,1.39,1.3,SEA,2.36,16)
		c.drum(fixed,a-U*2.54,1.52,.21,GOLD,-1,16)
		c.drum(fixed,a+U*.329,.197,.63,GOLD)
		c.drum(fixed,a+U*.827,.315,.427,SEA,.275,12)
		c.drum(fixed,a+U*1.072,.183,.102,LIGHT,-1,12)
		for j in 2:
			var p := a+shift(j)*3.2
			c.drum(fixed,p-U*.198,1.367,.95,SEA,1.154,24)
			c.drum(fixed,p+U*.316,1.16,.113,GOLD,-1,24)
			c.drum(fixed,p+U*.638,.162,.71,INK)
			casting(c,root,p,4,casing())
			var sleeve = c.group(root,p+U*.942)
			casting(c,sleeve,Vector3.ZERO,3,rotor())
			pumps.append(sleeve)
			var arm = c.group(root,p+U*1.14)
			c.box(arm,Z*.5,Vector3(.21,.14,1.),GOLD)
			c.box(arm,Z*.5+U*.083,Vector3(.108,.039,1.),AQUA)
			map.Batch.bake_upright(arm,c.metal)
			arms.append(arm)
		for id in 6:
			var pos := a+bud(id)
			c.drum(fixed,pos-U*.052,.472,.126,INK,.428,16)
			c.drum(fixed,pos+U*.037,.378,.064,GOLD,-1,16)
			c.drum(fixed,pos+U*.098,.25,.081,LEAF,-1,10)
			var k := R.kind(n,id)
			plants.append(casting(c,root,pos+U*.114,k,flower(map,k)))
		stations.append({"pumps":pumps,"plants":plants,"arms":arms,"kit":-1,
			"gears":[],"lit":-1,"spent":[0.,0.],"prior":[-1,-1]})
	map.Batch.bake_upright(fixed,c.metal)

func mount(map,n: int,b: Dictionary,k: int):
	if batches: ungroup()
	for gear in b.gears: gear.free()
	b.gears.clear()
	b.kit = k
	if k<0: return
	var a := axis(map,n)+U*.58
	var teeth: int = R.TEETH[k]
	b.gears.append(map.wheel(root,a,teeth,map.city.BRASS))
	for j in 2:
		b.gears.append(map.wheel(root,a+shift(j)*3.2,64-teeth,map.city.COPPER))

func irrigate(map,s,n: int,b: Dictionary):
	var r: Dictionary = s.fleet.rain
	var mask: int = r.beds[n]
	var gold := R.gold_mask(s,n)
	var changed: bool = mask!=b.lit or b.get("gold",0)!=gold
	if changed:
		if batches: ungroup()
		if b.get("gold",0)!=gold:
			# Swap the baked mesh in place, retaining the pump-driven growth.
			for id in 6:
				var k := R.kind(n,id)
				var key := k+5 if gold & (1<<id) else k
				if not meshes.has(key): meshes[key] = flower(map,k,true).bake()
				b.plants[id].mesh = meshes[key]
			b.gold = gold
		b.lit = mask
		b.spent = [0.,0.]
		for id in 6:
			var plant = b.plants[id]
			plant.visible = bool(mask & (1<<id))
			if plant.visible:
				plant.scale = Vector3.ONE
				b.spent[id/3] += TAU*R.turns(n,id)
	if not changed and n!=r.done: return
	for j in 2:
		var id: int = r.pump[j] if n==r.done else -1
		var lift := R.lift(s,j) if id>=0 else 0.
		b.pumps[j].rotation.y = fmod(-b.spent[j]-lift,TAU)
		b.arms[j].visible = id>=0
		if b.prior[j]!=id:
			var old: int = b.prior[j]
			if old>=0: b.plants[old].visible = bool(mask & (1<<old))
			b.prior[j] = id
		if id<0: continue
		var delta := bud(id)-shift(j)*3.2
		b.arms[j].rotation.y = atan2(delta.x,delta.z)
		b.arms[j].position = b.pumps[j].position+U*.264+delta.slide(U).normalized()*.98
		b.arms[j].scale.z = delta.slide(U).length()-1.39
		var plant = b.plants[id]
		plant.show()
		var fill := R.fraction(s,j)
		plant.scale = Vector3.ONE*(.015+.985*smoothstep(0.,1.,fill))

func ungroup():
	for batch in batches:
		batch.enable(false)
		batch.free()
	batches.clear()

func sync(map,s):
	var connected: int = s.Dial.count(s)/12+int(s.Dial.inlet_ready(s))
	if not map.dial.root or connected==0:
		if batches: ungroup()
		if root:
			root.queue_free()
			root = null
			lines.clear()
			outputs.clear()
			canals.clear()
			stations.clear()
		return
	R.init(s)
	if not root: root = map.city.group(map,Vector3.ZERO)
	root.position = map.dial.root.position
	var done := R.count(s)
	if stage!=done: notice = ""
	for j in 2:
		if pins[j]>=0 and (focus!=done or not vacant(s,pins[j])): pins[j] = -1
	var ready := R.open(s)
	while lines.size()<connected: build(map,lines.size())
	for i in lines.size():
		var phi: float = map.dial.units[i].output_phase
		var volume := [0.,0.]
		for k in 10:
			phi = map.city.mesh_phase(PI/2,phi,68 if not k else 32,32)
			lines[i][k].rotation.y = fmod(phi,TAU)
			if not k%2: continue
			var n := i*5+k/2
			var b: Dictionary = stations[n]
			var kit: int = s.fleet.rain.kits[n] if ready and n<s.fleet.rain.kits.size() else -1
			if b.kit!=kit: mount(map,n,b,kit)
			if kit<0:
				if b.lit<0:
					for part in b.arms+b.plants: part.hide()
					b.lit = 0
				continue
			b.gears[0].rotation.y = fmod(phi,TAU)
			var teeth: int = R.TEETH[kit]
			for j in 2:
				b.gears[1+j].rotation.y = fmod(map.city.mesh_phase(j*PI,phi,teeth,64-teeth),TAU)
			irrigate(map,s,n,b)
			for j in 2:
				volume[j] += b.spent[j]
				if n==done: volume[j] += R.lift(s,j)
		outputs[i] = phi
		for j in 2:
			canals[i*2+j].set_shader_parameter("travel",volume[j])
	if inside and wide:
		if not batches: batches = map.Instances.districts(map,[root])
		for batch in batches: batch.sync_group(true)
	elif batches: ungroup()

static func card(k: int) -> Rect2:
	return Rect2(812,201+k*72,396,63)

func hub(g,n: int) -> Vector2:
	return g.screen_point(root.global_position+axis(g.north,n)+U*1.09)

func port(g,n: int,j: int) -> Vector2:
	return g.screen_point(root.global_position+axis(g.north,n)+shift(j)*3.2+U*1.34)

func target(g,n: int,id: int) -> Vector2:
	return g.screen_point(root.global_position+axis(g.north,n)+bud(id)+U*.14)

func hit(g,n: int,p: Vector2) -> int:
	for j in 2:
		if port(g,n,j).distance_to(p)<39: return j
	return -1

const RESERVOIR := 40
const COMPARE := 60
var pins: Array[int] = [-1,-1]

func vacant(s,id: int) -> bool:
	var r: Dictionary = s.fleet.rain
	return id in range(6) and r.done<R.SIZE and r.pump[id/3]!=id and not (r.beds[r.done] & (1<<id))

func free_pair(s) -> bool:
	for j in 2:
		var empty := false
		for id in range(j*3,j*3+3):
			if vacant(s,id): empty = true
		if not empty: return false
	return true

# After the middle pair engages there is just one possible pairing
# left. Show the value of its incoming water while it can still be saved.
func last_pair(s) -> Vector2i:
	var beds := Vector2i(-1,-1)
	for id in 6:
		if not vacant(s,id): continue
		if beds[id/3]>=0: return Vector2i(-1,-1)
		beds[id/3] = id
	return beds

func bed_at(g,p: Vector2) -> int:
	for id in 6:
		if vacant(g.state,id) and target(g,stage,id).distance_to(p)<38: return id
	return -1

func reservoir(g,n: int,j: int) -> Vector2:
	return port(g,n,j)+Vector2(-64,0)

func press(g,p: Vector2) -> bool:
	held = -1
	if not inside:
		if g.north.dial.inside and not g.north.dial.wide and R.open(g.state) and LINK.has_point(p):
			held = 50
			return true
		return false
	if wide:
		held = 51
		return true
	stage = R.count(g.state)
	for k in 4:
		if g.north.organ.button(k+4).has_point(p): held = 30+k
	if stage==R.SIZE: return true
	for k in 3:
		if card(k).has_point(p): held = 10+k
	for id in g.state.fleet.rain.pump:
		if held<0 and (R.can_return(g.state,id) or R.can_route(g.state,id) or (id>=0 and R.valve(g.state)==id)) and target(g,stage,id).distance_to(p)<33:
			held = 20+id
	for j in 2:
		if held<0 and g.state.fleet.rain.water[j] and reservoir(g,stage,j).distance_to(p)<24.:
			held = RESERVOIR+j
	if held<0: held = hit(g,stage,p)
	if held<0:
		var id := bed_at(g,p)
		if id>=0: held = COMPARE+id
	return true

func warn(message: String):
	notice = message
	until = Time.get_ticks_msec()+2500

func plant(g,p: Vector2,bank: int,prime: bool) -> bool:
	var s = g.state
	for id in range(3*bank,3*bank+3):
		if target(g,stage,id).distance_to(p)>=38: continue
		var training := prime and not R.automatic(s)
		if R.feed(s,id,prime):
			if training and R.automatic(s): warn("Both pumps trained   •   Drops now flow automatically")
			elif training: warn("One pump trained   •   Prime the other to automate both")
			elif prime: warn("Primed with runoff   •   38% less load")
			return true
		if s.fleet.rain.beds[stage] & (1<<id): warn("Already flowering")
		elif s.fleet.rain.pump[bank]>=0: warn("This pump is occupied")
		elif s.Honey.pending(s): warn("Wait for the bee to finish")
		elif s.brass<R.SEED: warn("Need 12M brass to plant")
		else: warn("No runoff left")
		return false
	if not prime: warn("Drag a pump to a bed on its own bank")
	return false

func release(g,p: Vector2):
	var k := held
	held = -1
	if k==50:
		if LINK.has_point(p): g.north.view_rain(g)
		return
	if k==51:
		g.north.view_rain(g)
		return
	var s = g.state
	if not inside or k<0 or stage!=R.count(s): return
	notice = ""
	if k>=COMPARE:
		var id := k-COMPARE
		var dest := bed_at(g,p)
		if dest==id:
			if id==s.fleet.rain.get("single",-1):
				s.fleet.rain.erase("single")
				warn("Lift cleared   •   No brass spent")
				g.save()
			elif id in s.fleet.rain.get("pair",[]):
				s.fleet.rain.erase("pair")
				warn("Pair cleared   •   No brass spent")
				g.save()
			else: pins[id/3] = -1 if pins[id/3]==id else id
		elif hit(g,stage,p)==id/3:
			if not R.reserve(s,id):
				warn(R.solo_warning(s,id))
				return
			pins.fill(-1)
			g.play_sound(g.LATCH,-7.)
			g.save()
		elif dest>=0 and R.fitted(s):
			var queued := R.active(s)
			if not R.connect_beds(s,id,dest):
				warn(R.pairing(s,id,dest))
				return
			pins.fill(-1)
			if queued: warn("Pair queued   •   Tap either queued bed to cancel")
			g.play_sound(g.LATCH,-7.)
			g.save()
		return
	var valve_click := false
	var prime := k in [RESERVOIR,RESERVOIR+1]
	if prime:
		var bank := 1-(k-RESERVOIR)
		if hit(g,stage,p)==bank:
			if not R.divert(s,1-bank):
				warn("Choose a working pump without runoff")
				return
			warn("Runoff diverted   •   38% less load on the receiving pump")
		elif not R.fitted(s):
			warn("Fit a gear set before priming a bed")
			return
		elif not plant(g,p,bank,true): return
	elif k>=30:
		if not g.north.organ.button(k-26).has_point(p): return
		if k==33: s.Honey.allocate(s,0)
		else:
			if s.Honey.shifting(s): s.Honey.allocate(s,0)
			s.Honey.shift(s,k-30)
	elif k>=20:
		var id := k-20
		var dest := hit(g,stage,p)
		if R.valve(s)==id and target(g,stage,id).distance_to(p)<33:
			if not R.cancel_valve(s,id): return
			valve_click = true
			warn("Valve closed   •   Water kept for later")
		elif dest==1-id/3:
			if not R.route(s,id): return
			valve_click = R.valve(s)>=0
			if not valve_click: warn("Crossflow   •   38% less load on the opposite pump")
		elif dest==id/3 and R.return_flow(s,id):
			warn("Return open   •   32% less load on this pump")
		else: return
	elif k>=10:
		if hub(g,stage).distance_to(p)>51:
			warn("Fit the gears on the central shaft")
			return
		if not R.fit(s,k-10):
			if R.active(s): warn("Wait for both lifts to stop before changing gears")
			elif R.fitted(s) and s.fleet.rain.kits.back()==k-10: warn("These gears are already fitted")
			else: warn("Need more brass")
			return
	elif not R.fitted(s):
		warn("Drag a gear set to the central shaft first")
		return
	elif hit(g,stage,p)==k:
		var armed := R.valve(s)>=0
		if not R.brake(s,k):
			warn("Tap to brake one pump when both are running")
			return
		if armed: warn("Brake closed the valve   •   No water spent")
	elif hit(g,stage,p)==1-k:
		if not R.divert(s,k):
			warn("Route runoff to a working pump with no supply")
			return
		warn("Runoff diverted   •   38% less load on the receiving pump")
	elif not plant(g,p,k,false): return
	if valve_click: g.play_sound(g.LATCH,-9.)
	elif prime or (k>=20 and k<30): g.play_sound(SPILL,-7.)
	else: g.play_sound(g.SEAT if k>=10 else g.LATCH,-7.)
	g.save()

# Reuse the same drivetrain forecasts for the drag path and the six beds.
# Changes in other districts refresh at 6 Hz even during a stationary hover.
var readings := {}
var last_drive := []
var refresh_at := 0

func refresh(s,n: int,kit: int):
	var r: Dictionary = s.fleet.rain
	var now := Time.get_ticks_msec()
	var key := [n,kit,R.automatic(s),r.beds[n] if n<R.SIZE else 0,r.pump[0],r.pump[1],r.get("single",-1),r.load,r.water[0],r.water[1],s.drive,s.governor,s.couplings[4],
		s.Honey.gear(s),s.Honey.shifting(s),s.Rime.ratio(s)]
	if now<refresh_at and key==last_drive: return
	last_drive = key
	refresh_at = now+160
	readings.clear()

func solo_times(s) -> Array:
	if not readings.has("solo"):
		readings.solo = [R.solo_time(s,0),R.solo_time(s,1),R.solo_time(s,2)]
	return readings.solo

func comparison(s,id: int,k: int,other := -1,spend := -1) -> Vector4:
	# Include the future supply even if the other pump is currently braked.
	var supply := int(R.next_water(s,id,spend))+2*int(other>=0 and R.next_water(s,other,spend))
	var key := Vector4i(id,k,other,supply)
	if not readings.has(key): readings[key] = R.compare(s,id,k,other,spend)
	return readings[key]

# A first pin is a question about its partner. Prefer an available
# gold reward. Keep the heaviest remaining flower on each side
# matched with a light one across the channel, then compare times.
func peak_pair(s,id: int,bed: int) -> float:
	var n := R.count(s)
	var peak := R.pressure(n,id)+R.pressure(n,bed)
	var loads := [[],[]]
	for i in 6:
		if i!=id and i!=bed and vacant(s,i): loads[i/3].append(R.pressure(n,i))
	if loads[0].size()!=loads[1].size(): return peak
	for row in loads: row.sort()
	for i in loads[0].size():
		peak = maxf(peak,loads[0][i]+loads[1][-1-i])
	return peak

func partner(s,id: int,other := -1) -> Vector2i:
	var best := Vector2i(-1,-1)
	var seconds := INF
	var lightest := INF
	var gold := false
	var offer := R.gold_available(s)
	var bank := 1-id/3
	for bed in range(bank*3,bank*3+3):
		if (other>=0 and bed!=other) or not vacant(s,bed): continue
		var peak := peak_pair(s,id,bed) if other<0 else 0.
		for k in 3:
			if R.price(s,k)+2*R.SEED>s.brass: continue
			var q := comparison(s,id,k,bed)
			if not is_finite(q.w): continue
			var pays := offer and R.in_range(R.count(s),q.z)
			if gold and not pays: continue
			if pays==gold and (peak>lightest or (peak==lightest and q.w>=seconds)): continue
			lightest = peak
			best = Vector2i(bed,k)
			seconds = q.w
			gold = pays
	return best

func bed_reading(s,id: int,prime := false) -> Vector3:
	var key := id+10 if prime else id
	if not readings.has(key): readings[key] = R.preview(s,id,prime)
	return readings[key]

# Route around the input hub. The receiving clutch meters the flow,
# so the beads stop when that pump is braked or its shaft stalls.
# The outer meter shows bed progress. These water marks run inside
# it and follow the actual spindle, including a brake or a stall.
func runoff_ring(h,p: Vector2,spin: float):
	for i in 3:
		var end := -spin+i*TAU/3.
		var drop := p+Vector2.from_angle(end)*29.
		h.draw_arc(p,29,end-.98,end,12,h.INK,7,true)
		h.draw_arc(p,29,end-.98,end,12,AQUA,3,true)
		h.draw_circle(drop,6,h.INK,true,-1,true)
		h.draw_circle(drop,4,AQUA,true,-1,true)

func glyph_valve(h,p: Vector2,progress: float):
	h.draw_circle(p,16,h.INK)
	h.ring(p,15,h.GOLD)
	h.draw_arc(p,11,-PI/2,TAU*progress-PI/2,32,AQUA,3,true)
	h.draw_line(p-Vector2(6,0),p+Vector2(6,0),h.GOLD,3,true)

func crossflow(h,a: Vector2,b: Vector2,angle: float,armed := false):
	var bend := Vector2.RIGHT*minf(112.,a.distance_to(b)*.38)
	var start := a.move_toward(a.lerp(b,.25)+bend,40.)
	var end := b.move_toward(b.lerp(a,.25)+bend,40.)
	var path := PackedVector2Array()
	for i in 25:
		path.append(start.bezier_interpolate(start+bend,end+bend,end,i/24.))
	if armed:
		h.draw_polyline(path,h.INK,12.,true)
		for i in range(0,24,2): h.draw_line(path[i],path[i+1],h.GOLD,5.,true)
		glyph_valve(h,path[12],angle)
		return
	h.draw_polyline(path,h.INK,12.,true)
	h.draw_polyline(path,h.GOLD,7.,true)
	h.draw_polyline(path,SEA,4.,true)
	for i in 3:
		var u := fposmod(angle/TAU+i/3.,1.)
		var p := start.bezier_interpolate(start+bend,end+bend,end,u)
		h.draw_circle(p,6,h.INK)
		h.draw_circle(p,4,AQUA)

# Project the pitch circles in the same plane as mount(). They touch
# at the two pitch points for every removable set, even at an incline.
func pitch_guides(h,n: int,k: int):
	var g = h.game
	var center := root.global_position+axis(g.north,n)+U*.58
	var origin: Vector2 = g.screen_point(center)
	var right: Vector2 = g.screen_point(center+X)-origin
	var down: Vector2 = g.screen_point(center+Z)-origin
	var radius: float = R.TEETH[k]*.05
	for j in 3:
		var p := origin+down*(0. if j==0 else (3.2 if j==1 else -3.2))
		var size := radius if j==0 else 3.2-radius
		var circle := PackedVector2Array()
		for i in 65:
			var a := i*TAU/64.
			circle.append(p+size*(right*cos(a)+down*sin(a)))
		h.draw_polyline(circle,h.INK,6.,true)
		h.draw_polyline(circle,h.GOLD if j==0 else AQUA,2.,true)
	for side in [-1,1]:
		var contact: Vector2 = origin+side*down*radius
		h.draw_circle(contact,6,h.INK)
		h.draw_circle(contact,4,h.WHITE)

func overlay(h) -> Array:
	var g = h.game
	var s = g.state
	var r: Dictionary = s.fleet.rain
	var n := R.count(s)
	var title := "Rainworks   •   Terrace %d / 6   •   %d / 30 stations"%[R.bay(s)+1,n]
	if wide: return [title,"V or tap to return to the pumps"]
	var source := held-RESERVOIR if held in [RESERVOIR,RESERVOIR+1] else -1
	var forecast_id := -1
	var returning := -1
	var ready := false
	var cross := false
	var sharing := -1
	var path_color: Color = h.MINT
	var tip := "Drag a gear set onto the gold socket between the pumps"
	h.panel(791,116,440,550,h.INK,h.EDGE,20)
	var offer := R.gold_available(s)
	var gold := R.gold_mask(s,n)
	var destination := ""
	var fills := "+1 fill"
	var earned := 0
	if offer or gold:
		for slot in 5:
			if R.supplies(s,n/5*6+slot): earned += 1
	var completes := offer and earned==4
	if offer:
		var tower := n/5*6+n%5+1
		destination = "tower %d"%tower
		if not R.supplies(s,n/5-1):
			destination = "towers %d + %d"%[n/5,tower]
			fills = "+2 fills"
		elif completes:
			destination = "towers %d–%d"%[tower-4,tower+1]
			fills = "+8 fills"
	var headline := "Rainworks   •   Pump gears"
	if offer: headline = "Gold %d/5   •   %s   •   +36M"%[earned,R.gold_label(n)]
	elif earned==5: headline = "Gold 5/5   •   Four fills per tower"
	elif gold:
		headline = "Gold %d/5   •   +36M paid"%earned if (r.beds[n]&gold)==gold else "Gold pair   •   +36M at bloom"
	elif n==R.SIZE: headline = "Rainworks   •   %d gold pairs"%r.get("gilded",{}).size()
	h.label(812,155,headline,22 if offer or gold or n==R.SIZE else 26,h.GOLD if offer or gold else h.WHITE,true)
	var v: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
	var shaft_rpm: float = s.Honey.rpm(s)
	var kit := int(r.kits.back()) if R.fitted(s) else -1
	refresh(s,n,kit)
	var lower := pins[0] if vacant(s,pins[0]) else -1
	var upper := pins[1] if vacant(s,pins[1]) else -1
	var joining := held>=COMPARE and stage==n and kit>=0 and vacant(s,held-COMPARE)
	var dest_id := bed_at(g,g.north.pointer) if joining else -1
	var origin := held-COMPARE
	var queued: Array = r.get("pair",[])
	var single: int = r.get("single",-1)
	var lesson := Vector2i(-1,-1)
	if held<0 and lower<0 and upper<0 and v.z>0. and R.return_bank(s)<0: lesson = R.lesson(s)
	var spend := -1
	if (queued or single>=0) and held in range(20,26) and held-20 in r.pump:
		spend = (held-20)/3
	if joining:
		if dest_id>=0 and dest_id/3==origin/3: dest_id = -1
		lower = origin if origin<3 else dest_id
		upper = origin if origin>=3 else dest_id
	elif queued and (spend>=0 or (lower<0 and upper<0)):
		lower = queued[0]
		upper = queued[1]
	var pick := lower if lower>=0 else upper
	var pair := upper if lower>=0 else -1
	var suggestion := Vector2i(-1,-1)
	if pick>=0 and held<0 and not R.active(s):
		suggestion = partner(s,pick,pair)
	var plan := Vector2i(-1,-1)
	var saving := -1
	if R.active(s) and R.automatic(s) and not queued and single<0 and held<0 and -1 not in r.pump and r.park<0 and R.return_bank(s)<0:
		for j in 2:
			if R.can_return(s,r.pump[j]): saving = j
		if saving>=0: plan = last_pair(s)
	var final_pair := plan.x>=0 and plan.y>=0
	var donor_bank := R.donor_bank(s)
	var paired := joining and dest_id>=0
	var pair_rpm := comparison(s,lower,kit,upper).z if paired else 0.
	if n==R.SIZE:
		h.label(812,191,"180 blooms   •   +%d Highlift fills"%R.extra_fills(s),18,h.GOLD,true)
		tip = "Full terraces   •   Drag ore to a cistern for a wet load"
	else:
		var terrain: String = ["Marsh","Meadow","Ridge"][R.terrain(n)]
		var subtitle := "%s   •   12M brass per bed"%terrain
		if R.starting_water(s,n)[0] and not r.beds[n] and not R.active(s):
			subtitle = "Star inlet   •   One drop per bank" if not R.automatic(s) else "Star inlet   •   Drops feed pumps automatically"
		if pick>=0:
			subtitle = "%s %s alone"%["Upper" if pick>=3 else "Lower",R.FLOWER[R.kind(n,pick)]]
			if pair>=0:
				subtitle = "%s + %s   •   Both blooms"%[R.FLOWER[R.kind(n,pick)],R.FLOWER[R.kind(n,pair)]]
			elif R.next_water(s,pick): subtitle += "   •   Auto runoff"
			if spend>=0: subtitle = "Queued pair after spending runoff"
		h.label(812,190,subtitle,18,h.GOLD,true)
		if held in range(10,13) and not R.active(s):
			pitch_guides(h,n,held-10)
		if kit<0 or held in range(10,13):
			h.ring(hub(g,n),41,h.GOLD)
		if kit<0:
			tip = "Tap a bed to compare times   •   Drag gears onto the gold socket"
		for id in 6:
			if not vacant(s,id): continue
			var dest := target(g,n,id)
			if lesson.x>=0 and (id==lesson.x or id==lesson.y):
				h.panel(dest.x-44,dest.y-28,88,57,h.MINT,h.MINT,14)
			if paired and id in [lower,upper]:
				var rim: Color = h.MINT if pair_rpm>0 else h.GOLD
				h.panel(dest.x-44,dest.y-28,88,57,rim,rim,14)
				h.panel(dest.x-40,dest.y-24,80,49,h.INK,rim,11)
				h.label(dest.x-40,dest.y-4,R.FLOWER[R.kind(n,id)],16,rim,true,80)
				h.label(dest.x-40,dest.y+15,"%.1f rpm"%pair_rpm if pair_rpm>0 else "Stall",14,rim,false,80)
				continue
			if final_pair and id not in pins: h.panel(dest.x-44,dest.y-28,88,57,h.MINT,h.MINT,14)
			elif pair<0 and id==suggestion.x: h.panel(dest.x-44,dest.y-28,88,57,h.MINT,h.MINT,14)
			elif id in queued or id==single: h.panel(dest.x-44,dest.y-28,88,57,h.MINT,h.MINT,14)
			elif id in pins: h.panel(dest.x-44,dest.y-28,88,57,h.GOLD,h.GOLD,14)
			if kit>=0 and r.pump[id/3]<0: continue
			var kind := R.kind(n,id)
			var ink: Color = DYE[kind].lightened(.29)
			h.panel(dest.x-40,dest.y-24,80,49,h.INK,ink,11)
			h.label(dest.x-40,dest.y-4,R.FLOWER[kind],16,ink,true,80)
			var detail := "%.2f turns"%R.turns(n,id)
			if id in queued or id==single: detail = "Queued"
			elif id in pins: detail = "Pinned"
			elif id==suggestion.x: detail = "Pair"
			h.label(dest.x-40,dest.y+15,detail,14,h.GOLD if id in pins else h.MINT if id==suggestion.x else h.FAINT,false,80)
		if kit>=0:
			tip = "Drag either pump to a bed on its bank   •   Run both if torque allows"
			if r.pump[0]>=0 and r.pump[1]>=0: tip = "Tap a pump to brake it or release the brake"
			for j in 2:
				var p := port(g,n,j)
				var color: Color = h.GOLD if r.pump[j]<0 else h.MINT
				h.ring(p,36,color)
				if r.pump[j]>=0:
					h.draw_arc(p,41,-PI/2,TAU*R.fraction(s,j)-PI/2,48,h.MINT,4,true)
					var growing: int = r.pump[j]
					var flower := target(g,n,growing)
					var local := R.can_return(s,growing)
					var across := R.can_route(s,growing)
					if R.valve(s)==growing:
						h.draw_circle(flower,25,h.INK)
						h.ring(flower,25,h.GOLD)
						h.label(flower.x-18,flower.y+8,"×",26,h.GOLD,true,36)
						crossflow(h,p,port(g,n,1-j),R.fraction(s,j)/R.VALVE,true)
					if local or across:
						ready = ready or local
						cross = cross or across
						var other := port(g,n,1-j)
						if across and not local and held<0 and R.fraction(s,j)<R.VALVE:
							var color_hint: Color = h.GOLD if j==donor_bank else h.EDGE
							h.panel(flower.x-38,flower.y-22,76,44,h.INK,color_hint,12)
							h.label(flower.x-38,flower.y+6,R.FLOWER[R.kind(n,growing)],17,color_hint if j==donor_bank else h.WHITE,true,76)
						else: h.ring(flower,26,AQUA if local else h.GOLD)
						var under: bool = flower.distance_to(h.mouse)<33
						if held==20+growing or (held<0 and under):
							if local: h.ring(p,33,AQUA)
							if across:
								h.ring(other,33,h.GOLD)
								h.panel(other.x-42,other.y-15,84,30,h.INK,h.GOLD,10)
								h.label(other.x-42,other.y+5,"−38%",16,h.GOLD,true,84)
							var cursor: Vector2 = g.north.pointer
							var send := across and (not local or (held>=20 and cursor.distance_to(other)<cursor.distance_to(p)))
							if send: sharing = j
							else: returning = j
							if held>=20: g.north.arrow(h,flower,cursor,h.GOLD if send else AQUA)
						if held<0 and local:
							g.north.arrow(h,flower.move_toward(p,26),p.move_toward(flower,43),AQUA,false)
					if r.reuse[j]: runoff_ring(h,p,stations[n].pumps[j].rotation.y)
					if R.assisted(s,j):
						crossflow(h,port(g,n,1-j),p,R.lift(s,j))
					if R.returning(s,j):
						# The water marker follows actual pump travel through
						# a brake, a change of gearing or a stalled shaft.
						var phase := fposmod(R.lift(s,j)*2./TAU,1.)
						var drop := flower.move_toward(p,21).lerp(p.move_toward(flower,22),phase)
						h.draw_circle(drop,6,h.INK,true,-1,true)
						h.draw_circle(drop,4,AQUA,true,-1,true)
				for k in 3:
					var id := j*3+k
					if r.beds[n] & (1<<id) or r.pump[j]>=0 or (paired and id in [lower,upper]): continue
					var dest := target(g,n,id)
					var ink: Color = DYE[R.kind(n,id)].lightened(.29)
					var prime := source==1-j
					var test := bed_reading(s,id,prime)
					if prime: ink = AQUA
					var rate := test.z*R.gain(s,kit)
					var speed := "%.1f rpm"%rate if rate>0 else "Stall"
					if rate<=0: ink = h.GOLD
					var cursor: Vector2 = g.north.pointer if held==j or prime else h.mouse
					if (held==j or held<0 or prime) and dest.distance_to(cursor)<38:
						forecast_id = id
						path_color = h.MINT if rate>0 else h.GOLD
						ink = path_color
						h.panel(dest.x-43,dest.y-27,86,55,ink,ink,13)
					h.panel(dest.x-40,dest.y-24,80,49,h.INK,ink,11)
					h.label(dest.x-40,dest.y-4,R.FLOWER[R.kind(n,id)],16,ink,true,80)
					var caption := speed
					if id in queued or id==single: caption = "Queued"
					elif id in pins: caption = "Pinned"
					elif id==suggestion.x: caption = "Pair"
					h.label(dest.x-40,dest.y+15,caption,14,h.GOLD if id in pins else h.MINT if caption!=speed else h.WHITE,false,80)
				if r.water[j] and not r.reuse[1-j] and r.pump[1-j]>=0:
					tip = "Drag the pump with blue drops to the opposite pump for 38% less load"
				if r.water[j]:
					var tank := reservoir(g,n,j)
					h.draw_circle(tank,21,h.INK)
					h.draw_arc(tank,20,0,TAU,40,AQUA if source==j else h.EDGE,2,true)
					for drop in r.water[j]:
						var center := tank+Vector2(11*(drop-.5*(r.water[j]-1)),2)
						var radius := 6. if r.water[j]==1 else 4.5
						h.draw_colored_polygon(PackedVector2Array([center+Vector2.UP*radius*1.9,
							center+Vector2.LEFT*radius,center+Vector2.RIGHT*radius]),AQUA)
						h.draw_circle(center,radius,AQUA,true,-1,true)
						h.draw_circle(center+Vector2(-1,-1),1.5,h.WHITE,true,-1,true)
					if not R.automatic(s) and r.pump[1-j]<0 and ((r.beds[n]>>(3*(1-j))) & 7)!=7:
						tip = "Drag blue drops to a bed across the channel for 38% less load"
				if r.park==j:
					h.panel(p.x-34,p.y-17,68,34,h.INK,h.GOLD,10)
					h.label(p.x-34,p.y+5,"Brake",15,h.GOLD,true,68)
			if ready and (held<0 or held in range(20,26)):
				tip = "Drag a flower back to its pump for −32% load or save runoff for the other bank"
			if cross and ready and held<0:
				tip = "Flower to opposite pump   −38%   •   To its own pump at 50%   −32%"
			elif cross and held<0:
				tip = "Drag a ringed flower to the opposite pump for −38% load or save the runoff"
			if source>=0:
				var bank := 1-source
				var a := reservoir(g,n,source)
				var pump := port(g,n,bank)
				if r.reuse[bank]:
					tip = "The opposite pump already has runoff"
				elif r.pump[bank]<0 and ((r.beds[n]>>(3*bank)) & 7)==7:
					tip = "All beds across the channel are flowering"
				elif r.pump[bank]<0:
					tip = "Prime a bed across the channel   •   One drop cuts its load by 38%"
					var elbow := reservoir(g,n,bank)
					var start := a.move_toward(elbow,21.)
					var bend := Vector2.LEFT*64.
					var path := PackedVector2Array()
					for i in 25:
						path.append(start.bezier_interpolate(start+bend,elbow+bend,elbow,i/24.))
					h.draw_polyline(path,h.INK,9.,true)
					h.draw_polyline(path,AQUA,3.,true)
					a = elbow
				else:
					tip = "Send the drop to the working pump across the channel"
					h.ring(pump,39,AQUA)
				var dest: Vector2 = g.north.pointer
				if forecast_id>=0: dest = target(g,n,forecast_id).move_toward(a,38.)
				if dest.distance_to(a)>1.: g.north.arrow(h,a,dest,AQUA)
			if held in [0,1]:
				var a := port(g,n,held)
				var dest: Vector2 = g.north.pointer
				if forecast_id>=0: dest = target(g,n,forecast_id).move_toward(a,44.)
				g.north.arrow(h,a,dest,path_color)
		if held in range(10,13): g.north.arrow(h,card(held-10).get_center(),g.north.pointer,h.MINT)
	var solo_plan := n<R.SIZE and not R.active(s) and pick<0
	var times := solo_times(s) if solo_plan else []
	var fastest := -1
	var shortest := INF
	if solo_plan:
		for k in 3:
			if times[k]<shortest and R.price(s,k)+R.SEED<=s.brass:
				shortest = times[k]
				fastest = k
	if pick>=0:
		for k in 3:
			var eta := comparison(s,pick,k,pair,spend).w
			if eta<shortest and R.price(s,k)+(2 if pair>=0 else 1)*R.SEED<=s.brass:
				shortest = eta
				fastest = k
	for k in 3:
		var y := card(k).position.y
		var teeth: int = R.TEETH[k]
		var ink: Color = h.MINT if kit==k or held==10+k else h.WHITE
		h.panel(812,y,396,63,h.PANEL,ink if kit==k or held==10+k else h.EDGE,10)
		var info := "%d → %d   •   "%[teeth,64-teeth]
		if n==R.SIZE:
			var total: int = r.kits.count(k)
			h.label(828,y+26,info+"%d stations"%total,18,h.WHITE,true)
			h.label(828,y+49,"%d flowers   •   %.2f× pump speed"%[6*total,float(teeth)/(64-teeth)],16,h.FAINT)
			continue
		var cost := R.price(s,k)/1000000
		if kit==k: info += "Fitted"
		elif R.active(s): info += "Locked during lift"
		elif cost<0: info += "Return %dM brass"%(-cost)
		else: info += "%dM brass"%cost
		h.label(828,y+26,info,18,ink,true)
		if pick>=0:
			var q := comparison(s,pick,k,pair,spend)
			var time := "~%.1fs"%q.w if is_finite(q.w) else "Stall"
			var color: Color = h.MINT if k==fastest else h.GOLD if not is_finite(q.w) else h.WHITE
			h.label(1101,y+26,time,18,color,true,100)
			var qualifies := offer and pair>=0 and R.in_range(n,q.z)
			var rpm := "%.2f rpm"%q.z+("   •   Gold" if qualifies else "")
			h.label(828,y+49,"%.1f / %.1f N·m   •   %s"%[q.x,q.y,rpm],16,h.GOLD if qualifies else h.FAINT)
			continue
		if solo_plan:
			var eta: String = "~"+h.duration_text(times[k]) if is_finite(times[k]) else "Stall"
			var color: Color = h.MINT if fastest==k else h.FAINT if is_finite(times[k]) else h.GOLD
			h.label(1092,y+26,eta,17,color,true,112)
		# Keep the unassisted torque reference alongside total time.
		if not readings.has(6+k):
			var peak := R.pressure(n,(2-n%3+3)%3)
			readings[6+k] = R.forecast(s,peak*R.gain(s,k)-R.load_at(s))
		var solo: Vector3 = readings[6+k]
		h.label(828,y+49,"%.2f×   •   Lotus alone %.1f / %.1f N·m"%[float(teeth)/(64-teeth),solo.x,solo.y],16,h.FAINT if solo.z>0. else h.GOLD)
	var advantage := 0.
	for j in 2:
		if solo_plan:
			h.label(812,447+j*32,"Solo times   •   Lower bank first" if not j else "Tap a bed on each bank to compare pairs",17,h.FAINT)
			continue
		if pair<0 and suggestion.y>=0:
			var suggested := comparison(s,pick,suggestion.y,suggestion.x)
			var helps := offer and R.in_range(n,suggested.z)
			var reason := "Balance the remaining loads"
			if offer: reason = "Fits the gold speed range" if helps else "Try another first pin for gold"
			var crop: String = R.FLOWER[R.kind(n,suggestion.x)]
			var hint := "Pair with %s for 24M"%crop
			h.label(812,447+j*32,reason if j else hint,17,h.FAINT if j else h.MINT)
			continue
		if pair>=0 and suggestion.y>=0:
			var speed: int = R.TEETH[fastest]
			var candidate := comparison(s,pick,suggestion.y,pair)
			var pays := offer and R.in_range(n,candidate.z)
			if not j:
				h.label(812,447,"Fastest   •   %d → %d   •   ~%.1fs for both"%[speed,64-speed,shortest],17,h.MINT)
			elif pays:
				# Match the tenths shown on the two gear cards.
				var extra := (roundi(candidate.w*10.)-roundi(shortest*10.))/10.
				var cost := "+%.1fs"%extra if extra>=.1 else "Same time"
				h.label(812,479,"Gold   •   %s   •   +36M and %s"%[cost,fills],17,h.GOLD)
			elif offer: h.label(812,479,"No gold here   •   Try another pairing",17,h.FAINT)
			else: h.label(812,479,"24M for both   •   Tap a bed to unpin",17,h.FAINT)
			continue
		var id: int = r.pump[j]
		var label := "Upper" if j else "Lower"
		if id>=0:
			label += "   •   %s %d%%"%[R.FLOWER[R.kind(n,id)],100.*R.fraction(s,j)]
			if r.park==j: label += "   •   Braked"
			else: label += "   •   %.1f rpm"%(shaft_rpm*R.gain(s,kit))
			if R.assisted(s,j): label += "   •   Cross + return" if R.returning(s,j) else "   •   Crossflow"
			elif R.sent(s,j): label += "   •   Sent"
			elif R.returning(s,j): label += "   •   Return"
			elif r.reuse[j]: label += "   •   Runoff"
			if r.pump[1-j]<0 and v.z>0.:
				var left := R.turns(n,id)*(1.-R.fraction(s,j))
				label += "   •   ~%.0fs"%(60.*left/(v.z*R.gain(s,kit)))
		elif n<R.SIZE and r.pump[1-j]>=0 and v.z>0. and not queued and pick<0:
			var other := 1-j
			var bed: int = r.pump[other]
			if R.can_return(s,bed):
				if not readings.has("back"):
					readings.back = R.forecast(s,-R.demand(s,other)*R.RETURN_RELIEF)
				var after: Vector3 = readings.back
				if not readings.has("later"): readings.later = R.runoff_cost(s,bed)
				var saved := R.return_gain(s,bed,v.z,after.z)
				advantage = snappedf(saved,.1)-snappedf(readings.later,.1) if is_finite(readings.later) else -INF
				var future := R.reserve_for(s,other)
				label = "Return saves ~%.1fs"%saved if saved>=.1 else "Return has little effect"
				if future<0: label += "   •   No runoff needed"
				elif not R.automatic(s): label += "   •   Or save for "+R.FLOWER[future]
				elif not is_finite(advantage): label = "Keep runoff   •   Check later lifts for stalls"
				else: label = "Save ~%.1fs now or ~%.1fs with runoff"%[saved,readings.later]
			else: label += "   •   Ready"
		else: label += "   •   Ready" if n<R.SIZE else "   •   Complete"
		h.label(812,447+j*32,label,17,h.MINT if id>=0 else h.FAINT)
	var footer := "Auto runoff   •   Blue rings cut load by 38%" if R.automatic(s) else "Refit between lifts for the price difference"
	if pick>=0:
		footer = "After pumps stop   •   Tap again to unpin" if R.active(s) else "12M per bed   •   Tap again to unpin"
		if kit<0 and pair<0: tip = "Tap the other bank to compare a pair   •   Drag gears to fit"
		if pair>=0: footer = "Pair times assume no manual assists"
		if held in range(10,13) and not R.active(s):
			tip = "White dots mark where the gear teeth meet   •   Release on gold"
	if sharing>=0:
		var dest := 1-sharing
		var after := R.forecast(s,-R.demand(s,dest)*R.SHARE_RELIEF)
		h.label(812,517,"Crossflow   %.1f → %.1f / %.1f N·m"%[v.x,after.x,after.y],17,h.GOLD)
		footer = "Steady   %.1f → %.1f rpm   •   No runoff saved"%[v.z*R.gain(s,kit),after.z*R.gain(s,kit)]
		tip = "Send to the %s pump for −38%%   •   This flower gives up its return"%("upper" if dest else "lower")
		if R.fraction(s,sharing)<R.VALVE:
			tip = "Release on the %s pump   •   Open at 30%% instead of saving water"%("upper" if dest else "lower")
	elif returning>=0:
		var after := R.forecast(s,-R.demand(s,returning)*R.RETURN_RELIEF)
		h.label(812,517,"Return   %.1f → %.1f / %.1f N·m"%[v.x,after.x,after.y],17,h.MINT)
		footer = "Steady   %.1f → %.1f rpm   •   No runoff saved"%[v.z*R.gain(s,kit),after.z*R.gain(s,kit)]
		var future := R.reserve_for(s,returning)
		if R.can_share(s,r.pump[returning]):
			tip = "This pump   −32%   •   Drag to the opposite pump for −38% on its lift"
		elif future>=0:
			tip = "Return to this pump for −32%% now or save runoff for %s at −38%%"%R.FLOWER[future]
		else:
			tip = "Return to this pump for −32%   •   No new beds need this runoff"
	elif forecast_id>=0:
		var test := bed_reading(s,forecast_id,source>=0)
		var color: Color = h.MINT if test.z>0 else h.GOLD
		var load := "Open now   %.1f / %.1f N·m"%[test.x,test.y]
		if source>=0 and not R.automatic(s):
			var plain := bed_reading(s,forecast_id)
			load = "Runoff   %.1f → %.1f / %.1f N·m"%[plain.x,test.x,test.y]
		h.label(812,517,load,17,color)
		footer = "%s   •   %.2f pump rpm"%[R.FLOWER[R.kind(n,forecast_id)],test.z*R.gain(s,kit)]
		if source>=0:
			footer = "%s   −38%%   •   %.2f pump rpm"%[R.FLOWER[R.kind(n,forecast_id)],test.z*R.gain(s,kit)]
		if test.z<=0.:
			footer = "Would stall   •   Let the other pump finish" if R.active(s) else "Would stall   •   Fit a slower set"
	elif n<R.SIZE:
		h.label(812,517,"Drive   %.1f / %.1f N·m   •   %.1f rpm"%[v.x,v.y,shaft_rpm],17,h.MINT)
	if n<R.SIZE and kit>=0:
		if held<0 and not R.active(s) and forecast_id<0:
			tip = "Pump to bed   •   Or drag between opposite beds for 24M"
			if pick<0: footer = "Station   +%s brass / turn"%h.amount(s.North.trade_gain(s,1.4))
		elif queued and held<0 and sharing<0 and returning<0:
			footer = "Queued   •   Tap either queued bed to cancel"
		elif R.queue_open(s) and held<0 and R.active(s) and not queued and not cross and not ready and forecast_id<0:
			if free_pair(s):
				tip = "Drag between two empty beds to queue a pair"
		if cross and held<0 and sharing<0 and returning<0 and -1 not in r.pump:
			var donor := donor_bank
			if donor>=0:
				tip = "Drag %s %s to the %s pump for −38%% load"%["upper" if donor else "lower",R.FLOWER[R.kind(n,r.pump[donor])],"lower" if donor else "upper"]
		if joining:
			var a := target(g,n,origin)
			var end: Vector2 = g.north.pointer
			var tint: Color = h.MINT
			tip = "Drag to the opposite bank   •   Tap to pin instead"
			if dest_id>=0:
				var warning := R.pairing(s,origin,dest_id)
				if warning: tint = h.GOLD
				var action := "Queue" if R.active(s) else "Start"
				if queued or single>=0: action = "Replace queue"
				tip = warning if warning else "Release   •   %s   •   24M for both beds"%action
				end = target(g,n,dest_id).move_toward(a,36.)
			elif R.active(s) and R.queue_open(s):
				var pump := port(g,n,origin/3)
				h.ring(pump,41,h.MINT)
				tip = "Drag to this bank’s pump for one bed or across for a pair"
				if hit(g,n,end)==origin/3:
					var warning := R.solo_warning(s,origin)
					if warning: tint = h.GOLD
					var action := "Replace queue" if queued or single>=0 else "Queue one bed"
					tip = warning if warning else "Release   •   %s   •   12M when both pumps stop"%action
					footer = "Solo lift   •   Starts after both pumps stop"
					end = pump.move_toward(a,15.)
			if a.distance_to(end)>48.: g.north.arrow(h,a.move_toward(end,33.),end,tint)
	var sender := maxi(sharing,returning)
	if sender>=0 and gold & (1<<r.pump[sender]):
		footer = footer.replace("No runoff saved","Gold keeps 1 drop")
	if gold and R.active(s) and pair>=0 and not queued and held<0 and sharing<0 and returning<0 and fastest>=0 and fastest!=kit:
		var saved := comparison(s,pick,kit,pair).w-shortest
		if is_finite(saved) and saved>=1.:
			var teeth: int = R.TEETH[fastest]
			footer = "After lift   •   %d → %d saves ~%.1fs"%[teeth,64-teeth,saved]
			tip = "Wait to refit for speed or link now to queue with this set"
	if offer:
		if paired and R.in_range(n,pair_rpm) and s.brass>=2*R.SEED:
			footer = "Gold   •   +1 drop each   •   Fill %s"%destination
			if completes: footer = "Unlock cistern loading   •   %s"%destination
		elif not R.active(s) and held<0 and forecast_id<0:
			if pick<0:
				tip = "Tap one bed per bank   •   Five gold pairs give four fills per tower"
				footer = "Gold feeds Highlift %s"%destination
			elif pair<0: tip = "Tap a bed on the opposite bank to compare"
			elif kit<0: tip = "Fit a set marked Gold or try another pair"
			elif R.in_range(n,comparison(s,pick,kit,pair).z): tip = "Drag between the pinned beds for gold"
			else: tip = "Try another pair or refit for gold"
	if pair<0 and suggestion.x>=0:
		var q := comparison(s,pick,suggestion.y,suggestion.x)
		var reward := "Gold pair" if offer and R.in_range(n,q.z) else "Pair"
		var teeth: int = R.TEETH[suggestion.y]
		footer = "%s   •   %d → %d   •   ~%.1fs"%[reward,teeth,64-teeth,q.w]
		tip = "Tap the teal %s to compare both pumps"%R.FLOWER[R.kind(n,suggestion.x)]
	if held<0 and not R.active(s) and pair>=0:
		var choice := suggestion
		if choice.y<0:
			tip = "Allow 24M for both beds after fitting gears"
			if not is_finite(comparison(s,pick,0,pair).w): tip = "Pair would stall   •   Choose lighter beds"
		else:
			var teeth: int = R.TEETH[choice.y]
			var gold_pair := offer and R.in_range(n,comparison(s,pick,choice.y,pair).z)
			if gold_pair: footer = "Highlift %s   •   %s"%[destination,fills]
			var goal := "gold" if gold_pair else "speed"
			if kit!=choice.y:
				tip = "Fit %d → %d for %s   •   Then link the pinned beds"%[teeth,64-teeth,goal]
			else:
				tip = "Drag between the pinned beds   •   24M for both" if not gold_pair else "Drag between the pinned beds for gold"
	if queued and not joining:
		var blocked := not is_finite(comparison(s,queued[0],kit,queued[1]).w)
		if blocked:
			footer = "Pair will stall   •   No charge at the stop"
			tip = "Tap a queued bed to cancel or drag another pair"
		elif s.brass<2*R.SEED: footer = "Need 24M when the pumps stop"
		elif spend>=0 and not is_finite(comparison(s,queued[0],kit,queued[1],spend).w):
			tip = "Keep this runoff   •   Spending it would stall the queued pair"
			footer = "Drop away from the pumps to keep water"
		elif offer and spend>=0 and R.in_range(n,comparison(s,queued[0],kit,queued[1]).z) and not R.in_range(n,comparison(s,queued[0],kit,queued[1],spend).z):
			tip = "Keep this runoff to earn gold on the queued pair"
			footer = "Drop away from the pumps to keep water"
	if n<5 and not R.queue_open(s):
		if lesson.x>=0 and forecast_id<0:
			tip = "Drag between the two %s beds to unlock queuing"%R.FLOWER[R.kind(n,lesson.x)]
			footer = "Link both %s beds   •   Unlock queues"%R.FLOWER[R.kind(n,lesson.x)]
		elif queued and held<0 and not R.blocked(s) and s.brass>=2*R.SEED:
			footer = "Unlock all pairs when this lift starts"
		elif paired and R.active(s) and not R.pairing(s,origin,dest_id):
			tip = "Release to queue   •   Pay 24M when the pumps stop"
			footer = "Unlock all pairs when this lift starts"
		elif not R.active(s) and pick<0 and held<0 and kit<0:
			footer = "Six blooms   •   +%s brass / turn"%h.amount(s.North.trade_gain(s,1.4))
	elif n<5 and R.active(s) and held<0 and not queued and pick<0 and forecast_id<0 and free_pair(s):
		footer = "Queue unlocked   •   Link two opposite beds"
		if n==1: footer = "Station 3   •   Share water at 30% growth"
		elif r.get("assist",0): footer = "Crossflow   •   Receiving lift needs 38% less"
		elif n>=2 and -1 not in r.pump and r.park<0 and not cross and not ready and maxf(R.fraction(s,0),R.fraction(s,1))<.3:
			footer = "At 30%   •   Share with the opposite pump"
	if ready and -1 in r.pump and held<0 and not queued and forecast_id<0 and pick<0:
		var bank := 1 if r.pump[0]<0 else 0
		if R.reserve_for(s,bank)<0:
			tip = "Drag %s back to its pump   •   No other bed needs this water"%R.FLOWER[R.kind(n,r.pump[bank])]
		elif R.automatic(s) and absf(advantage)>=.5 and is_finite(advantage):
			footer = "Solo lifts   •   Lower bank first"
			if advantage>0.: tip = "Drag the flower back to its pump   •   Finish ~%.1fs sooner"%advantage
			else: tip = "Keep the water for automatic runoff   •   Finish ~%.1fs sooner"%(-advantage)
	if solo_plan and fastest>=0 and kit!=fastest and held<0 and forecast_id<0 and not offer:
		var teeth: int = R.TEETH[fastest]
		if kit<0:
			tip = "Drag %d → %d to the gold socket for the fastest solo lifts"%[teeth,64-teeth]
		elif not is_finite(times[kit]):
			footer = "Solo stall   •   Try %d → %d"%[teeth,64-teeth]
		elif times[kit]-shortest>=2.:
			footer = "%d → %d saves ~%s solo"%[teeth,64-teeth,h.duration_text(times[kit]-shortest)]
	if single>=0 and not joining:
		var later := comparison(s,single,kit)
		if not is_finite(later.w) or s.brass<R.SEED:
			footer = "Queued lift needs 12M" if s.brass<R.SEED else "Queued lift would stall"
			tip = "Tap the queued bed to cancel   •   No charge if it cannot start"
		elif spend>=0 and not is_finite(comparison(s,single,kit,-1,spend).w):
			tip = "Keep this runoff   •   Spending it would stall the next lift"
		elif held in [0,1,RESERVOIR,RESERVOIR+1] and forecast_id==single:
			tip = "Start the queued bed now for 12M"
		elif held<0:
			footer = "Next   •   %s %s ~%.1fs   •   12M"%["Upper" if single>=3 else "Lower",R.FLOWER[R.kind(n,single)],later.w]
			if not ready and not cross: tip = "12M when both pumps stop   •   Tap the queued bed to cancel"
	elif not queued and R.active(s) and R.queue_open(s) and held<0 and not ready and not cross and forecast_id<0 and -1 in r.pump:
		if (r.beds[n] | (1<<maxi(r.pump[0],r.pump[1]))) != 63:
			tip = "Queue for 12M   •   Drag an empty bed to its own pump"
	if n==R.SIZE:
		h.panel(812,500,396,58,h.PANEL,h.GOLD,12)
		h.label(812,536,"Balance the lifts   [B]",18,h.GOLD,true,396)
	h.label(812,584,"Upstream transmission",16,h.GOLD,true)
	if n<R.SIZE and held<0 and not queued and single<0 and pick<0 and forecast_id<0 and not ready and not cross:
		var bank := R.lesson_bank(s)
		if bank>=0:
			var tank := reservoir(g,n,1-bank)
			h.ring(tank,23,h.MINT)
			var side := "lower" if bank==0 else "upper"
			tip = "Blue drop to a %s bed   •   −38%% load for 12M"%side
			footer = "Prime both banks to automate drops" if not r.get("primed",0) else "Prime this bank to automate drops"
	if R.active(s) and held<0 and sharing<0 and returning<0 and v.z>0.:
		var donor := R.valve(s)
		if donor>=0:
			var growth := R.fraction(s,donor/3)*100.
			tip = "Tap × to cancel   •   Braking closes the valve"
			footer = "Valve   %d / 30%%   •   %s pump −38%%"%[growth,"upper" if donor<3 else "lower"]
		elif not queued and pick<0 and single<0 and not ready and forecast_id<0:
			if donor_bank>=0 and R.fraction(s,donor_bank)<R.VALVE:
				footer = "Opens at 30%   •   Uses the flower’s water"
			elif not cross and -1 not in r.pump and r.park<0 and lesson.x<0:
				if (r.get("sent",0) | r.get("returns",0))!=3:
					footer = "At 50%   •   Return water to the same pump"
		elif ready and not cross and not queued and single<0 and pick<0 and -1 not in r.pump and r.park<0 and lesson.x<0:
			var bank := R.return_bank(s)
			if bank>=0:
				var bed: int = r.pump[bank]
				tip = "Drag %s %s back to its pump   •   −32%% load"%["upper" if bank else "lower",R.FLOWER[R.kind(n,bed)]]
				footer = "Return spends the flower’s water"
				if R.reserve_for(s,bank)<0: footer = "No other bed needs this drop"
				elif gold & (1<<bed): footer = "Gold bloom still supplies one drop"
			else:
				tip = "Keep the runoff for the next pair or return it now"
				footer = "Saving water cuts the next load by 38%"
	if final_pair and pair>=0 and sharing<0 and returning<0 and R.queue_open(s) and fastest==kit and not R.pairing(s,pick,pair):
		tip = "Link the pinned beds to queue both   •   24M at the stop"
		footer = "Fitted gears are fastest with runoff"
	if final_pair and pair<0 and sharing<0 and returning<0:
		var wet := comparison(s,plan.x,kit,plan.y).w
		var dry := comparison(s,plan.x,kit,plan.y,saving).w
		if not is_finite(wet): footer = "Refit before starting the last pair"
		elif not is_finite(dry): footer = "Saving water prevents a stall"
		elif dry-wet>=.1: footer = "Keep runoff   •   Save ~%.1fs with this set"%(dry-wet)
		else: footer = "Check the last pair before using runoff"
		tip = "Tap both teal beds to plan the last pair" if pick<0 else "Tap the other teal bed to compare gear sets"
	if n<R.SIZE: h.label(812,547,footer,16,h.FAINT)
	if stage==n and n<R.SIZE and held<0 and sharing<0 and returning<0 and notice and Time.get_ticks_msec()<until and not (queued and R.blocked(s)): tip = notice
	if R.active(s) and v.z<=0. and not ready:
		tip = "Stalled   •   Select Torque and press 1 for reduction"
		if R.running(s,0) and R.running(s,1): tip = "Stalled   •   Tap a pump to brake it and free torque"
		elif s.Honey.gear(s)==0: tip = "Stalled   •   Press 1 for reduction"
	for k in 4:
		var box: Rect2 = g.north.organ.button(k+4)
		var on: bool = s.Honey.shifting(s) if k==3 else k==s.Honey.gear(s)
		var ink: Color = h.GOLD if on else h.WHITE
		h.panel(box.position.x,box.position.y,box.size.x,box.size.y,h.PANEL,ink if on else h.EDGE,11)
		h.label(box.position.x,box.position.y+19,["24 → 40","32 → 32","40 → 24","Auto"][k],16,ink,false,box.size.x)
		h.label(box.position.x,box.position.y+37,["Torque","Direct","Speed","Shift"][k],14,ink,false,box.size.x)
	return [title,tip]
