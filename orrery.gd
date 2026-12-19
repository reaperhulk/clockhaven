extends RefCounted
const E = preload("res://ephemeris.gd")
const M = preload("res://metalwork.gd")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const HUB := Vector3(-.4,0,-35.2)
const R := [3.53,5.19,6.86]
const NAMES := ["Ember","Tide","Iris"]
const COLORS := ["f47549","31deda","b28bff"]
const GOLD := "efbb64"
const BLUE := "113044"
const LINK := Rect2(810,240,410,80)
var root: Node3D
var fixed := []
var drive_phase := 0.
var reduction := []
var pinions := []
var gears := []
var arms := []
var stars := []
var inside := false
var side := false
var held := -1
var mask := 0

func radial(t: float) -> Vector3:
	return Vector3(sin(t),0.,cos(t))

func planet(c,parent,p: Vector3,r: float,paint: String):
	var body := M.new()
	var profile := []
	for i in 25:
		var t := PI*(i/24.-.5)
		var tint := Color(paint).darkened(.17 if i%7<2 else 0.)
		if i in [4,11,13,20]: tint = Color(GOLD)
		if i in [2,3,12,21,22]: tint = Color(BLUE)
		profile.append([cos(t)*r,sin(t)*r,tint])
	body.shell(profile,32)
	body.ring(r*.996,r*1.08,0,.037,Color(GOLD),36)
	body.attach(parent,c.metal).position = p
	c.drum(parent,p+UP*r,.10,.16,GOLD,.063,12)
	c.drum(parent,p+UP*(r+.10),.079,.063,"54ebed",.044,10)

# Plot the three phase offsets into a narrow sector of the brass sky.
func constellation(c,i: int):
	var mark = c.group(root,Vector3.ZERO)
	var beta := (i+.5)*TAU/24.
	var sky := M.new(true)
	var last := Vector3.ZERO
	for j in 5:
		var d: float = float(E.SKY[i][j%3])/E.PERIOD[j%3]
		var r := 5.56+.96*(d if j<3 else 1.-d)
		var pos := radial(beta+.047*(j-2))*r+UP*.82
		if j:
			var side := (pos-last).cross(UP).normalized()*.021
			sky.quad(last+side,last-side,pos-side,pos+side,Color(GOLD))
		for ray in 4:
			var v := radial(beta+ray*PI/2)
			var w := v.cross(UP)
			var reach := .102 if j==2 else .067
			var tip := pos+UP*.006
			sky.quad(tip,tip-w*.023+v*.023,tip+v*reach,tip+w*.023+v*.023,Color("fff6ba"))
		last = pos
	sky.attach(mark,c.metal)
	stars.append(mark)

func plate(c):
	var body = c.group(root,Vector3.ZERO)
	var plate := M.new()
	plate.ring(0,7.79,.55,.44,Color(BLUE),128)
	plate.ring(7.46,7.78,.79,.14,Color(GOLD),128)
	plate.ring(7.83,8.04,.29,.31,Color("b56940"),128)
	plate.ring(7.59,7.95,.39,.12,Color(GOLD),128)
	plate.ring(6.71,7.57,.01,.74,Color("1b5960"),96)
	plate.ring(6.82,7.64,-.42,.14,Color(GOLD),96)
	for j in 3:
		for d in [-1,1]:
			var r: float = R[j]+d*.068
			plate.ring(r-.02,r+.02,.795,.043,Color(COLORS[j]),128)
		for i in E.PERIOD[j]:
			plate.bar(TAU*i/E.PERIOD[j],R[j]-.2,R[j]+.2,.064,.84,.055,Color(GOLD))
	for i in 144:
		var theta := TAU*i/144
		plate.bar(theta,7.15 if i%6==0 else 7.31,7.44,.047,.813,.045,Color(GOLD))
	for i in 96:
		var theta := TAU*i/96
		plate.bar(theta,4.14,4.51 if i%4==0 else 4.32,.033,.80,.03,Color("448484"))
	for r in [4.06,4.61,5.41,6.65]:
		plate.ring(r,r+.022,.79,.022,Color("8a7345"),128)
	plate.attach(body,c.metal)
	for i in 24:
		var p := radial(i*TAU/24)*7.635
		c.drum(body,p+UP*.908,.17,.12,BLUE,.18,8)
		constellation(c,i)
		c.drum(stars[i],p+UP*1.,.143,.124,"54ebed",.095,8)
		c.drum(body,p-UP*.30,.15,.58,GOLD,.086,8)
	for dx in [0.,3.,6.]:
		c.drum(body,-X*dx+UP*.99,.37,.43,GOLD,.32,24)
	preload("res://batch.gd").bake(body,false,c.metal)

