extends RefCounted
const H = preload("res://high_line.gd")
const M = preload("res://metalwork.gd")
var aurora = preload("res://aurora_view.gd").new()
var stars = preload("res://starfall_view.gd").new()
const ENTRY := Rect2(89,238,190,47)
const BACK := Rect2(62,118,170,46)
const PREV := Rect2(960,118,64,46)
const NEXT := Rect2(1154,118,64,46)
const MISSING := Rect2(56,362,174,45)
const CLUTCH := Rect2(911,575,296,69)
const PITCH := 3.4
const STEP := .62
const LIFT := 8.2
const U := Vector3.UP
const X := Vector3.RIGHT
const GOLD := Color("ffc468")
const NAVY := Color("102a41")
const JADE := Color("127077")
const PALE := Color("ffe4a2")
const NAMES := ["Reduce","Direct","Boost"]
var held := -1
var owner := -1
var notice := ""
var root: Node3D
var groups := {}
var seen := -1
var earned := false
var moving := []
var shutters := PackedFloat64Array()
var drivers := PackedFloat64Array([0.,0.,0.,0.,0.,0.])
var cache := []
var origin := Vector3.ZERO

func reset():
	aurora.day.reset()
	aurora.markers = true
	aurora.held = -1
	aurora.seen = -1
	aurora.note = ""
	stars.held = -1
	stars.seen = false
	if is_instance_valid(root): root.queue_free()
	root = null
	cache.clear()
	groups.clear()
	moving.clear()
	held = -1
	seen = -1

func shift(m,first: int,offset: Vector3):
	for j in range(first,m.vertices.size()): m.vertices[j] += offset

func bed() -> Mesh:
	var m := M.new()
	# A split deck leaves the bearings open all the way down the centre.
	for side in [-1,1]:
		var first := m.vertices.size()
		m.bar(PI/2,0,20.4,2.02,-.61,.28,NAVY)
		m.bar(PI/2,0,20.4,.14,-.38,.18,GOLD)
		shift(m,first,Vector3(0,0,side*1.55))
		first = m.vertices.size()
		m.bar(PI/2,0,20.4,.23,-.41,.40,JADE)
		m.bar(PI/2,0,20.4,.075,-.18,.06,PALE)
		for j in 96: m.bar(PI/2,(j+.4)*.2125,(j+.6)*.2125,.21,-.20,.02,GOLD)
		shift(m,first,Vector3(0,0,side*2.53))
	for j in 6:
		var first := m.vertices.size()
		m.bar(0,-2.4,2.4,.16,-.81,.12,GOLD)
		m.bar(0,-.54,.54,2.2,-.61,.28,NAVY)
		shift(m,first,X*(j+.5)*PITCH)
	for j in range(1,6):
		var first := m.vertices.size()
		m.ring(.14,.64,-.45,.14,GOLD,24)
		m.ring(.14,.49,-.315,.13,JADE,24)
		var height := j*STEP+.50
		m.disk(.127,-.38+height*.5,height,NAVY,16,false)
		m.disk(.127,j*STEP+.15,.06,PALE,16,false)
		shift(m,first,X*j*PITCH)
	return m.bake()

func casting(c,key: int) -> Mesh:
	if key==6: return bed()
	if key==stars.ELBOW: return stars.mesh(self,key)
	if key>=15: return aurora.mesh(self,key)
	if key>=11: return stars.mesh(self,key)
	if key>=9:
		var m := M.new()
		for j in 6:
			var first := m.vertices.size()
			m.disk(.42,.04,.16,GOLD,12,false)
			m.disk(.33,.14,.05,JADE if key==9 else Color("cb4929"),12,false)
			m.disk(.14,.18,.04,PALE,6,false)
			shift(m,first,X*(j+.5)*PITCH)
		return m.bake()
	if key==7:
		var m := M.new()
		m.disk(.127,.5,1.,NAVY,16,false)
		return m.bake()
	if key==8:
		var m := M.new()
		m.ring(.14,.62,-.46,.18,GOLD,32)
		m.ring(.14,.46,-.29,.16,JADE,32)
		return m.bake()
	var teeth: int = H.TEETH[key%3]
	return c.castings(teeth*.05,teeth,.15,c.BRASS if key<3 else c.COPPER,true,true,.13)[1]

