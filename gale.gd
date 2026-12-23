extends RefCounted
const W = preload("res://wind.gd")
const Metal = preload("res://metalwork.gd")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const ORIGIN := Vector3(0,0,-28.8)
const LINK := Rect2(803,368,420,83)
const GOLD := Color("ffbb59")
const BLUE := Color("153952")
const TINT := ["ee5834","24b8bf","bd4f99","5184e2","dc7b26","62b980"]
var root: Node3D
var spine := []
var rows := []
var inside := false
var wide := false
var watching := -1
var held := -1
var source := -1
var socket := -1
var preview := []
var hint := -1
var swap_hint := -1
var reversing := false
var pressed_at := Vector2.ZERO
var trimming := -1
var outer := false
var grip := Vector2.ZERO
var drums: MultiMesh
var band: MeshInstance3D
var heard_lift := -1
var heard_fast := false
var heard_rig := false

func listen(game):
	var s = game.state
	var id := W.count(s) if inside and W.active(s) else -1
	var fast := id>=0 and W.high(s)
	if id==heard_lift and fast and not heard_fast and W.automatic(s):
		game.play_sound(game.SHIFT,-7.)
	if id==heard_lift and id>=0 and heard_rig and s.fleet.wind.trim:
		game.play_sound(game.SHIFT,-9.)
	heard_rig = id>=0 and W.rigged(s)
	heard_lift = id
	heard_fast = fast

func side(i: int) -> int:
	return -1 if i%2==0 else 1

func shaft(i: int,j: int) -> Vector3:
	return X*(3.6*side(i)*j)-Z*i*3.2

func height(i: int,j: int) -> float:
	return .78+.52*(i%2+2*j)

func sail(c,i: int):
	var m := Metal.new()
	var blades := 3+i%3
	var tone := Color(TINT[i%6])
	for y in [0.,1.82]:
		m.ring(1.11,1.19,y,.082,GOLD,32)
		m.ring(.0,.24,y,.19,BLUE,16)
		for k in blades: m.bar(k*TAU/blades,.16,1.15,.092,y,.078,GOLD)
	for k in blades:
		for j in 12:
			var corners := []
			for d in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
				var t: float = (j+d.y)/12.
				var a: float = k*TAU/blades+.8*t+d.x*.63
				var r: float = .42+.7*d.x+.13*sin(t*PI)
				corners.append(m.radial(a,r)+UP*1.82*t)
			var color := GOLD if j in [0,3,11] else tone.lightened(.14*sin(j*.38))
			m.quad(corners[0],corners[1],corners[2],corners[3],color)
			m.quad(corners[3],corners[2],corners[1],corners[0],color.darkened(.34))
	m.ring(.0,.11,.9,1.9,GOLD,12)
	m.shell([[.21,1.9,GOLD],[.38,1.98,GOLD],[.29,2.08,BLUE],[.09,2.32,tone],[0.,2.49,GOLD]],12)
	return m.attach(root,c.metal)

# The lower step winds twice as much cable per shaft turn. Leave the
# center open for the telescoping mast. All 18 drums share one mesh.
const STEP_RADIUS := .33
const DRUM_BASE := .222
const DRUM_TOP := .502
func make_hoist(c):
	var m := Metal.new(true)
	var r := STEP_RADIUS
	m.shell([[2*r+.032,DRUM_BASE,GOLD],[2*r+.032,.243,GOLD],
		[2*r,.243,GOLD],[2*r,.333,BLUE],[2*r+.032,.333,GOLD],
		[2*r+.032,.36,GOLD],[r,.36,GOLD],[r,.473,BLUE],
		[r+.023,.473,GOLD],[r+.023,DRUM_TOP,GOLD],[.128,DRUM_TOP,GOLD]],24)
	for k in 8: m.bar(k*PI/4,.38,.59,.056,.366,.012,BLUE)
	var batch := MultiMeshInstance3D.new()
	drums = MultiMesh.new()
	drums.transform_format = MultiMesh.TRANSFORM_3D
	drums.mesh = m.bake()
	drums.instance_count = W.SIZE
	batch.multimesh = drums
	batch.material_override = c.metal
	root.add_child(batch)
	m = Metal.new(true)
	m.ring(r-.004,r+.014,0.,.065,Color("58eee0"),24)
	band = m.attach(root,c.metal)