func build(map):
	var c = map.city
	root = c.group(map,Vector3.ZERO)
	plate(c)
	for j in 3:
		var p := -X*6+UP*1.42+Z*(3.2*(2-j))
		fixed.append(map.wheel(root,p,32,c.BRASS if j%2 else c.COPPER))
		if j!=2: c.drum(root,p-UP*.47,.32,.55,BLUE,.32)
	c.box(root,Vector3(-6,.47,7.85),Vector3(.64,.32,3.6),BLUE)
	for j in 2:
		reduction.append(map.wheel(root,Vector3(-6+3*j,2.16,0),12 if not j else 48,c.BRASS if j else c.COPPER))
	c.drum(root,Vector3(-6,1.79,0),.105,.70,GOLD)
	c.drum(root,Vector3(-3,1.47,0),.204,1.35,BLUE)
	c.drum(root,Vector3(-3,3.21,0),.109,2.36,GOLD)
	c.drum(root,UP*1.93,.36,1.43,BLUE)
	for j in 3:
		var k: int = E.TEETH[j]
		var level := 2.90+.72*j
		pinions.append(map.wheel(root,Vector3(-3,level,0),k,c.COPPER))
		var wheel = c.group(root,UP*level)
		var mesh = c.castings(.05*(60-k),60-k,map.N.FACE,c.BRASS,true,true,[0.,.118,.227][j])[0]
		c.mount_casting(wheel,mesh)
		gears.append(wheel)
		# Nested sleeves put the fastest, innermost arm above the other
		# two. The planet posts stand outside every higher arm's sweep.
		var y := 5.84-.36*j
		var arm = c.group(root,UP*y)
		arms.append(arm)
		var arbor := M.new()
		var bore: float = [0.,.119,.23][j]
		var width: float = [.086,.19,.325][j]
		arbor.ring(bore,width,(level-y)*.5,y-level-.24,Color(GOLD),32)
		arbor.ring(bore,.42,-.025,.215,Color(BLUE),32)
		arbor.ring(bore,.39,.105,.053,Color(GOLD),32)
		arbor.bar(0.,.36,R[j],.165,0.,.14,Color(GOLD))
		arbor.bar(0.,.58,R[j]-.25,.075,.086,.04,Color(COLORS[j]))
		arbor.attach(arm,c.metal)
		var p: Vector3 = Z*R[j]
		c.drum(arm,p,.273,.218,BLUE,.24)
		c.drum(arm,p+UP*((6.66-y)*.5),.106,6.66-y,GOLD)
		planet(c,arm,p+UP*(6.66-y),.482+.055*j,COLORS[j])
	planet(c,arms[0],UP*.913,.82,"f5b346")

func sync(map,s):
	if not E.open(s):
		if root: root.hide()
		return
	if not root: build(map)
	E.init(s)
	root.position = map.arcade.root.position+HUB
	root.show()
	# Preserve full revolutions through the reduction.
	var a: float = map.arcade.drive_phase
	for wheel in fixed:
		a = map.city.mesh_phase(PI,a,32,32)
		wheel.rotation.y = fmod(a,TAU)
	drive_phase = a
	reduction[0].rotation.y = fmod(a,TAU)
	a = map.city.mesh_phase(PI/2,a,12,48)
	reduction[1].rotation.y = fmod(a,TAU)
	for j in 3:
		var k: int = E.TEETH[j]
		pinions[j].rotation.y = fmod(a,TAU)
		gears[j].rotation.y = fmod(map.city.mesh_phase(PI/2,a,k,60-k),TAU)
		arms[j].rotation.y = -E.angle(s,j)
	for i in 24: stars[i].visible = i<E.count(s)

func center(game) -> Vector2:
	return game.screen_point(root.global_position+UP*6.66)

func point(game,i: int,t: float) -> Vector2:
	return game.screen_point(root.global_position+UP*6.66+R[i]*radial(-t))

func moon(game,i: int) -> Vector2:
	return point(game,i,E.angle(game.state,i))

func badge(game,at: Vector2) -> Vector2:
	return at+center(game).direction_to(at).orthogonal()*31.

func notch(game,k: int) -> Vector2:
	return center(game)+Vector2.UP.rotated(PI*.5*k)*79

func brake(i: int) -> Rect2:
	return Rect2(1102,225+i*66,113,50)

func cog(i: int) -> Rect2:
	return Rect2(800+107*i,585,100,50)

func detent(game,p: Vector2) -> int:
	for k in 4:
		if notch(game,k).distance_to(p)<34: return k
	return -1

