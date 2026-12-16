extends RefCounted
## Push a seated idler or the lens handwheel. Backward travel
## disengages the hand and must be retraced before the next push.
const N = preload("res://north.gd")
var held := false
var previous := Vector2.ZERO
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
	return in_view(game) and N.can_push(game.state) and not game.controls_open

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
	if lens(game):
		var rim: Node3D = game.north.sites[game.north.selected].rim
		return game.screen_point(rim.global_position+Vector3.UP*.086)
	return pin_center(game,pin(game))

func radius(game) -> float:
	if axle==TABLE: return N.table_radius(game.north.selected)*800/game.zoom
	return game.north.RIM_RADIUS*800/game.zoom if lens(game) else pin_radius(game)

func local(game,p: Vector2) -> Vector2:
	return (p-center(game))/Vector2(1,game.view_sine)/radius(game)

func reset_samples():
	samples.clear()
	quiet = 0.0
	tracking = false

func release():
	held = false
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
	if not available(game): return false
	if lens(game):
		if not can_grip(game,p): return false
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
	if axle==TABLE: return "Turn the large wheel "+direction(game)
	if brass(game): return "Turn brass "+direction(game)
	return ("Turn the rim " if lens(game) else "Turn copper ")+direction(game)

func move(game,p: Vector2):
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

func guide(h):
	var game = h.game
	if not held: axle = -1 if lens(game) else pin_at(game,game.north.pointer)
	var p := center(game)
	var r := radius(game)
	if held:
		var push := torque(game.state)
		var tint: Color = h.GOLD if push>0 else h.FAINT
		var x := p.x+r+28 if lens(game) else p.x-92
		var y := p.y-18 if lens(game) else p.y-r-56
		if axle==TABLE and ((p.x<640 and p.x-r>226) or (p.x>=640 and p.x+r<1054)):
			x = p.x-r-206 if p.x<640 else p.x+r+22
			y = p.y-18
		h.panel(x,y,184,37,h.INK,tint,12)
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

func draw_turn(h,p: Vector2,r: float,forward: bool,front: bool):
	var game = h.game
	var path := PackedVector2Array()
	var reach := r if front else r*.78
	for j in 25:
		var t := (j if forward else 24-j)/24.0
		var angle := lerpf(.46,PI-.46,t) if front else lerpf(-2.65,-.5,t)
		path.append(p+Vector2.from_angle(angle)*reach*Vector2(1,game.view_sine))
	var tint: Color = h.MINT
	h.draw_polyline(path,h.INK,8,true)
	h.draw_polyline(path,tint,4,true)
	h.draw_circle(path[0],7,h.INK,true,-1,true)
	h.draw_circle(path[0],5,tint,true,-1,true)
	var end := path[-1]
	var dir := path[-3].direction_to(end)
	var wing := dir.orthogonal()*8
	h.draw_colored_polygon(PackedVector2Array([end+dir*5,end-dir*7-wing,end-dir*7+wing]),tint)
