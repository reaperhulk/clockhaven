extends RefCounted
const W = preload("res://skywire.gd")
const U := Vector3.UP
const TINT := [Color("61f7de"),Color("ffbc60")]
const INK := Color("102439")
const BACK := Rect2(88,640,168,46)
const CANCEL := Rect2(994,640,196,46)
const HINT := Rect2(280,640,218,46)
var suggestion := []
const LOOK := Rect2(521,640,238,46)
const CLIP = preload("res://audio/pallet0.wav")
const BRAKE = preload("res://audio/catch.wav")
const SPOOL = preload("res://audio/reel.wav")
var post := preload("res://post_view.gd").new()
var detail := []
var root
var spans := {}
var towers := {}
var selected := -1
var note := ""
var heard := -1
var inlet := -1
var paid := 0
var stopped := false
var outlet := 640.
var paying := []
var split_link := 0
var last_steps := -1.
var carriage: Node3D
var roller: Node3D
var shade: MeshInstance3D
var shade_material: StandardMaterial3D
var halos: MultiMeshInstance3D
var halo_span := []
var line_batches := []
var lamp_batches := []
var halo_material: ShaderMaterial
var distances := PackedFloat64Array()
const WHEEL := .23
var castings := {}
var previous := {}
var deselect := false

# Cache both painted metal and the separate emissive glass surface.
func reuse(body,key: int) -> bool:
	if not castings.has(key): return false
	for model in castings[key]:
		var part := MeshInstance3D.new()
		part.mesh = model[0]
		part.material_override = model[1]
		part.cast_shadow = model[2]
		body.add_child(part)
	return true

func store_casting(map,body,key: int):
	map.Batch.bake_upright(body,map.city.metal)
	castings[key] = []
	for part in body.get_children():
		castings[key].append([part.mesh,part.material_override,part.cast_shadow])


func roof(v,n: int) -> Vector3:
	return v.canopy.center(v,n)+U*10.6

func point(v,g,n: int) -> Vector2:
	return g.screen_point(v.root.to_global(roof(v,n)))

func mast(v,map,n: int):
	var c = map.city
	var body = c.group(root,roof(v,n))
	towers[n] = body
	if reuse(body,-1): return
	# The spar passes through the optional crown inside its open centre.
	c.drum(body,-U*1.13,.115,2.26,TINT[1],-1,8)
	c.drum(body,-U*.44,.42,.6,INK,.31,8)
	c.drum(body,Vector3.ZERO,.62,.36,TINT[1],-1,12)
	c.drum(body,U*.7,.52,1.04,c.LIT,.77,8)
	c.drum(body,U*1.43,.95,.42,TINT[1],.22,8)
	c.drum(body,U*1.85,.19,.42,TINT[1],.01,8)
	store_casting(map,body,-1)

# A captive wheel rolls along the thick cable, just behind the
# crimp. The thinner pilot line continues from there to the far mast.
func make_carriage(map,body):
	var c = map.city
	carriage = c.group(body,Vector3.ZERO)
	var chassis = c.group(carriage,Vector3.ZERO)
	var axis := Vector3(-.29,.11+WHEEL,0.)
	var jaw := Vector3(.02,0.,0.)
	c.drum(chassis,jaw,.17,.34,INK,-1,12).rotation.z = PI/2
	for side in [-1,1]:
		c.drum(chassis,jaw+Vector3(.14*side,0.,0.),.19,.06,c.GOLD,-1,12).rotation.z = PI/2
		var arm = c.box(chassis,(axis+jaw)*.5+Vector3.BACK*.21*side,Vector3(.14,(axis-jaw).length(),.08),c.GOLD)
		arm.rotation.z = atan2(jaw.x-axis.x,axis.y)
		c.box(chassis,axis+Vector3(0.,.15,.21*side),Vector3(.09,.3,.08),c.GOLD)
	c.box(chassis,axis+U*.3,Vector3(.25,.09,.5),INK)
	c.drum(chassis,axis,.075,.56,c.GOLD,-1,10).rotation.x = PI/2
	c.drum(chassis,axis+U*.445,.13,.2,c.LIT,-1,10)
	map.Batch.bake_upright(chassis,c.metal)
	roller = c.group(carriage,axis)
	c.drum(roller,Vector3.ZERO,WHEEL,.32,INK,-1,16).rotation.x = PI/2
	for side in [-1,1]:
		c.drum(roller,Vector3.BACK*.16*side,.18,.02,c.GOLD,-1,12).rotation.x = PI/2
		c.drum(roller,Vector3(.12,0.,.18*side),.04,.02,c.LIT,-1,8).rotation.x = PI/2
	map.Batch.bake_upright(roller,c.metal)