func add(c,key: int,pose: Transform3D) -> int:
	if not groups.has(key):
		var batch := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = casting(c,key)
		mm.instance_count = H.SIZE*6 if key<6 or key>=11 else 33
		mm.visible_instance_count = 0
		batch.multimesh = mm
		batch.material_override = stars.glow() if key>=13 else c.metal
		if key==aurora.SHADE:
			var shade: StandardMaterial3D = stars.glow().duplicate()
			shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			shade.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			batch.material_override = shade
		if key>=13: batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(batch)
		groups[key] = mm
	var multi: MultiMesh = groups[key]
	var idx := multi.visible_instance_count
	multi.set_instance_transform(idx,pose)
	multi.visible_instance_count = idx+1
	return idx

func sync(w,parent,map,s,show: bool):
	if not s.fleet.beacons.has("high"): return
	var h: Dictionary = s.fleet.beacons.high
	if not is_instance_valid(root):
		root = map.city.group(parent,Vector3.ZERO)
		cache.clear()
		groups.clear()
	root.visible = show or not w.chimes.inside
	if not root.is_visible_in_tree(): return
	var at: int = h.at if show or H.active(s) else -1
	var sky := H.Stars.inside(s)
	var relay := H.Stars.Aurora.inside(s)
	var sending := relay and H.active(s)
	var network := relay or (at<0 and H.Stars.Aurora.count(s)>0)
	var draft: Array = h.drafts[at] if at>=0 and not sky else []
	var stamp := [at,draft,H.offsets(h,at),H.count(s),H.certificates(h),sky,H.Stars.count(s),relay,sending,H.Stars.Aurora.Day.count(s),H.Stars.Aurora.Day.inside(s),H.Stars.Aurora.count(s),s.fleet.beacons.get("aurora",{}).get("extras",{}).size()]
	# Successive Jubilee routes hand off without an idle frame.
	if relay and H.Stars.Aurora.Day.playing(s):
		stamp.append(s.fleet.beacons.aurora.day.at)
	if cache!=stamp:
		cache = stamp.duplicate(true)
		moving.clear()
		for group in groups.values(): group.visible_instance_count = 0
		var shafts := {}
		aurora.pads.resize(H.SIZE)
		shutters.resize(H.SIZE)
		for index in maxi(at+1,H.count(s)):
			var parts: Array = draft if index==at and not sky else h.built[index].parts
			var mount: Array = H.offsets(h,index) if index==at and not sky else h.built[index].get("mount",H.ZERO)
			var i: int = H.SPANS[index]
			var start: Vector3 = w.towers[i].rod.position+U*LIFT
			if index==at: origin = start
			aurora.pads[index] = start+aurora.OFFSET
			if sky or at<0: stars.build(self,map.city,s,index,start,at<0 or relay)
			add(map.city,6,Transform3D(Basis.IDENTITY,start))
			if index<h.built.size():
				for mode in [1,2]:
					if h.built[index].has(mode):
						add(map.city,8+mode,Transform3D(Basis.IDENTITY,start+Vector3.BACK*(2.53 if mode==1 else -2.53)))
			for side in 2:
				var top: float = LIFT+5*STEP*side+.17
				shafts[i+side] = maxf(top,shafts.get(i+side,0.))
			var chain := []
			for j in 6:
				var k: int = parts[j]
				if k<0:
					chain.append([])
					continue
				var p := start+X*j*PITCH+U*j*STEP
				var a := add(map.city,k,Transform3D(Basis.IDENTITY,p))
				var b := add(map.city,5-k,Transform3D(Basis.IDENTITY,p+X*PITCH))
				chain.append([k,a,b,p,mount[j]])
			moving.append([s.Beacons.ratio(s,i),chain])
		if network: aurora.build(self,map.city,s,sending)
		for i in shafts:
			var pos: Vector3 = w.towers[i].rod.position
			var bottom: float = 4.40+s.Beacons.LEAD*s.Beacons.turns(s,i)
			add(map.city,7,Transform3D(Basis.IDENTITY.scaled(Vector3(1,shafts[i]-bottom,1)),pos+U*bottom))
			add(map.city,8,Transform3D(Basis.IDENTITY,pos+U*LIFT))
	# Keep the phase unwrapped until each ratio is applied. A gap leaves
	# the remaining teeth aligned but isolated from the live spindle.
	if sky: stars.pose(self,s)
	var travel: float = s.Honey.travel(s)
	for index in moving.size():
		var link: Array = moving[index]
		var phase: float = -travel*link[0]
		for j in link[1].size():
			var pair: Array = link[1][j]
			if pair.is_empty():
				phase = 0.
				continue
			var k: int = pair[0]
			var p: Vector3 = pair[3]
			phase += pair[4]
			if network and j==3: shutters[index] = phase
			if index==at: drivers[j] = phase
			groups[k].set_instance_transform(pair[1],Transform3D(Basis(U,fmod(phase,TAU)),p))
			phase = H.output(phase,k)
			groups[5-k].set_instance_transform(pair[2],Transform3D(Basis(U,fmod(phase,TAU)),p+X*PITCH))

	if network: aurora.pose(self,s,sending)

