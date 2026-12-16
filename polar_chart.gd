extends RefCounted
## The Crown table has 24 index posts. The gear reverses the 32-tooth
## Crown arbor, so its angle decreases by 32/56 radians per input radian.
const N = preload("res://north.gd")
const Works = preload("res://works.gd")
const POST := Works.PITCH
const ROUTES := [3,4,7,8]
enum { ANVIL, SCALES, FLAME, KEY }
const GIFTS := ["+4 N·m at the motor", "−60% bearing drag", "Spring boost +40%", "Extra lifting tackle"]
const TITLES := ["The Anvil","The Scales","The Flame","The Key"]
const INK := Color("071526")
const TINT := [Color("ffd083"),Color("78fff1"),Color("ff937b"),Color("dfbcff")]
# Sky positions are in the same 1280 x 800 canvas as the projected globe.
const PATHS := [
	[Vector2(554,330),Vector2(372,330),Vector2(405,240),Vector2(251,157),Vector2(622,157),Vector2(521,240)],
	[Vector2(448,340),Vector2(448,164),Vector2(285,209),Vector2(285,303),Vector2(613,303),Vector2(613,209)],
	[Vector2(459,343),Vector2(339,283),Vector2(345,195),Vector2(414,234),Vector2(467,133),Vector2(554,272)],
	[Vector2(545,329),Vector2(608,265),Vector2(421,235),Vector2(340,294),Vector2(261,208),Vector2(356,146)]
]
const CLOSE := [[5,0,2,5],[5,1],[5,0],[5,2]]
var armed_chart := -1
var transfer := -1
var elapsed := 0.
var held := -1
var count := 0
var last := Vector2.ZERO

# The short flash only reports a crossing. All progress, including missed
# frames and offline travel, still comes from the unwrapped shaft angle.
var observed := 0
var flash := 0.
const FADE := .17

func tick(game, delta: float):
	var s = game.state
	flash = maxf(0.,flash-delta/FADE)
	if not visible(game.north,s):
		armed_chart = -1
		transfer = -1
		flash = 0.
		return
	if transfer>=0:
		elapsed += delta
		if elapsed>=1.25: transfer = -1
		return
	if armed_chart<0:
		var i := active(s)
		if i>=0 and s.freight[ROUTES[i]].has("first_star"):
			armed_chart = i
			observed = lit(s,i)
		return
	var lights := lit(s,armed_chart)
	if lights<=observed: return
	observed = lights
	flash = 1.
	if lights==6:
		transfer = armed_chart
		armed_chart = -1
		elapsed = 0.
		game.play_sound(game.BELL,-6.)

func draw_signal(h, i: int, lights: int):
	var work = h.game.north.sites[9].works
	var point: Vector2 = h.game.screen_point(work.root.to_global(Works.READER))
	var color: Color = TINT[i]
	h.ring(point,14,color)
	if flash>0 and lights>0:
		var strength := flash*flash
		var star: Vector2 = PATHS[i][lights-1]
		for p in [star,point]:
			h.draw_circle(p,24.,Color(color,.17*strength),true,-1,true)
			h.draw_circle(p,16.,Color(color,.34*strength),true,-1,true)
			sparkle(h,p,8.+10.*strength,color)

func reading(s, lights: int) -> String:
	var rpm: float = s.speed*s.ratio(s.drive)*s.gearing(s.couplings[4])*N.tool_ratio(9)*60./TAU
	if rpm<.01:
		var tip := "Press 1 to engage Reduction" if not s.couplings[4] else "Press Space to wind"
		return "Orrery stopped   •   %d / 6 stars lit   •   %s"%[lights,tip]
	return "%d / 6 stars lit   •   Orrery %.1f rpm   •   32 → 56 teeth   •   %.2f s per pin"%[lights,rpm,60./(rpm*Works.POSTS)]

func cancel():
	held = -1
	count = 0

func visible(map, s) -> bool:
	return map.detail and map.selected==9 and s.north[9]==3

static func lit(s, index: int) -> int:
	var town: int = ROUTES[index]
	if not s.freight.has(town) or not s.freight[town].has("first_star"): return 0
	var turns: float = (s.shafts[4]-s.freight[town].first_star)*N.tool_ratio(9)
	return clampi(1+floori(turns/POST+1e-8),0,6)

func complete(s) -> int:
	var total := 0
	for i in 4:
		if lit(s,i)==6: total += 1
	return total

func active(s) -> int:
	if held>=0: return held
	var ready := -1
	for i in 4:
		var town: int = ROUTES[i]
		if not s.delivered(town) or lit(s,i)==6: continue
		if s.freight[town].has("first_star"): return i
		if ready<0: ready = i
	return ready

func globe(game) -> Vector2:
	return game.screen_point(game.north.sites[9].works.root.to_global(Vector3.UP*2.61))

