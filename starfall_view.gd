extends RefCounted
const S = preload("res://starfall.gd")
const M = preload("res://metalwork.gd")
const ENTRY := Rect2(56,425,174,45)
const HEIGHT := .64
const R := 1.19
const ELBOW := 22
var held := -1
var owner := -1
var seen := false
var preview := 0.
var landing := false
var grabbed := Vector2.ZERO
var cancelled := false
var near_handle := false
var lights: StandardMaterial3D

func glow() -> StandardMaterial3D:
	if not lights:
		lights = StandardMaterial3D.new()
		lights.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lights.vertex_color_use_as_albedo = true
		lights.vertex_color_is_srgb = true
	return lights

func mesh(v,key: int) -> Mesh:
	var m := M.new()
	if key==ELBOW:
		m.disk(.17,0.,.16,v.GOLD,12,false)
		m.disk(.105,.10,.04,Color("a0fcff"),12,false)
	elif key==14:
		m.bar(0,0.,1.,.18,0.,.08,Color("6efbf4"))
	elif key==13:
		m.disk(.055,-.32,.64,v.GOLD,8,false)
		m.disk(.375,.015,.13,Color("ffcf6a"),12,false)
		m.disk(.28,.11,.06,Color("e6ffff"),12,false)
	elif key==11:
		m.disk(.15,-.32,.32,v.GOLD,20,false)
		m.disk(1.43,-.10,.12,v.NAVY,48,false)
		m.ring(1.33,1.435,-.015,.05,v.GOLD,48)
		m.ring(.79,.83,-.026,.028,v.JADE,40)
		for k in 24:
			m.bar(k*TAU/24.,1.04 if k%3==0 else 1.19,1.32,.05,-.02,.04,v.PALE)
	else:
		m.disk(.22,.075,.13,v.GOLD,20,false)
		m.disk(.13,.16,.04,v.JADE,16,false)
		m.bar(0,.21,1.19,.114,.055,.074,v.PALE)
		var first := m.vertices.size()
		m.disk(.16,.115,.06,v.GOLD,12,false)
		m.disk(.112,.16,.04,Color("67faff"),12,false)
		v.shift(m,first,Vector3.BACK*R)
	return m.bake()

func hub(v,start: Vector3,j: int) -> Vector3:
	return start+Vector3((j+1)*v.PITCH,(j+1)*v.STEP+HEIGHT,0.)

func beam(v,c,a: Vector3,b: Vector3):
	var z := b-a
	var x := Vector3.UP.cross(z).normalized()
	v.add(c,14,Transform3D(Basis(x,z.cross(x).normalized(),z),a))

# Reserve clearance for the central spindle even before Aurora unlocks.
# An offset ferrule keeps the beam on the same slope past the shaft.
func connect_tips(v,c,a: Vector3,b: Vector3,axis: Vector3):
	var z := b-a
	var flat := Vector2(z.x,z.z)
	var t := clampf(Vector2(axis.x-a.x,axis.z-a.z).dot(flat)/flat.length_squared(),0.,1.)
	var near := a.lerp(b,t)
	var offset := Vector3(near.x-axis.x,0.,near.z-axis.z)
	if offset.length()>=.25:
		beam(v,c,a,b)
		return
	var side := offset.normalized() if offset.length()>.001 else Vector3.UP.cross(z).normalized()
	var corner := near-offset+side*.46
	beam(v,c,a,corner)
	beam(v,c,corner,b)
	v.add(c,ELBOW,Transform3D(Basis.IDENTITY,corner))

func build(v,c,s,i: int,start: Vector3,overview: bool):
	var d: Dictionary = s.fleet.beacons.high.get("sky",{})
	if not d or (i>=d.maps.size() and not (d.inside and d.has("angles") and i==d.maps.size())): return
	var previous := Vector3.ZERO
	for j in 5:
		var pos := hub(v,start,j)
		v.add(c,11,Transform3D(Basis.IDENTITY,pos))
		var angle: float = d.maps[i][j] if i<d.maps.size() else d.angles[j]
		v.add(c,12,Transform3D(Basis(Vector3.UP,angle),pos))
		# Light pipes clear the stepped clock faces. End each beam inside
		# its lantern so that the caps hide the joints from every angle.
		if overview and i<d.maps.size():
			var tip := pos+Vector3(sin(angle)*R,.82,cos(angle)*R)
			v.add(c,13,Transform3D(Basis.IDENTITY,tip))
			if j:
				connect_tips(v,c,previous,tip,hub(v,start,2))
			previous = tip

