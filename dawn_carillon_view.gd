extends RefCounted
const D = preload("res://dawn_carillon.gd")
const E = D.Echo
const H = preload("res://high_line.gd")
var high = preload("res://high_line_view.gd").new()
const MODE := Rect2(89,182,190,47)
const INNER := 1.265
const M = preload("res://metalwork.gd")
const NOTES = preload("res://skybells_view.gd").NOTES
const ENTRY := Rect2(89,250,190,54)
const BACK := Rect2(89,126,190,47)
const PREV := Rect2(844,131,70,44)
const NEXT := Rect2(1117,131,70,44)
const PLAY := Rect2(843,584,346,61)
const GOLD := Color("efae50")
const PALE := Color("fff0b5")
const INK := Color("10283c")
const JADE := Color("137478")
const COLORS := [Color("51f4ed"),Color("71b3ff"),Color("bf98ff"),Color("ff8a98"),Color("ffb761"),Color("f5ef86")]
const U := Vector3.UP
const R := 1.91
var inside := false
var held := -1
var owner_id := -1
var grabbed := Vector2.ZERO
var cue_pin := -1
var cue_time := 0
var cue_pending := false
var heard := -1
var voice := 0
var bass_voice := 0
var hammer := -1
var bass_foot := -1
var last_count := -1
var base: Node3D
var batches := {}
var groups := {}
var cache := {}
var moving := []
var notice := ""

func reset():
	high.reset()
	if is_instance_valid(base): base.queue_free()
	base = null
	batches.clear()
	groups.clear()
	cache.clear()
	inside = false
	cue_pin = -1
	held = -1
	heard = -1
	last_count = -1

func shape(key: int) -> Mesh:
	var m := M.new()
	if key==0:
		# Fixed bearing below the rotating plate and pickup outside its rim.
		m.disk(.16,-.36,.48,GOLD,24,false)
		m.ring(.17,.32,-.39,.24,INK,24)
		m.bar(PI,.32,2.7,.15,-.39,.13,JADE)
		m.bar(PI,2.58,2.7,.15,.09,.84,GOLD)
		m.bar(PI,2.01,2.7,.15,.55,.08,PALE)
		var first := m.vertices.size()
		m.ring(.060,.118,.55,.08,PALE,16)
		for j in range(first,m.vertices.size()): m.vertices[j].z -= R
	elif key==1:
		# Spring foot suspended from the underside of the fixed arm.
		m.disk(.102,.47,.08,GOLD,16,false)
		m.disk(.052,.596,.172,JADE,16,false)
	elif key==2:
		m.ring(1.045,1.48,.109,.038,INK)
		m.ring(1.045,1.08,.119,.018,GOLD)
		m.ring(1.45,1.48,.119,.018,GOLD)
	elif key==3:
		m.bar(PI,INNER+.10,R-.10,.14,.55,.08,PALE)
		var first := m.vertices.size()
		m.ring(.060,.118,.55,.08,PALE,16)
		for j in range(first,m.vertices.size()): m.vertices[j].z -= INNER
	elif key<10:
		m.disk(.38,.02,.28,INK,32,false)
		m.ring(.38,.54,.02,.17,GOLD,32)
		m.disk(.25,.20,.08,GOLD,16,false)
		m.disk(.15,.27,.06,JADE,12,false)
		m.ring(1.55,2.27,0,.18,JADE)
		m.ring(1.48,1.55,0,.24,GOLD)
		m.ring(2.27,2.38,0,.24,GOLD)
		m.ring(2.38,2.46,0,.17,INK)
		m.ring(.99,1.04,.11,.04,PALE)
		m.ring(1.61,1.64,.10,.02,GOLD)
		m.ring(2.19,2.22,.10,.02,GOLD)
		m.ring(.265,.32,.171,.022,GOLD)
		for tick in 48:
			var theta := TAU*tick/48
			m.bar(theta,1.56,1.60,.028,.10,.02,PALE)
			m.bar(theta,2.23,2.27,.028,.10,.02,PALE)
		for tick in key:
			var mid := TAU*tick/key
			m.bar(mid,1.685,2.135,.044,.106,.032,GOLD)
			for side in [-1,1]:
				m.bar(mid+.049*side,1.735,2.085,.032,.106,.032,PALE,.086*side)
				m.bar(mid+.11*side,1.85,1.97,.084,.106,.032,GOLD)
		for k in key:
			var a := slot_angle(k,key)
			m.bar(a,.54,1.48,.19,0.,.18,GOLD)
			m.bar(a,.64,1.37,.068,.098,.016,INK)
			m.bar(a,R-.255,R+.255,.51,.109,.038,INK)
			for j in 2:
				var f := a+(.23 if j else -.23)
				m.bar(f,.58,1.48,.042,0.,.078,PALE,.17 if j else -.17)
		for k in 64:
			m.bar(k*TAU/64,2.29,2.365,.022,.13,.02,INK if k%4 else PALE)
	else:
		m.disk(.222,.165,.074,GOLD,16,false)
		m.disk(.18,.254,.104,COLORS[key-10],16,false)
		m.ring(.16,.19,.326,.04,PALE,16)
		m.disk(.115,.334,.056,COLORS[key-10],12,false)
	return m.bake()