func build(map):
	var c = map.city
	root = c.group(map,Vector3.ZERO)
	make_hoist(c)
	var base = c.group(root,Vector3.ZERO)
	for i in range(-2,W.SIZE):
		var p := shaft(i,0)
		spine.append(map.wheel(root,p,32,c.COPPER if i%2 else c.BRASS))
		c.drum(base,p-UP*.48,.32,.86,GOLD)
		c.box(base,p-UP*.98+Z*1.6,Vector3(.92,.31,3.21),BLUE)
		if i<0: continue
		var n: int = W.PLAN[i][0]
		var tone := Color(TINT[i%6])
		var center := shaft(i,n)*.5+p*.5
		c.box(base,center-UP*.98,Vector3(3.6*n+.3,.57,1.36),BLUE)
		for edge in [-1,1]:
			c.box(base,center-UP*.77+Z*.66*edge,Vector3(3.6*n,.11,.1),GOLD)
		for k in range(1,6*n):
			c.box(base,p+X*(side(i)*.6*k)-UP*.63,Vector3(.15,.12,1.23),tone.darkened(.45))
		c.drum(base,p-UP*.59,1.52,.27,BLUE,1.48,24)
		c.drum(base,p-UP*.46,1.53,.08,GOLD,1.52,24)
		c.drum(base,p-UP*.405,1.44,.05,BLUE,1.44,24)
		c.drum(base,p+UP*height(i,0)*.5,.19,height(i,0),GOLD)
		for j in range(1,n+1):
			var q := shaft(i,j)
			var r := 1.61 if j==n else 1.18
			c.drum(base,q-UP*1.16,r,.78,BLUE,r,12)
			c.drum(base,q-UP*.731,r,.115,GOLD,r*.96,12)
			c.drum(base,q-UP*.56,r*.96,.24,tone.darkened(.32),r*.83,12)
			c.drum(base,q-UP*1.88,.36,.71,BLUE,r*.94,12)
			c.drum(base,q-UP*2.28,.24,.2,GOLD,.51,10)
			var y := height(i,j-1)
			c.drum(base,q+UP*((y-.44)/2),.226,y+.44,GOLD)
			c.drum(base,q+UP*(y-.27),.41,.33,BLUE,.38,12)
			if j==n:
				for k in 8:
					var a := k*TAU/8.
					var off := (X*sin(a)+Z*cos(a))*1.42
					c.drum(base,q+off-UP*1.03,.116,.85,GOLD,.09,8)
				if i>=2:
					var prior: Vector3 = shaft(i-2,W.PLAN[i-2][0])
					var span := prior-q
					for edge in [-1,1]:
						var truss = c.box(base,q+span*.5-UP*1.17+X*edge*.42,Vector3(.17,.26,span.length()),BLUE)
						truss.rotation.y = atan2(span.x,span.z)
						var trim = c.box(base,truss.position+UP*.14,Vector3(.13,.06,span.length()),GOLD)
						trim.rotation.y = truss.rotation.y
				c.drum(base,q+UP*(y*.5-.33),1.04,y+.24,BLUE,.84,12)
				for k in 12:
					var a := k*TAU/12.
					var bar = c.box(base,q+UP*(y*.5-.33)+(X*sin(a)+Z*cos(a))*.985,Vector3(.14,y+.18,.13),tone)
					bar.rotation.y = a
				c.drum(base,q+UP*(y-.24),1.12,.1,GOLD,1.18,24)
			else:
				c.drum(base,q+UP*(y*.5-.3),.49,y+.22,BLUE,.38,10)
				c.drum(base,q+UP*(y-.28),.56,.12,GOLD,.52,10)
			if j<n: c.drum(base,q+UP*(y+.52),.18,1.04,GOLD)
			else: c.drum(base,q+UP*(y+.126),.185,.252,BLUE)
		var rod = c.group(root,shaft(i,n)+UP*(height(i,n-1)+.36))
		c.drum(rod,UP*.5,.133,1.,GOLD)
		rows.append({"rod":rod,"sail":sail(c,i),"pairs":[],"path":[]})
	map.Batch.bake_upright(base,c.metal)

func fit(map,i: int,path: Array):
	var row: Dictionary = rows[i]
	# A tray drag can cross several sockets in one stroke. Keep all
	# unchanged wheels in place while testing each candidate.
	for j in row.pairs.size():
		if j<path.size() and row.path[j]==path[j]: continue
		for part in row.pairs[j]:
			part.hide()
			part.queue_free()
	row.pairs.resize(path.size())
	for j in path.size():
		if j<row.path.size() and row.path[j]==path[j]: continue
		var t: int = W.TEETH[path[j]]
		var y := UP*height(i,j)
		row.pairs[j] = [map.wheel(root,shaft(i,j)+y,t,map.city.COPPER),
			map.wheel(root,shaft(i,j+1)+y,72-t,map.city.BRASS)]
	row.path = path.duplicate()

func sync(map,s):
	if not W.open(s):
		if root: root.hide()
		return
	if not root: build(map)
	W.init(s)
	root.position = map.ice.root.position+ORIGIN
	root.show()
	var w: Dictionary = s.fleet.wind
	var done := W.count(s)
	var a: float = map.ice.yard.gears[1].rotation.y
	for g in spine:
		a = map.city.mesh_phase(PI,a,32,32)
		g.rotation.y = fmod(a,TAU)
	var travel: float = s.Honey.travel(s)
	for i in W.SIZE:
		var row: Dictionary = rows[i]
		var path := []
		var turns := 0.
		var u := 0.
		if i<done:
			path = w.built[i].path
			turns = travel-w.built[i].start
			u = 1.
		elif i<W.next(s):
			path = w.orders[i-done]
			if i==done:
				turns = travel-W.origin(s)
				u = W.progress(s)
		elif i==W.next(s): path = preview if held in range(5) and preview else w.draft
		if path!=row.path: fit(map,i,path)
		# Every input sleeve engages at its own zero. Preserve unwrapped
		# revolutions until the last reduction, including clutch shifts.
		var phase := -side(i)*turns
		var zero := 0.
		var beta := side(i)*PI*.5
		for j in path.size():
			var t: int = W.TEETH[path[j]]
			row.pairs[j][0].rotation.y = fmod(phase,TAU)
			phase = map.city.mesh_phase(beta,phase,t,72-t)
			zero = map.city.mesh_phase(beta,zero,t,72-t)
			row.pairs[j][1].rotation.y = fmod(phase,TAU)
		var span := (1.25+.29*(i%4))*u+.19
		row.rod.scale.y = span
		row.sail.position = row.rod.position+UP*span
		row.sail.scale.y = .08+(1.27+.12*(i%3))*u
		row.sail.rotation.y = fmod(phase-zero,TAU)
		var center: Vector3 = row.rod.position-UP*.36
		drums.set_instance_transform(i,Transform3D(Basis(UP,row.sail.rotation.y),center))
		if i==done and W.active(s):
			band.position = center+UP*(.288 if W.high(s) else .416)
			band.rotation.y = row.sail.rotation.y
			band.scale = Vector3(2.,1.,2.) if W.high(s) else Vector3.ONE
	band.visible = W.active(s)