func point(v,g,j: int,a: float,r := R) -> Vector2:
	var p := hub(v,v.origin,j)+Vector3(sin(a)*r,.16,cos(a)*r)
	return g.screen_point(v.root.to_global(p))

func aim(v,g,j: int,p: Vector2) -> float:
	var mid := point(v,g,j,0.,0.)
	var plane := Transform2D(point(v,g,j,PI/2)-mid,point(v,g,j,0.)-mid,mid)
	var u := plane.affine_inverse()*p
	return atan2(u.x,u.y)

func pose(v,s):
	var h: Dictionary = s.fleet.beacons.high
	var d: Dictionary = h.sky
	if h.at<d.maps.size(): return
	var progress: float = s.Beacons.High.progress(s)
	for j in 5:
		var a: float = d.angles[j]+S.travel(d,j)*progress
		if held==j and owner==h.at: a = preview
		v.groups[12].set_instance_transform(5*h.at+j,Transform3D(Basis(Vector3.UP,a),hub(v,v.origin,j)))

func option(k: int) -> Rect2:
	return Rect2(73+157*k,577,145,56)

func press(v,g,p: Vector2):
	held = -1
	var s = g.state
	owner = s.fleet.beacons.high.at
	if s.Beacons.High.active(s): return
	if v.BACK.has_point(p): held = 10
	elif v.CLUTCH.has_point(p): held = 11
	elif owner==S.count(s):
		for k in S.choices(owner):
			if option(k).has_point(p): held = 20+k
		for j in 5:
			if j!=S.fixed(owner) and point(v,g,j,0.,0.).distance_to(p)<53:
				held = j
				var d: Dictionary = s.fleet.beacons.high.sky
				preview = d.angles[j]
				grabbed = p
				cancelled = false
				var hand_distance := point(v,g,j,preview).distance_to(p)
				var ring_distance := point(v,g,j,preview+S.travel(d,j)).distance_to(p)
				near_handle = minf(hand_distance,ring_distance)<=16
				landing = near_handle and ring_distance<hand_distance

# Update before the next 3D pose, even if the HUD has not drawn yet.
func drag(v,g,p: Vector2):
	if held not in range(5): return
	var data: Dictionary = g.state.fleet.beacons.high
	if data.at!=owner or owner!=data.sky.maps.size(): return
	var d: Dictionary = data.sky
	var radius := point(v,g,held,0.,0.).distance_to(p)
	cancelled = radius<8 or radius>93
	if cancelled or (near_handle and p.distance_to(grabbed)<2.):
		preview = d.angles[held]
		return
	var a := aim(v,g,held,p)
	if landing: a -= S.travel(d,held)
	preview = S.snap(d,owner,held,a)

func release(v,g,p: Vector2):
	drag(v,g,p)
	var pick := held
	held = -1
	var s = g.state
	if owner!=s.fleet.beacons.high.at or s.Beacons.High.active(s): return
	if pick==10 and v.BACK.has_point(p) and S.leave(s):
		v.visit(g,owner)
	elif pick==11 and v.CLUTCH.has_point(p):
		if owner<S.count(s):
			if S.count(s)==S.SIZE:
				if S.Aurora.enter(s): g.north.view_rail(g,-13)
			elif S.enter(s): g.north.view_rail(g,-13)
		elif S.start(s):
			seen = true
			g.play_sound(g.LATCH,-8.)
	elif pick>=20 and option(pick-20).has_point(p):
		if S.select(s,pick-20): g.play_sound(g.LATCH,-10.,p.x)
	elif pick in range(5):
		if cancelled or is_equal_approx(preview,s.fleet.beacons.high.sky.angles[pick]): return
		if S.set_hand(s,pick,preview): g.play_sound(g.SEAT,-10.,p.x)
	else: return
	g.save()

func tick(g):
	if g.state.Beacons.High.active(g.state): seen = true
	elif seen:
		seen = false
		g.play_sound(g.BELL,-8.)
		g.save()