func can_start(game, p: Vector2) -> bool:
	var s = game.state
	if not visible(game.north,s) or transfer>=0: return false
	var i := active(s)
	return i>=0 and not s.freight[ROUTES[i]].has("first_star") and p.distance_to(globe(game))<=58.

func press(game, p: Vector2) -> bool:
	if not can_start(game,p): return false
	held = active(game.state)
	count = 0
	last = p
	return true

func move(game, p: Vector2):
	if held<0: return
	# Sweep the whole pointer segment, including coalesced trackpad events.
	while count<6:
		var star: Vector2 = PATHS[held][count]
		var near := Geometry2D.get_closest_point_to_segment(star,last,p)
		if star.distance_to(near)>28.: break
		count += 1
		last = near
		game.play_sound(game.SEAT,-9.)
	last = p

func release(game, p: Vector2):
	move(game,p)
	if count==6:
		var s = game.state
		var phase: float = game.north.sites[9].works.rotor_angle
		var next: float = s.shafts[4]+fposmod(phase,POST)/N.tool_ratio(9)
		s.freight[ROUTES[held]].first_star = next
		armed_chart = held
		observed = 0
		game.save()
	cancel()

func sparkle(h, p: Vector2, size: float, color: Color):
	h.draw_circle(p,size*1.48,Color(color,.11),true,-1,true)
	var rays := PackedVector2Array()
	for j in 8:
		rays.append(p+Vector2.UP.rotated(j*PI/4)*size*(.33 if j%2 else 1.))
	h.draw_colored_polygon(rays,color)
	h.draw_circle(p,size*.21,Color.WHITE,true,-1,true)

func pattern(h, i: int, origin: Vector2, scale: float, bright: int):
	var points := PackedVector2Array()
	for p in PATHS[i]: points.append(origin+(p-Vector2(445,245))*scale)
	var color: Color = TINT[i]
	for j in range(1,6):
		var tint := Color(color,.8 if j<bright else .23)
		h.draw_line(points[j-1],points[j],tint,2. if scale==1. else 1.,true)
	if bright==6:
		for j in range(0,CLOSE[i].size(),2):
			h.draw_line(points[CLOSE[i][j]],points[CLOSE[i][j+1]],Color(color,.8),1.5,true)
	for j in 6:
		if j<bright: sparkle(h,points[j],10.*sqrt(scale),color)
		else:
			h.draw_circle(points[j],6,INK,true,-1,true)
			h.draw_circle(points[j],5,color,false,1.5,true)

func gallery(h, close: bool):
	for i in 4:
		if lit(h.game.state,i)!=6: continue
		var p := Vector2(106 if i%2==0 else 1174,225+240*(i/2))
		if close: p = Vector2(930+193*(i%2),179+134*(i/2))
		if close and i==transfer:
			var travel := smoothstep(.4,1.25,elapsed)
			pattern(h,i,Vector2(445,245).lerp(p,travel),lerpf(1.,.41,travel),6)
		else: pattern(h,i,p,.41,6)

func overlay(h) -> Array:
	var game = h.game
	var s = game.state
	var i := active(s)
	gallery(h,true)
	if transfer>=0:
		if flash>0: draw_signal(h,transfer,6)
		return [TITLES[transfer]+"   •   Six stars lit","At rewind   •   "+GIFTS[transfer]]
	if i<0:
		if complete(s)==4: return ["The polar sky   •   All 24 stars lit","Choose a constellation at the Bell to guide your next era"]
		return ["Crown   •   %d / 4 constellations"%complete(s),"Esc for the map   •   Deliver a parcel to unlock a star chart"]
	var town: int = ROUTES[i]
	var title: String = TITLES[i]+"   •   "+N.NAMES[town]+"   •   "+GIFTS[i]+" at rewind"
	var powered: bool = s.freight[town].has("first_star")
	var bright := lit(s,i) if powered else count
	var source := globe(game)
	var color: Color = TINT[i]
	if bright>0: h.draw_line(source,PATHS[i][0],Color(color,.62),2,true)
	pattern(h,i,Vector2(445,245),1.,bright)
	if powered:
		draw_signal(h,i,bright)
		return [title,reading(s,bright)]
	if held<0:
		h.ring(source,55,h.MINT)
		game.north.arrow(h,source.move_toward(PATHS[i][0],58),PATHS[i][0].move_toward(source,26),color,false)
	elif count<6:
		var prev: Vector2 = source if count==0 else PATHS[i][count-1]
		h.draw_line(prev,last,color,2,true)
	if count==6: return [title,"Release to engage the orrery"]
	var next: Vector2 = PATHS[i][count]
	h.ring(next,22,color)
	sparkle(h,next,11.,color)
	return [title,"Drag from the blue globe through the marked stars   •   %d / 6"%count]
