extends RefCounted
## Push a seated idler or the lens handwheel. Backward travel
## disengages the hand and must be retraced before the next push.
const N = preload("res://north.gd")
var held := false
var at_hub := false
const HUB_RADIUS := 1.48
const HUB_START := .72

func hub_ready(game) -> bool:
	return in_view(game) and N.can_push_hub(game.state) and not game.controls_open

func hub_center(game) -> Vector2:
	var hub: Node3D = game.north.sites[game.north.selected].hub
	return game.screen_point(hub.global_position+Vector3.UP*.075)

func hub_hit(game,p: Vector2) -> bool:
	if not hub_ready(game): return false
	var v: Vector2 = (p-hub_center(game))/Vector2(1,game.view_sine)*game.zoom/800.
	return v.length()>=1.29 and v.length()<=1.74 and v.angle()>=HUB_START-.09 and v.angle()<=PI-HUB_START+.09

var previous := Vector2.ZERO
var waiting := false
var grip_point := Vector2.ZERO
var grip_origin := Vector2.ZERO
var slack := 0.0
var sweep := 0.0
# Spread a measured arc over at most one 30 Hz pointer interval.
# Each entry stores unspent seconds and radians per second.
const WINDOW := 1.0/30
var samples: Array[Vector2] = []
var quiet := 0.0
var tracking := false
var shaft := 0.0

func available(game) -> bool:
	if at_hub: return hub_ready(game)
	return in_view(game) and N.can_push(game.state) and not game.controls_open

# The hand may follow the rising rim before it seats. The shaft still
# gets no work until the pickup cam is actually engaged.
func approaching(game) -> bool:
	if not in_view(game) or game.controls_open or not lens(game): return false
	var s = game.state
	return s.couplings[4]!=0 and s.north_left>0 and not N.engaged(s,s.north_site)

func in_view(game) -> bool:
	var map = game.north
	return map.browsing and map.detail and map.selected==game.state.north_site and map.selected>=0 and not (game.flight and game.flight.is_running())

func lens(game) -> bool:
	return game.state.north[game.north.selected]==2

# A drag stays on the original axle even if the pointer crosses the
# contact patch or the next pair starts turning under the hand.
const TABLE := 4
var axle := -1

func table_ready(game) -> bool:
	var i: int = game.north.selected
	var s = game.state
	return i>0 and s.north_site==i and s.north[i]==1 and s.north_left>0 and N.work(s,i)-s.north_left>=N.PITCH


func pin_center(game, j: int) -> Vector2:
	var site = game.north.sites[game.north.selected]
	var wheel: Node3D = site.works.rotor if j==TABLE else site.chain[j]
	return game.screen_point(wheel.to_global(Vector3.UP*.075))

func pin_radius(game) -> float:
	return .8*800/game.zoom

func pin_at(game,p: Vector2) -> int:
	var i: int = game.north.selected
	var s = game.state
	var count := 4
	if s.north[i]==0 and N.link_travel(s,i)<N.relay_angle(i)+N.PITCH:
		count = 2
	# Meridian covers the first pinion at Dawn Gate.
	var best := -1
	var nearest := 1.12
	for j in range(1 if i==0 else 0,count):
		var r: float = ((p-pin_center(game,j))/Vector2(1,game.view_sine)).length()/pin_radius(game)
		if r>=.35 and r<=nearest:
			best = j
			nearest = r
	if best<0 and table_ready(game):
		var v := (p-pin_center(game,TABLE))/Vector2(1,game.view_sine)
		var reach: float = v.length()*game.zoom/(800*N.table_radius(i))
		if reach>=.83 and reach<=1.07: return TABLE
	return best

func pin(game) -> int:
	if axle>=0: return axle
	if game.state.north[game.north.selected]==1: return 2
	return 1 if game.north.selected==0 else 0

func brass(game) -> bool:
	return not lens(game) and pin(game)%2==1

func center(game) -> Vector2:
	if at_hub: return hub_center(game)
	if lens(game):
		var rim: Node3D = game.north.sites[game.north.selected].rim
		return game.screen_point(rim.global_position+Vector3.UP*.086)
	return pin_center(game,pin(game))

func radius(game) -> float:
	if at_hub: return HUB_RADIUS*800/game.zoom
	if axle==TABLE: return N.table_radius(game.north.selected)*800/game.zoom
	return game.north.RIM_RADIUS*800/game.zoom if lens(game) else pin_radius(game)

func local(game,p: Vector2) -> Vector2:
	return (p-center(game))/Vector2(1,game.view_sine)/radius(game)

func reset_samples():
	samples.clear()
	quiet = 0.0
	tracking = false

func release():
	at_hub = false
	held = false
	waiting = false
	axle = -1
	sweep = 0
	reset_samples()
	slack = 0