func press(game,p: Vector2) -> bool:
	if not inside: return false
	var s = game.state
	held = -1
	if side:
		held = 20
		return true
	if s.Ice.open(s) and game.north.ice.LINK.has_point(p):
		held = 21
		return true
	for i in 4:
		if cog(i).has_point(p):
			held = i+10
			return true
	if E.active(s):
		for j in 3:
			var at := moon(game,j)
			if at.distance_to(p)>=38 and (E.join_in(s,j)<=1e-6 or badge(game,at).distance_to(p)>14): continue
			if E.catch_moon(s,j) or E.queue(s,j):
				game.play_sound(game.LATCH if s.fleet.atlas.mask&(1<<j) else game.SEAT,-8.,p.x)
				game.save()
				break
		return true
	if E.count(s)==24 or s.Honey.pending(s): return true
	for i in 3:
		if brake(i).has_point(p):
			held = 4+i
			return true
		if moon(game,i).distance_to(p)<32 and E.gap(s,i):
			held = i
			return true
	if mask and center(game).distance_to(p)<42: held = 3
	return true

func release(game,p: Vector2):
	var i := held
	held = -1
	var s = game.state
	if i==21:
		if game.north.ice.LINK.has_point(p): game.north.view_ice(game,false)
		return
	if i==20:
		game.north.view_atlas(game,false)
		return
	if i>=10:
		var k := i-10
		if not cog(k).has_point(p): return
		if k==3:
			if not s.Honey.allocate(s,0): return
		else:
			if s.Honey.shifting(s): s.Honey.allocate(s,0)
			s.Honey.shift(s,k)
	elif i>=4:
		if not brake(i-4).has_point(p) or not E.brake(s,i-4): return
	elif i==3:
		var k := detent(game,p)
		if k<0 or not E.start(s,mask,E.STEPS[k]): return
		mask = 0
		game.play_sound(game.LATCH,-5.)
		game.save()
		return
	elif i>=0 and p.distance_to(moon(game,i))<36:
		mask ^= 1<<i
		game.play_sound(game.SEAT,-9.)
		return
	else: return
	game.play_sound(game.SHIFT,-6.)
	game.save()