func slot_angle(k: int,n: int) -> float:
	return PI+TAU*(k+.5)/n

func seat(a: float) -> Vector3:
	return Vector3(sin(a)*R,0,cos(a)*R)

func add(map,key: int,pose: Transform3D) -> int:
	if not batches.has(key):
		var node := MultiMeshInstance3D.new()
		node.multimesh = MultiMesh.new()
		node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		node.multimesh.mesh = shape(key)
		node.multimesh.instance_count = D.SIZE*(16 if key>=10 else (2 if key==1 else 1))
		node.material_override = map.city.metal
		base.add_child(node)
		batches[key] = node.multimesh
	var index: int = groups.get(key,0)
	batches[key].set_instance_transform(index,pose)
	groups[key] = index+1
	return index

func centre(w,i: int) -> Vector3:
	return w.towers[i].head.position+U*4.10

func stroke(angle: float,n: int) -> float:
	# At half a pitch the foot meets the pin crown at y=.362.
	return .068*(1.-smoothstep(0.,.22,absf(fposmod(angle*n/TAU,1.)-.5)))

func foot(p: Vector3,angle: float,n: int,radius := R) -> Transform3D:
	return Transform3D(Basis.IDENTITY,p+Vector3(0,-stroke(angle,n),-radius))

func sync(w,line,map,s):
	var b: Dictionary = s.fleet.beacons
	if not b.has("sheets"): return
	if not is_instance_valid(base):
		base = map.city.group(line.bridge.root,Vector3.ZERO)
		batches.clear()
		cache.clear()
	high.sync(w,base,map,s,inside and H.inside(s))
	var d: int = b.dial
	var angle := D.angle(s)
	# Keep per-mesh indices for the selected wheel. Only its moving
	# parts need new transforms while the rest of the skyline is idle.
	var visible := inside or D.active(s) or d<D.count(s)
	var echo := E.enabled(s)
	var row: Array = b.pairs[d] if echo else []
	if cache.get("row")==row and cache.get("show")==visible and cache.get("id")==d and cache.get("pins")==b.sheets[d]:
		if cache.angle!=angle:
			cache.angle = angle
			batches[1].set_instance_transform(hammer,foot(centre(w,d),angle,D.slots(d)))
			if echo: batches[1].set_instance_transform(bass_foot,foot(centre(w,d),angle,D.slots(d),INNER))
			var pose := Transform3D(Basis(U,-angle),centre(w,d))
			for part in moving:
				batches[part[0]].set_instance_transform(part[1],pose.translated_local(part[2]))
		return
	cache = {"row":row.duplicate(),"show":visible,"angle":angle,"id":d,"pins":b.sheets[d].duplicate()}
	groups.clear()
	moving.clear()
	for i in b.sheets:
		if i>=D.count(s) and not (i==d and visible): continue
		var pins: Array = b.sheets[i]
		var pose := Transform3D(Basis.IDENTITY,centre(w,i))
		add(map,0,pose)
		var h := add(map,1,foot(centre(w,i),angle if i==d else 0.,pins.size()))
		if i==d: hammer = h
		var paired: bool = (echo and i==d) or i<E.count(s)
		if paired:
			add(map,3,pose)
			h = add(map,1,foot(centre(w,i),angle if i==d and echo else 0.,pins.size(),INNER))
			if i==d: bass_foot = h
		if i==d: pose.basis = Basis(U,-angle)
		var index := add(map,pins.size(),pose)
		if i==d: moving.append([pins.size(),index,Vector3.ZERO])
		pin_row(map,pose,pins,R,i==d)
		if paired:
			index = add(map,2,pose)
			if i==d: moving.append([2,index,Vector3.ZERO])
			pin_row(map,pose,E.notes(i,pins,b.pairs[i]),INNER,i==d)
	for key in batches: batches[key].visible_instance_count = groups.get(key,0)