# Keep instance transforms local to the span. The two lines grow from
# opposite ends and all the lamp surfaces share one visibility count.
func copies(parent,mesh: Mesh,material: Material,count: int) -> MultiMeshInstance3D:
	var part := MultiMeshInstance3D.new()
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = mesh
	group.instance_count = count
	group.visible_instance_count = 0
	part.multimesh = group
	part.material_override = material
	parent.add_child(part)
	return part

func span(v,map,a: int,b: int,pump: int,moving := false) -> Array:
	var c = map.city
	var body = c.group(root,roof(v,a))
	var delta := roof(v,b)-roof(v,a)
	var length := delta.length()
	body.rotation.y = atan2(-delta.z,delta.x)
	var tint: Color = TINT[pump/27]
	var key := roundi(length*100.)*2+pump/27
	if not moving and reuse(body,key): return [a,pump,body,[]]
	if moving:
		make_carriage(map,body)
		for pilot in [false,true]:
			var mesh := CylinderMesh.new()
			mesh.radial_segments = 6
			mesh.rings = 0
			mesh.top_radius = .038 if pilot else .11
			mesh.bottom_radius = mesh.top_radius
			mesh.height = 1.
			line_batches.append(copies(body,mesh,c.finish_for(c.GOLD if pilot else tint),12))
		# Visible instances form a prefix. Reverse the pilot indices so
		# the thin line retracts from the near end as the cable grows.
		distances = PackedFloat64Array([0.])
	var prev := Vector3.ZERO
	var pieces: Array[Transform3D] = []
	for j in range(1,13):
		var f := j/12.
		var p := Vector3(length*f,-5.*f*(1.-f),0.)
		if moving:
			var pose := Transform3D(Basis(Quaternion(U,(p-prev).normalized())),(p+prev)*.5)
			pose.basis.y = p-prev
			line_batches[0].multimesh.set_instance_transform(j-1,pose)
			line_batches[1].multimesh.set_instance_transform(12-j,pose)
			distances.append(distances[-1]+p.distance_to(prev))
			pieces.append(pose)
		else:
			var cord = c.drum(body,(p+prev)*.5,.11,p.distance_to(prev),tint,-1,6)
			cord.quaternion = Quaternion(U,(p-prev).normalized())
		if j%2:
			if moving and lamp_batches:
				for batch in lamp_batches: batch.multimesh.set_instance_transform(j/2,Transform3D(Basis.IDENTITY,p))
				prev = p
				continue
			var lamp = c.group(body,p) if moving else body
			var mount := Vector3.ZERO if moving else p
			c.drum(lamp,mount-U*.23,.13,.46,TINT[1],-1,6)
			c.drum(lamp,mount-U*.46,.59,.32,c.GOLD,.14,8)
			c.drum(lamp,mount-U*.68,.57,.12,INK,-1,8)
			c.drum(lamp,mount-U*1.13,.39,.78,c.LIT if pump else "54ebed",.48,8)
			for side in 4:
				var ray := Vector3.RIGHT.rotated(U,side*PI*.5+PI*.25)
				c.drum(lamp,mount+ray*.44-U*1.13,.045,.81,c.GOLD,-1,5)
			c.drum(lamp,mount-U*1.6,.36,.16,INK,.54,8)
			c.drum(lamp,mount-U*1.81,.05,.26,c.GOLD,.3,8)
			if moving:
				map.Batch.bake_upright(lamp,c.metal)
				for surface in lamp.get_children():
					var batch := copies(body,surface.mesh,surface.material_override,6)
					batch.cast_shadow = surface.cast_shadow
					batch.multimesh.set_instance_transform(0,lamp.transform)
					lamp_batches.append(batch)
				lamp.free()
		prev = p
	if not moving: store_casting(map,body,key)
	return [a,pump,body,pieces]