func tray(k: int) -> Rect2:
	return Rect2(73+194*k,575,183,69)

func seat(g,k: int) -> Vector2:
	return g.screen_point(root.to_global(origin+X*(k+.5)*PITCH+U*k*STEP))

func slot(g,p: Vector2) -> int:
	if not is_instance_valid(root): return -1
	for k in 6:
		if seat(g,k).distance_to(p)<52: return k
	return -1

func visit(g,index: int):
	if not H.Stars.inside(g.state) and not H.active(g.state) and not H.enter(g.state,index): return
	notice = ""
	seen = -1
	g.north.view_rail(g,-13)
	g.save()

func tab(mode: int) -> Rect2:
	return Rect2(56,200+mode*54,174,45)

func press(g,p: Vector2):
	if H.Stars.Aurora.inside(g.state): return aurora.press(self,g,p)
	if H.Stars.inside(g.state): return stars.press(self,g,p)
	held = -1
	if H.active(g.state): return
	owner = g.state.fleet.beacons.high.at
	notice = ""
	for k in 3:
		if tray(k).has_point(p): held = k
		if H.count(g.state)==H.SIZE and tab(k).has_point(p): held = 14+k
	for k in 4:
		if [BACK,PREV,NEXT,CLUTCH][k].has_point(p): held = 10+k
	if H.count(g.state)==H.SIZE and stars.ENTRY.has_point(p): held = 18
	if MISSING.has_point(p) and H.next_missing(g.state.fleet.beacons.high)>=0: held = 17
	var j := slot(g,p)
	if j>=0: held = 20+j

func release(v,g,p: Vector2):
	if H.Stars.Aurora.inside(g.state): return aurora.release(self,g,p)
	if H.Stars.inside(g.state): return stars.release(self,g,p)
	var s = g.state
	var b: Dictionary = s.fleet.beacons
	var h: Dictionary = b.high
	var pick := held
	held = -1
	if pick<0 or owner!=h.at or H.active(s): return
	var parts: Array = h.drafts[owner]
	if pick==18:
		if stars.ENTRY.has_point(p) and H.Stars.enter(s):
			visit(g,h.at)
		return
	if pick==17:
		var missing := H.next_missing(h)
		if missing>=0 and MISSING.has_point(p): visit(g,missing)
		return
	if pick in range(14,17):
		if tab(pick-14).has_point(p) and H.select(s,pick-14):
			g.play_sound(g.LATCH,-10.,p.x)
			g.save()
		return
	if pick in range(10,14):
		if not [BACK,PREV,NEXT,CLUTCH][pick-10].has_point(p): return
		if pick==10:
			h.inside = false
			v.visit(g,b.dial,true)
		elif pick<13: visit(g,owner+(-1 if pick==11 else 1))
		elif H.engage(s,owner):
			seen = owner
			earned = h.get("mode",0)!=0 and not h.built[owner].has(h.mode)
			g.play_sound(g.LATCH,-7.)
			g.save()
		elif H.valid(s,owner,H.levels(s,owner,parts)):
			notice = "Need 18B brass"
		return
	var j := slot(g,p)
	if j<0 or (pick>=20 and pick-20!=j): return
	if H.put(s,owner,j,pick if pick<3 else (parts[j]+1)%3):
		g.play_sound(g.SEAT,-9.,p.x)
		g.save()

func tick(g):
	if H.Stars.Aurora.inside(g.state): return aurora.tick(self,g)
	if H.Stars.inside(g.state): return stars.tick(g)
	var s = g.state
	if H.active(s): seen = s.fleet.beacons.proof.index
	elif seen>=0:
		seen = -1
		notice = "Open Starfall   •   Or try Economy and Sprint" if H.count(s)==H.SIZE else "Shafts coupled   •   Choose + for the next span"
		if s.fleet.beacons.high.get("mode",0):
			notice = "Seal earned   •   +300 trade" if earned else "Certified layout coupled"
			if H.certificates(s.fleet.beacons.high)==50: notice = "All 50 seals earned   •   Both layouts saved"
		earned = false
		g.play_sound(g.BELL,-8.)
		g.save()

func speed(step: int) -> String:
	return "×%.2f"%H.factor(step)