func pin_row(map,pose: Transform3D,pins: Array,radius: float,live: bool):
	for k in pins.size():
		if pins[k]<0: continue
		var offset := seat(slot_angle(k,pins.size()))*(radius/R)
		var key: int = 10+pins[k]
		var index := add(map,key,pose.translated_local(offset))
		if live: moving.append([key,index,offset])

func hub(w,g) -> Vector2:
	return g.screen_point(base.to_global(centre(w,g.state.fleet.beacons.dial)+U*.30))

func socket(w,g,k: int,radius := R) -> Vector2:
	var i: int = g.state.fleet.beacons.dial
	var a := slot_angle(k,D.slots(i))-D.angle(g.state)
	return g.screen_point(base.to_global(centre(w,i)+seat(a)*(radius/R)+U*.19))

func keycap(k: int) -> Rect2:
	return Rect2(844+118*(k%3),314+74*(k/3),106,64)

func tray(k: int) -> Rect2:
	return Rect2(844+177*(k%2),314+74*(k/2),165,64)

func hole(w,g,p: Vector2) -> int:
	if E.enabled(g.state):
		for j in D.slots(g.state.fleet.beacons.dial)/2:
			var a := socket(w,g,2*j,INNER)
			var z := socket(w,g,2*j+1,INNER)
			if minf(a.distance_to(p),z.distance_to(p))<=37: return j
			if Geometry2D.get_closest_point_to_segment(p,a,z).distance_to(p)<=16: return j
		return -1
	for k in D.slots(g.state.fleet.beacons.dial):
		if socket(w,g,k).distance_to(p)<=39: return k
	return -1

func visit(g,i: int,echo = null):
	if H.inside(g.state):
		inside = true
		high.visit(g,g.state.fleet.beacons.high.at)
		return
	if not D.active(g.state):
		if echo==null: echo = E.enabled(g.state)
		if echo:
			if not E.prepare(g.state,i):
				# Older wheels can be left half edited. Open the actual
				# missing melody instead of stranding the player next door.
				if i>=0 and i<D.SIZE and i<=E.count(g.state) and g.state.fleet.beacons.sheets[i].has(-1):
					visit(g,i,false)
					notice = "Fill the outer sockets, then choose Echo Rings"
				return
		elif not D.edit(g.state,i): return
	inside = true
	cue_pin = -1
	notice = ""
	heard = floori(D.angle(g.state)*D.slots(g.state.fleet.beacons.dial)/TAU+.5) if D.active(g.state) else -1
	last_count = E.count(g.state) if E.enabled(g.state) else D.count(g.state)
	g.north.view_rail(g,-13)
	g.save()

func press(w,g,p: Vector2):
	cue_pin = -1
	held = -1
	notice = ""
	var s = g.state
	if not inside:
		if ENTRY.has_point(p): held = 20
		return
	if H.inside(s): return high.press(g,p)
	grabbed = p
	owner_id = s.fleet.beacons.dial
	if D.active(s): return
	if D.count(s)==D.SIZE and MODE.has_point(p): held = 26
	if H.open(s) and high.ENTRY.has_point(p): held = 27
	for j in 4:
		if [BACK,PREV,NEXT,PLAY][j].has_point(p): held = 21+j
	if E.enabled(s):
		var b: Dictionary = s.fleet.beacons
		for j in b.pairs[b.dial].size():
			if tray(j).has_point(p): held = j
		for k in D.slots(b.dial):
			if socket(w,g,k).distance_to(p)<=25:
				cue_pin = k
				cue_pending = not s.muted
				cue_time = Time.get_ticks_msec()
				if cue_pending: ring(g,b.sheets[b.dial][k],-6.)
				return
	else:
		for j in 6:
			if keycap(j).has_point(p):
				held = j
				ring(g,j,-6.)
	if hub(w,g).distance_to(p)<=43.: held = 25
	var k := hole(w,g,p)
	if k>=0:
		if E.enabled(s) and s.fleet.beacons.pairs[owner_id][k]<0: return
		held = 10+k