# A single translucent plane below the lowest pendant quiets the
# distant rooftops. Fade it before the camera leaves the span.
func frame_span(v,g):
	if not root: return
	var returning: bool = shade and shade.visible and g.flight and g.flight.is_running() and not post.opened
	if (not detail and not returning) or not v.inside or v.close!=-10:
		if halos: halos.visible = false
		if shade: shade.visible = false
		return
	if not shade:
		shade = MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(190.,190.)
		shade.mesh = plane
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shade_material = StandardMaterial3D.new()
		shade_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shade_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shade.material_override = shade_material
		root.add_child(shade)
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE*3.4
		halo_material = ShaderMaterial.new()
		halo_material.shader = preload("res://halo.gdshader")
		halo_material.set_shader_parameter("front_offset",.56)
		halos = copies(root,quad,halo_material,6)
		halos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fade := 1.-smoothstep(21.,34.,g.zoom)
	shade.visible = fade>.001
	if shade.visible: shade_material.albedo_color = Color(.016,.044,.105,.58*fade)
	halo_material.set_shader_parameter("saturation",fade)
	if not detail: return
	var a := roof(v,detail[0])
	var b := roof(v,detail[1])
	shade.position = (a+b)*.5-U*3.55
	var s = g.state
	var live: bool = W.active(s) and detail==s.fleet.wire.live
	var pump: int = s.fleet.wire.pump if live else W.source(W.tree(s),detail[1])
	halo_material.set_shader_parameter("tint",TINT[pump/27])
	halos.visible = shade.visible
	halos.multimesh.visible_instance_count = W.lanterns(12.*W.progress(s)) if live else 6
	if halo_span!=detail:
		halo_span = detail.duplicate()
		for i in 6:
			var f := (2*i+1)/12.
			var p := a.lerp(b,f)-U*(5.*f*(1.-f)+1.13)
			halos.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))

func sync(v,map,s):
	if not s.Duet.open(s):
		post.sync(v,map,s)
		if root:
			root.queue_free()
			root = null
			shade = null
			halos = null
			halo_span.clear()
			line_batches.clear()
			lamp_batches.clear()
			spans.clear()
			previous.clear()
			towers.clear()
			paying.clear()
			detail.clear()
		return
	if not root and not s.fleet.has("wire") and not (v.inside and v.close==-10): return
	if not root:
		root = map.city.group(v.root,Vector3.ZERO)
		for n in [0,27]: mast(v,map,n)
	root.visible = not v.inside or v.close in [-10,-11,-7]
	var net := W.tree(s)
	var live: Array = s.fleet.wire.live if W.active(s) else []
	if paying and (not live or paying[0]!=live[0] or paying[4]!=live[1]):
		line_batches.clear()
		lamp_batches.clear()
		paying[2].free()
		paying.clear()
	if net!=previous:
		previous = net.duplicate()
		for n in net:
			if not towers.has(n): mast(v,map,n)
			var pump := W.source(net,n)
			if spans.has(n) and (spans[n][0]!=net[n] or spans[n][1]!=pump):
				spans[n][2].free()
				spans.erase(n)
			if not spans.has(n): spans[n] = span(v,map,net[n],n,pump)
	post.sync(v,map,s)
	if not live: return
	if not towers.has(live[1]): mast(v,map,live[1])
	if not paying:
		paying = span(v,map,live[0],live[1],s.fleet.wire.pump,true)
		paying.append(live[1])
		split_link = 0
		last_steps = -1.
	# Pay out only the leading segment. Previously seated lanterns
	# stay fixed at the same arclength until the cable is fully baked.
	var steps := W.progress(s)*12.
	if steps==last_steps: return
	last_steps = steps
	var j := mini(11,int(steps))
	var f := steps-j
	var cord: MultiMesh = line_batches[0].multimesh
	var pilot: MultiMesh = line_batches[1].multimesh
	var full: Transform3D = paying[3][j]
	var start := full.origin-full.basis.y*.5
	var tip := start+full.basis.y*f
	# Restore the old split if a large step crossed one or more links.
	if split_link!=j:
		cord.set_instance_transform(split_link,paying[3][split_link])
		pilot.set_instance_transform(11-split_link,paying[3][split_link])
		split_link = j
	cord.visible_instance_count = ceili(steps)
	pilot.visible_instance_count = 12-int(steps)
	if f>0.: cord.set_instance_transform(j,Transform3D(full.basis.scaled_local(Vector3(1.,f,1.)),start.lerp(tip,.5)))
	if f<1.: pilot.set_instance_transform(11-j,Transform3D(full.basis.scaled_local(Vector3(1.,1.-f,1.)),tip+full.basis.y*((1.-f)*.5)))
	for batch in lamp_batches: batch.multimesh.visible_instance_count = W.lanterns(steps)
	var distance := lerpf(distances[j],distances[j+1],f)
	var clearance := minf(distance,distances[-1]-distance)
	carriage.visible = clearance>.67
	carriage.position = tip
	carriage.rotation.z = atan2(full.basis.y.y,full.basis.y.x)
	carriage.scale = Vector3.ONE*maxf(.001,smoothstep(.67,1.28,clearance))
	roller.rotation.z = -fmod(distance/WHEEL,TAU)