func overlay(v,c,h) -> Array:
	var g = h.game
	var s = g.state
	var high = s.Beacons.High
	var data: Dictionary = s.fleet.beacons.high
	var d: Dictionary = data.sky
	var i: int = data.at
	var done: bool = i<d.maps.size()
	var live: bool = high.active(s)
	var fixed := S.fixed(i)
	var editing := held in range(5) and not done and not live
	var aligned := 5 if done else S.matches(d,i)
	var on_star := false
	if editing:
		on_star = absf(angle_difference(preview+S.travel(d,held),S.star(i,held)))<.00001
		aligned += int(on_star)-int(S.aligned(d,i,held))
	var ready := aligned==5 and not editing
	var previous := Vector2.ZERO
	var connected := false
	var title := "Set the hands so all five lights land on their stars"
	var tip := "Drag a hand or pull its hollow ring to the star"
	var subtitle := "Match each hollow ring to a gold star"
	var label := "Aligned   •   %d / 5"%aligned if not done else ""
	if fixed>=0:
		title = "Match the fixed hand first   •   Then set the others"
		subtitle = "Choose a stroke that lands the fixed hand on its star"
	if not done:
		for k in S.choices(i):
			var r := option(k)
			var col: Color = h.MINT if k==d.stroke else h.GOLD
			h.panel(r.position.x,r.position.y,r.size.x,r.size.y,h.INK,col,12)
			h.label(r.position.x,r.position.y+35,"1 turn" if k==0 else "%.2f turns"%S.STROKES[k],18,col,true,r.size.x)
		var drive: Vector3 = s.Rain.forecast(s,0. if live else S.load_for(s))
		h.panel(710,577,191,56,h.INK,h.EDGE,12)
		h.label(710,599,"Load / capacity",15,h.FAINT,true,191)
		h.label(710,622,"%.1f / %.1f N·m"%[drive.x,drive.y],17,h.MINT if drive.z>0 else h.GOLD,true,191)
		if editing:
			tip = "Release to set" if on_star else "Guide the ring to its star"
			if cancelled: tip = "Release to cancel   •   Return to the dial to keep adjusting"
		if ready:
			label = "Engage   •   +650 trade"
			tip = "All five aligned   •   Engage the sleeves"
		if live:
			title = "Tracking the input shaft"
			subtitle = "Each hand follows the gear beneath it"
			label = "Turning   •   %d%%"%(100*high.progress(s))
			tip = "Sleeves engaged" if s.speed>0 else "Stalled   •   Shift to reduction"
	else:
		title = "All 25 constellations lit" if d.maps.size()==S.SIZE else "Constellation %d lit"%(i+1)
		label = "Aurora" if d.maps.size()==S.SIZE else "Next map"
		subtitle = "Sleeves released   •   +650 trade"
		tip = "The stars stay lit above the working shafts"
	c.button(h,v.BACK,"High Line",not live)
	c.button(h,v.CLUTCH,label,ready and not live)
	h.panel(253,112,774,69,h.INK,h.EDGE,14)
	h.label(263,140,title,21,h.WHITE,true,754)
	h.label(263,166,subtitle,16,h.GOLD,true,754)
	for j in 5:
		var mid := point(v,g,j,0.,0.)
		var target := point(v,g,j,S.star(i,j))
		var match_star: bool = done or S.aligned(d,i,j)
		if editing and held==j:
			match_star = on_star
			if not cancelled:
				var end := point(v,g,j,preview+S.travel(d,j))
				var start := point(v,g,j,preview)
				if start.distance_to(end)>25:
					h.draw_dashed_line(start,end,Color(h.WHITE,.75),2.,5.,true,true)
		if j and connected and match_star and not live:
			h.draw_line(previous,target,Color(h.MINT,.18),7.,true)
			h.draw_line(previous,target,h.MINT,1.5,true)
		connected = match_star
		if done:
			h.draw_circle(target,20,Color(h.MINT,.14))
			h.draw_circle(target,14,Color(h.MINT,.30))
		previous = target
		h.draw_circle(target,10,h.INK)
		h.label(target.x-15,target.y+6,"★",18,h.MINT if match_star else h.GOLD,true,30)
		if done: continue
		if live:
			var current := point(v,g,j,d.angles[j]+S.travel(d,j)*high.progress(s))
			h.draw_circle(current,9,Color(h.MINT,.26))
			h.draw_circle(current,4,h.WHITE)
		if not live:
			var a: float = preview if held==j else d.angles[j]
			var ghost := point(v,g,j,a+S.travel(d,j))
			h.ring(ghost,12,h.MINT if match_star else h.WHITE)
		var col: Color = h.MINT if match_star else h.GOLD
		h.panel(mid.x-52,mid.y-99,104,31,h.INK,col,10)
		var turns := S.travel(d,j)/TAU
		var direction := "CCW" if turns>0 else "CW"
		h.label(mid.x-52,mid.y-78,"Fixed" if fixed==j else "%.2f %s"%[absf(turns),direction],15,col,true,104)
	return ["Starfall   •   %d / 25 maps"%d.maps.size(),tip]