func index(s) -> int:
	return mini(W.next(s),W.SIZE-1)

func point(game,i: int,j: int) -> Vector2:
	var p := shaft(i,j).lerp(shaft(i,j+1),.5)
	return game.screen_point(root.global_position+p+UP*height(i,j))

func cap(game,i: int) -> Vector2:
	return game.screen_point(rows[i].sail.to_global(UP*2.1))

func tray(k: int) -> Rect2:
	return Rect2(808,210+59*k,411,51)

func button(k: int) -> Rect2:
	return Rect2(808+105*k,600,97,44)

func vane(game,i: int) -> Vector2:
	var p := cap(game,i)
	return Vector2(clampf(p.x,134,1146),clampf(p.y,220,568))

func ready(s) -> bool:
	return W.can_rig(s) and W.progress(s)>=W.SAIL_AT-1e-9

const WINCH := Vector2(856,156)

func direction(s) -> Vector2:
	if W.can_rig(s): return Vector2.from_angle(W.bearing(W.count(s)))
	if W.can_shift(s): return Vector2.DOWN if W.high(s) else Vector2.UP
	return Vector2.ZERO

func winch(h,s,rpm: float):
	var id := W.count(s)
	var dir := direction(s)
	var tip := "Sail set   •   Wind at 10%"
	var tint: Color = h.MINT
	if W.can_rig(s):
		tip = "Drag gold to teal   •   −65% lift load" if ready(s) else "Drag gold to teal   •   Set sail for 10%"
		if held==15:
			var force := W.work(s)
			tip = "Lift load   •   %.1f → %.1f N·m"%[force,force*.35]
	elif W.can_shift(s):
		var t := W.times(s)
		var faster := t.y>0 and (t.x<0 or t.y<t.x)
		if not faster: tint = h.FAINT
		var move := "Down to 1×" if W.high(s) else "Up to 2×"
		if not s.couplings[4]: tip = "Reconnect the drive"
		elif t.y<0: tip = move+" would stall"
		elif t.x<0: tip = move+" to restart"
		elif not faster: tip = "Keep %d×   •   %ds vs %ds"%[2 if W.high(s) else 1,t.x,t.y]
		else: tip = "%s   •   %ds → %ds"%[move,t.x,t.y]
	elif s.fleet.wind.trim: tip = "Wind assist   •   2× hoist at 45%"
	var u := W.progress(s)
	var label := "Lift %d   •   %d%%   [V]"%[id+1,u*100.]
	if rpm>0. and dir==Vector2.ZERO:
		var goal := W.SHIFT_AT if s.fleet.wind.trim else W.SAIL_AT
		var remaining: float = (goal-u)*(s.fleet.hive.stop-s.fleet.hive.start)
		var delay := maxi(1,ceili(remaining*60./(TAU*rpm)))
		tip = "Fast hoist at 45%" if s.fleet.wind.trim else "Sail set for 10%"
		if s.fleet.wind.trim and W.automatic(s): tip = "Cam checks 2× at 45%"
		tip += "   •   ~%ds"%delay
		if held in [15,16]: tip = "Hold for the teal arrow"
	if W.unlocked(s) and (held==17 or cam_rect(h.game).has_point(h.mouse)):
		tip = "Tap to remove hoist cam" if W.automatic(s) else "Trim first   •   2× at 45% if faster"
	h.label(920,142,label,18,h.WHITE,true)
	h.draw_rect(Rect2(920,153,298,5),h.EDGE)
	h.draw_rect(Rect2(920,153,298*u,5),tint)
	for mark in [W.SAIL_AT,W.SHIFT_AT]:
		h.draw_rect(Rect2(919+298*mark,150,2,11),h.GOLD if mark>u else h.WHITE)
	h.label(920,184,tip,16,tint,true)
	h.draw_circle(WINCH,43,h.INK)
	h.draw_circle(WINCH,43,h.EDGE,false,2,true)
	var dest := WINCH+dir*38.
	if dir!=Vector2.ZERO:
		h.game.north.arrow(h,WINCH,dest-dir*5,tint,false)
		h.draw_circle(dest,6,tint)
	h.cog(WINCH,16,h.GOLD if dir!=Vector2.ZERO else h.FAINT)
	if W.rigged(s):
		var wind := Vector2.from_angle(W.bearing(id))
		h.draw_line(WINCH+wind*17,WINCH+wind*36,h.MINT,3,true)
		h.draw_circle(WINCH+wind*36,6,h.MINT,false,3,true)
	if held in [15,16] and trimming==id:
		var p: Vector2 = WINCH+(h.game.north.pointer-grip).limit_length(41.)
		h.draw_line(WINCH,p,h.GOLD,4,true)
		h.draw_circle(p,6,h.GOLD)

func slot_at(game,p: Vector2,radius: float) -> int:
	var i := W.next(game.state)
	if i>=W.SIZE: return -1
	var nearest := -1
	for j in W.PLAN[i][0]:
		var d := point(game,i,j).distance_to(p)
		if d<radius:
			radius = d
			nearest = j
	return nearest