func can_grip(game,p: Vector2) -> bool:
	if not lens(game): return pin_at(game,p)>=0
	var v := local(game,p)
	# The front arc is the part of the wheel clear of the lens.
	return v.y>=0 and absf(v.length()-1)<=.18

func press(game,p: Vector2) -> bool:
	release()
	if hub_hit(game,p):
		at_hub = true
	elif not available(game) and not approaching(game): return false
	elif lens(game):
		if not can_grip(game,p): return false
		waiting = approaching(game)
		grip_origin = p
		grip_point = p
	else:
		axle = pin_at(game,p)
		if axle<0: return false
	shaft = game.state.shafts[4]
	previous = local(game,p)
	held = true
	return held

# The two copper idlers and hub all turn in the same direction.
# A positive world Y rotation projects counterclockwise on screen.
func sense(game) -> float:
	return N.direction_at(game.north.selected) if axle==TABLE or brass(game) else -N.direction_at(game.north.selected)

func direction(game) -> String:
	return "clockwise" if sense(game)>0 else "counterclockwise"

func instruction(game) -> String:
	if at_hub: return "Turn the base gear "+direction(game)
	if axle==TABLE: return "Turn the large wheel "+direction(game)
	if brass(game): return "Turn brass "+direction(game)
	return ("Turn the rim " if lens(game) else "Turn copper ")+direction(game)

func move(game,p: Vector2):
	if at_hub and local(game,p).y<0:
		# The tower masks the far side. Take a fresh grip at the front.
		release()
		return
	if waiting:
		# Reproject both endpoints at the same height. Neither vertical
		# travel nor any strokes before contact can wind up the pawl.
		var prior := grip_point
		grip_point = p
		if not available(game):
			# The hand may stay put while the rim rises past the cursor.
			# Keep a small dead zone around the original press for jitter.
			if not approaching(game) or (p.distance_to(grip_origin)>8 and not can_grip(game,p)):
				release()
			elif p.distance_to(grip_origin)>8:
				previous = local(game,p)
			return
		if p==prior: return
		previous = local(game,prior)
		waiting = false
	var v := local(game,p)
	var a := previous
	previous = v
	var angle := a.angle_to(v)*sense(game)
	if angle<0: reset_samples()
	if maxf(a.length(),v.length())>1.45 or absf(angle)>PI/2 or Geometry2D.get_closest_point_to_segment(Vector2.ZERO,a,v).length()<0.28:
		reset_samples()
		return
	sweep += maxf(0,angle-slack)
	slack = maxf(0,slack-angle)

func consume(game, delta: float) -> float:
	if not held: return 0
	if waiting and approaching(game): return 0
	if not available(game):
		release()
		return 0
	shaft = game.state.shafts[4]
	if delta<=0: return 0
	# A flick beyond the speed cap gets one tick only. Normal strokes
	# overlap, so individual pixel steps do not switch the pawl on/off
	# when the screen refreshes faster than the mouse.
	var arc := sweep
	# Equal tangential travel at the pitch circle. Express the workshop
	# stroke at the 16T idler before applying the same speed and work caps.
	if axle==TABLE: arc *= game.north.sites[game.north.selected].works.teeth/16.
	sweep = 0
	var cap: float = game.state.HAND_HUB_SPEED*(1 if lens(game) else 2)
	if arc>0:
		# Allow one 60 Hz packet for pixel rounding on faster displays.
		var span := clampf(quiet+delta,1./60,WINDOW)
		# Fast continuous strokes can exceed the speed limit on every
		# packet. Clip each to one window of travel and still interpolate
		# it. Treat only an isolated overspeed packet as a one-tick flick.
		if quiet<WINDOW and (tracking or arc<=cap*span) and delta<WINDOW:
			samples.append(Vector2(WINDOW,minf(cap,arc/WINDOW)))
			arc = 0
		tracking = true
		quiet = 0
	else:
		quiet += delta
	for i in range(samples.size()-1,-1,-1):
		var dt := minf(delta,samples[i].x)
		arc += dt*samples[i].y
		samples[i].x -= dt
		if samples[i].x<1e-8: samples.remove_at(i)
	return arc

# Average actual hand work over hub travel, including any part of the
# tick after the pawl ran out of arc. No torque credit for a reversal.
func torque(s) -> float:
	var travel: float = s.shafts[4]-shaft
	return s.hand_work/travel if held and travel>1e-8 else 0.

func hub_guide(h):
	var game = h.game
	var path := turn_path(game,hub_center(game),HUB_RADIUS*800/game.zoom,N.direction_at(game.north.selected)<0,true,HUB_START)
	draw_arrow(h,path)