func hit(v,g,p: Vector2) -> int:
	for n in 28:
		if point(v,g,n).distance_to(p)<47: return n
	return -1

func s_ready(s) -> bool:
	return s.Post.open(s) and not W.active(s)

func stop(pump: int,k: int) -> Vector2:
	return Vector2(106,530-90*k) if pump==0 else Vector2(1174,266+90*k)

func slot(pump: int,p: Vector2) -> int:
	for k in 3:
		if p.distance_to(stop(pump,k))<34.: return k
	return -1

func can_hint(s) -> bool:
	return s_ready(s) and not s.Post.active(s) and not W.balanced(W.tree(s))

func press(v,g,p: Vector2):
	note = ""
	if post.opened or (not detail and s_ready(g.state) and post.ENTRY.has_point(p)):
		v.held = 84 if post.opened else 85
		return true
	if not detail and can_hint(g.state) and HINT.has_point(p):
		v.held = 88
		return true
	if not detail and W.tree(g.state).size()>=6:
		for pump in [0,27]:
			if slot(pump,p)>=0:
				v.held = 86+pump/27
				selected = -1
				return true
	v.held = 83 if detail or LOOK.has_point(p) else 82 if CANCEL.has_point(p) else 81 if BACK.has_point(p) else 80
	deselect = selected>=0 and selected==hit(v,g,p)
	if v.held==80 and selected<0: selected = hit(v,g,p)
	return true

func release(v,g,k: int,p: Vector2):
	var s = g.state
	if k==88:
		if can_hint(s) and HINT.has_point(p):
			selected = -1
			suggestion = [] if suggestion else W.balance_hint(W.tree(s))
		return
	if k in [86,87]:
		var pump := (k-86)*27
		var choice := slot(pump,p)
		if W.change(s,pump,choice):
			g.play_sound(g.LATCH,-8.,p.x,.86+.14*choice)
			g.save()
		return
	if k==84: return post.release(v,g,p)
	if k==85: return post.enter(g)
	if k==83:
		if detail:
			detail = []
		elif W.active(s):
			detail = s.fleet.wire.live.duplicate()
		elif W.tree(s):
			var n: int = W.tree(s).keys().back()
			detail = [W.tree(s)[n],n]
		else: return
		selected = -1
		g.north.view_rail(g,-10)
		return
	if k==81:
		selected = -1
		v.score.view(g)
		return
	if k==82:
		if W.queued(s) and CANCEL.has_point(p):
			s.fleet.wire.queue = []
			g.save()
		return
	var b := hit(v,g,p)
	var net := W.planned(s)
	if b<0 or selected<0:
		selected = -1
		return
	if b==selected and W.source(net,b)>=0:
		if deselect: selected = -1
		return
	if W.send(s,selected,b):
		suggestion = []
		var pump := W.source(net,selected)
		g.play_sound(SPOOL if W.queued(s) else g.SEAT,-11.,side(pump))
		g.save()
	elif s.Post.active(s): note = "Wait for the courier to return"
	elif W.queued(s): note = "One cable is already waiting"
	elif s.Duet.active(s) or s.Peal.active(s) or s.Chorus.active(s) or s.Honey.pending(s): note = "Finish the current performance or delivery first"
	elif W.source(net,selected)<0: note = "Start from a coloured tower"
	elif b in [0,27]: note = "The two winches are fixed"
	elif net.get(b,-1)==selected: note = "That wire is already fitted"
	elif s.Canopy.adjacent(selected,b): note = "A branch cannot drive itself"
	else: note = "Pick a neighbour in the same row or column"
	selected = -1