# Leave the active train clear and fade the surrounding streets toward
# the edges. The city still moves beneath the translucent frame.
func focus(h):
	var shade := Color("041828c8")
	var clear := Color(shade,0.)
	var inset := [Vector2(225,342),Vector2(1055,258),Vector2(1055,444),Vector2(225,530)]
	var frame := [Vector2(154,270),Vector2(1126,186),Vector2(1126,516),Vector2(154,602)]
	var edge := [Vector2(0,124),Vector2(1280,124),Vector2(1280,660),Vector2(0,660)]
	for row in [0,2]:
		var fade := Vector2(0,-42 if row==0 else 45)
		var a: Vector2 = edge[row]
		var z: Vector2 = edge[row+1]
		h.draw_polygon(PackedVector2Array([a,z,z+fade,a+fade]),PackedColorArray([shade,shade,clear,clear]))
	for k in 4:
		var j := (k+1)%4
		h.draw_polygon(PackedVector2Array([inset[k],inset[j],frame[j],frame[k]]),PackedColorArray([clear,clear,shade,shade]))
		h.draw_colored_polygon(PackedVector2Array([frame[k],frame[j],edge[j],edge[k]]),shade)

func reading(s,i: int,k: int,parts: Array,path: Array,preview: bool) -> String:
	if k<0 or parts[k]<0: return "Match each star for +180 trade   •   Direct keeps the same speed"
	var title := ("Preview" if preview else "Stage")+" %d   •   "%(k+1)
	var teeth: int = H.TEETH[parts[k]]
	title += "%d → %d teeth   •   "%[teeth,68-teeth]
	if k>=path.size(): return title+"Stopped   •   Fit pair %d first"%(path.size()+1)
	var source: float = s.Honey.rpm(s)*s.Beacons.ratio(s,H.SPANS[i])
	var input := source*H.factor((H.level(s,i) if k==0 else int(path[k-1]))-H.level(s,i))
	return title+"%.2f → %.2f rpm"%[input,input*teeth/(68-teeth)]