func rising_guide(h):
	var game = h.game
	var s = game.state
	var i: int = s.north_site
	var ratio := clampf(N.fraction(s,i)/N.rim_fraction(i),0,1)
	var p := center(game)
	var r := radius(game)
	var forward := sense(game)>0
	var path := turn_path(game,p,r,forward,true)
	h.draw_polyline(path,h.INK,8,true)
	h.draw_polyline(path,h.FAINT,3,true)
	var end := ratio*(path.size()-1)
	var lit := path.slice(0,int(end)+1)
	lit.append(path[int(end)].lerp(path[mini(int(end)+1,path.size()-1)],end-int(end)))
	h.draw_polyline(lit,h.GOLD,4,true)
	var grip := path[0]
	if held: grip = p+previous.normalized()*Vector2(1,game.view_sine)*r
	h.draw_circle(grip,9,h.INK,false,6,true)
	h.draw_circle(grip,9,h.GOLD,false,3,true)
	var text := "Hold the rim" if not held else "Wait for the arrow"
	if not held and hub_ready(game): text = String.num(N.pickup_load(s,i),2)+" N·m at 50%"
	h.panel(p.x+r+28,p.y-18,184,37,h.INK,h.GOLD,12)
	h.label(p.x+r+28,p.y+7,text,17,h.GOLD,false,184)

# At rest the motor must exceed the load even after the full hand
# contribution. A moving rim can still accept work as it slows down.
func blocked_by(s) -> float:
	if not N.stalled(s): return -1.
	var motor: float = s.shaft_capacity(s.drive)/s.gearing(s.couplings[4])
	return N.force(s,s.north_site)-motor-2*s.HAND_TORQUE

func guide(h):
	var game = h.game
	if not held: axle = -1 if lens(game) else pin_at(game,game.north.pointer)
	var p := center(game)
	var r := radius(game)
	if held:
		var push := torque(game.state)
		var deficit := blocked_by(game.state) if lens(game) else -1.
		var tint: Color = h.MINT if waiting else (h.GOLD if push>0 else h.FAINT)
		if deficit>=0: tint = h.GOLD
		var x := p.x+r+28 if lens(game) else p.x-92
		var y := p.y-18 if lens(game) else p.y-r-56
		if at_hub:
			x = p.x-92
			y = p.y-49
		if axle==TABLE and ((p.x<640 and p.x-r>226) or (p.x>=640 and p.x+r<1054)):
			x = p.x-r-206 if p.x<640 else p.x+r+22
			y = p.y-18
		h.panel(x,y,184,37,h.INK,tint,12)
		if deficit>=0:
			var line := "Need more torque" if deficit<.01 else "%.2f N·m short"%deficit
			h.label(x,y+25,line,16,h.GOLD,false,184)
		elif waiting:
			draw_turn(h,p,r,sense(game)>0,true)
			h.label(x,y+25,"Turn "+direction(game),15,h.MINT,false,184)
		else:
			h.label(x,y+25,"Hand   +%.1f N·m"%push,18,tint,false,184)
		if lens(game) or axle==TABLE:
			var grip := p+previous.normalized()*Vector2(1,game.view_sine)*r
			h.draw_circle(grip,9,h.INK,false,5,true)
			h.draw_circle(grip,9,tint,false,3,true)
			return
		h.draw_circle(p,r*0.19,h.INK,false,5,true)
		h.draw_circle(p,r*0.19,tint,false,2,true)
		return
	draw_turn(h,p,r,sense(game)>0,lens(game) or axle==TABLE)
	# Show both ways to drive the tower until the player aims at one.
	if axle<0 and table_ready(game):
		var i: int = game.north.selected
		draw_turn(h,pin_center(game,TABLE),N.table_radius(i)*800/game.zoom,N.direction_at(i)>0,true)

func turn_path(game,p: Vector2,r: float,forward: bool,front: bool, start := .46) -> PackedVector2Array:
	var path := PackedVector2Array()
	var reach := r if front else r*.78
	for j in 25:
		var t := (j if forward else 24-j)/24.0
		var angle := lerpf(start,PI-start,t) if front else lerpf(-2.65,-.5,t)
		path.append(p+Vector2.from_angle(angle)*reach*Vector2(1,game.view_sine))
	return path

func draw_turn(h,p: Vector2,r: float,forward: bool,front: bool):
	draw_arrow(h,turn_path(h.game,p,r,forward,front))

func draw_arrow(h,path: PackedVector2Array):
	var tint: Color = h.MINT
	h.draw_polyline(path,h.INK,8,true)
	h.draw_polyline(path,tint,4,true)
	h.draw_circle(path[0],7,h.INK,true,-1,true)
	h.draw_circle(path[0],5,tint,true,-1,true)
	var end := path[-1]
	var dir := path[-3].direction_to(end)
	var wing := dir.orthogonal()*8
	h.draw_colored_polygon(PackedVector2Array([end+dir*5,end-dir*7-wing,end-dir*7+wing]),tint)