func side(pump: int) -> float:
	return 228. if pump==0 else 1052.

func tick(v,g):
	post.tick(v,g)
	if not v.inside or v.close!=-10:
		selected = -1
		heard = -1
		suggestion = []
		detail = []
		frame_span(v,g)
		return
	var s = g.state
	# Use the same arclength thresholds as the six physical lanterns.
	# Discard skipped contacts on re-entry and during offline catch-up.
	var active := W.active(s)
	if detail and active and detail!=s.fleet.wire.live:
		detail = s.fleet.wire.live.duplicate()
		g.north.view_rail(g,-10,true)
	frame_span(v,g)
	var dest: int = s.fleet.wire.live[1] if active else -1
	var source: int = s.fleet.wire.live[0] if active else -1
	var lamps := W.lanterns(12.*W.progress(s)) if active else 0
	var stalled: bool = active and s.speed==0. and s.Honey.forecast(s,s.Honey.gear(s)).z<=0.
	if dest!=heard or inlet!=source:
		if heard>=0 and W.tree(s).has(heard):
			g.play_sound(g.SEAT,-9.,outlet,1.)
			note = ""
		if active: outlet = side(s.fleet.wire.pump)
	elif active:
		if stalled and not stopped:
			g.play_sound(BRAKE,-10.,outlet)
		if lamps==paid+1 and g.race_sound.level:
			g.play_sound(CLIP,-11. if g.race_sound.level==1 else -6.,outlet,.94 if lamps%2 else 1.06)
	heard = dest
	inlet = source
	paid = lamps
	stopped = stalled

func selector(v,h,help: String) -> String:
	var g = h.game
	var s = g.state
	var pointer: Vector2 = g.north.pointer if v.held in [86,87] else h.mouse
	for i in 2:
		var pump := 27*i
		var tint: Color = TINT[i]
		var current := W.gear(s,pump)
		var hover := slot(pump,pointer)
		var live: bool = W.active(s) and s.fleet.wire.pump==pump
		var hub := point(v,g,pump)
		var a := stop(pump,0)
		var b := stop(pump,2)
		h.draw_line(hub.move_toward(a,39.),a,tint,2.,true)
		h.draw_line(a,b,h.INK,10.,true)
		h.draw_line(a,b,tint,2.,true)
		if live:
			# One complete hand revolution pays out the whole span.
			var ray := Vector2.UP.rotated(TAU*W.progress(s))
			h.draw_arc(hub,36.,-PI/2,TAU*W.progress(s)-PI/2,64,tint,3.,true)
			h.draw_circle(hub+ray*36.,5.,h.WHITE)
		for k in 3:
			var p := stop(pump,k)
			if live:
				var time := W.forecast(s,k).z
				var y := p.y+44. if i else p.y-44.
				h.panel(p.x-35,y-13,70,26,h.INK,h.EDGE,8)
				h.label(p.x-35,y+6,"Stall" if is_inf(time) else "%.1f s"%time,15,h.GOLD if is_inf(time) else h.WHITE,true,70)
			v.duet.dot(h,p,27.,h.WHITE if k==hover else tint)
			v.duet.dot(h,p,24.,tint if k==current else INK)
			h.label(p.x-25,p.y+6,"%d×"%W.RATIOS[k],17,INK if k==current else h.WHITE,true,50)
		if selected>=0 or hover<0 or (v.held in [86,87] and v.held!=86+i): continue
		var target := "%s %d×"%["East" if i else "West",W.RATIOS[hover]]
		if not live:
			help = target+"   •   Set the ratio for this winch’s next cable"
			continue
		var f := W.forecast(s,hover)
		var time := "Would stall" if is_inf(f.z) else "~%.1f s left"%f.z
		help = target+"   •   "+time+"   •   %.1f / %.1f N·m"%[f.x,f.y]
	return help