func release(w,g,p: Vector2):
	var pick := held
	held = -1
	var s = g.state
	if pick==20 and ENTRY.has_point(p):
		visit(g,s.fleet.beacons.get("dial",mini(D.count(s),D.SIZE-1)))
		return
	if inside and H.inside(s): return high.release(self,g,p)
	if pick<0 or not inside or D.active(s): return
	if pick==27:
		if high.ENTRY.has_point(p): high.visit(g,mini(H.count(s),H.SIZE-1))
		return
	var i: int = s.fleet.beacons.dial
	if i!=owner_id: return
	if pick==26:
		if MODE.has_point(p):
			if E.enabled(s): visit(g,i,false)
			else:
				visit(g,mini(i,E.count(s)),true)
		return
	if pick>=21:
		if pick==25:
			if hub(w,g).distance_to(p)>43.: return
		elif not [BACK,PREV,NEXT,PLAY][pick-21].has_point(p): return
		if pick==21:
			inside = false
			g.north.view_rail(g,-13)
		elif pick<24: visit(g,i+(-1 if pick==22 else 1))
		else:
			if not D.play(s,i):
				if E.enabled(s):
					notice = "Fit all pairs first" if s.fleet.beacons.pairs[i].has(-1) else "Need 12B brass to fit the ring"
					return
				notice = "Fill every socket before playing" if s.fleet.beacons.sheets[i].has(-1) else "Need 9B brass to fit the wheel"
				return
			notice = ""
			heard = 0
			g.chamber.feature()
			last_count = E.count(s) if E.enabled(s) else D.count(s)
			g.play_sound(g.LATCH,-9.)
	else:
		var k := hole(w,g,p)
		if k<0: return
		if E.enabled(s):
			var row: Array = s.fleet.beacons.pairs[i]
			var id := pick
			if pick>=10:
				var from := pick-10
				if row[from]<0: return
				if from==k:
					if p.distance_to(grabbed)>12.: return
					id = -1
				else: id = row[from]/2
			if not E.fit(s,i,k,id): return
		else:
			if pick>=10 and pick!=k+10: return
			if not D.put(s,i,k,pick if pick<6 else -1): return
		g.play_sound(g.SEAT,-10.)
	g.save()

func ring(g,pitch: int,gain: float,bass := false):
	# A repeated pitch needs its own voice until the earlier bell decays.
	if bass:
		g.play_chime(NOTES.size()+bass_voice,NOTES[pitch],gain,true)
		bass_voice = (bass_voice+1)%NOTES.size()
	else:
		g.play_chime(voice,NOTES[pitch],gain)
		voice = (voice+1)%NOTES.size()

func sound_until(g,pins: Array,struck: int):
	if heard>=0:
		# Recover adjacent contacts on a slow frame. After a long suspension
		# resume at the current pin without dumping the whole phrase at once.
		var first := heard if struck-heard<=2 else struck-1
		for k in range(first,struck):
			ring(g,pins[k],-3.)
			if E.enabled(g.state):
				var b: Dictionary = g.state.fleet.beacons
				ring(g,E.pair(b.dial,pins,b.pairs[b.dial][k/2])[k%2],-6.,true)
	heard = struck

func tick(g):
	var s = g.state
	var b: Dictionary = s.fleet.beacons
	if not inside or not b.has("dial"): return
	if H.inside(s): return high.tick(g)
	var i: int = b.dial
	var pins: Array = b.sheets[i]
	# Audition on the audio timescale. A paused or resumed view must
	# never replay an old hint over the next performance.
	if cue_pin>=0:
		var age := Time.get_ticks_msec()-cue_time
		if age>=1600 or D.active(s) or i!=owner_id or not E.enabled(s):
			cue_pin = -1
		elif cue_pending and age>=320:
			cue_pending = false
			if age<650 and not s.muted: ring(g,pins[cue_pin],-7.,true)
	if D.active(s):
		var struck := floori(D.angle(s)*pins.size()/TAU+.5)
		sound_until(g,pins,struck)
	elif heard>=0:
		# The simulation removes the concert on the final revolution.
		sound_until(g,pins,pins.size())
		heard = -1
		if E.enabled(s):
			notice = "All echoes restored   •   Open High Line to link the towers" if E.count(s)==D.SIZE else "Echo played   •   Use + for the next tower"
		elif D.count(s)==D.SIZE: notice = "All wheels restored   •   Choose Echo Rings to add bass"
		else: notice = "Wheel %d restored   •   Choose the next tower"%(i+1) if D.count(s)>last_count and D.count(s)<D.SIZE else "Performance complete   •   Best trade kept"
		g.save()

