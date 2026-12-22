extends RefCounted
const Metal = preload("res://metalwork.gd")
const B = preload("res://ballast.gd")
const SPILL = preload("res://audio/spill.wav")
const C = preload("res://crossdrive.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const DARK := Color("112742")
const GREEN := Color("0d766f")
const GOLD := Color("f3af54")
const LIGHT := Color("ffedaa")
const MINT := Color("5bf4e2")
const RED := Color("be4d30")
const MODULE := .07
const GAP := MODULE*32
const AXES := [Z,X,Z]
const LINK := Rect2(951,118,260,41)
const RECOVER := Rect2(810,527,390,64)
const BACK := Rect2(810,600,390,50)
var root: Node3D
var boxes := []
var batches := []
var mounted_row := -1
var lighting: ShaderMaterial
var sockets: Mesh
var plates: Mesh
var markers := {}
var held := -1
var stage := -1
var focus := -1
var inside := false
var heard := -1
var rate_key := []
var rates := {}
var plans := {}
var plan_spans: Array[Vector3] = []

# The local valve sits between adjacent gear envelopes. Its indicator
# follows the metering screw, including when the shared shaft stalls.
const INLET := Vector3(-2.08,.27,1.55)
const STROKE := 2.86
const VALVE := 6
var valve: Node3D
var slide: Node3D
var delivery_id := -1

func build_valve(map):
	var c = map.city
	valve = c.group(root,Vector3.ZERO)
	for z in [.22,STROKE-.22]:
		c.box(valve,Vector3(.70,-.06,z),Vector3(.59,.13,.20),GREEN)
	c.box(valve,Z*STROKE*.5,Vector3(.86,.19,STROKE+.82),DARK)
	for side in [-1,1]:
		c.box(valve,X*side*.404+Z*STROKE*.5+U*.13,Vector3(.06,.09,STROKE+.81),GOLD)
		for i in 4:
			c.box(valve,X*side*.30+Z*(i+1)*STROKE/4.+U*.113,Vector3(.138,.036,.062),LIGHT)
	c.box(valve,Z*STROKE*.5+U*.134,Vector3(.095,.078,STROKE+.23),GOLD)
	for z in [-.345,STROKE+.345]:
		c.box(valve,Z*z+U*.145,Vector3(.74,.10,.102),GOLD)
	map.Batch.bake_upright(valve,c.metal)
	slide = c.group(valve,Vector3.ZERO)
	c.drum(slide,U*.229,.288,.11,GOLD,-1.,20)
	c.drum(slide,U*.353,.24,.138,GREEN,-1.,20)
	c.drum(slide,U*.45,.188,.056,MINT,-1.,20)
	c.drum(slide,U*.492,.075,.028,LIGHT)
	map.Batch.bake_upright(slide,c.metal)

func local_valve(s) -> bool:
	return inside and focus>=6 and focus==B.bay(s) and B.active(s)

func grip(g,progress := 0.) -> Vector2:
	return g.screen_point(valve.global_position+U*.506+Z*STROKE*progress)

func origin(map,n: int) -> Vector3:
	return map.highlift.center(map,n)+X*1.6+Z*3.2

func seat(map,n: int,i: int) -> Vector3:
	var pos := origin(map,n)
	for j in i: pos += AXES[j]*GAP
	return pos

func prepare(c):
	if lighting: return
	lighting = c.metal.duplicate()
	lighting.set_shader_parameter("bounce",.30)
	var m := Metal.new(true)
	m.ring(.32,.821,.184,.102,GREEN,36)
	m.ring(.809,.862,.195,.121,GOLD,36)
	m.ring(.864,.951,.174,.093,DARK,36)
	for i in 24:
		m.bar(TAU*i/24.,.84,.969,.071 if i%6 else .128,.233,.052,LIGHT if i%6 else MINT)
	sockets = m.bake()
	m = Metal.new(true)
	m.ring(.166,.239,.0,.113,GOLD,20)
	m.disk(.18,.051,.187,MINT,12,false)
	m.disk(.096,.164,.062,LIGHT,8,false)
	plates = m.bake()

func attach(parent,p: Vector3,mesh: Mesh):
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = lighting
	parent.add_child(node)
	node.position = p
	return node

func witness(teeth: int) -> Mesh:
	if not markers.has(teeth):
		var m := Metal.new(true)
		var r := .05*(teeth-3.5)
		m.ring(r*.78,r*.86,.104,.096,GOLD,teeth)
		m.bar(0.,r*.67,r*.94,.139,.179,.046,MINT)
		m.bar(PI,r*.75,r*.891,.084,.173,.034,LIGHT)
		markers[teeth] = m.bake()
	return markers[teeth]

func build(map,n: int):
	var c = map.city
	prepare(c)
	var a := origin(map,n)
	var base = c.group(root,a)
	var line = map.wheel(root,a,32,c.BRASS)
	line.get_child(0).material_override = lighting
	var lights := []
	var shelf := X*GAP*.5+Z*GAP*1.5
	c.box(base,shelf+U*.233,Vector3(4.41,.086,4.34),DARK)
	for f in [-1,1]:
		c.box(base,shelf+X*(2.16*f)+U*.303,Vector3(.09,.12,4.34),GOLD)
		c.box(base,shelf+Z*(2.14*f)+U*.303,Vector3(4.21,.12,.069),GOLD)
		for j in 7:
			c.drum(base,shelf+X*(2.16*f)+Z*((j-3)*.593)+U*.371,.051,.052,LIGHT,-1,8)
	for k in 2:
		var pos := shelf+Z*(GAP*(k-.5))
		c.drum(base,pos+U*.329,.147,.149,RED,-1,8)
		c.drum(base,pos+U*.414,.094,.065,LIGHT,-1,8)
	for i in 4:
		var p := seat(map,n,i)-a
		var level := .55+.51*mini(i,2)
		var floor_y := -.30 if i==0 else .29
		c.drum(base,p+U*floor_y,.77,.128,DARK,-1,24)
		c.drum(base,p+U*(floor_y+.073),.662,.053,GOLD,-1,24)
		c.drum(base,p+U*(floor_y+.125),.578,.056,GREEN,-1,16)
		c.drum(base,p+U*((level+floor_y)*.5+.11),.145,level-floor_y+.24,GOLD)
		c.drum(base,p+U*(level+.225),.279,.106,DARK,-1,12)
		c.drum(base,p+U*(level+.312),.159,.083,LIGHT,-1,8)
		if i>0:
			attach(root,a+p+U*.137,sockets)
			var foot = c.group(root,a+p+U*(level+.356))
			attach(foot,Vector3.ZERO,plates)
			lights.append(foot)
		if i==3: continue
		var axis: Vector3 = AXES[i]
		var mid := p+axis*GAP*.5
		var y := -.328 if i==0 else .182
		c.box(base,mid+U*y,Vector3(.62,.16,.62)+axis*GAP,GREEN)
		for f in [-1,1]:
			var edge: Vector3 = mid+U*(y+.074)+axis.cross(U)*(.264*f)
			c.box(base,edge,Vector3(.077,.048,.077)+axis*GAP,GOLD)
	c.drum(base,Z*GAP-U*.035,.277,.62,DARK,-1,12)
	c.drum(base,Z*GAP-U*.328,.462,.094,GOLD,-1,16)
	c.box(base,-Z*.675-U*.487,Vector3(1.01,.249,1.38),GREEN)
	c.drum(base,-U*.348,.462,.22,GOLD)
	map.Batch.bake_upright(base,c.metal)
	boxes.append({"source":line,"gears":[],"lights":lights,"angles":[]})

func mount(map,u: Dictionary,n: int,i: int,k: int):
	var teeth: int = C.TEETH[k]
	for j in 2:
		var p := seat(map,n,i+j)+U*(.55+i*.51)
		var gear = map.wheel(root,p,teeth if not j else 64-teeth,map.city.BRASS if not j else map.city.COPPER)
		gear.scale = Vector3.ONE*(MODULE/.1)
		gear.get_child(0).material_override = lighting
		attach(gear,Vector3.ZERO,witness(teeth if not j else 64-teeth))
		u.gears.append(gear)
	u.angles.append(0.)

func ungroup():
	for batch in batches:
		batch.enable(false)
		batch.free()
	batches.clear()

func sync(map,s):
	if not C.open(s):
		if root:
			ungroup()
			root.queue_free()
			root = null
			boxes.clear()
			valve = null
			slide = null
		return
	if not root: root = map.city.group(map,Vector3.ZERO)
	root.position = map.highlift.root.position
	while boxes.size()+6<=s.Ballast.bay(s): build(map,boxes.size()+6)
	if local_valve(s):
		if not valve: build_valve(map)
		valve.visible = true
		valve.position = origin(map,focus)+INLET
		slide.position.z = STROKE*B.fraction(s)
	elif valve: valve.visible = false
	var done := C.count(s)
	# The workshop replaces six output lights as each gallery opens.
	# Rebuild only when that set changes, even if the player stays wide.
	var next_row: int = s.Optics.row(s) if s.Optics.open(s) else -1
	if next_row!=mounted_row:
		ungroup()
		mounted_row = next_row
	var fitted := done+int(C.active(s))
	for idx in boxes.size():
		var n := idx+6
		var u: Dictionary = boxes[idx]
		var phi: float = map.city.mesh_phase(0.,map.highlift.feeds[n],32,32)
		u.source.rotation.y = fmod(phi,TAU)
		for i in 3:
			var id := idx*3+i
			var fill := 1. if id<done else (C.fraction(s) if id==done else 0.)
			var light = u.lights[i]
			light.visible = fill>.001 and not (i==2 and idx/6<=mounted_row)
			if light.visible and not is_equal_approx(light.scale.y,fill): light.scale.y = fill
			if id>=fitted: continue
			var k: int = s.fleet.cross.kits[id]
			if u.gears.size()==i*2: mount(map,u,n,i,k)
			var teeth: int = C.TEETH[k]
			u.gears[i*2].rotation.y = fmod(phi,TAU)
			phi = map.city.mesh_phase(PI/2 if i==1 else 0.,phi,teeth,64-teeth)
			u.gears[i*2+1].rotation.y = fmod(phi,TAU)
			u.angles[i] = phi
	if ((map.highlift.inside and map.highlift.wide) or (map.gallery.inside and map.gallery.wide) or (map.span.inside and map.span.wide) or (map.choir.inside and map.choir.wide)) and done==C.SIZE:
		if not batches: batches = map.Instances.districts(map,[root],true)
		for batch in batches: batch.sync_group(true)
	elif batches: ungroup()

func card(k: int) -> Rect2:
	return Rect2(810,266+86*k,390,78)

func hub(g) -> Vector2:
	var i := C.count(g.state)%3
	return g.screen_point(root.global_position+seat(g.north,C.tower(g.state),i)+U*(.81+i*.51))

# Project pitch circles in the gear plane so they stay tangent when
# the player changes the camera. The outer marks show the tooth count.
func preview(h,n: int,j: int,k: int):
	var g = h.game
	var a: Vector3 = root.global_position+seat(g.north,n,j)+U*(.55+.51*j)
	var center: Vector2 = g.screen_point(a)
	var right: Vector2 = g.screen_point(a+X)-center
	var back: Vector2 = g.screen_point(a+Z)-center
	var color: Color = h.MINT if hub(g).distance_to(g.north.pointer)<51 else h.GOLD
	var phase: float = boxes[n-6].angles[j-1] if j else g.north.city.mesh_phase(0.,g.north.highlift.feeds[n],32,32)
	for i in 2:
		var p: Vector2 = g.screen_point(a+AXES[j]*GAP*i)
		var teeth: int = C.TEETH[k] if not i else 64-C.TEETH[k]
		var r := MODULE*teeth*.5
		var rim := PackedVector2Array()
		for t in teeth+1:
			var theta := phase+TAU*t/teeth
			var along := right*sin(theta)+back*cos(theta)
			rim.append(p+r*along)
			if t<teeth: h.draw_line(p+r*along,p+(r+.088)*along,color,2.,true)
		h.draw_polyline(rim,h.INK,5.,true)
		h.draw_polyline(rim,color,2.,true)
		h.panel(p.x-18,p.y-14,36,28,h.INK,color,8)
		h.label(p.x-18,p.y+6,str(teeth),16,color,true,36)
		if not i: phase = g.north.city.mesh_phase(PI/2 if j==1 else 0.,phase,teeth,64-teeth)

func drive_now(s) -> Vector3:
	var current: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
	if not s.couplings[4]: return Vector3(current.x,0.,0.)
	return current

func stalled(s) -> bool:
	return C.active(s) and drive_now(s).z<=0.

func press(g,p: Vector2) -> bool:
	held = -1
	var s = g.state
	if not inside:
		if g.north.highlift.inside and not g.north.highlift.wide and C.open(s) and not s.Optics.open(s) and LINK.has_point(p):
			held = 5
			return true
		return false
	stage = C.count(s)
	if local_valve(s) and valve and valve.visible and not stalled(s) and B.can_fill(s) and grip(g).distance_to(p)<36.:
		held = VALVE
		delivery_id = B.count(s)
		return true
	if BACK.has_point(p): held = 4
	if RECOVER.has_point(p) and stalled(s): held = 3
	for k in 3:
		if card(k).has_point(p) and C.legal(s,k): held = k
	return true

func release(g,p: Vector2):
	var k := held
	held = -1
	if k==5:
		if LINK.has_point(p): g.north.view_cross(g)
		return
	if k==4:
		if BACK.has_point(p): g.north.view_lift(g)
		return
	var s = g.state
	if k==VALVE:
		if stalled(s) or not local_valve(s) or delivery_id!=B.count(s) or not valve or grip(g,1.).distance_to(p)>35.: return
		if not B.fill(s): return
		g.play_sound(SPILL,-7.)
		g.save()
		return
	if stage!=C.count(s) or k<0 or not inside: return
	if k==3:
		if not RECOVER.has_point(p) or not stalled(s): return
		s.Honey.shift(s,0)
		g.north.action(g,"reduction")
		g.save()
		return
	if hub(g).distance_to(p)>51:
		g.hud.notify("Drag the pair to the gold bearing")
		return
	if not C.fit(s,k):
		g.hud.notify("Need %dM brass"%[C.PRICE[k]/1000000] if s.brass<C.PRICE[k] else "Wait for the current job")
		return
	g.play_sound(g.SEAT,-7.)
	g.save()

func link_label(s) -> String:
	var state := "Waiting"
	if C.count(s)==C.SIZE: state = "Complete"
	elif stalled(s): state = "Stalled"
	elif C.active(s): state = "Seating %d%%"%floori(C.fraction(s)*100.)
	elif C.ready(s): state = "Fit pair %d/3"%(C.count(s)%3+1)
	return "Crossdrive [F]   •   "+state

func overlay(h) -> Array:
	var g = h.game
	var s = g.state
	var done := C.count(s)
	var n := C.tower(s)
	var j := done%3
	var title := "Crossdrive   •   %d / 30 transmissions   •   %d / 90 pairs"%[done/3,done]
	var tip := "Drag a gear pair to the gold bearing   •   Match the final ratio"
	h.panel(787,110,439,565,h.INK,h.EDGE,20)
	h.label(810,150,"Crossdrive   •   Tower %d"%(focus+1),24,h.WHITE,true)
	var active := C.active(s)
	var ready := C.ready(s)
	var spans: Array[Vector3] = []
	var delivery := INF
	var proposed := INF
	if ready:
		spans = s.Ballast.freight_spans(s)
		var key := [done,C.load_at(s),s.Ballast.count(s),s.fleet.ballast.load,s.Honey.gear(s),s.Honey.shifting(s),s.governor,
			s.drive,s.couplings[4],s.Rime.ratio(s),s.Honey.torque(s),s.stall_torque(),s.gravity(),s.drag()]
		if key!=rate_key:
			rate_key = key
			rates.clear()
			plans.clear()
	if not ready:
		tip = "All thirty drives connected" if done==C.SIZE else "Supply the next tower to uncover its input gear"
		h.label(810,210,"All drives ready" if done==C.SIZE else "Waiting for Highlift",21,h.MINT,true)
		h.label(810,258,"%d completed gear pairs"%done,18,h.WHITE)
		if s.Ballast.can_fill(s):
			var left: int = s.Ballast.free_water(s)
			h.panel(810,303,390,125,h.PANEL,h.EDGE,12)
			h.label(810,340,"Water ballast   •   %d left"%left,20,h.MINT,true,390)
			h.label(810,374,"Lift screw   ~%.1f → %.1f rpm"%[s.Ballast.dry_rpm(s),s.Ballast.filled_rpm(s)],18,h.WHITE,false,390)
			h.label(810,407,"One charge offsets %d N·m this trip"%s.Ballast.current_relief(s),17,h.FAINT,false,390)
			tip = "Press B and drag the cistern to the descending tray"
		if s.Optics.preparing(s):
			var entry: Rect2 = g.north.gallery.EARLY
			h.panel(entry.position.x,entry.position.y,entry.size.x,entry.size.y,h.PANEL,h.GOLD,11)
			h.label(810,483,"Plan the first lens   [S]",19,h.GOLD,true,390)
			tip = "Lay out the lens route while the final freight climbs"
		elif s.Optics.open(s):
			h.panel(810,308,390,62,h.PANEL,h.GOLD,11)
			h.label(810,346,"Luminarium   [S]",19,h.GOLD,true,390)
			var lesson: Array = s.Optics.lesson(s)
			if lesson:
				h.label(810,413,lesson[0],18,h.MINT,true,390)
				tip = lesson[1]
	else:
		var goal := C.factor(C.target(n))
		if not active and (plans.is_empty() or spans!=plan_spans):
			plans = C.plans(s,spans,rates)
			plan_spans = spans
		var pick := -1
		for k in plans:
			if held==k or (held<0 and card(k).has_point(h.mouse)): pick = k
		var header := "Input %.2f×   •   Output needed %.2f×"%[C.factor(C.step(s)),goal]
		if pick>=0:
			header = "Target %.2f×   •   Plan %dM brass"%[goal,plans[pick].price/1000000]
			tip = "Gold fits next   •   Total assumes fitting the shown pairs back to back"
		elif not active: tip = "Hover for a full route   •   Drag one pair to the gold bearing"
		h.label(810,185,header,18,h.GOLD)
		var speeds := C.speeds(s)
		for i in 3:
			var x := 810+134*i
			var k: int = s.fleet.cross.kits[done-j+i] if i<j+int(active) else -1
			var ink: Color = h.MINT if i<j else (h.GOLD if i==j else h.FAINT)
			var mounted := k>=0
			if not mounted and pick>=0:
				k = plans[pick].order[i-j]
				ink = h.GOLD if i==j else h.MINT
			h.panel(x,197,121,56,h.PANEL,ink,9)
			var label := "%d → %d"%[C.TEETH[k],64-C.TEETH[k]] if k>=0 else "Pair %d"%(i+1)
			h.label(x,219 if mounted else 231,label,16,ink,true,121)
			if mounted:
				var rate := "%.1f rpm %s"%[absf(speeds[i]),"CW" if speeds[i]<0 else "CCW"] if speeds[i]!=0. else "Stopped"
				h.label(x,242,rate,14,h.WHITE,false,121)
		if active:
			var p := hub(g)
			h.draw_arc(p,39,-PI/2,-PI/2+TAU*C.fraction(s),48,h.MINT,4,true)
		else:
			h.ring(hub(g),32,h.GOLD)
			h.ring(hub(g),38,h.GOLD,.57)
			if held in range(3):
				var start := Vector2(810,card(held).get_center().y)
				if g.north.pointer.x<start.x-8: g.north.arrow(h,start,g.north.pointer,h.MINT)
				preview(h,n,j,held)
		for k in 3:
			var y := card(k).position.y
			var teeth: int = C.TEETH[k]
			var chosen: bool = active and s.fleet.cross.kits.back()==k
			var legal := C.legal(s,k)
			var ink: Color = h.MINT if k==held or chosen else (h.WHITE if legal else h.FAINT)
			h.panel(810,y,390,78,h.PANEL,ink if held==k or chosen else h.EDGE,10)
			var ratio := C.factor(C.step(s)+k-1)
			h.label(824,y+27,"%d → %d   •   %.2f×   •   %dM"%[teeth,64-teeth,ratio,C.PRICE[k]/1000000],17,ink,true)
			if legal:
				var total: float = plans[k].seconds
				var text := "Total ~%.1fs"%total if is_finite(total) else "Route stalls"
				h.label(1062,y+27,text,16,h.GOLD if k==pick or is_inf(total) else h.WHITE,false,132)
			var label := "Would miss the final ratio"
			if active:
				label = "Locked during seating"
				if chosen:
					label = "Seating   •   %d%%"%(100*C.fraction(s))
					var left: float = INF
					if spans:
						var times := C.overlap(s,k,spans,rates)
						left = times.x
						delivery = times.y
					else:
						var speed: float = drive_now(s).z*C.ratio(s,k)
						if speed>0.: left = (1.-C.fraction(s))*60*C.turns(s)/speed
					if is_finite(left): label += "   •   ~%.1fs left"%left
			elif legal:
				var v: Vector3 = s.Rain.forecast(s,C.load_for(s,k))
				var speed := v.z*C.ratio(s,k)
				label = "%.1f / %.1f N·m   •   Pair ~%.1fs"%[v.x,v.y,60*C.turns(s)/speed] if speed>0 else "Stall   •   Shift to reduction"
				if spans and speed>0.:
					var times := C.overlap(s,k,spans,rates)
					if is_finite(times.x) and is_finite(times.y):
						delivery = times.z
						label = "%.1f / %.1f N·m   •   Pair ~%.1fs   •   Lift +%.1fs"%[v.x,v.y,times.x,maxf(0.,times.y-times.z)]
						if pick==k:
							proposed = times.y
							if is_finite(times.w):
								var change := "Save" if times.w>=0. else "Lose"
								tip = "%s ~%.1fs vs fitting the same pair after the queue"%[change,absf(times.w)]
					else: label = "Would stall before both finish"
			h.label(824,y+58,label,16,ink)
		if active:
			tip = "Pair %d   •   %.2f / %.2f turns   •   %.1f rpm"%[j+1,C.fraction(s)*C.turns(s),C.turns(s),absf(speeds[j])]
			if stalled(s): tip = "Stalled   •   Engage reduction to increase available torque" if s.couplings[4] else "Reconnect the drive to resume seating"
	var freight: Dictionary = s.fleet.ballast
	if not ready and freight.has("ahead"):
		tip = "First carrier ready for Tower %d   •   B to change it"%(s.Ballast.bay(s)+2)
	elif not ready and freight.picks and s.Ballast.can_send(s,freight.picks[0]):
		tip = "Press B to send an unloaded carrier ahead to Tower %d"%(s.Ballast.bay(s)+2)
	var queue: int = freight.queue.size()+int(freight.has("ahead"))
	var current: Vector3 = drive_now(s)
	if stalled(s):
		h.panel(810,527,390,64,h.PANEL,h.GOLD,10)
		h.label(810,554,"Stalled   •   %.1f / %.1f N·m"%[current.x,current.y],17,h.GOLD,true,390)
		h.label(810,578,"Engage reduction" if s.couplings[4] else "Reconnect the drive",16,h.WHITE,false,390)
	else:
		h.label(810,553,"Highlift   %d / 180   •   %.1f / %.1f N·m"%[s.Ballast.count(s),current.x,current.y],17,h.MINT)
		var status := "%d waiting"%(queue-1) if queue>1 else "Lifting" if queue else "Freight idle"
		if is_finite(delivery):
			var eta := "Delivery ~%.1fs"%delivery
			if is_finite(proposed): eta += " → ~%.1fs"%proposed
			h.label(810,580,"%s   •   %s"%[status,eta],16,h.WHITE)
			if not active and is_inf(proposed): tip = "Drag to the gold bearing   •   Hover to compare with waiting"
		else: h.label(810,580,status+"   •   Required / available torque",16,h.FAINT)
	if local_valve(s) and valve and valve.visible and not stalled(s):
		var start := grip(g)
		var end := grip(g,1.)
		var open := B.can_fill(s)
		var pulling := held==VALVE
		var caption := ""
		if pulling and (not open or delivery_id!=B.count(s)):
			tip = "Lift changed   •   Release and try again"
		elif open:
			caption = "Water ×%d"%B.free_water(s)
			h.ring(start,23,h.MINT)
			h.ring(end,18,h.GOLD)
			var hover := start.distance_to(h.mouse)<36.
			if pulling or hover or (not ready and held<0 and not s.Optics.preparing(s)):
				var stop: Vector2 = g.north.pointer if pulling else end.move_toward(start,23.)
				if start.distance_to(stop)>31.: g.north.arrow(h,start.move_toward(stop,18.),stop,h.MINT,false)
				var action := "Release" if pulling and end.distance_to(g.north.pointer)<=35. else "Pull to gold"
				tip = "%s   •   Lift −%.0f N·m   •   Screw ~%.1f → %.1f rpm"%[action,B.current_relief(s),B.dry_rpm(s),B.filled_rpm(s)]
			elif active and held<0: tip = "Pull Water to gold to ease the lift   •   Both machines share the drive"
		elif freight.has("water"):
			caption = "Ports %d / 4"%freight.ports
			for i in freight.ports:
				h.draw_circle(grip(g,(i+1)*.25)+Vector2(-18,0),4,h.MINT)
		elif B.free_water(s)<=0:
			caption = "Reserved" if B.reserves(s)>0 else "Empty"
		elif B.turns(focus,B.count(s)%5)*TAU-B.arc(s)<=B.STROKE+.001:
			caption = "Arriving"
		else:
			caption = "Light load"
		if caption:
			var ink: Color = h.MINT if open or freight.has("water") else h.FAINT
			h.panel(start.x-60,start.y-61,120,32,h.INK,ink,10)
			h.label(start.x-60,start.y-39,caption,16,ink,true,120)
	h.panel(810,600,390,50,h.PANEL,h.GOLD,11)
	h.label(810,632,"Highlift [B]   •   "+B.next_action(s,local_valve(s)),18,h.GOLD,true,390)
	return [title,tip]
