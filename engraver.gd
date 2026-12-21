extends RefCounted
const E = preload("res://engraving.gd")
const M = preload("res://metalwork.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const GOLD := Color("f9be60")
const BLUE := Color("122948")
const MINT := Color("58fbe6")
const INK := [Color("52fff2"),Color("ffad51"),Color("ff74ae")]
const SAMPLES := 256
const LINK := Rect2(1016,537,173,50)
const ROAD := Rect2(940,563,298,63)
var exhibit := -1
var curves := {}
var small := {}
var root: Node3D
var beds := []
var lines := []
var inside := false
var wide := false
var focus := 0
var held := -1
var notice := ""
var traced := 0
var cut := -1
var previous := Vector2.ZERO

func axis(map,i: int) -> Vector3:
	var a: Vector3 = map.choir.axis(map,4)
	return a+Z*signf(a.z-map.choir.axis(map,3).z)*13.6+X*13.6*i

func build(map,i: int):
	var c = map.city
	var p := axis(map,i)
	var bed = c.group(root,p)
	var frame = c.group(bed,Vector3.ZERO)
	var step: Vector3 = (p-(axis(map,i-1) if i else map.choir.axis(map,4)))/4.
	var drive := []
	for j in 4:
		var pos := step*(j-3)
		drive.append(map.wheel(root,p+pos+U*5.,34,c.COPPER if j%2==0 else c.BRASS))
		map.choir.post(c,frame,pos,5.55 if j==3 else 5.15)
		var rail = c.box(frame,pos-step*.5+U*2.86,Vector3(.78,.32,3.42),BLUE)
		rail.rotation.y = atan2(step.x,step.z)
	var trim := M.new(true)
	# Leave an open annulus over the transfer wheels.
	trim.ring(.28,3.70,5.32,.15,BLUE,96)
	trim.ring(4.45,5.13,5.32,.15,BLUE,96)
	trim.ring(3.65,3.72,5.40,.041,GOLD,96)
	trim.ring(4.44,4.51,5.40,.041,GOLD,96)
	for slot in 32:
		trim.bar((slot+.5)*TAU/32,3.67,4.48,.105,5.33,.13,GOLD,.23)
	for j in 12:
		trim.bar(j*TAU/12,4.57,4.83,.085,5.42,.045,MINT if j%3==0 else GOLD)
	for r in [4.88,5.16]: trim.ring(r,r+.06,5.58,.52,GOLD,96)
	trim.ring(4.94,5.16,5.75,.26,Color("156367"),96)
	for k in 60:
		trim.bar(TAU*k/60.,4.91,5.20,.054 if k%5 else .13,5.89,.052,GOLD)
	trim.disk(.19,5.91,1.13,GOLD,24,true)
	trim.attach(bed,c.metal)
	for j in 8:
		var foot := Z.rotated(U,(j+.5)*PI/4)*4.62
		c.drum(frame,foot+U*3.87,.18,2.71,BLUE)
		for y in [2.6,4.92]: c.drum(frame,foot+U*y,.26,.16,GOLD)
		var bar = c.box(frame,foot*.5+U*2.50,Vector3(.25,.27,4.68),GOLD)
		bar.rotation.y = (j+.5)*PI/4
	map.Batch.bake_upright(frame,c.metal)
	var arm = c.group(bed,U*5.65)
	c.drum(arm,Vector3.ZERO,.41,.44,GOLD)
	c.box(arm,Z*1.61,Vector3(.37,.17,3.49),GOLD)
	c.box(arm,Z*1.68+U*.092,Vector3(.18,.026,3.18),BLUE)
	c.box(arm,-Z*1.68,Vector3(.24,.18,3.1),GOLD)
	var weight = c.group(arm,-Z*1.91)
	c.drum(weight,Vector3.ZERO,.35,.28,BLUE)
	c.drum(weight,U*.156,.37,.056,GOLD)
	c.drum(weight,U*.204,.219,.048,MINT)
	var sun = map.wheel(bed,U*6.15,E.SUN[i],c.BRASS)
	var planets := []
	for k in range(i*3,i*3+3):
		var wheel = map.wheel(bed,U*6.15,E.TEETH[k],c.COPPER)
		c.drum(wheel,-U*.29,.15,.48,GOLD)
		c.drum(wheel,U*.175,.25,.16,BLUE)
		var base := offset(k,0)
		var end := offset(k,1)
		c.box(wheel,(base+end)*.5+U*.15,Vector3(.15,.075,end.z-base.z),GOLD)
		for j in 2: c.drum(wheel,offset(k,j)+U*.196,.13,.18,INK[j])
		planets.append(wheel)
	var pen = c.group(bed,Vector3.ZERO)
	c.drum(pen,-U*.23,.089,.46,GOLD)
	c.drum(pen,-U*.035,.123,.085,MINT)
	var stops := []
	for h in 3:
		var post = c.group(bed,Vector3.ZERO)
		c.drum(post,U*.13,.17,.26,GOLD)
		c.drum(post,U*.28,.20,.06,MINT)
		stops.append(post)
	beds.append({"drive":drive,"stops":stops,"sun":sun,"arm":arm,"weight":weight,"planets":planets,"pen":pen,"bed":bed})

func offset(k: int,bore: int) -> Vector3:
	return Z*(E.TEETH[k]*.05*(.78 if bore else -.48))

func orbit(k: int,a: float) -> Vector3:
	return Z.rotated(U,a)*(.05*(E.SUN[k/3]+E.TEETH[k]))

func spin(k: int,a: float) -> float:
	return a+PI+(a*E.SUN[k/3]-PI)/E.TEETH[k]

func tip(k: int,bore: int,a: float) -> Vector3:
	return orbit(k,a)+offset(k,bore).rotated(U,spin(k,a))

# Bake each path once. Reveal only as much as the shaft has cut.
func trace(n: int,bore: int):
	var k := E.index(n)
	var line := MultiMeshInstance3D.new()
	beds[n/3].bed.add_child(line)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = INK[n%3]
	line.material_override = mat
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.mesh = BoxMesh.new()
	mesh.instance_count = E.turns(k)*SAMPLES
	line.multimesh = mesh
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	line.position.y = 6.86+.029*(n%3)
	var a := tip(k,bore,0.)
	for j in mesh.instance_count:
		var b := tip(k,bore,(j+1)*TAU/SAMPLES)
		var d := b-a
		var basis := Basis(U,atan2(d.x,d.z))*Basis.from_scale(Vector3(.045,.018,d.length()+.012))
		mesh.set_instance_transform(j,Transform3D(basis,(a+b)*.5))
		a = b
	lines.append(mesh)

func sync(map,s):
	if not E.open(s):
		if root:
			root.queue_free()
			root = null
			beds.clear()
			lines.clear()
		return
	if not root: root = map.city.group(map.choir.root,Vector3.ZERO)
	var n := E.count(s)
	var row := E.station(s)
	var job := E.job(s)
	while beds.size()<=row: build(map,beds.size())
	while lines.size()<n: trace(lines.size(),E.cuts(s)[lines.size()])
	if n: lines[n-1].visible_instance_count = -1
	var a := E.angle(s)
	if E.active(s):
		if lines.size()==n: trace(n,job.bore)
		lines[n].visible_instance_count = floori(a*SAMPLES/TAU)
	var last = map.choir.drums.back().train.back()
	var phase: float = map.choir.drums.back().phase
	for i in beds.size():
		var d: Dictionary = beds[i]
		for wheel in d.drive:
			var v: Vector3 = wheel.position-last.position
			phase = map.city.mesh_phase(atan2(v.x,v.z),phase,34,34)
			wheel.rotation.y = fmod(phase,TAU)
			last = wheel
		d.phase = phase
		var done := n>=3*(i+1)
		var k := E.index(3*i+2) if done else int(job.get("tooth",-1))
		var angle := 0. if done else a
		d.arm.rotation.y = fmod(angle,TAU)
		var trim: float = 0.
		if not done and E.active(s) and job.adjustments:
			trim = (job.adjustments-1+smoothstep(0.,.26,a-job.trim_start))/E.turns(k)
		for h in 3:
			var pin = d.stops[h]
			pin.visible = not done and h<E.pending(s)
			if pin.visible: pin.position = stop_position(n,job.adjustments+h)
		d.weight.position.z = -2.28-.75*trim
		for j in 3: d.planets[j].visible = i*3+j==k
		d.pen.visible = not done and E.active(s)
		if k>=0:
			d.planets[k%3].position = orbit(k,angle)+U*6.15
			d.planets[k%3].rotation.y = fmod(spin(k,angle),TAU)
			if d.pen.visible: d.pen.position = tip(k,job.bore,angle)+U*(6.86+.029*(n%3))

func point(g,p: Vector3) -> Vector2:
	return g.screen_point(beds[focus].bed.to_global(p))

func hub(g) -> Vector2:
	return point(g,U*6.42)

func bearing(g,k: int) -> Vector2:
	return point(g,U*6.15+orbit(k,0.))

func socket(g,k: int,b: int) -> Vector2:
	return point(g,U*6.48+tip(k,b,0.))

func stop_position(n: int,index: int) -> Vector3:
	var a := TAU*(n+index*5)/12.
	return U*5.91+Z.rotated(U,a)*5.05

func trim_point(g,index := 0) -> Vector2:
	var s = g.state
	return point(g,stop_position(E.count(s),E.job(s).adjustments+index))

func trace_stops(g,p: Vector2):
	var s = g.state
	if cut!=E.count(s) or not E.active(s):
		held = -1
		return
	if traced<E.capacity(s):
		var pin := trim_point(g,traced)
		if Geometry2D.get_closest_point_to_segment(pin,previous,p).distance_to(pin)<38:
			traced += 1
			g.play_sound(g.SEAT,-15.)
	previous = p

func marks(h):
	var g = h.game
	var s = g.state
	var origin := hub(g)
	h.ring(origin,32,h.GOLD)
	var selected := traced if held==24 else 0
	for i in E.capacity(s):
		var p := trim_point(g,i)
		var on := i<selected
		var next := i==selected
		var tint: Color = h.GOLD if on else (h.MINT if next else h.FAINT)
		var r := 21 if next else 17
		h.draw_circle(p,r,h.INK)
		h.ring(p,r,tint)
		h.label(p.x-r,p.y+6,str(i+1),17,tint,true,r*2)
		if on:
			var v := origin.direction_to(p)
			h.draw_line(origin+v*(34 if i==0 else 20),p-v*20,h.INK,6,true)
			h.draw_dashed_line(origin+v*(34 if i==0 else 20),p-v*20,h.GOLD,2,9,true,true)
		if next:
			var dir := origin.direction_to(p)
			var head := p-dir*29.
			var wing := dir.orthogonal()*8
			var tail := head-dir*13
			var tri := PackedVector2Array([head,tail+wing,tail-wing])
			h.draw_colored_polygon(tri,h.MINT)
			h.draw_polyline(PackedVector2Array([head,tail+wing,tail-wing,head]),h.INK,2,true)
		origin = p

func tray(k: int) -> Rect2:
	return Rect2(1010,211+119*(k%3),230,96)

# Both the preview and the collection use the same orbit, socket
# offset and sampling interval as the actual cut.
func path(k: int,bore: int) -> PackedVector2Array:
	var key := k*2+bore
	if not curves.has(key):
		var data := PackedVector2Array()
		for j in E.turns(k)*SAMPLES+1:
			var pos := tip(k,bore,j*TAU/SAMPLES)
			data.append(Vector2(pos.x,pos.z))
		curves[key] = data
	return curves[key]

func preview(h,k: int,bore: int):
	var g = h.game
	var centre := U*(6.86+.029*(E.count(g.state)%3))
	var p := point(g,centre)
	var lens := Transform2D(point(g,centre+X)-p,point(g,centre+Z)-p,p)
	var points := lens*path(k,bore)
	h.draw_polyline(points,Color("091725ac"),4.,true)
	h.draw_polyline(points,INK[E.count(g.state)%3],1.8,true)

func plate(i: int) -> Rect2:
	return Rect2(37,291+70*i,218,58)

func option(bore: int) -> Rect2:
	return Rect2(997,197+148*bore,251,124)

# On small planets the two hit circles can touch. Preview and commit
# the same nearest socket, including after a zoom.
func stylus(g,k: int,p: Vector2) -> int:
	var selected := -1
	var distance := 27.
	for b in 2:
		if option(b).has_point(p): return b
		var d := socket(g,k,b).distance_to(p)
		if d<distance:
			selected = b
			distance = d
	return selected

func stroke(i: int) -> Rect2:
	return Rect2(942,287+48*i,282,41)

# The small medallions need far fewer segments than the full plate.
func miniature(n: int,bore: int) -> PackedVector2Array:
	var key := n*2+bore
	if not small.has(key):
		var data := PackedVector2Array()
		var full := path(E.index(n),bore)
		var centre := Vector2(68,plate(n/3).get_center().y)
		for j in range(0,full.size(),8): data.append(centre+full[j]*5.)
		small[key] = data
	return small[key]

func collection(h,s):
	var cuts := E.cuts(s)
	var total := cuts.size()/3
	if not total: return
	for i in total:
		var box := plate(i)
		var y := box.position.y
		var color: Color = h.GOLD if exhibit==i or box.has_point(h.mouse) else h.MINT
		h.panel(37,y,218,58,h.INK,color,12)
		h.label(88,y+35,"Plate %d   %s"%[i+1,"Close" if exhibit==i else "Inspect"],17,color,true,158)
		for j in 3:
			var n := 3*i+j
			h.draw_polyline(miniature(n,cuts[n]),INK[j],1.,true)
	if exhibit<0 or exhibit>=total: return
	var centre := Vector2(624,391)
	h.draw_circle(centre,270,Color("071827"))
	h.draw_arc(centre,267,0.,TAU,192,h.GOLD,3.,true)
	h.draw_arc(centre,247,0.,TAU,192,h.MINT,1.,true)
	for j in 60:
		var ray := Vector2.RIGHT.rotated(TAU*j/60.)
		h.draw_line(centre+ray*251,centre+ray*(264 if j%5==0 else 257),h.GOLD,2.,true)
	h.panel(925,182,316,334,h.INK,h.EDGE,16)
	h.label(925,228,"Plate %d"%(exhibit+1),25,h.GOLD,true,316)
	h.label(925,262,"Causeway lane %d"%(exhibit+1),18,h.WHITE,false,316)
	var value := 0
	for j in 3:
		var n := 3*exhibit+j
		var k := E.index(n)
		var bore: int = cuts[n]
		var picked := held==40+j
		if held<40 or picked:
			var scale := Transform2D(Vector2(54,0),Vector2(0,54),centre)
			var line := scale*path(k,bore)
			h.draw_polyline(line,Color(INK[j],.085),6.,true)
			h.draw_polyline(line,INK[j],2.3 if bore else 1.5,true)
		var box := stroke(j)
		h.panel(box.position.x,box.position.y,box.size.x,box.size.y,h.PANEL,INK[j] if picked or box.has_point(h.mouse) else h.EDGE,10)
		h.label(925,314+48*j,"%s   •   %s"%["Bold" if bore else "Fine",E.pattern(k)],17,INK[j],false,316)
		value += 4+3*bore
	h.label(925,473,"+%d trade"%value,21,h.GOLD,true,316)

func press(g,p: Vector2) -> bool:
	if not inside:
		if g.north.choir.inside and not g.north.choir.wide and E.open(g.state) and not g.state.Peal.active(g.state) and LINK.has_point(p):
			held = 25
			return true
		return false
	if wide: return true
	held = -1
	notice = ""
	var s = g.state
	if not E.active(s):
		if E.count(s)==E.SIZE and ROAD.has_point(p):
			held = 26
			return true
		for i in range(E.count(s)/3):
			if plate(i).has_point(p):
				held = 30+i
				return true
		if exhibit>=0:
			held = 27
			for i in 3:
				if stroke(i).has_point(p): held = 40+i
			return true
	if E.capacity(s) and s.Honey.rpm(s)>.01:
		if hub(g).distance_to(p)<51:
			held = 24
			traced = 0
			cut = E.count(s)
			previous = p
	elif E.active(s) or E.count(s)==E.SIZE or s.Peal.active(s): return true
	elif E.job(s):
		if hub(g).distance_to(p)<51: held = 23
	else:
		for k in range(focus*3,focus*3+3):
			if tray(k).has_point(p): held = k
	return true

func release(g,p: Vector2):
	var action := held
	held = -1
	var s = g.state
	if action>=25:
		if action==25 and LINK.has_point(p): g.north.view_engraver(g)
		elif action==26 and ROAD.has_point(p): g.north.view_road(g)
		elif action==27: exhibit = -1
		elif action in range(30,35) and plate(action-30).has_point(p): exhibit = -1 if exhibit==action-30 else action-30
		return
	var ok := false
	if action==24:
		trace_stops(g,p)
		if cut==E.count(s) and traced and E.active(s) and trim_point(g,traced-1).distance_to(p)<45:
			ok = E.set_stops(s,traced)
	elif action==23 and E.job(s):
		var b := stylus(g,E.job(s).tooth,p)
		if b>=0:
			ok = E.start(s,b)
			if not ok and s.Honey.pending(s): notice = "Finish the Apiary queue before cutting"
	elif action in range(E.SIZE) and bearing(g,action).distance_to(p)<56:
		ok = E.mount(s,action)
		if not ok: notice = "Need 54M brass" if s.brass<E.PRICE else "Try another tooth count"
	if ok:
		g.play_sound(g.SEAT,-10.)
		g.save()

func overlay(h) -> Array:
	var g = h.game
	var s = g.state
	var n := E.count(s)
	var j := E.job(s)
	var k := E.index(n)
	var title := "Celestial engraver   •   Plate %d / 5"%[focus+1]
	if wide: return [title,"V to return to the carrier"]
	var help := "Drag a gear onto the carrier   •   V to follow the drive"
	if exhibit>=0: h.draw_rect(Rect2(0,99,1280,602),Color("051624f3"))
	h.panel(37,139,218,126,h.INK,h.EDGE,14)
	var heading := "Collection" if exhibit>=0 else "Plate %d   ·   %dT"%[focus+1,E.SUN[focus]]
	h.label(37,177,heading,24,h.GOLD,true,218)
	h.label(37,210,"%d / 15 cuts"%n,19,h.WHITE,false,218)
	h.label(37,242,"+%d trade"%E.reward(s),16,h.MINT,false,218)
	if n==E.SIZE:
		h.panel(940,563,298,63,h.INK,h.GOLD,14)
		h.label(940,603,"North Causeway   [7]   →",19,h.GOLD,true,298)
	if not E.active(s):
		collection(h,s)
		if exhibit>=0: return ["Plate collection   •   %d / 5"%(n/3),"Hold a stroke to isolate it   •   Tap the design to return"]
	if n==E.SIZE: return ["Five plates engraved   •   +%d trade"%E.reward(s),"Inspect a plate or open the Causeway   •   One plate drives each lane"]
	if s.Peal.active(s): return [title,"Waiting for the bells to finish"]
	if E.active(s):
		var revolutions := E.angle(s)/TAU
		var rpm: float = s.Honey.rpm(s)*s.Rime.ratio(s)
		h.panel(992,161,258,143,h.INK,h.EDGE,14)
		h.label(992,200,"%.2f / %d %s"%[revolutions,E.turns(k),"turn" if E.turns(k)==1 else "turns"],21,h.GOLD,true,258)
		h.label(992,237,"Carrier   %.1f rpm"%rpm,18,h.WHITE,false,258)
		h.label(992,273,"Planet   %.1f rpm"%(rpm*(1.+float(E.SUN[k/3])/E.TEETH[k])),18,h.MINT,false,258)
		title = "%s   •   +%d trade   •   %.1f N·m at the feed"%["Bold" if j.bore else "Fine",4+3*j.bore,j.load]
		var eta: float = maxf(0.,j.balanced+E.TRIGGER-revolutions)
		help = "Balanced   •   Finishing the cut"
		if rpm<=.01:
			help = "Drive stopped   •   Use Reduction or enable the governor"
		elif E.pending(s):
			var pin := trim_point(g)
			h.ring(pin,20,h.FAINT)
			var progress := clampf(1.-eta,0.,1.)
			if progress>.001: h.draw_arc(pin,20,-PI/2,-PI/2+TAU*progress,56,h.MINT,5,true)
			help = "%d armed   •   Next stop in %.2f turns   •   Load falls 15%%"%[E.pending(s),eta]
		elif E.capacity(s):
			marks(h)
			help = "Drag the centre to 1   •   Set a stop to ease load by 15%"
			if E.capacity(s)>1: help = "Drag from the centre through the numbers   •   Each stop eases load by 15%"
			if held==24 and traced: help = "Release on 1 to arm one stop" if traced==1 else "Release on %d to arm %d stops"%[traced,traced]
	elif j:
		var aim: Vector2 = g.north.pointer if held==23 else h.mouse
		var selected := stylus(g,k,aim)
		if selected>=0: preview(h,k,selected)
		h.ring(hub(g),32,h.GOLD)
		for b in 2:
			var p := socket(g,k,b)
			h.ring(p,19,h.MINT if b==0 else h.GOLD)
			var tint: Color = h.GOLD if b else h.MINT
			var quote := E.quote(s,b)
			var rpm: float = quote.z*s.Rime.ratio(s)
			var y := option(b).position.y
			h.panel(997,y,251,124,h.INK,tint if b==selected else h.EDGE,12)
			h.label(997,y+35,"Bold   +7 trade" if b else "Fine   +4 trade",19,tint,true,251)
			h.label(997,y+69,"%.1f / %.1f N·m"%[quote.x,quote.y],17,h.WHITE,false,251)
			h.label(997,y+101,"~%.0f s before stops"%(60.*E.turns(k)/rpm) if rpm>0. else "Would stall",16,h.FAINT,false,251)
		help = "Drag the centre to a coloured ring to preview the cut"
		if held==23 and selected>=0: help = "Release to cut   •   Pull away to cancel"
		if notice: help = notice
	else:
		title = "Engrave "+E.pattern(k)+"   •   54M brass"
		h.ring(bearing(g,held if held in range(E.SIZE) else k),39,h.GOLD)
		for t in range(focus*3,focus*3+3):
			var r := tray(t)
			var y := r.position.y
			h.panel(1010,y,230,96,h.INK,h.GOLD if held==t else h.EDGE,14)
			h.cog(Vector2(1051,y+48),E.TEETH[t]*.96,h.GOLD)
			h.label(1090,y+39,"%d teeth"%E.TEETH[t],21,h.WHITE,true)
			h.label(1090,y+70,E.pattern(t),16,h.MINT)
		if notice: help = notice
	if held>=0 and held<=24:
		var start: Vector2 = hub(g) if held>=23 else tray(held).get_center()
		if held==24 and traced:
			if cut!=n or not E.active(s): return [title,help]
			start = trim_point(g,traced-1)
		if start.distance_to(g.north.pointer)>5: g.north.arrow(h,start,g.north.pointer)
	return [title,help]