func hover_pair(game,p: Vector2):
	var j := slot_at(game,p,57.)
	if reversing:
		if p.distance_to(pressed_at)<=12.: return
		reversing = false
		socket = -1
		preview = []
	if j==socket: return
	socket = j
	preview = W.trial(game.state,j,held,source)

# Keep the cam opposite the active hub so it never hides a trim target.
func cam_rect(game) -> Rect2:
	if not wide: return Rect2(1101,115,130,34)
	var left := W.active(game.state) and vane(game,W.count(game.state)).x>=640
	return Rect2(40 if left else 890,109,350,68)

func all_set(s) -> bool:
	var w: Dictionary = s.fleet.wind
	return W.active(s) and not W.can_rig(s) and w.get("sails",[]).size()==w.orders.size()-1

func draw_cam(h):
	var game = h.game
	var s = game.state
	if not W.unlocked(s): return
	var r := cam_rect(game)
	var on := W.automatic(s)
	var tint: Color = h.MINT if on else h.GOLD
	var pos := r.position
	var x := pos.x
	var y := pos.y
	var hover := r.has_point(h.mouse) or held==17
	h.panel(x,y,r.size.x,r.size.y,h.INK,h.WHITE if hover else tint,12)
	var label := "Cam on" if on else "Fit cam"
	if wide:
		label = "Hoist cam   •   Tap to remove" if on else "Fit hoist cam   •   Tap or drag to hub"
		if W.count(s)==W.CAM_UNLOCK and not on: label = "New hoist cam   •   Tap to fit"
		var hint_text := "After trim   •   2× at 45% if faster"
		if on and W.next(s)==W.SIZE and all_set(s):
			hint_text = "Wind at 10%   •   Faster drum at 45%"
		h.label(x,y+53,hint_text,16,h.WHITE,false,r.size.x)
	h.cog(pos+Vector2(20,18),12,tint)
	h.label(x+34,y+23,label,16,tint,true,r.size.x-38)
	if held==17 and W.active(s) and not on:
		var target := vane(game,W.count(s)) if wide else WINCH
		h.ring(target,35,h.GOLD)
		h.cog(game.north.pointer,15,h.GOLD)

const FEED := 19
const REMOVE := 20

func pipe_box(game) -> Rect2:
	return Rect2(cam_rect(game).position.x,192,350,148)

func pipe_center(game,rank: int) -> Vector2:
	return pipe_box(game).position+Vector2(91+168*rank,88)

func pipe_at(game,p: Vector2) -> int:
	for rank in 2:
		if p.distance_to(pipe_center(game,rank))<=44: return rank
	return -1

func feed_hit(game,p: Vector2) -> bool:
	var s = game.state
	if not wide or not W.preparing(s): return false
	var stops: Array = s.fleet.wind.get("stops",[])
	if pipe_box(game).has_point(p):
		source = pipe_at(game,p)
		if source>=0 and source==stops.size()-1: held = REMOVE
		return true
	for tower in [W.count(s)-2,W.count(s)-4]:
		if p.distance_to(cap(game,tower))<=39:
			if tower not in stops:
				held = FEED
				source = tower
			return true
	return false

func draw_feeds(h) -> String:
	var game = h.game
	var s = game.state
	var w: Dictionary = s.fleet.wind
	var stops: Array = w.get("stops",[])
	var r := pipe_box(game)
	var p: Vector2 = game.north.pointer
	var dest := pipe_at(game,p)
	var help := "Drag a rotor to Bass   •   Numbers show air per turn"
	if stops: help = "Reed follows Bass   •   Tap Bass to undo"
	if stops.size()==2: help = "Bass and Reed set   •   Tap Reed to undo"
	var caption := "Windglass   •   Drag a rotor to Bass"
	if stops: caption = "Drag a second rotor to Reed"
	if stops.size()==2: caption = "Windglass   •   Starts after tower 18"
	if held==REMOVE and dest==source: caption = "Tap to remove "+s.Organ.RANK[dest]
	if held==FEED:
		var rate := W.ratio(w.built[source].path)
		var rank := dest if dest>=0 else mini(stops.size(),1)
		caption = "%.2f air / turn   •   %.2f N·m at pump"%[rate,rate*s.Organ.LOAD[rank]]
		help = "Drag to Bass first" if not stops else "Choose Bass or Reed   •   Release away to cancel"
		if dest>=0 and dest<=stops.size():
			help = "Release to %s %s   •   %.1f turns to fill"%["replace" if dest<stops.size() else "set",s.Organ.RANK[dest],s.Organ.SCORE[dest][dest]/rate]
	h.panel(r.position.x,r.position.y,r.size.x,r.size.y,h.INK,h.EDGE,15)
	h.label(r.position.x,r.position.y+25,caption,16,h.WHITE,true,r.size.x)
	if held==FEED:
		var a := cap(game,source)
		if a.distance_to(p)>45:
			var end := p
			if dest>=0:
				var c := pipe_center(game,dest)
				end = c+c.direction_to(a)*45
			game.north.arrow(h,a+a.direction_to(end)*36,end,h.GOLD,false)
	for rank in 2:
		var c := pipe_center(game,rank)
		var filled := rank<stops.size()
		var tint: Color = h.GOLD if filled else h.MINT if rank<=stops.size() else h.FAINT
		var hover := dest==rank and held==FEED and rank<=stops.size()
		h.draw_circle(c,44,h.PANEL)
		h.draw_circle(c,44,tint,false,5 if hover else 2,true)
		var label: String = s.Organ.RANK[rank]
		if filled: label += " %d"%(stops[rank]+1)
		h.label(c.x-40,c.y-4,label,16,tint,true,80)
		var value: String = "%.2f"%W.ratio(w.built[stops[rank]].path) if filled else game.north.organ.note(rank,rank)
		h.label(c.x-40,c.y+19,value,17,tint,true,80)
	for tower in [W.count(s)-2,W.count(s)-4]:
		var a := cap(game,tower)
		var picked: bool = tower in stops
		var tint: Color = h.GOLD if picked else h.MINT
		h.draw_circle(a,34,h.INK)
		h.draw_circle(a,34,tint,false,3,true)
		h.label(a.x-35,a.y+6,s.Organ.RANK[stops.find(tower)] if picked else "%.2f"%W.ratio(w.built[tower].path),17,tint,true,70)
	return help

