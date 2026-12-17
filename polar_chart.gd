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
var chosen := -1
var pressed_slot := -1
var was_ready := false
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
		if s.north[9]!=3: chosen = -1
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
	leaf_press = -1
	leaf_index = -1
	pressed_slot = -1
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
		if ready<0 or chosen==i: ready = i
	return ready

func globe(game) -> Vector2:
	return game.screen_point(game.north.sites[9].works.root.to_global(Vector3.UP*2.61))

func can_start(game, p: Vector2) -> bool:
	var s = game.state
	if not visible(game.north,s) or transfer>=0: return false
	var i := active(s)
	return i>=0 and not s.freight[ROUTES[i]].has("first_star") and p.distance_to(globe(game))<=58.

func slot(i: int) -> Rect2:
	return Rect2(869+192*(i%2),108+150*(i/2),182,138)

# A lit pattern still previews the next era. Give its empty carrier a
# separate destination so a docking event cannot turn a visit into rewind.
const CABLE := 4

func cable_slot(i: int) -> Rect2:
	var box := slot(i)
	return Rect2(box.position.x,box.end.y-36,box.size.x,36)

func open_cable(s, i: int) -> bool:
	var town: int = ROUTES[i]
	return lit(s,i)==6 and (not s.freight[town].has("back") or s.returning(town))

func slot_at(game, p: Vector2) -> int:
	var s = game.state
	if held>=0 or transfer>=0 or not visible(game.north,s): return -1
	var current := active(s)
	if current>=0 and s.freight[ROUTES[current]].has("first_star"): return -1
	for i in 4:
		if not slot(i).has_point(p): continue
		if open_cable(s,i) and cable_slot(i).has_point(p): return CABLE+i
		return i
	return -1

func press(game, p: Vector2) -> bool:
	pressed_slot = slot_at(game,p)
	if pressed_slot>=0:
		last = p
		was_ready = pressed_slot<CABLE and game.state.delivered(ROUTES[pressed_slot])
		return true
	if visible(game.north,game.state):
		var press_id := next_pair(game.state)
		var index := N.ready_leaf(game.state,press_id)
		if index>=0 and p.distance_to(pin_point(game,press_id,index))<=22:
			leaf_press = press_id
			leaf_index = index
			last = p
			return true
	if not can_start(game,p): return false
	held = active(game.state)
	count = 0
	last = p
	return true

func move(game, p: Vector2):
	if pressed_slot>=0 and last.distance_to(p)>=9: pressed_slot = -1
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
	if leaf_press>=0:
		if visible(game.north,game.state) and p.distance_to(last)>=9 and p.distance_to(reader_point(game))<=32 and N.seat_leaf(game.state,leaf_press,leaf_index):
			game.play_sound(game.SEAT)
			game.save()
		cancel()
		return
	if pressed_slot>=0:
		var i := pressed_slot
		cancel()
		if last.distance_to(p)>=9 or slot_at(game,p)!=i: return
		if i>=CABLE:
			visit_cable(game,i-CABLE)
			return
		var town: int = ROUTES[i]
		if was_ready!=game.state.delivered(town): return
		if lit(game.state,i)==6:
			game.act("rewind")
			game.act("star%d"%i)
			return
		chosen = i
		if not was_ready:
			visit_cable(game,i)
		return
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

func visit_cable(game, i: int):
	game.north.selected = ROUTES[i]
	game.north.hint_age = 0
	game.north.frame(game,true,true)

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

func gallery(h, close: bool, hover := -1):
	var s = h.game.state
	var current := active(s)
	for i in 4:
		var done := lit(s,i)==6
		if not close:
			if done:
				var y := 350 if i==1 and s.movements==8 else 225+240*(i/2)
				if i%2 and s.Skyway.ready(s): y = 465 if i==1 else 585
				pattern(h,i,Vector2(106 if i%2==0 else 1174,y),.41,6)
			continue
		var box := slot(i)
		var p := box.get_center()-Vector2(0,17)
		if i==transfer:
			var travel := smoothstep(.4,1.25,elapsed)
			pattern(h,i,Vector2(445,245).lerp(p,travel),lerpf(1.,.41,travel),6)
		elif done:
			pattern(h,i,p,.41,6)
			if open_cable(s,i):
				var town: int = ROUTES[i]
				var area := cable_slot(i)
				var tint: Color = TINT[i]
				var caption: String = "Visit "+N.NAMES[town]+" cable"
				if s.returning(town):
					var back: Dictionary = s.freight[town].back
					var progress := inverse_lerp(back.departure,back.arrival,s.shafts[4])
					caption = "Awaiting carrier" if progress<0 else "Returning   %d%%"%floori(100*progress)
				h.panel(area.position.x,area.position.y,area.size.x,area.size.y,Color(INK,.9),tint if hover==CABLE+i else Color(tint,.5),12)
				h.label(area.position.x,area.end.y-12,caption,15,tint,false,area.size.x)
			elif hover==i:
				h.label(box.position.x,box.end.y-14,"Preview rewind",16,TINT[i],false,box.size.x)
		else:
			var town: int = ROUTES[i]
			var color: Color = TINT[i]
			var status: String = N.NAMES[town]
			if s.delivered(town): status = "Selected" if current==i else "Ready"
			elif s.freight.has(town): status = "En route"
			var edge := Color(color,1. if hover==i or current==i else .32)
			h.panel(box.position.x,box.position.y,box.size.x,box.size.y,Color(INK,.82),edge,14)
			pattern(h,i,p,.38,0)
			h.label(box.position.x,box.end.y-14,TITLES[i].trim_prefix("The ")+" · "+status,16,color,false,box.size.x)