func button(h,r: Rect2,label: String,on: bool):
	h.panel(r.position.x,r.position.y,r.size.x,r.size.y,h.PANEL,h.GOLD if on else h.EDGE,12)
	h.label(r.position.x,r.get_center().y+7,label,18,h.GOLD if on else h.FAINT,true,r.size.x)

func overlay(w,h) -> Array:
	var g = h.game
	var s = g.state
	var b: Dictionary = s.fleet.beacons
	var i: int = b.dial
	var pins: Array = b.sheets[i]
	if H.inside(s): return high.overlay(self,h)
	var pattern := D.score(i)
	var live := D.active(s)
	var known := i<D.count(s)
	var title := "Dawn Carillon   •   %d / 33 wheels"%D.count(s)
	var tip := "Drag a note onto each socket   •   Tap a pin to remove it"
	h.panel(823,111,386,557,h.INK,h.EDGE,20)
	button(h,BACK,"Night Signals",not live)
	if H.open(s): button(h,high.ENTRY,"High Line",not live)
	if D.count(s)==D.SIZE:
		button(h,MODE,"Outer melody" if E.enabled(s) else "Echo Rings",not live)
		if E.enabled(s): return echo_overlay(w,h,i,pins,live)
	button(h,PREV,"−",not live and i>0)
	button(h,NEXT,"+",not live and known and i+1<D.SIZE)
	h.label(914,161,"Tower %d"%(i+1),23,h.WHITE,true,203)
	var cue := D.anchor(i)
	h.label(844,208,"Tune by steps" if cue<0 else "Pin %d needs note %d"%[cue+1,D.request(i)+1],20,h.GOLD,true)
	if cue<0:
		h.label(844,236,"Start anywhere from 1 to 6. Follow",16,h.WHITE)
		h.label(844,257,"the steps counterclockwise.",16,h.WHITE)
	else:
		h.label(844,236,"Match all steps and the marked note",16,h.WHITE)
		h.label(844,257,"for 120 extra trade.",16,h.MINT if D.in_key(i,pins) else h.WHITE)
	var matched := 0
	var hot := hole(w,g,g.north.pointer if held>=0 else h.mouse)
	for k in pins.size():
		var ok := D.matches(pins,pattern,k)
		if ok: matched += 1
		var p := socket(w,g,k)
		var col: Color = h.MINT if ok else h.GOLD
		if pins[k]>=0: col = COLORS[pins[k]]
		if k==hot and held in range(6): col = h.WHITE
		if not live:
			if pins[k]<0: h.draw_circle(p,20,h.INK)
			h.ring(p,24,col)
			if k==cue: h.ring(p,30,h.MINT if pins[k]==D.request(i) else h.GOLD)
			if pins[k]>=0: h.draw_circle(p,14,COLORS[pins[k]])
			h.label(p.x-22,p.y+6,str(pins[k]+1) if pins[k]>=0 else "·",17,h.INK if pins[k]>=0 else h.FAINT,true,44)
			var tag := "Start" if not k else "%+d"%(pattern[k]-pattern[k-1])
			if k==cue: tag += " ★"
			var at: Vector2 = p+(p-g.screen_point(base.to_global(centre(w,i)+U*.19))).normalized()*73.
			h.panel(at.x-32,at.y-16,64,32,h.INK,h.MINT if ok else h.EDGE,9)
			h.label(at.x-32,at.y+6,tag,16,h.MINT if ok else h.GOLD,true,64)
	h.label(844,293,"Matched %d / %d   •   +35 trade per step"%[matched,pins.size()-1],16,h.MINT)
	for pitch in 6:
		var r := keycap(pitch)
		var a := r.get_center()
		var col: Color = COLORS[pitch]
		var playing: bool = live and heard>0 and pins[heard-1]==pitch
		h.panel(r.position.x,r.position.y,r.size.x,r.size.y,h.PANEL.lerp(col,.32 if playing else 0.),col if playing or not live else h.EDGE,12)
		h.draw_circle(a-Vector2(20,0),10.,col)
		h.label(a.x-7,a.y+8,str(pitch+1),22,h.WHITE,true,45)
	var value := D.value(i,pins)
	var record: int = b.songs[i] if known else 0
	var drive: Vector3 = s.Rain.forecast(s,0. if live else D.load_for(s,i,pins))
	var rpm: float = (s.Honey.rpm(s) if live else drive.z)*s.Beacons.ratio(s,i)
	h.label(844,484,"%.1f / %.1f N·m   •   %.1f rpm"%[drive.x,drive.y,rpm],18,h.MINT if rpm>0 else h.GOLD)
	h.label(844,518,"Trade %d   •   Best %d"%[value,record],18,h.WHITE,true)
	h.label(844,552,"Higher notes add trade and load",16,h.FAINT)
	var label := "Replay   •   +%d trade"%maxi(value-record,0) if known else "Play one turn   •   9B brass"
	if live:
		label = "Playing   •   %d%%"%(100.*D.angle(s)/TAU)
		tip = "Each pin rings at the gold pickup" if rpm>0. else "Stalled   •   Shift to reduction"
	elif notice: tip = notice
	elif pins.has(-1): label = "%d pins left"%pins.count(-1)
	elif known and i+1<D.SIZE: tip = "Use + for the next tower   •   Replay to improve your best trade"
	button(h,PLAY,label,not live and not pins.has(-1))
	if not live and not pins.has(-1):
		h.ring(hub(w,g),38,h.GOLD)
		if not notice and not known: tip = "Tap the centre clutch to play one turn   •   9B brass"
	if held in range(6):
		g.north.arrow(h,keycap(held).get_center(),g.north.pointer,COLORS[held])
	return [title,tip]