func overlay(h) -> Array:
	var game = h.game
	var s = game.state
	var a: Dictionary = s.fleet.atlas
	var busy := E.active(s)
	var title := "Star Atlas   •   %d / 24 alignments"%a.chart
	if side: return [title,"Click the orrery or press V to return"]
	var help := "V for a side view   •   F1 for controls"
	var offer := false
	var queued := false
	var selected: int = a.mask if busy else mask
	var preview := detent(game,game.north.pointer) if held==3 else -1
	h.panel(778,111,465,551,h.PANEL,h.EDGE,20)
	h.label(802,159,"Star Atlas",28,h.WHITE,true)
	h.label(965,158,"%d / 24 charted"%a.chart,19,h.GOLD,false,246)
	h.label(800,205,"Moon",17,h.FAINT)
	h.label(935,205,"Turns left",16,h.FAINT,false,145)
	h.label(1102,205,"Brake",16,h.FAINT,false,113)
	for j in 3:
		var r := brake(j)
		var y := r.position.y+32
		var at := moon(game,j)
		var left := E.gap(s,j)
		var checked := (selected&(1<<j))!=0
		var lock: bool = (a.brakes&(1<<j))!=0
		var tint := Color(COLORS[j]).lightened(.27)
		var label := str(left) if left else "Aligned"
		if left:
			var target := point(game,j,a.goal[j]*TAU/E.PERIOD[j])
			h.draw_circle(target,25,h.INK)
			h.draw_circle(target,22,tint,false,3,true)
			h.draw_circle(target,8,tint)
			if checked:
				h.draw_circle(at,29,h.INK,false,8,true)
				h.draw_circle(at,29,h.MINT,false,3,true)
			if checked and busy:
				label = "%.1f"%fposmod(left-E.motion(s),E.PERIOD[j])
				if E.window(s,j):
					h.draw_circle(at,36,h.GOLD,false,5,true)
					label = "Catch!"
					help = "Tap a gold-ringed moon now to brake at its target"
				elif a.manual&(1<<j): label = "Braking"
			var delay := E.join_in(s,j)
			if delay>1e-6 or (preview>=0 and E.can_join(s,j,selected,E.STEPS[preview])):
				var waiting: bool = (a.get("waiting",0)&(1<<j))!=0
				offer = true
				queued = queued or waiting
				label = "In %.1f turns"%delay if waiting else "Join   •   %d"%left
				h.ring(at,31,h.MINT)
				if preview>=0: label = "Join later"
				if waiting:
					h.ring(at,37,h.INK)
					h.draw_arc(at,37,-PI/2,-PI/2+TAU*delay/(a.stroke-left),48,h.MINT,4.,true)
				else:
					var plus := badge(game,at)
					h.draw_circle(plus,14,h.MINT)
					h.label(plus.x-14,plus.y+7,"+",22,h.INK,true,28)
			if checked and preview>=0:
				var d := E.distance(s,j,E.STEPS[preview])
				var dest := point(game,j,E.angle(s,j)+TAU*d/E.PERIOD[j])
				h.draw_circle(dest,14,h.MINT if posmod(left-d,E.PERIOD[j])==0 else h.GOLD)
				label = "%d → %d"%[left,posmod(left-d,E.PERIOD[j])]
		h.label(801,y,NAMES[j],20,tint,true)
		h.label(939,y,label,18,h.MINT if checked or not left else h.WHITE,false,137)
		h.panel(r.position.x,r.position.y,r.size.x,r.size.y,h.INK,h.GOLD if lock else h.EDGE,10)
		h.label(1102,y,"On" if lock else ("Off" if E.keys(s) else "Locked"),17,h.GOLD if lock else h.FAINT,false,113)
	if a.chart==24:
		h.panel(802,407,418,88,h.INK,h.GOLD,14)
		h.label(802,448,"Frostmere   →",22,h.GOLD,true,418)
		h.label(802,476,"Take all three keys north",16,h.MINT,false,418)
	elif offer:
		var tip := "Tap again to cancel" if queued else "Tap a + moon to join this stroke"
		if preview>=0: tip = "After release, tap + to join in late"
		h.label(795,453,tip,18,h.MINT,false,427)
		h.label(792,485,"Its clutch waits for just enough turns to finish",16,h.WHITE,false,430)
	else:
		var keys := "First brake key after chart 3"
		if E.keys(s): keys = "%d spare keys   •   %d%% less load"%[E.spares(s),E.spares(s)*22]
		h.label(795,453,keys,18,h.WHITE,false,427)
		h.label(792,485,"A brake stops its moon at the target",16,h.FAINT,false,430)
	var forecast: Vector3 = s.Honey.forecast(s,s.Honey.gear(s))
	var status := "Select one or more moons"
	if busy:
		var t: float = a.stroke-a.remaining+E.motion(s)
		h.draw_rect(Rect2(801,513,421,6),h.EDGE)
		h.draw_rect(Rect2(801,513,421*t/a.stroke,6),h.MINT)
		status = "%.1f / %.1f N·m   •   %.1f rpm"%[forecast.x,forecast.y,forecast.z]
		title = "Turning   •   %.1f of %d turns"%[t,a.stroke]
		if forecast.z<=0.:
			title = "Stalled   •   Use 24 → 40 and Reduction [1]"
			help = "Press X for Torque if the shaft is still stalled"
	elif a.chart==24:
		status = "All 24 charts complete"
	elif s.Honey.pending(s):
		status = "Waiting for the Apiary clutch"
	elif mask:
		status = "Pull the sun to a turn count"
		var c := center(game)
		for k in 4:
			var p := notch(game,k)
			h.draw_line(c.direction_to(p)*35+c,p,h.GOLD,2,true)
			h.draw_circle(p,21,h.INK)
			h.ring(p,21,h.MINT if preview==k else h.GOLD)
			h.label(p.x-22,p.y+6,str(E.STEPS[k]),18,h.WHITE,true,44)
		if held==3 and c.distance_to(game.north.pointer)>8: game.north.arrow(h,c,game.north.pointer)
		help = "Hold to preview   •   Release between numbers to cancel"
	if not busy and a.chart<24:
		title = status
		if a.chart in [5,6,7] and not mask: help = "Try the longest orbit alone   •   Watch for +"
		if not mask and not s.Honey.pending(s): status = "Each ring marks a destination"
		elif mask: status = "Load at clutch   •   %.1f N·m"%E.effort(s,mask)
	h.label(791,558,status,19,h.MINT,false,429)
	for k in 4:
		var r := cog(k)
		var on: bool = s.Honey.shifting(s) if k==3 else s.Honey.gear(s)==k
		var label := "Auto" if k==3 else "%d → %d"%[s.Honey.TEETH[k],64-s.Honey.TEETH[k]]
		h.panel(r.position.x,r.position.y,r.size.x,r.size.y,h.INK,h.GOLD if on else h.EDGE,10)
		h.label(r.position.x,616,label,16,h.GOLD if on else h.WHITE,false,100)
	return [title,help]