func press(game,p: Vector2) -> bool:
	if not inside: return false
	held = -1
	source = -1
	reversing = false
	socket = -1
	preview = []
	if feed_hit(game,p): return true
	if W.unlocked(game.state) and cam_rect(game).has_point(p):
		held = 17
		trimming = W.count(game.state)
		return true
	if wide:
		if game.state.Organ.open(game.state) and game.north.RIDGE_LINK.has_point(p):
			held = 18
			return true
		trimming = W.count(game.state)
		held = 11
		if W.active(game.state) and vane(game,trimming).distance_to(p)<41:
			held = -1
			if W.can_rig(game.state): held = 12
			elif W.can_shift(game.state):
				held = 14
				outer = not W.high(game.state)
				grip = p
		return true
	for k in 4:
		if button(k).has_point(p):
			held = k+5
			return true
	var s = game.state
	if W.active(s) and WINCH.distance_to(p)<29.:
		if W.rigged(s): return true
		trimming = W.count(s)
		grip = p
		outer = not W.high(s)
		held = 16 if s.fleet.wind.trim else 15
		return true
	if W.active(s) and Rect2(794,116,438,79).has_point(p):
		held = 13
		return true
	if s.Organ.open(s) and game.north.organ.LINK.has_point(p):
		game.north.view_organ(game,false)
		return true
	if W.next(s)>=W.SIZE: return true
	for k in 5:
		if tray(k).has_point(p):
			held = k
			return true
	if Rect2(808,510,411,43).has_point(p): held = 9 if W.fault(index(s),s.fleet.wind.draft)!=0 else -1
	elif cap(game,index(s)).distance_to(p)<50:
		held = 10
		pressed_at = p
	elif s.fleet.wind.draft:
		var j := slot_at(game,p,36.)
		if j>=0 and j<s.fleet.wind.draft.size():
			if s.fleet.wind.draft.size()==1 and W.step(s.fleet.wind.draft[j])==1.: return true
			source = j
			held = s.fleet.wind.draft[j]
			if W.reverse_pair(held)!=held:
				pressed_at = p
				reversing = true
				socket = j
				preview = W.trial(s,j,W.reverse_pair(held))
	return true

func release(game,p: Vector2):
	var s = game.state
	var w: Dictionary = s.fleet.wind
	var i := index(s)
	var k := held
	held = -1
	if k in [FEED,REMOVE]:
		var rank := pipe_at(game,p)
		if k==REMOVE and rank!=source: return
		if W.prepare(s,source if k==FEED else -1,rank):
			if k==FEED: game.north.organ.sound(game,rank,rank,-5.)
			else: game.play_sound(game.SHIFT,-8.)
			game.save()
		return
	if k==18:
		if s.Organ.open(s) and game.north.RIDGE_LINK.has_point(p): game.north.view_organ(game,false)
		return
	if k==17:
		if trimming!=W.count(s): return
		var hub := vane(game,trimming) if wide else WINCH
		var fit := W.active(s) and not W.automatic(s) and hub.distance_to(p)<42
		if (fit or cam_rect(game).has_point(p)) and W.toggle_cam(s):
			game.play_sound(game.LATCH,-6.)
			game.save()
		return
	if k==13:
		game.north.view_gale(game,true)
		return
	if k in [14,16]:
		var delta := p-grip
		if wide!=(k==14): return
		var vertical := delta.y*(-1 if outer else 1)
		if vertical>=(55 if wide else 25) and absf(delta.x)<vertical*.7 and W.shift(s,trimming,outer):
			heard_fast = outer
			game.play_sound(game.SHIFT,-7.)
			game.save()
		return
	if k in [12,15]:
		if wide!=(k==12) or not W.can_rig(s) or trimming!=W.count(s): return
		var v := p-(vane(game,trimming) if wide else grip)
		if v.length()>=(60 if wide else 25) and W.rig(s,trimming,v.angle()):
			game.play_sound(game.LATCH,-6.)
			game.save()
		return
	if k==11:
		game.north.view_gale(game,false)
		return
	if k in range(5):
		preview = []
		var dest := slot_at(game,p,57.)
		if reversing and dest==source and pressed_at.distance_to(p)<=12.:
			k = W.reverse_pair(k)
			source = -1
		reversing = false
		if W.fit(s,dest,k,source):
			game.play_sound(game.SEAT,-7.)
			hint = -1
			game.save()
		return
	elif k in range(5,9):
		if not button(k-5).has_point(p): return
		if k==8: s.Honey.allocate(s,0)
		else:
			if s.Honey.shifting(s): s.Honey.allocate(s,0)
			s.Honey.shift(s,k-5)
		game.play_sound(game.SHIFT,-8.)
		game.save()
	elif k==9:
		var move := W.repair(i,w.draft)
		hint = move.x*5+move.y if move.x>=0 else -1
		swap_hint = move.z
	elif k==10:
		var pull := p-pressed_at
		var rig := W.automatic(s) and pull.length()>=20.
		if rig:
			if not aligned(i,pull): return
		elif cap(game,i).distance_to(p)>=50: return
		if not W.submit(s,rig): return
		hint = -1
		game.play_sound(game.LATCH,-5.)
		game.save()
		# Once every remaining sail is set, follow the active drum instead
		# of leaving the camera on the last rotor waiting in the queue.
		var follow := rig and W.next(s)==W.SIZE and all_set(s)
		game.north.view_gale(game,follow)