func overlay(v,h) -> Array:
	var g = h.game
	var s = g.state
	var data: Dictionary = s.fleet.beacons.high
	var i: int = data.at
	if not is_instance_valid(root): return ["High Line","Opening span"]
	if H.Stars.Aurora.inside(s): return aurora.overlay(self,v,h)
	focus(h)
	if H.Stars.inside(s): return stars.overlay(self,v,h)
	var parts: Array = data.drafts[i]
	var hover := slot(g,g.north.pointer)
	var sel := hover if held in range(3) else -1
	if sel>=0:
		parts = parts.duplicate()
		parts[sel] = held
	var path := H.levels(s,i,parts)
	var valid := H.valid(s,i,path)
	var live := H.active(s)
	var known := i<H.count(s)
	var goal := H.level(s,i,true)
	var mode: int = data.get("mode",0)
	var best := H.optimum(s,i,mode) if mode else []
	var value := H.reward(s,i,path)
	var certified: bool = mode!=0 and data.built[i].has(mode)
	if H.count(s)==H.SIZE:
		v.button(h,stars.ENTRY,"Starfall",not live)
		for m in 3:
			var r := tab(m)
			var text: String = H.MODES[m]
			if data.built[i].has(m): text = "★ "+text
			h.panel(r.position.x,r.position.y,r.size.x,r.size.y,h.INK,h.MINT if m==mode else h.EDGE,12)
			h.label(r.position.x,r.position.y+29,text,18,h.MINT if m==mode else h.GOLD,true,r.size.x)
	if mode and H.next_missing(data)>=0: v.button(h,MISSING,"Next seal",not live)
	var tip := "Drag a pair to a number   •   Tap a fitted pair to change it"
	v.button(h,BACK,"Echo Rings",not live)
	v.button(h,PREV,"−",not live and i>0)
	v.button(h,NEXT,"+",not live and known and i+1<H.SIZE)
	h.panel(1028,118,122,46,h.INK,h.EDGE,12)
	h.label(1025,148,"Span %d"%(i+1),20,h.WHITE,true,127)
	h.panel(253,112,685,64,h.INK,h.EDGE,14)
	var title := "Match the right shaft   •   %s  →  %s"%[speed(H.level(s,i)),speed(goal)]
	var subtitle := reading(s,i,hover,parts,path,sel>=0)
	if mode:
		if mode==1:
			title = "Minimize span torque   •   %.1f%% of minimum"%(100*H.load_for(s,path)/H.load_for(s,best))
		else:
			var source := H.factor(H.level(s,i))
			title = "Shaft turns per input turn   •   %.2f / %.2f"%[H.travel_sum(path)/source,H.travel_sum(best)/source]
		if hover<0: subtitle = "Keep both marked shafts at the requested speeds"
	h.label(263,140,title,21,h.WHITE,true,665)
	h.label(263,164,subtitle,16,h.GOLD,true,665)
	for k in 6:
		var p := seat(g,k)
		var mark := H.target(s,i,k)
		if mode and k!=5: mark = H.required(i)
		if k==5 or (k==H.station(i) if mode else k%2!=0):
			var lit: bool = k<path.size() and path[k]==mark
			var tint: Color = h.MINT if lit else h.GOLD
			h.panel(p.x-51,p.y-128,102,33,h.INK,tint,10)
			h.label(p.x-51,p.y-105,("★ " if k<5 and not mode else "→ ")+speed(mark),17,tint,true,102)
		if parts[k]<0 or sel==k:
			h.draw_circle(p,25,h.INK)
			h.ring(p,25,h.WHITE if sel==k else h.GOLD)
			h.label(p.x-25,p.y+7,str(k+1),20,h.WHITE,true,50)
		elif not live and hover==k:
			h.ring(p,24,h.WHITE)
			h.draw_circle(p,21,h.INK)
			h.label(p.x-20,p.y+6,str(H.TEETH[parts[k]]),16,h.WHITE,true,40)
		var result := speed(path[k]) if k<path.size() else "—"
		var col: Color = h.WHITE if k<path.size() else h.FAINT
		if k<path.size() and absi(path[k])>2: col = h.GOLD
		if sel>=0 and k>=sel: col = h.MINT
		var border: Color = h.MINT if live and H.progress(s)*6>k else h.EDGE
		h.panel(p.x-47,p.y+87,94,35,h.INK,border,10)
		h.label(p.x-47,p.y+111,result,17,col,true,94)
	for k in 3:
		var r := tray(k)
		var t: int = H.TEETH[k]
		h.panel(r.position.x,r.position.y,r.size.x,r.size.y,h.INK,h.MINT if held==k else h.GOLD,12)
		h.label(r.position.x,r.position.y+28,NAMES[k]+"   "+speed(k-1),18,h.WHITE,true,r.size.x)
		h.label(r.position.x,r.position.y+53,"%d → %d teeth"%[t,68-t],16,h.GOLD,true,r.size.x)
	var drive: Vector3 = s.Rain.forecast(s,0. if live else H.load_for(s,path))
	h.panel(656,575,243,69,h.INK,h.EDGE,12)
	h.label(656,604,"Load %.1f / %.1f N·m"%[drive.x,drive.y],16,h.MINT if drive.z>0 else h.GOLD,true,243)
	var rpm: float = (s.Honey.rpm(s) if live else drive.z)*s.Rime.ratio(s)
	h.label(656,629,(("Receiving" if live else "Under test load")+" %.1f rpm")%(rpm*H.factor(goal)),16,h.WHITE,true,243)
	var label := "Test drive   •   18B brass"
	if known: label = "Retest   •   +%d trade"%maxi(0,value-data.built[i].best)
	if mode:
		valid = valid and path==best
		label = "Test saved layout" if certified else "Test   •   +%d trade"%H.CERTIFICATE
		if not valid: label = "Refit the train"
		tip = "Seal ready   •   Test one turn" if not certified else "Saved layout   •   Test to couple"
		if path[5]!=goal or path[H.station(i)]!=H.required(i): tip = "Match both arrows to qualify"
		elif not valid: tip = "Reduce earlier and boost later" if mode==1 else "Boost earlier and reduce later"
		if not H.valid(s,i,path) and path[5]==goal: tip = "Keep every shaft between ×0.49 and ×2.04"
	elif not live and valid: tip = "Shaft speeds match   •   Test to couple"
	if live:
		label = "Testing   •   %d%%"%(100.*H.progress(s))
		tip = "One turn of the input shaft" if rpm>0 else "Stalled   •   Shift to reduction"
	elif not valid and not mode:
		if parts.has(-1): label = "Fit all six pairs"
		else:
			label = "Check the ratios"
			tip = "Output too fast   •   Reduce one pair" if path.back()>goal else "Output too slow   •   Boost one pair"
			if path.back()==goal: tip = "Keep each stage between ×0.49 and ×2.04"
	elif not mode and not known: tip = "Shaft speeds match   •   %d trade   •   Test to couple"%value
	if sel>=0: tip = "Preview   •   %s   •   Release to fit"%(NAMES[held])
	if notice: tip = notice
	v.button(h,CLUTCH,label,valid and not live)
	if held in range(3): g.north.arrow(h,tray(held).get_center(),g.north.pointer,h.GOLD)
	if H.count(s)==H.SIZE: return ["High Line   •   %d / 50 seals"%H.certificates(data),tip]
	return ["High Line   •   %d / 25 spans"%H.count(s),tip]