func echo_overlay(w,h,i: int,outer: Array,live: bool) -> Array:
	var g = h.game
	var s = g.state
	var b: Dictionary = s.fleet.beacons
	var row: Array = b.pairs[i]
	var pointer: Vector2 = g.north.pointer
	var source := held-10 if held in range(10,10+row.size()) else -1
	var id := held if held in range(row.size()) else -1
	if source>=0 and row[source]>=0: id = row[source]/2
	var dragging := id>=0 and pointer.distance_to(grabbed)>12.
	var hot := hole(w,g,pointer) if dragging else -1
	var preview := hot>=0 and hot!=source
	var swap: bool = preview and row[hot]>=0 and row[hot]/2!=id and (row.has(2*id) or row.has(2*id+1))
	if preview:
		row = row.duplicate()
		E.arrange(row,hot,id)
	var pins := E.notes(i,outer,row)
	var known := i<E.count(s)
	var hub_at := hub(w,g)
	var n := pins.size()
	var tip := "Drag a pair to either inner socket   •   Tap to flip"
	button(h,PREV,"−",not live and i>0)
	button(h,NEXT,"+",not live and known and i+1<D.SIZE)
	h.label(914,161,"Tower %d"%(i+1),23,h.WHITE,true,203)
	h.label(844,208,"Copy the outer tune in bass",20,h.GOLD,true)
	h.label(844,236,"Read from ★ "+("clockwise" if i>=14 else "counterclockwise"),16,h.WHITE)
	h.label(844,257,"Fill from 1 counterclockwise",16,h.WHITE)
	if n==4:
		h.label(844,413,"Place the left note first.",17,h.WHITE)
		h.label(844,437,"Tap a fitted pair to reverse it.",17,h.WHITE)
	h.label(844,293,"Matched %d / %d   •   +160 for all"%[E.matched(i,outer,pins),n],16,h.MINT)
	if not live:
		for j in row.size():
			var a := socket(w,g,j*2,INNER)
			var z := socket(w,g,j*2+1,INNER)
			h.draw_line(a,z,h.INK,14.,true)
			h.draw_line(a,z,h.WHITE if hot==j else h.GOLD,5.,true)
			if j==hot:
				h.ring(a,27,h.WHITE)
				h.ring(z,27,h.WHITE)
		for k in n:
			var p := socket(w,g,k)
			var q := socket(w,g,k,INNER)
			h.draw_circle(p,18,COLORS[outer[k]])
			h.label(p.x-20,p.y+6,str(outer[k]+1),17,h.INK,true,40)
			if k==cue_pin: h.ring(p,29,h.WHITE)
			if k==E.start(i):
				h.ring(p,25,h.GOLD)
				var star := p+(p-hub_at).normalized()*49.
				h.draw_circle(star,17,h.INK)
				h.label(star.x-18,star.y+7,"★",20,h.GOLD,true,36)
			var origin := E.source(i,k,n)
			var ok: bool = pins[k]==outer[origin]
			if origin==cue_pin:
				h.ring(q,29,h.WHITE)
				h.ring(q,26,COLORS[outer[origin]])
				tip = "Note %d   •   Find its lower voice in slot %d"%[outer[origin]+1,k+1]
			h.draw_circle(q,22,h.INK)
			h.ring(q,22,h.MINT if ok else h.GOLD)
			if pins[k]>=0: h.draw_circle(q,16,COLORS[pins[k]])
			h.label(q.x-20,q.y+6,str(pins[k]+1) if pins[k]>=0 else "·",17,h.INK if pins[k]>=0 else h.WHITE,true,40)
			if k==0:
				var start := q+(hub_at-q).normalized()*37.
				h.draw_circle(start,14,h.INK)
				h.label(start.x-15,start.y+5,"1",15,h.GOLD,true,30)
	for j in row.size():
		var rect := tray(j)
		var at := rect.get_center()
		var slot := maxi(row.find(j*2),row.find(j*2+1))
		var pair := E.pair(i,outer,row[slot] if slot>=0 else j*2)
		var sounding := live and heard>0 and (heard-1)/2==slot
		h.panel(rect.position.x,rect.position.y,rect.size.x,rect.size.y,h.PANEL,h.WHITE if sounding or id==j else (h.GOLD if slot<0 else h.EDGE),10)
		h.draw_line(at-Vector2(31,0),at+Vector2(31,0),h.GOLD,4.)
		for k in 2:
			var pos := at+Vector2(31 if k else -31,0)
			h.draw_circle(pos,19,COLORS[pair[k]])
			h.label(pos.x-20,pos.y+7,str(pair[k]+1),19,h.INK,true,40)
		if slot>=0: h.label(at.x+57,at.y+6,"✓",16,h.MINT)
	var value := E.value(i,outer,pins)
	var best: int = b.echo_scores[i] if known else 0
	var load := D.load_for(s,i,outer)+E.load_extra(s,i,pins)
	var drive: Vector3 = s.Rain.forecast(s,0. if live else load)
	var rpm: float = (s.Honey.rpm(s) if live else drive.z)*s.Beacons.ratio(s,i)
	h.label(844,484,"%.1f / %.1f N·m   •   %.1f rpm"%[drive.x,drive.y,rpm],18,h.MINT if rpm>0 else h.GOLD)
	var payout := "Trade %d   •   Best %d"%[value,best]
	if preview:
		var prior := E.value(i,outer,E.notes(i,outer,b.pairs[i]))
		payout = "Trade %d → %d   (%+d)"%[prior,value,value-prior]
	h.label(844,518,payout,18,h.WHITE,true)
	var advice := "Tap an outer note to hear its echo"
	if live: advice = "Bass sounds one octave lower"
	elif preview: advice = "Release to swap pairs" if swap else "Release to fit this pair"
	h.label(844,552,advice,16,h.MINT if preview else h.FAINT)
	var label := "Replay   •   +%d trade"%maxi(value-best,0) if known else "Play both rings   •   12B brass"
	if live:
		label = "Playing   •   %d%%"%(100.*D.angle(s)/TAU)
		tip = "Two strikers   •   One shaft" if rpm>0 else "Stalled   •   Shift to reduction"
	else:
		if row.has(-1): label = "1 pair left" if row.count(-1)==1 else "%d pairs left"%row.count(-1)
		else:
			h.ring(hub_at,38,h.GOLD)
			if cue_pin<0: tip = "Tap the centre to play   •   Tap a pair to reverse it"
		if notice: tip = notice
	button(h,PLAY,label,not live and not row.has(-1))
	if dragging:
		tip = "Drop outside the ring to cancel"
		if hot<0:
			tip = "Drag to the inner ring   •   Release elsewhere to cancel"
			var slot := maxi(row.find(id*2),row.find(id*2+1))
			var carried := E.pair(i,outer,row[slot] if slot>=0 else id*2)
			h.draw_line(pointer-Vector2(20,0),pointer+Vector2(20,0),h.GOLD,6.,true)
			for k in 2:
				var at := pointer+Vector2(20 if k else -20,0)
				h.draw_circle(at,19,h.INK)
				h.draw_circle(at,16,COLORS[carried[k]])
				h.label(at.x-18,at.y+6,str(carried[k]+1),17,h.INK,true,36)
	return ["Echo Rings   •   %d / 33"%E.count(s),tip]