func chart_title(i: int) -> String:
	return TITLES[i]+"   •   "+N.NAMES[ROUTES[i]]+"   •   "+GIFTS[i]+" at rewind"

func preview(game, i: int) -> Array:
	var s = game.state
	var town: int = ROUTES[i]
	var title := chart_title(i)
	if lit(s,i)==6:
		return [title,"Preview the next era   •   You can keep playing"]
	if not s.delivered(town):
		var info := "Follow the cart" if s.freight.has(town) else "Drag Load to Deliver for %d brass"%game.north.sites[town].tram.fare()
		return [title,"Visit the "+N.NAMES[town]+" cable   •   "+info]
	return [title,"Select this chart, then drag from the blue globe through the stars"]

func overlay(h) -> Array:
	var hover := slot_at(h.game,h.mouse)
	var tip := draw_sky(h,hover)
	if hover>=CABLE:
		var town: int = ROUTES[hover-CABLE]
		var game = h.game
		var s = game.state
		var line = game.north.sites[town].tram
		var title := "%s   •   +%d brass   •   +0.1× at rewind"%[N.NAMES[town],N.rebate(town)]
		if s.returning(town):
			var seconds: float = game.north.delivery_time(s,town,true)
			return [title,"Home in %.1f s   •   Select to follow the carrier"%maxf(.1,seconds) if is_finite(seconds) else "Carrier stopped   •   Visit the cable"]
		return [title,"Visit the cable   •   Drag Return to Home at %d rpm   •   Now %.1f rpm"%[line.RETURN_RPM,floorf(line.rpm(s)*10)/10]]
	if hover>=0 and hover!=active(h.game.state): return preview(h.game,hover)
	var pair := leaf_press if leaf_press>=0 else next_pair(h.game.state)
	if pair>=0: return fit_tip(h,pair)
	return tip

func draw_sky(h, hover: int) -> Array:
	var game = h.game
	var s = game.state
	var i := active(s)
	gallery(h,true,hover)
	if transfer>=0:
		if flash>0: draw_signal(h,transfer,6)
		return [TITLES[transfer]+"   •   Six stars lit","At rewind   •   "+GIFTS[transfer]]
	if i<0:
		if complete(s)==4:
			var home: int = s.completed_returns()
			var title := "24 stars lit   •   %d / 4 carts home"%home
			var tip := "Visit a cable to return a cart   •   Select a constellation to preview rewind"
			if home+s.pending_trips()==4:
				tip = "Wait for the last carts before rewinding to collect their bonuses"
				if home==4:
					title = "24 stars lit   •   4 carts home   •   +0.4× at rewind"
					tip = "Return to the map and finish workshop pairs to build the Crown ring"
					if N.ring_complete(s):
						title = "Crown ring   •   %d / 4 cams fitted"%(s.cam_orders.size()-N.pending_cams(s))
						tip = "Esc for map   •   Drag a gold press to a teal table to program a cam"
						if N.pending_cams(s)>0:
							var head := N.cam_head(s,N.active_cam(s))
							tip = "%s   •   %.1f N·m load   •   Esc to inspect the queue"%[N.NAMES[head],N.cam_load(s)]
						elif s.cam_orders.size()==4: tip = "All four tables upgraded   •   Select a constellation to preview a guide"
			return [title,tip]
		return ["Crown   •   %d / 4 constellations"%complete(s),"Select a constellation to visit its freight cable"]
	var town: int = ROUTES[i]
	var title := chart_title(i)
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

var leaf_press := -1
var leaf_index := -1

func reader_point(game) -> Vector2:
	return game.screen_point(game.north.sites[9].works.root.to_global(Works.READER))

func pin_point(game, press: int, index: int) -> Vector2:
	var work = game.north.sites[9].works
	var j := N.PRESSES.find(press)*6+index
	var pin: Vector3 = game.island.ring_point(j*POST,Works.PIN_RADIUS,.42 if j%3 else .58)
	return game.screen_point(work.rotor.to_global(pin))

func next_pair(s) -> int:
	if s.quadrants.is_empty() or transfer>=0 or active(s)>=0: return -1
	var next := -1
	for press in s.quadrants:
		if N.ready_leaf(s,press)>=0: return press
		if next<0 and N.quadrant_progress(s,press)<1.: next = press
	return next

func fit_tip(h, press: int) -> Array:
	var game = h.game
	var s = game.state
	var index := N.ready_leaf(s,press)
	var count := floori(6*N.quadrant_progress(s,press))
	var title := "%s + %s   •   %d / 6 leaves fitted"%[N.NAMES[press],N.NAMES[press+1],count]
	if index<0:
		var cut := floori(fmod(6*N.quadrant_progress(s,press),1.)*200)
		return [title,"Cutting   %d%%   •   Watch for the gold pin to fit the next leaf by hand"%cut if s.couplings[4] else "Press 1 to connect the drive"]
	var tip := pin_point(game,press,index)
	var dock := reader_point(game)
	h.ring(tip,14,h.GOLD)
	h.ring(dock,20,h.MINT)
	if leaf_press==press and leaf_index==index:
		h.cog(game.north.pointer,13,h.GOLD)
		if game.north.pointer.distance_to(dock)<=32: h.ring(dock,26,h.WHITE)
	return [title,"Drag the gold pin to the teal reader   •   Or let the drive feed it"]