func aligned(i: int,pull: Vector2) -> bool:
	return pull.length()>=30. and absf(angle_difference(pull.angle(),W.bearing(i)))<=.31

func overlay(h) -> Array:
	var game = h.game
	var s = game.state
	var w: Dictionary = s.fleet.wind
	var i := index(s)
	var done := W.count(s)
	var title := "Gale Reach   •   %d / 18 towers"%done
	var help := "Press V to inspect the ridge"
	if wide:
		if done==W.SIZE:
			var cue := "Use the towers’ air to play chords"
			if s.Organ.active(s) and s.Organ.count(s)<2:
				var rank: int = s.Organ.count(s)
				cue = "%s   •   %.1f air left"%[s.Organ.RANK[rank],s.Organ.remaining(s,rank)]
				if s.fleet.organ.next.has(1): cue += "   •   Reed next"
			elif s.Organ.count(s)==2 and not s.Organ.active(s):
				cue = "Bass and Reed voiced   •   Add Flute"
			game.north.ridge_link(h,"Windglass Hall   [U]",cue)
		draw_cam(h)
		if done==W.SIZE and s.Organ.active(s): return [title,"Open Windglass Hall to follow the pumps   •   U"]
		if not W.active(s): return [title,"Click or press V to return to the gear train"]
		var center := vane(game,done)
		var direction := Vector2.from_angle(W.bearing(done))
		var dest := center+direction*95.
		var p := cap(game,done)
		var ink: Color = h.MINT if w.trim else h.GOLD
		title = "Tower %d   •   %d%% raised"%[done+1,W.progress(s)*100.]
		help = "Wind assist   •   65% less lift torque   •   V to return" if w.trim else "The sail opens at 10%   •   V to return"
		h.draw_circle(p,19,ink,false,3,true)
		h.draw_line(p,center,ink,2,true)
		if W.can_shift(s):
			var high := W.high(s)
			var forecast := W.preview(s)
			var times := W.times(s)
			var now := times.x
			var after := times.y
			var text := "%d× %s   →   %d× %s   •   %.1f / %.1f N·m"%[2 if high else 1,"%d s"%now if now>0 else "Stall",1 if high else 2,"%d s"%after if after>0 else "Stall",forecast.x,forecast.y]
			var tint: Color = h.MINT if after>0 and (now<0 or after<now) else h.GOLD
			h.panel(430,109,420,48,h.INK,tint,14)
			h.label(430,140,text,18,tint,true,420)
			var dir := Vector2.DOWN if high else Vector2.UP
			var target := center+dir*85.
			game.north.arrow(h,center,target,tint)
			h.draw_circle(center,21,h.INK)
			h.cog(center,17,h.GOLD)
			h.draw_circle(target,23,h.INK)
			h.ring(target,23,tint)
			h.label(target.x-23,target.y+6,"1×" if high else "2×",18,tint,true,46)
			if held==14 and trimming==done:
				var tip: Vector2 = center+(game.north.pointer-grip).limit_length(85)
				h.draw_line(center,tip,h.GOLD,5,true)
				h.draw_circle(tip,9,h.GOLD)
			title += "   •   %d× hoist"%(2 if high else 1)
			help = "Pull down to halve lift load   •   V to return" if high else "Pull up for twice the travel and torque   •   V to return"
			if not s.couplings[4]: help = "Drive disconnected   •   V to return"
			elif after<=0: help = "Shift would stall   •   V to change gearing"
			elif high and now<0: help = "Stalled   •   Pull down to 1× to restart"
			elif now>0 and after>=now:
				help = "Keep %d×   •   No time saved by shifting"%(2 if high else 1)
				if after>now: help = "Keep %d×   •   About %d s faster"%[2 if high else 1,after-now]
		elif w.trim:
			help = "Wind assist   •   At 45% pull up for the fast hoist"
			if W.automatic(s): help = "Wind assist   •   Cam checks the fast hoist at 45%"
		elif W.rigged(s):
			help = "Sail set   •   Wind takes 65% of lift load at 10%   •   V to return"
		elif W.can_rig(s):
			help = "Drag gold to teal to trim the sail   •   V to return" if ready(s) else "Drag gold to teal now   •   Wind catches at 10%"
			game.north.arrow(h,center,dest,h.MINT)
			h.draw_circle(center,22,h.INK)
			h.cog(center,18,h.GOLD)
			h.draw_circle(dest,24,h.INK)
			h.ring(dest,24,h.MINT)
			for j in 3:
				var a := dest+direction.orthogonal()*(j-1)*8.
				h.draw_line(a-direction*11,a+direction*11,h.MINT,3,true)
			if held==12 and trimming==done:
				var tip: Vector2 = center+(game.north.pointer-center).limit_length(95)
				h.draw_line(center,tip,h.GOLD,5,true)
				h.draw_circle(tip,9,h.GOLD)
		if W.preparing(s):
			var instruction := draw_feeds(h)
			var safe: bool = s.couplings[4] and s.Honey.forecast(s,s.Honey.gear(s)).z>0.
			var needs_pull := W.can_rig(s) or (W.can_shift(s) and not W.high(s))
			if held==FEED or (held<0 and safe and not needs_pull): help = instruction
		return [title,help]
	h.panel(781,111,467,552,h.PANEL,h.EDGE,20)
	var speed: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
	if W.active(s): winch(h,s,speed.z)
	else:
		h.label(805,150,"Gale Reach",26,h.WHITE,true)
		var status := "Fit tower %d"%(i+1) if done<W.SIZE else "Sails deployed"
		if W.unlocked(s):
			h.label(805,181,status+("   •   Drag the rotor to set sail" if W.automatic(s) else "   •   Fit cam for automatic hoisting"),16,h.MINT)
		else: h.label(991,149,status,18,h.MINT,false,244)
	draw_cam(h)
	if W.next(s)<W.SIZE:
		var dragging := held in range(5)
		var trying := dragging and not preview.is_empty()
		var draft: Array = preview if trying else w.draft
		var spec: Array = W.PLAN[i]
		var error := W.fault(i,draft)
		var full: bool = draft.size()==spec[0]
		var tip := "Suggest a move" if hint<0 else "Fit the gold pair in slot %d"%(hint/5+1)
		var swap := hint>=0 and swap_hint>=0
		var flip: bool = hint>=0 and not swap and hint/5<w.draft.size() and W.reverse_pair(w.draft[hint/5])==hint%5
		if swap: tip = "Drag slot %d onto %d to swap"%[swap_hint+1,hint/5+1]
		if flip: tip = "Tap slot %d to flip its gears"%(hint/5+1)
		if not error:
			tip = "Rotor ×%.3f   •   %.1f N·m at drive"%[W.ratio(draft),W.ratio(draft)*spec[3]]
		if trying:
			if not full: tip = "Release to fit slot %d"%(socket+1)
			elif error<0: tip = "Outside target speed"
			elif error>0: tip = "Shaft %d exceeds %d N·m"%[error,spec[3+error]]
			else: tip = "Safe   •   Windglass +%.2f air / turn"%W.ratio(draft)
		for k in 5:
			var rect := tray(k)
			var a: int = W.TEETH[k]
			var ink: Color = h.GOLD if (held==k and source<0) or (hint>=0 and not swap and not flip and hint%5==k) else h.WHITE
			h.panel(rect.position.x,rect.position.y,411,51,h.INK,ink if ink==h.GOLD else h.EDGE,10)
			h.cog(rect.position+Vector2(56-a*.39,25),a*.39,h.CORAL)
			h.cog(rect.position+Vector2(56+(72-a)*.39,25),(72-a)*.39,h.GOLD)
			h.label(920,rect.position.y+32,"%d → %d"%[a,72-a],20,ink,true)
			h.label(1067,rect.position.y+32,"× %.3f"%W.step(k),18,ink,false,143)
		h.panel(808,510,411,43,h.INK,h.EDGE,12)
		var tone: Color = h.CORAL if trying and full and error else (h.GOLD if hint>=0 and not dragging else h.MINT)
		h.label(808,537,tip,17,tone,false,411)
		h.panel(41,111,706,104,h.PANEL,h.EDGE,19)
		h.label(62,150,"Tower %d   •   target ×%.2f–%.2f"%[i+1,spec[1],spec[2]],21,h.WHITE,true)
		h.label(489,150,("Preview" if trying else "Train")+" ×%.3f"%W.ratio(draft),19,h.MINT if not error else h.GOLD,false,238)
		var data := "Rotor %.1f N·m"%spec[3]
		if spec[0]==1:
			data += "    •    Speed = driver teeth ÷ driven teeth"
		for j in range(1,spec[0]):
			var load := "%.1f"%(spec[3]*W.ratio(draft,j)) if full else "–"
			if trying and full and w.draft.size()==spec[0]:
				var old := "%.1f"%(spec[3]*W.ratio(w.draft,j))
				if old!=load: load = old+" → "+load
			data += "    •    Shaft %d   %s / %d"%[j,load,spec[3+j]]
		h.label(62,187,data,17,h.CORAL if error>0 else h.FAINT)
		for j in spec[0]:
			var p := point(game,i,j)
			var color: Color = h.GOLD if hint>=0 and (j==hint/5 or j==swap_hint) else (h.MINT if j<=draft.size() else h.FAINT)
			if dragging and j==source: color = h.GOLD
			if trying and j==socket:
				color = tone
				h.draw_circle(p,33,color,false,3,true)
			h.draw_circle(p,25,h.INK)
			h.draw_circle(p,25,color,false,3,true)
			h.label(p.x-25,p.y+6,str(j+1),19,color,true,50)
			if j<draft.size():
				h.panel(p.x-42,p.y+38,84,32,h.INK,h.EDGE,8)
				h.label(p.x-42,p.y+60,"×%.2f"%W.step(draft[j]),16,h.WHITE,false,84)
		help = "Drag a pair onto slot %d   •   Start at the drive"%mini(spec[0],draft.size()+1)
		if full:
			if error<0: help = "Replace a pair to bring the train inside the target range"
			elif error: help = "Shaft %d needs ×%.2f or less after it   •   Try a smaller driver"%[error,spec[3+error]/spec[3]]
			elif w.orders.size()>=3: help = "Queue full   •   Wind assist active" if w.trim else "Queue full   •   Press V to trim sails"
			elif s.Honey.pending(s): help = "The bee is using this drive"
			else:
				var p := cap(game,i)
				h.draw_circle(p,46,h.INK,false,9,true)
				h.draw_circle(p,46,h.MINT,false,4,true)
				help = "Tap teal to %s   •   Windglass Hall +%.2f air / turn"%["queue" if w.orders else "lift",W.ratio(draft)]
				if W.automatic(s) and not dragging:
					var wind := Vector2.from_angle(W.bearing(i))
					h.draw_circle(p,18,h.INK)
					h.cog(p,14,h.GOLD)
					game.north.arrow(h,p+wind*16,p+wind*43,h.MINT,false)
					h.draw_circle(p+wind*45,6,h.MINT)
					help = "Drag along the arrow to set sail and "+("queue" if w.orders else "lift")+"   •   Tap to skip rigging"
					if held==10:
						var pull: Vector2 = game.north.pointer-pressed_at
						h.draw_line(p,p+pull.limit_length(46.),h.GOLD,4,true)
						if aligned(i,pull):
							help = "Release to set sail   •   Wind at 10%   •   Cam checks 2× at 45%"
						elif pull.length()>=20.: help = "Aim along the arrow or release to cancel"
		if not dragging and draft and error:
			title = "Tap a number to flip its pair" if draft.min()!=2 or draft.max()!=2 else "Equal gears keep the same speed"
			if draft.size()>1 and draft.min()!=draft.max(): title += "   •   Drag to swap"
		if hint>=0 and not dragging and error:
			var sample := W.trial(s,hint/5,hint%5,swap_hint)
			if sample:
				title = tip
				if swap:
					help = "Swap two pairs to redistribute torque without changing speed"
					if error>0 and W.ratio(draft,error)>W.ratio(sample,error):
						help = "Same speed   •   Shaft %d drops from %.1f to %.1f N·m"%[error,spec[3]*W.ratio(draft,error),spec[3]*W.ratio(sample,error)]
				elif flip:
					help = "Flipping exchanges driver and driven gears   •   ×%.3f → ×%.3f"%[W.ratio(draft),W.ratio(sample)]
				else: help = "Train speed   ×%.3f → ×%.3f   •   Drag to test the fit"%[W.ratio(draft),W.ratio(sample)]
		if trying:
			title = "Swap %d ↔ %d"%[source+1,socket+1] if source>=0 else "Fit slot %d"%(socket+1)
			help = "Release to fit   •   Move away to cancel"
			if full and error: help = "Release to keep testing   •   Move away to cancel"
			if reversing:
				title = "Flip slot %d   •   %d → %d teeth"%[source+1,72-W.TEETH[held],W.TEETH[held]]
				help = "Release to flip   •   Drag to another pair to swap" if draft.size()>1 else "Release to flip   •   Pull away to cancel"
		elif dragging:
			if source>=0: help = "Drag onto a fitted number to swap   •   Release elsewhere to cancel"
			var p: Vector2 = game.north.pointer
			h.cog(p-Vector2.RIGHT*W.TEETH[held]*.7,W.TEETH[held]*.7,h.CORAL)
			h.cog(p+Vector2.RIGHT*(72-W.TEETH[held])*.7,(72-W.TEETH[held])*.7,h.GOLD)
	else:
		h.label(800,316,"The ridge is turning" if done==W.SIZE else "All trains fitted",22,h.GOLD,true,429)
		h.label(800,365,"Press V for the panorama" if done==W.SIZE else "Press V to prepare Windglass Hall",17,h.WHITE,false,429)
		if done==W.SIZE:
			h.panel(804,411,417,95,h.INK,h.GOLD,15)
			h.label(804,468,"Windglass Hall   [U]",23,h.GOLD,true,417)
	var teach: bool = done==0 and not w.draft and w.orders.size()==1 and hint<0
	if W.active(s) and (teach or held in [15,16] or W.next(s)==W.SIZE or w.orders.size()>=3) and held not in range(5):
		if W.can_rig(s): help = "Drag the gold grip above the tray to teal   •   Cut lift load by 65%"
		elif W.rigged(s): help = "Sail set   •   Wind catches at 10%   •   V to inspect"
		elif W.can_shift(s):
			var t := W.times(s)
			if t.y>0 and (t.x<=0 or t.y<t.x):
				help = "Pull the gold grip "+("down to 1×" if W.high(s) else "up to 2×")+"   •   V to inspect"
			else: help = "Keep the %d× hoist   •   V to inspect"%(2 if W.high(s) else 1)
		elif w.trim and W.automatic(s): help = "Cam checks 2× at 45%   •   V to inspect"
		else: help = "Wind assist   •   At 45% pull the gold grip up for the fast hoist"
	if w.orders.size()>1:
		title += "   •   %d queued"%(w.orders.size()-1)
		if w.has("sails") and not w.draft: title += "   •   %d set for wind"%w.sails.size()
	h.label(800,585,"%.1f / %.1f N·m   •   %.1f rpm"%[speed.x,speed.y,speed.z],18,h.MINT if speed.z>0 else h.CORAL,false,428)
	for k in 4:
		var r := button(k)
		var on: bool = s.Honey.shifting(s) if k==3 else s.Honey.gear(s)==k
		var ink: Color = h.GOLD if on else h.WHITE
		h.panel(r.position.x,r.position.y,97,44,h.INK,h.GOLD if on else h.EDGE,10)
		h.label(r.position.x,r.position.y+28,["24 → 40","32 → 32","40 → 24","Auto"][k],16,ink,false,97)
	if speed.z<=0: help = "Stalled   •   Pull the gold grip down to 1×" if W.high(s) and W.preview(s).z>0. else "Stalled   •   Engage 24 → 40 and press 1 for Reduction"
	return [title,help]