func overlay(v,h) -> Array:
	if post.opened: return post.overlay(v,h)
	var g = h.game
	var s = g.state
	var net := W.planned(s)
	var queue := W.queued(s)
	var title := "Skywire   •   %d / 26 cables   •   +%d trade"%[W.tree(s).size(),W.reward(s)]
	var help := "Drag a coloured tower to a neighbour   •   Numbers show lamp load"
	if W.active(s):
		var rpm: float = s.Honey.rpm(s)*s.Rime.ratio(s)/W.turns(s)
		help = "%d%%   •   %.2f N·m   •   "%[int(W.progress(s)*100),W.load_at(s)]+("≈ %d s left"%ceili(60.*(1.-W.progress(s))/rpm) if rpm>.001 else "Drive stopped")
		help += "   •   "+("Next cable queued" if queue else "Drag to queue one cable")
	elif net.size()==26: help = "Balanced   •   Star earned" if W.balanced(net) else "Move a branch to even the load"
	if not detail:
		h.panel(65,96,1150,596,Color("081b2cca"),Color("536579"),24)
		var guides := PackedVector2Array()
		for n in 28:
			for step in [1,7]:
				if not s.Canopy.adjacent(n,n+step): continue
				var a := point(v,g,n)
				var b := point(v,g,n+step)
				guides.append(a)
				guides.append(b)
				var dir := a.direction_to(b).orthogonal()
				for k in range(3,10):
					var mid := a.lerp(b,k/12.)
					var tick := dir*(5. if k==6 else 2.)
					guides.append(mid-tick)
					guides.append(mid+tick)
		h.draw_multiline(guides,Color("39526a"),1.5)
	if detail or W.active(s) or W.tree(s):
		h.panel(521,640,238,46,h.INK,h.GOLD,12)
		h.label(521,670,"Return to grid" if detail else "Inspect cable",17,h.GOLD,true,238)
	if detail:
		if not W.active(s): return [title,"Tap to return to the grid"]
		var pump: int = s.fleet.wire.pump
		var ratio: float = W.RATIOS[W.gear(s,pump)]
		var lamps := W.lanterns(12.*W.progress(s))
		title = "%s winch   •   %d×   •   %d / 6 lanterns"%["East" if pump else "West",ratio,lamps]
		return [title,help.get_slice("   •   Drag",0)]
	var hover := hit(v,g,g.north.pointer if v.held==80 else h.mouse)
	var affected := []
	var preview := not queue and selected>=0 and W.valid(net,selected,hover)
	var reroute := preview and net.has(hover)
	var pending: int = queue[1] if queue else hover if preview else -1
	if queue:
		h.draw_dashed_line(point(v,g,queue[0]),point(v,g,queue[1]),h.WHITE,3.,8.)
		net[queue[1]] = queue[0]
	elif preview:
		if reroute and W.source(net,selected)!=W.source(net,hover):
			for n in net:
				var parent: int = n
				while parent!=hover and net.has(parent): parent = net[parent]
				if parent==hover: affected.append(n)
		net[hover] = selected
		h.draw_dashed_line(point(v,g,selected),point(v,g,hover),h.WHITE,3.,8.)
	var paths := [PackedVector2Array(),PackedVector2Array()]
	var bulbs := [PackedVector2Array(),PackedVector2Array()]
	var lead := Vector2.ZERO
	for n in net:
		# Queuing a second inlet at the working roof must leave the
		# moving carriage on its actual span until the handoff.
		var working: bool = W.active(s) and s.fleet.wire.live[1]==n
		if n==pending and not working: continue
		var a := point(v,g,s.fleet.wire.live[0] if working else net[n])
		var b := point(v,g,n)
		var k: int = s.fleet.wire.pump/27 if working else W.source(net,n)/27
		var f := W.progress(s) if working else 1.
		paths[k].append(a)
		paths[k].append(a.lerp(b,f))
		for j in [3,5,7,9]:
			if j/12.>f: break
			bulbs[k].append(a.lerp(b,j/12.))
		if f<1.: lead = a.lerp(b,f)
		if f<.58: continue
		var dir := a.direction_to(b)
		for sign in [-1,1]:
			var p := a.lerp(b,.54)
			paths[k].append(p)
			paths[k].append(p-dir*10.+dir.orthogonal()*sign*7.)
	for k in 2:
		if paths[k]: h.draw_multiline(paths[k],TINT[k],3.)
	for k in 2:
		for light in bulbs[k]:
			v.duet.dot(h,light,5.,INK)
			v.duet.dot(h,light,3.,TINT[k])
	if lead!=Vector2.ZERO: v.duet.dot(h,lead,7.,h.WHITE)
	var loads := W.loads(net)
	if preview:
		var action := "Reroute" if reroute else "New roof   +14 trade"
		if affected: action = "Move %d roof%s"%[affected.size(),"" if affected.size()==1 else "s"]
		help = action+"   •   West %d   /   East %d"%loads
	elif queue: help = help.replace("Next cable queued","Loads include queue")
	if W.active(s) and W.tree(s).size()>=6 and not preview:
		var side := "East" if s.fleet.wire.pump else "West"
		var drive: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
		help = "%s %d%%   •   %.1f / %.1f N·m   •   %s"%[side,100*W.progress(s),drive.x,drive.y,"Tap a ratio to shift" if queue else "Drag to queue"]
		if drive.z<=0.: help = side+" stalled   •   Shift to 1× or engage reduction"
	for k in 2:
		var x := 238+536*k
		h.panel(x,105,268,45,h.INK,TINT[k],12)
		h.label(x,134,("West" if k==0 else "East")+"   •   %d / 28 load"%loads[k],18,TINT[k],true,268)
	h.panel(525,105,230,45,h.INK,h.GOLD,12)
	h.label(525,134,"Star earned" if s.fleet.has("wire") and s.fleet.wire.star else "28 each   +180 trade",17,h.GOLD,true,230)
	for n in 28:
		var p := point(v,g,n)
		var pump := W.source(net,n)
		var tint: Color = TINT[pump/27] if pump>=0 else h.FAINT
		var r := 29. if n in [0,27] else 21.
		v.duet.dot(h,p,r+1.5,tint)
		v.duet.dot(h,p,r-1.5,INK)
		if selected>=0 and not queue and W.valid(net,selected,n) and not preview:
			h.draw_circle(p,r+7.,h.GOLD,false,2.,true)
		if n in affected: h.draw_circle(p,r+10.,TINT[pump/27],false,3.,true)
		if n==selected or n==hover: h.draw_circle(p,r+6.,h.WHITE,false,2.,true)

	for n in 28:
		var p := point(v,g,n)
		var pump := W.source(net,n)
		var tint: Color = TINT[pump/27] if pump>=0 else h.FAINT
		h.label(p.x-36,p.y+7,("W" if n==0 else "E" if n==27 else "")+str(W.weight(n)),20,tint,true,72)
	if not net and selected<0:
		for pump in [0,27]:
			h.draw_circle(point(v,g,pump),34.,h.WHITE,false,2.,true)
		help = "Drag W or E to a neighbour   •   +14 trade per roof"
	elif not W.active(s) and not preview and net.size()<6:
		help = "Numbers show load   •   Winch gears at 6 roofs"
	if W.tree(s).size()>=6: help = selector(v,h,help)
	if can_hint(s):
		h.panel(280,640,218,46,h.INK,h.GOLD,12)
		h.label(280,670,"Hide hint" if suggestion else "Balance hint",17,h.GOLD,true,218)
		if not preview and selected<0:
			help = "Night Post open   •   Balance optional"
			if suggestion:
				var a := point(v,g,suggestion[0])
				var b := point(v,g,suggestion[1])
				g.north.arrow(h,a.move_toward(b,36.),b.move_toward(a,30.),h.WHITE)
				help = "Follow the arrow to move the whole branch"
	h.panel(88,640,168,46,h.INK,h.EDGE,12)
	h.label(88,670,"Choir   [V]",17,h.WHITE,true,168)
	if s_ready(s):
		h.panel(964,640,227,46,h.INK,h.MINT,12)
		h.label(964,670,"Sky Bells   •   %d / 78"%s.Post.Music.count(s) if s.Post.Music.ready(s) and (not s.Post.active(s) or s.Post.Music.playing(s)) else "Night Post   •   %d / 78"%s.Post.count(s),17,h.MINT,true,227)
	if queue:
		h.panel(994,640,196,46,h.INK,h.EDGE,12)
		h.label(994,670,"Cancel queue",17,h.WHITE,true,196)
	return [title,note if note else help]
